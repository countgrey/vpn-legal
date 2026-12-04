# Реферальная система: жизненный цикл

Собрано по состоянию кода (только чтение): `referral_reconciliation.py`,
`database/repositories/referrals.py`, `database/schema.py`, `admin/routers/webhooks.py`,
`handlers/user_commands.py`, `handlers/user_callbacks.py`, `admin/routers/users.py`,
`admin/routers/branches.py`, `admin/routers/react_admin/users.py`, `tasks/background.py`,
`REFERRAL_CONNECT_DURABILITY.md`, тесты `tests/test_referral_*` и
`tests/test_remnawave_webhook_decisions.py`.

См. также `docs/payment-flows.md` §7 (webhook Remnawave) и
`REFERRAL_CONNECT_DURABILITY.md` — формальный оговорочный текст о гарантиях
durability и правилах оператора.

---

## 1. Назначение и виды бонусов

Реферальная система связывает нового пользователя (реферал) с пригласившим
(реферер) по deep-link и начисляет бонусы в днях подписки по двум триггерам:

| Триггер | Кому | Настройка филиала | Дефолт |
|---|---|---|---|
| Первое подключение реферала к VPN | реферер | `referral_owner_connect_days` | `14` |
| Первое подключение реферала к VPN | реферал | `referral_invited_connect_days` | `0` |
| Первая покупка реферала | реферер | `referral_owner_purchase_days` | `30` |
| Первая покупка реферала | реферал | `referral_invited_purchase_days` | `0` |

Дополнительные ключи филиала:

| Ключ | Дефолт | Эффект |
|---|---|---|
| `referral_enabled` | `1` | `0` отключает бонусы: claim идёт через `claim_disabled_referral_connect` (журнал `disabled`), начислений нет, webhook отвечает `referral_disabled` |
| `referral_require_purchase` | `0` | `1`: ссылка/статистика в боте видны только после первой оплаты (`get_user_payments_total > 0`) |

Все шесть ключей редактируются в admin: legacy-страница `/admin/branch-referrals`
(`admin/routers/branches.py`, CSRF `branch_referrals_csrf`) и React API
`GET/POST /admin/api/v2/referrals` (`admin/routers/react_admin/operations.py`).

Начисление бонуса везде одинаково по форме: локальное продление подписки
(`db.add_or_update_subscription`, база `max(expires_at, now) + days`) +
remote-мутация Remnawave (`remna.create_or_renew_user` с `remnawave_tag` /
`external_squad_uuid` филиала **получателя**). Локальная запись всегда
сохраняется до remote-вызова.

---

## 2. Схема потока (текстом)

