# Схема SQLite-базы `bot_data.db` (vpn-tgbot)

Дата: 2026-12-02 (смена 055). Документ составлен **строго read-only**:
`sqlite3.connect("file:/home/countgrey/vpn-tgbot/bot_data.db?mode=ro", uri=True)`.
Никаких WAL-checkpoint'ов, `VACUUM` или записей в файл; приложение не запускалось.
Полный дамп DDL, `PRAGMA table_info`, FK-списка и row-count — в [schema-dump.sql](schema-dump.sql).

---

## 1. Сводка

| Параметр | Значение |
|---|---|
| Файл | `/home/countgrey/vpn-tgbot/bot_data.db` (корень проекта; `DB_PATH = "bot_data.db"`, `database/connection.py`) |
| Размер | 94 785 536 байт (~90 МБ) |
| journal_mode | `delete` (WAL не используется; файлов `-wal`/`-shm` нет) |
| page_size / page_count | 4096 / 23141 |
| `PRAGMA schema_version` | 102 (схема перемигрирована/пересобрана множество раз) |
| Объекты | **28 таблиц, 9 индексов, 4 триггера, 0 представлений, 23 FK** |
| `PRAGMA foreign_key_check` | 0 нарушений |
| Основной объём | `observability_events` — 202 531 строка (retention 30 дней) |

### Количество строк (read-only `SELECT COUNT(*)`)

| Таблица | Строк | Таблица | Строк |
|---|---:|---|---:|
| observability_events | 202 531 | broadcast_history | 8 |
| branch_tariffs | 9 451 | cryptopay_invoices | 8 |
| branch_settings | 270 | cryptopay_creation_attempts | 4 |
| payments | 18 | cryptopay_creation_responses | 4 |
| app_settings | 11 | heleket_invoices | 2 |
| branch_admins | 2 | notification_deliveries | 2 |
| branch_sales | 1 | notification_rules | 3 |
| branches | 1 | payout_requests | 0 |
| broadcast_history | 8 | payouts | 1 |
| promo_claims | 1 | referral_connect_enabled_details | 0 |
| promo_codes | 5 | referral_connect_intents | 0 |
| referrals | 0 | stars_invoice_quotes | 1 |
| subscriptions | 3 | telegram_payment_confirmations | 3 |
| users | 3 | user_rename_locks | 0 |
| cryptopay_reconciliation_evidence | 0 | | |

---

## 2. Как создаётся и мигрируется схема

- **Одно глобальное подключение**: `db = DatabaseManager()` создаётся при импорте
  `database/manager.py:1194-1199` (`check_same_thread=False`), сразу вызывается `db.init_db()`.
  Подключение открывается через `database/connection.py::open_connection` с
  `PRAGMA foreign_keys=ON`.
- **Установка схемы при каждом старте процесса**: `init_db()` →
  `database/schema.py::initialize_schema(conn)` — 27 `CREATE TABLE IF NOT EXISTS`
  + 6 индексов `idx_observability_*` + аддитивные `ALTER TABLE`-миграции + сиды.
  Т.е. при каждом запуске бота/админки схема проверяется и дозаполняется.
- **Аддитивные миграции** (`schema.py:10-33, 78-102`): `payments.promo_percent_values`,
  `payments.payment_method`, `payments.funds_recipient`, `users.subscription_domain`,
  `users.last_seen_at`, `users.remnawave_id`, `users.{short_uuid, last_node_uuid,
  first_connected_at, last_traffic_reset_at, sub_revoked_at}`,
  `subscriptions.{used_traffic_bytes, lifetime_used_traffic_bytes}`,
  `observability_events.{trace_id, span_id, parent_span_id, operation, stage}`
  + индексы `idx_observability_trace`, `idx_observability_operation`.
- **Сиды** (`schema.py:106-115`): ветка `id=1` (в репо — slug `main`/«Главный филиал»),
  админ `admin`, `price_{30,90,365}` в `branch_settings`, по одной строке тарифа
  на каждый день из `TARIFF_CONFIG` (`config/settings.py:18` — 30/90/365),
  `trial_days=3`, `trial_devices=2`, `trial_data_gb=100`, `support_username`,
  `referral_enabled=1`. **Важно**: `INSERT OR IGNORE INTO branch_tariffs`
  (без уникального ограничения на `(branch_id, days)`) выполняется при каждом
  старте → дубликаты, см. раздел 7.1.
- **Экспериментальные таблицы** (`schema.py:116-135`): `sync_bonus_intents`,
  `sync_zero_awards`, `rotation_reservations` — DDL вынесен в константы и
  создаётся по требованию (фича синхронизации реферальных бонусов,
  `database/repositories/sync_bonus_intents.py`). В живой БД **отсутствуют**.
  `trace_correlations` — только в тестах как fixture.
- `journal_mode=delete` → WAL-файлы не образуются; `schema_version=102` —
  косвенное свидетельство множества исторических ALTER и пересборок таблиц.

