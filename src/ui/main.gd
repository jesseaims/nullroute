extends Control
## Root scene: theme, settings, layout (top bar, screens, tab bar) and overlays (toasts, intrusion
## events, dialogs, boot, the wipe sequence), plus the screen effects (FxDirector).

const BADGE_INTERVAL_S: float = 0.5
## How long the Black Market "try" shows a theme.
const THEME_PREVIEW_S: float = 8.0

var _current_tab: String = ""
var _badge_s: float = 0.0
var _preview_theme: String = ""
var _preview_s: float = 0.0
var _screens: Dictionary[String, Control] = {}
var _welcome_back: WelcomeBack
var _load_failed: LoadFailedDialog
var _import: ImportDialog
var _licenses: LicensesDialog
var _wipe: WipeSequence
var _fx: FxDirector

@onready var _nav_bar: NavBar = %NavBar
@onready var _toast_layer: ToastLayer = %ToastLayer
@onready var _boot: BootSequence = %BootSequence
@onready var _event_overlay: EventOverlay = %EventOverlay
@onready var _backup_banner: BackupBanner = %BackupBanner
@onready var _exploits: ExploitsScreen = %ExploitsScreen
@onready var _more: MoreScreen = %MoreScreen


func _ready() -> void:
	_apply_settings()
	_add_dialogs()
	_wipe = WipeSequence.new()
	add_child(_wipe)
	move_child(_wipe, _toast_layer.get_index())
	_fx = FxDirector.new(self, %Rain, %SafeArea)
	add_child(_fx)
	_mark_interactive.call_deferred()
	_screens = {
		Disclosure.TAB_TERMINAL: %TerminalScreen,
		Disclosure.TAB_RIGS: %RigsScreen,
		Disclosure.TAB_UPGRADES: %UpgradesScreen,
		Disclosure.TAB_OPS: %OpsScreen,
		Disclosure.TAB_EXPLOITS: _exploits,
		Disclosure.TAB_MORE: _more,
	}
	_nav_bar.tab_selected.connect(_on_tab_selected)
	Events.settings_changed.connect(_apply_settings)
	Events.theme_changed.connect(_end_theme_preview)
	Events.theme_preview_requested.connect(_start_theme_preview)
	Events.operation_finished.connect(_on_operation_finished)
	%OpsScreen.market_requested.connect(open_market)
	%TopBar.currencies_tapped.connect(open_market)
	Events.theme_unlocked.connect(_on_theme_unlocked)
	Events.badge_unlocked.connect(_on_badge_unlocked)
	Events.prestiged.connect(_on_prestiged)
	Events.singularity_performed.connect(_on_singularity)
	Events.singularity_ready.connect(func() -> void: _toast(tr("TOAST_SINGULARITY_READY")))
	_event_overlay.caught.connect(_on_event_caught)
	_more.import_requested.connect(_import.start)
	_more.licenses_requested.connect(_licenses.open)
	_more.toast_requested.connect(_toast)
	_backup_banner.toast_requested.connect(_toast)
	_load_failed.import_requested.connect(_import.start)
	Events.backup_reminder_due.connect(_backup_banner.present)
	Events.tab_unlocked.connect(_on_tab_unlocked)
	Events.state_replaced.connect(_on_state_replaced)
	Events.offline_progress.connect(_on_offline_progress)
	Events.save_failed.connect(_on_save_failed)
	Events.save_recovered.connect(_on_save_recovered)
	Events.save_load_failed.connect(func(_report: Dictionary) -> void: _load_failed.open())
	_on_state_replaced()
	_show_startup_notices()
	if Disclosure.boot_done(GameService.state):
		_log_session()
	else:
		_boot.finished.connect(_on_boot_finished, CONNECT_ONE_SHOT)
		_boot.play()


func _process(delta: float) -> void:
	_badge_s += delta
	if _badge_s >= BADGE_INTERVAL_S:
		_badge_s = 0.0
		_nav_bar.set_badge(
			Disclosure.TAB_UPGRADES, Advisor.affordable_upgrade_count(GameService.sim)
		)
		_nav_bar.set_badge(
			Disclosure.TAB_OPS, Operations.finished_count(GameService.state, GameService.now_unix())
		)
	if not _preview_theme.is_empty():
		_preview_s -= delta
		if _preview_s <= 0.0:
			_end_theme_preview()


## Applies GameService.settings: language, number notation, theme (the equipped or previewed
## palette, text size, contrast) and Battery Saver.
func _apply_settings() -> void:
	var settings: GameSettings = GameService.settings
	TranslationServer.set_locale(settings.resolved_language(OS.get_locale_language()))
	UiFormat.mode = settings.number_mode()
	var theme_id: String = _preview_theme
	if theme_id.is_empty():
		theme_id = BlackMarket.active_theme(GameService.state, GameService.content)
	var base: Dictionary = GameService.content.themes[theme_id]["colors"]
	var colors: Dictionary = ThemeBuilder.palette(base, settings.high_contrast)
	ThemeBuilder.current_colors = colors
	theme = ThemeBuilder.build(colors, ThemeBuilder.TEXT_SCALES.get(settings.text_size, 1.0))
	Engine.max_fps = settings.target_fps()
	OS.low_processor_usage_mode = settings.low_processor_mode()


func _notification(what: int) -> void:
	# The preview timer only runs while frames are drawn: end it when the app is left, so a
	# tried theme never looks equipped when the player comes back.
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if not _preview_theme.is_empty():
				_end_theme_preview()


func _start_theme_preview(theme_id: String) -> void:
	if not GameService.content.themes.has(theme_id):
		return
	_preview_theme = theme_id
	_preview_s = THEME_PREVIEW_S
	Events.settings_changed.emit()
	_toast(tr("TOAST_THEME_PREVIEW").format({"seconds": roundi(THEME_PREVIEW_S)}))


