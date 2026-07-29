#!/usr/bin/env python3
"""Generate heliostorm.bundle.json in loreset/bundle-v1 format."""

from __future__ import annotations

import hashlib
import json
import uuid
from datetime import datetime, timezone
from pathlib import Path

# Deterministic UUIDs from codes so re-runs stay stable for relations.
def uid(code: str) -> str:
    return str(uuid.uuid5(uuid.NAMESPACE_URL, f"heliostorm:{code}"))


def i18n(en: str, ru: str) -> dict:
    return {"en": en, "ru": ru}


def item(code: str, data: dict) -> dict:
    data = {"code": code, **data}
    return {"id": uid(code), "data": data}


# ---------------------------------------------------------------------------
# Schemas
# ---------------------------------------------------------------------------

SCHEMAS: dict[str, dict] = {}


def schema(code: str, properties: dict, required: list[str] | None = None, defs: dict | None = None):
    s: dict = {
        "type": "object",
        "properties": {
            "code": {"type": "string", "title": "Stable code"},
            **properties,
        },
        "required": ["code"] + (required or []),
    }
    if defs:
        s["$defs"] = defs
    SCHEMAS[code] = {"version": 1, "schema": s}


schema(
    "config",
    {
        "title": {"type": "i18n_string"},
        "starting_lives": {"type": "integer"},
        "continue_cost": {"type": "integer"},
        "max_continues": {"type": "integer"},
        "max_hp": {"type": "integer"},
        "max_armor": {"type": "integer"},
        "player_move_speed": {"type": "float"},
        "player_hitbox_radius": {"type": "float"},
        "respawn_invuln_sec": {"type": "float"},
        "pickup_magnet_radius": {"type": "float"},
        "score_multiplier": {"type": "float"},
        "locale_default": {"type": "enum", "options": ["ru", "en"]},
        "playfield_width": {"type": "integer"},
        "playfield_height": {"type": "integer"},
        "starting_weapon_code": {"type": "string"},
        "starting_ammo": {
            "type": "dictionary",
            "values": {"type": "integer"},
        },
    },
    required=[
        "starting_lives",
        "continue_cost",
        "max_hp",
        "player_move_speed",
        "starting_weapon_code",
    ],
)

schema(
    "ui_strings",
    {
        "text": {"type": "i18n_string"},
    },
    required=["text"],
)

schema(
    "projectiles",
    {
        "title": {"type": "i18n_string"},
        "speed": {"type": "float"},
        "hitbox_radius": {"type": "float"},
        "damage": {"type": "float"},
        "lifetime_sec": {"type": "float"},
        "behavior": {
            "type": "enum",
            "options": ["straight", "homing_light", "fall", "spread_child"],
        },
        "color_hex": {"type": "string"},
        "visual_w": {"type": "integer"},
        "visual_h": {"type": "integer"},
        "is_enemy": {"type": "boolean"},
        "explode_radius": {"type": "float"},
    },
    required=["speed", "hitbox_radius", "damage", "behavior"],
)

schema(
    "weapons",
    {
        "title": {"type": "i18n_string"},
        "description": {"type": "i18n_text"},
        "projectile_code": {"type": "string"},
        "cooldown_sec": {"type": "float"},
        "base_damage": {"type": "float"},
        "ammo_cost_per_shot": {"type": "integer"},
        "infinite_ammo": {"type": "boolean"},
        "allows_infinite_ammo": {"type": "boolean"},
        "base_projectile_count": {"type": "integer"},
        "base_stream_count": {"type": "integer"},
        "spread_deg": {"type": "float"},
        "area_radius": {"type": "float"},
        "unlock_level": {"type": "integer"},
        "color_hex": {"type": "string"},
    },
    required=["projectile_code", "cooldown_sec", "base_damage"],
)

schema(
    "weapon_upgrades",
    {
        "title": {"type": "i18n_string"},
        "weapon_code": {"type": "string"},
        "upgrade_type": {
            "type": "enum",
            "options": [
                "fire_rate",
                "damage",
                "area",
                "projectile_count",
                "stream_count",
                "infinite_ammo",
            ],
        },
        "max_level": {"type": "integer"},
        "value_per_level": {"type": "float"},
        "costs": {"type": "array", "items": {"type": "integer"}},
        "description": {"type": "i18n_text"},
    },
    required=["weapon_code", "upgrade_type", "max_level", "costs"],
)

schema(
    "pickups",
    {
        "title": {"type": "i18n_string"},
        "effect_type": {
            "type": "enum",
            "options": [
                "heal",
                "armor",
                "invuln",
                "score",
                "weapon",
                "multishot",
            ],
        },
        "amount": {"type": "float"},
        "duration_sec": {"type": "float"},
        "weapon_code": {"type": "string"},
        "ammo_grant": {"type": "integer"},
        "color_hex": {"type": "string"},
        "fall_speed": {"type": "float"},
    },
    required=["effect_type", "amount"],
)

schema(
    "spawn_patterns",
    {
        "title": {"type": "i18n_string"},
        "pattern_type": {
            "type": "enum",
            "options": ["line", "wedge", "circle", "random_lane", "v_form"],
        },
        "lanes": {"type": "integer"},
        "spacing_px": {"type": "float"},
        "spawn_interval_sec": {"type": "float"},
        "entry_speed": {"type": "float"},
    },
    required=["pattern_type"],
)

