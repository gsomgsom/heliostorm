extends CharacterBody2D
class_name PlayerShip

signal died
signal stats_changed

## TZ_sfx.md §4.1: plasma maps to the blaster sound, rail to the laser one.
const SHOT_SFX := {
	"wpn_blaster": "shot_blaster",
	"wpn_spread": "shot_spread",
	"wpn_laser": "shot_laser",
	"wpn_missile": "shot_missile",
	"wpn_plasma": "shot_blaster",
	"wpn_rail": "shot_laser",
}

var max_hp: int = 5
var hp: int = 5
var armor: int = 0
var invuln_timer: float = 0.0
var fire_cooldown: float = 0.0
var _weapon_codes: Array = []
var _play_w: float = 360.0
var _play_h: float = 640.0

## Active screen pointers (touch index or -1 for mouse) → viewport position.
var _pointers: Dictionary = {}
var _mouse_held: bool = false


func _ready() -> void:
	add_to_group("player")
	var cfg := ContentDB.get_config()
	_play_w = float(cfg.get("playfield_width", 360))
	_play_h = float(cfg.get("playfield_height", 640))
	max_hp = int(cfg.get("max_hp", 5))
	hp = GameState.hp
	armor = GameState.armor
	var r := float(cfg.get("player_hitbox_radius", 10))
	var cs := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs == null:
		cs = CollisionShape2D.new()
		cs.name = "CollisionShape2D"
		add_child(cs)
	var circle := CircleShape2D.new()
	circle.radius = r
	cs.shape = circle
	_build_visual()
	_weapon_codes = GameState.WEAPON_ORDER.duplicate()
	position = Vector2(_play_w * 0.5, _play_h * 0.82)
	collision_layer = 1
	collision_mask = 0


func _build_visual() -> void:
	# TZ A1/A2: pivot (24, 28). Sprite offset = frame_size/2 - pivot,
	# so the pivot pixel lands on the node origin.
	var idle_tex := AssetRegistry.load_texture("ships", "player_spark")
	var thrust_tex := AssetRegistry.load_texture("ships", "player_spark_thrust")
	if thrust_tex != null:
		# The hull in the thrust atlas is drawn slightly bigger/lower than the
		# idle sprite, so swapping whole sprites makes the ship "jump".
		# Instead the hull is always the idle sprite and only the exhaust
		# flame (bottom 12 px of each 48x64 atlas frame) is drawn behind it.
		var flame_region := AtlasTexture.new()
		flame_region.atlas = thrust_tex
		flame_region.region = Rect2(0, 52, 48, 12)
		var flame := Sprite2D.new()
		flame.name = "ThrustFlame"
		flame.texture = flame_region
		flame.centered = true
		# Idle hull bottom edge sits at y=+20 in node coords (pivot 24,28).
		flame.position = Vector2(0, 20 + 6)
		flame.show_behind_parent = true
		flame.visible = false  # switched on while moving
		add_child(flame)
		# 2-frame flame animation @ 12 FPS (TZ A2).
		var timer := Timer.new()
		timer.wait_time = 1.0 / 12.0
		timer.autostart = true
		timer.timeout.connect(func():
			flame_region.region.position.x = 48.0 - flame_region.region.position.x
		)
		add_child(timer)
	if idle_tex != null:
		var idle := Sprite2D.new()
		idle.name = "ShipIdle"
		idle.texture = idle_tex
		idle.centered = true
		idle.offset = Vector2(24, 24) - Vector2(24, 28)  # 48x48, pivot (24, 28)
		add_child(idle)
	else:
		var body := AssetRegistry.attach_sprite_or_ship(self, "ships", "player_spark", Vector2(48, 48), Color.html("#7EC8FF"))
		body.position = Vector2(24, 24) - Vector2(24, 28)
	# TZ A3: shield aura, visible while invulnerable.
	var shield_tex := AssetRegistry.load_texture("fx", "player_shield")
	if shield_tex != null:
		var shield := Sprite2D.new()
		shield.name = "ShieldAura"
		shield.texture = shield_tex
		shield.centered = true
		shield.visible = false
		shield.z_index = 5
		add_child(shield)


