# vpn-tgbot: инвентаризация SQLite-специфики для миграции на PostgreSQL

Дата: 2026-12-02. Задача 047. Только чтение: код прочитан статически, живой `bot_data.db` (94 МБ) не открывался.

## Вердикт по размеру: **средняя** (SQL — механика, риск — в модели конкурентности)

- SQL-поверхность простая: ~28 файлов, все запросы — SELECT/INSERT/UPDATE/DELETE + JOIN/EXISTS/CASE. **Нет** JSON1, FTS, триггеров, представлений, оконных функций, CTE, UDF, ATTACH, GLOB, WITHOUT ROWID.
- Схема — 27 основных таблиц (schema.py:39–65) + 3 экспериментальные + `trace_correlations` (trace_correlation.py:44) + временная `sync_bonus_intents_migrating`. FK есть только в 7 «спутниковых» платежных таблицах (inline `REFERENCES`, см. schema.py:48–53,64); остальные связи держатся только в приложении.
- Но SQLite-специфика глубоко встроена в архитектуру: **одна глобальная общая связь** (`db = DatabaseManager()`, `check_same_thread=False`) на весь процесс (async-бот + FastAPI-админка + фоновые задачи + worker трассировки), сериализация записей через `BEGIN IMMEDIATE` + контроль `conn.in_transaction`, «атомарные» заявки на `rowcount == 1`, `lastrowid` в 13 местах, строковые таймстампы с лексикографической сортировкой, пайплайн деплоя на SQLite Online Backup API.
- Поэтому: перевод SQL — 1–2 недели механической работы; переделка модели соединений (пул), семантики транзакций и бэкапов — это то, что делает миграцию **средней**, а не маленькой. По строкам кода — меньше средней; по риску — ближе к крупной.

## Как сейчас устроено подключение

- `database/connection.py:7` — `DB_PATH = "bot_data.db"` (относительный путь, файл в корне проекта).
- `open_connection()` (`connection.py:99–117`): `sqlite3.connect(path, check_same_thread=False[, factory=_InstrumentedConnection])`, `row_factory = sqlite3.Row`, `PRAGMA foreign_keys = ON`. Метрики: `_InstrumentedCursor` / `_InstrumentedConnection` (`connection.py:32–74`) оборачивают execute/executemany/executescript/fetch*/commit/rollback.
- `database/manager.py:1194` — `db = DatabaseManager()` — **единственный** глобальный инстанс с единственной `self.conn`. Ей пользуются: async-хендлеры бота, FastAPI-роутеры (`admin/routers/*`), фоновые задачи (`tasks/background.py:88` исполняет SQL прямо через `db.conn.execute`), скрипты (`scripts/cryptopay_*.py`), а `utils/helpers.py:164,257`, `services/promotions.py:83`, `keyboards/__init__.py:22` проверяют `db.conn is None` как признак инициализации.
- Частные дополнительные соединения к тому же файлу: `observability.py` (каждое событие — своя связь, `open_connection` на `144,280,335,345,405,562,573,600`), `trace_correlation.py:66,213,235` (своя связь на операцию), readiness-проба `admin/routers/webhooks.py:119–126`, скрипты (`scripts/cryptopay_reconciliation.py`, `referral_reconciliation.py:9–12`).
- В прода-коде **не выставляется** `journal_mode` и `busy_timeout` (только в тестах, напр. `tests/test_deploy_backup.py:21`). Фактически: default journal (delete), default busy timeout 5 c.

## Сводная таблица: модуль:строка → фишка → как в Postgres / что менять

### database/connection.py

| Место | SQLite-фишка | Postgres / что менять |
|---|---|---|
| `7` | `DB_PATH = "bot_data.db"` — путь к файлу | `DATABASE_URL` (connection string); путь больше не имеет смысла |
| `32–49` | `_InstrumentedCursor(sqlite3.Cursor)` — подкласс sqlite3-курсора | Переписать instrumentation на psycopg (обёртка-декоратор или middleware пула); подкласс курсора не нужен |
| `52–74` | `_InstrumentedConnection(sqlite3.Connection)` — подкласс соединения, фабрика курсоров | То же: обёртка над `psycopg_pool.Connection` |
| `94,104` | `PRAGMA foreign_keys = ON` (enforce только при включённом PRAGMA, per-connection) | В PG FK из DDL действуют всегда. В DDL 7 inline `REFERENCES` (schema.py:48–53,64) — перенесутся 1:1 и будут enforced всегда: поведению для валидных данных разницы нет, для orphan-данных — появится ошибка (см. Изменения поведения №5) |
| `102,109` | `sqlite3.connect(path, check_same_thread=False)` | Пул соединений (`psycopg_pool.ConnectionPool`); `check_same_thread` — аналога нет, пул сам раздаёт соединения потокам |
| `103,110` | `row_factory = sqlite3.Row` (доступ по имени и индексу, `dict(row)`, `row.keys()`) | `RealDictRow` (psycopg3) / `RealDictCursor` (psycopg2). `dict(row)`-паттерны (~50 мест) и `.keys()` (users.py:36–40) покрываются без изменений; позиционный доступ `row[0]` (webhooks.py, trace_correlation.py) заменить на именованный |
| `99–117` | Функция возврата «одного» соединения | Функция/контекст `pool.connection()` (контекстный менеджер возврата в пул) |

