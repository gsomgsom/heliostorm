extends Node
class_name WaveDirector

signal wave_started(index: int, total: int)
signal all_waves_cleared
signal enemy_count_changed(count: int)

var level_data: Dictionary = {}
var _wave_codes: Array = []
var _wave_index: int = -1
var _spawn_queue: Array = []
var _elapsed: float = 0.0
var _wave_active: bool = false
var _waiting_clear: bool = false
var _intermission: float = 0.0
var difficulty: float = 1.0
var playfield: Node2D


func start_level(p_level: Dictionary, p_playfield: Node2D) -> void:
	level_data = p_level
	playfield = p_playfield
	difficulty = float(level_data.get("difficulty_mult", 1.0))
	_wave_codes = level_data.get("wave_pool_codes", []).duplicate()
	_wave_index = -1
	_spawn_queue.clear()
	_intermission = 0.0
	_next_wave()


func _process(delta: float) -> void:
	if _intermission > 0.0:
		_intermission -= delta
		if _intermission <= 0.0:
			_next_wave()
		return
	if not _wave_active:
		return
	_elapsed += delta
	while not _spawn_queue.is_empty() and float(_spawn_queue[0].delay) <= _elapsed:
		var job: Dictionary = _spawn_queue.pop_front()
		_spawn_enemy(str(job.enemy_code), float(job.x), float(job.y))
	if _spawn_queue.is_empty() and _waiting_clear:
		var left := get_tree().get_nodes_in_group("enemies").size()
		enemy_count_changed.emit(left)
		if left == 0:
			_waiting_clear = false
			_wave_active = false
			_intermission = 0.6


func _next_wave() -> void:
	_wave_index += 1
	if _wave_index >= _wave_codes.size():
		all_waves_cleared.emit()
		return
	var pool := ContentDB.get_item("wave_pools", str(_wave_codes[_wave_index]))
	wave_started.emit(_wave_index + 1, _wave_codes.size())
	_build_spawn_queue(pool)
	_elapsed = 0.0
	_wave_active = true
	_waiting_clear = true


func _build_spawn_queue(pool: Dictionary) -> void:
	_spawn_queue.clear()
	var t := 0.0
	for entry in pool.get("entries", []):
		var count := randi_range(int(entry.get("count_min", 1)), int(entry.get("count_max", 1)))
		var pat := ContentDB.get_item("spawn_patterns", str(entry.get("spawn_pattern_code", "pat_line")))
		var interval := float(pat.get("spawn_interval_sec", 0.35))
		var positions := _pattern_positions(pat, count)
		for i in range(count):
			var pos: Vector2 = positions[i] if i < positions.size() else Vector2(180, -20)
			_spawn_queue.append({
				"delay": t,
				"enemy_code": str(entry.get("enemy_code", "")),
				"x": pos.x,
				"y": pos.y,
			})
			t += interval
	_spawn_queue.sort_custom(func(a, b): return a.delay < b.delay)


func _pattern_positions(pat: Dictionary, count: int) -> Array:
	var cfg := ContentDB.get_config()
	var w := float(cfg.get("playfield_width", 360))
	var spacing := float(pat.get("spacing_px", 40))
	var lanes := maxi(1, int(pat.get("lanes", 5)))
	var ptype := str(pat.get("pattern_type", "line"))
	var result: Array = []
	match ptype:
		"line":
			for i in range(count):
				var x := 40.0 + (w - 80.0) * (float(i + 1) / float(count + 1))
				result.append(Vector2(x, -20 - i * 8))
		"wedge", "v_form":
			for i in range(count):
				var mid := (count - 1) * 0.5
				var x := w * 0.5 + (float(i) - mid) * spacing
				var y := -20.0 - absf(float(i) - mid) * 12.0
				result.append(Vector2(x, y))
		"circle":
			for i in range(count):
				var ang := TAU * float(i) / float(count)
				result.append(Vector2(w * 0.5 + cos(ang) * 60.0, -40 + sin(ang) * 20.0))
		"random_lane":
			for i in range(count):
				var lane := randi() % lanes
				var x := 30.0 + (w - 60.0) * (float(lane) / float(maxi(lanes - 1, 1)))
				result.append(Vector2(x, -20 - i * 10))
		_:
			for i in range(count):
				result.append(Vector2(randf_range(40, w - 40), -20))
	return result


func _spawn_enemy(code: String, x: float, y: float) -> void:
	var edata := ContentDB.get_item("enemies", code)
	if edata.is_empty():
		return
	var e := Enemy.new()
	playfield.add_child(e)
	e.global_position = Vector2(x, y)
	e.setup(edata, difficulty)
