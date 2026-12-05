# CURRENT PROGRESS — MyReviews (Standoff 365)

> Актуальное состояние работы. Перезаписывается после каждого шага.
> История — в git-коммитах (`git log --oneline -- _session/`).

**Хантер:** Al_x_Pv · **Заголовок:** `X-Bug-Bounty: Al_x_Pv`
**Прокси:** `http://127.0.0.1:8080` (Burp Community)
**Стадия:** Фаза 0 завершена → ждём `.env` и команды на Шаг 1
**Отчётов:** 0 · **Активных авторизованных запросов к цели:** 0
**Дедлайн:** аккаунт ~7 дней с момента выдачи

---

## Шаг 0 — Каркас + конспект API

**Что делали:**
- Прочитали описание программы (разделы 1–12), выделили главное отличие от Timeweb:
  тарифы/квоты/демо — **вне scope**, зачёт только по подтверждённому последствию.
- Сняли и разобрали официальную документацию API `https://myreviews.ru/api-docs`
  (HTTP 200, `nginx/1.28.3 (Ubuntu)`), сохранили сырьё в `01-recon/raw/`.
- Создали структуру `myreviews/` по образцу `timeweb/`, адаптировав папки под
  SaaS-отзывы (firms/services, reviews/answers, widgets, AI).

**Чем:** `Invoke-WebRequest https://myreviews.ru/api-docs` + разбор HTML → текст;
регулярки по `^(GET|POST|...)$` и `^/v1/...`.

**Результат:**
- **18+ методов API**, Base URL `https://myreviews.dev/v1`, авторизация `Bearer <jwt>`,
  Yii2-обёртка форм, пагинация в заголовках. Всё в `_program/API.md`.
- Критичные наблюдения: UUID у фирм vs int у отзывов/тегов/ответов;
  `firm/delete` — **GET с побочным эффектом**; `firm/add-service.url` — SSRF-кандидат;
  `review/index?ReviewSearch[firm_id]` — BOLA-кандидат; `review/create-answer` —
  действие от имени чужой организации; `forgot-password` token = авторизационные данные.
- Стек (Wappalyzer, пользователь): nginx **1.18** (по Wappalyzer) / **1.28.3** (заголовок
  api-docs), Ubuntu, React + styled-components + Lodash, PWA, Sentry, Carrot quest,
  Dashly, Yandex.Metrika, Ace 1.35.4 → `01-recon/TECH.md`.
- Заполнены: `scope.txt`, `out_of_scope.txt`, `.gitignore`, `_program/*`
  (README, SCOPE, OUT-OF-SCOPE, RULES, TESTING-POLICY, API, CHECKLIST), `_templates/*`,
  `_notes/env-template.md`, `_notes/ACCOUNTS.md`, `_notes/feature-map.md`.
- **Подготовлено место под экспорт Burp/Logger++**: `logs/` (сырьё) +
  `_notes/parse_burp_log.py` + инструкция `01-recon/LOGS.md`. Парсер проверен на
  синтетическом примере (5 записей → `summary.txt`, `api-map.txt`, `auth-flags.txt`),
  исправлена обработка BOM (`utf-8-sig`).

**Вывод / вердикт:**
- Документация доступна, конспект полный. API — единственная ценная поверхность
  (marketing-сайт на Craftum CMS — CMS-платформа, тоже Craftum, но в scope только
  `myreviews.ru`).
- Приоритет №1 — **межаккаунтный BOLA/IDOR на write-операциях**: `firm/update`,
  `firm/delete`, `firm/add-service`, `review/create-answer`, `review/delete-answer`.
  Это ровно «действие от имени чужой организации» из раздела 3.

**Следующий шаг:** Шаг 1 — пользователь заполняет `.env` (аккаунт #1); агент готовит
скрипты логина и регистрации аккаунта #2, затем пассивный recon `*.myreviews.dev`.

---

## План первых 3 шагов (утвердить)

### Шаг 1 — Авторизация и второй аккаунт (0-2 запроса)
- `POST /v1/user/login` с аккаунтом #1 → JWT, `GET /v1/user/profile` → `id`.
- `POST /v1/user/join-by-email` → аккаунт #2 → JWT.
- Создать по одной тестовой организации (`firm/create`) на каждом аккаунте.
- **Артефакты:** `_notes/ACCOUNTS.md` (ID, без секретов), `.env` (у пользователя).

### Шаг 2 — Пассивный recon (без авторизации)
- `*.myreviews.dev`: CT-логи, DNS, живые хосты (≤2 RPS, через Burp).
- JS-бандлы `myreviews.ru` и кабинета: скрытые эндпоинты, ключи, внутренние хосты.
- **Артефакты:** `01-recon/SUBDOMAINS.md`, `01-recon/ENDPOINTS.md`.

### Шаг 3 — Объекты и карта прав
- Создать свои объекты: отзыв, тег, ответ (на #1 и #2).
- Зафиксировать UUID/int всех своих объектов для матрицы IDOR.
- **Артефакт:** `_notes/feature-map.md` (заполнить реальными ID).

## Что нужно от пользователя перед Шагом 1
1. Заполнить `myreviews/.env` по `_notes/env-template.md` (email/пароль аккаунта #1).
2. Подтвердить: регистрируем второй аккаунт на свою почту (да — раздел 12 разрешает)?
3. Подтвердить отправку письма на `bugbounty@myreviews.ru` для продления тестового времени.
