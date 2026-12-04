# Платёжные флоу (payment flows)

Документ описывает **все** платёжные флоу бота по коду и тестам: YooKassa (платёжная страница),
YooKassa в Telegram, Telegram Stars, Crypto Bot (Crypto Pay), Heleket, плюс webhook Remnawave
(события после активации). Для каждого метода: триггеры → аутентификация/верификация →
идемпотентность → переходы статусов → retry/reconciliation → дубликаты и гонки.

> Источник — только код и тесты проекта (состояние на 02.12.2026). **Живые платежи, реальные
> webhook-вызовы и переключение mainnet-флагов для проверки НЕ выполнялись и не должны выполняться** —
> см. раздел 11.

## 1. Общие механизмы

### 1.1 Статусы платежа (`payments.status`)

Состояния: `pending` → `succeeded` / `failed`; обратно из терминальных состояний нельзя, **кроме**
`failed` → `succeeded` (опоздавшее подтверждение провайдера всё ещё активирует заказ).

Переходы ограничены на уровне SQL — `update_payment_status` (`database/repositories/payments.py`):

```sql
UPDATE payments SET status=? WHERE payment_id=?
  AND (status='pending' OR (status='failed' AND ?='succeeded'))
```

- `pending → succeeded` — всегда.
- `failed → succeeded` — разрешён (provider позже сообщил об оплате; повторная активация возможна).
- `succeeded → *` — невозможен (главная защита от двойной активации).
- `fail_stale_pending_payment` — только `pending` старше cutoff; `free-%` исключены.

### 1.2 Общий пайплайн активации — `process_succeeded_payment` (`services/payment_webhook.py`)

Все методы сходятся в одну функцию. Последовательность:

1. **In-process блокировка.** `asyncio.Lock` (`_payment_processing_lock`) сериализует дубли
   webhook/polling/recovery внутри процесса.
2. **Проверка записи** — `_process_succeeded_payment`:
   - записи нет → `not_found`;
   - `status == 'succeeded'` → `already_processed` (идемпотентный возврат);
   - `yookassa_tg` / `telegram_stars` → проверка `telegram_payment_confirmed(payment_id)`
     (без повторного запроса к провайдеру) → активация;
   - `cryptobot` / `heleket` → `verify_order(db, record)` (проверка через API провайдера) → активация;
   - любой неизвестный метод → `not_succeeded` (чужие заказы не верифицируются по YooKassa);
   - `yookassa_legacy` → повторный запрос платежа через YooKassa API с ключами филиала
     (`find_payment_for_branch`); таймаут → `payment_check_timeout`; `status != 'succeeded'` → `not_succeeded`.
3. **Лиза на активацию** — `_activate_verified_payment`:
   `claim_payment_activation(payment_id, owner=uuid4.hex)`. Атомарный UPDATE:

   ```sql
   UPDATE payments SET activation_owner=?, activation_started_at=?
   WHERE payment_id=? AND status IN ('pending','failed')
     AND (activation_owner IS NULL OR activation_started_at IS NULL OR activation_started_at<?)
   ```

   Лиза протухает через 120 секунд (`stale_after_seconds=120`), поэтому застревшая активация не
   блокирует заказ навсегда. Если лиза не получена → `activation_in_progress`.
4. **Заморозка целевой даты истечения** — `_activate_claimed_payment` **до** удалённого вызова:
   - база — `max(now, remote expire_at, локальная подписка)`;
   - `target_expiry = база + (days + promo_bonus_days)`;
   - `set_payment_activation_expiry` пишет значение ровно один раз
     (`activation_expiry IS NULL`) — при повторе используется то же самое значение;
   - затем `remna.create_or_renew_user(..., expires_at=target_expiry)` — абсолютный срок, а не
     «+N дней», поэтому повтор после падения/таймаута не добавляет дни дважды.
5. **Финализация**: `add_or_update_subscription` (локально, из remote `expire_at` или `target_expiry`),
   `update_payment_status(payment_id, 'succeeded')`, `release_payment_activation`.
6. **Post-activation шаги** (платёж уже `succeeded`): промо-финализация (`mark_promo_used` по
   `promo_claim_ids`), реферальный purchase-bonus (локально + `remna.create_or_renew_user` +
   `mark_referral_bonus_given`), уведомления пользователю/рефереру, удаление invoice-сообщения.

Результаты (возврат `process_succeeded_payment`):

| Результат | Смысл | Повторный запрос провайдера |
|---|---|---|
| `processed` | активировано | — |
| `already_processed` | уже `succeeded` | нет |
| `activation_in_progress` | чужая лиза активна (<120 c) | нет |
| `not_succeeded` | верификация не подтвердила оплату | нет |
| `not_found` | нет локальной записи | нет |
| `payment_check_timeout` | таймаут запроса к YooKassa | нет (повторит recovery) |
| `user_not_found` | пользователь удалён | — |
| `invalid_tariff` | тариф не найден | — |
| `activation_failed` | Remnawave вернул пустой результат (статус остаётся `pending`) | recovery повторит |

При исключении из `_activate_claimed_payment` лиза снимается (`release_payment_activation`) и
исключение пробрасывается вызывающему (webhook → 5xx, recovery → лог + следующий цикл).

### 1.3 Таблицы данных (`database/schema.py`)

- `payments` — заказ: `payment_id` (уникальный, совпадает с id у провайдера для YooKassa/Crypto),
  `status`, `activation_expiry`, `activation_owner`, `activation_started_at`, `payment_method`,
  `branch_id`, `tariff_id`, `devices`, `data_gb`, `cost`, `promo_*`, `telegram_chat_id/message_id`.
- `telegram_payment_confirmations` — `payment_id` PK, `telegram_charge_id` UNIQUE,
  `provider_charge_id` (для Stars — пустая строка).
