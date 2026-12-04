# Слабые места pytest-покрытия: database / handlers / remnawave_api / integrations

Документ фиксирует результат прогона pytest-coverage по четырём пакетам бота,
выбор трёх модулей с наименьшим покрытием (кандидаты ≥200 строк, без frontend
и тестов) и добавление mock-тестов, поднимающих покрытие выбранных модулей.

## Методика

Прогон (из корня репозитория, без сети; маркер `slow` исключён):

```bash
PYTHONPYCACHEPREFIX=/tmp/opencode/vpn-t009 \
  .venv/bin/python -m pytest \
  --cov=database --cov=handlers --cov=remnawave_api --cov=integrations \
  --cov-report=term-missing -q -m "not slow"
```

База: 1622 passed / 6 skipped / 1 deselected, TOTAL 3707 stmts / 684 miss / 82%.

Кандидаты ≥200 строк, отсортированные по покрытию (базовый прогон):

| Модуль | Stmts | Miss | Cover | Выбран |
|---|---|---|---|---|
| `handlers/user_callbacks.py` | 806 | 282 | 65% | да |
| `handlers/user_commands.py` | 477 | 127 | 73% | да |
| `remnawave_api/client.py` | 313 | 74 | 76% | да |
| `database/repositories/payments.py` | 178 | 23 | 87% | нет |
| `database/manager.py` | 634 | 49 | 92% | нет |

Меньше по покрытию, но не прошли фильтр ≥200 строк: `database/repositories/admin.py`
(59 stmts, 64%), `database/repositories/branches.py` (34 stmts, 74%).

## Добавленные тесты

| Файл | Тестов | Что накрывает |
|---|---|---|
| `tests/test_cov_user_callbacks.py` | 8 | main-menu/cancel-replace callbacks, список устройств, сбой замены ссылки, калькулятор (noop/show/maintenance), валидация `paymethod:*` и rejection-события заказа, free-активация успешного и неудачного заказа на реальной SQLite + моках `remna` |
| `tests/test_cov_user_commands.py` | 8 | `/paysupport`, `/start` (новый пользователь с рефкодом, существующий с промокодом + trial-оффер), error-пути `activate_promo`, кнопка устройств, продление и «Мой аккаунт» без подписки, `plain_promo_text` (promo-ввод, рефералы до покупки), guard-ветки reply-кнопок |
| `tests/test_cov_remnawave_client.py` | 8 | маскирование маршрутов и кодов ошибок в `_safe_route`/`_safe_error_code`, snake-casing и даты в `_object`, `replace_subscription_url` (нет домена/пользователя, повторный lookup), `get_user_devices`/`delete_user_device`, пагинация `get_all_users` (включая «no cursor progress»), conflict-fallback `create_or_renew_user` на фейковом `httpx.AsyncClient` |

Всего 24 теста. Ограничения: только моки (MagicMock/AsyncMock, фейковый
`httpx.AsyncClient`, реальная tmp-SQLite из `conftest`), без сети и живых
сервисов; существующие тесты и production-код не изменены.

## Покрытие до/после (выбранные модули)

| Модуль | Stmts | Miss до | Cover до | Miss после | Cover после |
|---|---|---|---|---|---|
| `handlers/user_callbacks.py` | 806 | 282 | 65% | 241 | 70% |
| `handlers/user_commands.py` | 477 | 127 | 73% | 46 | 90% |
| `remnawave_api/client.py` | 313 | 74 | 76% | 11 | 96% |
| **TOTAL (4 пакета)** | 3707 | 684 | 82% | 498 | 87% |

Полные прогоны: «до» — 1622 passed / 6 skipped / 381.79s; «после» — 1646 passed / 6 skipped / 378.41s (+24 теста, без регрессии).

## Намеренно не покрытые места и причины

### `handlers/user_callbacks.py`
- `handle_selection` (показ экрана заказа buy/renew) — дисплейный путь с
  полным набором промо/акций; цена и раскладка пересекаются с калькулятором,
  полный прогон требует матрицы моков `combined_promo_preview`/`apply_sale_discount`.
- Платёжные ветви `handle_payment_creation` для `cryptobot`/`heleket`/`telegram_stars`/`yookassa_tg`
  — требуют provider-моков (`create_invoice`, `quote_stars`, `funds_recipient`),
  это интеграционный слой services; покрыты локальные guard-ветки
  (maintenance, allowlist метода, missing tariff, создание free-заказа).
- `check_heleket_payment` / полный путь `check_crypto_payment` — требуют
  service-моков `process_succeeded_payment`/`expire_order_if_verified`;
  покрыты только «платёж не найден» guard-ветки.
- `telegram_successful_payment` — полный successful_payment с provider webhook.
- Реферальный бонус в free-активации (`apply_purchase_bonus`) — уже частично
  покрывается `tests/test_provisioning_observability.py`.

### `handlers/user_commands.py`
- Полный happy-path рефералов с QR (`btn_referrals` с кодом) — намеренно
  оставлен: требует реального реферального графа в SQLite; guard-ветки
  покрыты.
- `activate_trial` — покрывается существующим `tests/test_start_trial_regression.py`.
- Happy-path `promo_input`/`promo_button` — пересекается с существующими
  промо-тестами; покрыты error-ветки и dispatch.

### `remnawave_api/client.py`
- `main()` (демо-скрипт `__main__`) — не production-код, покрытие нецелесообразно.
- Валидация external squad (254–269) — покрывается
  `tests/test_provisioning_observability.py`; дублирование сознательно не добавлялось.
- Разбор тела ошибки в `_request` (56–71) — частично покрывается
  `tests/test_marzban_and_config.py`; новый FakeResponse накрывает success-путь.
