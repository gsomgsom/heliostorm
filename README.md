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

Импорт в Loreset: `POST /v1/projects/{id}/import` с телом бандла.

## Обновление контента с CDN

При старте игра сама проверяет свежесть бандла:

1. Загружается лучшая локальная копия: самая новая валидная из скачанных (`user://bundles/bundle-v{N}.json`), иначе — встроенная `content/heliostorm.bundle.json`.
2. В фоне скачивается `versions.json` с CDN (формат описан в [`doc/cdn-versions.md`](../doc/cdn-versions.md)). Если `latest` новее загруженной версии — бандл скачивается, сохраняется в `user://bundles/` и применяется на лету (меню обновится по сигналу `ContentDB.bundle_loaded`).
3. Любая сетевая ошибка молча оставляет текущую версию.

Адрес папки CDN задаётся в настройках проекта Godot: `loreset/cdn/base_url` (по умолчанию `https://s3-user-e622be-default-bucket.storage.clo.ru/heliostorm/`; игра запрашивает `<base_url>versions.json`). Публикация новой версии — кнопкой **Publish to CDN** в Loreset.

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