schema(
    "enemies",
    {
        "title": {"type": "i18n_string"},
        "hp": {"type": "integer"},
        "score_reward": {"type": "integer"},
        "move_speed": {"type": "float"},
        "hitbox_radius": {"type": "float"},
        "attack_pattern": {
            "type": "enum",
            "options": [
                "none",
                "shoot_straight",
                "shoot_aim",
                "drop_bomb",
                "ram",
                "shoot_fan",
                "shoot_sniper",
            ],
        },
        "projectile_code": {"type": "string"},
        "attack_cooldown_sec": {"type": "float"},
        "armor_hp": {"type": "integer"},
        "visual_w": {"type": "integer"},
        "visual_h": {"type": "integer"},
        "color_hex": {"type": "string"},
        "drop_table": {
            "type": "array",
            "items": {
                "type": "object",
                "properties": {
                    "pickup_code": {"type": "string"},
                    "weight": {"type": "integer"},
                },
                "required": ["pickup_code", "weight"],
            },
        },
        "drop_chance": {"type": "float"},
    },
    required=["hp", "score_reward", "move_speed", "attack_pattern"],
)

schema(
    "boss_parts",
    {
        "title": {"type": "i18n_string"},
        "hp": {"type": "integer"},
        "score_reward": {"type": "integer"},
        "slot_x": {"type": "float"},
        "slot_y": {"type": "float"},
        "hitbox_radius": {"type": "float"},
        "required_for_core": {"type": "boolean"},
        "attack_pattern": {
            "type": "enum",
            "options": ["none", "shoot_straight", "shoot_aim", "shoot_fan", "shoot_sniper"],
        },
        "projectile_code": {"type": "string"},
        "attack_cooldown_sec": {"type": "float"},
        "color_hex": {"type": "string"},
    },
    required=["hp", "slot_x", "slot_y"],
)

schema(
    "bosses",
    {
        "title": {"type": "i18n_string"},
        "core_hp": {"type": "integer"},
        "score_reward": {"type": "integer"},
        "core_invulnerable_while_parts": {"type": "boolean"},
        "move_speed": {"type": "float"},
        "hitbox_radius": {"type": "float"},
        "part_codes": {"type": "array", "items": {"type": "string"}},
        "core_attack_pattern": {
            "type": "enum",
            "options": ["shoot_aim", "shoot_fan", "shoot_sniper", "shoot_straight"],
        },
        "core_projectile_code": {"type": "string"},
        "core_attack_cooldown_sec": {"type": "float"},
        "color_hex": {"type": "string"},
        "intro_duration_sec": {"type": "float"},
    },
    required=["core_hp", "score_reward", "part_codes"],
)

schema(
    "wave_pools",
    {
        "title": {"type": "i18n_string"},
        "duration_sec": {"type": "float"},
        "entries": {
            "type": "array",
            "items": {
                "type": "object",
                "properties": {
                    "enemy_code": {"type": "string"},
                    "weight": {"type": "integer"},
                    "count_min": {"type": "integer"},
                    "count_max": {"type": "integer"},
                    "spawn_pattern_code": {"type": "string"},
                },
                "required": ["enemy_code", "weight", "count_min", "count_max", "spawn_pattern_code"],
            },
        },
    },
    required=["entries"],
)

schema(
    "levels",
    {
        "title": {"type": "i18n_string"},
        "order": {"type": "integer"},
        "wave_pool_codes": {"type": "array", "items": {"type": "string"}},
        "boss_code": {"type": "string"},
        "bg_tag": {"type": "string"},
        "music_tag": {"type": "string"},
        "difficulty_mult": {"type": "float"},
        "clear_bonus_score": {"type": "integer"},
    },
    required=["order", "wave_pool_codes"],
)

schema(
    "shop_ammo",
    {
        "title": {"type": "i18n_string"},
        "weapon_code": {"type": "string"},
        "ammo_amount": {"type": "integer"},
        "price": {"type": "integer"},
    },
    required=["weapon_code", "ammo_amount", "price"],
)


# ---------------------------------------------------------------------------
# Items
# ---------------------------------------------------------------------------

ITEMS: dict[str, list] = {k: [] for k in SCHEMAS}
I18N: dict[str, dict] = {}


def add(collection: str, code: str, data: dict):
    it = item(code, data)
    ITEMS[collection].append(it)
    # Flatten i18n for registry
    def walk(obj, path: str):
        if isinstance(obj, dict):
            keys = set(obj.keys())
            if keys <= {"en", "ru"} or keys == {"en", "ru"}:
                if "en" in obj or "ru" in obj:
                    I18N[f"{collection}.{it['id']}.{path}"] = {
                        k: v for k, v in obj.items() if k in ("en", "ru")
                    }
                    return
            for k, v in obj.items():
                walk(v, f"{path}.{k}" if path else k)
        elif isinstance(obj, list):
            for i, v in enumerate(obj):
                walk(v, f"{path}[{i}]")

    walk(it["data"], "")


# --- config ---
add(
    "config",
    "main",
    {
        "title": i18n("Heliostorm Config", "Конфиг Гелиошторм"),
        "starting_lives": 3,
        "continue_cost": 5000,
        "max_continues": 3,
        "max_hp": 5,
        "max_armor": 5,
        "player_move_speed": 220.0,
        "player_hitbox_radius": 10.0,
        "respawn_invuln_sec": 2.0,
        "pickup_magnet_radius": 40.0,
        "score_multiplier": 1.0,
        "locale_default": "ru",
        "playfield_width": 360,
        "playfield_height": 640,
        "starting_weapon_code": "wpn_blaster",
        "starting_ammo": {
            "wpn_blaster": -1,
            "wpn_spread": 60,
            "wpn_laser": 30,
            "wpn_missile": 15,
            "wpn_plasma": 40,
            "wpn_rail": 10,
        },
    },
)

