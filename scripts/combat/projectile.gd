extends Area2D
class_name Projectile

var velocity: Vector2 = Vector2.ZERO
var damage: float = 1.0
var lifetime: float = 2.5
var explode_radius: float = 0.0
var from_player: bool = true
var behavior: String = "straight"
var hit_radius: float = 6.0
var _age: float = 0.0
var _spent: bool = false
var _trail: Line2D


func setup(data: Dictionary, dir: Vector2, p_from_player: bool, damage_override: float = -1.0, area_bonus: float = 0.0, speed_mult: float = 1.0) -> void:
	from_player = p_from_player
	behavior = str(data.get("behavior", "straight"))
	# Speeds are playfield-local px/s (field is 360x640). Cap for readability.
	var speed := clampf(float(data.get("speed", 280.0)) * speed_mult, 80.0, 480.0)
	if from_player:
		speed = minf(speed, 480.0)
	else:
		# Enemy bullets stay dodgeable; speed_mult carries the level difficulty.
		speed = minf(speed, 320.0)
	velocity = dir.normalized() * speed
	damage = damage_override if damage_override >= 0.0 else float(data.get("damage", 1.0))
	# Short lifetimes are allowed: range-limited weapons (shotgun pellets) rely on them.
	lifetime = maxf(float(data.get("lifetime_sec", 2.5)), 0.3)
	explode_radius = float(data.get("explode_radius", 0.0)) * (1.0 + area_bonus)
	hit_radius = maxf(float(data.get("hitbox_radius", 4.0)), 6.0)
	EntityUtil.ensure_circle_collision(self, hit_radius)

	var w := maxi(int(data.get("visual_w", 8)), 14)
	var h := maxi(int(data.get("visual_h", 16)), 26)
	var col := AssetRegistry.color_from_hex(str(data.get("color_hex", "#FFFFFF")), Color(1, 1, 0.4))
	_build_visual(str(data.get("code", "")), Vector2(w, h), col)
	_build_trail(col)

	z_index = 100
	z_as_relative = false
	# Keep layers for future physics queries; damage uses manual checks (reliable under scaled parents).
	if from_player:
		collision_layer = 2
		collision_mask = 0
	else:
		collision_layer = 8
		collision_mask = 0
	monitoring = false
	monitorable = false
	_face_velocity()


func _build_trail(color: Color) -> void:
	_trail = Line2D.new()
	_trail.width = 5.0
	_trail.default_color = Color(color.r, color.g, color.b, 0.7)
	_trail.z_index = -1
	_trail.points = PackedVector2Array([Vector2(0, 18), Vector2(0, 0)])
	add_child(_trail)


func _build_visual(code: String, size: Vector2, color: Color) -> void:
	var tex := AssetRegistry.load_texture("projectiles", code)
	if tex != null:
		var sprite := Sprite2D.new()
		sprite.texture = tex
		sprite.centered = true
		add_child(sprite)
		return

	var glow := Polygon2D.new()
	var gw := size.x * 0.9
	var gh := size.y * 0.75
	glow.polygon = PackedVector2Array([
		Vector2(0, -gh), Vector2(gw, gh * 0.35), Vector2(0, gh), Vector2(-gw, gh * 0.35),
	])
	var glow_col := color.lightened(0.2)
	glow_col.a = 0.5
	glow.color = glow_col
	add_child(glow)

	var core := Polygon2D.new()
	var hw := size.x * 0.5
	var hh := size.y * 0.5
	core.polygon = PackedVector2Array([
		Vector2(0, -hh), Vector2(hw, 0), Vector2(0, hh), Vector2(-hw, 0),
	])
	core.color = color
	add_child(core)

	var tip := Polygon2D.new()
	tip.polygon = PackedVector2Array([
		Vector2(0, -hh),
		Vector2(hw * 0.45, -hh * 0.35),
		Vector2(0, -hh * 0.1),
		Vector2(-hw * 0.45, -hh * 0.35),
	])
	tip.color = Color(1, 1, 1, 1)
	add_child(tip)


