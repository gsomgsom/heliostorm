extends Node2D

enum Phase { WAVES, BOSS, CLEARED, FAILED }

@onready var playfield: Node2D = $Playfield
@onready var hud: CanvasLayer = $HUD
@onready var pause_layer: CanvasLayer = $PauseLayer
@onready var end_layer: CanvasLayer = $EndLayer

var player: PlayerShip
var waves: WaveDirector
var boss: Boss
var phase: Phase = Phase.WAVES
var _paused: bool = false
var _hp_bar: TextureProgressBar
var _armor_bar: TextureProgressBar
var _weapon_icon: TextureRect


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.prepare_level_start()
	get_viewport().size_changed.connect(_fit_playfield)
	_fit_playfield()

	# Window theme does not propagate into CanvasLayer children — apply
	# the game UI theme (font + 9-slice) to every Control root explicitly.
	for root_path in ["HUD/Root", "PauseLayer/Root", "EndLayer/Root"]:
		AssetRegistry.apply_theme(get_node(root_path) as Control)

	playfield.add_to_group("playfield")
	_build_background()

	player = PlayerShip.new()
	playfield.add_child(player)
	player.died.connect(_on_player_died)
	player.stats_changed.connect(_refresh_hud)

	waves = WaveDirector.new()
	add_child(waves)
	waves.wave_started.connect(_on_wave_started)
	waves.all_waves_cleared.connect(_on_waves_cleared)

	var level := GameState.level_data()
	if level.is_empty():
		get_tree().change_scene_to_file("res://scenes/ui/victory.tscn")
		return
	AudioManager.play_music(str(level.get("music_tag", "stage_a")))
	waves.start_level(level, playfield)
	_build_hud_extras()
	_refresh_hud()
	_setup_ui_labels()
	pause_layer.visible = false
	pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	end_layer.visible = false
	end_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	playfield.process_mode = Node.PROCESS_MODE_PAUSABLE
	hud.process_mode = Node.PROCESS_MODE_ALWAYS


func _fit_playfield() -> void:
	if playfield == null:
		return
	var cfg := ContentDB.get_config()
	var pw := float(cfg.get("playfield_width", 360))
	var ph := float(cfg.get("playfield_height", 640))
	# Uniform fit into the viewport (letterbox / pillarbox via stretch aspect=keep).
	var vs := get_viewport_rect().size
	var scale_f := minf(vs.x / pw, vs.y / ph)
	playfield.scale = Vector2(scale_f, scale_f)
	playfield.position = (vs - Vector2(pw, ph) * scale_f) * 0.5


func _build_background() -> void:
	var level := GameState.level_data()
	var tag := str(level.get("bg_tag", "bg_debris"))
	var cfg := ContentDB.get_config()
	var pw := float(cfg.get("playfield_width", 360))
	var ph := float(cfg.get("playfield_height", 640))

	# Fallback base color under everything (also shows if far texture is missing).
	var colors := {
		"bg_debris": Color(0.05, 0.07, 0.12),
		"bg_patrol": Color(0.06, 0.05, 0.14),
		"bg_mines": Color(0.08, 0.06, 0.05),
		"bg_forge": Color(0.12, 0.05, 0.04),
		"bg_swarm": Color(0.04, 0.1, 0.06),
		"bg_mirror": Color(0.04, 0.1, 0.12),
		"bg_silence": Color(0.03, 0.03, 0.08),
		"bg_harvester": Color(0.06, 0.1, 0.04),
		"bg_gauntlet": Color(0.1, 0.04, 0.08),
		"bg_bastion": Color(0.04, 0.06, 0.14),
		"bg_descent": Color(0.08, 0.03, 0.1),
		"bg_heliostorm": Color(0.12, 0.08, 0.02),
	}
	var base: Color = colors.get(tag, Color(0.05, 0.06, 0.1))
	# Polygon2D (not ColorRect/Control) — Control children can paint over Node2D bullets.
	var flat := Polygon2D.new()
	flat.polygon = PackedVector2Array([
		Vector2(0, 0), Vector2(pw, 0), Vector2(pw, ph), Vector2(0, ph)
	])
	flat.color = base
	flat.z_index = -40
	playfield.add_child(flat)

	# Static far backdrop from assets/bg/{tag}_far.png (360x640, opaque).
	var far_tex := AssetRegistry.load_texture("bg", "%s_far" % tag)
	if far_tex != null:
		var far := Sprite2D.new()
		far.texture = far_tex
		far.centered = false
		far.z_index = -30
		playfield.add_child(far)

	# Scrolling parallax overlays: two wrapped copies each (mid slow, near fast).
	for layer in [["mid", 26.0, -20], ["near", 64.0, -10]]:
		var tex := AssetRegistry.load_texture("bg", "%s_%s" % [tag, str(layer[0])])
		if tex == null:
			continue
		for k in range(2):
			var spr := Sprite2D.new()
			spr.texture = tex
			spr.centered = false
			spr.z_index = int(layer[2])
			spr.position = Vector2(0, -ph * k)
			spr.set_meta("speed", float(layer[1]))
			spr.set_meta("wrap_h", ph)
			spr.add_to_group("parallax_bg")
			playfield.add_child(spr)

	# Extra star specks for motion depth (kept from placeholder version).
	for i in range(24):
		var star := Polygon2D.new()
		var s := randf_range(1.0, 2.5)
		star.polygon = PackedVector2Array([Vector2(0, 0), Vector2(s, 0), Vector2(s, s), Vector2(0, s)])
		star.color = Color(1, 1, 1, randf_range(0.2, 0.6))
		star.position = Vector2(randf() * pw, randf() * ph)
		star.z_index = -25
		star.set_meta("speed", randf_range(20, 70))
		star.add_to_group("parallax_stars")
		playfield.add_child(star)


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("pause_game"):
		_toggle_pause()
		return
	if _paused or get_tree().paused:
		return
	var ph := float(ContentDB.get_config().get("playfield_height", 640))
	for star in get_tree().get_nodes_in_group("parallax_stars"):
		star.position.y += float(star.get_meta("speed", 40)) * delta
		if star.position.y > ph:
			star.position.y = -2
			star.position.x = randf() * float(ContentDB.get_config().get("playfield_width", 360))
	for layer in get_tree().get_nodes_in_group("parallax_bg"):
		layer.position.y += float(layer.get_meta("speed", 30)) * delta
		var wrap_h := float(layer.get_meta("wrap_h", ph))
		if layer.position.y >= wrap_h:
			layer.position.y -= wrap_h * 2.0


