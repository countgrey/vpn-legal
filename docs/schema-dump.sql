-- ===========================================================================
-- ДАМП СХЕМЫ SQLite bot_data.db (vpn-tgbot)
--
-- Сгенерировано: 2026-12-02 (смена 055)
-- Метод: строго read-only. Python sqlite3: connect("file:/home/countgrey/vpn-tgbot/bot_data.db?mode=ro", uri=True).
--       Никаких WAL-checkpoint'ов, VACUUM или записей в файл.
-- Файл до/после: size=94785536, mtime=2026-12-02 00:05:52.595520238 +0000, inode=1157685 (не изменился).
--
-- Состав: 28 таблиц, 9 индексов, 4 триггера, 0 представлений.
-- Схема установлена приложением: database/schema.py::initialize_schema (вызывается из
-- database/manager.py::init_db) + аддитивные ALTER-миграции + сиды.
-- ВНИМАНИЕ: живая БД содержит объекты, которых НЕТ в DDL репозитория
-- (триггеры users_global_name_*, users_reserved_name_*, таблица user_rename_locks,
-- индексы idx_payments_*, часть FK, колонка payments.currency) — см.
-- docs/database-schema.md, раздел «Дрейф живой БД и DDL в репозитории».
-- ===========================================================================

-- ===== DB info =====
-- PRAGMA schema_version: 102
-- PRAGMA file_format_version: (пустой ответ в read-only режиме; типовой формат 3.x, page_size=4096)
-- PRAGMA page_size: 4096
-- PRAGMA page_count: 23141
-- PRAGMA freelist_count: 0
-- PRAGMA journal_mode: delete
-- foreign_key_check violations: 0

-- ===== Object inventory (sqlite_master) =====
-- totals: index=9, table=28, trigger=4

-- ---- object: table app_settings
CREATE TABLE app_settings (
                key TEXT PRIMARY KEY,
                value TEXT NOT NULL,
                updated_at TEXT NOT NULL
            );

-- ---- object: table branch_admins
CREATE TABLE branch_admins (
            id INTEGER PRIMARY KEY AUTOINCREMENT, branch_id INTEGER NOT NULL,
            username TEXT UNIQUE NOT NULL, password_hash TEXT NOT NULL,
            is_active INTEGER NOT NULL DEFAULT 1,
            FOREIGN KEY(branch_id) REFERENCES branches(id) ON DELETE CASCADE);

-- ---- object: table branch_sales
CREATE TABLE branch_sales (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            branch_id INTEGER NOT NULL,
            name TEXT NOT NULL,
            discount_percent REAL NOT NULL,
            start_date TEXT NOT NULL,
            end_date TEXT NOT NULL,
            sale_days TEXT NOT NULL DEFAULT '',
            created_from TEXT,
            created_to TEXT,
            subscription_status TEXT NOT NULL DEFAULT 'any',
            purchase_status TEXT NOT NULL DEFAULT 'any',
            is_active INTEGER NOT NULL DEFAULT 1,
            created_at TEXT NOT NULL,
            FOREIGN KEY(branch_id) REFERENCES branches(id) ON DELETE CASCADE);

-- ---- object: table branch_settings
CREATE TABLE branch_settings (
            branch_id INTEGER NOT NULL, key TEXT NOT NULL, value TEXT NOT NULL,
            PRIMARY KEY(branch_id, key), FOREIGN KEY(branch_id) REFERENCES branches(id) ON DELETE CASCADE);

-- ---- object: table branch_tariffs
CREATE TABLE branch_tariffs (
                id INTEGER PRIMARY KEY AUTOINCREMENT, branch_id INTEGER NOT NULL,
                days INTEGER NOT NULL, price REAL NOT NULL, cost REAL NOT NULL DEFAULT 0,
                devices INTEGER NOT NULL, data_gb INTEGER NOT NULL, is_active INTEGER NOT NULL DEFAULT 1,
                FOREIGN KEY(branch_id) REFERENCES branches(id) ON DELETE CASCADE);

