extends Area2D
class_name Pickup

var data: Dictionary = {}
var fall_speed: float = 60.0
var _collected: bool = false


func setup(pickup_data: Dictionary) -> void:
	data = pickup_data
	fall_speed = float(data.get("fall_speed", 60.0))
	EntityUtil.ensure_circle_collision(self, 12.0)
	var col := AssetRegistry.color_from_hex(str(data.get("color_hex", "#FFFFFF")))
	AssetRegistry.attach_sprite_or_rect(self, "pickups", str(data.get("code", "")), Vector2(24, 24), col)
	collision_layer = 16
	collision_mask = 1
	if not body_entered.is_connected(_on_body):
		body_entered.connect(_on_body)
	if not area_entered.is_connected(_on_area):
		area_entered.connect(_on_area)
	monitoring = true
	add_to_group("pickups")


func _physics_process(delta: float) -> void:
	if _collected:
		return
	position.y += fall_speed * delta
	position.y += sin(Time.get_ticks_msec() * 0.01 + position.x) * 0.15
	var cfg := ContentDB.get_config()
	if position.y > float(cfg.get("playfield_height", 640)) + 30:
		queue_free()
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var magnet := float(cfg.get("pickup_magnet_radius", 40))
	var dist := global_position.distance_to(player.global_position)
	if dist < magnet:
		global_position = global_position.move_toward(player.global_position, 220.0 * delta)
	# Reliable collect (CharacterBody2D + Area2D can miss body_entered under scale).
	if dist < 18.0:
		_collect(player)


func _on_body(body: Node) -> void:
	if body.is_in_group("player"):
		_collect(body)


func _on_area(area: Area2D) -> void:
	if area.is_in_group("player"):
		_collect(area)


func _collect(player: Node) -> void:
	if _collected:
		return
	_collected = true
	AudioManager.play_sfx("pickup")
	_apply(player)
	_show_pickup_banner()
	if player.has_signal("stats_changed"):
		player.stats_changed.emit()
	queue_free()


func _apply(player: Node) -> void:
	var et := str(data.get("effect_type", ""))
	var amount := float(data.get("amount", 0))
	match et:
		"heal":
			if player.has_method("heal"):
				player.heal(int(amount))
		"armor":
			if player.has_method("add_armor"):
				player.add_armor(int(amount))
		"invuln":
			if player.has_method("grant_invuln"):
				player.grant_invuln(float(data.get("duration_sec", 3.0)))
		"score":
			GameState.add_score(int(amount))
		"weapon":
			var wcode := str(data.get("weapon_code", ""))
			GameState.unlocked_weapons[wcode] = true
			GameState.current_weapon = wcode
			GameState.grant_ammo(wcode, int(data.get("ammo_grant", 0)))
		"multishot":
			GameState.multishot_bonus = int(amount)
			GameState.multishot_timer = float(data.get("duration_sec", 8.0))


func _show_pickup_banner() -> void:
	var parent := get_tree().get_first_node_in_group("playfield")
	if parent == null:
		parent = get_parent()
	var title := ContentDB.tr_field(data.get("title", {}))
	var detail := _effect_detail()
	var msg := title if detail.is_empty() else "%s — %s" % [title, detail]
	var col := AssetRegistry.color_from_hex(str(data.get("color_hex", "#FFE566")), Color(1, 0.9, 0.4))
	FloatingText.spawn(parent, global_position + Vector2(0, -10), msg, col)


func _effect_detail() -> String:
	var et := str(data.get("effect_type", ""))
	var amount := float(data.get("amount", 0))
	var dur := float(data.get("duration_sec", 0))
	var locale := GameState.locale
	match et:
		"heal":
			return ("+%d HP" % int(amount)) if locale == "en" else ("+%d корпус" % int(amount))
		"armor":
			return ("+%d armor" % int(amount)) if locale == "en" else ("+%d броня" % int(amount))
		"invuln":
			return ("%.0fs invuln" % dur) if locale == "en" else ("неуязв. %.0fs" % dur)
		"score":
			return ("+%d" % int(amount))
		"weapon":
			var wname := ContentDB.t("weapons", str(data.get("weapon_code", "")))
			var ammo := int(data.get("ammo_grant", 0))
			if locale == "en":
				return "%s +%d ammo" % [wname, ammo]
			return "%s +%d патр." % [wname, ammo]
		"multishot":
			if locale == "en":
				return "+%d shots, %.0fs" % [int(amount), dur]
			return "+%d снарядов, %.0fs" % [int(amount), dur]
		_:
			return ""
