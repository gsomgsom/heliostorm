extends Area2D
class_name Enemy

signal killed(enemy_ref)

var data: Dictionary = {}
var hp: float = 1.0
var armor_hp: float = 0.0
var move_speed: float = 70.0
var attack_cd: float = 0.0
var pattern: String = "none"
var difficulty: float = 1.0
var _zigzag_t: float = 0.0
var _ram_boost: float = 1.0
var _max_hp: float = 1.0
var _hp_bar: HealthBar


func setup(enemy_data: Dictionary, diff_mult: float = 1.0) -> void:
	data = enemy_data
	difficulty = diff_mult
	_max_hp = float(data.get("hp", 1)) * diff_mult
	hp = _max_hp
	armor_hp = float(data.get("armor_hp", 0))
	move_speed = float(data.get("move_speed", 70))
	pattern = str(data.get("attack_pattern", "none"))
	attack_cd = randf() * float(data.get("attack_cooldown_sec", 1.5))
	var r := float(data.get("hitbox_radius", 12))
	var cs := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs == null:
		cs = CollisionShape2D.new()
		cs.name = "CollisionShape2D"
		add_child(cs)
	var circle := CircleShape2D.new()
	circle.radius = r
	cs.shape = circle
	set_meta("hit_radius", r)
	var vw := int(data.get("visual_w", 32))
	var vh := int(data.get("visual_h", 32))
	var col := AssetRegistry.color_from_hex(str(data.get("color_hex", "#FF8888")))
	AssetRegistry.attach_sprite_or_rect(self, "enemies", str(data.get("code", "")), Vector2(vw, vh), col)
	collision_layer = 4
	collision_mask = 0
	monitoring = false
	monitorable = true
	add_to_group("enemies")
	if not area_entered.is_connected(_on_area):
		area_entered.connect(_on_area)
	if not body_entered.is_connected(_on_body):
		body_entered.connect(_on_body)
	_hp_bar = HealthBar.new()
	add_child(_hp_bar)
	var bar_w := clampf(float(vw) * 0.9, 20.0, 48.0)
	_hp_bar.configure(_max_hp, bar_w, -float(vh) * 0.55 - 6.0, false)


func _physics_process(delta: float) -> void:
	_zigzag_t += delta
	var vel := Vector2(0, move_speed)
	match pattern:
		"ram":
			var ram_target := get_tree().get_first_node_in_group("player") as Node2D
			if ram_target:
				# Playfield-local delta (enemy has no rotation/scale of its own).
				var to_p: Vector2 = to_local(ram_target.global_position)
				var dist := to_p.length()
				_ram_boost = minf(1.8, _ram_boost + delta * 0.4)
				# Stop at the player's hitbox edge: the rammer stays in front
				# (still hittable by bullets) instead of sinking into the ship.
				var player_r := float(ContentDB.get_config().get("player_hitbox_radius", 10))
				var min_gap := float(data.get("hitbox_radius", 12)) + player_r
				var max_step := maxf(0.0, dist - min_gap)
				var ram_speed := minf(move_speed * _ram_boost, max_step / maxf(delta, 0.0001))
				vel = Vector2.ZERO
				if dist > 0.001:
					vel = to_p / dist * ram_speed
		_:
			if str(data.get("code", "")) == "enm_scout":
				vel.x = sin(_zigzag_t * 4.0) * 80.0
	position += vel * delta

	attack_cd -= delta
	if attack_cd <= 0.0:
		_attack()
		attack_cd = float(data.get("attack_cooldown_sec", 1.5)) / maxf(0.5, difficulty * 0.5 + 0.5)

	var cfg := ContentDB.get_config()
	var h := float(cfg.get("playfield_height", 640))
	var w := float(cfg.get("playfield_width", 360))
	if position.y > h + 50 or position.x < -50 or position.x > w + 50:
		queue_free()

	# contact damage (playfield-local distance so window scale does not shift the threshold)
	var contact_player := get_tree().get_first_node_in_group("player") as Node2D
	if contact_player:
		var contact_r := float(ContentDB.get_config().get("player_hitbox_radius", 10))
		var contact_dist := to_local(contact_player.global_position).length()
		if contact_dist < float(data.get("hitbox_radius", 12)) + contact_r + 2.0:
			if contact_player.has_method("apply_damage"):
				contact_player.apply_damage(1)