func _update_ship_visual(moving: bool) -> void:
	var flame := get_node_or_null("ThrustFlame") as Sprite2D
	if flame != null:
		flame.visible = moving


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_pointers[st.index] = st.position
		else:
			_pointers.erase(st.index)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if _pointers.has(sd.index):
			_pointers[sd.index] = sd.position
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		# On touchscreens mouse is emulated from touch — ignore to avoid double-tracking.
		if DisplayServer.is_touchscreen_available():
			return
		var mb := event as InputEventMouseButton
		_mouse_held = mb.pressed
		if _mouse_held:
			_pointers[-1] = mb.position
		else:
			_pointers.erase(-1)
	elif event is InputEventMouseMotion and _mouse_held and not DisplayServer.is_touchscreen_available():
		_pointers[-1] = (event as InputEventMouseMotion).position


func _physics_process(delta: float) -> void:
	if GameState.multishot_timer > 0.0:
		GameState.multishot_timer -= delta
		if GameState.multishot_timer <= 0.0:
			GameState.multishot_bonus = 0
	var shield := get_node_or_null("ShieldAura") as Sprite2D
	if invuln_timer > 0.0:
		invuln_timer -= delta
		modulate.a = 0.35 if fmod(invuln_timer * 10.0, 1.0) < 0.5 else 1.0
		if shield:
			shield.visible = true
			shield.rotation += delta * 1.5
	else:
		modulate.a = 1.0
		if shield:
			shield.visible = false

	var cfg := ContentDB.get_config()
	var speed := float(cfg.get("player_move_speed", 220))
	var pointer_held := not _pointers.is_empty()

	var moving := false
	if pointer_held:
		var target := _clamp_playfield(_viewport_to_playfield(_primary_pointer_pos()))
		moving = position.distance_to(target) > 2.0
		position = position.move_toward(target, speed * delta)
		velocity = Vector2.ZERO
	else:
		var dir := Vector2(
			Input.get_axis("move_left", "move_right"),
			Input.get_axis("move_up", "move_down")
		)
		if dir.length() > 1.0:
			dir = dir.normalized()
		moving = dir != Vector2.ZERO
		velocity = dir * speed
		move_and_slide()
	_update_ship_visual(moving)
	position.x = clampf(position.x, 16.0, _play_w - 16.0)
	position.y = clampf(position.y, 24.0, _play_h - 16.0)

	for i in range(6):
		if Input.is_action_just_pressed("weapon_%d" % (i + 1)):
			var code: String = _weapon_codes[i]
			if GameState.unlocked_weapons.get(code, false):
				GameState.current_weapon = code
				stats_changed.emit()

	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	var want_fire := Input.is_action_pressed("fire") or pointer_held
	if want_fire and fire_cooldown <= 0.0:
		_try_fire()


func _primary_pointer_pos() -> Vector2:
	# Prefer the lowest touch index (first finger); mouse uses -1.
	var best_key := 999999
	var best_pos := Vector2.ZERO
	for k in _pointers.keys():
		var ik := int(k)
		if ik < best_key:
			best_key = ik
			best_pos = _pointers[k]
	return best_pos


func _viewport_to_playfield(viewport_pos: Vector2) -> Vector2:
	var parent_n := get_parent() as Node2D
	if parent_n == null:
		return viewport_pos
	var canvas_pos := get_viewport().get_canvas_transform().affine_inverse() * viewport_pos
	return parent_n.to_local(canvas_pos)


func _clamp_playfield(p: Vector2) -> Vector2:
	return Vector2(
		clampf(p.x, 16.0, _play_w - 16.0),
		clampf(p.y, 24.0, _play_h - 16.0)
	)