- `stars_invoice_quotes` — `payment_id` PK, `stars`, `rub_per_star` (снапшот курса на момент инвойса).
- `cryptopay_invoices` — `payment_id` PK, `invoice_id`, `account_fingerprint`, `network`
  (testnet/mainnet), `confirmed_at`; UNIQUE `(account_fingerprint, network, invoice_id)`.
- `cryptopay_creation_attempts` — `payment_id` PK, fingerprint, network, `started_at` (claim «я создавал»).
- `cryptopay_creation_responses` — `payment_id` PK, `invoice_id` (полученный ответ создания).
- `cryptopay_reconciliation_evidence` — аудит: actor, case_reference, network,
  outcome (`not_found/unresolved/duplicate/paid/expired`), `evidence_digest` (только SHA-256).
- `heleket_invoices` — `payment_id` PK, fingerprint, `invoice_id` (uuid), `confirmed_at`.
- `referral_connect_intents` / `referral_connect_enabled_details` — claim первого подключения.

## 2. YooKassa — платёжная страница (`yookassa_legacy`)

**Ключевые файлы:** `handlers/user_callbacks.py` (`handle_payment_creation`), `admin/routers/webhooks.py`
(`yookassa_webhook`), `integrations/yookassa.py`, `services/payment_webhook.py`, `tasks/background.py`.

### 2.1 Триггеры
1. **Webhook** `POST /webhooks/yookassa` (и алиас `POST /` — совместимость с текущим URL в
   YooKassa/ngrok). Только событие `payment.succeeded`; остальные — `{'ok': true, 'ignored': true}`.
2. **Ручная проверка** — callback `handle_check_payment` («Я оплатил»): тот же путь верификации.
3. **Recovery loop** (`payment_recovery_loop`, период из `payment_recovery_interval_seconds`,
   по умолчанию 60 c, clamp 10–3600) при запуске и далее по кругу.

### 2.2 Аутентификация/верификация
Webhook **не проверяет подпись** — доверие обеспечивается повторным запросом платежа через YooKassa API
(`Payment.find_one`) с **ключами филиала** (`shop_id`/`shop_key` из `branches`, fallback — глобальные
`SHOP_ID`/`SHOP_KEY` из окружения). Фальшивое уведомление без реального платёжа в YooKassa активацию
не даст. SDK-вызовы сериализованы одним воркером (`_sdk_executor`, 1 поток), `max_attempts=0`
(ретраи SDK отключены), connect/read таймауты 3.05/10 c, внешний `wait_for` — 20 s.
Конфигурация ключей и вызов выполняются атомарно в `call_for_branch` (гонки конфигурации исключены,
тесты `test_payment_provider_regression.py`).

### 2.3 Поведение webhook
- Любой результат `process_succeeded_payment` → **HTTP 200** `{'ok': true, 'result': ...}`.
  В т.ч. `payment_check_timeout`: YooKassa не получает 5xx, поэтому **повторить запрос не будет —
  ретраем служит recovery loop**.
- Исключение (например, `PaymentNotFoundError` — платежа нет у провайдера) → HTTP 500 → YooKassa
  повторит доставку.
- `invalid_json` / `missing_payment_id` → 200 с `ok: false` (без 5xx, ретраи не провоцируются).

### 2.4 Идемпотентность и гонки
- Дубли webhook: `succeeded` → `already_processed`; активация под лизой; `activation_expiry`
  заморожена — повтор применяет тот же срок (тест `test_remnawave_failure_then_recovery_does_not_extend_twice`
  покрывает и случай «таймаут после удалённого обновления»).
- `failed` → `succeeded`: отменённый/устаревший заказ, о котором YooKassa позже сообщил `succeeded`,
  активируется (SQL-переход разрешён).

### 2.5 Статусы и устаревание
| Событие | Статус |
|---|---|
| создание заказа | `pending` |
| webhook/ручной check → верификация прошла | `succeeded` |
| YooKassa `canceled` (recovery) | `failed` |
| `pending` старше 10 минут (recovery: `is_stale`, cutoff `now-10min`) | `failed` (`fail_stale_pending_payment`) |

Устаревание применяется в recovery после провадерного ответа (таймаут/успех/ошибка); `free-%` не чистятся.

### 2.6 Статусный поток (текстом)
```
пользователь → платёжная страница YooKassa → оплата
YooKassa → POST /webhooks/yookassa (payment.succeeded)
  → process_succeeded_payment
      → find_payment_for_branch (API, ключи филиала) → status == 'succeeded'?
          нет/таймаут → 200, статус не меняется (retry = recovery loop)
          да → claim лизы → заморозка activation_expiry → remna.create_or_renew_user
               → подписка → status='succeeded' → промо/реферал/уведомление
recovery (каждые 60 c): pending → find_payment_for_branch
  succeeded → process_succeeded_payment; canceled → failed; pending > 10 мин → failed
```

## 3. YooKassa в Telegram (`yookassa_tg`)

**Ключевые файлы:** `handlers/user_callbacks.py` (`handle_payment_creation`, `telegram_pre_checkout`,
`telegram_successful_payment`), `database/repositories/payments.py` (`confirm_telegram_payment`),
`tasks/background.py`.

### 3.1 Создание заказа
`paymethod:yookassa_tg:...` → локальный заказ `add_payment` (`payment_method='yookassa_tg'`) →
`bot.send_invoice` (валюта RUB, сумма в **копейках**: 123.45 ₽ → 12345; `payload` = `payment_id`).
Заказ сохраняется **до** отправки инвойса.

### 3.2 `pre_checkout_query`
Филиал определяется по токену бота (`get_branch_by_bot_token`, fallback — 1). Отвечает `ok` только
если: пользователь существует в этом филиале; `record.user_id == user.id` и
`record.branch_id == branch_id` (инвойс чужого филиала отклоняется); валюта `RUB` и
`total_amount` == сумме заказа в копейках (×100, `ROUND_HALF_UP`); заказ `pending` и ещё не
подтверждён. Иначе — `answerPreCheckoutQuery(ok=false, 'Заказ недоступен…')`.