func _face_velocity() -> void:
	if velocity.length_squared() < 0.001:
		return
	rotation = velocity.angle() + PI * 0.5


func _physics_process(delta: float) -> void:
	if _spent:
		return
	_age += delta
	if _age >= lifetime:
		queue_free()
		return

	if behavior == "homing_light" and from_player:
		var target := _nearest_in_groups(["enemies", "boss_parts", "boss_core"])
		if target:
			var desired := (target.global_position - global_position).normalized()
			velocity = velocity.lerp(desired * velocity.length(), 0.1)
	elif behavior == "fall":
		velocity = Vector2(lerp(velocity.x, 0.0, 0.05), absf(velocity.length()))

	# Move in parent/playfield local space so scale does not inflate speed.
	position += velocity * delta
	_face_velocity()
	_resolve_hits()

	var cfg := ContentDB.get_config()
	var w := float(cfg.get("playfield_width", 360))
	var h := float(cfg.get("playfield_height", 640))
	if position.y < -50 or position.y > h + 50 or position.x < -50 or position.x > w + 50:
		queue_free()


func _resolve_hits() -> void:
	if from_player:
		# Prefer parts/enemies over invulnerable boss core so shots are not "eaten" by the hull.
		var target := _first_damageable_overlap(["boss_parts", "enemies", "boss_core"])
		if target:
			_spend_on(target)
	else:
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player and _overlaps_node(player, 12.0):
			_spend_on(player)


func _first_damageable_overlap(groups: Array) -> Node2D:
	var best: Node2D = null
	var best_d := 1e9
	for g in groups:
		for n in get_tree().get_nodes_in_group(str(g)):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			var node := n as Node2D
			if node.is_in_group("boss_core") and node.has_method("is_damageable") and not node.is_damageable():
				continue
			var other_r := _radius_of(node)
			var d := global_position.distance_to(node.global_position)
			if d <= hit_radius + other_r and d < best_d:
				best_d = d
				best = node
	return best


func _overlaps_node(node: Node2D, extra: float) -> bool:
	return global_position.distance_to(node.global_position) <= hit_radius + extra


func _radius_of(node: Node2D) -> float:
	if node.has_meta("hit_radius"):
		return float(node.get_meta("hit_radius"))
	if "hitbox_radius" in node:
		return float(node.get("hitbox_radius"))
	if node is CollisionObject2D:
		var cs := node.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if cs and cs.shape is CircleShape2D:
			return (cs.shape as CircleShape2D).radius
	return 14.0


func _nearest_in_groups(groups: Array) -> Node2D:
	var best: Node2D = null
	var best_d := 1e9
	for g in groups:
		for n in get_tree().get_nodes_in_group(str(g)):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			var d := global_position.distance_to((n as Node2D).global_position)
			if d < best_d:
				best_d = d
				best = n
	return best


func _spend_on(target: Node) -> void:
	if _spent:
		return
	# Boss core absorbs shots only when vulnerable; otherwise bullets pass through to parts.
	if target.is_in_group("boss_core") and target.has_method("is_damageable") and not target.is_damageable():
		return
	var applied := true
	if target.has_method("apply_damage"):
		var result = target.apply_damage(damage)
		if typeof(result) == TYPE_BOOL:
			applied = result
	if not applied:
		return
	_spent = true
	if explode_radius > 0.0:
		_explode()
	queue_free()


func _explode() -> void:
	for n in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(n) and global_position.distance_to(n.global_position) <= explode_radius:
			if n.has_method("apply_damage"):
				n.apply_damage(damage * 0.5)
	for n in get_tree().get_nodes_in_group("boss_parts"):
		if is_instance_valid(n) and global_position.distance_to(n.global_position) <= explode_radius:
			if n.has_method("apply_damage"):
				n.apply_damage(damage * 0.5)