```
[1. ПРИВЯЗКА — /start]
  Реферер: кнопка «🎁 Рефералы» (handlers/user_commands.py, btn_referrals)
    → показывает users.referral_code (8 символов, secrets.token_hex(4).upper(),
      UNIQUE, генерируется в db.add_user при создании) и ссылку
      https://t.me/<bot_username>?start=<CODE>
  Новый пользователь нажимает ссылку → /start <CODE>
    (handlers/user_commands.py, cmd_start):
    • extract_code() принимает plain-код, «/promo CODE» и start-ссылку
    • код сначала проверяется как ПРОМОКОД (db.get_promo_code) — если это
      промо, привязка реферала не делается
    • иначе db.get_user_by_referral_code(code) → referred_by
    • db.add_user(..., referred_by) создаёт:
      users.referral_code, users.referred_by
      + строку referrals(referrer_id, referred_id, created_at)
    • привязка только для НОВЫХ пользователей: повторный /start с чужим кодом
      существующему пользователю ничего не создаёт

[2. ПЕРВОЕ ПОДКЛЮЧЕНИЕ — claim + connect-бонус]
  Основной путь — webhook Remnawave user.first_connected
  (admin/routers/webhooks.py, remnawave_webhook):
    • HMAC-SHA256 по X-Remnawave-Signature (два кандидата тела: raw и
      канонический JSON), секрет REMNA_WEBHOOK_SECRET; 401/400 при ошибке
    • user.first_connected / user_hwid_devices.added — единственные события
    • db.mark_trial_connected(referred.id, timestamp)
    • читаются настройки филиала ДО транзакции (гонка с изменением см. §7)
    • claim (durable, 1 транзакция BEGIN IMMEDIATE на чистом соединении):
        referral_enabled=1 → db.claim_enabled_referral_connect(referred_id,
          branch_id, owner_days, invited_days)
          → INSERT referral_connect_intents(referral_id,'webhook','needs_review')
          → INSERT referral_connect_enabled_details(branch_id, owner_days,
            invited_days)
          → UPDATE referrals SET vpn_connected=1 (только если строка одна и
            ещё не подключена; иначе — None или {'duplicate': True})
        referral_enabled=0 → db.claim_disabled_referral_connect(referred_id)
          → INSERT intents(...,'webhook','disabled'), vpn_connected=1, без
          деталей и без бонусов
    • результаты claim:
        None            → already_processed (повторный webhook / уже было)
        {'duplicate'}   → referral_ambiguous, БД не меняется, ручное
                          расследование
        {'referrer_id'} → дальше к начислению
    • grant: сначала рефереру owner_days, потом рефералу invited_days
      (локальная подписка + remna.create_or_renew_user); любой сбой/исключение
      remote → remote_grant_incomplete: НИКАКИХ повторных попыток, дальнейшие
      начисления прекращаются
    • ответ webhook (всегда HTTP 200 при claim'нутом событии):
        referral_processed  — успех, с owner_bonus_days/invited_bonus_days
        referral_needs_review — remote неопределён/не завершён; если бонус
          рефереру уже вернул remote, рефереру шлётся сообщение
          «Начисление бонуса требует проверки»
        referral_disabled   — программа выключена на филиале
        referral_ambiguous  — несколько referral-строк у пользователя
        already_processed   — строки нет или уже vpn_connected=1
  Fallback-пути (без durable intent, без гарантии exactly-once,
  используют общий атомарный claim mark_referral_connected_if_needed —
  одна UPDATE...RETURNING с count(*)=1):
    • «🔗 Моя ссылка» (legacy-кнопка, handlers/user_commands.py,
      legacy_link_button): только бонус РЕФЕРЕРУ за подключение
      (referral_owner_connect_days, дефолт 14) + уведомление
    • admin sync (admin/routers/users.py, _sync_users): для удалённых
      пользователей с firstConnectedAt/onlineAt → бонус только рефереру;
      устаревший remote-снапшот никогда не укорачивает более свежую
      локальную подписку
    • background sync (tasks/background.py, auto_sync_referral_connections,
      каждые 10 минут): users_waiting_for_referral_connection → remna.get_user
      → firstConnectedAt/onlineAt → бонусы ОБИМ (owner+invited, с проверкой
      referral_enabled) + уведомления

[3. ПЕРВАЯ ПОКУПКА — purchase-бонус]
  Успешный платёж (handlers/user_callbacks.py, путь process_succeeded_payment):
    после add_or_update_subscription и update_payment_status('succeeded'):
    • db.get_referral_by_referred_id(pay.user_id); если строка есть и
      bonus_given=0 → apply_purchase_bonus(рефереру, owner_days) и
      apply_purchase_bonus(рефералу, invited_days): локальная подписка
      + remna.create_or_renew_user
    • db.mark_referral_bonus_given(pay.user_id) — ставится, только если
      owner_days>0 или invited_days>0 (НЕ зависит от успеха remote!)
    • уведомления обоим («Реферал оплатил подписку...», «За покупку по
      реферальной ссылке...»)
  От connect-бонуса purchase-бонус не зависит: bonus_given и vpn_connected
  — независимые флаги.
```

