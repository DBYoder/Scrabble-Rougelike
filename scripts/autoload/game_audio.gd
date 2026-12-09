## Music and sound effects (autoload "GameAudio").
## Shuffled lo-fi playlist (HoliznaCC0, public domain) with crossfades between tracks,
## plus wood "clack" one-shots for tile placement. Port of MusicManager + SFXManager.
extends Node

const TRACKS := [
	"res://assets/audio/music/autumn.mp3",
	"res://assets/audio/music/bubbles.mp3",
	"res://assets/audio/music/creature_comforts.mp3",
	"res://assets/audio/music/fire_place.mp3",
	"res://assets/audio/music/first_snow.mp3",
	"res://assets/audio/music/lucid.mp3",
	"res://assets/audio/music/morning_coffee.mp3",
	"res://assets/audio/music/shimmer.mp3",
	"res://assets/audio/music/tokyo_sunset.mp3",
	"res://assets/audio/music/tranquil_mindscape.mp3",
	"res://assets/audio/music/vintage.mp3",
	"res://assets/audio/music/when_time_called_me_darling.mp3",
]
const PLACE_SFX := [
	"res://assets/audio/sfx/wood_hit_01.ogg",
	"res://assets/audio/sfx/wood_hit_05.ogg",
]
const CROSSFADE := 2.5
const START_DELAY := 1.0
const SFX_VOICES := 6

var music_volume: float = 0.45
var sfx_volume: float = 0.75

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _active: AudioStreamPlayer
var _previous: AudioStreamPlayer
var _fade: float = 1.0
var _fade_tween: Tween
var _next_timer: Timer
var _playlist: Array[String] = []

var _sfx_streams: Array[AudioStream] = []
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_next: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	music_volume = float(Meta.get_setting("music", music_volume))
	sfx_volume = float(Meta.get_setting("sfx", sfx_volume))

	_music_a = AudioStreamPlayer.new()
	_music_b = AudioStreamPlayer.new()
	add_child(_music_a)
	add_child(_music_b)
	_active = _music_a
	_previous = _music_b

	_next_timer = Timer.new()
	_next_timer.one_shot = true
	_next_timer.timeout.connect(play_next_track)
	add_child(_next_timer)

	for path: String in PLACE_SFX:
		var stream := load(path) as AudioStream
		if stream != null:
			_sfx_streams.append(stream)
	for i in SFX_VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_players.append(p)

	_next_timer.start(START_DELAY)


# ── Music ─────────────────────────────────────────────────────────────────────
func play_next_track() -> void:
	if _playlist.is_empty():
		_playlist.assign(TRACKS)
		_playlist.shuffle()
	var stream := load(_playlist.pop_back()) as AudioStream
	if stream == null:
		_next_timer.start(1.0)
		return

	_previous = _active
	_active = _music_b if _active == _music_a else _music_a
	_active.stream = stream
	_active.play()
	_set_fade(0.0)
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_method(_set_fade, 0.0, 1.0, CROSSFADE)
	_fade_tween.tween_callback(_previous.stop)
	_next_timer.start(maxf(stream.get_length() - CROSSFADE, CROSSFADE + 1.0))


func skip_track() -> void:
	_next_timer.stop()
	play_next_track()


func _set_fade(value: float) -> void:
	_fade = value
	_apply_music_volume()


func _apply_music_volume() -> void:
	if _active != null:
		_active.volume_db = _to_db(music_volume * _fade)
	if _previous != null and _previous != _active:
		_previous.volume_db = _to_db(music_volume * (1.0 - _fade))


func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_apply_music_volume()
	Meta.set_setting("music", music_volume)


func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	Meta.set_setting("sfx", sfx_volume)


# ── SFX ───────────────────────────────────────────────────────────────────────
## Random wood clack. `pitch` shifts it (used for UI clicks and rising score ticks).
func play_place(pitch: float = 1.0, volume: float = 1.0) -> void:
	if _sfx_streams.is_empty() or sfx_volume <= 0.0:
		return
	var p := _sfx_players[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx_players.size()
	p.stream = _sfx_streams.pick_random()
	p.pitch_scale = pitch * randf_range(0.95, 1.05)
	p.volume_db = _to_db(sfx_volume * volume)
	p.play()


func play_click() -> void:
	play_place(1.6, 0.45)


static func _to_db(linear: float) -> float:
	if linear <= 0.0001:
		return -80.0
	return linear_to_db(linear)
