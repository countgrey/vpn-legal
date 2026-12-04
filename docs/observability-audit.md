# Аудит наблюдаемости: сверка метрик кода с документами

Срез на текущем состоянии репозитория. Метод: полный перечисление production-определений Prometheus-метрик (`Counter`/`Histogram`/`Gauge`/`GaugeMetricFamily`) во всех нетестовых `.py` файлах, затем построчная сверка с шестью документами `docs/observability-*.md`, `monitoring/rules.yml` и `monitoring/grafana/dashboards/vpn.json`.

Границы:

* В инвентарь входят только метрики, регистрируемые в дефолтном process-local реестре `prometheus_client` в production-коде: **61 метрика в 14 файлах**.
* Исключены метрики из тестов с кастомными реестрами: `test_completed`/`test_success` (`tests/test_background_heartbeat.py:17-18`), `test_unrelated_transaction_canary` (`tests/test_sqlite_transaction_metrics.py:37`).
* `observability.py` не определяет Prometheus-метрик (SQLite event store, spans, retention); учитывается только как носитель записей `vpn_instrumented_operations_*` через `metrics.operation` (L201, L206, L245, L252).
* Мониторинг opt-in: `MONITORING_ENABLED` выключен по умолчанию (`monitoring_config.py`), endpoint `/metrics` — `admin/app.py:54-60`, доступ только с loopback или по `METRICS_BEARER_TOKEN`.
* Сверялись документы: `observability-prometheus.md`, `observability-readiness.md`, `observability-migration.md`, `observability-retention.md`, `observability-coverage.md`, `observability-critical-paths.md` (429 строк суммарно).

## 1. Полный список метрик в коде (61)

Обозначения типов: C — Counter, H — Histogram, G — Gauge, GMF — GaugeMetricFamily (динамический коллектор `Resources`, `metrics.py:317-335`, значения выдаются при scrape).

### metrics.py (39)

| Метрика | Тип | Определение |
|---|---|---|
| `vpn_http_requests_total` | C | `metrics.py:17` |
| `vpn_http_request_duration_seconds` | H | `metrics.py:18` |
| `vpn_telegram_updates_total` | C | `metrics.py:19` |
| `vpn_telegram_update_duration_seconds` | H | `metrics.py:20` |
| `vpn_instrumented_operations_total` | C | `metrics.py:21` |
| `vpn_instrumented_operation_duration_seconds` | H | `metrics.py:22` |
| `vpn_telegram_api_requests_total` | C | `metrics.py:23` |
| `vpn_telegram_api_request_duration_seconds` | H | `metrics.py:24` |
| `vpn_telegram_polling_requests_total` | C | `metrics.py:25` |
| `vpn_telegram_polling_request_duration_seconds` | H | `metrics.py:26` |
| `vpn_admin_broadcasts_total` | C | `metrics.py:30` |
| `vpn_admin_broadcast_delivery_attempts_total` | C | `metrics.py:34` |
| `vpn_database_query_duration_seconds` | H | `metrics.py:53` |
| `vpn_database_query_errors_total` | C | `metrics.py:54` |
| `vpn_database_busy_locked_total` | C | `metrics.py:55` |
| `vpn_database_connection_duration_seconds` | H | `metrics.py:56` |
| `vpn_database_connection_errors_total` | C | `metrics.py:57` |
| `vpn_database_transaction_duration_seconds` | H | `metrics.py:58` |
| `vpn_database_transaction_calls_total` | C | `metrics.py:59` |
| `vpn_database_foreign_keys_setup_calls_total` | C | `metrics.py:60` |
| `vpn_database_foreign_keys_setup_duration_seconds` | H | `metrics.py:61` |
| `vpn_background_task_running` | G | `metrics.py:66` |
| `vpn_background_task_exits_total` | C | `metrics.py:67` |
| `vpn_background_caught_failures_total` | C | `metrics.py:68` |
| `vpn_trace_correlation_dropped_total` | C | `metrics.py:69` |
| `vpn_payment_webhook_scenarios_total` | C | `metrics.py:72` |
| `vpn_payment_webhook_scenario_duration_seconds` | H | `metrics.py:73` |
| `vpn_payment_stage_total` | C | `metrics.py:74` |
| `vpn_payment_stage_duration_seconds` | H | `metrics.py:75` |
| `vpn_post_payment_stage_total` | C | `metrics.py:76` |
| `vpn_background_iterations_total` | C | `metrics.py:108` |
| `vpn_background_iteration_duration_seconds` | H | `metrics.py:109` |
| `vpn_background_iteration_last_completed_timestamp_seconds` | G | `metrics.py:110` |
| `vpn_background_iteration_last_success_timestamp_seconds` | G | `metrics.py:111` |
| `vpn_process_resident_memory_bytes` | GMF | `metrics.py:324` |
| `vpn_process_threads` | GMF | `metrics.py:325` |
| `vpn_process_cpu_seconds_total` | GMF | `metrics.py:326` |
| `vpn_disk_free_bytes` | GMF | `metrics.py:327` |
| `vpn_disk_total_bytes` | GMF | `metrics.py:328` |