> **ВНИМАНИЕ**: живая БД и DDL из `schema.py` **не совпадают** — часть таблиц
> пересобрана версией кода, которой нет в репозитории (FK, триггеры, колонка
> `payments.currency`). Подробно — раздел 6.

---

## 3. Таблица → назначение → ключевые поля → кто пишет/читает

Легенда: **Пишет** — модули с INSERT/UPDATE/DELETE (методы-источники);
**Читает** — модули с SELECT/JOIN. Строки — живые на момент снимка.

### 3.1 Ядро: пользователь и подписка

#### `users` (3 строки)
- **Назначение**: учётные записи бота. Один Telegram-пользователь на ветку
  (`UNIQUE(branch_id, telegram_id)`) + учётник в панели
  (`UNIQUE(branch_id, marzban_username)`; в живой БД дополнительно —
  глобальная уникальность имени триггерами, раздел 6).
- **Ключевые поля**: `telegram_id`, `marzban_username`, `referral_code` (UNIQUE,
  ссылка-приглашение), `referred_by → users.id` (self-FK), `trial_activated/
  trial_connected(+_at)`, `branch_id`, `telegram_username`, `subscription_domain`,
  `last_seen_at`; **Remnawave-данные**: `remnawave_id`, `short_uuid`,
  `last_node_uuid`, `first_connected_at`, `last_traffic_reset_at`, `sub_revoked_at`.
- **Пишет**:
  - `database/repositories/users.py` — `mark_trial_activated` (:61),
    `mark_trial_connected`, `reset_trial_activation`,
    `reset_user_subscription_domain` (:25), `update_telegram_username` (:55);
  - `database/manager.py` — `add_user` (INSERT :738 + UPDATE username),
    `set_user_remnawave_details` (:1013-1022), `set_user_remnawave_id` (:1024-1028),
    `set_user_last_seen` (:1030-1033), `delete_branch` (DELETE :378);
  - `database/repositories/settings.py` — `save_branch_pricing_settings` (:46),
    `set_subscription_domain` (:114) — `UPDATE users SET subscription_domain`
    для пользователей с NULL;
  - `admin/routers/webhooks.py:126` — readiness-проба
    `UPDATE users SET id=id WHERE 0` (write-операция без затрагивания строк);
  - живые триггеры `users_global_name_*` / `users_reserved_name_*`
    (валидация `marzban_username`, раздел 6).
- **Читает**: `repositories/users.py` (все getters), `manager.py` (`get_user_by_*`),
  `repositories/admin.py` (админ-отчёты), `statistics.py`, `broadcasts.py`,
  `payments.py`, `referrals.py`, `sync_bonus_intents.py`, `scripts/manage_db.py`,
  `admin/routers/users.py`.

#### `subscriptions` (3 строки)
- **Назначение**: локальная копия состояния подписки пользователя
  (источник истины для сроков/лимитов — панель Remnawave; см. 3.9).
  Одна на пользователя (`user_id UNIQUE NOT NULL → users.id ON DELETE CASCADE`).
