class_name Simulation
extends RefCounted
## Game rules applied to a GameState: production, taps, purchases, buffs, overclock, exploits.
##
## Production math (single source of truth):
##   prod_g         = owned_g * base_prod_g * milestone_mult_g * gen_mult_g * synergy_g
##   base_rate      = sum(prod_g)
##   additive_pool  = 1 + global_add (badges, exploits) + unspent_zero_days * zd_unit_bonus
##   multiplicative = global_mult * (1 + unspent_kernel_fragments * kf_unit_bonus)
##                    * season_mult * product(production buffs)
##   rate           = base_rate * additive_pool * multiplicative
##   tap            = ((base_value + tap_add) * tap_mult + tap_rate_fraction * base_rate)
##                    * product(tap buffs)
## Effect totals and rates are cached and recomputed only after `mark_dirty()` (purchases,
## buffs starting or ending). The tick never loops over upgrades and allocates nothing.

enum UpgradeStatus { HIDDEN, TEASED, AVAILABLE, OWNED }
enum ExploitStatus { LOCKED, AVAILABLE, OWNED }

var content: ContentDB
var state: GameState
## Named predicates for "custom" conditions (secret badges).
var custom_conditions: Dictionary[String, Callable] = {}
## Season running now ("" for none) and its production multiplier; see set_season().
var season_id: String = ""
var season_mult: float = 1.0

var _dirty: bool = true
var _totals: EffectTotals = EffectTotals.new()
var _base_rate: BigNum = BigNum.zero()
var _rate: BigNum = BigNum.zero()
var _tap_value: BigNum = BigNum.zero()
## Hashes needed to reveal each rig (reveal_ratio of its first cost), cached with the totals.
var _reveal_thresholds: Dictionary[String, BigNum] = {}


func _init(content_db: ContentDB, game_state: GameState) -> void:
	content = content_db
	state = game_state
	_check_reveals()


## Invalidates cached effect totals and rates. Call after any change that affects them.
func mark_dirty() -> void:
	_dirty = true


## Current aggregated effects.
func totals() -> EffectTotals:
	_refresh()
	return _totals


## Hashes per second including every multiplier and active buff. Do not mutate.
func rate() -> BigNum:
	_refresh()
	return _rate


## Sum of rig production before global multipliers. Do not mutate.
func base_rate() -> BigNum:
	_refresh()
	return _base_rate


## Rate without temporary buffs: what accrues while the app is closed (buffs are paused).
func idle_rate() -> BigNum:
	_refresh()
	return _compute_rate_with_buffs(_totals, _base_rate, 1.0)


## Hashes granted by one tap. Do not mutate.
func tap_value() -> BigNum:
	_refresh()
	return _tap_value


## Production of one rig per second (before global multipliers).
func generator_production(rig_id: String) -> BigNum:
	var gen: GeneratorDef = content.generator(rig_id)
	if gen == null:
		return BigNum.zero()
	return compute_generator_production(gen, totals(), state.owned(rig_id))


## Production of `gen` with `owned` units under `with_totals`.
func compute_generator_production(
	gen: GeneratorDef, with_totals: EffectTotals, owned: int
) -> BigNum:
	if owned <= 0:
		return BigNum.zero()
	var factor: float = content.balance.get_float("production.milestone_factor")
	var mult: float = Economy.milestone_multiplier(gen, owned, factor)
	mult *= with_totals.gen_multiplier(gen.id)
	for synergy: Dictionary in with_totals.synergies:
		if synergy["target"] == gen.id:
			mult *= 1.0 + float(synergy["fraction"]) * state.owned(str(synergy["source"]))
	return gen.base_prod.mul_float(owned * mult)


## Rate the player would have with `extra_effects` added and `extra_owned` units of one rig.
## Used for payback hints and the balance simulator; does not touch the cache.
func preview_rate(
	extra_effects: Array[Dictionary], rig_id: String = "", extra_owned: int = 0
) -> BigNum:
	var preview: EffectTotals = totals().duplicate_totals()
	for effect: Dictionary in extra_effects:
		Effects.apply(preview, effect)
	var base: BigNum = _compute_base_rate(preview, rig_id, extra_owned)
	return _compute_rate(preview, base)


