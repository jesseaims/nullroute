extends Node
## Audio glue (brief 9.2): creates the Master/SFX/Music/UI buses, plays the synthesized sound
## effects (tools/gen_sfx.gd) from a small pool of players with throttling and slight pitch
## variation, and runs the ambient music: a looping drone plus soft notes picked at random from
## a pentatonic scale. Volumes follow GameService.settings (AudioLevels).
##
## iOS: the audio session category is Ambient (project setting audio/general/ios/
## session_category = 0): the silent switch mutes the game and other apps' audio keeps playing.

const SFX_DIR: String = "res://assets/audio/sfx/"
const MUSIC_DIR: String = "res://assets/audio/music/"
const TAP: String = "tap"
const UI: String = "ui"
const BUY: String = "buy"
const UPGRADE: String = "upgrade"
const SUCCESS: String = "success"
const MILESTONE: String = "milestone"
const ERROR: String = "error"
const EVENT: String = "event"
const CATCH: String = "catch"
const OVERCLOCK: String = "overclock"
const PRESTIGE: String = "prestige"
const BOOT: String = "boot"
const SOUNDS: Array[String] = [
	TAP, UI, BUY, UPGRADE, SUCCESS, MILESTONE, ERROR, EVENT, CATCH, OVERCLOCK, PRESTIGE, BOOT
]
## Players shared by all effects; the oldest is reused when all are busy.
const POOL_SIZE: int = 8
## Most plays per second of one effect (brief 9.2: taps at most 12/s).
const MAX_PER_S: Dictionary[String, float] = {TAP: 12.0, UI: 15.0, BOOT: 8.0}
const DEFAULT_MAX_PER_S: float = 6.0
## Random pitch change of each play, as a fraction.
const PITCH_JITTER: float = 0.05
## Ambient music: note pitches (minor pentatonic over the drone's A) and spacing.
const NOTE_PITCHES: Array[float] = [0.5, 0.6, 0.667, 0.75, 0.9, 1.0, 1.2, 1.333]
const NOTE_GAP_MIN_S: float = 2.0
const NOTE_GAP_MAX_S: float = 5.0
const NOTE_DB_MIN: float = -16.0
const NOTE_DB_MAX: float = -9.0
const DRONE_DB: float = -8.0

## Plays per effect since start (Diagnostics and tests).
var play_counts: Dictionary[String, int] = {}

var _streams: Dictionary[String, AudioStream] = {}
var _pool: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _limiters: Dictionary[String, RateLimiter] = {}
var _rng := RandomNumberGenerator.new()
var _drone: AudioStreamPlayer
var _note: AudioStreamPlayer
var _note_in_s: float = 0.0
var _music_on: bool = false
## Headless runs (tests, tools) have no audio output: plays and the music state are tracked but
## nothing reaches the audio server, so no stream is still playing when they quit.
var _output: bool = true


func _ready() -> void:
	_rng.randomize()
	_output = DisplayServer.get_name() != "headless"
	_ensure_buses()
	for sound: String in SOUNDS:
		_streams[sound] = load(SFX_DIR + sound + ".wav")
		_limiters[sound] = RateLimiter.new(MAX_PER_S.get(sound, DEFAULT_MAX_PER_S))
	for i: int in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.bus = AudioLevels.BUS_SFX
		add_child(player)
		_pool.append(player)
	# The drone loops through its import settings (drone.wav.import: edit/loop_mode=2).
	_drone = _music_player(MUSIC_DIR + "drone.wav", DRONE_DB)
	_note = _music_player(MUSIC_DIR + "pluck.wav", NOTE_DB_MIN)
	_connect_events()
	Events.settings_changed.connect(apply_settings)
	apply_settings()


func _exit_tree() -> void:
	# A stream still playing at exit keeps its playback alive and is reported as a leak.
	_set_music(false)
	for player: AudioStreamPlayer in _pool:
		player.stop()


func _process(delta: float) -> void:
	if not _music_on or not _output:
		return
	_note_in_s -= delta
	if _note_in_s <= 0.0:
		_note_in_s = _rng.randf_range(NOTE_GAP_MIN_S, NOTE_GAP_MAX_S)
		_note.pitch_scale = NOTE_PITCHES[_rng.randi_range(0, NOTE_PITCHES.size() - 1)]
		_note.volume_db = _rng.randf_range(NOTE_DB_MIN, NOTE_DB_MAX)
		_note.play()