# --- ui_strings ---
UI = {
    "ui_new_game": ("New Game", "Новая игра"),
    "ui_continue": ("Continue", "Продолжить"),
    "ui_quit": ("Quit", "Выход"),
    "ui_hangar": ("Hangar", "Ангар"),
    "ui_shop_upgrades": ("Upgrades", "Улучшения"),
    "ui_shop_ammo": ("Ammunition", "Боеприпасы"),
    "ui_start_level": ("Launch", "Взлёт"),
    "ui_score": ("Score", "Очки"),
    "ui_lives": ("Lives", "Жизни"),
    "ui_hp": ("Hull", "Корпус"),
    "ui_armor": ("Armor", "Броня"),
    "ui_wave": ("Wave", "Волна"),
    "ui_pause": ("Paused", "Пауза"),
    "ui_resume": ("Resume", "Продолжить"),
    "ui_game_over": ("Game Over", "Игра окончена"),
    "ui_continue_prompt": ("Continue?", "Продолжить?"),
    "ui_victory": ("Solstice Gate Destroyed", "Врата Solstice разрушены"),
    "ui_level_clear": ("Sector Cleared", "Сектор зачищен"),
    "ui_buy": ("Buy", "Купить"),
    "ui_owned": ("Owned", "Куплено"),
    "ui_ammo": ("Ammo", "Патроны"),
    "ui_weapon": ("Weapon", "Оружие"),
    "ui_boss": ("Boss", "Босс"),
    "ui_press_fire": ("Press Fire", "Нажмите Огонь"),
    "ui_settings": ("Settings", "Настройки"),
    "ui_language": ("Language", "Язык"),
    "ui_music": ("Music", "Музыка"),
    "ui_sound": ("Sound", "Звук"),
    "ui_close": ("Close", "Закрыть"),
    "ui_tagline": ("Kuiper Belt, 2287. Break the blockade.", "Пояс Кайпера, 2287. Прорви блокаду."),
}
for code, (en, ru) in UI.items():
    add("ui_strings", code, {"text": i18n(en, ru)})

# --- projectiles ---
PROJECTILES = [
    # speed is playfield-local px/s (360x640); keep moderate so bolts are readable
    ("prj_blaster", "Blaster Bolt", "Болт бластера", 300, 6, 1, 2.8, "straight", "#5CFFEF", 14, 28, False, 0),
    # Short lifetime = shotgun range (~150 px): devastating up close, useless far away.
    ("prj_spread", "Spread Pellet", "Дробь", 280, 5, 1, 0.55, "straight", "#D27BFF", 12, 20, False, 0),
    ("prj_laser", "Laser Beam", "Лазер", 430, 5, 3, 2.2, "straight", "#FF3D6E", 10, 36, False, 0),
    ("prj_missile", "Missile", "Ракета", 170, 8, 4, 3.5, "homing_light", "#FFB347", 18, 36, False, 44),
    ("prj_plasma", "Plasma Orb", "Плазма", 240, 9, 2, 2.8, "straight", "#5CFFB0", 20, 20, False, 30),
    ("prj_rail", "Rail Spike", "Рельса", 460, 5, 6, 2.0, "straight", "#FFFFFF", 10, 40, False, 0),
    ("prj_enemy_bolt", "Enemy Bolt", "Вражеский болт", 150, 6, 1, 4.0, "straight", "#FF4D4D", 14, 14, True, 0),
    ("prj_enemy_fan", "Fan Bolt", "Веерный болт", 140, 6, 1, 4.0, "straight", "#FF8A3D", 14, 14, True, 0),
    ("prj_enemy_sniper", "Sniper Bolt", "Снайперский болт", 230, 5, 2, 3.5, "straight", "#FFE14D", 12, 22, True, 0),
    ("prj_bomb_drop", "Bomb", "Бомба", 90, 8, 2, 5.0, "fall", "#F0F0F0", 20, 20, True, 32),
]
for code, en, ru, spd, r, dmg, life, beh, col, w, h, enemy, expl in PROJECTILES:
    add(
        "projectiles",
        code,
        {
            "title": i18n(en, ru),
            "speed": float(spd),
            "hitbox_radius": float(r),
            "damage": float(dmg),
            "lifetime_sec": float(life),
            "behavior": beh,
            "color_hex": col,
            "visual_w": w,
            "visual_h": h,
            "is_enemy": enemy,
            "explode_radius": float(expl),
        },
    )

