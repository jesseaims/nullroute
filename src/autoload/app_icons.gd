extends Node
## Alternate home-screen icons (Phase 8.4) through the NullrouteNative extension (native/). The
## icons are icon items of the Black Market; the one in use is GameSettings.app_icon ("" is the
## default) and the system keeps it too. Without the extension (desktop, tests) or on its stub
## backend nothing can be chosen and every call is a no-op.

const NATIVE_CLASS: StringName = &"NullrouteNative"
## NullrouteNative.backend_kind() of the iOS backend (native/src/backend.h).
const BACKEND_IOS: int = 1

var _available: bool = false
## Calls a NullrouteNative static method: (method: StringName, args: Array) -> Variant.
var _native_call: Callable = _call_extension


func _ready() -> void:
	_available = _check_available(ClassDB.class_exists(NATIVE_CLASS))


## True on a device that can switch the home-screen icon.
func available() -> bool:
	return _available


## Tests only: routes native calls to `native_call` (method, args) -> Variant, or back to the
## extension when it is empty. Availability is re-checked through the new backend.
func use_backend_for_tests(native_call: Callable) -> void:
	_native_call = native_call if native_call.is_valid() else _call_extension
	_available = _check_available(native_call.is_valid())


## The icon in use: an owned icon item's `icon`, or "" for the default.
func current() -> String:
	var icon_id: String = GameService.settings.app_icon
	return icon_id if BlackMarket.owns_icon(GameService.state, GameService.content, icon_id) else ""


## Switches to `icon_id` ("" for the default) when it is owned. Returns false otherwise.
func choose(icon_id: String) -> bool:
	if not _available or not BlackMarket.owns_icon(GameService.state, GameService.content, icon_id):
		return false
	_native(&"set_app_icon", [icon_id])
	var copy: GameSettings = GameSettings.from_dict(GameService.settings.to_dict())
	copy.app_icon = icon_id
	GameService.apply_settings(copy)
	return true


## One line for Diagnostics.
func debug_line() -> String:
	if not _available:
		return "app icon: unavailable"
	return (
		"app icon: %s  refused %d"
		% [
			current() if not current().is_empty() else "default",
			int(_native(&"app_icon_failures")),
		]
	)


func _check_available(extension_loaded: bool) -> bool:
	return (
		extension_loaded
		and int(_native(&"backend_kind")) == BACKEND_IOS
		and int(_native(&"app_icons_supported")) == 1
	)


func _native(method: StringName, args: Array = []) -> Variant:
	return _native_call.call(method, args)


func _call_extension(method: StringName, args: Array) -> Variant:
	return ClassDB.callv(&"class_call_static", [NATIVE_CLASS, method] + args)