---

## 3. Пайджинг/столбцы «payout» (статусы начислений)

Статусы начислений реферальных бонусов живут в трёх таблицах
(`database/schema.py`):

### `referrals`

| Столбец | Тип | Смысл |
|---|---|---|
| `id` | INTEGER PK | id строки реферации |
| `referrer_id` | INTEGER | кто пригласил (users.id) |
| `referred_id` | INTEGER | кто пришёл (users.id). **Уникальности по referred_id нет** — только `UNIQUE(referrer_id, referred_id)`; несколько строк на одного реферала возможно и приводит к `referral_ambiguous` |
| `vpn_connected` | INTEGER 0/1 | «первое подключение» уже claim'нуто (для connect-бонуса) |
| `bonus_given` | INTEGER 0/1 | purchase-бонус выдан (для первой покупки) |
| `created_at` | TEXT | время привязки |

### `referral_connect_intents` (durable-журнал намерений, только webhook)

| Столбец | Смысл |
|---|---|
| `referral_id` | PK, FK-ссылка на `referrals.id` |
| `source` | `'webhook'` |
| `outcome` | `CHECK IN ('disabled','needs_review')` — `needs_review` **навсегда**, даже при успешном начислении: это журнал намерений, а не результатов |
| `created_at` | дефолт CURRENT_TIMESTAMP |

### `referral_connect_enabled_details` (только при enabled-claim)

| Столбец | Смысл |
|---|---|
| `referral_id` | PK |
| `branch_id` | филиал, выбранный для операции |
| `owner_days` / `invited_days` | точные значения дней, зафиксированные до grant |

### Связанные колонки `users`

`referral_code TEXT UNIQUE` (своя ссылка), `referred_by INTEGER` (копирование
привязки из referrals).

### Отдельная система `payouts` (не реферальная!)

Таблицы `payouts` / `payout_requests` — выплаты центра филиалам за баланс
(status `paid`, отмена через `cancelled_at/cancelled_by`, idempotency по
`request_key`). К реферальным бонусам отношения не имеют; здесь упоминается,
чтобы не путать с `bonus_given`.

---

## 4. Reconciliation (сверка): `referral_reconciliation.py`

CLI: `python referral_reconciliation.py ПУТЬ_К_SQLITE`.

* Открывает базу строго read-only (`?mode=ro`), **никогда не изменяет и не
  повторяет** операции (docstring: «Read-only inventory of webhook referral
  claims; never changes or retries them»).
* Выводит JSON: все строки `referral_connect_intents` с LEFT JOIN на
  `referrals` и `referral_connect_enabled_details`
  (referral_id, source, outcome, created_at, referrer_id, referred_id,
  vpn_connected, branch_id, owner_days, invited_days).
* Статусы вывода:
  | Статус | Значение |
  |---|---|
  | `ok` | полный отчёт доступен |
  | `legacy_no_journal` | таблицы `referral_connect_intents` нет — поддержка полного отчёта отсутствует, **не** означает, что начислений не было |
  | `journal_without_enabled_details` | есть журнал, нет `referral_connect_enabled_details` |
* Правила оператора (из `REFERRAL_CONNECT_DURABILITY.md`):
  - отсутствие строки НЕ доказывает отсутствие начисления;
  - для каждой `needs_review` — вручную сопоставить подписки, remote-состояние
    и другие журналы;
  - НЕ отправлять повтор и НЕ менять claim по отчёту: без remote CAS/idempotency
    повтор может дублировать начисление или затереть продление;
  - вывод содержит ID пользователей — защитить.

---

## 5. Уведомления и изоляция (коммит c6491e33 «isolate referral webhook notifications», 2026-11-21)

Что было до: все уведомления одного webhook-ответа ходили через **один**
`branch_bot` (bot_token филиала реферала), и сбой/отсутствие бота влияли на
весь цикл уведомлений; при частичном успехе (needs_review) уведомлений вообще
не было.