### 3.3 `successful_payment`
Начинается с той же проверки `_telegram_invoice_matches` (владелец/филиал/валюта/сумма):
несоответствие → лог «manual reconciliation required», без подтверждения и активации. Далее:
1. `confirm_telegram_payment(payment_id, telegram_charge_id, provider_charge_id)`:
   - INSERT в `telegram_payment_confirmations`; конфликт по `payment_id` → сравнение сохранённых
     charge-id: совпадение → `True` (идемпотентный дубликат), **несовпадение → `False`**
     (разные платежи под одним payment_id — ручное reconciliation, авто-активации нет);
   - пустой `provider_charge_id` допускается только для `telegram_stars`.
2. `process_succeeded_payment` → ветка «telegram»: подтверждение есть → активация **без повторного
   запроса к YooKassa** (доверие — платформе Telegram + совпадение owner/amount в pre_checkout).

Persist-before-activate: подтверждение пишется **до** активации; падение активации не теряет факт
оплаты — дубликат `successful_payment` и recovery доактивируют заказ (тест
`test_success_persists_before_activation_and_duplicate`).

### 3.4 Recovery
Только подтверждённые: `telegram_payment_confirmed` → `process_succeeded_payment`; неподтверждённые
остаются `pending` (запрос к YooKassa для telegram-инвойсов recovery **не делает** — тест
`test_recovery_only_activates_confirmed_telegram_orders`).

### 3.5 Статусы
| Событие | Статус |
|---|---|
| `send_invoice` | `pending` |
| `successful_payment` + confirm | `succeeded` (после активации) |
| подтверждён, активация упала | `pending` → recovery/дубликат повторит |

## 4. Telegram Stars (`telegram_stars`)

**Ключевые файлы:** `services/stars_pricing.py` (`quote_stars`), `services/payment_methods.py`
(`stars_live_test_allowed`), `handlers/user_callbacks.py`, `scripts/test_stars_sandbox.py`.

### 4.1 Доступность и тестовый режим
- Метод виден только при `payment_telegram_stars_enabled='1'` **и** валидном курсе
  `payment_stars_rub_per_star` (иначе `enabled_methods` его исключает).
- **Live-тест** (реальные звёзды по 1 ₽): только при `test_branch='1'` **и** точном совпадении
  `payment_stars_test_user_id` с telegram_id пользователя (`stars_live_test_allowed`).
  В режиме live-теста цена и курс принудительно 1 ₽ / 1 ⭐ (тест `test_stars_sandbox.py`:
  `currency='XTR'`, `prices[0].amount == 1`, чужой пользователь — `send_invoice` не вызывается).

### 4.2 Цена
`quote_stars(amount_rub, rub_per_star)`: Decimal, округление **вверх** (`ROUND_CEILING`);
ограничения: сумма > 0, курс 0.0001…1 000 000, stars 1…10 000; `NaN`/`Infinity`/переполнение → `ValueError`.
Пример: 123 ₽ по курсу 2 → 62 ⭐. Курс **снапшотится** в `stars_invoice_quotes` (payment_id PK)
**до** `send_invoice` — изменение курса в настройках между отправкой и оплатой не влияет на проверку.

### 4.3 Верификация — ограничение
Серверной проверки у провайдера **нет**: Telegram не даёт боту webhook для проверки Stars-платежей.
Доверие = `successful_payment` от платформы + точное совпадение:
- `pre_checkout`: `currency='XTR'`, `total_amount` == снапшоту stars (61 вместо 62 → `ok=false`),
  владелец = создатель;
- `successful_payment`: idempotent `confirm_telegram_payment` (charge-id совпадение, как в 3.3).

### 4.4 Recovery
Как у `yookassa_tg`: только подтверждённые (тест `test_stars_confirmation_checks_saved_quote_and_recovers` —
активация упала с RuntimeError, подтверждение сохранено, `recover_pending_payments` доактивировал заказ).

### 4.5 Статусы
| Событие | Статус |
|---|---|
| `send_invoice` (quote сохранён) | `pending` |
| `successful_payment` + confirm | `succeeded` |
| подтверждён, активация упала | `pending` → recovery |

## 5. Crypto Bot / Crypto Pay (`cryptobot`)

**Ключевые файлы:** `services/cryptopay_creation.py`, `services/cryptopay_verification.py`,
`services/cryptopay_reconciliation.py`, `services/cryptopay_mainnet_policy.py`, `integrations/cryptopay.py`,
`admin/routers/webhooks.py` (`cryptobot_webhook`), `scripts/cryptopay_*.py`.

### 5.1 Доступность и mainnet-гейт
- Метод виден при `payment_cryptobot_enabled='1'` + токене; сеть — `payment_cryptobot_network`
  (по умолчанию **testnet**).
- **Mainnet закрыт по умолчанию** двумя env-флагами, читаемыми при загрузке
  `services/cryptopay_creation.py`:
  - `CRYPTOPAY_MAINNET_TEST_RELEASED` — restricted-режим: только один точный test-пользователь
    (политика `eligible_mainnet_test_user`: `test_branch='1'` + `payment_cryptobot_mainnet_test_enabled='1'`
    + `payment_cryptobot_mainnet_test_user_id` == telegram_id, сеть mainnet; некорректные id —
    `''`, `'0'`, `'0123'`, `'-123'`, `'１２３'`, >20 цифр — отклоняются);
  - `CRYPTOPAY_MAINNET_RELEASED` — глобальный режим для всех пользователей.
  - Валидное значение — ровно `'1'`; мусор (`'true'`, `' yes'`) и отсутствие переменных → **fail closed**.
  - Env-флаг **один** mainnet не открывает: нужна ещё и persisted-конфигурация в БД
    (тест `test_test_flag_alone_does_not_open_mainnet_without_db_config`).