func _attack() -> void:
	var prj_code := str(data.get("projectile_code", ""))
	if prj_code.is_empty() or pattern == "none" or pattern == "ram":
		return
	var prj_data := ContentDB.get_item("projectiles", prj_code)
	if prj_data.is_empty():
		return
	match pattern:
		"shoot_straight", "drop_bomb":
			_spawn_enemy_proj(prj_data, Vector2.DOWN)
		"shoot_aim":
			var aim_player := get_tree().get_first_node_in_group("player") as Node2D
			var dir := Vector2.DOWN
			if aim_player:
				dir = (aim_player.global_position - global_position).normalized()
			_spawn_enemy_proj(prj_data, dir)
		"shoot_fan":
			for a in [-20.0, 0.0, 20.0]:
				_spawn_enemy_proj(prj_data, Vector2.DOWN.rotated(deg_to_rad(a)))
		"shoot_sniper":
			var sniper_player := get_tree().get_first_node_in_group("player") as Node2D
			var dir2 := Vector2.DOWN
			if sniper_player:
				dir2 = (sniper_player.global_position - global_position).normalized()
			_spawn_enemy_proj(prj_data, dir2)


func _spawn_enemy_proj(prj_data: Dictionary, dir: Vector2) -> void:
	var p := Projectile.new()
	get_parent().add_child(p)
	p.position = position + Vector2(0, 16)
	p.setup(prj_data, dir, false)


func apply_damage(amount: float) -> bool:
	var dmg := amount
	if armor_hp > 0:
		var absorb: float = minf(armor_hp, dmg)
		armor_hp -= absorb
		dmg -= absorb
	hp -= dmg
	if _hp_bar:
		_hp_bar.set_values(hp, _max_hp, armor_hp)
	modulate = Color(2.2, 2.2, 2.2)
	get_tree().create_timer(0.08).timeout.connect(func():
		if is_instance_valid(self):
			modulate = Color.WHITE
	)
	if hp <= 0:
		_die()
	return true


func _die() -> void:
	GameState.add_score(int(data.get("score_reward", 0)))
	_try_drop()
	killed.emit(self)
	_spawn_death_burst()
	queue_free()


func _spawn_death_burst() -> void:
	var burst := Polygon2D.new()
	burst.polygon = PackedVector2Array([
		Vector2(0, -16), Vector2(14, 0), Vector2(0, 16), Vector2(-14, 0),
	])
	burst.color = Color(1, 0.85, 0.3, 0.95)
	burst.z_index = 120
	burst.position = position
	var parent_node := get_parent()
	if parent_node:
		parent_node.add_child(burst)
		var tw := parent_node.create_tween()
		tw.tween_property(burst, "scale", Vector2(2.2, 2.2), 0.15)
		tw.parallel().tween_property(burst, "modulate:a", 0.0, 0.15)
		tw.tween_callback(burst.queue_free)


func _try_drop() -> void:
	var chance := float(data.get("drop_chance", 0.0))
	if randf() > chance:
		return
	var table: Array = data.get("drop_table", [])
	if table.is_empty():
		return
	var total := 0
	for e in table:
		total += int(e.get("weight", 0))
	if total <= 0:
		return
	var roll := randi() % total
	var acc := 0
	var chosen := ""
	for e in table:
		acc += int(e.get("weight", 0))
		if roll < acc:
			chosen = str(e.get("pickup_code", ""))
			break
	if chosen.is_empty():
		return
	var pdata := ContentDB.get_item("pickups", chosen)
	if pdata.is_empty():
		return
	var pk := Pickup.new()
	get_parent().add_child(pk)
	pk.global_position = global_position
	pk.setup(pdata)


func _on_area(_a: Area2D) -> void:
	pass


func _on_body(_b: Node) -> void:
	pass