# --- weapons ---
# Distinct roles (base DPS if every projectile hits):
#   blaster ~4.5 sustained baseline, infinite ammo
#   spread  ~7.8 burst but only at point-blank range (short pellet lifetime)
#   laser   ~8.3 fast precise single-target
#   missile ~4.2 + big homing splash (crowd control)
#   plasma  ~4.4 + frequent medium splash (sustained AoE)
#   rail    ~9.3 huge alpha strike on a long cooldown
WEAPONS = [
    ("wpn_blaster", "Blaster", "Бластер", "Reliable infinite starter weapon.", "Надёжное стартовое оружие с бесконечными патронами.",
     "prj_blaster", 0.22, 1.0, 0, True, False, 1, 1, 6.0, 0.0, 1, "#7EC8FF"),
    ("wpn_spread", "Spread Gun", "Дробь", "Point-blank shotgun: brutal up close, harmless at range.", "Дробовик ближнего боя: сокрушителен в упор, бесполезен издали.",
     "prj_spread", 0.45, 0.7, 1, False, True, 5, 1, 46.0, 0.0, 1, "#B388FF"),
    ("wpn_laser", "Pulse Laser", "Луч", "Fast precise pulse for single targets.", "Быстрый точный импульс по одиночным целям.",
     "prj_laser", 0.3, 2.5, 1, False, True, 1, 1, 4.0, 0.0, 2, "#FF4D6D"),
    ("wpn_missile", "Missile Pod", "Ракеты", "Slow homing missiles with a big blast radius.", "Медленные самонаводящиеся ракеты с большим радиусом взрыва.",
     "prj_missile", 1.2, 5.0, 1, False, True, 1, 1, 10.0, 44.0, 3, "#FFB347"),
    ("wpn_plasma", "Plasma Cannon", "Плазма", "Rapid plasma orbs with splash damage.", "Частые плазменные сферы с уроном по площади.",
     "prj_plasma", 0.5, 2.2, 1, False, True, 1, 1, 8.0, 30.0, 4, "#5CFFB0"),
    ("wpn_rail", "Railgun", "Рельса", "Devastating alpha strike on a long cooldown.", "Разрушительный залп с долгой перезарядкой.",
     "prj_rail", 1.4, 13.0, 1, False, False, 1, 1, 4.0, 0.0, 6, "#E8F7FF"),
]
for row in WEAPONS:
    code, en, ru, den, dru, prj, cd, dmg, cost, inf, allow_inf, pc, sc, spr, area, unlock, col = row
    add(
        "weapons",
        code,
        {
            "title": i18n(en, ru),
            "description": i18n(den, dru),
            "projectile_code": prj,
            "cooldown_sec": cd,
            "base_damage": dmg,
            "ammo_cost_per_shot": cost,
            "infinite_ammo": inf,
            "allows_infinite_ammo": allow_inf,
            "base_projectile_count": pc,
            "base_stream_count": sc,
            "spread_deg": spr,
            "area_radius": area,
            "unlock_level": unlock,
            "color_hex": col,
        },
    )

# --- weapon upgrades ---
# Costs rise steeply so maxing even one weapon takes most of a campaign's score.
# Score doubles as currency, so cheap upgrades snowball player power after level 1.
UPGRADE_TYPES = [
    ("fire_rate", "Fire Rate", "Скорострельность", "Reduce cooldown per level.", "Снижает перезарядку за уровень.", 0.08, 5, [600, 1200, 2200, 3600, 5500]),
    ("damage", "Damage", "Урон", "Increase damage per level.", "Увеличивает урон за уровень.", 0.12, 5, [700, 1400, 2500, 4200, 6500]),
    ("area", "Blast Area", "Площадь", "Increase explosion/area radius.", "Увеличивает радиус поражения.", 0.15, 4, [800, 1600, 2800, 4500]),
    ("projectile_count", "Projectiles", "Снаряды", "Extra projectiles per shot.", "Доп. снаряды за выстрел.", 1.0, 2, [2500, 6000]),
    ("stream_count", "Streams", "Потоки", "Extra parallel firing streams.", "Доп. параллельные потоки.", 1.0, 2, [3000, 7000]),
    ("infinite_ammo", "Infinite Ammo", "Беск. патроны", "Unlock infinite ammo for this weapon.", "Бесконечные патроны для оружия.", 1.0, 1, [12000]),
]

for wcode, _, _, _, _, _, _, _, _, _, allow_inf, _, _, _, area, _, _ in WEAPONS:
    for utype, en, ru, den, dru, vpl, mx, costs in UPGRADE_TYPES:
        if utype == "infinite_ammo" and not allow_inf:
            continue
        if utype == "area" and area <= 0 and wcode not in ("wpn_missile", "wpn_plasma", "wpn_spread"):
            # still allow small area growth for spread as cone feel via value
            if wcode not in ("wpn_spread",):
                continue
        add(
            "weapon_upgrades",
            f"upg_{wcode}_{utype}",
            {
                "title": i18n(f"{en}", f"{ru}"),
                "weapon_code": wcode,
                "upgrade_type": utype,
                "max_level": mx,
                "value_per_level": vpl,
                "costs": costs[:mx],
                "description": i18n(den, dru),
            },
        )

# --- pickups ---
PICKUPS = [
    ("pck_heal", "Repair Kit", "Ремкомплект", "heal", 2, 0, "", 0, "#3DFF7A", 60),
    ("pck_armor", "Armor Plate", "Бронепластина", "armor", 2, 0, "", 0, "#4DC4FF", 60),
    ("pck_invuln", "Phase Shield", "Фазовый щит", "invuln", 1, 4.0, "", 0, "#FFD700", 55),
    ("pck_score", "Data Cache", "Кэш данных", "score", 250, 0, "", 0, "#FFE566", 50),
    ("pck_multishot", "Overclock", "Разгон", "multishot", 2, 8.0, "", 0, "#FF8C42", 55),
    ("pck_weapon_spread", "Spread Pickup", "Дробь (пикап)", "weapon", 1, 0, "wpn_spread", 40, "#B388FF", 50),
    ("pck_weapon_laser", "Laser Pickup", "Луч (пикап)", "weapon", 1, 0, "wpn_laser", 25, "#FF4D6D", 50),
    ("pck_weapon_missile", "Missile Pickup", "Ракеты (пикап)", "weapon", 1, 0, "wpn_missile", 10, "#FFB347", 50),
]
for code, en, ru, et, amt, dur, wpn, ammo, col, fall in PICKUPS:
    add(
        "pickups",
        code,
        {
            "title": i18n(en, ru),
            "effect_type": et,
            "amount": float(amt),
            "duration_sec": float(dur),
            "weapon_code": wpn,
            "ammo_grant": ammo,
            "color_hex": col,
            "fall_speed": float(fall),
        },
    )

