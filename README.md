# Heliostorm

Вертикальный аркадный космический шутер на **Godot 4.6**. Весь игровой контент и баланс хранятся в бандле Loreset (`loreset/bundle-v1`).

## Быстрый старт

1. Откройте папку `demo-game` в Godot **4.6+**.
2. Запустите сцену `scenes/ui/main_menu.tscn` (указана как main).
3. Управление: WASD/стрелки, Space/ЛКМ — огонь, 1–6 — оружие, Esc — пауза. На тачскрине: удержание пальца — движение к точке касания и автоогонь. Портрет масштабируется равномерно (`stretch/aspect=keep`).

## Контент (LSL)

| Файл | Назначение |
|------|------------|
| [`content/heliostorm.bundle.json`](content/heliostorm.bundle.json) | Полный бандл (схемы + записи + i18n) |
| [`tools/generate_bundle.py`](tools/generate_bundle.py) | Генератор бандла |
| [`GDD.md`](GDD.md) | Дизайн-документ и спеки арта/аудио |

Перегенерация бандла:

```bash
python3 tools/generate_bundle.py
```

Smoke-тест (headless):

```bash
godot --headless --path . --scene res://tools/smoke_test.tscn
```

Импорт в Loreset: `POST /v1/projects/{id}/import` с телом бандла. После правок в CMS экспортируйте JSON обратно в `content/heliostorm.bundle.json` и перезапустите игру (или нажмите **Reload Bundle** в меню). Override: `user://heliostorm.bundle.json`.

## Структура

```
scripts/content/   BundleLoader, ContentDB, AssetRegistry
scripts/player/    Корабль, оружие, броня, неуязвимость
scripts/combat/    Снаряды, пикапы
scripts/enemies/   Мобы, волны, боссы и части
scripts/meta/      GameState, ангар/магазин
scripts/levels/    Контроллер уровня
scenes/            UI + геймплей
```

Ассеты подкладываются по путям из GDD §10–12; при отсутствии файла используются примитивы Godot.