-- ---- object: table branches
CREATE TABLE branches (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            slug TEXT UNIQUE NOT NULL, name TEXT NOT NULL,
            bot_username TEXT, bot_token TEXT, bot_link TEXT,
            remnawave_tag TEXT, shop_id TEXT, shop_key TEXT,
            support_username TEXT, is_active INTEGER NOT NULL DEFAULT 1,
            created_at TEXT NOT NULL, external_squad_uuid TEXT);

-- ---- object: table broadcast_history
CREATE TABLE broadcast_history (
            id INTEGER PRIMARY KEY AUTOINCREMENT, request_id TEXT NOT NULL UNIQUE,
            branch_id INTEGER NOT NULL, audience TEXT NOT NULL, message TEXT NOT NULL,
            media_type TEXT NOT NULL DEFAULT '', media TEXT NOT NULL DEFAULT '',
            status TEXT NOT NULL DEFAULT 'sending', recipient_count INTEGER NOT NULL DEFAULT 0,
            sent_count INTEGER NOT NULL DEFAULT 0, failed_count INTEGER NOT NULL DEFAULT 0,
            error_summary TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL, completed_at TEXT,
            FOREIGN KEY(branch_id) REFERENCES branches(id) ON DELETE CASCADE);

-- ---- object: table cryptopay_creation_attempts
CREATE TABLE cryptopay_creation_attempts (payment_id TEXT PRIMARY KEY REFERENCES payments(payment_id), account_fingerprint TEXT NOT NULL, network TEXT NOT NULL CHECK(network IN ('testnet','mainnet')), started_at TEXT NOT NULL);

-- ---- object: table cryptopay_creation_responses
CREATE TABLE cryptopay_creation_responses (payment_id TEXT PRIMARY KEY REFERENCES cryptopay_creation_attempts(payment_id), invoice_id INTEGER NOT NULL);

-- ---- object: table cryptopay_invoices
CREATE TABLE cryptopay_invoices (payment_id TEXT PRIMARY KEY REFERENCES payments(payment_id), invoice_id INTEGER NOT NULL, account_fingerprint TEXT NOT NULL, network TEXT NOT NULL CHECK(network IN ('testnet','mainnet')), confirmed_at TEXT, UNIQUE(account_fingerprint,network,invoice_id));

-- ---- object: table cryptopay_reconciliation_evidence
CREATE TABLE cryptopay_reconciliation_evidence (id INTEGER PRIMARY KEY, payment_id TEXT NOT NULL REFERENCES payments(payment_id), created_at TEXT NOT NULL, actor TEXT NOT NULL, case_reference TEXT NOT NULL, network TEXT NOT NULL CHECK(network IN ('testnet','mainnet','unknown')), outcome TEXT NOT NULL CHECK(outcome IN ('not_found','unresolved','duplicate','paid','expired')), evidence_digest TEXT NOT NULL);

-- ---- object: table heleket_invoices
CREATE TABLE heleket_invoices (payment_id TEXT PRIMARY KEY REFERENCES payments(payment_id), account_fingerprint TEXT NOT NULL, invoice_id TEXT, confirmed_at TEXT, UNIQUE(account_fingerprint,invoice_id));

-- ---- object: table notification_deliveries
CREATE TABLE notification_deliveries (
            rule_id INTEGER NOT NULL, user_id INTEGER NOT NULL, subscription_updated_at TEXT NOT NULL,
            sent_at TEXT NOT NULL, PRIMARY KEY(rule_id, user_id, subscription_updated_at),
            FOREIGN KEY(rule_id) REFERENCES notification_rules(id) ON DELETE CASCADE,
            FOREIGN KEY(user_id) REFERENCES users(id) ON DELETE CASCADE);

