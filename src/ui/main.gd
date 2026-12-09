extends Control
## Root scene: theme, language, layout (top bar, screens, tab bar) and overlays (toasts, boot).

const SUPPORTED_LANGUAGES: PackedStringArray = ["en", "it"]
const FALLBACK_LANGUAGE: String = "en"
const BADGE_INTERVAL_S: float = 0.5

var _current_tab: String = ""
var _badge_s: float = 0.0
var _screens: Dictionary[String, Control] = {}

@onready var _nav_bar: NavBar = %NavBar
@onready var _toast_layer: ToastLayer = %ToastLayer
@onready var _boot: BootSequence = %BootSequence


func _ready() -> void:
	_apply_language()
	var colors: Dictionary = GameService.content.themes[ContentDB.DEFAULT_THEME]["colors"]
	theme = ThemeBuilder.build(colors)
	_screens = {
		Disclosure.TAB_TERMINAL: %TerminalScreen,
		Disclosure.TAB_RIGS: %RigsScreen,
		Disclosure.TAB_UPGRADES: %UpgradesScreen,
	}
	_nav_bar.tab_selected.connect(_on_tab_selected)
	Events.tab_unlocked.connect(_on_tab_unlocked)
	Events.state_replaced.connect(_on_state_replaced)
	Events.offline_progress.connect(_on_offline_progress)
	Events.save_failed.connect(_on_save_failed)
	Events.save_recovered.connect(_on_save_recovered)
	Events.save_load_failed.connect(func(_report: Dictionary) -> void: _warn_load_failed())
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


func _apply_language() -> void:
	var language: String = OS.get_locale_language()
	if not SUPPORTED_LANGUAGES.has(language):
		language = FALLBACK_LANGUAGE
	TranslationServer.set_locale(language)


func _show_tab(tab: String) -> void:
	_current_tab = tab
	for key: String in _screens:
		_screens[key].visible = key == tab
	_nav_bar.select(tab)


func _on_tab_selected(tab: String) -> void:
	if tab == _current_tab:
		return
	_show_tab(tab)
	SaveManager.save_now("tab")


func _on_tab_unlocked(tab: String) -> void:
	_nav_bar.set_tabs(Disclosure.unlocked_tabs(GameService.state))
	_nav_bar.select(_current_tab)
	_toast_layer.show_toast(tr("TOAST_TAB_UNLOCKED").format({"tab": tr(GameService.tab_key(tab))}))


func _on_state_replaced() -> void:
	_nav_bar.set_tabs(Disclosure.unlocked_tabs(GameService.state))
	_show_tab(Disclosure.TAB_TERMINAL)


func _on_offline_progress(report: Dictionary) -> void:
	var gain: BigNum = report["gain"]
	if not gain.is_zero():
		_toast_layer.show_toast(tr("TOAST_OFFLINE").format({"gain": UiFormat.big(gain)}))


func _on_save_failed(message: String) -> void:
	_toast_layer.show_toast(
		tr("TOAST_SAVE_FAILED").format({"error": message}), ThemeBuilder.WARNING_LABEL
	)


func _on_save_recovered(source: String) -> void:
	_toast_layer.show_toast(
		tr("TOAST_SAVE_RECOVERED").format({"file": source}), ThemeBuilder.WARNING_LABEL
	)


func _warn_load_failed() -> void:
	_toast_layer.show_toast(tr("TOAST_LOAD_FAILED"), ThemeBuilder.WARNING_LABEL)


## Load and offline results happen before this scene exists: show them now.
func _show_startup_notices() -> void:
	if SaveManager.load_blocked:
		_warn_load_failed()
		return
	var source: String = str(SaveManager.last_load_report.get("source", ""))
	if source.begins_with("save.") and source != SaveStore.SAVE_FILE:
		_on_save_recovered(source)
	if not SaveManager.last_offline_report.is_empty():
		_on_offline_progress(SaveManager.last_offline_report)


func _on_boot_finished() -> void:
	Disclosure.mark_boot_done(GameService.state)
	_log_session()
	SaveManager.save_now("boot")


func _log_session() -> void:
	GameService.log_line("LOG_SESSION", {"rate": GameService.sim.rate()})
