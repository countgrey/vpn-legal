# Synthetic legacy / OTel intersection

Изолированный тест `tests/test_legacy_parity_evidence.py` создаёт временную SQLite БД и использует InMemorySpanExporter, без сети и credentials. Для sampled root точный локальный mapping связывает legacy trace с OTel trace; наличие двух экспортированных spans и двух SQLite events обязательно. Для заданных allowlisted операций сравниваются operation/name, component, stage и семантика результата: legacy `ok` соответствует OTel `UNSET`, `error` — `ERROR` (не HTTP `status`). Родительские связи проверяются отдельно внутри каждой модели; равенство legacy и OTel span ID не предполагается. Успех и ошибка дочерней операции проверяются отдельно.

Отдельно проверяются отсутствие mapping при выключенной записи и при unsampled root, а также наличие legacy event и ожидаемое количество экспортированных spans. ID не угадываются. Duration не сравнивается: границы измерения и точность различаются. Никаких выводов о произвольных событиях, не allowlisted значениях, истории, доставке, retention или production parity этот тест не даёт. OTel не является заменяющим event store; это не сравнение двух event stores и не основание для отключения legacy.

Запуск из корня проекта с установленными зависимостями:

```powershell
python -m pytest -o addopts='' -q --tb=short tests/test_legacy_parity_evidence.py
```