Что стало (в `admin/routers/webhooks.py`):

1. **Бот филиала получателя.** Каждое уведомление создаёт собственный
   `Bot(token=target_branch['bot_token'])` по `db.get_branch(target.branch_id)`
   — реферер и реферал могут быть в разных филиалах, каждый получает
   сообщение от своего бота. `branch_bot` для устройства создаётся только для
   `user_hwid_devices.added`.
2. **Независимые try/except на каждое уведомление.** Ошибка конструктора
   `Bot(...)`, `send_message` или `session.close` логируется
   (`Could not send referral bonus notification` / `Could not close referral
   notification bot`), метрика `incomplete` может быть поставлена, но:
   - не прерывает отправку второму получателю;
   - не меняет результат webhook (`referral_processed` остаётся);
   - не запускает повторное начисление.
3. **Раздельное «требует проверки».** При `referral_needs_review`, если
   remote-бонус рефереру уже вернулся (`owner_returned`), рефереру отдельно
   шлётся «Ваш реферал подключился. Начисление бонуса требует проверки.» —
   тоже в изолированном try/except по боту **филиала реферера**.
4. Уведомления об успехе: рефереру «Реферал подключился. Вам начислено
   +N дней.», рефералу «За регистрацию по ссылке начислено +N дней.»
   (только если `days > 0`).

Покрытие: `tests/test_remnawave_webhook_decisions.py::
test_referral_notifications_are_independent_without_regrant` (файлы
`constructor`/`send`/`close` × боты обоих филиалов; проверяет, что результат
`referral_processed`, повторный вызов — `already_processed`, remote-вызовов
ровно два и уведомления не дублируются).

---

## 6. Таблица статусов/результатов webhook

| Результат | HTTP | Когда | Бонусы | Метрика |
|---|---|---|---|---|
| `referral_processed` | 200 | claim + оба remote-grant вернулись (или дни=0) | выданы | `referral_processed` |
| `referral_needs_review` | 200 | remote неопределён/исключение/нет реферера при owner_days>0 | частично или нет; **повторов нет** | `referral_incomplete`, `incomplete=True` |
| `referral_disabled` | 200 | `referral_enabled=0` (claim `disabled` уже зафиксирован) | нет | `referral_disabled` |
| `referral_ambiguous` | 200 | >1 строки referrals у пользователя | нет, БД не меняется | `incomplete=True` |
| `already_processed` | 200 | повтор: строки нет или `vpn_connected=1` | нет | `already_processed` |
| `user_not_found` | 200 | marzban-username не найден локально | — | `user_not_found` |
| 401 `invalid signature` / 400 `invalid json` / `webhook_secret_not_configured` | 401/400 | не прошли проверки входа | — | `signature_*` / `invalid_json` |

Важно: `referral_needs_review`, `already_processed`, `referral_ambiguous` —
это **не** подтверждение успеха предыдущего начисления и не повод для
повтора.

---

## 7. Edge-cases и их покрытие тестами

### Дубли строк referrals (нет UNIQUE по referred_id)
* Webhook: `{'duplicate'}` → `referral_ambiguous`, без claim и начислений,
  данные не меняются.
* Все остальные claim-пути (admin sync, background sync, legacy link, прямой
  `mark_referral_vpn_connected`) используют `UPDATE ... WHERE count(*)=1` →
  неоднозначные строки молча пропускаются; durable intent не создаётся и
  exactly-once гарантии нет.
* Гонка: новая вставка дубликата сериализуется SQLite-записью до claim, но
  вставка дубликата ПОСЛЕ успешного claim не запрещается и уже выполненные
  эффекты не отменяются.
* Тесты: `tests/test_referral_enabled_durable.py::
  test_duplicate_referred_id_fails_closed`,
  `::test_ambiguous_webhook_then_all_shared_and_direct_claims_fail_closed`,
  `::test_inflight_duplicate_insert_serializes_before_claim`;
  `tests/test_remnawave_webhook_decisions.py::
  test_success_notifies_and_ambiguous_does_not_grant`.

