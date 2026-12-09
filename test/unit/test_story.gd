extends GutTest

var _content: ContentDB
var _state: GameState


func before_each() -> void:
	_content = TestContent.economy_db()
	_state = GameState.new()
	assert_true(_content.is_valid(), str(_content.errors))


func _ids(beats: Array[StoryBeatDef]) -> Array[String]:
	var out: Array[String] = []
	for beat: StoryBeatDef in beats:
		out.append(beat.id)
	return out


func test_beats_fire_once_in_order() -> void:
	assert_eq(_ids(Story.check(_state, _content)), [] as Array[String])
	_state.taps_total = 1
	assert_eq(_ids(Story.check(_state, _content)), ["tap_1"] as Array[String])
	assert_eq(_ids(Story.check(_state, _content)), [] as Array[String])
	_state.taps_total = 10
	_state.generators["alpha"] = 1
	assert_eq(_ids(Story.check(_state, _content)), ["tap_10", "alpha_1"] as Array[String])
	assert_true(Story.is_seen(_state, "tap_10"))


func test_first_check_on_an_old_save_shows_only_the_latest_beat() -> void:
	_state.taps_total = 50
	_state.generators["alpha"] = 3
	assert_eq(_ids(Story.check(_state, _content)), ["alpha_1"] as Array[String])
	assert_true(Story.is_seen(_state, "tap_1"))
	assert_true(Story.is_seen(_state, "tap_10"))
	assert_eq(_ids(Story.check(_state, _content)), [] as Array[String])


func test_seen_beats_survive_a_save_round_trip() -> void:
	_state.taps_total = 1
	Story.check(_state, _content)
	var restored: GameState = SaveCodec.state_from_dict(SaveCodec.state_to_dict(_state))
	assert_true(Story.is_seen(restored, "tap_1"))
	assert_eq(_ids(Story.check(restored, _content)), [] as Array[String])
