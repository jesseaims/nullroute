class_name SfxGenerator
extends SceneTree
## Synthesizes every sound effect and the ambient music layers (brief 9.2): square, triangle,
## sine and noise voices with simple envelopes, written as 16-bit mono WAV files. No samples
## from anywhere else, so there is no license question. The noise is seeded: running the tool
## again writes the same files.
##
## Usage: godot --headless -s tools/gen_sfx.gd

enum Wave { SQUARE, TRIANGLE, SINE }

const OUT_DIR: String = "res://assets/audio/"
const RATE: int = 22050
## The drone is low and soft: a lower sample rate keeps the file small.
const DRONE_RATE: int = 11025
## Loop length of the drone. Every drone frequency completes whole cycles in it.
const DRONE_S: float = 8.0
const SEED: int = 20261210

var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = SEED
	var sounds: Dictionary[String, PackedFloat32Array] = {
		"sfx/tap": _tap(),
		"sfx/ui": _ui(),
		"sfx/buy": _buy(),
		"sfx/upgrade": _upgrade(),
		"sfx/success": _success(),
		"sfx/milestone": _milestone(),
		"sfx/error": _error(),
		"sfx/event": _event(),
		"sfx/catch": _catch(),
		"sfx/overclock": _overclock(),
		"sfx/prestige": _prestige(),
		"sfx/boot": _boot(),
		"music/pluck": _pluck(),
	}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR + "sfx"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR + "music"))
	for name: String in sounds:
		if not _save(name, sounds[name], RATE):
			quit(1)
			return
	if not _save("music/drone", _drone(), DRONE_RATE):
		quit(1)
		return
	quit(0)


func _tap() -> PackedFloat32Array:
	var out: PackedFloat32Array = _buffer(0.05)
	_tone(out, RATE, 0.0, 0.035, 1400.0, 1000.0, Wave.SQUARE, 0.22, 90.0)
	_noise(out, RATE, 0.0, 0.012, 0.12, 300.0, 0.6)
	return out


func _ui() -> PackedFloat32Array:
	var out: PackedFloat32Array = _buffer(0.03)
	_tone(out, RATE, 0.0, 0.025, 2200.0, 2000.0, Wave.TRIANGLE, 0.3, 160.0)
	_noise(out, RATE, 0.0, 0.006, 0.08, 600.0, 0.5)
	return out


func _buy() -> PackedFloat32Array:
	var out: PackedFloat32Array = _buffer(0.13)
	_tone(out, RATE, 0.0, 0.05, 660.0, 660.0, Wave.SQUARE, 0.18, 30.0)
	_tone(out, RATE, 0.05, 0.08, 990.0, 990.0, Wave.SQUARE, 0.18, 25.0)
	return out


func _upgrade() -> PackedFloat32Array:
	var out: PackedFloat32Array = _buffer(0.2)
	var notes: Array[float] = [523.25, 659.25, 783.99]
	for i: int in notes.size():
		_tone(out, RATE, i * 0.05, 0.08, notes[i], notes[i], Wave.TRIANGLE, 0.32, 25.0)
	return out


func _success() -> PackedFloat32Array:
	var out: PackedFloat32Array = _buffer(0.45)
	var notes: Array[float] = [523.25, 659.25, 783.99, 1046.5]
	for i: int in notes.size():
		var length: float = 0.25 if i == notes.size() - 1 else 0.09
		_tone(out, RATE, i * 0.07, length, notes[i], notes[i], Wave.TRIANGLE, 0.3, 12.0)
	return out


func _milestone() -> PackedFloat32Array:
	var out: PackedFloat32Array = _buffer(0.6)
	for note: float in [523.25, 659.25, 783.99] as Array[float]:
		_tone(out, RATE, 0.0, 0.55, note, note, Wave.TRIANGLE, 0.18, 6.0)
	_tone(out, RATE, 0.08, 0.3, 2093.0, 2093.0, Wave.SINE, 0.12, 14.0)
	return out


func _error() -> PackedFloat32Array:
	var out: PackedFloat32Array = _buffer(0.24)
	_tone(out, RATE, 0.0, 0.22, 110.0, 104.0, Wave.SQUARE, 0.16, 6.0)
	_tone(out, RATE, 0.0, 0.22, 117.0, 110.0, Wave.SQUARE, 0.16, 6.0)
	return out


func _event() -> PackedFloat32Array:
	var out: PackedFloat32Array = _buffer(0.24)
	_noise(out, RATE, 0.0, 0.05, 0.3, 40.0, 0.3)
	_tone(out, RATE, 0.06, 0.05, 1760.0, 1760.0, Wave.SQUARE, 0.14, 20.0)
	_tone(out, RATE, 0.14, 0.06, 1760.0, 1760.0, Wave.SQUARE, 0.14, 20.0)
	return out


func _catch() -> PackedFloat32Array:
	var out: PackedFloat32Array = _buffer(0.3)
	_tone(out, RATE, 0.0, 0.12, 600.0, 1800.0, Wave.TRIANGLE, 0.3, 8.0)
	_tone(out, RATE, 0.12, 0.16, 1567.98, 1567.98, Wave.SINE, 0.25, 16.0)
	return out