### database/schema.py

| Место | SQLite-фишка | Postgres / что менять |
|---|---|---|
| `39–65` | 27 `CREATE TABLE IF NOT EXISTS`; `id INTEGER PRIMARY KEY AUTOINCREMENT` почти во всех | 27 DDL-строк переносится в PG каталог (CREATE TABLE IF NOT EXISTS — 1:1). `AUTOINCREMENT` → `GENERATED ALWAYS AS IDENTITY PRIMARY KEY` (или `SERIAL`); поведение одинаковое (sequence) |
| `46,61,47,64` | Составные/не-serial PK: `PRIMARY KEY(branch_id,key)` (branch_settings), `PRIMARY KEY(rule_id,user_id,subscription_updated_at)` (notification_deliveries), TEXT-PK (telegram_payment_confirmations, payout_requests) | 1:1 — PG так же поддерживает составные и TEXT-первичные ключи |
| `48,49,50,51,52,53,64` | Inline `REFERENCES payments(payment_id)` и т.п. — **7 FK** на спутниковых платежных таблицах (stars_invoice_quotes, cryptopay_invoices, cryptopay_creation_attempts, cryptopay_creation_responses, heleket_invoices, cryptopay_reconciliation_evidence, payout_requests→payouts) | 1:1 (inline REFERENCES — синтаксис PG). Нюанс: в SQLite эти FK активны только при `PRAGMA foreign_keys=ON` (connection.py:94,104), в PG — всегда |
| `40–42` | `TEXT ... DEFAULT CURRENT_TIMESTAMP` (updated_at в users/payments/subscriptions) | `TIMESTAMPTZ ... DEFAULT now()` — **рекомендуется сменить тип** (см. Изменения поведения №1). Если оставить TEXT: `DEFAULT (to_char(now(),'YYYY-MM-DD"T"HH24:MI:SS.MS'))` — но лучше тип |
| `41,43,55,58–63` | `REAL` для денег (`amount`, `cost`, `price`, `discount_value`, `promo_discount`) | `NUMERIC` — REAL для денег это риск копеечных расхождений (и в SQLite, и в PG); NUMERIC корректнее. Если REAL: `DOUBLE PRECISION` (поведение 1:1) |
| `40,42,43,55,56,57,58,59,60,62,63` | `INTEGER NOT NULL DEFAULT 1` / `DEFAULT 0` как булевы (`is_active`, `trial_activated`, `vpn_connected`, `reminder_sent`…) | `SMALLINT` (сохранить, минимум правок) или `BOOLEAN`. При BOOLEAN: SQL `WHERE col = 1` → `WHERE col`; в Python `True == 1` — сравнения не сломаются |
| `44` | `CHECK(outcome IN ('disabled','needs_review'))` и другие CHECK на enum-строках | Переносится 1:1, синтаксис тот же |
| `12,18,27,32,78,80,82,85,90,99` | Миграции по `PRAGMA table_info(таблица)` (есть ли колонка → `ALTER TABLE ADD COLUMN`) | `information_schema.columns` / `to_regclass`; **или** зафиксировать схему одним DDL-каталогом и перестать мигрировать incrementally (рекомендуется: в PG миграции — отдельный инструмент, alembic/manual SQL) |
| `66–69,101–102` | `CREATE INDEX IF NOT EXISTS ...` | Переносится 1:1 |
| `106–114` | `INSERT OR IGNORE` сиды (branches id=1, branch_admins, branch_settings, branch_tariffs) | `INSERT ... ON CONFLICT DO NOTHING` |
| `107,109` | Хак `.replace('?,?,?', '?,?')` в DDL-сиде | Исправить при переводе на `%s`-плейсхолдеры (см. сквозной пункт) |
| `116–135` | `EXPERIMENTAL_SYNC_BONUS_INTENTS_SCHEMA`, `EXPERIMENTAL_SYNC_ZERO_AWARDS_SCHEMA`, `EXPERIMENTAL_ROTATION_RESERVATIONS_SCHEMA` — сырые `CREATE TABLE` строки, исполняются по явному вызову (`sync_bonus_intents.py`, `rotation_reservations.py`) | Перенести в DDL-каталог; `CREATE TABLE` → в PG без изменений (кроме типов) |