- Без флага mainnet невидим в `enabled_methods`/`visible_methods`, создание заказа отклоняется
  («Способ оплаты недоступен.», заказ **не создаётся**), webhook не привяжет инвойс даже с
  корректной подписью (403) — тест `test_webhook_cannot_bind_invoice_without_prior_flagged_claim`.
- Restricted mainnet-тест: цена заказа принудительно **1 ₽** (тест
  `test_restricted_mainnet_callback_uses_one_ruble_price`).

### 5.2 Создание инвойса (`cryptopay_creation.create_invoice`)
1. **Двойной pending-заказ исключён на уровне БД**: `add_payment(..., prevent_pending_cryptopay_duplicate=True)`
   — INSERT…SELECT `WHERE NOT EXISTS (pending cryptobot у user+branch)` (атомарно, два параллельных
   запроса — один победитель, тест `test_parallel_crypto_orders_have_one_winner_and_preserve_pending`);
   guard по user+branch, снимается после завершения заказа.
2. **Claim** — `claim_cryptopay_creation(payment_id, fingerprint, network)` (`BEGIN IMMEDIATE`):
   fingerprint = SHA-256 токена (токен в БД **не хранится**), записывает `cryptopay_creation_attempts`
   ровно один раз. Для mainnet обычный claim **отказывает** — только `claim_mainnet_test_creation`
   (перепроверяет policy «единственного пользователя» внутри транзакции, ждёт commit конфигурации).
3. `CryptoPayClient.create_rub_invoice` (testnet → `testnet-pay.crypt.bot`), ответ верифицируется:
   `payload` == payment_id, `amount` == сумме заказа, `currency_type='fiat'`, `fiat='RUB'`,
   `bot_invoice_url` в allowlist (t.me-ссылки Crypto Bot); невалидный ответ → `CryptoPayError`,
   инвойс **не привязывается** (тест `test_invalid_provider_response_does_not_attach_invoice`).
4. `bind_cryptopay_invoice` — **до** возврата ссылки пользователю
   (тест `test_invoice_is_bound_before_link_is_returned`).
5. **Таймаут создания = запрет ретрая**: attempt уже записан, повтор `create_invoice` поднимает
   `CryptoPayError(category='reconciliation')` — тот же заказ повторно не создаётся (защита от
   двойного сбора; восстановление — webhook или `scripts/cryptopay_recover_invoice.py`).

### 5.3 Webhook `POST /webhooks/cryptobot`
Порядок проверок (каждая — свой HTTP-код):
1. тело > 64 KiB → **413**; не-JSON / нет `payload.payload` / длина > 256 → **400**;
2. заказ не найден или `payment_method != 'cryptobot'` → **403**;
3. **Аутентификация**: `identity` = binding или creation_attempt; SHA-256(токен филиала) должен
   совпадать с `account_fingerprint` identity **и** `verify_webhook_signature` — HMAC-SHA256 по
   сырому телу с ключом `sha256(token).digest()` против заголовка `crypto-pay-api-signature`
   (`hmac.compare_digest`). Сбой любого условия → **403** (ничего не привязывается).
4. `update_type != 'invoice_paid'` → 200 `ignored`;
5. `invoice_id` — положительный int; при существующем binding обязан совпадать с ним → иначе **400**;
6. без binding: `bind_cryptopay_invoice(..., network из attempt)` (восстановление «потерянного
   ответа» прямо из webhook); сбой привязки → **503** (провайдер повторит);
7. `process_succeeded_payment`; исключение → **503**; результат вне
   `{processed, already_processed, activation_in_progress}` → **503**; иначе 200 `{'ok': true}`.

То есть: **нелокально верифицируемое состояние = 503 → ретрай провайдера**, успех и дубли = 200.
Двойной webhook: 1-й привязывает+активирует, 2-й → `already_processed` (тесты
`test_cryptobot_webhook_authentication_and_retry`, `test_webhook_recovers_unbound_creation_attempt`,
`test_lost_response_webhook_verifies_provider_and_activates_once` — provider `get_invoice` вызывается
ровно один раз, activation тоже).

### 5.4 Верификация заказа (`services/cryptopay_verification.py`)
- `verify_order` (из `process_succeeded_payment`): binding обязателен; `get_invoice(invoice_id)`;
  активация только при полном совпадении (invoice_id, payload, fiat RUB, amount, status `paid`)
  и fingerprint актуального токена; затем `confirm_cryptopay_invoice` (идемпотентно, ставит
  `confirmed_at`).
- `active_invoice_url` (кнопка «оплатить снова»/resume): URL возвращается только для `active`-инвойса
  при полном совпадении полей и allowlist'е URL; paid/expired/чужой payload/чужая сумма/чужой аккаунт
  → `None`, статус не меняется.
- `expire_order_if_verified` (закрытие просроченных): закрывает заказ в `failed` **только** при
  верифицированном provider-статусе `expired` (ровно один элемент `items`, точные invoice_id/payload/
  fiat/amount). Любой mismatch, дубли в `items`, `NaN`-сумма, отсутствие binding/attempt (legacy) →
  `False`, заказ остаётся `pending`, провайдер для unbound заказов **не опрашивается**. Гонка: если
  подтверждение оплаты успело выиграть (`confirm_cryptopay_invoice` во время lookup) — expiry не
  применяется. Provider-ошибка пробрасывается (статус не меняется).
- `verify_legacy_paid_with_evidence` (CLI): legacy-заказы (binding есть, attempt нет) при верифицированном
  `paid` получают `confirmed_at` + запись аудита (`outcome='paid'`, digest доказательств), **без
  активации** — активацию доделает recovery; повторный вызов → `False` (идемпотентно, аудит не дублируется).

