class_name BundleLoader
extends RefCounted

const BUNDLE_FORMAT := "loreset/bundle-v1"
## Bundle shipped inside the game (last-resort fallback).
const DEFAULT_PATH := "res://content/heliostorm.bundle.json"
## Bundles downloaded from the CDN are kept here as bundle-v{N}.json.
const DOWNLOAD_DIR := "user://bundles"


## Picks the freshest usable bundle by version: the newest valid downloaded
## one, unless the bundle shipped with the game is newer (e.g. after an app
## update that carries fresher content than an old cached download).
static func load_best_bundle() -> Dictionary:
	var shipped := load_bundle(DEFAULT_PATH)
	var shipped_version := int(shipped.get("version", 0))
	for version in downloaded_versions():
		if version <= shipped_version:
			break
		var bundle := load_bundle(downloaded_path(version))
		if not bundle.is_empty():
			return bundle
	return shipped


static func load_bundle(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("Bundle not found: %s" % path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Cannot open bundle: %s" % path)
		return {}
	var bundle := parse_bundle(file.get_as_text())
	if bundle.is_empty():
		push_error("Invalid bundle: %s" % path)
	return bundle


## Parses and validates bundle JSON; returns {} when the text is not a
## usable `loreset/bundle-v1` document.
static func parse_bundle(text: String) -> Dictionary:
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	if str(data.get("format", "")) != BUNDLE_FORMAT:
		return {}
	if not data.has("schemas") or not data.has("items"):
		return {}
	return data


## Versions present in the download directory, newest first.
static func downloaded_versions() -> Array[int]:
	var versions: Array[int] = []
	var dir := DirAccess.open(DOWNLOAD_DIR)
	if dir == null:
		return versions
	for file_name in dir.get_files():
		if file_name.begins_with("bundle-v") and file_name.ends_with(".json"):
			var number := file_name.trim_prefix("bundle-v").trim_suffix(".json")
			if number.is_valid_int():
				versions.append(int(number))
	versions.sort()
	versions.reverse()
	return versions


static func downloaded_path(version: int) -> String:
	return "%s/bundle-v%d.json" % [DOWNLOAD_DIR, version]


static func save_downloaded(version: int, content: String) -> bool:
	var err := DirAccess.make_dir_recursive_absolute(DOWNLOAD_DIR)
	if err != OK and err != ERR_ALREADY_EXISTS:
		push_error("Cannot create %s (error %d)" % [DOWNLOAD_DIR, err])
		return false
	var path := downloaded_path(version)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Cannot write bundle: %s" % path)
		return false
	file.store_string(content)
	return true
