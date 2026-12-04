# Статус unit-тестов frontend (React, Vite)

Документ фиксирует подключение unit-тестов `frontend/src/*.test.mjs` к npm
и их текущий статус прогона.

## Запуск

```bash
cd frontend && npm test
```

Скрипт в `frontend/package.json`:

```json
"test": "node --test src/*.test.mjs"
```

- Раннер: встроенный тестовый раннер Node.js (`node --test`), пакеты типа
  jest/vitest **не используются**.
- Тесты написаны в стиле node:test: `import { test } from 'node:test'`
  (плоский `test()`, без `describe/it`) + `node:assert` / `node:assert/strict`.
- Глоб `src/*.test.mjs` раскрывает оболочка (sh, через которую npm запускает
  скрипты) до запуска node — это работает на Node 18, где аргумент-глоб
  самому `--test` ещё не поддерживается (поддержка аргументов-глобов в
  раннере появилась в Node 21+). На Node 21+ скрипт можно будет переписать
  на `node --test "src/*.test.mjs"` (цитируемый глоб) без изменения логики.
- Проверено на Node v18.19.1 / npm 9.2.0.

## Тестируемые модули

Тесты покрывают чистые `.mjs`-модули (без React/DOM, без сети):

| Тест-файл | Модуль | Тестов |
|---|---|---|
| `src/branch-settings-loader.test.mjs` | `src/branch-settings-loader.mjs` | 5 |
| `src/broadcast-audience.test.mjs` | `src/broadcast-audience.mjs` | 5 |
| `src/latest-request.test.mjs` | `src/latest-request.mjs` | 1 |
| `src/monitoring-refresh.test.mjs` | `src/monitoring-refresh.mjs` | 4 |
| `src/notification-list.test.mjs` | `src/notification-list.mjs` | 5 |
| `src/price-preview.test.mjs` | `src/price-preview.mjs` | 2 |
| `src/statistics-dates.test.mjs` | `src/statistics-dates.mjs` | 2 |
| **Итого** | | **24** |

Примечание: `src/users-merge.mjs` в репозитории есть, но
`src/users-merge.test.mjs` отсутствует — модуль пока не покрыт
unit-тестами (кандидат на покрытие).

## Статус (на 2026-12-02)

Прогон `cd frontend && npm test` (Node v18.19.1):

```
# tests 24
# suites 0
# pass 24
# fail 0
# cancelled 0
# skipped 0
# todo 0
```

**24/24 green.** Поломок в самих тестах (импорты, пути) не обнаружено —
правки в тестовых файлах не понадобились; production-код не изменялся,
новые пакеты не устанавливались, `node_modules` не трогался.

## Что не входит в `npm test`

- Браузерные сценарии в `frontend/tests/*.browser.js` запускаются отдельно:
  `npm run test:monitoring-browser` (Playwright).
- Сборка: `npm run build` (Vite).
