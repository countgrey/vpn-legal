# Архитектура

## Слои

- **`bot/`** — создание Bot/Dispatcher и выбор активных bot-токенов.
- **`handlers/`** — Telegram-сценарии: регистрация, команды и callback-события. Они координируют use-case, но не должны содержать SQL или HTTP-детали провайдеров.
- **`services/`** — бизнес-операции с побочными эффектами, прежде всего идемпотентная активация платежа в `services/payment_webhook.py` и промо-правила.
- **`database/`** — SQLite connection/schema, dataclass-модели и repositories (`users`, `payments`, `subscriptions`, `branches`, `settings`, `promotions`, `referrals`, `notifications`, `admin`). `DatabaseManager` — совместимый фасад над ними.
- **`remnawave_api/`** — единственный адаптер HTTP к Remnawave v3.
- **`integrations/`** — адаптеры внешних SDK, сейчас безопасная сериализация вызовов YooKassa.
- **`admin/`** — FastAPI-приложение, сессии, HTML views и доменные routers: `auth`, `branches`, `users`, `payments`, `statistics`, `notifications`, `design`, `webhooks`.
- **`tasks/`** — длительные фоновые циклы и embedded Uvicorn: recovery платежей, уведомления, referral sync и запуск панели.
- **`scripts/`** — ручные CLI-операции, использующие публичные фасады приложения.

## Основные потоки

1. `main.py` инициализирует SQLite, запускает admin-сервер и фоновые задачи, затем polling Telegram.
2. Пользовательский handler создает/читает локального пользователя, вызывает YooKassa через `integrations.yookassa`, сохраняет payment и показывает ссылку оплаты.
3. YooKassa webhook или `payment_recovery_loop` повторно подтверждает платеж через API; `services.payment_webhook` идемпотентно обновляет SQLite и вызывает Remnawave для выдачи/продления доступа.
4. Remnawave webhook после проверки HMAC обновляет события подключения/устройств и запускает referral-уведомления.
5. Фоновые задачи читают repositories, отправляют Telegram-сообщения и синхронизируют состояние с Remnawave.

## Направления зависимостей и границы

`main/bot/handlers/admin/tasks → services → database repositories` — предпочтительное направление. Вызовы Remnawave и YooKassa идут через свои адаптеры, а не через SQL-слой. Admin routers могут вызывать services/database и адаптеры, но auth/session остаются в `admin`.

Не добавляйте бизнес-правила в `remnawave_api`, SQL в handlers или routers и UI-форматирование в repositories. Новые таблицы и изменения схемы принадлежат `database/schema.py`; доменные запросы — соответствующему repository. Повторная обработка webhook, polling и recovery обязана быть идемпотентной.