## Tap value the player would have with `extra_effects` added.
func preview_tap_value(extra_effects: Array[Dictionary]) -> BigNum:
	var preview: EffectTotals = totals().duplicate_totals()
	for effect: Dictionary in extra_effects:
		Effects.apply(preview, effect)
	return _compute_tap(preview, _compute_base_rate(preview, "", 0))


## Advances the simulation by `dt` seconds of active play. Allocation-free.
func tick(dt: float) -> void:
	if dt <= 0.0:
		return
	state.playtime_s += dt
	for i: int in range(state.buffs.size() - 1, -1, -1):
		var buff: Buff = state.buffs[i]
		buff.remaining_s -= dt
		if buff.remaining_s <= 0.0:
			state.buffs.remove_at(i)
			_dirty = true
	Overclock.tick(state, content.balance, dt)
	var current: BigNum = rate()
	state.hashes.add_scaled_in_place(current, dt)
	state.run_hashes.add_scaled_in_place(current, dt)
	state.lifetime_hashes.add_scaled_in_place(current, dt)
	_check_reveals()


## Performs one tap and returns the hashes gained.
func tap() -> BigNum:
	var gained: BigNum = tap_value().copy()
	state.hashes.add_in_place(gained)
	state.run_hashes.add_in_place(gained)
	state.lifetime_hashes.add_in_place(gained)
	state.run_taps += 1
	state.taps_total += 1
	Overclock.on_tap(state, content.balance)
	_check_reveals()
	return gained


## True when the rig is shown in the list.
func is_generator_revealed(rig_id: String) -> bool:
	return state.revealed_generators.has(rig_id)


## Cost of buying `quantity` units of a rig now.
func generator_cost(rig_id: String, quantity: int) -> BigNum:
	var gen: GeneratorDef = content.generator(rig_id)
	if gen == null:
		return BigNum.zero()
	return Economy.cost_k(gen, state.owned(rig_id), quantity, totals().cost_multiplier(rig_id))


## Units a buy mode (1, 10, 100, Economy.BUY_MAX) resolves to right now.
func quantity_for_mode(rig_id: String, mode: int) -> int:
	var gen: GeneratorDef = content.generator(rig_id)
	if gen == null:
		return 0
	var mult: float = totals().cost_multiplier(rig_id)
	return Economy.quantity_for_mode(mode, gen, state.owned(rig_id), state.hashes, mult)


## Buys `quantity` units if affordable. Returns true on success.
func buy_generator(rig_id: String, quantity: int) -> bool:
	var gen: GeneratorDef = content.generator(rig_id)
	if quantity <= 0 or gen == null:
		return false
	return _pay_for_rigs(gen, quantity, totals().cost_multiplier(rig_id))


## Buys several rigs with one price snapshot: rig counts never change prices, so the cached
## totals are rebuilt once afterwards instead of after every purchase. Each entry buys as many
## of its `order[rig id]` units as the hashes left allow. Returns {rig id: units bought}.
func buy_generators(order: Dictionary[String, int]) -> Dictionary[String, int]:
	var bought: Dictionary[String, int] = {}
	var snapshot: EffectTotals = totals()
	for rig_id: String in order:
		var gen: GeneratorDef = content.generator(rig_id)
		if gen == null:
			continue
		var quantity: int = order[rig_id]
		while quantity > 0 and not _pay_for_rigs(gen, quantity, snapshot.cost_multiplier(rig_id)):
			quantity -= 1
		if quantity > 0:
			bought[rig_id] = quantity
	return bought


