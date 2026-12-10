extends GutTest
## Phase 4 acceptance: a full prestige cycle through GameService and SaveManager, persisting
## across a simulated restart. Runs on a scratch directory (never the real save).

const DIR: String = "user://gut_prestige_cycle"

var _old_store: SaveStore
var _old_legacy: String
var _old_state: GameState
var _old_settings: GameSettings


func before_each() -> void:
	_wipe(DIR)
	_old_store = SaveManager.store
	_old_legacy = SaveManager.legacy_skeleton_path
	_old_state = GameService.state
	_old_settings = GameService.settings
	SaveManager.store = SaveStore.new(DIR)
	SaveManager.legacy_skeleton_path = DIR.path_join("no_legacy.json")
	SaveManager.enabled = true
	SaveManager.load_blocked = false
	SaveManager.load_game()


func after_each() -> void:
	SaveManager.store = _old_store
	SaveManager.legacy_skeleton_path = _old_legacy
	GameService.settings = _old_settings
	GameService.replace_state(_old_state)
	_wipe(DIR)


func _wipe(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for file_name: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file_name))
	for sub: String in DirAccess.get_directories_at(path):
		_wipe(path.path_join(sub))
	DirAccess.remove_absolute(path)


func _restart() -> void:
	GameService.replace_state(GameState.new())
	SaveManager.load_game()


func test_full_prestige_cycle_persists_across_restart() -> void:
	watch_signals(Events)
	GameService.state.generators["burner_laptop"] = 10
	GameService.debug_add_hashes(BigNum.from_float(4e12))
	GameService.check_discoveries()
	assert_signal_emitted(Events, "prestige_ready")
	assert_true(Disclosure.is_unlocked(GameService.state, Disclosure.TAB_EXPLOITS))
	assert_eq(GameService.prestige(), 2)
	assert_eq(SaveManager.last_save_reason, "prestige")
	assert_true(GameService.buy_exploit("bf_01"))
	assert_eq(SaveManager.last_save_reason, "exploit")
	_restart()
	var state: GameState = GameService.state
	assert_eq(state.prestiges, 1)
	assert_eq(state.zero_days, 1)
	assert_true(state.exploits.has("bf_01"))
	assert_eq(state.owned("burner_laptop"), 0)
	assert_true(Disclosure.is_unlocked(state, Disclosure.TAB_EXPLOITS))
	assert_almost_eq(GameService.sim.totals().global_mult, 1.1, 1e-9)
	assert_false(Prestige.can_prestige(GameService.sim), "new run starts from zero")


func test_badges_persist_and_raise_production() -> void:
	GameService.state.generators["burner_laptop"] = 1
	GameService.sim.mark_dirty()
	GameService.check_discoveries()
	assert_true(GameService.state.achievements.has("rig_burner_laptop_1"))
	SaveManager.save_now("test")
	_restart()
	assert_true(GameService.state.achievements.has("rig_burner_laptop_1"))
	assert_gt(GameService.sim.totals().global_add, 0.0)


func test_catching_an_event_through_the_service() -> void:
	Disclosure.mark_boot_done(GameService.state)
	GameService.state.generators["burner_laptop"] = 5
	GameService.sim.mark_dirty()
	GameService.debug_trigger_event()
	GameService._tick_events(0.1)
	assert_true(GameService.director.has_active())
	GameService.set_event_blocker("test_modal", true)
	assert_false(GameService.can_spawn_events())
	GameService.set_event_blocker("test_modal", false)
	var report: Dictionary = GameService.catch_event()
	assert_true(report.has("reward"))
	assert_eq(GameService.state.events_caught, 1)


func test_settings_persist_apart_from_the_save() -> void:
	var settings := GameSettings.new()
	settings.language = "it"
	settings.reduce_motion = true
	GameService.apply_settings(settings)
	GameService.settings = GameSettings.new()
	SaveManager.load_settings()
	assert_eq(GameService.settings.language, "it")
	assert_true(GameService.settings.reduce_motion)


func test_singularity_cycle_persists_across_restart() -> void:
	watch_signals(Events)
	var state: GameState = GameService.state
	state.zd_earned_cycle = 299
	state.zero_days = 20
	state.exploits["bf_01"] = true
	GameService.check_discoveries()
	assert_signal_not_emitted(Events, "singularity_ready")
	state.zd_earned_cycle = 300
	GameService.check_discoveries()
	assert_signal_emitted(Events, "singularity_ready")
	assert_eq(GameService.singularity(), 3)
	assert_signal_emitted_with_parameters(Events, "singularity_performed", [3])
	assert_eq(SaveManager.last_save_reason, "singularity")
	assert_true(GameService.buy_exploit("k_01"))
	_restart()
	state = GameService.state
	assert_eq(state.singularities, 1)
	assert_eq(state.kernel_fragments, 2)
	assert_eq(state.zero_days, 0)
	assert_eq(state.zd_earned_cycle, 0)
	assert_true(state.exploits.is_empty())
	assert_true(state.kernel_modules.has("k_01"))
	assert_almost_eq(GameService.sim.totals().global_mult, 2.0, 1e-9)
	assert_true(Singularity.discovered(state))


func test_old_save_backfills_the_cycle_on_load() -> void:
	var state := GameState.new()
	state.zero_days = 5
	state.exploits["bf_01"] = true
	state.exploits["bf_02"] = true
	state.zd_earned_cycle = -1
	GameService.replace_state(state)
	assert_eq(GameService.state.zd_earned_cycle, 8, "5 unspent + 1 + 2 spent")
