# Вывод legacy monitoring из эксплуатации: gates и план

## Решение и границы доказательств

**Retirement запрещён. Паритет нового event store не доказан:** в этой проверке не представлен работающий заменяющий event store или его адаптер, не выполнено сравнение двух хранилищ и не было доступа к production snapshot. Tempo — опциональное хранилище OTel-трасс, не замена журналу SQLite: sampling, потери экспорта, retention и отсутствие mapping меняют состав данных. Успех локальных тестов доказывает лишь проверенные сценарии существующих интерфейсов на тестовых данных, не production parity, полноту данных, безопасность инфраструктуры или готовность к миграции.

Потенциально сопоставима только явно определённая общая часть доступных и точно сопоставленных трасс, а не все события или вся история; даже этот паритет здесь не измерен. Исторический SQLite journal, группы и legacy waterfall API должны оставаться доступными до отдельного выполнения gates и принятия решения владельцами. Внешние production-операции и production SQL в рамках этой задачи не выполнялись и не санкционируются этим документом.

Проверка не изменяла runtime, тесты или production БД; тесты используют временные БД и monkeypatch. Создан только этот документ. Реального архивирования, dual-run, восстановления и переключения не выполнялось.

## Существующий контракт и результат

| Gate / точное имя теста | Результат в общем запуске | Что именно проверено |
|---|---|---|
| `tests/test_historical_trace_read_contract.py::test_historical_trace_ids_and_correlation_only_journal` | PASS | Старые не-hex trace/span ID и parent читаются, современные ID сохраняются; correlation-only виден в группах, но не выдумывает trace; no-store и фильтрация секретов. |
| `tests/test_historical_trace_read_contract.py::test_history_survives_tracing_lifecycle_and_failed_export` | PASS | История доступна до/после включения tracing, ошибки exporter и shutdown; это не проверка доставки Tempo. |
| `tests/test_observability_migration_contract.py::test_linked_trace_persisted_and_served_with_safe_contract` | PASS | SQLite writer и central API: root/child, duration, безопасные metadata и bottleneck. |
| `tests/test_observability_migration_contract.py::test_legacy_rows_and_html_escaping` | PASS | Старые строки без trace/parent остаются в группах, trace API пуст, HTML экранирован. |
| `tests/test_observability_migration_contract.py::test_trace_denied_before_store_read` | PASS, оба параметра | Branch и anonymous получают redirect до чтения trace. Тестовая сессия, не полная production-аутентификация. |
| `tests/test_trace_correlation_contract.py::test_trace_api_old_records_missing_mapping_and_rollback` | PASS | Без mapping нет выдуманного OTel ID; вставленный mapping даёт link; выключение ссылки и удаление таблицы mapping сохраняют старый waterfall. Результаты legacy trace в этом тесте замоканы. |
| `tests/test_trace_correlation_local.py::test_locked_store_and_otel_parent_do_not_block_or_invent` | PASS | Отказ локального mapping не должен блокировать или создавать ложную связь. |
| `tests/test_trace_correlation_local.py::test_disabled_unsampled_expiry_and_outage` | PASS | Сценарии выключения, unsampled, истечения и отказа mapping. |
| `tests/test_monitoring_tempo.py::test_no_false_links` | PASS, все параметры | Нет ложных ссылок при отсутствии точного mapping. |
| `tests/test_monitoring_tempo.py::test_real_root_to_mapping_to_api` | PASS | Локальный путь root → mapping → API; не доказательство работающей production Tempo. |

Дополнительно в том же запуске прошли файлы группировки, pagination snapshot, retention/security, пакетного mapping и безопасности Tempo page. Весь запуск имеет **66 passed, 0 failed, 0 skipped**; имена выше — выборка важных контрактов, не исчерпывающий список 66 параметризованных случаев. `availability` ссылки Tempo остаётся `unknown`: mapping и sampled не гарантируют доставку или сохранность trace. Подробнее: `monitoring/README.md` и `docs/observability-migration.md`.

## Воспроизведение и точный вывод

Из корня проекта, с установленными зависимостями `requirements-dev.txt`, Python и pytest; никаких production credentials или БД не требуется. Проверка выполнена в Windows, 18.11.2026:

```powershell
python -m pytest -o addopts='' -q --tb=short tests/test_historical_trace_read_contract.py tests/test_observability_migration_contract.py tests/test_trace_correlation_contract.py tests/test_trace_correlation_local.py tests/test_monitoring_tempo.py tests/test_grouping_semantics.py tests/test_monitoring_pagination_drift.py tests/test_observability_retention_security.py tests/test_tempo_batch.py tests/test_tempo_page_safety.py
```

Полный точный вывод запуска (пути и время зависят от окружения):