### 5.5 Recovery (`tasks/background.py`, ветка `cryptobot`)
Для каждого pending-заказа: `process_succeeded_payment`; если `not_succeeded` →
`expire_order_if_verified` (provider-опрос). Подтверждённые (`confirmed_at`) заказы активируются.
Тест `test_background_recovery_checks_provider_and_closes_only_expired`: expiry-инвойс закрыт в
`failed`, `confirmed_at` остался `NULL`.

### 5.6 Ручная reconciliation (CLI, `scripts/`)
| Скрипт | Действие |
|---|---|
| `cryptopay_find_invoices.py --branch N --order N [--pages 1..100]` | **read-only** постраничный поиск инвойсов по payload (`list_invoices`, offset/count ≤ 100, testnet-хост); печатает `review_required` + кандидаты, БД не меняет; лимиты/чужой аккаунт → `account_mismatch`; сбой → `provider_unavailable` |
| `cryptopay_recover_invoice.py --branch N --order N --invoice ID` | верификация найденного инвойса через API и привязка: `missing_attempt` (без claim), `binding_conflict` (уже другой инвойс — старый не трогается), `account_mismatch` (токен поменялся), `invoice_not_verified` (любой mismatch), `bound` (успех; `confirmed_at` остаётся `NULL` — активация через process/recovery) |
| `cryptopay_confirm_legacy_paid.py --branch N --order N --actor --case --evidence-file` | `verify_legacy_paid_with_evidence`: подтверждение legacy-paid с аудитом |
| `cryptopay_record_review.py --branch N --order N --actor --case --network --outcome --evidence-file` | запись аудита (SHA-256 файла, **статус платежа не меняется**); actor без пробелов, case без `:`, network/outcome — enum, digest — 64 hex |
| `scripts/cryptopay_reconciliation.py` (report) | read-only отчёт по филиалу: unbound/bound/confirmed pending-заказы |

### 5.7 Статусы
| Событие | Статус |
|---|---|
| заказ + claim + создание + binding | `pending` |
| webhook/`cryptocheck`/recovery → paid верифицирован | `succeeded` |
| recovery → верифицированный `expired` | `failed` |
| user-callback `cryptocheck` → верифицированный `expired` | `failed` |
| `failed` → позже provider `paid` | `succeeded` (разрешённый переход) |
| таймаут создания / lost response | `pending` → webhook или recovery_invoice/reconciliation |

## 6. Heleket (`heleket`)

**Ключевые файлы:** `services/heleket.py`, `integrations/heleket.py`, `handlers/user_callbacks.py`
(`heleketcheck`/`heleketcancel`), `tasks/background.py`.

**Он не имеет webhook** — оплата обнаруживается только ручной проверкой и recovery loop.

### 6.1 Доступность и тестовый режим
- Метод виден при `payment_heleket_enabled='1'` + полных креденшелах (`payment_heleket_merchant_id`
  и `payment_heleket_api_key` должны быть заданы одновременно — `change_heleket_credentials`).
- **1-рублёвый live-тест**: `test_branch='1'` + точное `payment_heleket_test_user_id`
  (`heleket_one_ruble_test_allowed`) — цена принудительно 1 ₽.

### 6.2 Создание инвойса (`services/heleket.create_invoice`)
1. Заказ только `pending`, чужие/уже завершённые — отклоняются (тест
   `test_create_invoice_rejects_foreign_or_non_pending_order`).
2. Креденшелы обязательны; их отсутствие — fail closed.
3. `claim_heleket_creation(payment_id, fingerprint)` — один раз (fingerprint = хеш креденшелов).
4. `HeleketClient.create_invoice` — запрос с **md5-подписью** по креденшелам; ответ верифицируется
   (`order_id` == payment_id, `amount`, `currency='RUB'`, `status`, URL инвойса в allowlist
   `pay.heleket.hk`); невалидный ответ → ошибка, привязки нет.
5. `bind_heleket_invoice(payment_id, uuid, fingerprint)`; повторное создание под тем же заказом —
   `HeleketError` (create не повторяется, тест `test_creation_verification_and_credential_guard`:
   `create.await_count == 1`).
6. **Ambiguous creation**: если ответ создания потерян — инвойс восстанавливается по `order_id`
   (`test_ambiguous_creation_recovers_by_order_id`).
7. Двойной pending-заказ: `prevent_pending_heleket_duplicate=True` (тот же механизм, что у cryptobot).

### 6.3 Верификация (`services/heleket.verify_order`)
- Только при наличии binding; `HeleketClient.get_invoice`;
- полный контроль: `order_id`, `amount`, `currency`, `status='paid'`, uuid инвойса;
- **credential-guard**: fingerprint перепроверяется **после** API-вызова — смена/стирание
  креденшелов во время вызова (в т.ч. ротация на другие) → fail closed, `False`
  (тесты `test_verify_order_*fail_closed*`);
- сбой привязки после верификации → `False`, заказ не подтверждается.

### 6.4 Закрытие неоплаченных (`close_unpaid_if_verified`)
Закрывает заказ (`failed`, после чего пользователь может создать новый) **только** при верифицированном
provider-статусе `cancel`/`fail` (тест `test_verified_terminal_unpaid_closes_and_allows_new_order`).
Ambiguous/mismatch-инвойс — не закрывается (тест `test_ambiguous_or_mismatched_invoice_is_not_closed`).
Вызывается: recovery loop (после `not_succeeded`) и callback `heleketcancel` (отмена пользователем
также требует подтверждения провайдером — тест `test_cancel_requires_provider_verified_closure`).

### 6.5 Recovery
Ветка `heleket` в `recover_pending_payments`: `process_succeeded_payment`; при `not_succeeded` →
`close_unpaid_if_verified`. Опрос провайдера — по каждому pending-заказу каждый цикл.