# --- spawn patterns ---
PATTERNS = [
    ("pat_line", "Line", "Линия", "line", 5, 48, 0.35, 80),
    ("pat_wedge", "Wedge", "Клин", "wedge", 5, 40, 0.3, 90),
    ("pat_circle", "Circle", "Круг", "circle", 6, 36, 0.25, 70),
    ("pat_random", "Random Lanes", "Случайные полосы", "random_lane", 6, 0, 0.4, 100),
    ("pat_vform", "V Formation", "V-строй", "v_form", 5, 44, 0.32, 85),
]
for code, en, ru, pt, lanes, sp, iv, es in PATTERNS:
    add(
        "spawn_patterns",
        code,
        {
            "title": i18n(en, ru),
            "pattern_type": pt,
            "lanes": lanes,
            "spacing_px": float(sp),
            "spawn_interval_sec": float(iv),
            "entry_speed": float(es),
        },
    )

DEFAULT_DROPS = [
    {"pickup_code": "pck_heal", "weight": 30},
    {"pickup_code": "pck_armor", "weight": 20},
    {"pickup_code": "pck_score", "weight": 25},
    {"pickup_code": "pck_invuln", "weight": 5},
    {"pickup_code": "pck_multishot", "weight": 8},
    {"pickup_code": "pck_weapon_spread", "weight": 6},
    {"pickup_code": "pck_weapon_laser", "weight": 4},
    {"pickup_code": "pck_weapon_missile", "weight": 2},
]

# --- enemies ---
# Early-game enemies stay light (rammer toned down: it dominated level 1);
# late-game enemies get more base HP so the endgame keeps pressure even
# against an upgraded ship.
ENEMIES = [
    ("enm_drone", "Drone", "Дрон", 1, 100, 70, 12, "shoot_straight", "prj_enemy_bolt", 2.0, 0, 32, 32, "#8AB4F8"),
    ("enm_scout", "Scout", "Разведчик", 2, 150, 110, 12, "shoot_aim", "prj_enemy_bolt", 1.7, 0, 32, 32, "#80CBC4"),
    ("enm_bomber", "Bomber", "Бомбер", 3, 200, 55, 16, "drop_bomb", "prj_bomb_drop", 2.2, 0, 40, 40, "#B0BEC5"),
    ("enm_bomb", "Bomb", "Бомба", 1, 50, 120, 10, "none", "", 0, 0, 24, 24, "#CFD8DC"),
    ("enm_rammer", "Rammer", "Таран", 3, 250, 100, 14, "ram", "", 0, 0, 40, 48, "#EF9A9A"),
    ("enm_turret", "Turret", "Турель", 6, 300, 40, 18, "shoot_fan", "prj_enemy_fan", 1.4, 0, 48, 48, "#CE93D8"),
    ("enm_sniper", "Sniper", "Снайпер", 3, 350, 50, 14, "shoot_sniper", "prj_enemy_sniper", 2.4, 0, 36, 36, "#FFF59D"),
    ("enm_shielded", "Shielded", "Щитовой", 7, 400, 60, 18, "shoot_straight", "prj_enemy_bolt", 1.7, 3, 48, 48, "#90CAF9"),
    ("enm_swarmling", "Swarmling", "Роевик", 1, 80, 130, 8, "none", "", 0, 0, 20, 20, "#A5D6A7"),
    ("enm_elite", "Elite", "Элита", 13, 600, 75, 20, "shoot_fan", "prj_enemy_fan", 1.0, 3, 56, 56, "#F48FB1"),
]
for row in ENEMIES:
    code, en, ru, hp, score, spd, r, atk, prj, cd, arm, vw, vh, col = row
    add(
        "enemies",
        code,
        {
            "title": i18n(en, ru),
            "hp": hp,
            "score_reward": score,
            "move_speed": float(spd),
            "hitbox_radius": float(r),
            "attack_pattern": atk,
            "projectile_code": prj,
            "attack_cooldown_sec": float(cd),
            "armor_hp": arm,
            "visual_w": vw,
            "visual_h": vh,
            "color_hex": col,
            "drop_table": DEFAULT_DROPS if code != "enm_bomb" else [],
            "drop_chance": 0.12 if code != "enm_bomb" else 0.0,
        },
    )