## Plays effect `sound` (one of SOUNDS) unless it played too recently. Returns true if played.
func play(sound: String, bus: String = AudioLevels.BUS_SFX) -> bool:
	if not _streams.has(sound) or _streams[sound] == null:
		return false
	if not _limiters[sound].allow(Time.get_ticks_msec() / 1000.0):
		return false
	var player: AudioStreamPlayer = _pool[_next_player]
	_next_player = (_next_player + 1) % _pool.size()
	player.stream = _streams[sound]
	player.bus = bus
	player.pitch_scale = 1.0 + _rng.randf_range(-PITCH_JITTER, PITCH_JITTER)
	if _output:
		player.play()
	play_counts[sound] = play_counts.get(sound, 0) + 1
	return true


## Interface click (tabs, list rows) on the UI bus.
func play_ui() -> void:
	play(UI, AudioLevels.BUS_UI)


## Applies the volumes in GameService.settings and starts or stops the music.
func apply_settings() -> void:
	var volumes: Dictionary[String, float] = AudioLevels.bus_volumes(GameService.settings)
	for bus: String in volumes:
		var index: int = AudioServer.get_bus_index(bus)
		if index >= 0:
			AudioServer.set_bus_volume_db(index, volumes[bus])
	var audible: bool = volumes[AudioLevels.BUS_MASTER] > AudioLevels.SILENT_DB
	audible = audible and volumes[AudioLevels.BUS_MUSIC] > AudioLevels.SILENT_DB
	_set_music(audible)


## True while the ambient music plays.
func music_playing() -> bool:
	return _music_on


func _set_music(on: bool) -> void:
	if on == _music_on:
		return
	_music_on = on
	if on and _output:
		_note_in_s = NOTE_GAP_MIN_S
		_drone.play()
	else:
		_drone.stop()
		_note.stop()


func _music_player(path: String, volume_db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = load(path)
	player.bus = AudioLevels.BUS_MUSIC
	player.volume_db = volume_db
	add_child(player)
	return player


## Adds the SFX, Music and UI buses (all into Master) when the layout lacks them.
func _ensure_buses() -> void:
	for bus: String in AudioLevels.BUSES:
		if AudioServer.get_bus_index(bus) >= 0:
			continue
		AudioServer.add_bus()
		var index: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus)
		AudioServer.set_bus_send(index, AudioLevels.BUS_MASTER)


func _connect_events() -> void:
	Events.tapped.connect(func(_amount: BigNum) -> void: play(TAP))
	Events.generator_bought.connect(_on_generator_bought)
	Events.upgrade_bought.connect(func(_id: String) -> void: play(UPGRADE))
	Events.exploit_bought.connect(func(_id: String) -> void: play(UPGRADE))
	Events.market_item_bought.connect(func(_id: String) -> void: play(UPGRADE))
	Events.operation_started.connect(func(_id: String, _tier: int) -> void: play(BUY))
	Events.milestone_reached.connect(func(_id: String, _count: int) -> void: play(MILESTONE))
	Events.badge_unlocked.connect(func(_id: String) -> void: play(SUCCESS))
	Events.tab_unlocked.connect(func(_tab: String) -> void: play(SUCCESS))
	Events.operation_collected.connect(func(_report: Dictionary) -> void: play(SUCCESS))
	Events.theme_unlocked.connect(func(_id: String) -> void: play(SUCCESS))
	Events.intrusion_spawned.connect(func(_event: Dictionary) -> void: play(EVENT))
	Events.intrusion_caught.connect(func(_report: Dictionary) -> void: play(CATCH))
	Events.intrusion_expired.connect(func() -> void: play(ERROR))
	Events.overclock_activated.connect(func() -> void: play(OVERCLOCK))
	Events.prestiged.connect(func(_zero_days: int) -> void: play(PRESTIGE))
	Events.singularity_performed.connect(func(_fragments: int) -> void: play(PRESTIGE))
	Events.action_failed.connect(func() -> void: play(ERROR))
	Events.save_failed.connect(func(_message: String) -> void: play(ERROR))


func _on_generator_bought(_rig_id: String, _quantity: int, automatic: bool) -> void:
	if not automatic:
		play(BUY)
