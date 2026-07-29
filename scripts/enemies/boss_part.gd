extends Area2D
class_name BossPart

signal destroyed(part)

var data: Dictionary = {}
var hp: float = 10.0
var max_hp: float = 10.0
var attack_cd: float = 0.0
var alive: bool = true
var difficulty: float = 1.0
var _hp_bar: HealthBar


func setup(part_data: Dictionary, diff_mult: float = 1.0) -> void:
	data = part_data
	difficulty = diff_mult
	max_hp = float(data.get("hp", 10)) * difficulty
	hp = max_hp
	var r := float(data.get("hitbox_radius", 14))
	EntityUtil.ensure_circle_collision(self, r)
	set_meta("hit_radius", r)
	var col := AssetRegistry.color_from_hex(str(data.get("color_hex", "#FFAAAA")))
	AssetRegistry.attach_sprite_or_rect(self, "bosses", str(data.get("code", "")), Vector2(48, 48), col)
	position = Vector2(float(data.get("slot_x", 0)), float(data.get("slot_y", 0)))
	collision_layer = 32
	collision_mask = 0
	monitorable = true
	monitoring = false
	add_to_group("boss_parts")
	attack_cd = randf()
	_hp_bar = HealthBar.new()
	add_child(_hp_bar)
	_hp_bar.configure(max_hp, 36.0, -28.0, true)
	_hp_bar.set_values(hp, max_hp)


func _physics_process(delta: float) -> void:
	if not alive:
		return
	attack_cd -= delta
	if attack_cd <= 0.0:
		_attack()
		attack_cd = float(data.get("attack_cooldown_sec", 1.2)) / EntityUtil.difficulty_attack_rate(difficulty)


func _attack() -> void:
	var pattern := str(data.get("attack_pattern", "none"))
	var prj_code := str(data.get("projectile_code", ""))
	if pattern == "none" or prj_code.is_empty():
		return
	var prj_data := ContentDB.get_item("projectiles", prj_code)
	if prj_data.is_empty():
		return
	match pattern:
		"shoot_straight":
			_spawn(prj_data, Vector2.DOWN)
		"shoot_aim":
			var player := get_tree().get_first_node_in_group("player") as Node2D
			var dir := Vector2.DOWN
			if player:
				dir = (player.global_position - global_position).normalized()
			_spawn(prj_data, dir)
		"shoot_fan":
			for a in [-25.0, 0.0, 25.0]:
				_spawn(prj_data, Vector2.DOWN.rotated(deg_to_rad(a)))
		"shoot_sniper":
			var player2 := get_tree().get_first_node_in_group("player") as Node2D
			var dir2 := Vector2.DOWN
			if player2:
				dir2 = (player2.global_position - global_position).normalized()
			_spawn(prj_data, dir2)


func _spawn(prj_data: Dictionary, dir: Vector2) -> void:
	var p := Projectile.new()
	# Spawn into the playfield (boss parent), not the unscaled scene root.
	var playfield := get_tree().get_first_node_in_group("playfield")
	var parent_node: Node = playfield if playfield else get_parent()
	parent_node.add_child(p)
	p.global_position = global_position
	p.setup(prj_data, dir, false, -1.0, 0.0, EntityUtil.difficulty_proj_speed_mult(difficulty))


func apply_damage(amount: float) -> bool:
	if not alive:
		return false
	hp -= amount
	if _hp_bar:
		_hp_bar.set_values(hp, max_hp)
	modulate = Color(2, 2, 2)
	get_tree().create_timer(0.05).timeout.connect(func():
		if alive and is_instance_valid(self):
			modulate = Color.WHITE
	)
	if hp <= 0:
		alive = false
		GameState.add_score(int(data.get("score_reward", 0)))
		AudioManager.play_sfx("boss_part_break")
		destroyed.emit(self)
		var playfield := get_tree().get_first_node_in_group("playfield") as Node2D
		if playfield:
			AssetRegistry.spawn_explosion(playfield, playfield.to_local(global_position), false)
		queue_free()
	return true
