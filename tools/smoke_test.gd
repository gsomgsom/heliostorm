extends Node
## Headless: godot --headless --path . --scene res://tools/smoke_test.tscn


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	print("SMOKE: ContentDB version=", ContentDB.version)
	print("SMOKE: levels=", ContentDB.levels_sorted().size())
	print("SMOKE: weapons=", ContentDB.all_items("weapons").size())
	print("SMOKE: enemies=", ContentDB.all_items("enemies").size())
	print("SMOKE: bosses=", ContentDB.all_items("bosses").size())
	print("SMOKE: upgrades=", ContentDB.all_items("weapon_upgrades").size())
	print("SMOKE: shop_ammo=", ContentDB.all_items("shop_ammo").size())
	GameState.reset_run()

	var hangar := (load("res://scenes/meta/hangar.tscn") as PackedScene).instantiate()
	add_child(hangar)
	await get_tree().process_frame
	print("SMOKE: hangar ok")
	hangar.queue_free()
	await get_tree().process_frame

	var level := (load("res://scenes/levels/game_level.tscn") as PackedScene).instantiate()
	add_child(level)
	await get_tree().process_frame
	await get_tree().create_timer(0.8).timeout
	print("SMOKE: enemies_alive=", get_tree().get_nodes_in_group("enemies").size())
	print("SMOKE: player=", get_tree().get_first_node_in_group("player") != null)
	print("SMOKE_OK")
	get_tree().quit()
