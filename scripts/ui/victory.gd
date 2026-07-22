extends Control


func _ready() -> void:
	AudioManager.play_music("victory")
	AssetRegistry.apply_theme(self)
	$VBox/Title.text = ContentDB.ui("ui_victory")
	$VBox/Score.text = "%s: %d" % [ContentDB.ui("ui_score"), GameState.score]
	$VBox/MenuButton.text = ContentDB.ui("ui_new_game")
	$VBox/MenuButton.pressed.connect(func():
		GameState.reset_run()
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
	)
