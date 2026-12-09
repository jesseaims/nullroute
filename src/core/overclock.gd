class_name Overclock
extends RefCounted
## Overclock meter and activation rules (pure functions on GameState).
##
## Each tap adds meter_per_tap (unless overclock is running). After decay_delay_s without taps
## the meter decays at decay_per_s. At meter_max the player may activate: a production buff of
## (power + bonus) for (duration + bonus) seconds, followed by a cooldown. The cooldown timer
## counts from activation, so it equals duration + cooldown_s * cooldown_mult.
## Like every buff, it only ticks while the app is active.

const BUFF_ID: String = "overclock"


## Applies the meter gain of one tap.
static func on_tap(state: GameState, balance: Balance) -> void:
	state.seconds_since_tap = 0.0
	if is_active(state):
		return
	state.overclock_meter = minf(
		state.overclock_meter + balance.get_float("overclock.meter_per_tap"),
		balance.get_float("overclock.meter_max")
	)


## Advances decay and cooldown by `dt` seconds.
static func tick(state: GameState, balance: Balance, dt: float) -> void:
	state.seconds_since_tap += dt
	if state.overclock_cooldown_s > 0.0:
		state.overclock_cooldown_s = maxf(state.overclock_cooldown_s - dt, 0.0)
	if state.seconds_since_tap > balance.get_float("overclock.decay_delay_s"):
		state.overclock_meter = maxf(
			state.overclock_meter - balance.get_float("overclock.decay_per_s") * dt, 0.0
		)


## True while the overclock buff is running.
static func is_active(state: GameState) -> bool:
	return state.buff_remaining(BUFF_ID) > 0.0


## True when the meter is full and no overclock or cooldown is running.
static func can_activate(state: GameState, balance: Balance) -> bool:
	var full: bool = state.overclock_meter >= balance.get_float("overclock.meter_max")
	return full and state.overclock_cooldown_s <= 0.0 and not is_active(state)


## Starts overclock if possible. Returns false when not ready.
static func activate(state: GameState, balance: Balance, totals: EffectTotals) -> bool:
	if not can_activate(state, balance):
		return false
	var duration: float = balance.get_float("overclock.duration_s") + totals.overclock_duration
	var power: float = balance.get_float("overclock.power") + totals.overclock_power
	var cooldown: float = balance.get_float("overclock.cooldown_s") * totals.overclock_cooldown_mult
	state.buffs.append(Buff.new(BUFF_ID, Buff.KIND_PRODUCTION, power, duration))
	state.overclock_meter = 0.0
	state.overclock_cooldown_s = duration + cooldown
	return true