### Гонки и конкурентные claim
* Два конкурентных соединения: ровно один выигрывает (UPDATE-сериализация).
  Тест: `tests/test_referral_claim_sqlite.py::test_claim_competing_connections`.
* Гонка с изменением настроек: настройки читаются ДО `BEGIN IMMEDIATE`,
  транзакция может успеть «закрыться» после изменения — осознанная
  неатомарность (REFERRAL_CONNECT_DURABILITY.md).
* Commit lock / write lock: `claim_*` бросают `RuntimeError` при занятой
  записи; после явного rollback повтор допустим (и не дублирует бонус).
  Тесты: `tests/test_referral_claim_sqlite.py::
  test_claim_commit_locked_raises_and_explicit_rollback_allows_retry`,
  `::test_admin_claim_write_lock_no_bonus_then_retry_after_rollback`.
* Claim внутри чужой транзакции вызывающего кода: `RuntimeError`, без commit
  и без rollback транзакции вызывающего.
  Тест: `tests/test_referral_enabled_durable.py::
  test_claim_refuses_caller_transaction_without_commit_or_rollback`.

### Отмены, повторы, потерянные ответы
* Повторный webhook после claim → `already_processed`, начислений нет.
  Тесты: `tests/test_remnawave_webhook_decisions.py::
  test_database_failure_and_repeated_event`,
  `test_referral_notifications_are_independent_without_regrant` (второй
  вызов), `tests/test_referral_claim_sqlite.py::
  test_admin_claim_repeat_and_partial_failure`.
* Remote-эффект применён, но ответ потерян → `needs_review`, **автоматического
  повтора нет** (повтор мог бы дублировать).
  Тесты: `tests/test_referral_claim_sqlite.py::
  test_sync_remote_applied_but_response_lost_does_not_retry`;
  `tests/test_referral_connect_metrics.py::
  test_sync_lost_remote_response_leaves_claimed_bonus_without_retry`;
  `tests/test_remnawave_webhook_decisions.py::
  test_uncertain_grant_suppresses_all_confirmations_and_duplicate`.
* Исключение в grant трактуется как «возможно успешно» — ретрая нет.
  Тест: `tests/test_remnawave_webhook_decisions.py::
  test_grant_exception_never_logs_provider_secret` (также: секреты не в логах).
* Cancel (отмена запроса) → `CancelledError` распространяется вызывающему
  коду, без confirmations и без replay.
  Тест: `tests/test_remnawave_webhook_decisions.py::
  test_cancel_propagates_without_confirmation_or_replay`.
* Crash между intent и claim → полный rollback обеих записей.
  Тесты: `tests/test_referral_enabled_durable.py::
  test_failure_between_intent_and_claim_rolls_back`,
  `tests/test_referral_disabled_durable.py::
  test_failure_rolls_back_claim_and_intent`.
* Crash ПОСЛЕ claim (бонусы не выданы) → строка `needs_review` видна в
  reconciliation, backfill истории нет.
  Тесты: `tests/test_referral_enabled_durable.py::
  test_duplicate_and_crash_after_claim_are_visible`,
  `tests/test_referral_disabled_durable.py::
  test_concurrent_claim_and_historical_no_backfill`.
* Реферер удалён при owner_days>0 → `referral_incomplete`/needs_review.
  Тест: `tests/test_remnawave_webhook_decisions.py::
  test_missing_referrer_is_incomplete`.
* Бонус рефереру удалён, бонус рефералу нет → начисления прекращаются,
  рефереру «требует проверки», рефералу ничего.
  Тест: `tests/test_remnawave_webhook_decisions.py::
  test_uncertain_grant_suppresses_all_confirmations_and_duplicate`.