### Спутниковые модули (22)

| Метрика | Тип | Определение |
|---|---|---|
| `vpn_admin_payout_record_attempts_total` | C | `admin/payout_metrics.py:9` |
| `vpn_remnawave_webhook_decisions_total` | C | `admin/routers/remnawave_metrics.py:11` |
| `vpn_remnawave_device_notification_events_total` | C | `admin/routers/remnawave_metrics.py:22` |
| `vpn_trial_activation_total` | C | `handlers/trial_metrics.py:10` |
| `vpn_user_payment_check_events_total` | C | `handlers/payment_check_metrics.py:5` |
| `vpn_user_device_delete_events_total` | C | `handlers/device_delete_metrics.py:5` |
| `vpn_promo_extend_events_total` | C | `handlers/promo_extend_metrics.py:5` |
| `vpn_provisioning_outcomes_total` | C | `remnawave_api/provisioning_observability.py:12` |
| `vpn_provisioning_duration_seconds` | H | `remnawave_api/provisioning_observability.py:13` |
| `vpn_free_activation_outcomes_total` | C | `remnawave_api/provisioning_observability.py:14` |
| `vpn_free_activation_duration_seconds` | H | `remnawave_api/provisioning_observability.py:15` |
| `vpn_free_activation_notification_failures_total` | C | `remnawave_api/provisioning_observability.py:18` |
| `vpn_referral_sync_outcomes_total` | C | `tasks/referral_sync_metrics.py:10` |
| `vpn_expiration_notification_events_total` | C | `tasks/expiration_metrics.py:10` |
| `vpn_payment_recovery_outcomes_total` | C | `tasks/recovery_metrics.py:19` |
| `vpn_payment_recovery_backlog` | G | `tasks/recovery_metrics.py:27` |
| `vpn_payment_recovery_backlog_invalid_timestamps` | G | `tasks/recovery_metrics.py:28` |
| `vpn_payment_recovery_backlog_snapshot_timestamp_seconds` | G | `tasks/recovery_metrics.py:29` |
| `vpn_payment_recovery_backlog_read_errors_total` | C | `tasks/recovery_metrics.py:30` |
| `vpn_referral_connect_bonus_events_total` | C | `services/referral_metrics.py:9` |
| `vpn_bot_order_creation_events_total` | C | `services/order_creation_metrics.py:10` |
| `vpn_orders_total` | C | `services/order_metrics.py:5` |

## 2. Сверка с документами

### 2.1. В коде, но не описаны ни в одном из шести документов (12)

