extends Node2D
class_name FloatingText
## World-space popup (playfield coords). Drawn via Font — no Control overlay issues.


var _text: String = ""
var _color: Color = Color(1, 1, 1, 1)
var _life: float = 1.15
var _max_life: float = 1.15
var _rise: float = 48.0
var _font_size: int = 15


static func spawn(parent: Node, world_pos: Vector2, text: String, color: Color = Color(1, 1, 0.55)) -> void:
	if parent == null or text.is_empty():
		return
	var ft := FloatingText.new()
	parent.add_child(ft)
	ft.global_position = world_pos
	ft.setup(text, color)


func setup(text: String, color: Color) -> void:
	_text = text
	_color = color
	z_index = 200
	z_as_relative = false
	queue_redraw()


func _process(delta: float) -> void:
	position.y -= _rise * delta
	_life -= delta
	modulate.a = clampf(_life / _max_life, 0.0, 1.0)
	queue_redraw()
	if _life <= 0.0:
		queue_free()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	if font == null:
		return
	var size := _font_size
	# Soft shadow for readability on busy backgrounds.
	draw_string(font, Vector2(-1, 1), _text, HORIZONTAL_ALIGNMENT_CENTER, -1, size, Color(0, 0, 0, 0.75))
	draw_string(font, Vector2.ZERO, _text, HORIZONTAL_ALIGNMENT_CENTER, -1, size, _color)
