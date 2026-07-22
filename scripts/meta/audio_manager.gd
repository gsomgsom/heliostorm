extends Node
## Global audio autoload: music with 1.0 s crossfade (TZ_music.md §2)
## and pooled one-shot SFX on the SFX / UI buses (TZ_sfx.md §2).

const MUSIC_DIR := "res://assets/audio/music/"
const SFX_DIR := "res://assets/audio/sfx/"
const CROSSFADE_SEC := 1.0
## These codes route to the quieter UI bus instead of SFX.
const UI_CODES: Array[String] = ["ui_click", "shop_buy"]

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _active_is_a: bool = true
var _current_track: String = ""
var _sfx_pool: Array[AudioStreamPlayer] = []
var _ui_pool: Array[AudioStreamPlayer] = []
var _sfx_idx: int = 0
var _ui_idx: int = 0
var _cache: Dictionary = {}


func _ready() -> void:
	# Music and UI must keep playing while the tree is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music_a = _make_player("Music")
	_music_b = _make_player("Music")
	for i in range(12):
		_sfx_pool.append(_make_player("SFX"))
	for i in range(4):
		_ui_pool.append(_make_player("UI"))
	# Every BaseButton anywhere gets a click sound (TZ X9).
	get_tree().node_added.connect(_on_node_added)


func _make_player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		(node as BaseButton).pressed.connect(play_sfx.bind("ui_click"))


func _load_stream(path: String) -> AudioStream:
	if _cache.has(path):
		return _cache[path]
	var stream: AudioStream = null
	if ResourceLoader.exists(path):
		stream = load(path) as AudioStream
	_cache[path] = stream
	return stream


## ------------------------------------------------------------------ music

## track: file stem from assets/audio/music (menu / stage_a..c / boss / victory).
func play_music(track: String) -> void:
	if track == _current_track:
		return
	var stream := _load_stream(MUSIC_DIR + track + ".ogg")
	if stream == null:
		return
	_current_track = track
	var from := _music_a if _active_is_a else _music_b
	var to := _music_b if _active_is_a else _music_a
	_active_is_a = not _active_is_a
	to.stream = stream
	to.volume_db = linear_to_db(0.001)
	to.play()
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_method(_set_linear_volume.bind(to), 0.0, 1.0, CROSSFADE_SEC)
	if from.playing:
		tw.tween_method(_set_linear_volume.bind(from), 1.0, 0.0, CROSSFADE_SEC)
		tw.chain().tween_callback(from.stop)


func stop_music(fade_sec: float = CROSSFADE_SEC) -> void:
	_current_track = ""
	for p in [_music_a, _music_b]:
		if not p.playing:
			continue
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_method(_set_linear_volume.bind(p), 1.0, 0.0, fade_sec)
		tw.tween_callback(p.stop)


func _set_linear_volume(v: float, p: AudioStreamPlayer) -> void:
	p.volume_db = linear_to_db(maxf(v, 0.001))


## ------------------------------------------------------------------ sfx

## code: file stem from assets/audio/sfx (shot_blaster, pickup, ui_click, ...).
func play_sfx(code: String) -> void:
	var stream := _load_stream(SFX_DIR + code + ".wav")
	if stream == null:
		return
	if code in UI_CODES:
		_ui_idx = (_ui_idx + 1) % _ui_pool.size()
		_play_on(_ui_pool[_ui_idx], stream)
	else:
		_sfx_idx = (_sfx_idx + 1) % _sfx_pool.size()
		_play_on(_sfx_pool[_sfx_idx], stream)


func _play_on(p: AudioStreamPlayer, stream: AudioStream) -> void:
	p.stream = stream
	p.volume_db = 0.0
	p.play()