# --- boss parts ---
PARTS = [
    ("part_sentry_gun_l", "Sentry Gun L", "Пушка Стража Л", 20, 800, -40, 10, 14, True, "shoot_aim", "prj_enemy_bolt", 1.2, "#FF8A80"),
    ("part_sentry_gun_r", "Sentry Gun R", "Пушка Стража П", 20, 800, 40, 10, 14, True, "shoot_aim", "prj_enemy_bolt", 1.2, "#FF8A80"),
    ("part_forge_vent_a", "Forge Vent A", "Вентиль А", 25, 900, -36, 20, 12, True, "shoot_fan", "prj_enemy_fan", 1.5, "#FFAB91"),
    ("part_forge_vent_b", "Forge Vent B", "Вентиль B", 25, 900, 0, -30, 12, True, "shoot_straight", "prj_enemy_bolt", 1.3, "#FFAB91"),
    ("part_forge_vent_c", "Forge Vent C", "Вентиль C", 25, 900, 36, 20, 12, True, "shoot_fan", "prj_enemy_fan", 1.5, "#FFAB91"),
    ("part_mirror_panel_l", "Mirror Panel L", "Панель Л", 30, 1000, -48, 0, 16, True, "shoot_sniper", "prj_enemy_sniper", 2.0, "#80DEEA"),
    ("part_mirror_panel_r", "Mirror Panel R", "Панель П", 30, 1000, 48, 0, 16, True, "shoot_sniper", "prj_enemy_sniper", 2.0, "#80DEEA"),
    ("part_harvest_arm_l", "Harvester Arm L", "Рука Жнеца Л", 35, 1200, -56, 24, 16, True, "shoot_aim", "prj_enemy_bolt", 1.0, "#C5E1A5"),
    ("part_harvest_arm_r", "Harvester Arm R", "Рука Жнеца П", 35, 1200, 56, 24, 16, True, "shoot_aim", "prj_enemy_bolt", 1.0, "#C5E1A5"),
    ("part_harvest_claw", "Harvester Claw", "Клешня Жнеца", 40, 1500, 0, 48, 18, True, "shoot_fan", "prj_enemy_fan", 1.1, "#AED581"),
    ("part_bastion_shield_a", "Bastion Shield A", "Щит Бастиона A", 45, 1400, -40, -20, 18, True, "none", "", 0, "#90CAF9"),
    ("part_bastion_shield_b", "Bastion Shield B", "Щит Бастиона B", 45, 1400, 40, -20, 18, True, "none", "", 0, "#90CAF9"),
    ("part_prime_wing_l", "Prime Wing L", "Крыло Прайм Л", 50, 2000, -60, 10, 18, True, "shoot_fan", "prj_enemy_fan", 0.9, "#F48FB1"),
    ("part_prime_wing_r", "Prime Wing R", "Крыло Прайм П", 50, 2000, 60, 10, 18, True, "shoot_fan", "prj_enemy_fan", 0.9, "#F48FB1"),
    ("part_prime_cannon", "Prime Cannon", "Пушка Прайм", 60, 2500, 0, -40, 20, True, "shoot_sniper", "prj_enemy_sniper", 1.4, "#FF5252"),
    ("part_prime_core_shell", "Core Shell", "Оболочка ядра", 70, 3000, 0, 0, 22, True, "shoot_aim", "prj_enemy_bolt", 0.8, "#FFD740"),
]
for row in PARTS:
    code, en, ru, hp, score, sx, sy, r, req, atk, prj, cd, col = row
    add(
        "boss_parts",
        code,
        {
            "title": i18n(en, ru),
            "hp": hp,
            "score_reward": score,
            "slot_x": float(sx),
            "slot_y": float(sy),
            "hitbox_radius": float(r),
            "required_for_core": req,
            "attack_pattern": atk,
            "projectile_code": prj,
            "attack_cooldown_sec": float(cd),
            "color_hex": col,
        },
    )

# --- bosses ---
BOSSES = [
    ("boss_sentry", "Sentry Platform", "Страж-платформа", 40, 5000, True, 30, 28,
     ["part_sentry_gun_l", "part_sentry_gun_r"], "shoot_fan", "prj_enemy_fan", 1.0, "#EF5350", 2.0),
    ("boss_forge", "Asteroid Forge", "Кузня астероидов", 60, 8000, True, 25, 32,
     ["part_forge_vent_a", "part_forge_vent_b", "part_forge_vent_c"], "shoot_aim", "prj_enemy_bolt", 0.9, "#FF7043", 2.2),
    ("boss_mirror", "Mirror Dock", "Зеркальный док", 70, 10000, True, 28, 30,
     ["part_mirror_panel_l", "part_mirror_panel_r"], "shoot_sniper", "prj_enemy_sniper", 1.2, "#26C6DA", 2.0),
    ("boss_harvester", "The Harvester", "Жнец", 90, 14000, True, 22, 34,
     ["part_harvest_arm_l", "part_harvest_arm_r", "part_harvest_claw"], "shoot_fan", "prj_enemy_fan", 0.85, "#9CCC65", 2.5),
    ("boss_bastion", "Orbital Bastion", "Орбитальный бастион", 100, 18000, True, 20, 36,
     ["part_bastion_shield_a", "part_bastion_shield_b"], "shoot_aim", "prj_enemy_bolt", 0.8, "#42A5F5", 2.5),
    ("boss_helioprime", "Helios Primus", "Гелиос Прайм", 160, 30000, True, 18, 40,
     ["part_prime_wing_l", "part_prime_wing_r", "part_prime_cannon", "part_prime_core_shell"],
     "shoot_fan", "prj_enemy_fan", 0.7, "#FFCA28", 3.0),
]
for row in BOSSES:
    code, en, ru, hp, score, inv, spd, r, parts, atk, prj, cd, col, intro = row
    add(
        "bosses",
        code,
        {
            "title": i18n(en, ru),
            "core_hp": hp,
            "score_reward": score,
            "core_invulnerable_while_parts": inv,
            "move_speed": float(spd),
            "hitbox_radius": float(r),
            "part_codes": parts,
            "core_attack_pattern": atk,
            "core_projectile_code": prj,
            "core_attack_cooldown_sec": float(cd),
            "color_hex": col,
            "intro_duration_sec": float(intro),
        },
    )

# --- wave pools (reusable) ---
def wave(code: str, en: str, ru: str, duration: float, entries: list[tuple]):
    add(
        "wave_pools",
        code,
        {
            "title": i18n(en, ru),
            "duration_sec": duration,
            "entries": [
                {
                    "enemy_code": e,
                    "weight": w,
                    "count_min": cmin,
                    "count_max": cmax,
                    "spawn_pattern_code": pat,
                }
                for e, w, cmin, cmax, pat in entries
            ],
        },
    )


