extends GutTest
## TapRow: taps fire, drags (scrolling) never do.

var _row: TapRow
var _taps: int = 0


func before_each() -> void:
	_taps = 0
	_row = UiBuild.list_button("ROW", func() -> void: _taps += 1)
	add_child_autofree(_row)
	_row.position = Vector2.ZERO
	_row.size = Vector2(400, 140)


func _press(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.global_position = at
	_row._gui_input(event)


func _move(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.global_position = at
	_row._gui_input(event)


func test_tap_fires() -> void:
	_press(Vector2(50, 50), true)
	_move(Vector2(60, 55))
	_press(Vector2(60, 55), false)
	assert_eq(_taps, 1)


func test_drag_does_not_fire() -> void:
	_press(Vector2(50, 50), true)
	_move(Vector2(50, 120))
	_move(Vector2(50, 40))
	_press(Vector2(50, 40), false)
	assert_eq(_taps, 0)


func test_rows_pass_input_to_the_scroll_container() -> void:
	assert_eq(_row.mouse_filter, Control.MOUSE_FILTER_PASS)