| Метрика | Тип | Определение | Где используется (важно: часть — в alert'ах) |
|---|---|---|---|
| `vpn_telegram_api_request_duration_seconds` | H | `metrics.py:24` | `bot/instrumentation.py:16`; Grafana-панель |
| `vpn_telegram_polling_requests_total` | C | `metrics.py:25` | `bot/instrumentation.py`; **alert `VpnTelegramPollingErrors`** (`monitoring/rules.yml:106-111`) |
| `vpn_telegram_polling_request_duration_seconds` | H | `metrics.py:26` | `bot/instrumentation.py`; Grafana-панель |
| `vpn_database_query_duration_seconds` | H | `metrics.py:53` | `database/connection.py:29`; Grafana-панель |
| `vpn_database_query_errors_total` | C | `metrics.py:54` | `database/connection.py:29`; **alert `VpnDatabaseQueryErrors`** (`rules.yml:24-29`) |
| `vpn_database_busy_locked_total` | C | `metrics.py:55` | `database/connection.py:29`; **alert `VpnDatabaseBusyLocked`** (`rules.yml:30-35`) |
| `vpn_database_connection_duration_seconds` | H | `metrics.py:56` | `database/connection.py:117` |
| `vpn_database_connection_errors_total` | C | `metrics.py:57` | `database/connection.py:117` |
| `vpn_background_caught_failures_total` | C | `metrics.py:68` | `main.py:64,68` (polling), `tasks/background.py:43,55` (admin-server); **alert `VpnBackgroundCaughtFailures`** (`rules.yml:94-99`) |
| `vpn_referral_sync_outcomes_total` | C | `tasks/referral_sync_metrics.py:10` | `tasks/background.py:162-189`; Grafana-панель |
| `vpn_referral_connect_bonus_events_total` | C | `services/referral_metrics.py:9` | `handlers/user_commands.py:474,484` (legacy_link), `admin/routers/users.py:311,313` (admin_sync) |
| `vpn_orders_total` | C | `services/order_metrics.py:5` | `admin/routers/react_admin/operations.py:761-776` (create_react_sale), `admin/routers/users.py:196-229` (save_branch_sale), `services/payment_webhook.py:130` (_activate_verified_payment) |

Из 12 четыре метрики (`vpn_telegram_polling_requests_total`, `vpn_database_query_errors_total`, `vpn_database_busy_locked_total`, `vpn_background_caught_failures_total`) являются основой готовых alert'ов в `monitoring/rules.yml` — их семантика (значения labels, пороги) нигде в шести документах не описана. `vpn_orders_total` (задача 093) — осознанно без отдельной секции в шести документах: это процесс-локальный best-effort счётчик границ «создание заказа-акции / подтверждение оплаты», семантика labels зафиксирована в `tests/test_orders_metrics.py` и `tests/test_metrics_series.py`.

### 2.2. В документах, но отсутствуют в коде (0)

Каждое имя метрики, встречающееся в шести документах (46 уникальных имён с точными упоминаниями + 3 семейства-вайлкода, добавляющих ещё 3 коллекторные метрики `vpn_process_*`), разрешается в существующую метрику кода. «Фантомных» метрик в доках нет.

Нюанс: `observability-prometheus.md:27` документирует семейство `vpn_instrumented_operations_*` — вайлкод покрывает только `vpn_instrumented_operations_total`; `vpn_instrumented_operation_duration_seconds` (ед. число, `metrics.py:22`) в это семейство не попадает и задокументирована точным именем лишь в `observability-critical-paths.md:32`. Семейства `vpn_process_*` и `vpn_disk_*` (`observability-prometheus.md:33`) покрывают все 5 коллекторных метрик `Resources`.

## 3. Таблица «метрика → где описана / используется»

Документы: **prom** — `observability-prometheus.md`, **read** — `observability-readiness.md`, **cov** — `observability-coverage.md`, **crit** — `observability-critical-paths.md`, **mig** — `observability-migration.md`, **ret** — `observability-retention.md`. В колонке «доки» указаны строки упоминаний.

| Метрика | Доки | Где записывается (call sites) | rules.yml | Grafana | Тесты (из `read:78` и bundle) |
|---|---|---|---|---|---|
| `vpn_http_requests_total` | prom:25, read:28, cov:7, crit:30 | `admin/app.py:54-98` (middleware) | — | да | test_prometheus_metrics |
| `vpn_http_request_duration_seconds` | prom:25, read:28, crit:30 | `admin/app.py` | — | да | test_prometheus_metrics |
| `vpn_telegram_updates_total` | prom:26 | `bot/runtime.py:43,50` | — | да | test_prometheus_metrics |
| `vpn_telegram_update_duration_seconds` | prom:26 | `bot/runtime.py` | — | — | test_prometheus_metrics |
| `vpn_instrumented_operations_total` | prom:27 (сем.), crit:32 | `observability.py:201,206,245,252` через `span`/`sync_span`/`best_effort_span`/`observe_async_call`/`instrument_database` (allowlist `database/manager.py:1176-1195`, `utils/helpers.py`, `remnawave_api/client.py`, `services/payment_webhook.py`, `admin/routers/webhooks.py`) | — | да | test_prometheus_metrics |
| `vpn_instrumented_operation_duration_seconds` | crit:32 | см. предыдущую строку | — | — | test_prometheus_metrics |
| `vpn_telegram_api_requests_total` | crit:40 | `bot/instrumentation.py:15,21,24` | VpnTelegramApiErrors (100) | да | test_prometheus_metrics |
| `vpn_telegram_api_request_duration_seconds` | — | `bot/instrumentation.py:16` | — | да | test_prometheus_metrics |
| `vpn_telegram_polling_requests_total` | — | `bot/instrumentation.py` (getUpdates) | VpnTelegramPollingErrors (106) | да | test_prometheus_metrics |
| `vpn_telegram_polling_request_duration_seconds` | — | `bot/instrumentation.py` | — | да | test_prometheus_metrics |
| `vpn_admin_broadcasts_total` | cov:50, read:40 | `admin/routers/notifications.py:271`, `admin/routers/react_admin/operations.py:148` | — | да | test_admin_broadcast_metrics, test_broadcast_metrics_privacy |
| `vpn_admin_broadcast_delivery_attempts_total` | cov:50, read:40 | `admin/routers/notifications.py:296-303` | — | да | test_admin_broadcast_metrics |
| `vpn_database_query_duration_seconds` | — | `database/connection.py:29` | — | да | test_sqlite_fetch_metrics |
| `vpn_database_query_errors_total` | — | `database/connection.py:29` | VpnDatabaseQueryErrors (24) | да | test_sqlite_fetch_metrics |
| `vpn_database_busy_locked_total` | — | `database/connection.py:29` | VpnDatabaseBusyLocked (30) | да | test_sqlite_fetch_metrics |
| `vpn_database_connection_duration_seconds` | — | `database/connection.py:117` | — | — | — |
| `vpn_database_connection_errors_total` | — | `database/connection.py:117` | — | — | — |
| `vpn_database_transaction_duration_seconds` | cov:14 | `database/connection.py:86` | — | да | test_sqlite_transaction_metrics |
| `vpn_database_transaction_calls_total` | cov:14, read:36 | `database/connection.py:86` | — | да | test_sqlite_transaction_metrics |
| `vpn_database_foreign_keys_setup_calls_total` | cov:23 | `database/connection.py:97` | — | да | test_sqlite_transaction_metrics |
| `vpn_database_foreign_keys_setup_duration_seconds` | cov:23 | `database/connection.py:97` | — | да | test_sqlite_transaction_metrics |
| `vpn_background_task_running` | prom:31,51, crit:36,73 | `main.py:22,35` | VpnBackgroundTaskStopped (36), VpnBackgroundTaskStalled (49), VpnBackgroundTaskHeartbeatMissing (59) | да | test_prometheus_metrics |
| `vpn_background_task_exits_total` | prom:31, crit:36 | `main.py:36` | — | — | test_prometheus_metrics |
| `vpn_background_caught_failures_total` | — | `main.py:64,68`, `tasks/background.py:43,55` | VpnBackgroundCaughtFailures (94) | да | test_prometheus_metrics |
| `vpn_trace_correlation_dropped_total` | cov:15, read:37, mig:19,29 | `trace_correlation.py:39` (`_dropped`: L64,73,76,91,99,109,117,123,174; причины `queue_full`, `database`, `shutdown`, `schema`, `worker`) | VpnTraceCorrelationDropped (168) | да | test_trace_correlation_contract |
| `vpn_payment_webhook_scenarios_total` | crit:31, read:31 | `services/payment_webhook.py:77` (scenario `payment`), `admin/routers/webhooks.py:94` (scenarios yookassa/remnawave webhook) | VpnScenarioErrors (112) | да | test_payment_webhook_observability |
| `vpn_payment_webhook_scenario_duration_seconds` | crit:31 | те же call sites (парный с counter'ом) | — | — | test_payment_webhook_observability |
| `vpn_payment_stage_total` | crit:33,45,74, read:31 | `services/payment_webhook.py:121,136,145,149,232,319,329` (stages: verification, claim, activation, post_activation, referral_notification, invoice_cleanup) | VpnPaymentStageErrors (119) | да | test_payment_webhook_observability |
| `vpn_payment_stage_duration_seconds` | crit:33,45 | `services/payment_webhook.py` | — | — | test_payment_webhook_observability |
| `vpn_post_payment_stage_total` | crit:39,65, read:31 | `services/payment_webhook.py:35-47,250,263,290` (stages: promo_finalize, referral_owner, referral_invited, referral_finalize) | VpnPostPaymentStageFailures (161) | да | test_payment_webhook_observability |
| `vpn_background_iterations_total` | prom:31,55, crit:36 | `tasks/background.py:81,154` + цикл recovery (`metrics.background_iteration`) | VpnBackgroundIterationFailures (88) | да | test_prometheus_metrics |
| `vpn_background_iteration_duration_seconds` | prom:31, crit:36 | `tasks/background.py` | — | — | test_prometheus_metrics |
| `vpn_background_iteration_last_completed_timestamp_seconds` | prom:32 | `tasks/background.py` | VpnBackgroundTaskStalled (45-47, пороги 93600/1200/7200 с по трём task), VpnBackgroundTaskHeartbeatMissing (59-70) | — | test_prometheus_metrics |
| `vpn_background_iteration_last_success_timestamp_seconds` | prom:32 | `tasks/background.py` | VpnReferralSyncStale (80) | да | test_prometheus_metrics |
| `vpn_process_resident_memory_bytes` | prom:33 (сем.) | `metrics.py:317-335` (при scrape) | — | да | test_prometheus_metrics |
| `vpn_process_threads` | prom:33 (сем.) | `metrics.py:317-335` | — | — | test_prometheus_metrics |
| `vpn_process_cpu_seconds_total` | prom:33 (сем.) | `metrics.py:317-335` | — | да | test_prometheus_metrics |
| `vpn_disk_free_bytes` | prom:33 (сем.), 47 | `metrics.py:317-335` | VpnDatabaseDiskLow (18) | да | test_prometheus_metrics |
| `vpn_disk_total_bytes` | prom:33 (сем.), 47 | `metrics.py:317-335` | VpnDatabaseDiskLow (18) | да | test_prometheus_metrics |
| `vpn_admin_payout_record_attempts_total` | cov:49, read:39 | `admin/routers/payments.py:162-172` | — | да | test_admin_payout_metrics |
| `vpn_remnawave_webhook_decisions_total` | cov:11, crit:38,64, read:33 | `admin/routers/webhooks.py:43-90` | VpnRemnawaveWebhookFailures (154) | да | test_remnawave_webhook_decisions |
| `vpn_remnawave_device_notification_events_total` | cov:33 | `admin/routers/webhooks.py:48,55` (`record_device`) | — | да | test_monitoring_bundle |
| `vpn_trial_activation_total` | prom:28, cov:10,45, read:32 | `handlers/user_callbacks.py:165-193`, `handlers/user_commands.py:126-154` | — | да | test_trial_metrics |
| `vpn_user_payment_check_events_total` | cov:25 | `handlers/user_callbacks.py:1018-1052` | — | да | test_monitoring_bundle |
| `vpn_user_device_delete_events_total` | cov:47 | `handlers/user_callbacks.py:144-161` | — | да | test_monitoring_bundle |
| `vpn_promo_extend_events_total` | cov:31 | `handlers/user_commands.py:199-229` | — | да | test_monitoring_bundle |
| `vpn_provisioning_outcomes_total` | crit:34,85, read:34 | `remnawave_api/client.py:233` (`provisioning()`) | VpnProvisioningFailures (133) | да | test_provisioning_observability |
| `vpn_provisioning_duration_seconds` | crit:34 | `remnawave_api/client.py` | — | — | test_provisioning_observability |
| `vpn_free_activation_outcomes_total` | crit:35,85, read:32 | `remnawave_api/provisioning_observability.py:78-116` | VpnFreeActivationFailures (126) | да | test_provisioning_observability |
| `vpn_free_activation_duration_seconds` | crit:35 | `remnawave_api/provisioning_observability.py` | — | — | test_provisioning_observability |
| `vpn_free_activation_notification_failures_total` | crit:40,77 | `remnawave_api/provisioning_observability.py:57` | VpnFreeReferralNotificationFailures (140) | да | test_provisioning_observability |
| `vpn_referral_sync_outcomes_total` | — | `tasks/background.py:162-189` | — | да | test_monitoring_bundle |
| `vpn_expiration_notification_events_total` | cov:29 | `tasks/background.py:101-140` | — | да | — |
| `vpn_payment_recovery_outcomes_total` | crit:37,63, read:35 | `tasks/background.py:241` (`recovery_metrics.record`) | VpnPaymentRecoveryFailures (147) | да | test_payment_recovery_metrics |
| `vpn_payment_recovery_backlog` | cov:37 | `tasks/background.py:267` (`snapshot`) | — | да | test_payment_recovery_metrics |
| `vpn_payment_recovery_backlog_invalid_timestamps` | cov:37 | `tasks/background.py:267` | — | да | test_payment_recovery_metrics |
| `vpn_payment_recovery_backlog_snapshot_timestamp_seconds` | cov:37 | `tasks/background.py:267` | — | да | test_payment_recovery_metrics |
| `vpn_payment_recovery_backlog_read_errors_total` | cov:37 | `tasks/background.py:265` (`unavailable`) | — | да | test_payment_recovery_metrics |
| `vpn_referral_connect_bonus_events_total` | — | `handlers/user_commands.py:474,484`, `admin/routers/users.py:311,313` | — | — | test_referral_connect_metrics |
| `vpn_bot_order_creation_events_total` | prom:29, cov:46, read:30 | `handlers/user_callbacks.py:603-864` | — | да | test_bot_order_creation_metrics |
| `vpn_orders_total` | — (задача 093) | `admin/routers/react_admin/operations.py:761-776` (create_react_sale), `admin/routers/users.py:196-229` (save_branch_sale), `services/payment_webhook.py:130` (_activate_verified_payment) | — | — | test_orders_metrics, test_metrics_series |

`observability-retention.md` (25 строк) метрики не содержит — документ о retention SQLite event store, не о Prometheus. `test_monitoring_bundle.py:67-74` статически сверяет список метрик и файлов-модулей с бандлом мониторинга.

## 4. Расхождения

1. **12 метрик без описания** (раздел 2.1). Четыре из них — основа готовых alert'ов; оператор, читая правила из `rules.yml`, не находит семантики labels и поведенческих границ этих метрик ни в одном документе.
2. **Устаревшее утверждение о staleness-alert'ах.** `observability-prometheus.md:33` утверждает: «В комплекте есть только диагностический `VpnReferralSyncStale`… для expiration-reminders и payment-recovery… expiration/staleness alert намеренно не настроен». Фактически в `monitoring/rules.yml` есть `VpnBackgroundTaskStalled` (L42-55) с явными порогами по всем трём task — expiration-reminders > 93600 с, referral-sync > 1200 с, payment-recovery > 7200 с — и `VpnBackgroundTaskHeartbeatMissing` (L56-77), покрывающий те же три task. Документ занижает содержимое бандла (в `rules.yml` всего 22 alert'а, из них 20 используют 20 разных `vpn_`-метрик; два остальных — `up`/`absent(up)`).
3. **Внутреннее противоречие в самом `rules.yml`.** Комментарий L78-79 «runtime-configured loops are intentionally not covered by a guessed timestamp threshold» противоречит собственному `VpnBackgroundTaskStalled`, который как раз применяет заданные «на глаз» пороги (93600/7200 с) к циклам с runtime-интервалами.
4. **13 метрик отсутствуют в Grafana-дашборде** (`monitoring/grafana/dashboards/vpn.json`): `vpn_background_iteration_duration_seconds`, `vpn_background_iteration_last_completed_timestamp_seconds`, `vpn_background_task_exits_total`, `vpn_database_connection_duration_seconds`, `vpn_database_connection_errors_total`, `vpn_instrumented_operation_duration_seconds`, `vpn_payment_stage_duration_seconds`, `vpn_payment_webhook_scenario_duration_seconds`, `vpn_free_activation_duration_seconds`, `vpn_provisioning_duration_seconds`, `vpn_process_threads`, `vpn_referral_connect_bonus_events_total`, `vpn_telegram_update_duration_seconds`. Метрики scrape'ятся и частично участвуют в alert'ах, но на дашборде не видны; в первую очередь пропущены все duration-гистограммы платёжного контура и DB-соединение.
5. **Сходство без дрейфа имён.** Направление дрейфа — только «код → доки»: метрики добавлялись в код, документы обновлялись выборочно. Обратного дрейфа (имён в доках без кода) нет. Причины `vpn_trace_correlation_dropped_total` в `observability-migration.md:29` (`queue_full`, `database`, `shutdown`, `schema`, `worker`) совпадают с кодом `trace_correlation.py` построчно.

## 5. Вывод

* **Объём.** 61 production-метрика в 14 файлах; 49 (80%) упомянуты хотя бы в одном из шести документов, 12 (20%) не описаны; 0 «фантомных» имён в доках.
* **Что важно для мониторинга.**
  * Критичный контур (платёж → выдача доступа → восстановление) покрыт метриками и alert'ами: `VpnScenarioErrors`, `VpnPaymentStageErrors`, `VpnFreeActivationFailures`, `VpnProvisioningFailures`, `VpnPaymentRecoveryFailures`, `VpnPostPaymentStageFailures`, `VpnRemnawaveWebhookFailures`, `VpnFreeReferralNotificationFailures`.
  * Слабое место — не отсутствие сигналов, а их невидимость: 12 метрик без описания (4 из них — в alert'ах), 13 метрик без панелей дашборда. При инциденте оператор не сможет интерпретировать `vpn_database_query_errors_total`, `vpn_database_busy_locked_total`, `vpn_telegram_polling_requests_total`, `vpn_background_caught_failures_total` по документации проекта.
  * Требуют исправления два текста: `observability-prometheus.md:33` (staleness-alert'ы на самом деле настроены) и комментарий `monitoring/rules.yml:78-79` (противоречит `VpnBackgroundTaskStalled`).
  * Мониторинг opt-in (`MONITORING_ENABLED`, `/metrics` loopback/token, `admin/app.py:54-60`): сам по себе срез кода не подтверждает, что scrape, доставка alert'ов и доступ к дашборду работают в целевом развёртывании — это отдельная эксплуатационная проверка.
