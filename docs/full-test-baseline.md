# Полный прогон тест-сьюта: базовая линия и починка падения referral-sync

Дата: 2026-12-02.

## Команда

```
cd /home/countgrey/vpn-tgbot && PYTHON="$PWD/.venv/bin/python" PYTHONPYCACHEPREFIX=/tmp/opencode/vpn-t002 bash ./init.sh
```

`init.sh` запускает `pytest -q` по всему `tests/`, затем `compileall` по проекту.

## Счётчики

| Момент | passed | skipped | failed | exit |
|---|---|---|---|---|
| Базовая линия 2026-11-30 (из задания) | 1497 | 7 | 1 | 1 |
| Полный прогон 2026-12-02, первый | 1617 | 7 | 0 | 0 |
| Полный прогон 2026-12-02, финальная верификация | 1617 | 7 | 0 | 0 |

Продолжительность прогона: 227 с (первый) и 201 с (финальный) на pytest-часть;
`compileall` и «Verification complete» завершаются без ошибок. Число тестов выросло
с 1505 до 1624 — в сьют добавлены новые модули (cryptopay/heleket, payout requests,
miniapp, CSRF-защита маркетинговых форм) между базовой линией и текущим состоянием.

Единственное падение базовой линии 2026-11-30:

```
tests/test_referral_connect_metrics.py::test_admin_sync_real_repository_dict_reaches_bonus
```

с симптомом `sync_notice` «обновлено 0, ошибок 1» вместо ожидаемого «обновлено 1, ошибок 0».
На 2026-12-02 тест проходит и в фокусе, и в полном прогоне.

## Где терялся результат синхронизации

Падение было не в прода-коде синхронизации, а в тестовой фикстуре, которая перестала
соответствовать расширенному циклу синхронизации:

1. Рабочее дерево (незакоммиченная доработка после базовой линии) расширило цикл
   `sync_users_internal` в `admin/routers/users.py` вызовами, которые существуют
   только на фасаде `DatabaseManager` (`database/manager.py`):
   `set_subscription_traffic`, `set_user_last_seen`, `set_user_remnawave_id`,
   `set_user_remnawave_details`. В схемах `users`/`subscriptions` для них добавлены
   колонки (`last_seen_at`, `remnawave_id`, `short_uuid`, `last_node_uuid`,
   `first_connected_at`, `last_traffic_reset_at`, `sub_revoked_at`,
   `used_traffic_bytes`, `lifetime_used_traffic_bytes`), но в миксины
   `ReferralsRepository`/`UsersRepository` методы не добавлялись.
2. Тест собирает объект БД как `class Database(ReferralsRepository, UsersRepository)` —
   «реальный repository, не мок» для referral-части. Старая версия теста
   (закоммиченная, из базовой линии) мокала только `add_or_update_subscription`,
   `mark_trial_connected`, `get_branch_setting`, `get_branch`,
   `get_subscription_by_user_id` — новых `set_*`-методов в классе не было.
3. Итог: в `for remote in remote_users` при обработке единственного remote-пользователя
   `db.set_subscription_traffic(...)` бросал
   `AttributeError: 'Database' object has no attribute 'set_subscription_traffic'`.
   Обобщающий `except Exception: errors += 1` глотал исключение: `updated` остался 0,
   `errors` стал 1 → «обновлено 0, ошибок 1». Результат синхронизации «терялся» ровно
   в этом заглающем `except` — ни в репозитории, ни в логике бонуса.

Минимальное воспроизведение механизма (скрипт
`/tmp/opencode/vpn-t002-repro/repro_baseline_failure.py`, запускается venv-питоном
проекта) даёт тот же симптом и показывает проглоченное исключение:

```
sync_notice: Синхронизация завершена: обновлено 0, ошибок 1.
AttributeError: 'Database' object has no attribute 'set_subscription_traffic'
```

## Что исправлено и почему

Исправлено на стороне теста (в рабочем дереве, без изменения прода-кода),
`tests/test_referral_connect_metrics.py::test_admin_sync_real_repository_dict_reaches_bonus`:

1. Фикстура БД строится реальной схемой `initialize_schema(conn)` вместо
   ручной `executescript`-схемы из двух урезанных таблиц. Реальные методы
   `mark_trial_connected` (пишет `users.trial_connected*`) теперь работают
   против настоящих колонок; ручная схема дрейфовала от реальной и тоже
   приводила бы к проглоченным `OperationalError`.
2. Явно замокаются только два метода, которые существуют на факсе
   `DatabaseManager`, а не на тестируемых репозиториях: `set_subscription_traffic`
   и `set_user_remnawave_details` (в этом прогоне `set_user_last_seen` и
   `set_user_remnawave_id` не вызываются — у remote нет `onlineAt` и `id`).
   Комментарий в тесте фиксирует эту границу.
3. Все проверки, которые составляют суть теста («репозиторий, не мок»), остались
   реальными: `mark_referral_connected_if_needed` (атомарный claim с `RETURNING`),
   `get_user_by_id`, `mark_trial_connected`. Ассерты не менялись:
   «обновлено 1, ошибок 0», `vpn_connected=1` для referral id=1, повторный claim
   `None`, `add_or_update_subscription` вызван 2 раза (бонус рефереру +
   подписка локального пользователя), remote `create_or_renew_user` — один раз,
   метрика `local_returned` +1.

Почему не «подгонка»: прода-поведение не менялось — в проде `db` это
`DatabaseManager`, у которого все `set_*`-методы есть, и синхронизация работает
корректно. Тестовый двойник не отражал состав агрегата после расширения цикла
синхронизации — это дрейф фикстуры, а не баг кода. Альтернатива (добавить
`set_*`-методы в миксины репозиториев) была отклонена: эти операции относятся к
фасаду `DatabaseManager`, и дублирование одного и того же API в двух местах
усложнило бы поддержку.

## Остаточный риск (вынесен в подзадачу)

`except Exception: errors += 1` в `sync_users_internal` скрывает причину
попользовательских ошибок синхронизации: в логах остаётся только счётчик в
уведомлении. Именно это сделало диагностику долгой. Подзадача —
логировать проглатываемое исключение (traceback) без изменения поведения счётчиков:
`tasks/104-vpn-tgbot-sync-swallowed-errors.md` (очередь oc-sprint).

## Ограничения смены

- Сервисы не перезапускались, `bot_data.db` не затрагивалась (тесты работают в
  `tmp_path`), коммиты/push не делались, фокус — только `/home/countgrey/vpn-tgbot`.
- Диагностика (`traceback.print_exc` в `except`-блоке) была временной, reverted;
  `git diff` проекта от состояния начала смены не отличается, кроме описанных
  рабочих-дерево-изменений, сделанных до начала смены.

## Поправка init.sh (задача 043, 2026-12-02)

`init.sh` стал запускаться напрямую (`chmod +x`), интерпретатор по умолчанию —
`$PWD/.venv/bin/python`, затем `python3` (явный `$PYTHON` из окружения
сохраняет приоритет). Фаза `compileall` теперь пишет байт-код только под
`PYTHONPYCACHEPREFIX` (при пустом — чистый подкаталог `/tmp/opencode`), поэтому
перестаёт зависеть от прав на старые `__pycache__` в дереве. Счётчики
полного прогона после поправки: 1617 passed, 7 skipped, exit 0.
