extends Control

## Menu backdrop: the Heliostorm (level 12) parallax set, scrolling as if
## a run is in progress. Playfield-local size is 360x640, scaled to cover.
const BG_TAG := "bg_heliostorm"
const BG_W := 360.0
const BG_H := 640.0

var _wired: bool = false
var _bg_root: Node2D
var _ghost_a: Label
var _ghost_b: Label


func _ready() -> void:
	AudioManager.play_music("menu")
	AssetRegistry.apply_theme(self)
	_build_parallax_bg()
	_build_title_glitch()
	_refresh_labels()
	if not _wired:
		$VBox/NewGameButton.pressed.connect(_new_game)
		$VBox/ContinueButton.pressed.connect(_continue_game)
		$VBox/SettingsButton.pressed.connect(_open_settings)
		$VBox/QuitButton.pressed.connect(func(): get_tree().quit())
		# A fresher bundle may arrive from the CDN after the menu is shown.
		ContentDB.bundle_loaded.connect(_on_bundle_loaded)
		get_viewport().size_changed.connect(_fit_bg)
		_wired = true
	_glitch_loop()


func _refresh_labels() -> void:
	$TitleBox/Title.text = "HELIOSTORM"
	$TitleBox/Subtitle.text = ContentDB.ui("ui_tagline")
	$VBox/NewGameButton.text = ContentDB.ui("ui_new_game")
	$VBox/ContinueButton.text = ContentDB.ui("ui_continue")
	$VBox/SettingsButton.text = ContentDB.ui("ui_settings")
	$VBox/QuitButton.text = ContentDB.ui("ui_quit")
	$VBox/ContinueButton.disabled = not GameState.has_save()
	$VersionLabel.text = "bundle v%d · %s" % [ContentDB.version, ContentDB.project_code]
	if _ghost_a:
		_ghost_a.text = $TitleBox/Title.text
		_ghost_b.text = $TitleBox/Title.text


func _new_game() -> void:
	GameState.reset_run()
	GameState.save_game()
	get_tree().change_scene_to_file("res://scenes/meta/hangar.tscn")


func _continue_game() -> void:
	if GameState.load_game():
		get_tree().change_scene_to_file("res://scenes/meta/hangar.tscn")


func _open_settings() -> void:
	var dlg := (load("res://scenes/ui/settings_dialog.tscn") as PackedScene).instantiate()
	add_child(dlg)
	dlg.locale_changed.connect(_refresh_labels)


func _on_bundle_loaded(_version: int) -> void:
	_refresh_labels()


## ------------------------------------------------------- parallax backdrop

func _build_parallax_bg() -> void:
	_bg_root = Node2D.new()
	_bg_root.name = "ParallaxBG"
	add_child(_bg_root)
	move_child(_bg_root, 1)  # above the flat BG color, below all UI

	var far_tex := AssetRegistry.load_texture("bg", BG_TAG + "_far")
	if far_tex:
		var far := Sprite2D.new()
		far.texture = far_tex
		far.centered = false
		_bg_root.add_child(far)

	for layer in [["mid", 26.0], ["near", 64.0]]:
		var tex := AssetRegistry.load_texture("bg", "%s_%s" % [BG_TAG, str(layer[0])])
		if tex == null:
			continue
		for k in range(2):
			var spr := Sprite2D.new()
			spr.texture = tex
			spr.centered = false
			spr.position = Vector2(0, -BG_H * k)
			spr.set_meta("speed", float(layer[1]))
			spr.add_to_group("menu_parallax")
			_bg_root.add_child(spr)

	for i in range(24):
		var star := Polygon2D.new()
		var s := randf_range(1.0, 2.5)
		star.polygon = PackedVector2Array([Vector2(0, 0), Vector2(s, 0), Vector2(s, s), Vector2(0, s)])
		star.color = Color(1, 1, 1, randf_range(0.2, 0.6))
		star.position = Vector2(randf() * BG_W, randf() * BG_H)
		star.set_meta("speed", randf_range(20, 70))
		star.set_meta("star", true)
		star.add_to_group("menu_parallax")
		_bg_root.add_child(star)
	_fit_bg()


func _fit_bg() -> void:
	if _bg_root == null:
		return
	var vs := get_viewport_rect().size
	var s := maxf(vs.x / BG_W, vs.y / BG_H)
	_bg_root.scale = Vector2(s, s)
	_bg_root.position = Vector2((vs.x - BG_W * s) * 0.5, (vs.y - BG_H * s) * 0.5)


func _process(delta: float) -> void:
	for node in get_tree().get_nodes_in_group("menu_parallax"):
		node.position.y += float(node.get_meta("speed", 30)) * delta
		if node.get_meta("star", false):
			if node.position.y > BG_H:
				node.position.y = -2
				node.position.x = randf() * BG_W
		elif node.position.y >= BG_H:
			node.position.y -= BG_H * 2.0


## ------------------------------------------------------- title glitch

func _build_title_glitch() -> void:
	var title: Label = $TitleBox/Title
	title.pivot_offset = title.size * 0.5
	_ghost_a = _make_ghost(title, Color(1.0, 0.2, 0.45, 0.55))
	_ghost_b = _make_ghost(title, Color(0.2, 1.0, 1.0, 0.55))


func _make_ghost(src: Label, color: Color) -> Label:
	var g := Label.new()
	g.text = src.text
	g.add_theme_font_size_override("font_size",
		src.get_theme_font_size("font_size"))
	g.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	g.modulate = color
	g.visible = false
	g.show_behind_parent = true
	g.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	src.add_child(g)
	return g


func _glitch_loop() -> void:
	var title: Label = $TitleBox/Title
	while is_inside_tree():
		await get_tree().create_timer(randf_range(2.5, 5.0)).timeout
		if not is_inside_tree():
			return
		# 3 rapid flickers: RGB-split ghosts + slight squash of the title.
		for i in range(3):
			_ghost_a.visible = true
			_ghost_b.visible = true
			_ghost_a.position = Vector2(randf_range(-6, -2), randf_range(-3, 3))
			_ghost_b.position = Vector2(randf_range(2, 6), randf_range(-3, 3))
			title.pivot_offset = title.size * 0.5
			title.scale = Vector2(randf_range(0.97, 1.05), randf_range(0.92, 1.0))
			await get_tree().create_timer(randf_range(0.03, 0.06)).timeout
			if not is_inside_tree():
				return
			_ghost_a.visible = false
			_ghost_b.visible = false
			title.scale = Vector2.ONE
			await get_tree().create_timer(randf_range(0.02, 0.05)).timeout
			if not is_inside_tree():
				return