### database/manager.py (1211 строк — главная поверхность)

| Место | SQLite-фишка | Postgres / что менять |
|---|---|---|
| `272,277,284,288,377,1020,1026,1032,1038` | `with self.conn:` — контекстный менеджер sqlite3 = имплицитный BEGIN/COMMIT/ROLLBACK при ошибке | `with conn:` в psycopg2 — та же семантика (commit при успехе, rollback при исключении). **Но**: в sqlite3 `with conn:` не закрывает курсор и работает на одной общей связи; в psycopg2 нужно `with pool.connection() as conn: with conn:` — двойной вложенный контекст. Паттерн повторяется ~9 местами |
| `317,324` | `if self.conn.in_transaction` + `BEGIN IMMEDIATE` | У psycopg2 соединения нет публичного `in_transaction` (есть `conn.get_transaction_status()` — не то же самое для этой логики). Требуется переписать «чистая связь?»-предпосылки на уровне приложения (флаг/обёртка). `BEGIN IMMEDIATE` → просто `BEGIN`; «сразу взять write-lock» в PG не нужно — конкуренция решается row-lock'ами (см. сквозной пункт «Транзакции») |
| `332–337,509` | `executemany`-апсерт `INSERT ... ON CONFLICT ... DO UPDATE SET value=excluded.value` (branch_settings, settings) | Поддерживается в PG 1:1 (ON CONFLICT — стандарт PG, появился именно там — SQLite заимствовал) |
| `368` | `BEGIN` (явный, manual commit/rollback) | 1:1 |
| `373–378` | Динамический `IN ({placeholders})` с `?` | Генерация `IN (%s,...)` — та же механика, меняется только символ плейсхолдера |
| `405,528,608,644,742,818,902,1068,1095` | `cursor.lastrowid` (13 мест) | **Нет аналога** — `INSERT ... RETURNING id` и чтение из результата. referrals.py:68 уже использует RETURNING — паттерн есть в проекте |
| `537,691,816` | `cursor.rowcount` | Есть в psycopg2 (`cur.rowcount`) — почти 1:1 |
| `665–682` | `claim_promo_code`: `INSERT ... SELECT` + `SELECT changes()` (`675`) + catch `sqlite3.IntegrityError` (`680`) | `changes()` → `cur.rowcount` (psycopg2 даёт для INSERT) или `RETURNING`. `sqlite3.IntegrityError` → `psycopg2.errors.UniqueViolation`/`IntegrityConstraintViolation` |
| `720,859–867` | Агрегаты `COALESCE(SUM(...),0)` + диапазоны по строковым таймстампам `updated_at>=? AND updated_at<?` (`866`), `payout_date>=?` | SQL 1:1; **но** при переходе колонок на TIMESTAMPTZ параметры-строки придётся конвертировать в `datetime` (см. Изменения поведения №1) |
| `816` | `rowcount` как «обновилось ли» | 1:1 |
| `893` | `BEGIN IMMEDIATE` | См. пункт выше |
| `919` | `status = "pending"` — **двойные кавычки** в строковом литерале (SQLite терпит, PG — синтаксическая ошибка: `"pending"` уйдёт как идентификатор) | Обязательно `'pending'` (одинарные). Скрытый баг, который «всплывёт» при миграции |
| `1021,1027,1033` | `UPDATE ... SET updated_at = CURRENT_TIMESTAMP` в TEXT-колонки | В PG `CURRENT_TIMESTAMP` — timestamptz, в TEXT не запишется. При типизации колонок — просто `now()`; при сохранении TEXT — `(now()::text)` с потерей формата контракта (см. №1) |
| `1132` | `julianday(s.expires_at) >= julianday(?) AND julianday(s.expires_at) < julianday(?)` | `(s.expires_at::timestamptz) >= ?::date AND ... < ?::date` при типизации; если TEXT остаётся — `extract(epoch from ...)/86400`. Рекомендуется: просто сравнение дат |
| `1149–1150` | `date(s.expires_at) <= ? AND date(s.expires_at) >= date('now')` — `date('now')` в SQLite = **UTC** | `s.expires_at::date <= ? AND ... >= CURRENT_DATE`. **Важно**: `CURRENT_DATE` зависит от timezone сессии — задать `SET timezone='UTC'` в пуле (см. №4) |
| `261,436` | `CAST(u.telegram_id AS TEXT) LIKE ?` (поиск по числовому telegram_id как строке) | Работает в PG: `u.telegram_id::text LIKE %s`. Альтернатива: `LIKE %s::text` — то же |
| `1194–1211` | `db = DatabaseManager()` — глобальный синглтон с одной связью; `init_database()` | Глобальный объект остаётся, но внутри — **пул** (`self.pool`), а не `self.conn`; вся прямая работа с `db.conn` вне `database/` (tasks/background.py:88, react_admin.py:1609, helpers.py:164,257, promotions.py:83, keyboards:22) — заменить на методы репозиториев |