### 6.6 Статусы
| Событие | Статус |
|---|---|
| заказ + creation + binding | `pending` |
| `heleketcheck`/recovery → provider `paid` верифицирован | `succeeded` |
| provider `cancel`/`fail` верифицирован (отмена/recovery) | `failed` |
| provider недоступен/мismatch | `pending` (повтор в следующем цикле) |

## 7. Webhook Remnawave (`POST /webhooks/remnawave`)

**Файл:** `admin/routers/webhooks.py` (`remnawave_webhook`), метрики —
`admin/routers/remnawave_metrics.py`, тесты — `tests/test_remnawave_webhook_decisions.py`.

Это не платёжный метод, а события **после активации** (подключение пользователя, устройства).

### 7.1 Аутентификация
- `REMNA_WEBHOOK_SECRET` пуст → отклонение (`webhook_secret_not_configured`).
- Подпись `X-Remnawave-Signature`: HMAC-SHA256; проверяется **два кандидата** — сырое тело и
  каноническая компактная ресериялизация `json.dumps(payload, separators=(',', ':'))`
  (Remnawave подписывает `JSON.stringify(parsedBody)`; второй кандидат покрывает тела после прокси).
- Не совпала → **401**; нет заголовка → **401**; не-JSON → **400**.

### 7.2 Обработываемые события
| Событие | Действие |
|---|---|
| `user.first_connected` | `mark_trial_connected` (trial-метка) → referral-claim → бонусы (см. 7.3) |
| `user_hwid_devices.added` | только уведомление пользователю о новом устройстве (шаблон `device_connected_text`) |
| другое | 200 `ignored` |

### 7.3 Referral-claim первого подключения
1. `claim_enabled_referral_connect` (`BEGIN IMMEDIATE`): claim **и точные правила бонуса**
   (`referral_connect_enabled_details`) фиксируются в БД **до** любого эффекта;
   - две строки `referrals` по `referred_id` → `referral_ambiguous` (ручной разбор, `incomplete`);
   - нет строки или уже `vpn_connected=1` → `already_processed` (идемпотентный дубликат);
2. `referral_enabled='0'` → `referral_disabled` (claim всё равно фиксируется через
   `claim_disabled_referral_connect`, чтобы событие не «пропало»);
3. `grant_days` (локальная подписка → `remna.create_or_renew_user`):
   - **неопределённый remote-результат никогда не ретраится автоматически**: `None`/исключение →
     `referral_needs_review` (+ `incomplete`-метка, уведомление оператору-рефереру, если owner-бонус
     уже удалённо применён); повторная доставка того же события → `already_processed`
     (тесты `test_uncertain_grant_suppresses_all_confirmations_and_duplicate`,
     `test_exception_after_possible_effect_once`);
   - реферер не найден при `owner_days > 0` → `referral_needs_review` (incomplete);
4. успех → `referral_processed` + уведомления с бонусами.

Секреты провайдера не пишутся в лог при исключениях (тест `test_grant_exception_never_logs_provider_secret`).
Параллельный polling `auto_sync_referral_connections` (каждые 10 мин) добирает подключения по
`firstConnectedAt`/`onlineAt` — тот же claim, те же правила.

### 7.4 Ответы
Всегда 200 с `result`: `device_notification_sent`, `referral_processed`, `already_processed`,
`referral_disabled`, `referral_ambiguous`, `referral_needs_review`, `user_not_found`, `ignored` —
Remnawave не ретраит; «неоплатные» сбои фиксируются метриками (`incomplete`, `exception_after_effect`).

## 8. Recovery loop (`tasks/background.py`)

- `payment_recovery_loop`: цикл `recover_pending_payments()` → сон `payment_recovery_interval_seconds`
  (по умолчанию 60, clamp 10…3600); запущен как супервизируемый background-task в `main.py`
  (`payment-recovery`).
- Итерирует `db.get_pending_payments()`; на каждый заказ:
  - `free-%` — пропускается (активируется ботом синхронно);
  - `yookassa_tg` / `telegram_stars` — только `telegram_payment_confirmed` → `process_succeeded_payment`;
  - `cryptobot` — `process_succeeded_payment`, при `not_succeeded` → `expire_order_if_verified`;
  - `heleket` — `process_succeeded_payment`, при `not_succeeded` → `close_unpaid_if_verified`;
  - неизвестный метод — пропускается («нужна своя верифицированная recovery»);
  - `yookassa_legacy` — `find_payment_for_branch`: `succeeded` → `process_succeeded_payment`;
    `canceled` → `failed`; `pending/waiting_for_capture` — без действий; **старше 10 минут** →
    `fail_stale_pending_payment` (и на таймауте/ошибке); неизвестный результат `process_*`
    → `iteration_failure` без смены результата (fail closed).
- Исключение на заказе логируется и цикл продолжает; при `is_stale` для legacy — попытка cleanup
  (метрики `stale_cleanup*`); падение cleanup не роняет обработку остальных.
- Метрики: `recovery_metrics` (snapshot backlog, provider/activation outcomes, errors).

## 9. Сравнительная таблица методов