## Shows MORE → MARKET (only once the Black Market is unlocked, together with OPS).
func open_market() -> void:
	var state: GameState = GameService.state
	if not Disclosure.is_unlocked(state, Disclosure.TAB_OPS):
		return
	if not Disclosure.is_unlocked(state, Disclosure.TAB_MORE):
		return
	_show_tab(Disclosure.TAB_MORE)
	_more.show_pane(MoreScreen.PANE_MARKET)


## Ends a "try" preview and redraws with the equipped theme (also after a purchase or equip).
func _end_theme_preview() -> void:
	_preview_theme = ""
	Events.settings_changed.emit()


func _add_dialogs() -> void:
	_welcome_back = WelcomeBack.new()
	_load_failed = LoadFailedDialog.new()
	_import = ImportDialog.new()
	_licenses = LicensesDialog.new()
	var dialogs: Array[Control] = [_welcome_back, _load_failed, _import, _licenses]
	for dialog: Control in dialogs:
		add_child(dialog)
		move_child(dialog, _toast_layer.get_index())


func _toast(text: String) -> void:
	_toast_layer.show_toast(text)


func _show_tab(tab: String) -> void:
	_current_tab = tab
	for key: String in _screens:
		_screens[key].visible = key == tab
	_nav_bar.select(tab)


func _on_tab_selected(tab: String) -> void:
	if tab == _current_tab:
		# Tapping MORE again goes back to its menu (as a tab bar pops to the root on iOS).
		if tab == Disclosure.TAB_MORE:
			_more.show_menu()
		return
	Audio.play_ui()
	_show_tab(tab)
	SaveManager.save_now("tab")


func _on_tab_unlocked(tab: String) -> void:
	_nav_bar.set_tabs(Disclosure.unlocked_tabs(GameService.state))
	_nav_bar.select(_current_tab)
	_toast_layer.show_toast(tr("TOAST_TAB_UNLOCKED").format({"tab": tr(GameService.tab_key(tab))}))


func _on_state_replaced() -> void:
	_end_theme_preview()
	_nav_bar.set_tabs(Disclosure.unlocked_tabs(GameService.state))
	_show_tab(Disclosure.TAB_TERMINAL)


func _on_offline_progress(report: Dictionary) -> void:
	var gain: BigNum = report["gain"]
	if gain.is_zero():
		return
	var minimum: float = GameService.content.balance.get_float("ui.welcome_back_min_s")
	if float(report["elapsed_s"]) >= minimum and str(report.get("origin", "")) != "debug":
		_welcome_back.show_report(report)
	else:
		_toast_layer.show_toast(tr("TOAST_OFFLINE").format({"gain": UiFormat.big(gain)}))


func _on_badge_unlocked(badge_id: String) -> void:
	var badge: AchievementDef = GameService.content.achievement(badge_id)
	var name: String = UiFormat.badge_name(badge, GameService.content)
	_toast(tr("TOAST_BADGE").format({"name": name, "pct": roundi(badge.bonus_pct)}))


func _on_operation_finished(target_id: String) -> void:
	var target: OperationDef = GameService.content.operation(target_id)
	if target != null:
		_toast(tr("TOAST_OP_FINISHED").format({"target": tr(target.name_key)}))


func _on_theme_unlocked(theme_id: String) -> void:
	var name_key: String = str(GameService.content.themes[theme_id]["name_key"])
	_toast(tr("TOAST_THEME_UNLOCKED").format({"theme": tr(name_key)}))


func _on_prestiged(zero_days: int) -> void:
	_toast(tr("TOAST_PRESTIGE").format({"count": zero_days}))
	_wipe.play(zero_days)


func _on_singularity(kernel_fragments: int) -> void:
	_toast(tr("TOAST_SINGULARITY").format({"count": kernel_fragments}))
	_wipe.play(kernel_fragments, WipeSequence.SINGULARITY_LINES)


func _on_event_caught(_report: Dictionary) -> void:
	var entries: Array[Dictionary] = GameService.console.entries()
	if not entries.is_empty():
		_toast(UiFormat.console_line(entries[entries.size() - 1]))


func _on_save_failed(message: String) -> void:
	_toast_layer.show_toast(
		tr("TOAST_SAVE_FAILED").format({"error": message}), ThemeBuilder.WARNING_LABEL
	)


func _on_save_recovered(source: String) -> void:
	_toast_layer.show_toast(
		tr("TOAST_SAVE_RECOVERED").format({"file": source}), ThemeBuilder.WARNING_LABEL
	)


## Load and offline results happen before this scene exists: show them now.
func _show_startup_notices() -> void:
	if SaveManager.load_blocked:
		_load_failed.open()
		return
	var flags: Dictionary = GameService.state.flags
	if BackupReminder.should_show(flags, SaveManager.now_unix(), GameService.content.balance):
		_backup_banner.present()
	var source: String = str(SaveManager.last_load_report.get("source", ""))
	if source.begins_with("save.") and source != SaveStore.SAVE_FILE:
		_on_save_recovered(source)
	if not SaveManager.last_offline_report.is_empty():
		_on_offline_progress(SaveManager.last_offline_report)


func _on_boot_finished() -> void:
	Disclosure.mark_boot_done(GameService.state)
	_log_session()
	SaveManager.save_now("boot")


func _mark_interactive() -> void:
	if GameService.startup_ms == 0:
		GameService.startup_ms = Time.get_ticks_msec()


func _log_session() -> void:
	GameService.log_line("LOG_SESSION", {"rate": GameService.sim.rate()})
