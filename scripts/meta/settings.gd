extends Node
## Global user settings: locale + music/sound volume & mute.
## Persisted to user://settings.json, applied to audio buses on change.

const PATH := "user://settings.json"
const LOCALES := ["en", "ru"]

var locale: String = "en"
var music_volume: float = 0.7
var sfx_volume: float = 0.8
var music_enabled: bool = true
var sfx_enabled: bool = true


func _ready() -> void:
	_load()
	apply_audio()


func _default_locale() -> String:
	# English by default unless the OS language is explicitly supported.
	var sys := OS.get_locale_language()
	return sys if sys in LOCALES else "en"


func set_locale(value: String) -> void:
	locale = value if value in LOCALES else _default_locale()
	if GameState:
		GameState.locale = locale
	save()


func set_music(volume: float, enabled: bool) -> void:
	music_volume = clampf(volume, 0.0, 1.0)
	music_enabled = enabled
	apply_audio()
	save()


func set_sfx(volume: float, enabled: bool) -> void:
	sfx_volume = clampf(volume, 0.0, 1.0)
	sfx_enabled = enabled
	apply_audio()
	save()


func apply_audio() -> void:
	_apply_bus("Music", music_volume, music_enabled)
	_apply_bus("SFX", sfx_volume, sfx_enabled)
	_apply_bus("UI", sfx_volume, sfx_enabled)


func _apply_bus(bus: String, volume: float, enabled: bool) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx < 0:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(volume, 0.001)))
	AudioServer.set_bus_mute(idx, not enabled)


func save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({
			"locale": locale,
			"music_volume": music_volume,
			"sfx_volume": sfx_volume,
			"music_enabled": music_enabled,
			"sfx_enabled": sfx_enabled,
		}))


func _load() -> void:
	locale = _default_locale()
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return
	var saved := str(data.get("locale", ""))
	if saved in LOCALES:
		locale = saved
	music_volume = clampf(float(data.get("music_volume", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(data.get("sfx_volume", sfx_volume)), 0.0, 1.0)
	music_enabled = bool(data.get("music_enabled", true))
	sfx_enabled = bool(data.get("sfx_enabled", true))