-- ---- object: table notification_rules
CREATE TABLE notification_rules (
            id INTEGER PRIMARY KEY AUTOINCREMENT, branch_id INTEGER NOT NULL,
            name TEXT NOT NULL, offset_days INTEGER NOT NULL DEFAULT 0,
            condition TEXT NOT NULL DEFAULT 'any', message TEXT NOT NULL,
            is_active INTEGER NOT NULL DEFAULT 1, created_at TEXT NOT NULL, button_text TEXT NOT NULL DEFAULT '', button_color TEXT NOT NULL DEFAULT '', media_type TEXT NOT NULL DEFAULT '', media_file_id TEXT NOT NULL DEFAULT '', media_url TEXT NOT NULL DEFAULT '', timing_mode TEXT NOT NULL DEFAULT 'calendar',
            FOREIGN KEY(branch_id) REFERENCES branches(id) ON DELETE CASCADE);

-- ---- object: table observability_events
CREATE TABLE observability_events (id INTEGER PRIMARY KEY AUTOINCREMENT, event_type TEXT NOT NULL, occurred_at TEXT NOT NULL, duration_ms REAL, component TEXT NOT NULL DEFAULT '', route TEXT NOT NULL DEFAULT '', method TEXT NOT NULL DEFAULT '', status INTEGER, result TEXT NOT NULL DEFAULT '', correlation_id TEXT NOT NULL, error_fingerprint TEXT, error_type TEXT, branch_id INTEGER, role TEXT NOT NULL DEFAULT '', metadata TEXT NOT NULL DEFAULT '{}', trace_id TEXT, span_id TEXT, parent_span_id TEXT, operation TEXT NOT NULL DEFAULT '', stage TEXT NOT NULL DEFAULT '');

-- ---- object: table payments
CREATE TABLE payments (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                user_id INTEGER NOT NULL,
                payment_id TEXT UNIQUE NOT NULL,
                amount REAL NOT NULL,
                days INTEGER NOT NULL,
                action_type TEXT NOT NULL,
                status TEXT NOT NULL DEFAULT 'pending',
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP, promo_code TEXT, promo_discount REAL NOT NULL DEFAULT 0, promo_bonus_days INTEGER NOT NULL DEFAULT 0, promo_claim_id INTEGER, promo_claim_ids TEXT, telegram_chat_id INTEGER, telegram_message_id INTEGER, branch_id INTEGER NOT NULL DEFAULT 1, tariff_id INTEGER, devices INTEGER NOT NULL DEFAULT 1, data_gb INTEGER NOT NULL DEFAULT 100, cost REAL NOT NULL DEFAULT 0, activation_expiry TEXT, activation_started_at TEXT, activation_owner TEXT, currency TEXT NOT NULL DEFAULT 'RUB', promo_percent_values TEXT, payment_method TEXT NOT NULL DEFAULT 'yookassa_legacy', funds_recipient TEXT NOT NULL DEFAULT 'central',
                FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
            );

-- ---- object: table payout_requests
CREATE TABLE payout_requests (request_key TEXT PRIMARY KEY, branch_id INTEGER NOT NULL, amount REAL NOT NULL, payout_date TEXT NOT NULL, note TEXT NOT NULL, payout_id INTEGER NOT NULL UNIQUE REFERENCES payouts(id));

-- ---- object: table payouts
CREATE TABLE payouts (
            id INTEGER PRIMARY KEY AUTOINCREMENT, branch_id INTEGER NOT NULL,
            amount REAL NOT NULL, payout_date TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'paid',
            note TEXT NOT NULL DEFAULT '', created_by TEXT NOT NULL, created_at TEXT NOT NULL,
            cancelled_at TEXT, cancelled_by TEXT,
            FOREIGN KEY(branch_id) REFERENCES branches(id));

-- ---- object: table promo_claims
CREATE TABLE promo_claims (
                id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER NOT NULL, promo_id INTEGER NOT NULL,
                claimed_at TEXT NOT NULL, used_at TEXT,
                FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
                FOREIGN KEY (promo_id) REFERENCES promo_codes(id) ON DELETE CASCADE);