### database/repositories/payments.py

| Место | SQLite-фишка | Postgres / что менять |
|---|---|---|
| `118,246` | `if self.conn.in_transaction: raise RuntimeError(...)` | Переписать на приложение-обёртку (флаг «связь занята транзакцией»); в пуле «чистая связь» = свежая из пула, без транзакции |
| `120,248` | `BEGIN IMMEDIATE` | `BEGIN` (авто через `with conn:`) + при необходимости `SELECT ... FOR UPDATE` / advisory lock на «заявку» |
| `157` | `INSERT OR IGNORE` | `ON CONFLICT DO NOTHING` |
| `193` | catch `sqlite3.IntegrityError`, включая динамический `__import__('sqlite3').IntegrityError` | `psycopg2.errors.UniqueViolation` (+ базовый `psycopg2.Error`); динамический импорт убрать |
| паттерны `rowcount == 1` + `NOT EXISTS` (claim_payment_activation, confirm) | «Атомарная заявка» = INSERT/UPDATE, который в SQLite уникален из-за глобальной write-lock'и | Работают в PG как есть: конкурентные UPDATE/INSERT с условием — только один получит rowcount=1. Семантика сохранена; `BEGIN IMMEDIATE` не нужен |

### database/repositories/settings.py

| Место | SQLite-фишка | Postgres / что менять |
|---|---|---|
| `11,52,66,82,96` | `in_transaction`-гарды | См. payments.py |
| `13,54,84` | `BEGIN IMMEDIATE` | См. payments.py |
| `37,44,113` | `with self.conn:` | Двойной контекст пула |
| `79` | Комментарий: сериализация опирается на **единый write-lock SQLite** | Переписать: в PG сериализация — row lock на `branch_settings(branch_id,key)` (UNIQUE-индекс даёт это бесплатно при ON CONFLICT) или `pg_advisory_xact_lock(branch_id)` где нужен глобальный порядок |

### database/repositories/admin.py, branch_admin.py, users.py, statistics.py

| Место | SQLite-фишка | Postgres / что менять |
|---|---|---|
| admin.py `8` | `BEGIN IMMEDIATE` | → `BEGIN`/автотранзакция |
| admin.py `19,21,62` | `lastrowid` | `RETURNING id` |
| admin.py `30` | `CAST(... AS TEXT) LIKE ?` | `::text LIKE %s` (1:1) |
| branch_admin.py `55,101` | `BEGIN IMMEDIATE` | → `BEGIN` |
| branch_admin.py `80` | `lastrowid` | `RETURNING id` |
| branch_admin.py `117,123` | `HAVING COUNT(*)=1` **без GROUP BY** | Работает в PG (одно неявное «групповое» выражение) — 1:1 |
| branch_admin.py `118,127` | `rowcount` | 1:1 |
| users.py `8` | `import sqlite3` | убрать |
| users.py `36–40` | `row.keys()` (API sqlite3.Row) | RealDictRow даёт `.keys()` — почти 1:1 |
| users.py `69` | `rowcount == 1` | 1:1 |
| users.py `80` | `COALESCE(col, ?)` | 1:1 |
| statistics.py (весь) | Агрегаты SUM/COUNT/COALESCE/NOT EXISTS по ISO-строкам | SQL 1:1; зависимость от лексикографического порядка — см. №1 |

### database/repositories: остальные

