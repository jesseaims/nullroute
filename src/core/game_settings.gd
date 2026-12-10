class_name GameSettings
extends RefCounted
## Player preferences (brief 8.3 Settings). Device-level: stored in their own file, not in the
## save, so importing a save never changes them. Also decides which visual effects run (brief
## 9.1): Reduce Motion and Battery Saver switch some of them off whatever their toggles say.

const LANGUAGES: Array[String] = ["auto", "en", "it"]
const NUMBER_FORMATS: Array[String] = ["short", "scientific", "engineering"]
const TEXT_SIZES: Array[String] = ["s", "m", "l"]
const HAPTICS: Array[String] = ["off", "low", "normal"]
const EFFECTS: Array[String] = ["scanlines", "curvature", "chromatic", "flicker", "glitch", "rain"]
## Frame-rate caps (brief 9.4).
const FPS_NORMAL: int = 60
const FPS_BATTERY_SAVER: int = 30
## CRT intensity at or below this counts as off (the overlay is removed).
const CRT_OFF: float = 0.001

var language: String = "auto"
var number_format: String = "short"
var text_size: String = "m"
var reduce_motion: bool = false
var high_contrast: bool = false
var battery_saver: bool = false
var master_volume: float = 0.8
var sfx_volume: float = 1.0
var music_volume: float = 0.6
var muted: bool = false
var haptics: String = "normal"
## Local notifications while the app is closed (iOS only; off until the player turns them on).
var notifications: bool = false
## Home-screen icon chosen in Settings (iOS only): an icon item's `icon`, "" for the default.
var app_icon: String = ""
var crt_intensity: float = 0.5
var effects: Dictionary[String, bool] = {
	"scanlines": true,
	"curvature": true,
	"chromatic": true,
	"flicker": true,
	"glitch": true,
	"rain": true,
}


## Plain dictionary for storage.
func to_dict() -> Dictionary:
	return {
		"language": language,
		"number_format": number_format,
		"text_size": text_size,
		"reduce_motion": reduce_motion,
		"high_contrast": high_contrast,
		"battery_saver": battery_saver,
		"master_volume": master_volume,
		"sfx_volume": sfx_volume,
		"music_volume": music_volume,
		"muted": muted,
		"haptics": haptics,
		"notifications": notifications,
		"app_icon": app_icon,
		"crt_intensity": crt_intensity,
		"effects": effects.duplicate(),
	}


## Settings from a stored dictionary; unknown or invalid values keep their defaults.
static func from_dict(data: Variant) -> GameSettings:
	var settings := GameSettings.new()
	if typeof(data) != TYPE_DICTIONARY:
		return settings
	var dict: Dictionary = data
	settings.language = _choice(dict, "language", LANGUAGES, settings.language)
	settings.number_format = _choice(dict, "number_format", NUMBER_FORMATS, settings.number_format)
	settings.text_size = _choice(dict, "text_size", TEXT_SIZES, settings.text_size)
	settings.haptics = _choice(dict, "haptics", HAPTICS, settings.haptics)
	settings.reduce_motion = _flag(dict, "reduce_motion", settings.reduce_motion)
	settings.high_contrast = _flag(dict, "high_contrast", settings.high_contrast)
	settings.battery_saver = _flag(dict, "battery_saver", settings.battery_saver)
	settings.muted = _flag(dict, "muted", settings.muted)
	settings.notifications = _flag(dict, "notifications", settings.notifications)
	var icon: String = str(dict.get("app_icon", ""))
	settings.app_icon = icon if ContentDB.is_icon_id(icon) else ""
	settings.master_volume = _unit(dict, "master_volume", settings.master_volume)
	settings.sfx_volume = _unit(dict, "sfx_volume", settings.sfx_volume)
	settings.music_volume = _unit(dict, "music_volume", settings.music_volume)
	settings.crt_intensity = _unit(dict, "crt_intensity", settings.crt_intensity)
	var stored: Variant = dict.get("effects")
	if typeof(stored) == TYPE_DICTIONARY:
		for effect: String in EFFECTS:
			settings.effects[effect] = _flag(stored as Dictionary, effect, true)
	return settings


## Language actually used: the choice, or `device_language` (falling back to English) on auto.
func resolved_language(device_language: String) -> String:
	if language != "auto":
		return language
	return device_language if device_language in LANGUAGES and device_language != "auto" else "en"


## NumberFormat.Mode for the chosen format.
func number_mode() -> NumberFormat.Mode:
	match number_format:
		"scientific":
			return NumberFormat.Mode.SCIENTIFIC
		"engineering":
			return NumberFormat.Mode.ENGINEERING
	return NumberFormat.Mode.SHORT


## True when the CRT overlay should exist (brief 9.1: at 0% it is removed, costing nothing).
func crt_enabled() -> bool:
	return crt_intensity > CRT_OFF


## True when `effect` (one of EFFECTS) should run now: its toggle is on and nothing rules it
## out. CRT parts need the CRT overlay; flicker and rain are motion and animation, so Reduce
## Motion and Battery Saver stop them; glitch flashes are motion only.
func effect_active(effect: String) -> bool:
	if not effects.get(effect, false):
		return false
	match effect:
		"scanlines", "curvature", "chromatic":
			return crt_enabled()
		"flicker":
			return crt_enabled() and not reduce_motion and not battery_saver
		"glitch":
			return not reduce_motion
		"rain":
			return not reduce_motion and not battery_saver
	return false


## True when shaders may animate over time (Battery Saver freezes them).
func animated_shaders() -> bool:
	return not battery_saver


## True when the screen may shake and widgets may bounce (Reduce Motion stops it).
func motion_enabled() -> bool:
	return not reduce_motion


## True when the engine may redraw only on change (brief 9.4: low-processor mode when nothing
## animates). Animated CRT noise and the code rain need a redraw every frame.
func low_processor_mode() -> bool:
	if battery_saver:
		return true
	return not crt_enabled() and not effect_active("rain")


## Engine frame cap.
func target_fps() -> int:
	return FPS_BATTERY_SAVER if battery_saver else FPS_NORMAL


## Next value in `options` after `current` (wraps), for cycling buttons.
static func cycle(options: Array[String], current: String) -> String:
	var index: int = options.find(current)
	return options[(index + 1) % options.size()]


static func _choice(
	dict: Dictionary, key: String, options: Array[String], fallback: String
) -> String:
	var value: String = str(dict.get(key, fallback))
	return value if value in options else fallback


static func _flag(dict: Dictionary, key: String, fallback: bool) -> bool:
	var value: Variant = dict.get(key, fallback)
	return bool(value) if typeof(value) == TYPE_BOOL else fallback


static func _unit(dict: Dictionary, key: String, fallback: float) -> float:
	var value: Variant = dict.get(key, fallback)
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		return fallback
	return clampf(float(value), 0.0, 1.0)
