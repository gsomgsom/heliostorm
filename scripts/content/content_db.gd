extends Node
## Autoload: indexes Loreset bundle by collection + code.
## On startup it also checks the CDN `versions.json` for a fresher bundle,
## downloads it to the device and re-indexes (see `_check_cdn_updates`).

signal bundle_loaded(version: int)

## Project setting with the CDN folder that holds versions.json and bundles.
const CDN_BASE_URL_SETTING := "loreset/cdn/base_url"
const DEFAULT_CDN_BASE_URL := "https://s3-user-e622be-default-bucket.storage.clo.ru/heliostorm/"
const VERSIONS_FORMAT := "loreset/versions-v1"
const HTTP_TIMEOUT_SEC := 10.0

var raw: Dictionary = {}
var version: int = 0
var project_code: String = ""
## collection -> code -> data
var _by_code: Dictionary = {}
## collection -> Array[Dictionary] (data only)
var _lists: Dictionary = {}


func _ready() -> void:
	reload()
	# Fire-and-forget coroutine: the game boots from the local copy while the
	# CDN check runs; a fresher bundle re-indexes and re-emits bundle_loaded.
	_check_cdn_updates()


const _BundleLoader = preload("res://scripts/content/bundle_loader.gd")


func reload() -> bool:
	var bundle: Dictionary = _BundleLoader.load_best_bundle()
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


## ------------------------------------------------------------- CDN updates

func _cdn_base_url() -> String:
	var url := str(ProjectSettings.get_setting(CDN_BASE_URL_SETTING, DEFAULT_CDN_BASE_URL)).strip_edges()
	if url.is_empty():
		return ""
	if not url.ends_with("/"):
		url += "/"
	return url


## Downloads versions.json from the CDN and, when it advertises a version
## newer than the one currently loaded, fetches that bundle, stores it in
## user://bundles/ and re-indexes. Any network/parse failure just leaves the
## already loaded bundle in place.
func _check_cdn_updates() -> void:
	var base := _cdn_base_url()
	if base.is_empty():
		return

	var index_text := await _http_get_text(base + "versions.json")
	if index_text.is_empty():
		print("ContentDB: versions.json unavailable, keeping bundle v%d" % version)
		return
	var index = JSON.parse_string(index_text)
	if typeof(index) != TYPE_DICTIONARY or str(index.get("format", "")) != VERSIONS_FORMAT:
		push_warning("ContentDB: unsupported versions.json format")
		return

	var latest := int(index.get("latest", 0))
	if latest <= version:
		print("ContentDB: bundle v%d is up to date (CDN latest v%d)" % [version, latest])
		return

	var file_name := "bundle-v%d.json" % latest
	for entry in index.get("versions", []):
		if typeof(entry) == TYPE_DICTIONARY and int(entry.get("version", 0)) == latest:
			file_name = str(entry.get("file", file_name))
			break

	print("ContentDB: downloading bundle v%d from CDN..." % latest)
	var content := await _http_get_text(base + file_name)
	if content.is_empty() or _BundleLoader.parse_bundle(content).is_empty():
		push_warning("ContentDB: failed to download bundle v%d, keeping v%d" % [latest, version])
		return

	if not _BundleLoader.save_downloaded(latest, content):
		return
	reload()


## GET the URL and return the response body as text ("" on any failure).
func _http_get_text(url: String) -> String:
	var request := HTTPRequest.new()
	request.timeout = HTTP_TIMEOUT_SEC
	add_child(request)
	var body := ""
	if request.request(url) == OK:
		var response: Array = await request.request_completed
		if int(response[0]) == HTTPRequest.RESULT_SUCCESS and int(response[1]) == 200:
			body = (response[3] as PackedByteArray).get_string_from_utf8()
	request.queue_free()
	return body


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
