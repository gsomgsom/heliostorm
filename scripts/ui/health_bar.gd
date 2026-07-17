extends Node2D
class_name HealthBar
## Compact HP bar above an enemy / boss part (playfield Node2D).


var max_hp: float = 1.0
var current_hp: float = 1.0
var bar_width: float = 28.0
var bar_height: float = 4.0
var offset: Vector2 = Vector2(0, -22)
var always_visible: bool = false
var _hide_timer: float = 0.0
var _bg: Polygon2D
var _fill: Polygon2D
var _armor: Polygon2D


func _ready() -> void:
	z_index = 150
	position = offset
	_bg = Polygon2D.new()
	_bg.color = Color(0.08, 0.08, 0.1, 0.85)
	add_child(_bg)
	_fill = Polygon2D.new()
	_fill.color = Color(0.25, 0.95, 0.45, 0.95)
	add_child(_fill)
	_armor = Polygon2D.new()
	_armor.color = Color(0.3, 0.75, 1.0, 0.9)
	_armor.visible = false
	add_child(_armor)
	visible = always_visible
	_rebuild()


func configure(p_max: float, p_width: float = 28.0, p_offset_y: float = -22.0, p_always: bool = false) -> void:
	max_hp = maxf(p_max, 0.001)
	current_hp = max_hp
	bar_width = p_width
	offset = Vector2(0, p_offset_y)
	position = offset
	always_visible = p_always
	if is_inside_tree():
		visible = always_visible
		_rebuild()


func set_values(hp: float, p_max: float = -1.0, armor: float = 0.0) -> void:
	if p_max > 0.0:
		max_hp = p_max
	current_hp = clampf(hp, 0.0, max_hp)
	_hide_timer = 2.2
	visible = true
	_rebuild(armor)


func _process(delta: float) -> void:
	if always_visible:
		return
	if _hide_timer > 0.0:
		_hide_timer -= delta
		if _hide_timer <= 0.0 and current_hp >= max_hp:
			visible = false


func _rebuild(armor: float = 0.0) -> void:
	if _bg == null:
		return
	var hw := bar_width * 0.5
	var hh := bar_height * 0.5
	_bg.polygon = PackedVector2Array([
		Vector2(-hw - 1, -hh - 1), Vector2(hw + 1, -hh - 1),
		Vector2(hw + 1, hh + 1), Vector2(-hw - 1, hh + 1),
	])
	var ratio := clampf(current_hp / max_hp, 0.0, 1.0)
	var fill_r := -hw + bar_width * ratio
	_fill.polygon = PackedVector2Array([
		Vector2(-hw, -hh), Vector2(fill_r, -hh),
		Vector2(fill_r, hh), Vector2(-hw, hh),
	])
	if ratio > 0.55:
		_fill.color = Color(0.25, 0.95, 0.45, 0.95)
	elif ratio > 0.25:
		_fill.color = Color(0.95, 0.85, 0.25, 0.95)
	else:
		_fill.color = Color(0.95, 0.3, 0.25, 0.95)

	if armor > 0.0:
		_armor.visible = true
		var ah := hh + 2.0
		_armor.polygon = PackedVector2Array([
			Vector2(-hw, hh + 1), Vector2(hw, hh + 1),
			Vector2(hw, ah + 2), Vector2(-hw, ah + 2),
		])
	else:
		_armor.visible = false
