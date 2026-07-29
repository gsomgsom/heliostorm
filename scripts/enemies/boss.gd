extends Node2D
class_name Boss

signal defeated

var data: Dictionary = {}
var core_hp: float = 40.0
var max_core_hp: float = 40.0
var parts_alive: int = 0
var required_parts: int = 0
var intro_left: float = 0.0
var attack_cd: float = 0.0
var core_node: Area2D
var difficulty: float = 1.0
var _bob_t: float = 0.0
var _base_pos: Vector2
var _core_bar: HealthBar


func setup(boss_data: Dictionary, diff_mult: float = 1.0) -> void:
	data = boss_data
	difficulty = diff_mult
	max_core_hp = float(data.get("core_hp", 40)) * difficulty
	core_hp = max_core_hp
	intro_left = float(data.get("intro_duration_sec", 2.0))
	_base_pos = Vector2(
		float(ContentDB.get_config().get("playfield_width", 360)) * 0.5,
		120.0
	)
	position = _base_pos + Vector2(0, -160)
	var body_col := AssetRegistry.color_from_hex(str(data.get("color_hex", "#FF5555")))
	AssetRegistry.attach_sprite_or_rect(self, "bosses", str(data.get("code", "")), Vector2(128, 128), body_col.darkened(0.3))

	var part_codes: Array = data.get("part_codes", [])
	for code in part_codes:
		var pdata := ContentDB.get_item("boss_parts", str(code))
		if pdata.is_empty():
			continue
		var part := BossPart.new()
		add_child(part)
		part.setup(pdata, difficulty)
		part.destroyed.connect(_on_part_destroyed)
		parts_alive += 1
		if bool(pdata.get("required_for_core", true)):
			required_parts += 1

	core_node = Area2D.new()
	var cs := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = float(data.get("hitbox_radius", 28))
	cs.shape = shape
	core_node.add_child(cs)
	# Core visual: core_open.png sprite (TZ B7); rect only as fallback.
	var core_vis := AssetRegistry.attach_sprite_or_rect(core_node, "bosses", "core_open", Vector2(40, 40), body_col)
	core_vis.name = "CoreVisual"
	add_child(core_node)
	core_node.collision_layer = 32
	core_node.collision_mask = 0
	core_node.monitorable = true
	core_node.monitoring = false
	core_node.add_to_group("boss_core")
	core_node.set_meta("boss", self)
	core_node.set_meta("hit_radius", float(data.get("hitbox_radius", 28)))
	core_node.set_script(preload("res://scripts/enemies/boss_core_proxy.gd"))

	_core_bar = HealthBar.new()
	add_child(_core_bar)
	_core_bar.configure(max_core_hp, 72.0, -78.0, true)
	_refresh_core_bar()


func _process(delta: float) -> void:
	if intro_left > 0.0:
		intro_left -= delta
		position = position.move_toward(_base_pos, 120.0 * delta)
		return
	_bob_t += delta
	position.x = _base_pos.x + sin(_bob_t * 1.2) * 40.0
	position.y = _base_pos.y + cos(_bob_t * 0.8) * 12.0

	attack_cd -= delta
	if attack_cd <= 0.0 and _core_vulnerable():
		_core_attack()
		attack_cd = float(data.get("core_attack_cooldown_sec", 1.0)) / EntityUtil.difficulty_attack_rate(difficulty)

	if core_node and is_instance_valid(core_node):
		var vis := core_node.get_node_or_null("CoreVisual")
		if vis:
			vis.modulate.a = 1.0 if _core_vulnerable() else 0.35


func _core_vulnerable() -> bool:
	if not bool(data.get("core_invulnerable_while_parts", true)):
		return true
	return required_parts <= 0


func _on_part_destroyed(part: BossPart) -> void:
	parts_alive -= 1
	if bool(part.data.get("required_for_core", true)):
		required_parts = maxi(0, required_parts - 1)
	_refresh_core_bar()


func is_core_vulnerable() -> bool:
	return _core_vulnerable()


func apply_core_damage(amount: float) -> bool:
	if not _core_vulnerable():
		return false
	core_hp -= amount
	_refresh_core_bar()
	if core_node and is_instance_valid(core_node):
		core_node.modulate = Color(2.0, 0.6, 0.6)
		get_tree().create_timer(0.07).timeout.connect(func():
			if is_instance_valid(core_node):
				core_node.modulate = Color.WHITE
		)
	if core_hp <= 0:
		GameState.add_score(int(data.get("score_reward", 0)))
		defeated.emit()
		_death_explosions()
		queue_free()
	return true


func _death_explosions() -> void:
	var playfield := get_tree().get_first_node_in_group("playfield") as Node2D
	if playfield == null:
		return
	var center: Vector2 = playfield.to_local(global_position)
	AssetRegistry.spawn_explosion(playfield, center, true, 1.6)
	for i in range(5):
		var off := Vector2(randf_range(-56, 56), randf_range(-48, 48))
		var big := i % 2 == 0
		var delay := 0.08 + i * 0.09
		get_tree().create_timer(delay).timeout.connect(func():
			if is_instance_valid(playfield):
				AssetRegistry.spawn_explosion(playfield, center + off, big)
		)


func _refresh_core_bar() -> void:
	if _core_bar == null:
		return
	_core_bar.set_values(core_hp, max_core_hp)
	_core_bar.modulate = Color.WHITE if _core_vulnerable() else Color(0.55, 0.55, 0.6, 0.75)


func _core_attack() -> void:
	var prj_code := str(data.get("core_projectile_code", ""))
	var prj_data := ContentDB.get_item("projectiles", prj_code)
	if prj_data.is_empty():
		return
	var pattern := str(data.get("core_attack_pattern", "shoot_fan"))
	match pattern:
		"shoot_fan":
			for a in [-30.0, -15.0, 0.0, 15.0, 30.0]:
				_spawn(prj_data, Vector2.DOWN.rotated(deg_to_rad(a)))
		"shoot_aim", "shoot_sniper":
			var player := get_tree().get_first_node_in_group("player") as Node2D
			var dir := Vector2.DOWN
			if player:
				dir = (player.global_position - global_position).normalized()
			_spawn(prj_data, dir)
		_:
			_spawn(prj_data, Vector2.DOWN)


func _spawn(prj_data: Dictionary, dir: Vector2) -> void:
	var p := Projectile.new()
	var playfield := get_tree().get_first_node_in_group("playfield")
	var parent_node: Node = playfield if playfield else get_parent()
	parent_node.add_child(p)
	p.global_position = global_position + Vector2(0, 40)
	p.setup(prj_data, dir, false, -1.0, 0.0, EntityUtil.difficulty_proj_speed_mult(difficulty))
