extends Control

@onready var score_label: Label = $Root/Header/ScoreLabel
@onready var level_label: Label = $Root/Header/LevelLabel
@onready var upgrades_list: VBoxContainer = $Root/Tabs/Upgrades/List
@onready var ammo_list: VBoxContainer = $Root/Tabs/Ammo/List
@onready var tab_container: TabContainer = $Root/Tabs
@onready var launch_btn: Button = $Root/LaunchButton
@onready var back_btn: Button = $Root/BackButton


func _ready() -> void:
	AudioManager.play_music("menu")
	AssetRegistry.apply_theme(self)
	tab_container.set_tab_title(0, ContentDB.ui("ui_shop_upgrades"))
	tab_container.set_tab_title(1, ContentDB.ui("ui_shop_ammo"))
	launch_btn.text = ContentDB.ui("ui_start_level")
	back_btn.text = ContentDB.ui("ui_quit")
	$Root/Header/Title.text = ContentDB.ui("ui_hangar")
	launch_btn.pressed.connect(_launch)
	back_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn"))
	_refresh()


func _refresh() -> void:
	score_label.text = "%s: %d" % [ContentDB.ui("ui_score"), GameState.score]
	var level := GameState.level_data()
	if level.is_empty():
		level_label.text = ContentDB.ui("ui_victory")
		launch_btn.disabled = true
	else:
		level_label.text = "%d. %s" % [int(level.get("order", 0)), ContentDB.tr_field(level.get("title", {}))]
		launch_btn.disabled = false
	_rebuild_upgrades()
	_rebuild_ammo()


func _clear_list(box: VBoxContainer) -> void:
	while box.get_child_count() > 0:
		var c := box.get_child(0)
		box.remove_child(c)
		c.free()


func _rebuild_upgrades() -> void:
	_clear_list(upgrades_list)
	var items: Array = ContentDB.all_items("weapon_upgrades")
	items.sort_custom(func(a, b): return str(a.get("weapon_code", "")) < str(b.get("weapon_code", "")))
	for upg in items:
		var code := str(upg.get("code", ""))
		var wcode := str(upg.get("weapon_code", ""))
		var lvl := GameState.get_upgrade_level(code)
		var max_lvl := int(upg.get("max_level", 0))
		var costs: Array = upg.get("costs", [])
		var price := int(costs[lvl]) if lvl < costs.size() else -1
		var row := HBoxContainer.new()
		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# Long labels must shrink (clip), not push the Buy button off-panel.
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var wname := ContentDB.t("weapons", wcode)
		var uname := ContentDB.tr_field(upg.get("title", {}))
		if lvl >= max_lvl:
			label.text = "%s · %s [%d/%d] — %s" % [wname, uname, lvl, max_lvl, ContentDB.ui("ui_owned")]
		else:
			label.text = "%s · %s [%d/%d] — %d" % [wname, uname, lvl, max_lvl, price]
		var btn := Button.new()
		btn.text = ContentDB.ui("ui_buy")
		btn.disabled = not GameState.can_buy_upgrade(code)
		btn.pressed.connect(_buy_upgrade.bind(code))
		row.add_child(label)
		row.add_child(btn)
		upgrades_list.add_child(row)


func _rebuild_ammo() -> void:
	_clear_list(ammo_list)
	for pack in ContentDB.all_items("shop_ammo"):
		var code := str(pack.get("code", ""))
		var wcode := str(pack.get("weapon_code", ""))
		var row := HBoxContainer.new()
		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var am := GameState.get_ammo(wcode)
		var ammo_s := "∞" if am < 0 else str(am)
		label.text = "%s (+%d) · %s: %s · %d" % [
			ContentDB.tr_field(pack.get("title", {})),
			int(pack.get("ammo_amount", 0)),
			ContentDB.ui("ui_ammo"),
			ammo_s,
			int(pack.get("price", 0)),
		]
		var btn := Button.new()
		btn.text = ContentDB.ui("ui_buy")
		btn.disabled = not GameState.can_buy_ammo(code)
		btn.pressed.connect(_buy_ammo.bind(code))
		row.add_child(label)
		row.add_child(btn)
		ammo_list.add_child(row)


func _buy_upgrade(code: String) -> void:
	if GameState.buy_upgrade(code):
		AudioManager.play_sfx("shop_buy")
		GameState.save_game()
		_refresh()


func _buy_ammo(code: String) -> void:
	if GameState.buy_ammo(code):
		AudioManager.play_sfx("shop_buy")
		GameState.save_game()
		_refresh()


func _launch() -> void:
	GameState.prepare_level_start()
	GameState.save_game()
	get_tree().change_scene_to_file("res://scenes/levels/game_level.tscn")