-- ---- object: table promo_codes
CREATE TABLE promo_codes (
                id INTEGER PRIMARY KEY AUTOINCREMENT, code TEXT UNIQUE NOT NULL,
                discount_type TEXT NOT NULL, discount_value REAL NOT NULL,
                max_uses INTEGER, used_count INTEGER NOT NULL DEFAULT 0,
                expires_at TEXT, is_active INTEGER NOT NULL DEFAULT 1, created_at TEXT NOT NULL, max_uses_per_user INTEGER, branch_id INTEGER NOT NULL DEFAULT 1);

-- ---- object: table referral_connect_enabled_details
CREATE TABLE referral_connect_enabled_details (referral_id INTEGER PRIMARY KEY, branch_id INTEGER NOT NULL, owner_days INTEGER NOT NULL, invited_days INTEGER NOT NULL);

-- ---- object: table referral_connect_intents
CREATE TABLE referral_connect_intents (referral_id INTEGER PRIMARY KEY, source TEXT NOT NULL, outcome TEXT NOT NULL CHECK(outcome IN ('disabled','needs_review')), created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP);

-- ---- object: table referrals
CREATE TABLE referrals (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                referrer_id INTEGER NOT NULL,
                referred_id INTEGER NOT NULL,
                vpn_connected BOOLEAN DEFAULT FALSE,
                bonus_given BOOLEAN DEFAULT FALSE,
                created_at TEXT NOT NULL,
                FOREIGN KEY (referrer_id) REFERENCES users(id) ON DELETE CASCADE,
                FOREIGN KEY (referred_id) REFERENCES users(id) ON DELETE CASCADE,
                UNIQUE(referrer_id, referred_id)
            );

-- ---- object: table stars_invoice_quotes
CREATE TABLE stars_invoice_quotes (payment_id TEXT PRIMARY KEY REFERENCES payments(payment_id), stars INTEGER NOT NULL CHECK(stars > 0), rub_per_star TEXT NOT NULL);

-- ---- object: table subscriptions
CREATE TABLE subscriptions (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                user_id INTEGER UNIQUE NOT NULL,
                expires_at TEXT NOT NULL,
                device_limit INTEGER NOT NULL,
                data_limit_gb INTEGER NOT NULL,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
                reminder_sent INTEGER DEFAULT 0, used_traffic_bytes INTEGER NOT NULL DEFAULT 0, lifetime_used_traffic_bytes INTEGER NOT NULL DEFAULT 0,
                FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
            );

-- ---- object: table telegram_payment_confirmations
CREATE TABLE telegram_payment_confirmations (payment_id TEXT PRIMARY KEY, telegram_charge_id TEXT NOT NULL UNIQUE, provider_charge_id TEXT NOT NULL, confirmed_at TEXT NOT NULL);

-- ---- object: table user_rename_locks
CREATE TABLE user_rename_locks (user_id INTEGER PRIMARY KEY, username TEXT COLLATE NOCASE UNIQUE NOT NULL);

-- ---- object: table users
CREATE TABLE "users" (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    telegram_id INTEGER NOT NULL,
                    marzban_username TEXT NOT NULL,
                    referral_code TEXT UNIQUE,
                    referred_by INTEGER,
                    created_at TEXT NOT NULL,
                    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
                    trial_activated INTEGER NOT NULL DEFAULT 0,
                    trial_connected INTEGER NOT NULL DEFAULT 0,
                    trial_activated_at TEXT,
                    trial_connected_at TEXT,
                    branch_id INTEGER NOT NULL DEFAULT 1, telegram_username TEXT, subscription_domain TEXT, last_seen_at TEXT, remnawave_id TEXT, short_uuid TEXT, last_node_uuid TEXT, first_connected_at TEXT, last_traffic_reset_at TEXT, sub_revoked_at TEXT,
                    FOREIGN KEY (referred_by) REFERENCES "users"(id),
                    UNIQUE(branch_id, telegram_id),
                    UNIQUE(branch_id, marzban_username)
                );