| Место | SQLite-фишка | Postgres / что менять |
|---|---|---|
| broadcasts.py `17–21` | Диапазоны `s.expires_at <= ?` / `> ?` по TEXT | 1:1 при TEXT; при типизации — параметры datetime |
| broadcasts.py `7` | `import sqlite3` | убрать |
| notifications.py `15–20` | `INSERT OR IGNORE` + `rowcount > 0` как заявка доставки | `ON CONFLICT DO NOTHING` + rowcount — 1:1 |
| subscriptions.py `11–22` | `dict(row)`, `?`, commit | 1:1 (плейсхолдер `%s`) |
| referrals.py `14–15,39,42,63` | `in_transaction`-гарды + `BEGIN IMMEDIATE` (два места) | См. payments.py |
| referrals.py `68` | `INSERT ... RETURNING referrer_id` | Уже PG-совместимо — оставить как есть (образец для остальных) |
| rotation_reservations.py `19–22,43` | `in_transaction` + `BEGIN IMMEDIATE` (экспериментальный primitive) | См. payments.py |
| sync_bonus_intents.py `19–24,106–109` | `in_transaction` + `BEGIN IMMEDIATE`, оффлайн-миграция по `EXPERIMENTAL_*`-схеме | То же; миграционная логика (сравнение схемы строкой `replace`) — перенести на DDL-каталог |
| sync_bonus_intents.py `30–42` | Миграционный паттерн: `sqlite_master` (view/table-перечень), `PRAGMA foreign_key_list(таблица)`, **rename-swap** (создать новую таблицу → INSERT SELECT → DROP → RENAME) из-за ограничений ALTER TABLE | В PG: `pg_catalog`/`information_schema` для инвентаря FK, и прямой `ALTER TABLE ... ADD COLUMN/ALTER COLUMN` — rename-swap не нужен |
| branches.py `18` | `CASE is_active WHEN 1 THEN 0 ELSE 1 END` | 1:1 |
| branches.py `21–23` | Динамический WHERE slug | 1:1 |
| promotions.py `5–9` | Простой SELECT JOIN | 1:1 |

### Вне database/: observability, metrics, trace correlation

| Место | SQLite-фишка | Postgres / что менять |
|---|---|---|
| observability.py `144–160` | **Каждое событие** — `open_connection` (своя связь на `bot_data.db`) → INSERT (19 `?`) → commit → close | Пул: `with pool.connection() as conn:`; при высокой частоте событий — батчинг или отдельная таблица/конвейер. 1 событие = 1 соединение из пула |
| observability.py `151` | `datetime.now(timezone.utc).isoformat()` → TEXT с суффиксом `+00:00` | При типизации occurred_at → `datetime`-объект; **уже смешанный формат** с naive-строками других таблиц (см. №1) |
| observability.py `116` | `SELECT 1 FROM sqlite_master WHERE type='index' ...` | `pg_indexes` / `to_regclass('idx_observability_retention')` |
| observability.py `118` | Retention: `julianday(occurred_at) < julianday('now','-30 days')` + `ORDER BY julianday(occurred_at), id LIMIT 1000` | `occurred_at < now() - interval '30 days' ORDER BY occurred_at, id LIMIT 1000` (при типизации) — заметно проще |
| observability.py `280,335,345,405,562,573,600` | `open_connection` на каждый read | Пул |
| observability.py `347–349,598–600` | String-сравнение `occurred_at >= ?` с ISO-строкой | 1:1 при TEXT; при типизации — datetime |
| observability.py `463,483,488,617` | `datetime.fromisoformat(...)` парсинг сохранённых строк | При типизации драйвер вернёт `datetime` — парсинг убрать |
| trace_correlation.py `44–45` | `CREATE TABLE IF NOT EXISTS trace_correlations (legacy_id TEXT PRIMARY KEY, created_at INTEGER ...)` + индекс | 1:1 (TEXT PK нормален в PG); `created_at` — unix epoch int, не ISO — сохранить как есть |
| trace_correlation.py `66` | `sqlite3.connect(db_path, timeout=0.1)` на цикл воркера | Соединение из пула; `timeout=0.1` → `connect_timeout` / `statement_timeout` |
| trace_correlation.py `85` | `INSERT OR IGNORE` | `ON CONFLICT DO NOTHING` |
| trace_correlation.py `129` | `DELETE ... WHERE legacy_id IN (SELECT ... ORDER BY ... LIMIT ?)` | 1:1 (LIMIT работает в DELETE-CTE/subquery) |
| trace_correlation.py `213,235` | `sqlite3.connect(db_path, timeout=0)` для lookup | Пул (read-соединение) |
| trace_correlation.py `239–245` | Чанки по 900 параметров — **исторический лимит SQLite 999** | Лимита нет (в PG до 65535 `Oid` на statement); чанки можно убрать или оставить как защиту |
| metrics.py `60–62,154–155,167` | Метрики PRAGMA foreign_keys setup, `_DB_METHODS` включает `executescript` | Метрика foreign_keys — удалить (или заменить на pool-метрики); `executescript` из методов убрать |
| metrics.py `175–195` | Классификация ошибок: `sqlite3.IntegrityError/OperationalError/ProgrammingError/InterfaceError`, `sqlite_errorcode & (SQLITE_BUSY\|SQLITE_LOCKED)` → `DB_BUSY` | `psycopg2.errors.UniqueViolation` → integrity; `psycopg2.OperationalError` → operational; BUSY-метрика → `lock_timeout`/pool exhaustion (`psycopg_pool.OperationalError`). Семантика метрик меняется — дашборды обновить |

