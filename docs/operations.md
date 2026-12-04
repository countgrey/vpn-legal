# Эксплуатация

## Backup и restore

Остановите приложение или используйте SQLite Online Backup, чтобы не копировать файл во время записи. Простейший безопасный вариант для остановленного процесса:

```bash
cp bot_data.db bot_data.backup-$(date +%Y%m%d-%H%M%S).db
sqlite3 bot_data.db 'PRAGMA integrity_check;'
```

Храните backup отдельно, ограничьте права и периодически проверяйте восстановление на копии. Для restore остановите приложение, сохраните поврежденный файл отдельно, скопируйте проверенный backup в `bot_data.db`, затем запустите приложение и проверьте `stats`. Не восстанавливайте backup поверх работающего процесса.

## Диагностика

- Нет панели: проверьте `ADMIN_HOST`, `ADMIN_PORT`, занятый порт и `GET /health`.
- Нет webhook: проверьте публичный HTTPS URL, прокси, метод POST и логи; для Remnawave дополнительно секрет/HMAC.
- Платеж pending: не меняйте статус вручную без проверки YooKassa; recovery повторяет сверку примерно раз в минуту и не должен начислить подписку дважды.
- `database is locked`: остановите лишние экземпляры, проверьте процессы и не открывайте production-файл редакторами SQLite.
- Ошибка Remnawave: проверьте `REMN_URL`, API key, наличие `Default-Squad`, домен подписки и лимиты панели.

## Post-deploy алерт (Telegram)

При срыве отложенной проверки (job «Post-deploy health check» в `post-deploy-check.yml`) workflow шлёт сообщение в Telegram.

- Бот: `@alertmanagerdefaultvpn_bot` (bot id `9076049640`), владелец бота — `countgrey` (владелец репозитория). Токен в репозитории не хранится: GitHub secret `ALERT_BOT_TOKEN`.
- Чат: личный чат с `countgrey`, chat_id `5104293663` (GitHub secret `ALERT_CHAT_ID`).
- Для перенаправления алерта поменяйте секреты `ALERT_BOT_TOKEN`/`ALERT_CHAT_ID` в GitHub → Settings → Secrets и обновите этот раздел.

## Проверки

```bash
python -m scripts.manage_db stats
python -m compileall -q .
pytest
```

`python -m scripts.manage_db test` создает тестового пользователя и payment в текущей БД, поэтому используйте отдельную копию или тестовую рабочую директорию.

Команда `pending` в текущей реализации не инициализирует соединение БД и при отдельном запуске может завершиться ошибкой; для расследования используйте панель и логи.

## Destructive operations

`python -m scripts.manage_db reset` удаляет `bot_data.db` после подтверждения `yes`. Это необратимо удаляет локальную историю, пользователей и настройки; подписки в Remnawave автоматически от этого не исчезают, но связь и платежная история будут потеряны. Команда не является обычным способом устранения проблем production — сначала backup, integrity check, диагностика и restore.

`python -m scripts.manage_db test` также изменяет данные и может столкнуться с существующими test IDs. `python -m scripts.sync_users` меняет локальных пользователей/подписки; выполняйте его после backup и только при корректно настроенном Remnawave.
