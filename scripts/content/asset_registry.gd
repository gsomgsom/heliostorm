extends Node
## Resolves art/audio paths; falls back to runtime primitives.

## Built once in _ready; also assignable to Control roots that sit under
## CanvasLayer/Node2D (window theme does not propagate there reliably).
var ui_theme: Theme


func _ready() -> void:
	_apply_ui_theme()


## Apply the game theme to a Control subtree (e.g. HUD roots on game_level).
func apply_theme(control: Control) -> void:
	if control and ui_theme:
		control.theme = ui_theme


## Window-wide theme: UI font + 9-slice button/panel from assets (TZ U1-U3).
func _apply_ui_theme() -> void:
	var theme := Theme.new()
	var font: Font = null
	if ResourceLoader.exists("res://assets/fonts/ui.ttf"):
		font = load("res://assets/fonts/ui.ttf") as Font
	if font:
		theme.default_font = font
		theme.default_font_size = 24
	# 5 px breathing room around every Label's text.
	var label_sb := StyleBoxEmpty.new()
	label_sb.content_margin_left = 5
	label_sb.content_margin_right = 5
	label_sb.content_margin_top = 5
	label_sb.content_margin_bottom = 5
	theme.set_stylebox("normal", "Label", label_sb)
	var btn_tex := load_texture("ui", "button_9slice")
	if btn_tex:
		var states := {
			"normal": Color.WHITE,
			"hover": Color(1.25, 1.25, 1.35),
			"pressed": Color(0.75, 0.75, 0.85),
			"disabled": Color(0.6, 0.6, 0.65, 0.7),
			"focus": Color.WHITE,
		}
		for state in states:
			var sb := StyleBoxTexture.new()
			sb.texture = btn_tex
			sb.texture_margin_left = 12
			sb.texture_margin_right = 12
			sb.texture_margin_top = 12
			sb.texture_margin_bottom = 12
			# 9-slice border art is 12 px; keep text ~5 px clear of it.
			sb.content_margin_left = 21
			sb.content_margin_right = 21
			sb.content_margin_top = 11
			sb.content_margin_bottom = 11
			sb.modulate_color = states[state]
			theme.set_stylebox(state, "Button", sb)
	var panel_tex := load_texture("ui", "panel_9slice")
	if panel_tex:
		for cls in ["Panel", "PanelContainer", "TabContainer"]:
			var sbp := StyleBoxTexture.new()
			sbp.texture = panel_tex
			sbp.texture_margin_left = 24
			sbp.texture_margin_right = 24
			sbp.texture_margin_top = 24
			sbp.texture_margin_bottom = 24
			sbp.content_margin_left = 17
			sbp.content_margin_right = 17
			sbp.content_margin_top = 17
			sbp.content_margin_bottom = 17
			theme.set_stylebox("panel", cls, sbp)
	ui_theme = theme
	get_window().theme = theme


## Atlas explosion (fx/explosion_small 6f@16fps, fx/explosion_large 8f@12fps).
## Falls back to a polygon burst when the texture is missing.
func spawn_explosion(parent: Node, local_pos: Vector2, large: bool = false, scale_mult: float = 1.0) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var code := "explosion_large" if large else "explosion_small"
	AudioManager.play_sfx(code)
	var frames := 8 if large else 6
	var fps := 12.0 if large else 16.0
	var tex := load_texture("fx", code)
	if tex == null:
		_spawn_burst_fallback(parent, local_pos, scale_mult)
		return
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.hframes = frames
	spr.frame = 0
	spr.position = local_pos
	spr.z_index = 120
	spr.scale = Vector2(scale_mult, scale_mult)
	parent.add_child(spr)
	var tw := spr.create_tween()
	tw.tween_property(spr, "frame", frames - 1, float(frames) / fps)
	tw.tween_callback(spr.queue_free)


func _spawn_burst_fallback(parent: Node, local_pos: Vector2, scale_mult: float) -> void:
	var burst := Polygon2D.new()
	burst.polygon = PackedVector2Array([
		Vector2(0, -16), Vector2(14, 0), Vector2(0, 16), Vector2(-14, 0),
	])
	burst.color = Color(1, 0.85, 0.3, 0.95)
	burst.z_index = 120
	burst.position = local_pos
	parent.add_child(burst)
	var tw := parent.create_tween()
	tw.tween_property(burst, "scale", Vector2(2.2, 2.2) * scale_mult, 0.15)
	tw.parallel().tween_property(burst, "modulate:a", 0.0, 0.15)
	tw.tween_callback(burst.queue_free)


func texture_path(kind: String, code: String, ext: String = "png") -> String:
	return "res://assets/%s/%s.%s" % [kind, code, ext]


func has_texture(kind: String, code: String) -> bool:
	return ResourceLoader.exists(texture_path(kind, code))


func load_texture(kind: String, code: String) -> Texture2D:
	var path := texture_path(kind, code)
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func audio_path(kind: String, code: String, ext: String = "ogg") -> String:
	return "res://assets/audio/%s/%s.%s" % [kind, code, ext]


func play_sfx(_player: Node, code: String) -> void:
	AudioManager.play_sfx(code)


func make_rect_poly(parent: Node, size: Vector2, color: Color, centered: bool = true) -> Polygon2D:
	var poly := Polygon2D.new()
	var hw := size.x * 0.5
	var hh := size.y * 0.5
	if centered:
		poly.polygon = PackedVector2Array([
			Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(hw, hh), Vector2(-hw, hh)
		])
	else:
		poly.polygon = PackedVector2Array([
			Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, size.y), Vector2(0, size.y)
		])
	poly.color = color
	parent.add_child(poly)
	return poly


func make_triangle_ship(parent: Node, size: Vector2, color: Color) -> Polygon2D:
	var poly := Polygon2D.new()
	var hw := size.x * 0.5
	var hh := size.y * 0.5
	poly.polygon = PackedVector2Array([
		Vector2(0, -hh),
		Vector2(hw, hh),
		Vector2(0, hh * 0.45),
		Vector2(-hw, hh),
	])
	poly.color = color
	parent.add_child(poly)
	return poly


func color_from_hex(hex: String, fallback: Color = Color.WHITE) -> Color:
	if hex.is_empty():
		return fallback
	return Color.html(hex)


## Prefer texture at assets/{kind}/{code}.png; otherwise draw a colored primitive.
func attach_sprite_or_rect(parent: Node, kind: String, code: String, size: Vector2, color: Color) -> Node2D:
	var tex := load_texture(kind, code)
	if tex != null:
		var sprite := Sprite2D.new()
		sprite.texture = tex
		sprite.centered = true
		parent.add_child(sprite)
		return sprite
	return make_rect_poly(parent, size, color)


func attach_sprite_or_ship(parent: Node, kind: String, code: String, size: Vector2, color: Color) -> Node2D:
	var tex := load_texture(kind, code)
	if tex != null:
		var sprite := Sprite2D.new()
		sprite.texture = tex
		sprite.centered = true
		parent.add_child(sprite)
		return sprite
	return make_triangle_ship(parent, size, color)