### Вне database/: роутеры, бэксграунд, скрипты, интеграции

| Место | SQLite-фишка | Postgres / что менять |
|---|---|---|
| admin/routers/webhooks.py `117–126` | Readiness: отдельное `sqlite3.connect(uri, uri=True, timeout=0.2)` с `?mode=rw`, `BEGIN IMMEDIATE`, `SELECT ... LIMIT 1`, dummy-write `UPDATE users SET id = id WHERE 0` | Пул + `SELECT 1` (+ при желании advisory lock). Dummy-write не нужен: в PG «написал в таблицу» ≠ готовность, достаточно живой связи. `except (sqlite3.Error, OSError, ...)` → `psycopg2.Error, OSError` |
| admin/routers/branches.py `9,244` | `import sqlite3`, `except sqlite3.IntegrityError` | `psycopg2.errors.UniqueViolation` |
| admin/routers/react_admin.py `7,1584,1608,2329` | `except sqlite3.IntegrityError` | `psycopg2.errors.UniqueViolation` |
| admin/routers/react_admin.py `1609` | `db.conn.rollback()` — прямой доступ к глобальной связи | Метод репозитория (rollback на своём соединении) |
| tasks/background.py `88` | `db.conn.execute('SELECT * FROM notification_rules WHERE is_active=1')` — **raw SQL через глобальную связь из async-задачи** | Метод репозитория `list_active_notification_rules()` |
| utils/helpers.py `164,257`; services/promotions.py `83`; keyboards/__init__.py `22` | `if db.conn is None` / `if not db.conn` — признак инициализации | Флаг `db.ready` (пул создан) |
| scripts/deploy_backup.py `11` | `PRAGMA integrity_check` | `pg_dump --format=custom` + restore-тест / `amcheck` (если установлен); «ok»-критерий меняется |
| scripts/deploy_backup.py `17–27` | `os.open(O_EXCL)`, удаление sidecar `-wal/-shm/-journal`, `sqlite3.connect(uri, mode=ro)` + **`src.backup(dst)` — Online Backup API** | `pg_dump -Fc` (online, консистентно) или `pg_basebackup`; sidecar-файлы исчезают. **Точка входа deploy-пайплайна** |
| scripts/observability_retention_index.py `12–14` | `sqlite3.connect(uri, mode=rw)`, `CREATE INDEX ... ON observability_events(julianday(occurred_at))` — **индекс на выражении** | Индекс на выражении поддерживается: `CREATE INDEX ... ON observability_events((occurred_at::timestamptz))` или просто на типизированной колонке; `?mode=rw`-защита → проверка `has_table_privilege`/`pg_is_in_recovery` |
| scripts/cryptopay_reconciliation.py, cryptopay_find_invoices.py `23–25`, cryptopay_confirm_legacy_paid.py `29–31`, cryptopay_recover_invoice.py `25`, cryptopay_mainnet_preflight.py `13–15`, heleket_preflight.py `13` | `sqlite3.connect(uri, mode=ro)` + `row_factory = sqlite3.Row` + `?` | Пул/psycopg read-only (отдельный read-only роль, если нужно), `%s` |
| scripts/manage_db.py `93–94,59` | `temp_db.connect()`, `db.conn.cursor()`, `db.update_payment_status(...)` | Через API/пул; `cursor()`-хак убрать |
| referral_reconciliation.py `9–22` | `sqlite3.connect(uri, mode=ro)`, проверка таблиц через `sqlite_master` | `pg_catalog`/`information_schema`; остальное SQL 1:1 |
| .github/workflows/deploy.yml `40,71` | Деплой вызывает `deploy_backup.py bot_data.db $BACKUP.db` | Шаг бэкапа → `pg_dump` (см. выше) |
| docs/operations.md `5–9,19` | Backup = `cp bot_data.db` + `PRAGMA integrity_check`; диагностика «database is locked» | Переписать: `pg_dump`/`pg_basebackup`, restore-проверка; «locked» → lock timeout / pool |
| utils/datetime.py `5–21` | `as_utc`/`utc_storage` — контракт naive-UTC ISO-строк, `LEGACY_TIMESTAMP_TIMEZONE` | Ключевой модуль при типизации таймстампов; при хранении TEXT — оставить как есть |

## Сквозные (повторяющиеся) особенности

