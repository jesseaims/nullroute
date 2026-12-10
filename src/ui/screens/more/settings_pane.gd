class_name SettingsPane
extends VBoxContainer
## Settings (brief 8.3): language, numbers, text size, accessibility, battery saver, audio
## volumes, haptics, CRT intensity and effect toggles, notifications and the app icon (iOS),
## save export/import/reset, version, credits and the repository link.

signal import_requested
signal licenses_requested
signal toast_requested(text: String)

const REPO_URL: String = "https://github.com/jesseaims/nullroute"
## Volume steps for the - / + rows (10%).
const VOLUME_LEVELS: Array[float] = [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]
## CRT intensity steps for the - / + row (20%).
const CRT_LEVELS: Array[float] = [0.0, 0.2, 0.4, 0.6, 0.8, 1.0]
## Width of a level row's text compared with each of its - / + buttons.
const LEVEL_TEXT_RATIO: float = 3.0
## Side of the icon previews in the App icon section (the height of a list row).
const ICON_PREVIEW_SIDE: float = UiBuild.TOUCH_HEIGHT

var _rows: VBoxContainer
var _reset_hold: HoldButton


func _ready() -> void:
	add_theme_constant_override("separation", 16)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 16)
	add_child(_rows)
	Events.settings_changed.connect(refresh, CONNECT_DEFERRED)
	Notifier.permission_changed.connect(refresh, CONNECT_DEFERRED)


## Rebuilds every row from the current settings.
func refresh() -> void:
	UiBuild.clear(_rows)
	var settings: GameSettings = GameService.settings
	_header("UI_SETTINGS_GENERAL")
	_choice("UI_SET_LANGUAGE", _language_label(settings.language), _cycle_language)
	_choice("UI_SET_NUMBERS", _number_label(settings.number_format), _cycle_numbers)
	_choice("UI_SET_TEXT_SIZE", settings.text_size.to_upper(), _cycle_text_size)
	_header("UI_SETTINGS_ACCESSIBILITY")
	_toggle("UI_SET_REDUCE_MOTION", "reduce_motion")
	_toggle("UI_SET_HIGH_CONTRAST", "high_contrast")
	_toggle("UI_SET_BATTERY_SAVER", "battery_saver")
	_header("UI_SETTINGS_AUDIO")
	_level("UI_SET_MASTER", "master_volume", VOLUME_LEVELS)
	_level("UI_SET_SFX", "sfx_volume", VOLUME_LEVELS)
	_level("UI_SET_MUSIC", "music_volume", VOLUME_LEVELS)
	_toggle("UI_SET_MUTE", "muted")
	_choice("UI_SET_HAPTICS", _haptics_label(settings.haptics), _cycle_haptics)
	_header("UI_SETTINGS_EFFECTS")
	_level("UI_SET_CRT", "crt_intensity", CRT_LEVELS)
	for effect: String in GameSettings.EFFECTS:
		_effect_toggle(effect)
	_rows.add_child(UiBuild.label(tr("UI_FX_NOTE"), ThemeBuilder.DIM_LABEL))
	if Notifier.available():
		_notifications(settings.notifications)
	if AppIcons.available():
		_app_icons()
	_header("UI_SETTINGS_SAVE")
	_rows.add_child(UiBuild.list_button(tr("UI_EXPORT"), _on_export))
	(_rows.get_child(_rows.get_child_count() - 1) as TapRow).set_style(TapRow.Style.PRIMARY)
	_rows.add_child(UiBuild.list_button(tr("UI_IMPORT"), func() -> void: import_requested.emit()))
	_rows.add_child(UiBuild.list_button(tr("UI_RESET"), _on_reset, true))
	_reset_hold = UiBuild.hold_button(tr("UI_RESET_HOLD"), _on_reset_confirmed)
	_reset_hold.hold_time_s = 3.0
	_reset_hold.hide()
	_rows.add_child(_reset_hold)
	_header("UI_SETTINGS_ABOUT")
	var commit: String = str(ProjectSettings.get_setting("nullroute/build/commit", "dev"))
	var version: String = str(ProjectSettings.get_setting("application/config/version", ""))
	var about: Dictionary = {"version": version, "build": commit}
	_rows.add_child(UiBuild.label(tr("UI_ABOUT_VERSION").format(about)))
	_rows.add_child(UiBuild.label(tr("UI_CREDITS_TEXT"), ThemeBuilder.DIM_LABEL))
	for link: Array in [
		["UI_LICENSES", func() -> void: licenses_requested.emit()],
		["UI_OPEN_REPO", func() -> void: OS.shell_open(REPO_URL)],
	]:
		var row: TapRow = UiBuild.list_button(tr(str(link[0])), link[1] as Callable)
		row.set_style(TapRow.Style.GHOST)
		_rows.add_child(row)


func _header(key: String) -> void:
	_rows.add_child(UiBuild.label(tr(key), ThemeBuilder.HEADER_LABEL))


## A "Name          value" row; tapping it cycles the value. `lit` shows the value in the accent
## color (a switch that is on).
func _choice(key: String, value: String, on_press: Callable, lit: bool = false) -> void:
	_rows.add_child(_value_row(tr(key), value, on_press, lit))


func _value_row(label: String, value: String, on_press: Callable, lit: bool = false) -> TapRow:
	var row: TapRow = UiBuild.list_button("", on_press)
	row.set_label_value(label, value, lit)
	return row


func _toggle(key: String, property: String) -> void:
	var on: bool = bool(GameService.settings.get(property))
	_choice(key, _on_off(on), func() -> void: _change(property, not on), on)


