extends GutTest
## Without the native extension (desktop, CI) AppIcons is a silent no-op. With a fake iOS
## backend, only owned icons can be chosen; the choice reaches the system and the settings.

const ICON_ITEM: String = "icon_amber_crt"
const ICON_ID: String = "amber_crt"

var _saved_settings: GameSettings
var _saved_items: Dictionary[String, int]
## [method, args] of every call AppIcons made to the fake backend.
var _calls: Array[Array] = []
var _supported: bool = true


func before_each() -> void:
	_saved_settings = GameService.settings
	_saved_items = GameService.state.market_items.duplicate()
	GameService.settings = GameSettings.new()
	GameService.state.market_items.erase(ICON_ITEM)
	_calls.clear()
	_supported = true


func after_each() -> void:
	GameService.settings = _saved_settings
	GameService.state.market_items = _saved_items
	AppIcons.use_backend_for_tests(Callable())


func test_unavailable_without_the_extension() -> void:
	assert_false(AppIcons.available())
	assert_false(AppIcons.choose(""))
	assert_eq(AppIcons.current(), "")
	assert_string_contains(AppIcons.debug_line(), "unavailable")


func test_unavailable_when_the_system_has_no_alternate_icons() -> void:
	_supported = false
	AppIcons.use_backend_for_tests(_fake_ios)
	assert_false(AppIcons.available())


func test_only_owned_icons_can_be_chosen() -> void:
	AppIcons.use_backend_for_tests(_fake_ios)
	assert_true(AppIcons.available())
	assert_false(AppIcons.choose(ICON_ID), "not bought yet")
	assert_eq(_sets(), [] as Array[String])
	GameService.state.market_items[ICON_ITEM] = 1
	assert_true(AppIcons.choose(ICON_ID))
	assert_eq(GameService.settings.app_icon, ICON_ID)
	assert_eq(AppIcons.current(), ICON_ID)
	assert_true(AppIcons.choose(""), "the default is always available")
	assert_eq(GameService.settings.app_icon, "")
	assert_eq(_sets(), [ICON_ID, ""] as Array[String])


func test_an_icon_no_longer_owned_reads_as_the_default() -> void:
	AppIcons.use_backend_for_tests(_fake_ios)
	GameService.settings.app_icon = ICON_ID
	assert_eq(AppIcons.current(), "", "e.g. after importing a save without the icon")
	assert_string_contains(AppIcons.debug_line(), "app icon: default  refused 0")


func test_settings_list_the_owned_icons_and_mark_the_one_in_use() -> void:
	AppIcons.use_backend_for_tests(_fake_ios)
	GameService.state.market_items[ICON_ITEM] = 1
	AppIcons.choose(ICON_ID)
	var pane := SettingsPane.new()
	add_child_autofree(pane)
	pane.refresh()
	var texts: PackedStringArray = _texts(pane)
	var icon_name: String = tr("MKT_ICON_AMBER_CRT_NAME")
	assert_has(texts, tr("UI_SETTINGS_APP_ICON"))
	assert_has(texts, tr("UI_ICON_DEFAULT"))
	assert_has(texts, tr("UI_ICON_IN_USE").format({"name": icon_name}))
	assert_eq(pane.find_children("*", "TextureRect", true, false).size(), 2, "two previews")


func _texts(root: Node) -> PackedStringArray:
	var texts: PackedStringArray = []
	for node: Node in root.find_children("*", "Label", true, false):
		texts.append((node as Label).text)
	return texts


func _fake_ios(method: StringName, args: Array) -> Variant:
	_calls.append([method, args])
	match method:
		&"backend_kind":
			return AppIcons.BACKEND_IOS
		&"app_icons_supported":
			return 1 if _supported else 0
		&"app_icon_failures":
			return 0
	return null


## Names passed to set_app_icon, in order.
func _sets() -> Array[String]:
	var names: Array[String] = []
	for call: Array in _calls:
		if call[0] == &"set_app_icon":
			names.append(str((call[1] as Array)[0]))
	return names
