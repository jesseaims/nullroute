class_name Achievements
extends RefCounted
## Badges (brief 4.13): unlock checks, progress and the permanent additive bonus.
##
## Each unlocked badge adds `bonus_pct`% to the additive production pool (Simulation folds
## `bonus_effects` into its totals). Unlocks are permanent and survive prestige.


## Unlocks every badge whose condition now holds. Returns the newly unlocked definitions.
static func check(sim: Simulation) -> Array[AchievementDef]:
	var newly: Array[AchievementDef] = []
	var state: GameState = sim.state
	for badge: AchievementDef in sim.content.achievements:
		if state.achievements.has(badge.id):
			continue
		if Conditions.evaluate(badge.condition, state, sim.custom_conditions):
			state.achievements[badge.id] = true
			newly.append(badge)
	if not newly.is_empty():
		sim.mark_dirty()
	return newly


## Progress toward a badge in [0, 1] (1 when unlocked).
static func progress(sim: Simulation, badge: AchievementDef) -> float:
	if sim.state.achievements.has(badge.id):
		return 1.0
	return Conditions.progress(badge.condition, sim.state, sim.custom_conditions)


## Number of unlocked badges that exist in the content.
static func unlocked_count(state: GameState, content: ContentDB) -> int:
	var count: int = 0
	for badge: AchievementDef in content.achievements:
		if state.achievements.has(badge.id):
			count += 1
	return count


## Effects granted by the unlocked badges (one global_add per badge).
static func bonus_effects(state: GameState, content: ContentDB) -> Array[Dictionary]:
	var effects: Array[Dictionary] = []
	for badge_id: String in state.achievements:
		var badge: AchievementDef = content.achievement(badge_id)
		if badge != null and badge.bonus_pct > 0.0:
			effects.append({"type": "global_add", "amount": badge.bonus_pct / 100.0})
	return effects