-- ---- object: index idx_observability_errors
CREATE INDEX idx_observability_errors ON observability_events(status, error_fingerprint);

-- ---- object: index idx_observability_operation
CREATE INDEX idx_observability_operation ON observability_events(operation, stage);

-- ---- object: index idx_observability_time
CREATE INDEX idx_observability_time ON observability_events(occurred_at);

-- ---- object: index idx_observability_time_id
CREATE INDEX idx_observability_time_id ON observability_events(occurred_at, id);

-- ---- object: index idx_observability_trace
CREATE INDEX idx_observability_trace ON observability_events(trace_id, parent_span_id);

-- ---- object: index idx_observability_type
CREATE INDEX idx_observability_type ON observability_events(event_type, component);

-- ---- object: index idx_payments_created_at
CREATE INDEX idx_payments_created_at ON payments(created_at);

-- ---- object: index idx_payments_status
CREATE INDEX idx_payments_status ON payments(status);

-- ---- object: index idx_payments_user_id
CREATE INDEX idx_payments_user_id ON payments(user_id);

-- ---- object: trigger users_global_name_insert
CREATE TRIGGER users_global_name_insert BEFORE INSERT ON users
        WHEN EXISTS (SELECT 1 FROM users WHERE marzban_username=NEW.marzban_username COLLATE NOCASE)
        BEGIN SELECT RAISE(ABORT, 'username_conflict'); END;

-- ---- object: trigger users_global_name_update
CREATE TRIGGER users_global_name_update BEFORE UPDATE OF marzban_username ON users
        WHEN EXISTS (SELECT 1 FROM users WHERE id<>NEW.id AND marzban_username=NEW.marzban_username COLLATE NOCASE)
        BEGIN SELECT RAISE(ABORT, 'username_conflict'); END;

-- ---- object: trigger users_reserved_name_insert
CREATE TRIGGER users_reserved_name_insert BEFORE INSERT ON users
        WHEN EXISTS (SELECT 1 FROM user_rename_locks WHERE username=NEW.marzban_username COLLATE NOCASE)
        BEGIN SELECT RAISE(ABORT, 'username_reserved'); END;

-- ---- object: trigger users_reserved_name_update
CREATE TRIGGER users_reserved_name_update BEFORE UPDATE OF marzban_username ON users
        WHEN EXISTS (SELECT 1 FROM user_rename_locks WHERE username=NEW.marzban_username COLLATE NOCASE AND user_id<>NEW.id)
        BEGIN SELECT RAISE(ABORT, 'username_reserved'); END;