```text
..................................................................       [100%]
============================== warnings summary ===============================
admin\app.py:38
  C:\Users\admin\Desktop\vpn-tgbot\admin\app.py:38: DeprecationWarning:
          on_event is deprecated, use lifespan event handlers instead.

          Read more about it in the
          [FastAPI docs for Lifespan Events](https://fastapi.tiangolo.com/advanced/events/).

    @app.on_event('startup')

..\..\AppData\Roaming\Python\Python312\site-packages\fastapi\applications.py:4681
..\..\AppData\Roaming\Python\Python312\site-packages\fastapi\applications.py:4681
  C:\Users\admin\AppData\Roaming\Python\Python312\site-packages\fastapi\applications.py:4681: DeprecationWarning:
          on_event is deprecated, use lifespan event handlers instead.

          Read more about it in the
          [FastAPI docs for Lifespan Events](https://fastapi.tiangolo.com/advanced/events/).

    return self.router.on_event(event_type)  # ty: ignore[deprecated]

admin\app.py:48
  C:\Users\admin\Desktop\vpn-tgbot\admin\app.py:48: DeprecationWarning:
          on_event is deprecated, use lifespan event handlers instead.

          Read more about it in the
          [FastAPI docs for Lifespan Events](https://fastapi.tiangolo.com/advanced/events/).

    @app.on_event('shutdown')

-- Docs: https://docs.pytest.org/en/stable/how-to/capture-warnings.html
66 passed, 4 warnings in 9.44s
```

## Не пройденные gates и блокеры

1. **Нет реализованного и проверенного заменяющего event store и read API:** нет независимого сравнения его результатов с SQLite, включая UI, фильтры, пагинацию, summary, bottleneck, старые данные и права. Не называть имеющиеся тесты сравнением двух store.
2. **Нет production snapshot и согласованного набора репрезентативных окон:** полнота, дубликаты, порядок, поздние события, retention, ошибка и нагрузка не измерены. Нет согласованных допусков и владельца приёмки.
3. **Нет доказанной read-only архивной службы**, процедуры доступа, периода хранения, удаления, SLA и аудита; приложение обычно пишет в SQLite, поэтому нельзя считать простой mount существующего приложения read-only архивом.
4. **Нет подтверждённого dual-run и snapshot compare, restore drill, безопасности, ресурсного бюджета или rehearsal отката.** Нет доказанной работы конкретного production Collector/Tempo/Grafana и доставки каждой ожидаемой трассы; real E2E в этом запуске не выполнялся. Нужны отдельные эксплуатационные проверки.
5. **Не согласованы политика хранения и backup:** текущая очистка SQLite — best-effort после записи, старше 30 дней, ограниченными пакетами и только при наличии индекса; correlation lookup имеет TTL 7 дней. Конфигурация примера Tempo — 48 часов, не гарантия доставки или долговечности. Периоды не эквивалентны; долговременную историю заранее сохранить до очистки по разрешённой политике.

### Решения владельцев до начала работ

- Владелец продукта и данных: определить обязательную историю и контракт интерфейса, допустимые расхождения и потери, срок хранения, legal hold, правовое основание, критерии приёмки и ответственных подписантов.
- Владелец платформы и эксплуатации: выбрать и реализовать будущий store и архивный reader, согласовать границы сопоставимого пересечения, watermark, бюджет нагрузки, RPO/RTO, ресурсы и измеримые пороги остановки canary.
- Владелец безопасности и privacy: утвердить минимизацию, контроль доступа, шифрование и ключи, допустимость snapshots, аудит, сроки удаления и безопасную форму отчёта.
- Владелец БД и backup: утвердить способ согласованного снимка с WAL, изоляцию, retention копий, restore drill и процедуры восстановления и reconciliation; назначить уполномоченных исполнителей.
- Release/incident owner: утвердить этапы dual-run, контрольный период, переключение, полномочия остановки, конкретную последовательность rollback и подписать решение после независимой проверки доказательств. Пока владельцы и их решения не назначены — gate заблокирован.

## План: архив и privacy-safe сравнение (предложение, не выполнено)

