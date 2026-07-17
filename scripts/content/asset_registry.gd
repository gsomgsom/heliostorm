extends Node
## Resolves art/audio paths; falls back to runtime primitives.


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


func play_sfx(player: Node, code: String) -> void:
	# Placeholder: no-op if asset missing; reserved for future WAV/OGG.
	var path_wav := audio_path("sfx", code, "wav")
	var path_ogg := audio_path("sfx", code, "ogg")
	if ResourceLoader.exists(path_wav) or ResourceLoader.exists(path_ogg):
		pass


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
