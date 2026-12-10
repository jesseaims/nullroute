class_name HapticPatterns
extends RefCounted
## Haptic presets (brief 9.3) scaled by the Settings level. Each preset is one vibration with a
## duration and an amplitude in [0, 1]; the Haptics autoload plays it.

const TICK: String = "tick"
const SUCCESS: String = "success"
const HEAVY: String = "heavy"
const WARNING: String = "warning"
const PRESETS: Dictionary[String, Dictionary] = {
	TICK: {"duration_ms": 15, "amplitude": 0.35, "max_per_s": 12.0},
	SUCCESS: {"duration_ms": 30, "amplitude": 0.6, "max_per_s": 6.0},
	HEAVY: {"duration_ms": 80, "amplitude": 1.0, "max_per_s": 2.0},
	WARNING: {"duration_ms": 50, "amplitude": 0.8, "max_per_s": 3.0},
}
## Amplitude factor for the "low" setting.
const LOW_SCALE: float = 0.5


## {"duration_ms": int, "amplitude": float} for `preset` at `level` (GameSettings.HAPTICS), or
## an empty dictionary when nothing should play (off, or an unknown preset).
static func pattern(preset: String, level: String) -> Dictionary:
	if level == "off" or not PRESETS.has(preset):
		return {}
	var base: Dictionary = PRESETS[preset]
	var amplitude: float = float(base["amplitude"])
	if level == "low":
		amplitude *= LOW_SCALE
	return {"duration_ms": int(base["duration_ms"]), "amplitude": amplitude}


## How often `preset` may play per second (0 for an unknown preset).
static func max_per_s(preset: String) -> float:
	return float(PRESETS[preset]["max_per_s"]) if PRESETS.has(preset) else 0.0