func _overclock() -> PackedFloat32Array:
	var out: PackedFloat32Array = _buffer(0.55)
	_tone(out, RATE, 0.0, 0.5, 180.0, 1400.0, Wave.SQUARE, 0.14, 2.0)
	_tone(out, RATE, 0.0, 0.5, 182.0, 1410.0, Wave.SQUARE, 0.1, 2.0)
	_noise(out, RATE, 0.0, 0.5, 0.06, 3.0, 0.2)
	return out


func _prestige() -> PackedFloat32Array:
	var out: PackedFloat32Array = _buffer(1.3)
	_noise(out, RATE, 0.0, 1.25, 0.3, 2.5, 0.05)
	_tone(out, RATE, 0.0, 1.1, 880.0, 110.0, Wave.SINE, 0.3, 2.0)
	_tone(out, RATE, 0.0, 1.1, 440.0, 55.0, Wave.TRIANGLE, 0.2, 2.0)
	return out


func _boot() -> PackedFloat32Array:
	var out: PackedFloat32Array = _buffer(0.08)
	_tone(out, RATE, 0.0, 0.06, 880.0, 880.0, Wave.TRIANGLE, 0.18, 40.0)
	return out


## One soft plucked note (A4); the music player transposes it with pitch_scale.
func _pluck() -> PackedFloat32Array:
	var out: PackedFloat32Array = _buffer(1.5)
	_tone(out, RATE, 0.0, 1.5, 440.0, 440.0, Wave.SINE, 0.35, 3.0)
	_tone(out, RATE, 0.0, 1.0, 880.0, 880.0, Wave.SINE, 0.12, 5.0)
	_tone(out, RATE, 0.0, 0.6, 1320.0, 1320.0, Wave.TRIANGLE, 0.05, 8.0)
	return out


## A seamless 8 s pad on A: every partial and every swell completes whole cycles in DRONE_S.
func _drone() -> PackedFloat32Array:
	var frames: int = roundi(DRONE_S * DRONE_RATE)
	var out := PackedFloat32Array()
	out.resize(frames)
	# [frequency, amplitude, swell cycles per loop]
	var partials: Array[Vector3] = [
		Vector3(110.0, 0.2, 1.0),
		Vector3(164.75, 0.13, 2.0),
		Vector3(220.0, 0.09, 1.0),
		Vector3(329.5, 0.04, 3.0),
	]
	for i: int in frames:
		var t: float = float(i) / DRONE_RATE
		var value: float = 0.0
		for partial: Vector3 in partials:
			var swell: float = 0.65 + 0.35 * sin(TAU * partial.z * t / DRONE_S)
			value += partial.y * swell * sin(TAU * partial.x * t)
		out[i] = value
	return out


func _buffer(seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(roundi(seconds * RATE))
	return out


## Adds a voice sweeping from f0 to f1 Hz, with a 3 ms attack and an exponential decay of
## `decay` per second.
func _tone(
	out: PackedFloat32Array,
	rate: int,
	start_s: float,
	length_s: float,
	f0: float,
	f1: float,
	wave: Wave,
	volume: float,
	decay: float
) -> void:
	var first: int = roundi(start_s * rate)
	var count: int = mini(roundi(length_s * rate), out.size() - first)
	var phase: float = 0.0
	for i: int in count:
		var t: float = float(i) / rate
		var frequency: float = lerpf(f0, f1, float(i) / maxf(count, 1))
		phase = fposmod(phase + frequency / rate, 1.0)
		var sample: float = 0.0
		match wave:
			Wave.SQUARE:
				sample = 1.0 if phase < 0.5 else -1.0
			Wave.TRIANGLE:
				sample = 4.0 * absf(phase - 0.5) - 1.0
			Wave.SINE:
				sample = sin(TAU * phase)
		out[first + i] += sample * volume * _envelope(t, length_s, decay)


## Adds low-passed white noise (`smoothing` in (0, 1]: lower is darker).
func _noise(
	out: PackedFloat32Array,
	rate: int,
	start_s: float,
	length_s: float,
	volume: float,
	decay: float,
	smoothing: float
) -> void:
	var first: int = roundi(start_s * rate)
	var count: int = mini(roundi(length_s * rate), out.size() - first)
	var filtered: float = 0.0
	for i: int in count:
		var t: float = float(i) / rate
		filtered += (_rng.randf_range(-1.0, 1.0) - filtered) * smoothing
		out[first + i] += filtered * volume * _envelope(t, length_s, decay)


## Attack, exponential decay and a short release so no voice ends with a click.
static func _envelope(t: float, length_s: float, decay: float) -> float:
	var attack: float = clampf(t / 0.003, 0.0, 1.0)
	var release: float = clampf((length_s - t) / 0.005, 0.0, 1.0)
	return attack * release * exp(-decay * t)


func _save(name: String, samples: PackedFloat32Array, rate: int) -> bool:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i: int in samples.size():
		data.encode_s16(
			i * 2, clampi(roundi(clampf(samples[i], -1.0, 1.0) * 32767.0), -32768, 32767)
		)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = data
	var path: String = OUT_DIR + name + ".wav"
	var err: Error = stream.save_to_wav(ProjectSettings.globalize_path(path))
	if err != OK:
		printerr("gen_sfx: failed to save %s: %s" % [path, error_string(err)])
		return false
	print("gen_sfx: wrote %s (%d bytes)" % [path, data.size()])
	return true
