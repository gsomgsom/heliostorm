extends Node
## Autoload: indexes Loreset bundle by collection + code.

signal bundle_loaded(version: int)

var raw: Dictionary = {}
var version: int = 0
var project_code: String = ""
## collection -> code -> data
var _by_code: Dictionary = {}
## collection -> Array[Dictionary] (data only)
var _lists: Dictionary = {}


func _ready() -> void:
	reload()


const _BundleLoader = preload("res://scripts/content/bundle_loader.gd")


func reload() -> bool:
	var bundle: Dictionary = _BundleLoader.load_bundle()
	if bundle.is_empty():
		return false
	raw = bundle
	version = int(bundle.get("version", 0))
	project_code = str(bundle.get("project", ""))
	_by_code.clear()
	_lists.clear()
	var items: Dictionary = bundle.get("items", {})
	for collection in items.keys():
		_by_code[collection] = {}
		_lists[collection] = []
		for entry in items[collection]:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var data: Dictionary = entry.get("data", {})
			if typeof(data) != TYPE_DICTIONARY:
				continue
			var code := str(data.get("code", ""))
			if code.is_empty():
				continue
			var enriched := data.duplicate(true)
			enriched["_id"] = str(entry.get("id", ""))
			_by_code[collection][code] = enriched
			_lists[collection].append(enriched)
	bundle_loaded.emit(version)
	print("ContentDB loaded project=%s version=%d collections=%d" % [project_code, version, _by_code.size()])
	return true


func get_config() -> Dictionary:
	return get_item("config", "main")


func get_item(collection: String, code: String) -> Dictionary:
	var col: Dictionary = _by_code.get(collection, {})
	return col.get(code, {})


func has_item(collection: String, code: String) -> bool:
	return _by_code.has(collection) and (_by_code[collection] as Dictionary).has(code)


func all_items(collection: String) -> Array:
	return _lists.get(collection, [])


func levels_sorted() -> Array:
	var levels: Array = all_items("levels").duplicate()
	levels.sort_custom(func(a, b): return int(a.get("order", 0)) < int(b.get("order", 0)))
	return levels


func t(collection: String, code: String, field: String = "title") -> String:
	var data := get_item(collection, code)
	return tr_field(data.get(field, {}))


func ui(code: String) -> String:
	var data := get_item("ui_strings", code)
	return tr_field(data.get("text", {}))


func tr_field(value) -> String:
	var locale := "ru"
	if GameState:
		locale = GameState.locale
	if typeof(value) == TYPE_DICTIONARY:
		var d: Dictionary = value
		if d.has(locale) and str(d[locale]) != "":
			return str(d[locale])
		if d.has("en"):
			return str(d["en"])
		if d.has("ru"):
			return str(d["ru"])
		return ""
	return str(value)
