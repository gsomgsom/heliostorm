extends Node
## Persistent run state: score, lives, ammo, upgrades, campaign progress.

const SAVE_PATH := "user://heliostorm_save.json"
const WEAPON_ORDER := [
	"wpn_blaster", "wpn_spread", "wpn_laser", "wpn_missile", "wpn_plasma", "wpn_rail"
]

var locale: String = "ru"
var score: int = 0
var lives: int = 3
var continues_used: int = 0
var current_level_index: int = 0
var hp: int = 5
var armor: int = 0
var ammo: Dictionary = {} # weapon_code -> int (-1 infinite)
var upgrade_levels: Dictionary = {} # upgrade_code -> level
var unlocked_weapons: Dictionary = {} # weapon_code -> true
var current_weapon: String = "wpn_blaster"
var multishot_bonus: int = 0
var multishot_timer: float = 0.0
var run_active: bool = false


func _ready() -> void:
	await get_tree().process_frame
	_apply_config_defaults()


func _apply_config_defaults() -> void:
	var cfg := ContentDB.get_config()
	if cfg.is_empty():
		return
	locale = str(cfg.get("locale_default", "ru"))
	if not run_active:
		reset_run()


func reset_run() -> void:
	var cfg := ContentDB.get_config()
	score = 0
	lives = int(cfg.get("starting_lives", 3))
	continues_used = 0
	current_level_index = 0
	hp = int(cfg.get("max_hp", 5))
	armor = 0
	current_weapon = str(cfg.get("starting_weapon_code", "wpn_blaster"))
	ammo.clear()
	var start_ammo: Dictionary = cfg.get("starting_ammo", {})
	for k in start_ammo.keys():
		ammo[str(k)] = int(start_ammo[k])
	upgrade_levels.clear()
	unlocked_weapons.clear()
	unlocked_weapons[current_weapon] = true
	# Unlock by level as campaign progresses; blaster always on.
	for w in ContentDB.all_items("weapons"):
		if int(w.get("unlock_level", 99)) <= 1:
			unlocked_weapons[str(w.get("code", ""))] = true
	multishot_bonus = 0
	multishot_timer = 0.0
	run_active = true


func level_data() -> Dictionary:
	var levels := ContentDB.levels_sorted()
	if current_level_index < 0 or current_level_index >= levels.size():
		return {}
	return levels[current_level_index]


func advance_level() -> bool:
	current_level_index += 1
	var levels := ContentDB.levels_sorted()
	for w in ContentDB.all_items("weapons"):
		if int(w.get("unlock_level", 99)) <= current_level_index + 1:
			unlocked_weapons[str(w.get("code", ""))] = true
	return current_level_index < levels.size()


func add_score(amount: int) -> void:
	var cfg := ContentDB.get_config()
	var mult := float(cfg.get("score_multiplier", 1.0))
	score += int(round(amount * mult))


func get_upgrade_level(upgrade_code: String) -> int:
	return int(upgrade_levels.get(upgrade_code, 0))


func get_weapon_stat_bonus(weapon_code: String, upgrade_type: String) -> float:
	var total := 0.0
	for upg in ContentDB.all_items("weapon_upgrades"):
		if str(upg.get("weapon_code", "")) != weapon_code:
			continue
		if str(upg.get("upgrade_type", "")) != upgrade_type:
			continue
		var code := str(upg.get("code", ""))
		var lvl := get_upgrade_level(code)
		total += float(upg.get("value_per_level", 0.0)) * lvl
	return total


func has_infinite_ammo(weapon_code: String) -> bool:
	var w := ContentDB.get_item("weapons", weapon_code)
	if bool(w.get("infinite_ammo", false)):
		return true
	for upg in ContentDB.all_items("weapon_upgrades"):
		if str(upg.get("weapon_code", "")) != weapon_code:
			continue
		if str(upg.get("upgrade_type", "")) != "infinite_ammo":
			continue
		if get_upgrade_level(str(upg.get("code", ""))) > 0:
			return true
	return false