func _pay_for_rigs(gen: GeneratorDef, quantity: int, cost_mult: float) -> bool:
	var cost: BigNum = Economy.cost_k(gen, state.owned(gen.id), quantity, cost_mult)
	if state.hashes.lt(cost):
		return false
	state.hashes.sub_in_place(cost)
	state.generators[gen.id] = state.owned(gen.id) + quantity
	state.revealed_generators[gen.id] = true
	_dirty = true
	return true


## Visibility and availability of an upgrade.
func upgrade_status(upgrade_id: String) -> UpgradeStatus:
	if state.upgrades.has(upgrade_id):
		return UpgradeStatus.OWNED
	var upg: UpgradeDef = content.upgrade(upgrade_id)
	if upg == null:
		return UpgradeStatus.HIDDEN
	var progress: float = Conditions.min_progress(upg.requires, state, custom_conditions)
	if progress >= 1.0:
		return UpgradeStatus.AVAILABLE
	if progress >= content.balance.get_float("upgrades.tease_ratio"):
		return UpgradeStatus.TEASED
	return UpgradeStatus.HIDDEN


## True when the upgrade is available and its price is covered.
func can_buy_upgrade(upgrade_id: String) -> bool:
	if upgrade_status(upgrade_id) != UpgradeStatus.AVAILABLE:
		return false
	var upg: UpgradeDef = content.upgrade(upgrade_id)
	return _balance_of(upg.cost_currency).ge(upg.cost)


## Buys an upgrade if possible. Returns true on success.
func buy_upgrade(upgrade_id: String) -> bool:
	if not can_buy_upgrade(upgrade_id):
		return false
	var upg: UpgradeDef = content.upgrade(upgrade_id)
	match upg.cost_currency:
		"hashes":
			state.hashes.sub_in_place(upg.cost)
		"credits":
			state.credits -= int(upg.cost.to_float())
		"zero_days":
			state.zero_days -= int(upg.cost.to_float())
	state.upgrades[upgrade_id] = true
	_dirty = true
	return true


## Exploit Tree node or Kernel module state: owned, available (requirements met) or locked.
func exploit_status(exploit_id: String) -> ExploitStatus:
	if state.owns_exploit(exploit_id):
		return ExploitStatus.OWNED
	var node: ExploitDef = content.exploit(exploit_id)
	if node == null or not Conditions.all_met(node.requires, state, custom_conditions):
		return ExploitStatus.LOCKED
	return ExploitStatus.AVAILABLE


## True when the node is available and enough of its layer's currency is left.
func can_buy_exploit(exploit_id: String) -> bool:
	if exploit_status(exploit_id) != ExploitStatus.AVAILABLE:
		return false
	var node: ExploitDef = content.exploit(exploit_id)
	return layer_balance(node.layer) >= node.cost


## Unspent currency of an exploit layer: Zero-Days or Kernel Fragments.
func layer_balance(layer: String) -> int:
	if layer == ContentDB.LAYER_KERNEL:
		return state.kernel_fragments
	return state.zero_days


## Buys an Exploit Tree node with Zero-Days or a Kernel module with Kernel Fragments (spent
## currency stops counting for its unspent bonus).
func buy_exploit(exploit_id: String) -> bool:
	if not can_buy_exploit(exploit_id):
		return false
	var node: ExploitDef = content.exploit(exploit_id)
	if node.layer == ContentDB.LAYER_KERNEL:
		state.kernel_fragments -= node.cost
		state.kernel_modules[exploit_id] = true
	else:
		state.zero_days -= node.cost
		state.exploits[exploit_id] = true
	_dirty = true
	return true


## Re-checks which rigs are revealed (after a reset or a state change).
func refresh_reveals() -> void:
	_check_reveals()


## Starts overclock if the meter is full and no cooldown runs.
func activate_overclock() -> bool:
	if not Overclock.activate(state, content.balance, totals()):
		return false
	_dirty = true
	return true


## Sets the season running now (from the injected local date) and its production multiplier.
func set_season(new_season_id: String, mult: float) -> void:
	if new_season_id == season_id and is_equal_approx(mult, season_mult):
		return
	season_id = new_season_id
	season_mult = mult
	_dirty = true