## A "-  Name: 60%  +" row stepping through [param levels] (ascending).
func _level(key: String, property: String, levels: Array[float]) -> void:
	var value: float = float(GameService.settings.get(property))
	var lower: float = levels[0]
	var higher: float = levels[levels.size() - 1]
	for level: float in levels:
		if level < value - 0.01:
			lower = level
		if level > value + 0.01 and higher > level - 0.001:
			higher = level
	var text: Label = UiBuild.label(
		"%s  %d%%" % [tr(key), roundi(value * 100.0)], ThemeBuilder.STRONG_LABEL, true
	)
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var minus: TapRow = UiBuild.list_button("-", func() -> void: _change(property, lower))
	var plus: TapRow = UiBuild.list_button("+", func() -> void: _change(property, higher))
	minus.set_style(TapRow.Style.GHOST if value > levels[0] + 0.001 else TapRow.Style.OFF)
	plus.set_style(
		TapRow.Style.GHOST if value < levels[levels.size() - 1] - 0.001 else TapRow.Style.OFF
	)
	_rows.add_child(UiBuild.row([minus, text, plus] as Array[Control]))
	text.size_flags_stretch_ratio = LEVEL_TEXT_RATIO


func _effect_toggle(effect: String) -> void:
	var on: bool = GameService.settings.effects.get(effect, true)
	var on_press: Callable = func() -> void:
		var copy: GameSettings = _copy()
		copy.effects[effect] = not on
		GameService.apply_settings(copy)
	_rows.add_child(_value_row(tr(_effect_key(effect)), _on_off(on), on_press, on))


func _notifications(on: bool) -> void:
	_header("UI_SETTINGS_NOTIFICATIONS")
	var on_press: Callable = func() -> void:
		if not on:
			Notifier.request_permission()
		_change("notifications", not on)
	_rows.add_child(_value_row(tr("UI_SET_NOTIFICATIONS"), _on_off(on), on_press, on))
	_rows.add_child(UiBuild.label(tr("UI_NOTIF_HINT"), ThemeBuilder.DIM_LABEL))
	if on and Notifier.permission() == Notifier.PERMISSION_DENIED:
		_rows.add_child(UiBuild.label(tr("UI_NOTIF_DENIED"), ThemeBuilder.WARNING_LABEL))


## One row per owned icon (the default first): a preview and a button that switches to it.
func _app_icons() -> void:
	_header("UI_SETTINGS_APP_ICON")
	var in_use: String = AppIcons.current()
	_icon_row("", tr("UI_ICON_DEFAULT"), in_use)
	for item: MarketItemDef in BlackMarket.owned_icons(GameService.state, GameService.content):
		_icon_row(item.icon, tr(item.name_key), in_use)
	_rows.add_child(UiBuild.label(tr("UI_ICON_HINT"), ThemeBuilder.DIM_LABEL))


func _icon_row(icon_id: String, icon_name: String, in_use: String) -> void:
	var text: String = icon_name
	if icon_id == in_use:
		text = tr("UI_ICON_IN_USE").format({"name": icon_name})
	var button: TapRow = UiBuild.list_button(text, func() -> void: AppIcons.choose(icon_id))
	if icon_id == in_use:
		button.set_style(TapRow.Style.SELECTED)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 20)
	line.add_child(UiBuild.app_icon_preview(icon_id, ICON_PREVIEW_SIDE))
	line.add_child(button)
	_rows.add_child(line)


func _change(property: String, value: Variant) -> void:
	var copy: GameSettings = _copy()
	copy.set(property, value)
	GameService.apply_settings(copy)


func _copy() -> GameSettings:
	return GameSettings.from_dict(GameService.settings.to_dict())


func _cycle_language() -> void:
	_change("language", GameSettings.cycle(GameSettings.LANGUAGES, GameService.settings.language))


func _cycle_numbers() -> void:
	var current: String = GameService.settings.number_format
	_change("number_format", GameSettings.cycle(GameSettings.NUMBER_FORMATS, current))


func _cycle_text_size() -> void:
	_change(
		"text_size", GameSettings.cycle(GameSettings.TEXT_SIZES, GameService.settings.text_size)
	)


func _cycle_haptics() -> void:
	_change("haptics", GameSettings.cycle(GameSettings.HAPTICS, GameService.settings.haptics))


func _on_export() -> void:
	var text: String = SaveManager.export_save()
	DisplayServer.clipboard_set(text)
	toast_requested.emit(tr("TOAST_EXPORTED").format({"size": text.length()}))


func _on_reset() -> void:
	_reset_hold.show()


func _on_reset_confirmed() -> void:
	SaveManager.start_fresh_confirmed()
	toast_requested.emit(tr("TOAST_RESET_DONE"))


func _on_off(on: bool) -> String:
	return tr("UI_ON") if on else tr("UI_OFF")


func _language_label(language: String) -> String:
	match language:
		"en":
			return tr("UI_LANG_EN")
		"it":
			return tr("UI_LANG_IT")
	return tr("UI_LANG_AUTO")


func _number_label(number_format: String) -> String:
	match number_format:
		"scientific":
			return tr("UI_NUM_SCIENTIFIC")
		"engineering":
			return tr("UI_NUM_ENGINEERING")
	return tr("UI_NUM_SHORT")


func _haptics_label(haptics: String) -> String:
	match haptics:
		"off":
			return tr("UI_HAPTICS_OFF")
		"low":
			return tr("UI_HAPTICS_LOW")
	return tr("UI_HAPTICS_NORMAL")


static func _effect_key(effect: String) -> String:
	match effect:
		"scanlines":
			return "UI_FX_SCANLINES"
		"curvature":
			return "UI_FX_CURVATURE"
		"chromatic":
			return "UI_FX_CHROMATIC"
		"flicker":
			return "UI_FX_FLICKER"
		"glitch":
			return "UI_FX_GLITCH"
	return "UI_FX_RAIN"
