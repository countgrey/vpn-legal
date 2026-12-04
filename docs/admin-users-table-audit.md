# Аудит таблицы пользователей `/admin/new` по контракту

Дата: 2026-12-02. Метод: письменный контракт (12 пунктов) + изолированная фикстура с реалистичными
ответами Remnawave (40 пользователей, статусы ACTIVE/EXPIRED/LIMITED/DISABLED, HWID-устройства, 3 узла
с `country_code`) + Playwright на десктопе 1600×1000 и мобилке 420×900. Каждый вердикт подтверждён
скриншотом, ответом API и указанием файла:строки.

Итог: **11 FAIL из 12**, PASS только интерактив (поиск/сортировка/пагинация).

Скрины и json-дампы лежат локально в `.audit/` (shotted-фикстура, в git не коммитится).
Задачи на исправление — спринт 5 в `docs/release-readiness.md`.

| № | Пункт контракта | Вердикт | Причина в коде |
|---|---|---|---|
| 1 | Имя человека + отдельный технический username | FAIL | `name: remote.username` — `frontend/src/users-merge.mjs:79` |
| 2 | Цвет кружка = состояние подписки | FAIL | `stageInfo()` смотрит `trial_connected/activated` — `frontend/src/UsersTable.jsx:55-67` |
| 3 | Видны `rw_id` и `local_id`, каждый с заголовком | FAIL | колонка только `rw_id` — `frontend/src/UsersTable.jsx:186-193` |
| 4 | Устройства = фактическое число HWID, неизвестно = «—» | FAIL | `connected_devices` не заполняется, рендер `|| 0` — `users-merge.mjs:68-112`, `UsersTable.jsx:133-141` |
| 5 | Узел = имя + флаг страны | FAIL | в merge только `node.name`, `country_code` отброшен — `users-merge.mjs:59-60,92-93` |
| 6 | Сумма категорий = «Всего», есть «без подписки» | FAIL | нет ветки `none` — `frontend/src/main.jsx:51` |
| 7 | Безлимит не выглядит как 100% | FAIL | `Progress value=100` для `traffic_limit_bytes: 0` — `UsersTable.jsx:103-127`, `UserDetailsModal.jsx:101-118` |
| 8 | При 502/таймауте явное предупреждение | FAIL | ошибка проглатывается как `{users:[]}` — `frontend/src/main.jsx:56` |
| 9 | Значения на экране совпадают с API/БД, включая 0 | FAIL | те же причины, что 1 и 4 |
| 10 | Empty/loading/error визуально различаются | FAIL | деградация панели неотличима от успешного списка — `main.jsx:56` |
| 11 | Одно поле — один источник | FAIL | строка берёт `connected_devices`, модалка — `/remnawave/user-devices` — `UserDetailsModal.jsx:123-133` |
| 12 | Поиск/фильтр/сортировка/пагинация меняют результат | PASS | `UsersTable.jsx:165-171`, `:449-525` |

## Три самых опасных

1. `502` Remnawave не виден: оператор принимает неполный список за актуальный (п. 8/10).
2. Реальные HWID показаны как `0`: неверные решения о доступах устройств (п. 4/9/11).
3. Технический login подменяет личность, кружок сообщает не то состояние (п. 1/2).

## Как перепроверить

1. `PYTHONPATH=/home/countgrey/vpn-tgbot .venv/bin/python tests/fixtures/run_monitoring_browser_fixture.py`
   → печатает `FIXTURE_PORT=<порт>`, сид `GET /fixture-seed-users?count=40`.
2. `.audit/run-ui-audit.mjs` — общий обход; `.audit/contract-probe.mjs` — проверка по пунктам контракта,
   включая сценарий искусственного `502` от панели.
3. Фронт собирается (`cd frontend && npm run build`), после прогона `admin/react_dist` возвращается
   `git checkout -- admin/react_dist`.