1. Назначить владельца, утвердить правовое основание, минимальный период, доступ, допуски и оконный набор с legacy/non-hex IDs, correlation-only, parent/child, ошибками, отсутствующими/поздними событиями, границами страниц и retention. Не выводить IDs или payload в тикеты и логи.
2. Получить согласованный SQLite snapshot штатным SQLite online backup API у доверенного владельца, учитывающим WAL и транзакционную согласованность; не копировать живой `.db` отдельно от WAL. Снимок и manifest версии схемы/времени/контрольной суммы разместить зашифрованными в ограниченном окружении. Исходную БД не менять, не запускать на ней миграции, cleanup или тестовые записи. Проверять целостность и чтение **копии**; доступ к source строго read-only, с независимой проверкой прав и аудитом. Не использовать `immutable=1` на живой БД.
3. Построить отдельный read-only архивный reader поверх защищённой неизменяемой копии, без миграций и фоновых очисток; обеспечить central-only auth до чтения, no-store, безопасное отображение и доступ к группам и waterfall, включая legacy/correlation-only без фабрикации ID. Проверить ограничения доступа, неизменность контрольной суммы и отказ при попытке записи. Это разработка будущего компонента, а не существующая возможность.
4. Для будущего сравнения с новым store использовать изолированные зашифрованные snapshots обоих источников с общим фиксированным cutoff и зафиксированными версиями схем, timezone, watermark и задержкой доставки; разделить данные до cutoff от поздних и отдельно учесть sampling, отсутствующие mapping, TTL и допустимые потери. При отсутствии стабильной общей идентичности не склеивать записи догадками. Сравнивать авторизованные API и нормализованные разрешённые поля: counts, идентичность и порядок, parent linkage, группировку, фильтры, страницы, значения duration/status, пустые результаты, HTML-экранирование и запреты branch/anonymous. Различия категorizировать, с причинами и пределами; несовпадения не замалчивать.
5. По принципу data minimization сравнивать локально; исключить секреты и произвольный metadata из отчётов, применять одинаковую утверждённую redaction обоим источникам. Для корреляции отчёта использовать ключевой HMAC с временным секретом, а не простой хеш низкоэнтропийных ID; секрет хранить отдельно и уничтожить после проверки. Выносить только агрегированные результаты без малых групп/потенциальной реидентификации, с review владельца; временные копии удалять по согласованному сроку, подтверждая удаление и учитывая backups.
6. Dual-run включать только после готовности store и safeguards: не дублировать бизнес-эффекты, сравнивать с фиксированным watermark по репрезентативной нагрузке и нескольким циклам retention, измерять пропуски, дубли, latency, нагрузку и ошибки. Сначала shadow reads без влияния на ответ; затем ограниченный canary с наблюдением и заранее утверждёнными порогами. Отчёт и независимое sign-off — обязательны до отключения legacy writer/reader.

## Эксплуатация и откат

- Утвердить retention, capacity, legal hold и срок удаления отдельно для SQLite archive, mapping, Tempo и всех backup; настроить мониторинг потерь, доступности и диска. Не считать TTL mapping политикой архива.
- До изменений создать согласованный зашифрованный backup с ограниченными ключами/доступом и отдельной копией вне отказного домена. Регулярно выполнять восстановление в изолированную среду, проверять целостность, схемы, границы истории, API и права; зафиксировать RPO/RTO и результат drill. Не перезаписывать рабочую БД непроверенным backup.
- Защитить архив и Grafana отдельной аутентификацией, TLS, сетью, аудитом, ротацией ключей и политикой доступа; не передавать реальные trace ID и чувствительные данные в публичные отчёты. Пример Collector/Tempo предназначен только для доверенного хоста и сам по себе не production security baseline.
- При расхождении, потере данных, нарушении прав или превышении порогов сначала остановить расширение canary и зафиксировать время, конфигурации всех процессов, cutoff/watermark, состояние и глубину очередей, ошибки и backlog без записи чувствительных данных в отчёт. **Legacy SQLite writer остаётся включённым** на всём протяжении отката; нельзя останавливать его под названием «остановить dual-run».
- Затем вернуть все пользовательские чтения на сохранённый SQLite reader и проверить историю, группы и waterfall через UI и API для central, а также запрет для branch/anonymous. После фиксации состояния оценить очереди и согласованно выполнить их drain либо задокументировать возможные потери; только затем останавливать **новый экспериментальный pipeline/shadow reads**, не legacy writer. Не удалять данные, таблицы, очереди, snapshots, backups или volumes при откате; не запускать разрушительную очистку. Если legacy writer уже остановлен, возможен пробел: восстановление и reconciliation по заранее проверенному плану, а не обещание нулевой потери.
- Если проблема только в ссылках Tempo, изменить окружение **всех процессов admin**, задав `TEMPO_LINK_ENABLED=0`, и штатно перезапустить каждый процесс; изменение env само по себе не меняет окружение уже работающего процесса. После перезапуска проверить через UI и API, что ссылки отключены и SQLite waterfall и история доступны, включая проверку прав. Проверить каждый экземпляр за балансировщиком, а не только один запрос.
- Если требуется отключить correlation, отдельно изменить `APP_TRACE_CORRELATION_ENABLED=0` в конфигурации **всех процессов, которые записывают или читают mapping**, включая admin и процессы приложения, и штатно перезапустить их. До перезапуска зафиксировать и оценить очереди mapping, организовать штатный drain при возможности и учесть потери при timeout или аварии; отключение останавливает запись и поиск mapping, а restart без drain может потерять отложенные записи. Не считать состояние общего флага на одном экземпляре состоянием всех. После перезапуска проверить каждый экземпляр, отсутствие новых mapping и доступность legacy UI/API; не удалять таблицу correlation. После расследования повторить gates и получить sign-off.
