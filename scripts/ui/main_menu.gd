extends Control

var _wired: bool = false


func _ready() -> void:
	AudioManager.play_music("menu")
	_refresh_labels()
	if not _wired:
		$VBox/NewGameButton.pressed.connect(_new_game)
		$VBox/ContinueButton.pressed.connect(_continue_game)
		$VBox/QuitButton.pressed.connect(func(): get_tree().quit())
		$VBox/LocaleButton.pressed.connect(_toggle_locale)
		$VBox/ReloadBundleButton.pressed.connect(_reload_bundle)
		_wired = true


func _refresh_labels() -> void:
	$VBox/Title.text = "HELIOSTORM"
	$VBox/Subtitle.text = ContentDB.tr_field(ContentDB.get_config().get("title", {}))
	$VBox/NewGameButton.text = ContentDB.ui("ui_new_game")
	$VBox/ContinueButton.text = ContentDB.ui("ui_continue")
	$VBox/QuitButton.text = ContentDB.ui("ui_quit")
	$VBox/LocaleButton.text = "RU / EN (%s)" % GameState.locale
	$VBox/ContinueButton.disabled = not GameState.has_save()
	$VBox/VersionLabel.text = "bundle v%d · %s" % [ContentDB.version, ContentDB.project_code]
	$VBox/ReloadBundleButton.text = "Reload Bundle"


func _new_game() -> void:
	GameState.reset_run()
	GameState.save_game()
	get_tree().change_scene_to_file("res://scenes/meta/hangar.tscn")


func _continue_game() -> void:
	if GameState.load_game():
		get_tree().change_scene_to_file("res://scenes/meta/hangar.tscn")


func _toggle_locale() -> void:
	GameState.locale = "en" if GameState.locale == "ru" else "ru"
	_refresh_labels()


func _reload_bundle() -> void:
	ContentDB.reload()
	_refresh_labels()