## Adds a temporary buff (frenzies, overclock) and refreshes rates.
func add_buff(buff: Buff) -> void:
	state.buffs.append(buff)
	_dirty = true


func _refresh() -> void:
	if not _dirty:
		return
	var effect_lists: Array[Array] = []
	for upgrade_id: String in state.upgrades:
		var upg: UpgradeDef = content.upgrade(upgrade_id)
		if upg != null:
			effect_lists.append(upg.effects)
	for owned: Dictionary[String, bool] in [state.exploits, state.kernel_modules]:
		for exploit_id: String in owned:
			var node: ExploitDef = content.exploit(exploit_id)
			if node != null:
				effect_lists.append(node.effects)
	for item_id: String in state.market_items:
		var item: MarketItemDef = content.market_item(item_id)
		if item != null and item.kind == MarketItemDef.KIND_UPGRADE:
			effect_lists.append(item.effects)
	effect_lists.append(Achievements.bonus_effects(state, content))
	_totals = Effects.aggregate(effect_lists)
	_base_rate = _compute_base_rate(_totals, "", 0)
	_rate = _compute_rate(_totals, _base_rate)
	_tap_value = _compute_tap(_totals, _base_rate)
	var ratio: float = content.balance.get_float("generators.reveal_ratio")
	for gen: GeneratorDef in content.generators:
		var first: BigNum = Economy.cost_one(gen, 0, _totals.cost_multiplier(gen.id))
		_reveal_thresholds[gen.id] = first.mul_float(ratio)
	_dirty = false


func _compute_base_rate(with_totals: EffectTotals, extra_rig: String, extra_owned: int) -> BigNum:
	var total := BigNum.zero()
	for gen: GeneratorDef in content.generators:
		var owned: int = state.owned(gen.id) + (extra_owned if gen.id == extra_rig else 0)
		total.add_in_place(compute_generator_production(gen, with_totals, owned))
	return total


func _compute_rate(with_totals: EffectTotals, base: BigNum) -> BigNum:
	return _compute_rate_with_buffs(with_totals, base, _buff_multiplier(Buff.KIND_PRODUCTION))


func _compute_rate_with_buffs(with_totals: EffectTotals, base: BigNum, buffs: float) -> BigNum:
	var zd_bonus: float = state.zero_days * content.balance.get_float("production.zd_unit_bonus")
	var pool: float = 1.0 + with_totals.global_add + zd_bonus
	var kf_bonus: float = (
		state.kernel_fragments * content.balance.get_float("production.kf_unit_bonus")
	)
	var mult: float = with_totals.global_mult * (1.0 + kf_bonus) * season_mult * buffs
	return base.mul_float(pool * mult)


func _compute_tap(with_totals: EffectTotals, base: BigNum) -> BigNum:
	var flat: float = content.balance.get_float("tap.base_value") + with_totals.tap_add
	var value: BigNum = BigNum.from_float(flat * with_totals.tap_mult)
	value.add_scaled_in_place(base, with_totals.tap_rate_fraction)
	value.mul_float_in_place(_buff_multiplier(Buff.KIND_TAP))
	return value


func _buff_multiplier(kind: String) -> float:
	var mult: float = 1.0
	for buff: Buff in state.buffs:
		if buff.kind == kind:
			mult *= buff.factor
	return mult


func _balance_of(currency: String) -> BigNum:
	match currency:
		"credits":
			return BigNum.from_float(state.credits)
		"zero_days":
			return BigNum.from_float(state.zero_days)
	return state.hashes


func _check_reveals() -> void:
	if _dirty:
		_refresh()
	for gen: GeneratorDef in content.generators:
		if state.revealed_generators.has(gen.id):
			continue
		if not _reveal_thresholds.has(gen.id):
			return
		if state.hashes.ge(_reveal_thresholds[gen.id]):
			state.revealed_generators[gen.id] = true
		else:
			# Costs increase with tier, so later rigs cannot be revealed yet.
			return