-- ===== PRAGMA table_info per table =====
TABLE app_settings: key TEXT PK, value TEXT NOT NULL, updated_at TEXT NOT NULL
TABLE branch_admins: id INTEGER PK, branch_id INTEGER NOT NULL, username TEXT NOT NULL, password_hash TEXT NOT NULL, is_active INTEGER NOT NULL DEFAULT 1
TABLE branch_sales: id INTEGER PK, branch_id INTEGER NOT NULL, name TEXT NOT NULL, discount_percent REAL NOT NULL, start_date TEXT NOT NULL, end_date TEXT NOT NULL, sale_days TEXT NOT NULL DEFAULT '', created_from TEXT, created_to TEXT, subscription_status TEXT NOT NULL DEFAULT 'any', purchase_status TEXT NOT NULL DEFAULT 'any', is_active INTEGER NOT NULL DEFAULT 1, created_at TEXT NOT NULL
TABLE branch_settings: branch_id INTEGER NOT NULL PK, key TEXT NOT NULL PK, value TEXT NOT NULL
TABLE branch_tariffs: id INTEGER PK, branch_id INTEGER NOT NULL, days INTEGER NOT NULL, price REAL NOT NULL, cost REAL NOT NULL DEFAULT 0, devices INTEGER NOT NULL, data_gb INTEGER NOT NULL, is_active INTEGER NOT NULL DEFAULT 1
TABLE branches: id INTEGER PK, slug TEXT NOT NULL, name TEXT NOT NULL, bot_username TEXT, bot_token TEXT, bot_link TEXT, remnawave_tag TEXT, shop_id TEXT, shop_key TEXT, support_username TEXT, is_active INTEGER NOT NULL DEFAULT 1, created_at TEXT NOT NULL, external_squad_uuid TEXT
TABLE broadcast_history: id INTEGER PK, request_id TEXT NOT NULL, branch_id INTEGER NOT NULL, audience TEXT NOT NULL, message TEXT NOT NULL, media_type TEXT NOT NULL DEFAULT '', media TEXT NOT NULL DEFAULT '', status TEXT NOT NULL DEFAULT 'sending', recipient_count INTEGER NOT NULL DEFAULT 0, sent_count INTEGER NOT NULL DEFAULT 0, failed_count INTEGER NOT NULL DEFAULT 0, error_summary TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL, completed_at TEXT
TABLE cryptopay_creation_attempts: payment_id TEXT PK, account_fingerprint TEXT NOT NULL, network TEXT NOT NULL, started_at TEXT NOT NULL
TABLE cryptopay_creation_responses: payment_id TEXT PK, invoice_id INTEGER NOT NULL
TABLE cryptopay_invoices: payment_id TEXT PK, invoice_id INTEGER NOT NULL, account_fingerprint TEXT NOT NULL, network TEXT NOT NULL, confirmed_at TEXT
TABLE cryptopay_reconciliation_evidence: id INTEGER PK, payment_id TEXT NOT NULL, created_at TEXT NOT NULL, actor TEXT NOT NULL, case_reference TEXT NOT NULL, network TEXT NOT NULL, outcome TEXT NOT NULL, evidence_digest TEXT NOT NULL
TABLE heleket_invoices: payment_id TEXT PK, account_fingerprint TEXT NOT NULL, invoice_id TEXT, confirmed_at TEXT
TABLE notification_deliveries: rule_id INTEGER NOT NULL PK, user_id INTEGER NOT NULL PK, subscription_updated_at TEXT NOT NULL PK, sent_at TEXT NOT NULL
TABLE notification_rules: id INTEGER PK, branch_id INTEGER NOT NULL, name TEXT NOT NULL, offset_days INTEGER NOT NULL DEFAULT 0, condition TEXT NOT NULL DEFAULT 'any', message TEXT NOT NULL, is_active INTEGER NOT NULL DEFAULT 1, created_at TEXT NOT NULL, button_text TEXT NOT NULL DEFAULT '', button_color TEXT NOT NULL DEFAULT '', media_type TEXT NOT NULL DEFAULT '', media_file_id TEXT NOT NULL DEFAULT '', media_url TEXT NOT NULL DEFAULT '', timing_mode TEXT NOT NULL DEFAULT 'calendar'
TABLE observability_events: id INTEGER PK, event_type TEXT NOT NULL, occurred_at TEXT NOT NULL, duration_ms REAL, component TEXT NOT NULL DEFAULT '', route TEXT NOT NULL DEFAULT '', method TEXT NOT NULL DEFAULT '', status INTEGER, result TEXT NOT NULL DEFAULT '', correlation_id TEXT NOT NULL, error_fingerprint TEXT, error_type TEXT, branch_id INTEGER, role TEXT NOT NULL DEFAULT '', metadata TEXT NOT NULL DEFAULT '{}', trace_id TEXT, span_id TEXT, parent_span_id TEXT, operation TEXT NOT NULL DEFAULT '', stage TEXT NOT NULL DEFAULT ''
TABLE payments: id INTEGER PK, user_id INTEGER NOT NULL, payment_id TEXT NOT NULL, amount REAL NOT NULL, days INTEGER NOT NULL, action_type TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'pending', created_at TEXT NOT NULL, updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP, promo_code TEXT, promo_discount REAL NOT NULL DEFAULT 0, promo_bonus_days INTEGER NOT NULL DEFAULT 0, promo_claim_id INTEGER, promo_claim_ids TEXT, telegram_chat_id INTEGER, telegram_message_id INTEGER, branch_id INTEGER NOT NULL DEFAULT 1, tariff_id INTEGER, devices INTEGER NOT NULL DEFAULT 1, data_gb INTEGER NOT NULL DEFAULT 100, cost REAL NOT NULL DEFAULT 0, activation_expiry TEXT, activation_started_at TEXT, activation_owner TEXT, currency TEXT NOT NULL DEFAULT 'RUB', promo_percent_values TEXT, payment_method TEXT NOT NULL DEFAULT 'yookassa_legacy', funds_recipient TEXT NOT NULL DEFAULT 'central'
TABLE payout_requests: request_key TEXT PK, branch_id INTEGER NOT NULL, amount REAL NOT NULL, payout_date TEXT NOT NULL, note TEXT NOT NULL, payout_id INTEGER NOT NULL
TABLE payouts: id INTEGER PK, branch_id INTEGER NOT NULL, amount REAL NOT NULL, payout_date TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'paid', note TEXT NOT NULL DEFAULT '', created_by TEXT NOT NULL, created_at TEXT NOT NULL, cancelled_at TEXT, cancelled_by TEXT
TABLE promo_claims: id INTEGER PK, user_id INTEGER NOT NULL, promo_id INTEGER NOT NULL, claimed_at TEXT NOT NULL, used_at TEXT
TABLE promo_codes: id INTEGER PK, code TEXT NOT NULL, discount_type TEXT NOT NULL, discount_value REAL NOT NULL, max_uses INTEGER, used_count INTEGER NOT NULL DEFAULT 0, expires_at TEXT, is_active INTEGER NOT NULL DEFAULT 1, created_at TEXT NOT NULL, max_uses_per_user INTEGER, branch_id INTEGER NOT NULL DEFAULT 1
TABLE referral_connect_enabled_details: referral_id INTEGER PK, branch_id INTEGER NOT NULL, owner_days INTEGER NOT NULL, invited_days INTEGER NOT NULL
TABLE referral_connect_intents: referral_id INTEGER PK, source TEXT NOT NULL, outcome TEXT NOT NULL, created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
TABLE referrals: id INTEGER PK, referrer_id INTEGER NOT NULL, referred_id INTEGER NOT NULL, vpn_connected BOOLEAN DEFAULT FALSE, bonus_given BOOLEAN DEFAULT FALSE, created_at TEXT NOT NULL
TABLE stars_invoice_quotes: payment_id TEXT PK, stars INTEGER NOT NULL, rub_per_star TEXT NOT NULL
TABLE subscriptions: id INTEGER PK, user_id INTEGER NOT NULL, expires_at TEXT NOT NULL, device_limit INTEGER NOT NULL, data_limit_gb INTEGER NOT NULL, created_at TEXT NOT NULL, updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP, reminder_sent INTEGER DEFAULT 0, used_traffic_bytes INTEGER NOT NULL DEFAULT 0, lifetime_used_traffic_bytes INTEGER NOT NULL DEFAULT 0
TABLE telegram_payment_confirmations: payment_id TEXT PK, telegram_charge_id TEXT NOT NULL, provider_charge_id TEXT NOT NULL, confirmed_at TEXT NOT NULL
TABLE user_rename_locks: user_id INTEGER PK, username TEXT NOT NULL
TABLE users: id INTEGER PK, telegram_id INTEGER NOT NULL, marzban_username TEXT NOT NULL, referral_code TEXT, referred_by INTEGER, created_at TEXT NOT NULL, updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP, trial_activated INTEGER NOT NULL DEFAULT 0, trial_connected INTEGER NOT NULL DEFAULT 0, trial_activated_at TEXT, trial_connected_at TEXT, branch_id INTEGER NOT NULL DEFAULT 1, telegram_username TEXT, subscription_domain TEXT, last_seen_at TEXT, remnawave_id TEXT, short_uuid TEXT, last_node_uuid TEXT, first_connected_at TEXT, last_traffic_reset_at TEXT, sub_revoked_at TEXT