| | **yookassa_legacy** | **yookassa_tg** | **telegram_stars** | **cryptobot** | **heleket** |
|---|---|---|---|---|---|
| Создание | ссылка на платёжную страницу | `send_invoice` (RUB, копейки) | `send_invoice` (XTR, stars) | `create_rub_invoice` (сначала claim) | `create_invoice` (сначала claim, md5-подпись) |
| Webhook | `POST /webhooks/yookassa` + `/` | нет (Telegram-коллыбэки) | нет (Telegram-коллыбэки) | `POST /webhooks/cryptobot` | **нет** |
| Аутентификация события | **нет подписи**; доверие = re-fetch через API с ключами филиала | Telegram-платформа (pre/successful) | Telegram-платформа (pre/successful) | HMAC-SHA256(sha256(token)) + fingerprint аккаунта | — (опрос API с md5-подписью) |
| Серверная верификация оплаты | `Payment.find_one` → `succeeded` | локальный confirm (charge-id) | локальный confirm (charge-id) | `get_invoice` → `paid` + точное совпадение полей | `get_invoice` → `paid` + точное совпадение + credential-guard |
| Идемпотентность | `succeeded`-статус + лиза + frozen expiry | unique `payment_id` в confirmations | unique `payment_id` + quote-снапшот | binding unique + `confirmed_at` + attempt-claim | binding unique + `confirmed_at` + claim |
| Дубли событий | `already_processed` / лиза | дубликат confirm — ok; чужие charge-id — отказ | то же | 200 `already_processed` | `not_succeeded` → close only verified |
| Ретрай при сбое | recovery (webhook всегда 200) | recovery (только подтверждённые) | recovery (только подтверждённые) | 503 → ретрай провайдера + recovery + CLI | recovery-опрос + ручной check |
| Закрытие неоплаченных | `canceled` → failed; pending > 10 мин → failed | не закрывается (остаётся pending) | не закрывается | `expired` верифицирован → failed | `cancel`/`fail` верифицировано → failed |
| `failed` → `succeeded` | да (в т.ч. после stale-cleanup, если provider позже подтвердил) | да | да | да | да |
| Mainnet/тестовые режимы | — | — | 1 ⭐-тест (test_branch + 1 user) | env-флаги mainnet, fail closed; 1 ₽-тест | 1 ₽-тест (test_branch + 1 user) |

## 10. Известные edge-кейсы и контрактные поведения (из тестов)

**Общие / активация** (`tests/test_handlers_and_webhooks.py`, `test_telegram_yookassa.py`):
- `activation_expiry` заморожена до remote-вызова: `rejected` и `timeout_after_remote_update` дают
  одинаковый повторный срок — подписка не удлиняется дважды (applied_expiries — два равных значения).
- Платёж `succeeded` до post-activation шагов: сбой промо/реферала/уведомления не откатывает оплату
  и не ретраится автоматически (см. 12.2).
- `_remote_expiry` парсит ISO, невалидные/отсутствующие `expire_at` → `None` (используется target).

**Telegram (yookassa_tg / stars)** (`tests/test_telegram_yookassa.py`, `test_telegram_stars.py`, `test_stars_sandbox.py`):
- confirm durable and unique: повтор того же charge-id — ok; другой charge-id под тем же payment_id —
  отказ (ручной reconciliation); чужие payment_id не затрагиваются.
- pre_checkout: чужой владелец / чужая сумма / не-зарегистрированный бот → `ok=false`.
- success persist before activate: падение активации не теряет подтверждение; дубликат и recovery
  доактивируют (activation вызывается 2 раза, статус один).
- Stars: quote снапшотится до `send_invoice` (62 ⭐ при 123 ₽/2); pre_checkout отклоняет 61 вместо 62;
  `quote_stars` округляет вверх, отклоняет `0`, `NaN`, `Infinity`, сумму > 10 000 ⭐.
- Live-тест stars только для test-филиала и точного test-пользователя; sandbox-скрипт (1 ⭐) жёстко
  ограничен разрешённым пользователем (чужому — `send_invoice` не вызывается).
- Recovery telegram-методов активирует только подтверждённые и не ходит к провайдеру.

**Crypto Pay** (`tests/test_cryptopay_*.py` — 16 файлов):
- Mainnet-гейт: закрыт по умолчанию на каждом слое (service, DB claim, UI, entry, webhook);
  fail closed на мусоре в env; env-флаг без DB-конфига не открывает; webhook без flaggged claim → 403.
- Parallel pending orders — один победитель (атомарный guard), guard scoped по user+branch.
- Invoice bind before link; invalid response не привязывается; timeout создания → повтор запрещён
  (`reconciliation` category, provider-вызов не повторяется).
- Webhook: 403 на подпись/fingerprint/отсутствие identity; 503 на non-success (провайдер повторит);
  unbound creation attempt восстанавливается из webhook; lost response верифицируется через provider
  один раз, activation один раз.
- Expiry: закрывается только точный верифицированный `expired` (duplicates в `items`, `NaN`-сумма,
  чужие поля — нет); confirmation-wins-race предотвращает expiry; unbound/legacy не опрашиваются.
- Recovery: `expired` → `failed`, `confirmed_at` остаётся NULL (подтверждения не было).
- Reconciliation: find — read-only, пагинация ограничена (count ≤ 100), `account_mismatch` без
  provider-вызова; recover — `missing_attempt`/`binding_conflict`/`invoice_not_verified`;
  legacy paid — аудит + `confirmed_at` без активации; review — только digest, статус не меняется,
  валидация actor/case (никаких свободных строк с секретами в БД).
- Credentials: `change_cryptopay_credentials` при pending-заказах — только те же креденшелы
  (ротация заблокирована, `BEGIN IMMEDIATE`-серияция с созданием заказа; попытка ротации в
  задержанной транзакции → отказ).

**Heleket** (`tests/test_heleket_*.py`):
- Create/verify fail closed: чужой заказ, не-`pending`, невалидный ответ, отсутствие/смена/стирание
  креденшелов (в т.ч. **во время** API-вызова — fingerprint recheck) → отказ/`False`.
- Ambiguous creation восстанавливается по `order_id`; повторное создание — `HeleketError`.
- Close только верифицированные `cancel`/`fail`; ambiguous не закрывается; racing (claim уже снят) —
  fail closed.
- End-to-end с lost response: recovery доактивирует; 1 ₽ только для test-филиала+test-пользователя.
- Креденшелы — both-or-nothing (`change_heleket_credentials` требует merchant_id и api_key).

