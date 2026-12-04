# WIP-ветка feature/telegram-subscription-miniapp: статус

Файл отражает состояние незакоммиченных изменений на ветке `feature/telegram-subscription-miniapp`.
Актуализируется при каждом рабочем срезе; коммитов нет.

## Общие сведения

- Ветка: `feature/telegram-subscription-miniapp` (обновлена с `origin/main`).
- Массовый WIP: ~58 изменённых файлов + ~150 новых (admin-панель React: `frontend/`, `admin/react_dist/`, `admin/routers/react_admin/`, `admin/routers/react_design_upload.py`, `admin/react_logic.py`, репозитории `database/repositories/*`, криптоплатежи, Heleket, синхронизация, новые тесты `tests/test_react_*`, `tests/fixtures/`).
- База по тестам (замер 2026-12-02 до рефакторинга): **1622 passed, 7 skipped, 0 failed** (~284 c, `pytest -q` через `init.sh`).

## refactor

### 2026-12-02 — разделение `admin/routers/react_admin.py` на пакет (задача 048)

Монолитный `admin/routers/react_admin.py` (2805 строк, 148 HTTP-маршрутов) разделён на пакет
`admin/routers/react_admin/` без изменения публичного интерфейса и HTTP-поведения:

| Модуль | Строк | Зона ответственности |
|---|---|---|
| `react_admin/design.py` | 745 | layout-дефолты, input-классы, `/design/*` маршруты, `TERMS`, `DESIGN_BUTTON_KEYS`, `CALCULATOR_EMOJI_TERMS`, `EXTRA_EMOJI_BUTTONS`, классы `Design*` |
| `react_admin/auth.py` | 167 | `scope_error`/`write_error`, сессия/branch-access, login и страницы; `DIST` (путь к `admin/react_dist`) |
| `react_admin/branches.py` | 793 | CRUD веток, финансы, purchase-rules, admin-account, tokens/keys, crypto, payment, stars, traffic, technical, identity, тарифы |
| `react_admin/users.py` | 345 | пользователи: delete/bulk/replace, remnawave remote ops, sync, `user_activity`, `user_data`, `sub_link_for` |
| `react_admin/operations.py` | 845 | broadcast, settings/maintenance, monitoring, notifications, branch-settings/referrals, statistics/payments, sales/promos |
| `react_admin/__init__.py` (фасад) | 81 | оригинальный импорт-блок + re-export всех 215 имён + сборка `router` + shim `_ReExportModule` для пропатчивания |

Ключевые решения:

- Код выносился **пословно** (AST-карта топ-уровневых записей), переписывание не делалось; паритет подтверждён байткодом: 148/148 роутов, 0 различий `co_code`/`co_names`/`co_varnames`/defaults/dependencies у endpoint'ов, 277/277 публичных имён модуля на месте, pydantic-схемы идентичны.
- `admin/app.py` не тронут: `from admin.routers import ... react_admin ...` и `app.include_router(react_admin.router)` работают без изменений.
- Роутер собирается плоским `router.routes.extend(...)` вместо `include_router()`: FastAPI 0.165 оборачивает включённые роутеры в ленивый `_IncludedRouter`, который ломает инвентаризационные тесты, итерирующие `react_admin.router.routes`.
- Тесты патчат имена в фасаде (`react_admin.db`, `react_admin.media_library_entries`, `react_admin._is_active`, `react_admin.datetime` и др.): класс модуля переключён на `_ReExportModule`, зеркалящий `setattr`/`delattr` в подмодули, где имя есть в `__dict__` (проверено против `pytest.MonkeyPatch`, включая undo).
- `DIST` перенесён в `auth.py` (используют только страницы): путь скорректирован на `parent.parent.parent / 'react_dist'`, резолвится на `admin/react_dist` как раньше.

Итог: полный прогон тестов после разделения — см. `reports` / лог (см. отчёт 048). Старый `admin/routers/react_admin.py` удалён.