func _toggle_pause() -> void:
	_paused = not _paused
	get_tree().paused = _paused
	pause_layer.visible = _paused
	pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS


func _on_wave_started(index: int, total: int) -> void:
	var label: Label = hud.get_node("Root/WaveLabel")
	label.text = "%s %d/%d" % [ContentDB.ui("ui_wave"), index, total]


func _on_waves_cleared() -> void:
	var level := GameState.level_data()
	var boss_code := str(level.get("boss_code", ""))
	if boss_code.is_empty():
		_level_cleared()
		return
	phase = Phase.BOSS
	AudioManager.play_music("boss")
	boss = Boss.new()
	playfield.add_child(boss)
	boss.setup(ContentDB.get_item("bosses", boss_code), float(level.get("difficulty_mult", 1.0)))
	boss.defeated.connect(_level_cleared)
	hud.get_node("Root/WaveLabel").text = ContentDB.ui("ui_boss")


func _show_end() -> void:
	_paused = true
	get_tree().paused = true
	end_layer.visible = true
	end_layer.process_mode = Node.PROCESS_MODE_ALWAYS


func _level_cleared() -> void:
	if phase == Phase.CLEARED:
		return
	phase = Phase.CLEARED
	AudioManager.stop_music()
	var level := GameState.level_data()
	GameState.add_score(int(level.get("clear_bonus_score", 0)))
	GameState.save_game()
	# Let the boss death explosions play out before pausing for the end screen.
	await get_tree().create_timer(1.1).timeout
	_show_end()
	end_layer.get_node("Root/Title").text = ContentDB.ui("ui_level_clear")
	end_layer.get_node("Root/Subtitle").text = ContentDB.tr_field(level.get("title", {}))
	end_layer.get_node("Root/NextButton").text = ContentDB.ui("ui_hangar")
	end_layer.get_node("Root/NextButton").pressed.connect(_to_hangar_after_clear, CONNECT_ONE_SHOT)


func _to_hangar_after_clear() -> void:
	get_tree().paused = false
	var has_more := GameState.advance_level()
	GameState.save_game()
	if has_more:
		get_tree().change_scene_to_file("res://scenes/meta/hangar.tscn")
	else:
		get_tree().change_scene_to_file("res://scenes/ui/victory.tscn")


func _on_player_died() -> void:
	phase = Phase.FAILED
	AudioManager.stop_music()
	_show_end()
	var can_cont := GameState.score >= int(ContentDB.get_config().get("continue_cost", 5000)) \
		and GameState.continues_used < int(ContentDB.get_config().get("max_continues", 3))
	if can_cont:
		end_layer.get_node("Root/Title").text = ContentDB.ui("ui_continue_prompt")
		end_layer.get_node("Root/Subtitle").text = "%s: %d" % [ContentDB.ui("ui_score"), GameState.score]
		end_layer.get_node("Root/NextButton").text = ContentDB.ui("ui_continue")
		end_layer.get_node("Root/NextButton").pressed.connect(_do_continue, CONNECT_ONE_SHOT)
	else:
		end_layer.get_node("Root/Title").text = ContentDB.ui("ui_game_over")
		end_layer.get_node("Root/Subtitle").text = "%s: %d" % [ContentDB.ui("ui_score"), GameState.score]
		end_layer.get_node("Root/NextButton").text = ContentDB.ui("ui_new_game")
		end_layer.get_node("Root/NextButton").pressed.connect(_restart, CONNECT_ONE_SHOT)


