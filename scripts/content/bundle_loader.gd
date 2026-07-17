class_name BundleLoader
extends RefCounted

const BUNDLE_FORMAT := "loreset/bundle-v1"
const DEFAULT_PATH := "res://content/heliostorm.bundle.json"
const OVERRIDE_PATH := "user://heliostorm.bundle.json"


static func load_bundle(path: String = "") -> Dictionary:
	var resolved := path
	if resolved.is_empty():
		if FileAccess.file_exists(OVERRIDE_PATH):
			resolved = OVERRIDE_PATH
		else:
			resolved = DEFAULT_PATH
	if not FileAccess.file_exists(resolved):
		push_error("Bundle not found: %s" % resolved)
		return {}
	var file := FileAccess.open(resolved, FileAccess.READ)
	if file == null:
		push_error("Cannot open bundle: %s" % resolved)
		return {}
	var text := file.get_as_text()
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Bundle is not a JSON object")
		return {}
	if str(data.get("format", "")) != BUNDLE_FORMAT:
		push_error("Unsupported bundle format: %s" % data.get("format", ""))
		return {}
	if not data.has("schemas") or not data.has("items"):
		push_error("Bundle missing schemas/items")
		return {}
	return data