wave("wave_intro_drones", "Intro Drones", "Вводные дроны", 18, [
    ("enm_drone", 100, 4, 6, "pat_line"),
])
wave("wave_scouts", "Scout Screen", "Разведка", 20, [
    ("enm_drone", 60, 3, 5, "pat_line"),
    ("enm_scout", 40, 2, 4, "pat_wedge"),
])
wave("wave_bombers", "Bomber Pass", "Проход бомберов", 22, [
    ("enm_bomber", 70, 2, 3, "pat_line"),
    ("enm_drone", 30, 2, 4, "pat_random"),
])
wave("wave_rams", "Rammer Charge", "Таранная атака", 20, [
    ("enm_rammer", 80, 2, 4, "pat_vform"),
    ("enm_scout", 20, 1, 3, "pat_random"),
])
wave("wave_turrets", "Turret Grid", "Сеть турелей", 24, [
    ("enm_turret", 70, 2, 3, "pat_line"),
    ("enm_drone", 30, 3, 5, "pat_wedge"),
])
wave("wave_swarm", "Swarm Burst", "Вспышка роя", 18, [
    ("enm_swarmling", 100, 8, 14, "pat_circle"),
])
wave("wave_snipers", "Sniper Nest", "Снайперское гнездо", 22, [
    ("enm_sniper", 60, 2, 3, "pat_line"),
    ("enm_scout", 40, 2, 4, "pat_random"),
])
wave("wave_shielded", "Shield Wall", "Стена щитов", 24, [
    ("enm_shielded", 70, 2, 3, "pat_line"),
    ("enm_drone", 30, 2, 4, "pat_wedge"),
])
wave("wave_elite_mix", "Elite Escort", "Эскорт элиты", 26, [
    ("enm_elite", 40, 1, 2, "pat_vform"),
    ("enm_turret", 30, 1, 2, "pat_line"),
    ("enm_scout", 30, 2, 4, "pat_random"),
])
wave("wave_mines", "Minefield", "Минное поле", 22, [
    ("enm_bomber", 50, 2, 4, "pat_random"),
    ("enm_bomb", 50, 4, 8, "pat_line"),
])
wave("wave_gauntlet_a", "Gauntlet A", "Перчатка A", 24, [
    ("enm_rammer", 25, 1, 3, "pat_vform"),
    ("enm_sniper", 25, 1, 2, "pat_line"),
    ("enm_swarmling", 25, 6, 10, "pat_circle"),
    ("enm_drone", 25, 3, 5, "pat_wedge"),
])
wave("wave_gauntlet_b", "Gauntlet B", "Перчатка B", 26, [
    ("enm_elite", 30, 1, 2, "pat_line"),
    ("enm_shielded", 30, 1, 2, "pat_wedge"),
    ("enm_bomber", 20, 1, 2, "pat_random"),
    ("enm_turret", 20, 1, 2, "pat_line"),
])
wave("wave_pressure", "Pressure Cooker", "Скороварка", 28, [
    ("enm_swarmling", 35, 8, 12, "pat_circle"),
    ("enm_scout", 25, 3, 5, "pat_wedge"),
    ("enm_sniper", 20, 2, 3, "pat_line"),
    ("enm_rammer", 20, 2, 3, "pat_vform"),
])
wave("wave_finale_mix", "Finale Mix", "Финальный микс", 30, [
    ("enm_elite", 25, 1, 2, "pat_vform"),
    ("enm_shielded", 25, 2, 3, "pat_line"),
    ("enm_turret", 20, 1, 2, "pat_wedge"),
    ("enm_swarmling", 30, 8, 14, "pat_circle"),
])

# Extra mid waves for variety
wave("wave_mixed_light", "Mixed Light", "Лёгкий микс", 20, [
    ("enm_drone", 50, 3, 5, "pat_line"),
    ("enm_swarmling", 50, 4, 8, "pat_circle"),
])
wave("wave_mixed_mid", "Mixed Mid", "Средний микс", 22, [
    ("enm_scout", 40, 2, 4, "pat_wedge"),
    ("enm_bomber", 30, 1, 2, "pat_line"),
    ("enm_drone", 30, 2, 4, "pat_random"),
])
wave("wave_mixed_heavy", "Mixed Heavy", "Тяжёлый микс", 26, [
    ("enm_turret", 30, 1, 2, "pat_line"),
    ("enm_shielded", 30, 1, 2, "pat_wedge"),
    ("enm_rammer", 20, 1, 2, "pat_vform"),
    ("enm_sniper", 20, 1, 2, "pat_random"),
])