-- ===== PRAGMA foreign_key_list per table =====
FK branch_admins -> branches (branch_id -> id, on_update=NO ACTION, on_delete=CASCADE)
FK branch_sales -> branches (branch_id -> id, on_update=NO ACTION, on_delete=CASCADE)
FK branch_settings -> branches (branch_id -> id, on_update=NO ACTION, on_delete=CASCADE)
FK branch_tariffs -> branches (branch_id -> id, on_update=NO ACTION, on_delete=CASCADE)
FK broadcast_history -> branches (branch_id -> id, on_update=NO ACTION, on_delete=CASCADE)
FK cryptopay_creation_attempts -> payments (payment_id -> payment_id, on_update=NO ACTION, on_delete=NO ACTION)
FK cryptopay_creation_responses -> cryptopay_creation_attempts (payment_id -> payment_id, on_update=NO ACTION, on_delete=NO ACTION)
FK cryptopay_invoices -> payments (payment_id -> payment_id, on_update=NO ACTION, on_delete=NO ACTION)
FK cryptopay_reconciliation_evidence -> payments (payment_id -> payment_id, on_update=NO ACTION, on_delete=NO ACTION)
FK heleket_invoices -> payments (payment_id -> payment_id, on_update=NO ACTION, on_delete=NO ACTION)
FK notification_deliveries -> users (user_id -> id, on_update=NO ACTION, on_delete=CASCADE)
FK notification_deliveries -> notification_rules (rule_id -> id, on_update=NO ACTION, on_delete=CASCADE)
FK notification_rules -> branches (branch_id -> id, on_update=NO ACTION, on_delete=CASCADE)
FK payments -> users (user_id -> id, on_update=NO ACTION, on_delete=CASCADE)
FK payout_requests -> payouts (payout_id -> id, on_update=NO ACTION, on_delete=NO ACTION)
FK payouts -> branches (branch_id -> id, on_update=NO ACTION, on_delete=NO ACTION)
FK promo_claims -> promo_codes (promo_id -> id, on_update=NO ACTION, on_delete=CASCADE)
FK promo_claims -> users (user_id -> id, on_update=NO ACTION, on_delete=CASCADE)
FK referrals -> users (referred_id -> id, on_update=NO ACTION, on_delete=CASCADE)
FK referrals -> users (referrer_id -> id, on_update=NO ACTION, on_delete=CASCADE)
FK stars_invoice_quotes -> payments (payment_id -> payment_id, on_update=NO ACTION, on_delete=NO ACTION)
FK subscriptions -> users (user_id -> id, on_update=NO ACTION, on_delete=CASCADE)
FK users -> users (referred_by -> id, on_update=NO ACTION, on_delete=NO ACTION)

-- ===== Row counts =====
-- app_settings: 11
-- branch_admins: 2
-- branch_sales: 1
-- branch_settings: 270
-- branch_tariffs: 9451
-- branches: 1
-- broadcast_history: 8
-- cryptopay_creation_attempts: 4
-- cryptopay_creation_responses: 4
-- cryptopay_invoices: 8
-- cryptopay_reconciliation_evidence: 0
-- heleket_invoices: 2
-- notification_deliveries: 2
-- notification_rules: 3
-- observability_events: 202531
-- payments: 18
-- payout_requests: 0
-- payouts: 1
-- promo_claims: 1
-- promo_codes: 5
-- referral_connect_enabled_details: 0
-- referral_connect_intents: 0
-- referrals: 0
-- stars_invoice_quotes: 1
-- subscriptions: 3
-- telegram_payment_confirmations: 3
-- user_rename_locks: 0
-- users: 3