- **Ключевые поля**: `expires_at`, `device_limit`, `data_limit_gb`,
  `reminder_sent` (флаг напоминания), `used_traffic_bytes` /
  `lifetime_used_traffic_bytes` (трафик, синхронизированный из Remnawave),
  `updated_at` (база для claim'ов notification_deliveries).
- **Пишет**: `manager.py` — `add_or_update_subscription` (:1046-1061; при
  продлении сбрасывает `reminder_sent=0`), `set_subscription_traffic`
  (:1036-1043), `delete_branch` (DELETE :375);
  `repositories/subscriptions.py:19-22` — `update_reminder_sent`;
  `repositories/sync_bonus_intents.py:187` (экспериментальная синхронизация).
- **Читает**: `manager.py` / `repositories/subscriptions.py` (получение по
  user_id, `get_subscriptions_expiring` для уведомлений), `statistics.py`,
  `broadcasts.py` (аудитории по `expires_at`), `admin.py`,
  `tasks/background.py` (цикл уведомлений), `scripts/manage_db.py`.

### 3.2 Платежи и спутниковые таблицы

#### `payments` (18 строк)
- **Назначение**: центральный журнал платежей всех методов (yookassa legacy/TG,
  Telegram Stars, cryptobot, heleket). Жизненный цикл:
  `pending → succeeded | failed` (+ поля активации).
- **Ключевые поля**: `payment_id` (UNIQUE, внешний ID провайдера/`free-*`),
  `user_id → users CASCADE`, `amount`, `days`, `action_type`
  (`do-pay`/`do-renew`), `status`, `branch_id`, `tariff_id → branch_tariffs.id`
  (без FK-декларации), `devices`, `data_gb`, `cost`, промо-блок
  (`promo_code`, `promo_discount`, `promo_bonus_days`, `promo_claim_id`,
  `promo_claim_ids`, `promo_percent_values`), `telegram_chat_id/message_id`
  (сообщение с ссылкой на оплату), `payment_method`, `funds_recipient`
  (`central`/`branch`), `currency` (только в живой БД), `activation_expiry`,
  `activation_started_at`, `activation_owner` (idempotent-активация:
  `claim_payment_activation`, `fail_stale_pending_payment`).
- **Пишет**:
  - `manager.py` — `add_payment` (INSERT :807), `add_payment_promo_fields`
    (UPDATE :703-707), `set_payment_message` (UPDATE :709-712),
    `delete_branch` (DELETE :374);
  - `database/repositories/payments.py` — переходы статуса/активации
    (:48 `close_heleket_unpaid`-семейство, :270/:284/:291/:297/:302/:305 —
    `mark_payment_succeeded`, `claim_payment_activation`, сброс stale и т.п.);
  - косвенно `services/payment_webhook.py`, `handlers/*` через фасад `db.*`.
- **Читает**: 48 ссылок — `manager.py` (получение, суммы, `get_payment_promo_info`),
  `repositories/admin.py` (отчёты по выручке), `broadcasts.py`
  (аудитории `trial_lapsed`/`active_purchased`), `settings.py` (запрет смены
  cryptobot-ключей при pending), `statistics.py`, `payments.py` (идемпотентность),
  `scripts/cryptopay_*`, `scripts/manage_db.py`.

#### `heleket_invoices` (2 строки)
- **Назначение**: маппинг платежа ↔ инвойс Heleket (idempotent-подтверждение).
- **Ключевые поля**: `payment_id PK → payments`, `account_fingerprint`,
  `invoice_id`, `confirmed_at`; `UNIQUE(account_fingerprint, invoice_id)`.
- **Пишет/читает**: только `database/repositories/payments.py`
  (регистрация :13, подтверждение :29, закрытие неоплаченного :39 + проверки).

#### `cryptopay_invoices` (8), `cryptopay_creation_attempts` (4), `cryptopay_creation_responses` (4)
- **Назначение**: триада криптоплатежей Cryptobot: инвойс на платёж,
  «посылок» создания инвойса (аудит повторных попыток) и сохранённый ответ
  провайдера (`invoice_id`) — защита от двойного создания.
- **Ключевые поля**: `payment_id PK → payments`, `invoice_id`,
  `account_fingerprint`, `network` CHECK (`testnet`/`mainnet`), `confirmed_at`;
  `UNIQUE(account_fingerprint, network, invoice_id)`.
- **Пишет/читает**: только `database/repositories/payments.py`
  (attempts :96/:140, responses :157, invoices :216/:231/:250).

#### `cryptopay_reconciliation_evidence` (0 строк)
- **Назначение**: append-only аудит разбора расхождений криптоинвойсов
  (кто, при каком кейсе и с каким исходом).
- **Ключевые поля**: `payment_id → payments`, `actor`, `case_reference`, `network`
  CHECK (`testnet`/`mainnet`/`unknown`), `outcome` CHECK
  (`not_found`/`unresolved`/`duplicate`/`paid`/`expired`), `evidence_digest`.
- **Пишет**: `payments.py:66` (`record_cryptopay_reconciliation_evidence`), :258.
  **Читает**: не читается кодом (только ручной аудит).

#### `telegram_payment_confirmations` (3 строки)
- **Назначение**: дедепликация подтверждений Telegram Stars
  (`telegram_charge_id` UNIQUE + `provider_charge_id`).
- **Пишет**: `payments.py:189` (`INSERT OR IGNORE`). **Читает**: `payments.py`
  (проверка «уже подтверждено?» перед обработкой webhook).

#### `stars_invoice_quotes` (1 строка)
- **Назначение**: сохранённая котировка звёзд (stars → RUB) на платёж,
  чтобы при подтверждении Stars использовался курс момента создания.
- **Ключевые поля**: `payment_id PK → payments`, `stars` CHECK >0, `rub_per_star`.
- **Пишет**: `payments.py:201` (`save_stars_quote`). **Читает**: `payments.py`.

#### `promo_codes` (5 строк) / `promo_claims` (1 строка)
- **Назначение**: промокоды ветки (скидка `percent`/`fixed`, лимиты
  `max_uses`/`max_uses_per_user`, срок) и чейки пользователей
  (один клейм = одно применение).
- **Пишет** (`manager.py`): создание :638, обновление/активность :650/:656,
  клейм `INSERT OR IGNORE` :667, пометка использованным :689, инкремент
  `used_count` :692, удаление ветки :377-379.
- **Читает**: `repositories/promotions.py` (валидация/выбор кода), `manager.py`
  (`get_payment_promo_info`, `list_promo_codes`), `admin.py`.

### 3.3 Многофилиальность (ветки)

#### `branches` (1 строка: `id=1, slug='legacy'`)
- **Назначение**: филиал/бот. Живая БД — одна тестовая ветка
  (`name='@testtesttest1232123_bot'`, `remnawave_tag='main'`).
- **Ключевые поля**: `slug` (UNIQUE), `bot_username`/`bot_token`/`bot_link`,
  `remnawave_tag` (тег панели), `shop_id`/`shop_key` (Remnawave shop),
  `external_squad_uuid`, `support_username`, `is_active`
  (ветка 1 не отключается: `toggle_branch` — `AND id != 1`).
- **Пишет**: `manager.py` — `add_branch` (INSERT :399, плюс сид админа и
  настроек :406-419), обновления slug/name/tokens :273-335, `delete_branch`
  (DELETE :382, ветка 1 защищена); `repositories/branches.py:17-19` —
  `toggle_branch`.
- **Читает**: `branches.py` (`get_branch_by_bot_token` — аутентификация webhook
  по токену), `manager.py`, `admin.py`, `statistics.py`, админ-роутеры.

#### `branch_admins` (2 строки: `legacy`, `admin`)
- **Назначение**: админ-учётки панели per-ветка (пароль — sha256-хэш, 97 симв.).
- **Ключевые поля**: `username` (UNIQUE глобально!), `password_hash`, `is_active`,
  `branch_id → branches CASCADE` (в живой БД).
- **Пишет**: `manager.py:406` (первый админ при `add_branch`), `delete_branch`
  :381; `repositories/branch_admin.py` — создание/смена пароля/активность
  (:79/:82/:84/:106/:116/:122); сид `schema.py:107`.
- **Читает**: `branch_admin.py` (логин), `admin/dependencies.py`
  (`require_admin`, `current_branch_id`).

#### `branch_settings` (270 строк, все — ветка 1)
- **Назначение**: **главная хранилище конфигурации ветки, включая весь дизайн
  бота** (см. 3.9). K/V: `PRIMARY KEY(branch_id, key)`.
- **Ключевые ключи** (270 уникальных, сгруппировано): дизайн/тексты и кнопки
  (`welcome_text*`, `account_*`, `trial_*`, `payment_activated_*`, `*_button*`,
  `*_layout`, `telegram_media_<hash>` — 7 медиа), платёжные методы
  (`payment_cryptobot_*`, `payment_heleket_*`, `payment_yookassa_*`,
  `payment_telegram_stars_*` — токены, сети, recipients), цены
  (`price_{30,90,365}`, `cost_*`, `retail_*`, `round_*`, `tax_percent`,
  `yookassa_fee_percent`), рефералка (`referral_enabled`,
  `referral_{owner,invited}_{connect,purchase}_days`, ...), триал
  (`trial_days/devices/data_gb`), подписка (`subscription_data_gb*`,
  `subscription_open_mode`), распродажи (`sale_*`), прочее
  (`support_username`, `remnawave_tag`, `bot_link`, `maintenance_mode`-подобное).
- **Пишет**: `repositories/settings.py` — `set_branch_setting` (upsert :123),
  `save_branch_pricing_settings` :47, `save_referral_settings_preserving_legacy`
  :26/:38 (транзакция `BEGIN IMMEDIATE`, отклонение увеличенных наград),
  `save_cryptobot_credentials` :107/:115 (запрет при pending-платежах);
  `manager.py` — сиды :335/:409/:414/:417/:419, `delete_branch` :380;
  `schema.py:109/:114` (сиды при старте).
- **Читает**: `settings.py` (`get_branch_setting`), `payments.py` (креденшелы
  методов), `repositories/admin.py` + `admin/routers/design.py` (все дизайн-ключи),
  `statistics.py` (цены/скидки), `users.py` (`subscription_domain`),
  `sync_bonus_intents.py`, `scripts/cryptopay_mainnet_preflight.py`,
  `scripts/heleket_preflight.py`.

#### `branch_tariffs` (9 451 строк — см. аномалию 7.1)
- **Назначение**: каталог тарифов ветки (дни → цена/лимиты).
- **Ключевые поля**: `days`, `price`, `cost`, `devices`, `data_gb`, `is_active`.
- **Пишет**: `manager.py` — `create_branch_tariff` :604,
  `update_branch_tariff` :611, `delete_branch_tariff` :623; **сид `schema.py:110`
  при каждом старте** (источник дублей).
- **Читает**: `branches.py:31` (`list_branch_tariffs` — админ-список и
  калькулятор покупки), `:34` (`get_branch_tariff` — выбор по дням),
  `manager.py:593/:598`.

#### `branch_sales` (1 строка: распродажа active/purchased)
- **Назначение**: временные распродажи ветки (скидка % на даты/дни, фильтр по
  статусу подписки/покупки — `subscription_status`, `purchase_status`).
- **Пишет**: `manager.py:520/:535` (создание/обновление), `branches.py:39/:46`
  (создание/удаление). **Читает**: `branches.py` (актуальная распродажа),
  калькулятор покупки.

#### `app_settings` (11 строк)
- **Назначение**: **глобальные** (не per-ветка) настройки:
  `maintenance_mode`, `trial_days`, `purchase_daily_rate`,
  `purchase_extra_device_percent`, `purchase_term_discount_percent`,
  `discount_branch_share_percent` (доля клиентской скидки на филиале, %),
  `support_username`, `tariff_{30,90,365}` (JSON),
  `notification_check_interval_minutes`, `calculator_button_defaults_v1`.
- **Пишет**: `manager.py:508` (`set_setting`). **Читает**: `manager.py`
  (`get_setting`) при старте и в handlers.

### 3.4 Реферальная программа

#### `referrals` (0 строк)
- **Назначение**: пары «пригласивший → приглашённый» + флаги начисления.
- **Ключевые поля**: `referrer_id`/`referred_id → users CASCADE`
  (`UNIQUE(referrer_id, referred_id)`), `vpn_connected` (приглашённый подключился),
  `bonus_given` (бонус выдан), `created_at`.
- **Пишет**: `manager.py:748` (INSERT в `add_user` при регистрации по коду),
  `delete_branch` :376; `repositories/referrals.py` — `mark_referral_connected`
  :30, `mark_referral_bonus_given` :53, connect- intents :65/:103;
  `sync_bonus_intents.py:127/:159` (экспериментальная синхронизация).
- **Читает**: `referrals.py` (статусы/лимиты), `statistics.py`
  (воронка), `sync_bonus_intents.py`, `referral_reconciliation.py`
  (root-скрипт сверки).

#### `referral_connect_intents` (0) / `referral_connect_enabled_details` (0)
- **Назначение**: durable-статусы «отключить/на-ревью» connect-бонуса
  (`outcome` CHECK `disabled`/`needs_review`) и снапшот дней бонуса в момент
  включения фичи (защита от изменения настроек задним числом).
- **Пишет**: `repositories/referrals.py:26/:51` (intents), `:28` (details).
- **Читает**: `referral_reconciliation.py`.

### 3.5 Уведомления и рассылки

#### `notification_rules` (3 строки)
- **Назначение**: правила напоминаний ветки: `condition`
  (`any`/`purchased`/`never_purchased`), `offset_days` относительно
  `expires_at`, `timing_mode` (`calendar`), текст + кнопка + медиа.
  Живые правила: (any, cal, 0), (never_purchased, cal, 1), (purchased, cal, 263).
- **Пишет**: `manager.py:1088/:1092` (сохранение/обновление из админки),
  `notifications.py:11` (удаление). **Читает**: `notifications.py`,
  `tasks/background.py:100` (цикл уведомлений), админ-панель.

#### `notification_deliveries` (2 строки)
- **Назначение**: «уже присланное» — idempotent-клейм доставки:
  `PK(rule_id, user_id, subscription_updated_at)`.
- **Пишет**: `notifications.py:15` — `claim_notification`
  (`INSERT OR IGNORE`, rowcount>0 = won), `:23` — `release_notification_claim`
  (DELETE после сбоя отправки). **Читает**: напрямую не читается (только клейм).

#### `broadcast_history` (8 строк: 6 completed_with_errors, 2 failed)
- **Назначение**: журнал ручных рассылков: `request_id` UNIQUE (идемпотентность
  рестарта), `audience` (`all`/`trial_lapsed`/`active_purchased`), статус
  `sending → completed*`/`failed`, счётчики `recipient/sent/failed_count`,
  `error_summary`.
- **Пишет**: `broadcasts.py:38` (создание), `:51` (финализация).
  **Читает**: `broadcasts.py` (список в админке).

### 3.6 Выплаты партнёрам (payouts)

#### `payouts` (1 строка: 100.0, 2026-10-30, paid, created_by='central')
- **Назначение**: выплаты владельцам веток за объём. `status`
  (`paid`/`cancelled`), `cancelled_at/by` при отмене.
- **Пишет**: `manager.py:900` (`create_payout`), `repositories/admin.py:18/:62`
  (`create_payout_idempotent`, отмена). **Читает**: `manager.py`
  (`payout_balance_all_time/period/balance`, `list_payouts`), `admin.py`.

#### `payout_requests` (0 строк)
- **Назначение**: идемпотентный ключ запроса выплаты
  (`request_key PK`) → готовый `payout_id UNIQUE → payouts.id`.
  Двухфазная фиксация «запрос → выплата» без дублей при ретраях.
- **Пишет/читает**: `repositories/admin.py:19`.

### 3.7 Телеметрия

#### `observability_events` (202 531 строка)
- **Назначение**: единый журнал событий/трейсов приложения (аналог OpenTelemetry
  в SQLite). `event_type`: `span` (149 222), `error` (38 949), `request`
  (7 108), `payment_outcome` (3 636), `telegram` (1 784), `payment_stage`
  (1 724), `update` (108). Окно данных: 2026-11-18 → 2026-11-25.
- **Ключевые поля**: `correlation_id` (обязательный), `trace_id/span_id/
  parent_span_id/operation/stage` (tracing; заполнено ~202 265 строк),
  `component/route/method/status/result`, `error_fingerprint/error_type`,
  `branch_id` (NULL в 199 121 строках), `role`, `metadata` (JSON).
- **Пишет**: `observability.py:146` (батч-INSERT), `:118` — retention
  `DELETE` старше 30 дней (LIMIT 1000/запуск). **Читает**: `observability.py`
  (админ-запросы/метрики), админ-панель.
- **Индексы** (6): по времени (×2), типу, ошибкам, трейсу, операции — см. дамп.

### 3.8 Имена пользователей (только в живой БД)

#### `user_rename_locks` (0 строк) + 4 триггера
- **Назначение**: зарезервированные имена Remnawave + глобальная (меж-веточная)
  уникальность `marzban_username` без учёта регистра.
- **Механика** (DDL в дампе): `BEFORE INSERT/UPDATE OF marzban_username` —
  `RAISE(ABORT, 'username_conflict')` при совпадении с любым другим user
  (`users_global_name_*`) и `RAISE(ABORT, 'username_reserved')` при совпадении
  с `user_rename_locks` (`users_reserved_name_*`).
- **Пишет**: в коде репозитория **нет** ни одного записи в `user_rename_locks`
  и создания триггеров — см. раздел 6. **Читает**: только триггеры.

### 3.9 Чего в базе НЕТ: `devices` и `designs`

- **Устройств нет как таблицы** — устройства и их трафик живут в панели
  **Remnawave** (внешний источник истины). В базе — только кэш-колонки:
  `users.remnawave_id/short_uuid/last_node_uuid/first_connected_at/
  last_traffic_reset_at/sub_revoked_at` (пишет `manager.py:1013-1033` из
  remnawave-интеграций, `scripts/sync_users.py`) и
  `subscriptions.used_traffic_bytes/lifetime_used_traffic_bytes`
  (`set_subscription_traffic`, `manager.py:1036-1043`).
- **Таблицы `designs` нет** — дизайн бота хранится целиком в
  `branch_settings` (тексты, кнопки, цвета, emoji_id, медиа, layout'ы;
  см. ключи в 3.3): `admin/routers/design.py` (legacy-редактор) и
  `admin/routers/react_admin/design.py` читает/пишет `set_branch_setting`/
  `get_branch_setting` из `database/manager.py` (фасад `SettingsRepository`),
  стартовые значения — `DEFAULT_BRANCH_BRANDING`, слоты медиа —
  `DESIGN_MEDIA_SLOTS`, `DESIGN_INLINE_BUTTONS`, `DESIGN_REPLY_BUTTONS`
  (импорты `admin/routers/design.py:15-20`).

---

## 4. Связи (foreign keys)

Итого 23 FK (живая БД; `PRAGMA foreign_key_check` — 0 нарушений).
Подключение открывается с `PRAGMA foreign_keys=ON`
(`database/connection.py`), поэтому CASCADE реально работает.

```
branches ──< branch_admins            (ON DELETE CASCADE, только в живой БД)
       ├──< branch_settings            (CASCADE)
       ├──< branch_tariffs             (CASCADE)
       ├──< branch_sales               (CASCADE)
       ├──< notification_rules ──< notification_deliveries >── users
       ├──< broadcast_history          (CASCADE)
       └──< payouts
users    ──< payments ──< heleket_invoices / cryptopay_invoices /
                          stars_invoice_quotes / cryptopay_reconciliation_evidence
                          (все NO ACTION; cryptopay_creation_attempts →
                          cryptopay_creation_responses — по payment_id)
       ├──< subscriptions              (CASCADE)
       ├──< promo_claims >── promo_codes (обе CASCADE)
       ├──< referrals (×2: referrer, referred) (CASCADE)
       └──< users (self, referred_by)  (NO ACTION)
payouts  ──< payout_requests (NO ACTION, UNIQUE)
```

- **Каскадное удаление пользователя** (`payments`, `subscriptions`,
  `promo_claims`, `referrals`, `notification_deliveries`) работает через FK
  в живой БД; в `delete_branch` (`manager.py:365-385`) при этом сделана
  **ручная** поуровневая уборка (BEGIN … DELETE payments → subscriptions →
  referrals → promo_claims → users → promo_codes → branch_settings →
  branch_admins → branches) — она же является фактическим каскадом для
  установок, где FK отсутствуют (свежие инсталлы из `schema.py`, раздел 6).
- **Спутниковые таблицы платежей** имеют FK на `payments` c `NO ACTION` и
  без `UNIQUE`-гарантий удаления: строки платежей в коде никогда не
  удаляются (кроме `delete_branch`), поэтому сирот не возникает.
- `branch_tariffs.id → payments.tariff_id` — связь по смыслу,
  **без** FK-декларации (и в живой БД, и в репо).

---

## 5. Доменные значения (read-only сэмплинг, 2026-12-02)

- **payments** (18 строк, 2026-11-21 → 2026-11-27):
  - `status`: `succeeded` 13, `failed` 5 (pending в момент снимка — 0);
  - `action_type`: `do-renew` 16, `do-pay` 2;
  - `payment_method / funds_recipient / currency`: cryptobot/central/RUB — 11,
    heleket — 2, yookassa_legacy — 2, yookassa_tg — 2,
    telegram_stars/branch — 1; валюта во всех строках `RUB`;
  - `tariff_id`: 1 (17 строк), 27 (1 — 14-дневный триал-тариф);
  - промо: 17 без кода, 1 с кодом.
- **users** (3, все ветка 1, все с активированным триалом; 2 из 3 имеют
  `remnawave_id`; окно 2026-10-25 → 2026-11-27).
- **subscriptions** (3): сроки 2026-10-27 → 2028-01-28, `reminder_sent=0`,
  трафик-счётчики 0 (синхронизация трафика ещё не прогонялась).
- **branches**: одна ветка `id=1, slug='legacy', name='@testtesttest1232123_bot'`,
  `remnawave_tag='main'`, есть `shop_id`, `bot_username`, `external_squad_uuid`.
- **branch_admins**: `legacy` и `admin` (ветка 1, активны).
- **app_settings** (11): `maintenance_mode=0`, `trial_days=3`,
  `purchase_daily_rate=3.51`, `purchase_extra_device_percent=25.0`,
  `purchase_term_discount_percent=0.172`, `support_username=@countgrey`,
  `tariff_30/90/365` (JSON), `notification_check_interval_minutes=1`,
  `calculator_button_defaults_v1=1`.
- **branch_settings**: 270 уникальных ключей, все ветка 1 (перечень — раздел 3.3).
- **branch_tariffs**: 14 дн. — 1 стр. (0.0, id 27), 30/90/365 — по 3 150
  идентичных строк (200/550/1200 ₽, 3 устр., 200 ГБ) — аномалия 7.1.
- **notification_rules**: 3 (см. 3.5); **broadcast_history**: 8
  (all: 6 completed_with_errors, 2 failed); **payouts**: 1 (paid);
  **promo_codes**: 5 (WELCOME20 20%×3, FREE200 −200×1, TEST 10%, 189 −189,
  FIVE 5%); **telegram_payment_confirmations**: 3 (2026-11-24 → 25);
  **stars_invoice_quotes**: 1 (1 star, rate 1 RUB/star);
  **cryptopay**: 8 инвойсов (5 testnet подтверждены, 2 mainnet подтверждены,
  1 mainnet нет), 4 попытки создания (3 mainnet, 1 testnet).
- **observability_events**: event_type-распределение — раздел 3.7;
  `branch_id`: NULL — 199 121, ветка 1 — 2 771, а также **сиротские**
  branch_id 2 (303), 4 (4), 7 (328), 1001 (4) — веток в `branches` нет (7.2).

---

## 6. Дрейф живой БД и DDL в репозитории

`schema.py` — источник DDL для **свежих** установок, но живая БД была
накоплена историей версий, которых нет в текущем репо (подтверждено
`git log -S`: объекты ниже не встречаются ни в одном `.py`, ни в истории).

| Объект | Живая БД | Репозиторий (`schema.py`) | Комментарий |
|---|---|---|---|
| Триггеры `users_global_name_insert/update`, `users_reserved_name_insert/update` | ✅ (4 шт.) | ❌ | Глобальная уникальность + резерв имён `marzban_username` (NO CASE) |
| Таблица `user_rename_locks` | ✅ (0 строк) | ❌ | Резерв имён; в коде репо записей в неё нет |
| Индексы `idx_payments_created_at`, `idx_payments_status`, `idx_payments_user_id` | ✅ (3 шт.) | ❌ | Только 6 `idx_observability_*` |
| Колонка `payments.currency TEXT NOT NULL DEFAULT 'RUB'` | ✅ | ❌ (ни в DDL, ни в ALTER) | |
| `payments.cost` | `REAL NOT NULL DEFAULT 0` | `REAL` (NULL, без default) | Таблица пересобрана |
| FK c `ON DELETE CASCADE`: `branch_admins`, `branch_settings`, `branch_tariffs`, `branch_sales`, `broadcast_history`, `notification_rules`, `notification_deliveries` (×2), `payments`, `payouts`, `promo_claims` (×2), `referrals` (×2), `subscriptions`, `users` (self) — 16 шт. | ✅ | ❌ | В репо FK только у 7 таблиц: спутники платежей (5) + `payout_requests` (+ inline `REFERENCES` в их DDL) |
| DDL `users`/`payments`/`subscriptions`/`referrals` в формате пересборки (pretty-print, `"users"` в кавычках) | ✅ | однострочный `CREATE TABLE IF NOT EXISTS` | Признак table-rebuild-миграции старой версией кода |
| Сид ветки: slug `main`, name «Главный филиал» | `slug='legacy'`, `name='@testtesttest1232123_bot'` | `main`/«Главный филиал» | Живая ветка переименована (или старый сид) |
| `sync_bonus_intents`, `sync_zero_awards`, `rotation_reservations` | ❌ (нет) | ✅ DDL в константах (:116-135) | Создаются по требованию, фича не включалась |
| `trace_correlations` | ❌ | только в тестах (fixture) | |

**Практический вывод**: свежая установка из текущего кода будет **слабее**
живой БД по ограничениям (нет CASCADE-удаления пользователя, нет глобальной
уникальности имён, нет `currency`). Поведенческие различия:
- удаление пользователя на свежей БД не каскадно унесёт payments/subscriptions
  (только ручная уборка `delete_branch`);
- имена Remnawave могут дублироваться между ветками;
- миграция на Postgres (`docs/sqlite-to-postgres-inventory.md`) должна
  опираться на **этот** живой дамп, а не на `schema.py`.

---

## 7. Аномалии и данные

1. **`branch_tariffs` растёт на 3 строки при каждом старте приложения**
   (9 451 строка = 3 150 идентичных троек 30/90/365 + 1 триал-тариф id 27).
   Причина: сид `schema.py:108-111` — `INSERT OR IGNORE` без уникального
   ограничения `(branch_id, days)`; `initialize_schema` вызывается при каждом
   импорте `database.manager`. Влияние: `list_branch_tariffs`
   (`branches.py:31`, `manager.py:593`) возвращает 3 150 одинаковых тарифов
   в админ-списке/калькуляторе; неограниченный рост таблицы. Покупка не
   ломается (`get_branch_tariff` берёт `fetchone`).
2. **Сиротские `branch_id` в `observability_events`**: 2, 4, 7, 1001
   (639 строк) — таких веток в `branches` нет (ветки удалялись; у
   `observability_events` нет FK, так что события пережили удаление ветки).
3. **`user_rename_locks` пуста, триггеры стоят** — механизм резервирования
   имён установлен, но не используется кодом репо (наследие старой версии).
4. **`broadcast_history`**: ни одной успешной рассылки (6 completed_with_errors,
   2 failed) — тестовый контур.
5. Платёжный хвост: все 18 платежей за неделю 2026-11-21 → 27; pending
   в момент снимка нет; `activation_*`-поля используются для идемпотентной
   активации (`claim_payment_activation` со stale-таймаутом 120 с).
6. БД — **тестовая песочница**: одна ветка с именем `@testtesttest1232123_bot`,
   3 пользователя, payout «100 ₽ от central».

---

## 8. Доказательство: файл БД не изменялся

Метод: `sqlite3.connect("file:/home/countgrey/vpn-tgbot/bot_data.db?mode=ro",
uri=True)` — режим, в котором любые записи дают `SQLITE_READONLY`;
WAL-checkpoint/VACUUM не выполнялись, приложение не запускалось.

| Проверка | До (старт смены) | После (все RO-операции) |
|---|---|---|
| размер, байт | 94 785 536 | 94 785 536 |
| mtime | 2026-12-02 00:05:52.595520238 +0000 | 2026-12-02 00:05:52.595520238 +0000 |
| ctime | 2026-12-02 00:05:52.595520238 +0000 | 2026-12-02 00:05:52.595520238 +0000 |
| inode | 1157685 | 1157685 |
| `-wal`/`-shm` файлы | отсутствуют | отсутствуют |

Снимки делались до первого запроса и после каждого последующего блока
read-only-операций (инвентаризация DDL, row-count, сэмплинг доменных
значений) — значение не менялось ни разу.

---

## 9. Источники

- Дамп: `docs/schema-dump.sql` (DDL 41 объекта, `PRAGMA table_info`/
  `foreign_key_list`, row-count, сгенерирован read-only).
- Код: `database/schema.py` (DDL + миграции + сиды), `database/connection.py`,
  `database/manager.py` (1211 строк, фасад + legacy-SQL),
  `database/repositories/{users, payments, subscriptions, branches,
  notifications, referrals, settings, statistics, broadcasts, promotions,
  admin, branch_admin, sync_bonus_intents}.py`, `observability.py`,
  `admin/routers/{design, webhooks}.py`, `admin/routers/react_admin/design.py`,
  `tasks/background.py`, `services/payment_webhook.py`, `scripts/sync_users.py`,
  `config/settings.py` (`TARIFF_CONFIG`).
- Предшественник: `docs/sqlite-to-postgres-inventory.md` (задача 047,
  только статический анализ — заменён этим живым дампом).