1. **Плейсхолдер `?`** — все SQL-строки проекта (~200 запросов). В psycopg2 → `%s` (в psycopg3 — тоже `%s` позиционно). Механическая, но объёмная замена; единовременно через linter/скрипт.
2. **`sqlite3.Row` / `dict(row)`** — доступ к строкам по имени используется в ~50 местах (`dict(row)`, `row['x']`, `row[0]`). RealDictRow покрывает всё; `row[0]` (позиционно) встречается в webhooks/trace_correlation — заменить на именованный доступ.
3. **Транзакционная модель** — два стиля:
   - имплицитный: `with self.conn:` / одиночные автотранзакции;
   - явный: `BEGIN IMMEDIATE` + ручной commit/rollback + **предпосылка «чистая связь»** (`in_transaction`-гарды в payments, settings, referrals, rotation_reservations, sync_bonus_intents).
   В PG: первый стиль → пул + `with conn:`; второй → убрать `BEGIN IMMEDIATE` (в PG нет глобальной write-lock'и, и «сразу блокировать запись» не нужно). Атомарность «заявок» (claim-паттерны: `INSERT OR IGNORE` + `rowcount`, `UPDATE ... WHERE used_at IS NULL` + `rowcount == 1`) **сохраняется** за счёт row-locks и UNIQUE-ограничений. Где нужен именно «один на всё» (settings-сериализация, комментируется в settings.py:79) — `pg_advisory_xact_lock(key)` или полагаться на row lock.
4. **Одна глобальная связь на процесс** — главная архитектурная фишка. PG-коннекшн нельзя (и не нужно) шарить между потоками: → `psycopg_pool.ConnectionPool`. Все прямые `db.conn`-обращения вне `database/` (7 мест, см. таблицу) закрыть API-методами.
5. **Строковые таймстампы** — все датируются `datetime.now().isoformat()` (naive local) в TEXT; observability пишет aware UTC (`+00:00`). Сортировки/диапазоны (`ORDER BY created_at`, `expires_at <= ?`, `updated_at >= ?`) работают только благодаря лексикографическому порядку единого формата. См. Изменения поведения №1.
6. **`lastrowid`** — 13 мест, все → `RETURNING id`.
7. **Типы исключений** — `sqlite3.IntegrityError` в ~11 местах (payments.py ×6, manager.py, admin/routers/branches.py, react_admin.py ×3) + классификатор всех `sqlite3.*`-ошибок в metrics.py.

## Изменения поведения при миграции (по убыванию риска)

1. **Строковые vs типизированные таймстампы (критично).** Если оставить TEXT — почти всё работает 1:1, **кроме**: `date('now')`/`julianday('now')` (UTC) → `CURRENT_DATE`/`now()` (TZ сессии — задать UTC); `CURRENT_TIMESTAMP` в DEFAULT/SET — формат строки изменится. Рекомендуется миграция типов → `TIMESTAMPTZ`: тогда (а) все `WHERE col >= ?` получают datetime-параметры, (б) `as_utc`/`LEGACY_TIMESTAMP_TIMEZONE` участвуют в конвертации legacy-значений (naive local), (в) `ORDER BY` становится семантическим — для строк с **разными** форматами (naive vs `+00:00`) порядок может отличаться от прежнего лексикографического. Данные 94 МБ мигрировать только через явную конверсию с проверкой.
2. **`status = "pending"` (manager.py:919)** — двойные кавычки. В SQLite — строка, в PG — идентификатор → ошибка выполнения. Найти и поправить **до** миграции (сейчас — работающий скрытый баг).
3. **Исчезновение `database is locked` / глобальной write-lock'и.** Приложение нигде не обрабатывает SQLITE_BUSY кроме metrics — но допущение «одна запись за раз, FIFO» лежит в основе комментов и claim-паттернов. В PG конкурентность выше: проверить, что все «read-modify-write» защищены row-locks/UNIQUE (по инвентаризации — защищены), а дедлоков нет (циклические lock-wait).
4. **Timezone сессии.** SQLite `date('now')`/`julianday('now')` — всегда UTC. PG `CURRENT_DATE`/`now()` — TZ сервера/сессии. Задать `options='-c timezone=UTC'` в connection string пула, иначе «напоминания об истечении» (manager.py:1149–1150) сдвинутся на часовой пояс сервера.
5. **FK: пер-connection PRAGMA → постоянный enforce.** В DDL 7 inline `REFERENCES` (спутниковые платежные таблицы, schema.py:48–53,64). В SQLite они действуют только на связях с `PRAGMA foreign_keys=ON` (есть в `open_connection`, но **нет** в частных `sqlite3.connect` скриптов/readiness-пробы — туда orphan-записи теоретически попасть могут). В PG FK из DDL действуют всегда: если в живых данных есть orphans по этим 7 таблицам — соответствующие INSERT начнут падать с `ForeignKeyViolation`. Перед cutover прогнать проверочный запрос на сирот (7 LEFT JOIN-проверок) и решить: почистить данные либо временно отключить FK (`NOVALIDATE` + `NOT VALID` — не спасает на запись, только на валидацию; запись всё равно блокируется). Остальные связи (users↔payments и т.д.) FK не имеют и в PG не появятся — поведение там 1:1.
6. **Ошибки и метрики.** `sqlite3.*`-исключения → `psycopg2.errors.*`; метрика `DB_BUSY` (SQLITE_BUSY/LOCKED) теряет смысл → заменить на lock_timeout/pool-метрики. Дашборды и алерты по `vpn_database_*` обновить.
7. **Бэкапы.** SQLite Online Backup API (deploy_backup.py) → `pg_dump -Fc` (логический, по таблице) или `pg_basebackup` (физический, с PITR через WAL). `PRAGMA integrity_check` → тест-restore (и/или `pg_amcheck`). `docs/operations.md` и deploy.yml переписать. RPO/RTO и «не копировать файл под живым процессом» (operations.md:5) — вопрос закрывается сам собой (бэкап online по протоколу).
8. **Booleans как INTEGER.** Если перевести на BOOLEAN: все `WHERE x = 1` → `WHERE x` (многовещево); если оставить SMALLINT — 1:1. Рекомендация: SMALLINT, чтобы не трогать SQL.
9. **`AUTOINCREMENT` → IDENTITY.** Внешне идентично (sequence, без переиспользования после DROP). Нюанс: в SQLite rowid уникален на файл — в PG id уникален в пределах таблицы (и так было).
10. **`executescript`** — только в instrumentation-обёртках, нигде не вызывается. Убрать из метрик.
11. **Границы лимитов.** SQLite 999 параметров (чанки по 900 в trace_correlation.py) — в PG нет; `busy_timeout`/`timeout=` аргументы `sqlite3.connect` — на `connect_timeout`/`statement_timeout`.
12. **Чтение `sqlite_master`** (observability.py:116, referral_reconciliation.py:12) → `information_schema`/`pg_catalog`.
13. **Файловая модель** (URI `mode=ro`/`mode=rw`, sidecar `-wal/-shm/-journal` в deploy_backup.py, «не открывайте production-файл редакторами» — operations.md:19) — исчезает; replace-защита `mode=rw` (не создать пустую БД по опечатке) → проверять существование БД явно.

## Что НЕ используется (можно не мигрировать)

JSON1/`json_extract` (metadata — просто TEXT с JSON-строкой), FTS, триггеры, представления, оконные функции, CTE, UDF/`register_function`, ATTACH, GLOB, `WITHOUT ROWID`, virtual tables, `LATEST`/`LAST`-функции, `random()` в SQL, `ZONED`-таймзоны.

## Рекомендуемый порядок миграции (кратко)

1. **До**: поправить `status = "pending"` (manager.py:919); закрыть `db.conn`-обращения вне `database/` API-методами; вынести DDL в единый каталог (schema.py → `sql/`), миграции `PRAGMA table_info` → alembic/manual-каталог.
2. **Ядро**: пул (psycopg_pool) вместо `self.conn`; `open_connection` → `pool.connection()`; плейсхолдеры `?` → `%s`; `lastrowid` → `RETURNING id`; `INSERT OR IGNORE` → `ON CONFLICT DO NOTHING`; `BEGIN IMMEDIATE`/`in_transaction`-гарды → `with conn:` + advisory/row-locks по месту.
3. **Таймстампы**: решить TEXT vs TIMESTAMPTZ (решение в «Решения»); конверсия данных 94 МБ через `as_utc`-логику; TZ сессии = UTC.
4. **Вокруг**: readiness-проба, метрики (классификатор ошибок, DB_BUSY), scripts (deploy_backup → pg_dump, retention index, cryptopay/heleket preflight, manage_db, referral_reconciliation), deploy.yml, docs/operations.md.
5. **Валидация**: существующий тест-парк (init.sh → pytest, ~100+ файлов тестов, включая concurrency-тесты на WAL/busy_timeout) переписать на PG (врем. БД через pg_tmpcontainer/testcontainers); прогнать конкурентные сценарии (payment claims, referral claims, settings-раза).

## Итог

Поверхность — **средняя**: ~28 файлов, ~200 SQL-строк, 31 таблица (27 основных + 3 экспериментальные + trace_correlations), без экзотики в SQL. Ядро риска — не SQL, а (а) единая глобальная связь и (б) допущение глобальной write-lock'и + (в) строковые таймстампы + (г) бэкап-инфраструктура на Online Backup API. Все четыре имеют прямые PG-аналоги без потери функциональности; потери поведения нет, кроме осознанных решений из списка выше (FK, типы таймстампов, TZ).
