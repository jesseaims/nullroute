class_name AudioLevels
extends RefCounted
## Volume math for the audio buses (brief 9.2). A settings level in [0, 1] maps to decibels on a
## squared curve, so the steps sound even to the ear instead of crowding at the loud end.

const BUS_MASTER: String = "Master"
const BUS_SFX: String = "SFX"
const BUS_MUSIC: String = "Music"
const BUS_UI: String = "UI"
const BUSES: Array[String] = [BUS_MASTER, BUS_SFX, BUS_MUSIC, BUS_UI]
## Volume used for silence (AudioServer treats this as inaudible).
const SILENT_DB: float = -80.0
## Interface clicks sit a little under the game sounds, on the SFX level.
const UI_OFFSET_DB: float = -4.0


## Decibels for a level in [0, 1]; 0 (or less) is SILENT_DB, 1 is 0 dB.
static func to_db(level: float) -> float:
	var amplitude: float = clampf(level, 0.0, 1.0)
	amplitude *= amplitude
	if amplitude <= 0.0:
		return SILENT_DB
	return maxf(linear_to_db(amplitude), SILENT_DB)


## Volume of every bus (BUSES) for `settings`. Mute silences Master only.
static func bus_volumes(settings: GameSettings) -> Dictionary[String, float]:
	var sfx: float = to_db(settings.sfx_volume)
	var ui: float = sfx if sfx <= SILENT_DB else sfx + UI_OFFSET_DB
	return {
		BUS_MASTER: SILENT_DB if settings.muted else to_db(settings.master_volume),
		BUS_SFX: sfx,
		BUS_MUSIC: to_db(settings.music_volume),
		BUS_UI: ui,
	}