func get_ammo(weapon_code: String) -> int:
	if has_infinite_ammo(weapon_code):
		return -1
	return int(ammo.get(weapon_code, 0))


func try_consume_ammo(weapon_code: String, cost: int) -> bool:
	if has_infinite_ammo(weapon_code):
		return true
	var cur := int(ammo.get(weapon_code, 0))
	if cur < cost:
		return false
	ammo[weapon_code] = cur - cost
	return true


func grant_ammo(weapon_code: String, amount: int) -> void:
	if has_infinite_ammo(weapon_code):
		return
	ammo[weapon_code] = int(ammo.get(weapon_code, 0)) + amount


func can_buy_upgrade(upgrade_code: String) -> bool:
	var upg := ContentDB.get_item("weapon_upgrades", upgrade_code)
	if upg.is_empty():
		return false
	var lvl := get_upgrade_level(upgrade_code)
	var max_lvl := int(upg.get("max_level", 0))
	if lvl >= max_lvl:
		return false
	var costs: Array = upg.get("costs", [])
	if lvl >= costs.size():
		return false
	return score >= int(costs[lvl])


func buy_upgrade(upgrade_code: String) -> bool:
	if not can_buy_upgrade(upgrade_code):
		return false
	var upg := ContentDB.get_item("weapon_upgrades", upgrade_code)
	var lvl := get_upgrade_level(upgrade_code)
	var costs: Array = upg.get("costs", [])
	var price := int(costs[lvl])
	score -= price
	upgrade_levels[upgrade_code] = lvl + 1
	unlocked_weapons[str(upg.get("weapon_code", ""))] = true
	return true


func can_buy_ammo(ammo_code: String) -> bool:
	var pack := ContentDB.get_item("shop_ammo", ammo_code)
	if pack.is_empty():
		return false
	return score >= int(pack.get("price", 0))


func buy_ammo(ammo_code: String) -> bool:
	if not can_buy_ammo(ammo_code):
		return false
	var pack := ContentDB.get_item("shop_ammo", ammo_code)
	score -= int(pack.get("price", 0))
	grant_ammo(str(pack.get("weapon_code", "")), int(pack.get("ammo_amount", 0)))
	unlocked_weapons[str(pack.get("weapon_code", ""))] = true
	return true


func prepare_level_start() -> void:
	var cfg := ContentDB.get_config()
	hp = int(cfg.get("max_hp", 5))
	# armor persists between levels if any leftover; keep as-is


func try_continue() -> bool:
	var cfg := ContentDB.get_config()
	var cost := int(cfg.get("continue_cost", 5000))
	var max_c := int(cfg.get("max_continues", 3))
	if continues_used >= max_c or score < cost:
		return false
	score -= cost
	continues_used += 1
	lives = int(cfg.get("starting_lives", 3))
	hp = int(cfg.get("max_hp", 5))
	armor = 0
	return true


func save_game() -> void:
	var data := {
		"score": score,
		"lives": lives,
		"continues_used": continues_used,
		"current_level_index": current_level_index,
		"ammo": ammo,
		"upgrade_levels": upgrade_levels,
		"unlocked_weapons": unlocked_weapons,
		"current_weapon": current_weapon,
		"locale": locale,
		"run_active": run_active,
		"bundle_version": ContentDB.version,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return false
	score = int(data.get("score", 0))
	lives = int(data.get("lives", 3))
	continues_used = int(data.get("continues_used", 0))
	current_level_index = int(data.get("current_level_index", 0))
	ammo = data.get("ammo", {})
	upgrade_levels = data.get("upgrade_levels", {})
	unlocked_weapons = data.get("unlocked_weapons", {})
	current_weapon = str(data.get("current_weapon", "wpn_blaster"))
	locale = str(data.get("locale", locale))
	run_active = bool(data.get("run_active", true))
	return true


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)