**YooKassa** (`tests/test_payment_provider_regression.py`, `test_telegram_yookassa.py`):
- Ключи филиала применяются атомарно с вызовом SDK (конкурентные филиалы не пересекаются);
  отмена запроса держит SDK-lock до завершения воркера; неизвестный платеж → provider не вызывается;
  таймаут возвращает быстро, queued-операция отменяется (не выполняется «позже»);
  bounded SDK-клиент: реальный requests timeout, ретраи SDK отключены.
- Legacy webhook всегда 200 (в т.ч. `payment_check_timeout`) — ретраем служит recovery.

**Remnawave webhook** (`tests/test_remnawave_webhook_decisions.py`):
- Решения: `event_ignored`, `username_missing`, `signature_invalid`, `user_not_found`,
  `already_processed`, `referral_ambiguous`, `referral_disabled`, `referral_needs_review`,
  `referral_processed`, `device_notification_sent`.
- Uncertain remote grant (None/исключение) подавляет все confirmations; дубликат события —
  `already_processed`, повторного remote-вызова нет; exception after possible effect — один раз,
  без ретрая; DB-failure + повтор события — безопасно; device-уведомление без bot-филиала —
  `incomplete`; метрики не влияют на ответ.

**Recovery** (`tests/test_payment_recovery_metrics.py`):
- Activation outcomes (`processed/duplicate/in_progress/...`), timeout+cleanup и продолжение
  обработки следующего платежа, caught failures, double cleanup failure (попытки считаются, платёж —
  один раз), backlog-snapshot (пустой/норм/невалидный/stale), read-failure инвалидирует предыдущий
  snapshot, сбой телеметрии не меняет результат.

## 11. Чего НЕ проверять / НЕ запускать

Документация собрана **только чтением кода и тестов**. Для проверки этих флоу в живом окружении
**запрещено**:

1. **Никаких живых платежей** ни одним методом (YooKassa, Stars, Crypto Bot, Heleket) — ни тестовых
   сумм, ни 1-рублёвых live-тестов, ни `scripts/test_stars_sandbox.py` с реальным токеном бота.
   Все поведенческие контракты покрыты unit-тестами с mock'ами провайдеров
   (`pytest tests/` — все provider-вызовы mock-нуты, сеть не используется).
2. **Не слать реальные webhook**: `/webhooks/yookassa`, `/webhooks/cryptobot`, `/webhooks/remnawave`
   извне (в т.ч. «проверочные» POST) — подписи/подтверждения могут быть приняты за реальные
   события; webhook Remnawave с невалидной подписью только для метрик.
3. **Не переключать mainnet-флаги** `CRYPTOPAY_MAINNET_TEST_RELEASED` / `CRYPTOPAY_MAINNET_RELEASED`
   и не менять `payment_cryptobot_network` на `mainnet` для «проверки» — это открывает реальные
   mainnet-оплаты; тесты `test_cryptopay_mainnet_gate.py` проверяют гейт через reload модуля без
   изменения окружения прода.
4. **Не гонять CLI reconciliation-скрипты** (`scripts/cryptopay_*.py`) против боевой БД/провайдера
   без явного задания — `find_invoices` read-only, но `recover_invoice`/`confirm_legacy_paid`
   меняют привязки/подтверждения.
5. **Не менять платёжные креденшелы** (`payment_cryptobot_token`, heleket merchant/key, shop_id/key)
   при наличии pending-заказов (ротация заблокирована/риск потери verif) и не «чистить»
   `payments`/`cryptopay_*` таблицы вручную — reconciliation опирается на attempt/binding/audit.
6. **Не запускать `recover_pending_payments` вручную** вне штатного background-loop без понимания,
   что это опросит реальные API провайдеров.
7. Тестовые наборы, которые **можно** запускать безопасно: `pytest tests/` (mock'и, временная БД) —
   но это не требуется для верификации данного документа.

## 12. Примечания по надёжности (наблюдения, не блокирующие)

12.1. **YooKassa legacy: платеж отсутствует у провайдера.** `Payment.find_one` поднимает
`PaymentNotFoundError` (не возвращает None): в recovery это исключение логируется каждый цикл,
пока заказ не станет stale (10 мин → `failed`). Поведение корректно (нет ложной активации),
но лог-шум до cleanup.

12.2. **Purchase-referral bonus не ретраится.** В `_activate_claimed_payment` post-activation блок:
`apply_bonus` сначала обновляет **локальную** подписку, затем `remna.create_or_renew_user`.
Исключение/пустой результат remote-вызова после `update_payment_status('succeeded')`:
- exception пробрасывается, но платёж уже `succeeded` → повторных вызовов активации не будет
  (`already_processed`);
- `mark_referral_bonus_given` не выполняется (bonus_given=0), но purchase-бонус больше не
  пересчитывается ни одним путём (auto_sync-цикл обрабатывает только connect-бонусы).
Результат: локальная подписка может расходиться с удалённой, бонус теряется без ретрая —
осознанный trade-off «не начислить дважды», зафиксирован для операторского разбора.

12.3. **Telegram Stars не верифицируется у провайдера** (платформа не предоставляет ботам проверку
Stars-платежей) — доверие: pre/successful коллыбэки + amount/owner-проверки + idempotent confirm.
Отклонённый/чужой `successful_payment` с иным charge-id не активируется и не логируется как
отдельный алерт — требует ручного разбора при расхождении.

12.4. **Heleket и Crypto Pay без webhook** (Heleket вообще) — обнаружение оплаты ограничено
периодичностью recovery (по умолчанию 60 c) и действиями пользователя; потерянный ответ создания
инвойса Crypto Pay восстанавливается только webhook'ом (если провайдер доставит `invoice_paid`)
или вручную через CLI.