# --- levels ---
# difficulty_mult now also scales bosses, their parts and enemy projectile
# speed (see enemy.gd / boss.gd). Level 1 starts below 1.0 as a gentle intro
# (no rammer wave there — it was the hardest spot of the whole campaign),
# and the curve climbs to 2.9 at the finale.
LEVELS = [
    (1, "lvl_01_debris", "Kuiper Debris", "Обломки Кайпера",
     ["wave_intro_drones", "wave_scouts", "wave_mixed_light", "wave_scouts"],
     "", "bg_debris", "stage_a", 0.85, 800),
    (2, "lvl_02_patrol", "Eclipse Patrol", "Патруль Eclipse",
     ["wave_scouts", "wave_mixed_light", "wave_bombers", "wave_rams", "wave_turrets"],
     "boss_sentry", "bg_patrol", "stage_a", 1.0, 1200),
    (3, "lvl_03_mines", "Mine Fields", "Минные поля",
     ["wave_mines", "wave_bombers", "wave_scouts", "wave_mixed_mid", "wave_mines", "wave_rams"],
     "", "bg_mines", "stage_a", 1.15, 1600),
    (4, "lvl_04_forge", "Asteroid Forge", "Кузня астероидов",
     ["wave_turrets", "wave_shielded", "wave_mixed_mid", "wave_bombers", "wave_elite_mix", "wave_turrets"],
     "boss_forge", "bg_forge", "stage_a", 1.3, 2000),
    (5, "lvl_05_swarm", "The Swarm", "Рой",
     ["wave_swarm", "wave_scouts", "wave_swarm", "wave_mixed_mid", "wave_rams", "wave_swarm", "wave_elite_mix"],
     "", "bg_swarm", "stage_b", 1.45, 2400),
    (6, "lvl_06_mirror", "Mirror Dock", "Зеркальный док",
     ["wave_snipers", "wave_shielded", "wave_mixed_mid", "wave_turrets", "wave_snipers", "wave_elite_mix", "wave_pressure"],
     "boss_mirror", "bg_mirror", "stage_b", 1.6, 2800),
    (7, "lvl_07_silence", "Silent Corridor", "Тихий коридор",
     ["wave_snipers", "wave_scouts", "wave_snipers", "wave_rams", "wave_mixed_heavy", "wave_snipers", "wave_elite_mix"],
     "", "bg_silence", "stage_b", 1.75, 3200),
    (8, "lvl_08_harvester", "Harvester", "Жнец",
     ["wave_gauntlet_a", "wave_mines", "wave_shielded", "wave_swarm", "wave_mixed_heavy", "wave_elite_mix", "wave_pressure", "wave_gauntlet_b"],
     "boss_harvester", "bg_harvester", "stage_b", 1.95, 3800),
    (9, "lvl_09_gauntlet", "The Gauntlet", "Перчатка",
     ["wave_gauntlet_a", "wave_gauntlet_b", "wave_pressure", "wave_snipers", "wave_swarm", "wave_elite_mix", "wave_mixed_heavy", "wave_gauntlet_a"],
     "", "bg_gauntlet", "stage_c", 2.15, 4200),
    (10, "lvl_10_bastion", "Bastion", "Бастион",
     ["wave_shielded", "wave_turrets", "wave_mixed_heavy", "wave_elite_mix", "wave_pressure", "wave_gauntlet_b", "wave_snipers", "wave_finale_mix"],
     "boss_bastion", "bg_bastion", "stage_c", 2.35, 4800),
    (11, "lvl_11_descent", "Descent", "Спуск к вратам",
     ["wave_pressure", "wave_finale_mix", "wave_gauntlet_a", "wave_gauntlet_b", "wave_swarm", "wave_elite_mix", "wave_mixed_heavy", "wave_pressure"],
     "", "bg_descent", "stage_c", 2.6, 5500),
    (12, "lvl_12_heliostorm", "Heliostorm", "Гелиошторм",
     ["wave_finale_mix", "wave_pressure", "wave_gauntlet_b", "wave_elite_mix", "wave_snipers", "wave_shielded", "wave_swarm", "wave_finale_mix"],
     "boss_helioprime", "bg_heliostorm", "stage_c", 2.9, 8000),
]
for order, code, en, ru, waves, boss, bg, music, diff, bonus in LEVELS:
    add(
        "levels",
        code,
        {
            "title": i18n(en, ru),
            "order": order,
            "wave_pool_codes": waves,
            "boss_code": boss,
            "bg_tag": bg,
            "music_tag": music,
            "difficulty_mult": float(diff),
            "clear_bonus_score": bonus,
        },
    )

# --- shop ammo ---
AMMO_PACKS = [
    ("ammo_spread_s", "Spread Pack S", "Дробь S", "wpn_spread", 40, 300),
    ("ammo_spread_l", "Spread Pack L", "Дробь L", "wpn_spread", 120, 750),
    ("ammo_laser_s", "Laser Pack S", "Луч S", "wpn_laser", 25, 400),
    ("ammo_laser_l", "Laser Pack L", "Луч L", "wpn_laser", 80, 1000),
    ("ammo_missile_s", "Missile Pack S", "Ракеты S", "wpn_missile", 10, 500),
    ("ammo_missile_l", "Missile Pack L", "Ракеты L", "wpn_missile", 30, 1200),
    ("ammo_plasma_s", "Plasma Pack S", "Плазма S", "wpn_plasma", 30, 350),
    ("ammo_plasma_l", "Plasma Pack L", "Плазма L", "wpn_plasma", 90, 900),
    ("ammo_rail_s", "Rail Pack S", "Рельса S", "wpn_rail", 10, 600),
    ("ammo_rail_l", "Rail Pack L", "Рельса L", "wpn_rail", 30, 1500),
]
for code, en, ru, wpn, amt, price in AMMO_PACKS:
    add(
        "shop_ammo",
        code,
        {
            "title": i18n(en, ru),
            "weapon_code": wpn,
            "ammo_amount": amt,
            "price": price,
        },
    )


def php_json_encode(obj) -> str:
    """Approximate Yii Json::encode: compact, UTF-8, no ASCII escape."""
    return json.dumps(obj, ensure_ascii=False, separators=(",", ":"))


def main():
    payload = {"schemas": SCHEMAS, "items": ITEMS, "i18n": I18N}
    checksum = "sha256:" + hashlib.sha256(php_json_encode(payload).encode("utf-8")).hexdigest()
    bundle = {
        "format": "loreset/bundle-v1",
        "project": "heliostorm",
        # Must stay above the version published on the CDN (8 as of the balance
        # rework), otherwise ContentDB downloads the older CDN bundle over it.
        "version": 9,
        "generated_at": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S+00:00"),
        "checksum": checksum,
        **payload,
    }
    out = Path(__file__).resolve().parents[1] / "content" / "heliostorm.bundle.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(bundle, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    counts = {k: len(v) for k, v in ITEMS.items()}
    print(f"Wrote {out}")
    print("Items:", counts)
    print("Total items:", sum(counts.values()))
    print("I18n keys:", len(I18N))
    print("Checksum:", checksum)


if __name__ == "__main__":
    main()