func _do_continue() -> void:
	if GameState.try_continue():
		end_layer.visible = false
		_paused = false
		get_tree().paused = false
		phase = Phase.WAVES
		player.hp = GameState.hp
		player.armor = GameState.armor
		player.invuln_timer = float(ContentDB.get_config().get("respawn_invuln_sec", 2))
		_refresh_hud()


func _restart() -> void:
	get_tree().paused = false
	GameState.reset_run()
	get_tree().change_scene_to_file("res://scenes/meta/hangar.tscn")


func _build_hud_extras() -> void:
	# HP / armor bars (assets/ui/bar_*.png) + current weapon icon (assets/ui/icon_wpn_*.png).
	var root := hud.get_node("Root")
	var bg_tex := AssetRegistry.load_texture("ui", "bar_bg")
	var hp_tex := AssetRegistry.load_texture("ui", "bar_hp_fill")
	var armor_tex := AssetRegistry.load_texture("ui", "bar_armor_fill")
	if bg_tex and hp_tex:
		_hp_bar = TextureProgressBar.new()
		_hp_bar.texture_under = bg_tex
		_hp_bar.texture_progress = hp_tex
		_hp_bar.position = Vector2(160, 93)
		root.add_child(_hp_bar)
	if bg_tex and armor_tex:
		_armor_bar = TextureProgressBar.new()
		_armor_bar.texture_under = bg_tex
		_armor_bar.texture_progress = armor_tex
		_armor_bar.position = Vector2(160, 129)
		root.add_child(_armor_bar)
	_weapon_icon = TextureRect.new()
	_weapon_icon.position = Vector2(12, 192)
	_weapon_icon.custom_minimum_size = Vector2(32, 32)
	_weapon_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	root.add_child(_weapon_icon)


func _refresh_hud() -> void:
	var root := hud.get_node("Root")
	root.get_node("ScoreLabel").text = "%s: %d" % [ContentDB.ui("ui_score"), GameState.score]
	root.get_node("LivesLabel").text = "%s: %d" % [ContentDB.ui("ui_lives"), GameState.lives]
	root.get_node("HpLabel").text = "%s: %d" % [ContentDB.ui("ui_hp"), player.hp if player else GameState.hp]
	root.get_node("ArmorLabel").text = "%s: %d" % [ContentDB.ui("ui_armor"), player.armor if player else GameState.armor]
	var cfg := ContentDB.get_config()
	if _hp_bar:
		_hp_bar.max_value = float(cfg.get("max_hp", 5))
		_hp_bar.value = float(player.hp if player else GameState.hp)
	if _armor_bar:
		_armor_bar.max_value = float(cfg.get("max_armor", 5))
		_armor_bar.value = float(player.armor if player else GameState.armor)
	var wcode := GameState.current_weapon
	var wtitle := ContentDB.t("weapons", wcode)
	var am := GameState.get_ammo(wcode)
	var ammo_s := "∞" if am < 0 else str(am)
	root.get_node("WeaponLabel").text = "%s: %s [%s]" % [ContentDB.ui("ui_weapon"), wtitle, ammo_s]
	if _weapon_icon:
		_weapon_icon.texture = AssetRegistry.load_texture("ui", "icon_%s" % wcode)


func _setup_ui_labels() -> void:
	pause_layer.get_node("Root/Title").text = ContentDB.ui("ui_pause")
	pause_layer.get_node("Root/ResumeButton").text = ContentDB.ui("ui_resume")
	pause_layer.get_node("Root/ResumeButton").pressed.connect(func():
		_paused = false
		get_tree().paused = false
		pause_layer.visible = false
	)
	pause_layer.get_node("Root/SettingsButton").text = ContentDB.ui("ui_settings")
	pause_layer.get_node("Root/SettingsButton").pressed.connect(_open_settings)


func _open_settings() -> void:
	var dlg := (load("res://scenes/ui/settings_dialog.tscn") as PackedScene).instantiate()
	pause_layer.get_node("Root").add_child(dlg)
	dlg.locale_changed.connect(func():
		_setup_pause_texts()
		_refresh_hud()
	)


func _setup_pause_texts() -> void:
	pause_layer.get_node("Root/Title").text = ContentDB.ui("ui_pause")
	pause_layer.get_node("Root/ResumeButton").text = ContentDB.ui("ui_resume")
	pause_layer.get_node("Root/SettingsButton").text = ContentDB.ui("ui_settings")