### Legacy-пути и reconciliation
* Прямой legacy `mark_referral_connected_if_needed` при успехе возвращает
  None повторно (повторных бонусов нет).
  Тест: `tests/test_referral_enabled_durable.py::
  test_direct_legacy_mark_returns_none_on_success`.
* Reconciliation read-only, без backfill.
  Тест: `tests/test_referral_enabled_durable.py::
  test_legacy_inventory_is_read_only_and_no_backfill`.
* Admin sync: устаревший remote-снапшот не укорачивает свежую локальную
  подписку (комментарий в `admin/routers/users.py`, §«stale snapshot»).
  Тесты: `tests/test_referral_claim_sqlite.py::
  test_admin_claim_repeat_and_partial_failure` (сценарии after_claim/remote),
  `tests/test_referral_connect_metrics.py::
  test_admin_sync_real_repository_dict_reaches_bonus`.

### Настройки и вход
* Реферальный код, совпадающий с промокодом, трактуется как промокод
  (`cmd_start` проверяет `get_promo_code` первым). Тест:
  `tests/test_react_referrals.py::test_referrals_v2_settings_reach_first_connect_webhook`
  (взаимодействие настроек с webhook) + логика `cmd_start`.
* `referral_require_purchase=1` скрывает ссылку до первой покупки
  (handlers/user_commands.py, `btn_referrals` и кнопка меню).
  Тест: `tests/test_react_referrals.py::test_referral_purchase_gate_signed_update_reaches_reply_handler`.
* Purchase-бонусы попадают в synthetic payment-путь и в первую
  first-connection-webhook-настройку:
  `tests/test_react_referrals.py::test_referral_purchase_settings_reach_synthetic_payment`,
  `::test_referrals_v2_settings_reach_first_connect_webhook`.
* Admin CSRF (legacy-форма и React): `tests/test_legacy_referrals_csrf.py`,
  `tests/test_react_referrals.py::test_referrals_scope_csrf_and_validation`,
  `::test_referrals_reject_stale_context_without_writes`.
* Метрики путей (legacy_link/admin_sync/background):
  `tests/test_referral_connect_metrics.py`,
  `tests/test_referral_background_metrics.py` (включая отказ
  телеметрии, не меняющий обработку, и cancellation-идентичность).

---

## 8. Где что лежит

| Файл | Роль |
|---|---|
| `handlers/user_commands.py` | `/start` (привязка), `btn_referrals` (ссылка/статистика), legacy-кнопка «🔗 Моя ссылка» |
| `database/manager.py` (`add_user`) | генерация `referral_code`, вставка строки referrals |
| `database/repositories/referrals.py` | все claim-методы и статусные UPDATE |
| `database/schema.py` | таблицы `referrals`, `referral_connect_intents`, `referral_connect_enabled_details` |
| `admin/routers/webhooks.py` | durable-путь: claim + grant + уведомления (изоляция c6491e33) |
| `admin/routers/users.py` | admin sync (fallback claim) |
| `tasks/background.py` | `auto_sync_referral_connections` (10 мин, fallback claim) |
| `handlers/user_callbacks.py` | purchase-бонус в success-платеже |
| `admin/routers/branches.py`, `admin/routers/react_admin/operations.py` | настройки филиала (legacy + React) |
| `admin/routers/react_admin/users.py` | `GET /admin/api/v2/users/{id}/activity` (invited/referrer) |
| `referral_reconciliation.py` | read-only сверка |
| `REFERRAL_CONNECT_DURABILITY.md` | гарантии/ограничения durability, правила оператора |

### Тестовые файлы
`tests/test_referral_claim_sqlite.py`, `test_referral_connect_metrics.py`,
`test_referral_background_metrics.py`, `test_referral_enabled_durable.py`,
`test_referral_disabled_durable.py`, `test_remnawave_webhook_decisions.py`,
`test_react_referrals.py`, `test_legacy_referrals_csrf.py`.