func _try_fire() -> void:
	var wcode := GameState.current_weapon
	var w := ContentDB.get_item("weapons", wcode)
	if w.is_empty():
		return
	var cost := int(w.get("ammo_cost_per_shot", 0))
	if not GameState.try_consume_ammo(wcode, cost):
		# fallback to blaster
		if wcode != "wpn_blaster":
			GameState.current_weapon = "wpn_blaster"
			stats_changed.emit()
			_try_fire()
		return

	var cd := float(w.get("cooldown_sec", 0.25))
	var fr := GameState.get_weapon_stat_bonus(wcode, "fire_rate")
	cd *= maxf(0.25, 1.0 - fr)
	fire_cooldown = cd

	var dmg := float(w.get("base_damage", 1.0))
	dmg *= 1.0 + GameState.get_weapon_stat_bonus(wcode, "damage")
	var pcount := int(w.get("base_projectile_count", 1)) + int(GameState.get_weapon_stat_bonus(wcode, "projectile_count")) + GameState.multishot_bonus
	var streams := int(w.get("base_stream_count", 1)) + int(GameState.get_weapon_stat_bonus(wcode, "stream_count"))
	var spread := float(w.get("spread_deg", 0.0))
	spread *= 1.0 + GameState.get_weapon_stat_bonus(wcode, "area") * 0.5
	var area_bonus := GameState.get_weapon_stat_bonus(wcode, "area")
	var prj := ContentDB.get_item("projectiles", str(w.get("projectile_code", "")))

	var stream_angles: Array = []
	if streams <= 1:
		stream_angles = [0.0]
	else:
		var total := 20.0 + float(streams - 1) * 8.0
		for s in range(streams):
			stream_angles.append(lerp(-total * 0.5, total * 0.5, float(s) / float(streams - 1)))

	for sa in stream_angles:
		for i in range(pcount):
			var ang := float(sa)
			if pcount > 1:
				ang += lerp(-spread * 0.5, spread * 0.5, float(i) / float(pcount - 1))
			var dir := Vector2.UP.rotated(deg_to_rad(ang))
			_spawn_projectile(prj, dir, dmg, area_bonus)
	AudioManager.play_sfx(SHOT_SFX.get(wcode, "shot_blaster"))
	_flash_muzzle()
	stats_changed.emit()


func _flash_muzzle() -> void:
	var tex := AssetRegistry.load_texture("fx", "muzzle")
	if tex == null:
		return
	var flash := Sprite2D.new()
	flash.texture = tex
	flash.position = Vector2(0, -30)
	flash.z_index = 6
	add_child(flash)
	get_tree().create_timer(0.06).timeout.connect(func():
		if is_instance_valid(flash):
			flash.queue_free()
	)


func _spawn_projectile(data: Dictionary, dir: Vector2, dmg: float, area_bonus: float) -> void:
	var p := Projectile.new() as Projectile
	get_parent().add_child(p)
	# Local playfield coords (avoids scale inflating speed/offsets).
	p.position = position + Vector2(0, -28)
	p.setup(data, dir, true, dmg, area_bonus)


func apply_damage(amount: float) -> void:
	if invuln_timer > 0.0:
		return
	var dmg := int(ceil(amount))
	if armor > 0:
		var absorb: int = mini(armor, dmg)
		armor -= absorb
		GameState.armor = armor
		dmg -= absorb
	if dmg > 0:
		hp -= dmg
		GameState.hp = hp
	AudioManager.play_sfx("hit_player")
	invuln_timer = 0.6
	stats_changed.emit()
	if hp <= 0:
		_on_death()


func heal(amount: int) -> void:
	var cfg := ContentDB.get_config()
	hp = mini(int(cfg.get("max_hp", 5)), hp + amount)
	GameState.hp = hp
	stats_changed.emit()


func add_armor(amount: int) -> void:
	var cfg := ContentDB.get_config()
	armor = mini(int(cfg.get("max_armor", 5)), armor + amount)
	GameState.armor = armor
	stats_changed.emit()


func grant_invuln(sec: float) -> void:
	invuln_timer = maxf(invuln_timer, sec)
	stats_changed.emit()


func _on_death() -> void:
	AssetRegistry.spawn_explosion(get_parent(), position, true)
	GameState.lives -= 1
	if GameState.lives > 0:
		var cfg := ContentDB.get_config()
		hp = int(cfg.get("max_hp", 5))
		GameState.hp = hp
		armor = 0
		GameState.armor = 0
		invuln_timer = float(cfg.get("respawn_invuln_sec", 2.0))
		position = Vector2(_play_w * 0.5, _play_h * 0.82)
		stats_changed.emit()
	else:
		died.emit()
