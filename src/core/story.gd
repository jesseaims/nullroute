class_name Story
extends RefCounted
## Story beats (brief 4.15): one-line console messages shown once when a condition first holds.
## Seen beats are stored in GameState.flags[FLAG_SEEN].

const FLAG_SEEN: String = "story_seen"


## Records every beat whose condition now holds and returns the new ones in data order.
##
## The first check on a save that never had story beats (a pre-Phase-5 save far into the game)
## marks every beat already earned as seen and returns only the last of them, so the console is
## not flooded.
static func check(state: GameState, content: ContentDB) -> Array[StoryBeatDef]:
	var first_check: bool = not state.flags.has(FLAG_SEEN)
	var seen: Array = _seen(state)
	var fresh: Array[StoryBeatDef] = []
	for beat: StoryBeatDef in content.story:
		if seen.has(beat.id) or not Conditions.evaluate(beat.condition, state):
			continue
		seen.append(beat.id)
		fresh.append(beat)
	state.flags[FLAG_SEEN] = seen
	if first_check and fresh.size() > 1:
		var last: StoryBeatDef = fresh[fresh.size() - 1]
		fresh.clear()
		fresh.append(last)
	return fresh


## True when the beat `beat_id` was already shown.
static func is_seen(state: GameState, beat_id: String) -> bool:
	return _seen(state).has(beat_id)


static func _seen(state: GameState) -> Array:
	var raw: Variant = state.flags.get(FLAG_SEEN, [])
	var out: Array = []
	if typeof(raw) == TYPE_ARRAY:
		for item: Variant in raw as Array:
			out.append(str(item))
	return out
