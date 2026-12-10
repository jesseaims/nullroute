extends GutTest

const NOW: int = 1765300000
const HOUR: float = 3600.0

var _sim: Simulation


func before_each() -> void:
	_sim = Simulation.new(TestContent.economy_db(), GameState.new())


func _ids(reminders: Array[Dictionary]) -> Array[String]:
	var ids: Array[String] = []
	for reminder: Dictionary in reminders:
		ids.append(str(reminder["id"]))
	return ids


func _produce() -> void:
	_sim.state.generators["beta"] = 1
	_sim.mark_dirty()


func _operation(started: int, ends: int) -> void:
	(
		_sim
		. state
		. operations
		. append(
			{
				"target": "alpha_corp",
				"tier": 0,
				"started_at_unix": started,
				"ends_at_unix": ends,
				"announced": false,
			}
		)
	)


func test_nothing_producing_only_the_comeback() -> void:
	var reminders: Array[Dictionary] = Reminders.plan(_sim, NOW)
	assert_eq(_ids(reminders), [Reminders.ID_COMEBACK] as Array[String])
	assert_almost_eq(float(reminders[0]["delay_s"]), 24.0 * HOUR, 1e-6)
	assert_eq(reminders[0]["title_key"], "NOTIF_COMEBACK_TITLE")


func test_offline_cap_then_comeback() -> void:
	_produce()
	var reminders: Array[Dictionary] = Reminders.plan(_sim, NOW)
	assert_eq(_ids(reminders), [Reminders.ID_OFFLINE_CAP, Reminders.ID_COMEBACK] as Array[String])
	assert_almost_eq(float(reminders[0]["delay_s"]), 4.0 * HOUR, 1e-6)
	assert_eq(reminders[0]["args"], {"cap": "4"})
	assert_eq(reminders[0]["body_key"], "NOTIF_CAP_BODY")


func test_cap_effects_move_the_offline_reminder() -> void:
	_produce()
	_sim.state.exploits["x_root"] = true
	_sim.state.exploits["x_child"] = true
	_sim.mark_dirty()
	var reminders: Array[Dictionary] = Reminders.plan(_sim, NOW)
	assert_almost_eq(float(reminders[0]["delay_s"]), 8.0 * HOUR, 1e-6)
	assert_eq(reminders[0]["args"], {"cap": "8"})


func test_comeback_merges_into_a_cap_reminder_close_to_it() -> void:
	var balance: Dictionary = TestContent.BALANCE.duplicate(true)
	balance["notifications"]["comeback_h"] = 4.5
	var content: ContentDB = ContentDB.from_data(
		TestContent.generators(), TestContent.upgrades(), balance
	)
	_sim = Simulation.new(content, GameState.new())
	_produce()
	assert_eq(_ids(Reminders.plan(_sim, NOW)), [Reminders.ID_OFFLINE_CAP] as Array[String])


func test_one_reminder_per_running_operation_in_firing_order() -> void:
	_operation(NOW - 100, NOW + 2.0 * HOUR)
	_operation(NOW - 100, NOW + 600)
	var reminders: Array[Dictionary] = Reminders.plan(_sim, NOW)
	assert_eq(
		_ids(reminders),
		["operation_1", "operation_0", Reminders.ID_COMEBACK] as Array[String],
	)
	assert_almost_eq(float(reminders[0]["delay_s"]), 600.0, 1e-6)
	assert_eq(reminders[0]["args"], {"target_key": "OPS_ALPHA_CORP_NAME"})
	assert_eq(reminders[0]["title_key"], "NOTIF_OP_TITLE")


func test_finished_or_imminent_operations_are_skipped() -> void:
	_operation(NOW - 500, NOW - 1)
	_operation(NOW - 500, NOW + 30)
	_sim.state.operations.append(
		{"target": "nope", "started_at_unix": NOW, "ends_at_unix": NOW + 900}
	)
	assert_eq(_ids(Reminders.plan(_sim, NOW)), [Reminders.ID_COMEBACK] as Array[String])
