extends Control
## Modal settings dialog: language, music/sound volume + on/off.
## Instantiate scenes/ui/settings_dialog.tscn and add anywhere.

signal locale_changed
signal closed

@onready var lang_option: OptionButton = $Panel/VBox/LangRow/LangOption
@onready var music_check: CheckButton = $Panel/VBox/MusicRow/MusicCheck
@onready var music_slider: HSlider = $Panel/VBox/MusicRow/MusicSlider
@onready var sound_check: CheckButton = $Panel/VBox/SoundRow/SoundCheck
@onready var sound_slider: HSlider = $Panel/VBox/SoundRow/SoundSlider


func _ready() -> void:
	# Usable from the pause screen while the tree is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	$Panel/VBox/Title.text = ContentDB.ui("ui_settings")
	$Panel/VBox/LangRow/LangLabel.text = ContentDB.ui("ui_language")
	music_check.text = ContentDB.ui("ui_music")
	sound_check.text = ContentDB.ui("ui_sound")
	$Panel/VBox/CloseButton.text = ContentDB.ui("ui_close")

	lang_option.clear()
	lang_option.add_item("English")   # index 0 -> en
	lang_option.add_item("Русский")   # index 1 -> ru
	lang_option.selected = Settings.LOCALES.find(Settings.locale)
	music_check.button_pressed = Settings.music_enabled
	music_slider.value = Settings.music_volume
	sound_check.button_pressed = Settings.sfx_enabled
	sound_slider.value = Settings.sfx_volume

	lang_option.item_selected.connect(_on_lang)
	music_check.toggled.connect(func(_on): _apply_music())
	music_slider.value_changed.connect(func(_v): _apply_music())
	sound_check.toggled.connect(func(_on): _apply_sound())
	sound_slider.value_changed.connect(func(_v): _apply_sound())
	$Panel/VBox/CloseButton.pressed.connect(_close)
	$Dim.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			_close()
	)


func _on_lang(index: int) -> void:
	Settings.set_locale(Settings.LOCALES[index])
	_ready_labels_again()
	locale_changed.emit()


func _ready_labels_again() -> void:
	$Panel/VBox/Title.text = ContentDB.ui("ui_settings")
	$Panel/VBox/LangRow/LangLabel.text = ContentDB.ui("ui_language")
	music_check.text = ContentDB.ui("ui_music")
	sound_check.text = ContentDB.ui("ui_sound")
	$Panel/VBox/CloseButton.text = ContentDB.ui("ui_close")


func _apply_music() -> void:
	Settings.set_music(music_slider.value, music_check.button_pressed)


func _apply_sound() -> void:
	Settings.set_sfx(sound_slider.value, sound_check.button_pressed)


func _close() -> void:
	closed.emit()
	queue_free()
