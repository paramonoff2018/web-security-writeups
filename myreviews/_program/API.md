# API.md — конспект официальной документации MyReviews REST API

Источник: https://myreviews.ru/api-docs (снято в Фазе 0, HTTP 200, nginx/1.28.3 Ubuntu)
Локальная копия сырья: `../01-recon/raw/api-docs.html`, `.txt` (не в git)
**Документация описывает назначение методов. Наличие/отсутствие метода в доках
само по себе не доказывает уязвимость — нужен подтверждённый результат.**

---

## 1. Общие сведения

| Параметр | Значение |
|---|---|
| Base URL | `https://myreviews.dev/v1` |
| Протокол | только HTTPS |
| Тело запроса | `application/json`, `application/x-www-form-urlencoded`, `multipart/form-data` |
| Ответы | JSON, UTF-8 |
| Авторизация | JWT: `Authorization: Bearer <jwt>` |
| Получение JWT | `POST /v1/user/login` → `data.jwt` |
| Фреймворк | **Yii2** (по тексту документации) |
| Пагинация | `page`, `per-page` (1–250, по умолчанию 100) |

### Единый формат ответа
```json
{ "status": 200, "message": "…", "data": { } }
```
- `status` — HTTP-код, `message` — человекочитаемое, `data` — объект/массив/строка/null.

### Формат ошибок (Yii)
```json
{ "name": "Bad Request", "message": "…", "code": 0, "status": 400 }
```

| Код | Значение |
|---|---|
| 200 | OK |
| 400 | ошибка загрузки формы / кривой JSON / неверный параметр |
| 401 | нет или невалидный JWT |
| 403 | нет прав на операцию |
| 404 | объект не найден / чужой ID |
| 422 | ошибка валидации (email занят и т.п.) |
| 429 | превышен лимит запросов (rate limit, в т.ч. `user/login`) |
| 500 | внутренняя ошибка |

### ⚠️ Yii2-wrapping — критично для правильных запросов
Тело POST оборачивается в **имя формы**, иначе `400 «Ошибка загрузки формы.»`.

```jsonc
{ "LoginForm": { "email": "…", "password": "…" } }   // ✅
{ "email": "…", "password": "…" }                      // ❌ 400
```
- Query-параметры (`?id=…&service=…`) **всегда плоские**, wrapping не применяется.
- **Плоские эндпоинты** (без обёртки): `firm/add-service`, `review/delete-tag`,
  `plan/*`, `idea/create`, `firm/delete-service`, `review/create-tag` (query),
  `review/create-answer` (query), `review/generate-answer` (query), `review/delete-answer` (body плоский).
- Файлы (`firm/create`, `user/update`, `review/create`) — только `multipart/form-data`.

### Пагинация в заголовках
`X-Pagination-Total-Count`, `X-Pagination-Page-Count`,
`X-Pagination-Current-Page`, `X-Pagination-Per-Page`.

### Рекомендации из документации (нам — как подсказки на тесты)
- JWT не передавать в URL — «не встраивайте в клиентский JavaScript».
- При компрометации JWT «смените пароль, чтобы выпустить новый» → интересна инвалидация.
- Rate limit на `user/login` по IP; 429 при превышении.

---

## 2. Карта эндпоинтов (18 методов)

| # | Метод | Endpoint | Авторизация | Ключевые параметры | Вектор-кандидат |
|---|---|---|---|---|---|
| 1 | POST | `/v1/user/login` | нет | `LoginForm[email]`, `LoginForm[password]` | ATO, rate limit, перебор (нельзя) |
| 2 | POST | `/v1/user/join-by-email` | нет | `RegistrationForm[email]`, `[password]`, `[timezone]`, `[language]`, `[screen]` | mass assignment, дубли email |
| 3 | POST | `/v1/user/forgot-password` | нет | `ForgotPasswordForm[email]` / `[token]`+`[password]` | **токен восстановления = автоданные** |
| 4 | GET | `/v1/user/profile` | **JWT** | — | IDOR/BOLA, claims |
| 5 | POST | `/v1/user/update` | **JWT** | `ProfileForm[name,surname,phone,about,photo_upload]` | mass assignment, загрузка файла |
| 6 | GET | `/v1/firm/list` | **JWT** | `per-page` | чужие организации в списке |
| 7 | GET | `/v1/firm/view` | **публичный** | `id` (UUID) | по правилам — публично, НЕ IDOR |
| 8 | POST | `/v1/firm/create` | **JWT** | `Firm[name,address,type,photo_upload]` | owner без проверки, загрузка |
| 9 | POST | `/v1/firm/update` | **JWT** | `id`(query, UUID), `Firm[name,address]` | **IDOR-write: правка чужой фирмы** |
| 10 | GET | `/v1/firm/delete` | **JWT** | `id` (UUID) | **IDOR-delete** (GET-метод!) |
| 11 | GET | `/v1/firm/services` | **публичный** | — | справочник площадок |
| 12 | POST | `/v1/firm/add-service` | **JWT** | `id`(query, UUID), `service`(int), `url` | **IDOR-write + SSRF (url)** |
| 13 | POST | `/v1/firm/delete-service` | **JWT** | `id`(query, UUID), `service`(int) | **IDOR-write** |
| 14 | GET | `/v1/review/index` | **JWT** | `ReviewSearch[firm_id]`, `[service]`, `[username]`, `[date_create]`, `sort`, `page`, `per-page` | **BOLA по firm_id**, SQLi в sort/filter |
| 15 | POST | `/v1/review/create` | **публичный** | `firm_id`(query), `Review[message,rating,username]`, `image[]` до 10 | загрузка файлов, XSS, спам |
| 16 | GET | `/v1/firm/tags` | **JWT** | `id` (UUID) | **BOLA по чужой фирме** (проверено 07.12: `id` уважается, чужие теги не отдаются) |
| 17 | POST | `/v1/review/create-tag` | **JWT** | `review_id`(query, int), `ReviewTag[noun]`/`ReviewTag[adj]` (body; **не** `content`) | **IDOR-write по чужому отзыву** (проверено 07.12: 403) |
| 18 | POST | `/v1/review/delete-tag` | **JWT** | `tag_id` (int, плоский JSON) | **IDOR-delete** |
| 19 | POST | `/v1/review/create-answer` | **JWT** | `review_id`(query,int), `complain`(query,0/1), `ReviewAnswer[message]` | **ответ/жалоба от имени чужой фирмы** |
| 20 | GET | `/v1/review/generate-answer` | **JWT** | `review_id`(int) — UI шлёт **только** это; `complain` в доке SPA помечен обязательным, но не передаётся. **Работает только для жалоб (`rating=0`)** | **AI: чужой контекст** (проверено 08.12: своё 200, чужое 403) |
| 20b | GET | `/v1/review/{pin,hidden,spam}-switch` | **JWT** | `id`(int, отзыв) — GET с побочным эффектом | **BOLA-write** (проверено 08.12: чужое → 403) |
| 20c | GET | `/v1/review/set-status` | **JWT** | `id`(int), `status`(0..5) — статус жалобы | **BOLA-write** (проверено 08.12: чужое → 403) |
| 20d | GET | `/v1/review/download-csv` | **JWT** | `ReviewSearch[firm_id]`, `servicesRaw`, `from`/`to`, `xls=1` | **read-BOLA** (проверено 08.12: чужая фирма → 0 строк) |
| 21 | POST | `/v1/review/delete-answer` | **JWT** | `answer_id` (int, плоский JSON) | **IDOR-delete** |
| 22 | — | `/v1/review/create-negative` | публичный | как `review/create` (+`?firm_id=`) | перехват негатива, загрузка |
| 23 | — | `/v1/firm/access` | — | — | `false` = нет прав на кабинет (раздел 7) |
| 24 | — | `/v1/widget/get-firm/...`, `/v1/widget/get-reviews/...` | публичные | — | публичные данные виджета |

---

## 3. Детали по группам

### 3.1 Аутентификация и профиль
**POST /v1/user/login** → `data.jwt`. Rate limit по IP → 429.
**POST /v1/user/join-by-email** → сразу возвращает JWT. Поля: `email`, `password` (≥6),
`timezone` (IANA), `language`, `screen`. → проверить: приём лишних полей
(`id`, `role`, `firm_id`, `email_verified`), дубли email, обход валидации пароля.
**POST /v1/user/forgot-password** — двухшаговый: `{email}` отправляет письмо,
`{token, password}` устанавливает новый пароль. → **токены**: энтропия, привязка к
пользователю, срок жизни, повторное использование, отсутствие инвалидации старого пароля/сессий.
**GET /v1/user/profile** → `data.{id, email, name, surname, phone, about, image,
date_reg, telegram_chat_id}`. → `id` здесь int; `telegram_chat_id` — адресат уведомлений.
**POST /v1/user/update** → `ProfileForm[...]`, `photo_upload` (multipart). → mass assignment
по `id`/`email`/`telegram_chat_id`/`role`.

### 3.2 Организации (firm)
- ID организации — **UUID** (`550e8400-…`), но `firm/create` возвращает `"id": 43`
  (int!) → **смешение типов идентификаторов**, проверить, принимает ли API int-UUID
  и не путаются ли пространства.
- `firm/list` — «организации текущего пользователя»; проверить `per-page` за пределы,
  фильтры по чужому владельцу.
- `firm/view` — публичный по правилам (раздел 7).
- `firm/update`/`firm/delete` — «только для владельца» → **главный IDOR-кандидат**.
  `firm/delete` — **GET-запрос с побочным эффектом** (удаление через навигацию).
- `firm/add-service` — принимает `url` профиля на площадке → **SSRF-кандидат**
  (только `192.168.4.72:8000`).
- `firm/tags` — облако тегов; `id` в query → BOLA-кандидат.
- `firm/access` — `false` означает отсутствие прав на кабинетные операции.

### 3.3 Отзывы, теги, ответы
- `review/index` — фильтр `ReviewSearch[firm_id]` в query. Если `firm_id` не указан —
  «отзывы по всем организациям пользователя». → **BOLA**: подставить `firm_id` чужой фирмы.
  `sort` с префиксами `+/-` (`+id`, `-date_create`) → кандидат на SQLi (ORDER BY).
- `review/create` — **публичный**, `firm_id` в query, до 10 изображений `image[]`.
  → загрузка файлов, stored XSS в `message`/`username`, спам (запрещён).
- `review/create-tag` — `review_id` (int) в query, тело: **`ReviewTag[noun]` и/или `ReviewTag[adj]`**
  (form/urlencoded). ⚠️ **`ReviewTag[content]` НЕ работает** — сервер его игнорирует и подставляет
  заглушку `"#_"`. Проверено 07.12.2026 (JSON и form — одинаково). `content` — производное поле:
  `#<adj>_<noun>`; `?name=` в query → 400 «Ошибка загрузки тега». Источник контракта —
  `addTag()` в `/static/js/main.3e3265b5.js`. Ответ: `data{id, review_id, type, manual, content, adj, noun}`.
  → перебор int-ID **запрещён массово**; для PoC — только свой и «соседний свой».
- `review/delete-tag` — `tag_id` (int), плоский JSON. «Автоматические теги удалить нельзя».
- `review/create-answer` — `review_id` + `complain` (0=ответ, 1=жалоба) в query.
  → **действие от имени чужой организации** при отсутствии проверки владельца.
- `review/generate-answer` — **GET** (побочный эффект генерации), `review_id` int.
  → **Два разных отказа:** на чужом объекте `403 «У вас нет доступа»`, на своём отзыве
  с `rating≠0` → `403 «Неверный статус ответа!»`. Второй — **бизнес-проверка**, не отказ в правах.
  Успех: `{"status":200,"message":"Ответ сгенерирован","data":null}` — текст клиенту не возвращается.
  ⛔ Квоты — вне scope.
- `review/delete-answer` — `answer_id` (int), плоский JSON → IDOR-delete.

### 3.4 Справочник площадок (`GET /v1/firm/services`)
ID: 1 Яндекс · 2 Google · 3 2ГИС · 4 Zoon · 5 Yell · 6 MyReviews · 7 ПроДокторов ·
8 Flamp · 10 Otzovik · 12 Яндекс.Услуги · 13 Авито · 14 На Поправку · 15 Яндекс.Бизнес ·
16 СберЗдоровье · 17 Т-БАНК · 18 ВКонтакте · 19 Trustpilot · 21 IRecommend ·
22 Перекрёсток · 23 Metro · 24 Магнит.

---

## 4. Наблюдения для гипотез (по документации, без запросов)

1. **Смешение типов ID**: UUID для фирм + int для отзывов/тегов/ответов. `firm/create`
   возвращает int `id`, а `firm/view`/`firm/update` требуют UUID → проверить оба формата
   на одном объекте (может открыть обход проверки владельца).
2. **GET-эндпоинты с побочными эффектами**: `firm/delete`, `review/generate-answer`.
   Классика для CSRF/утечки через Referer/логи, но CSRF сам по себе вне scope — нужен
   серверный эффект на чужом объекте.
3. **`review/create` и `create-negative` публичные** — единственные точки без JWT,
   которые пишут данные. → загрузка файлов, XSS, спам.
4. **`review/index` без `firm_id`** отдаёт «все организации пользователя» → если фильтр
   не скоупится по владельцу, это массовое чтение чужих отзывов (раздел 3, «значительный объём»).
5. **`add-service.url`** — единственный пользовательский URL, который сервер, вероятно,
   тянет сам (парсинг) → SSRF-кандидат №1.
6. **`forgot-password` token** — прямо подпадает под «токен восстановления доступа» =
   авторизационные данные (раздел 5). Слабый/переиспользуемый/непривязанный токен = находка.
7. **`user/update` принимает `photo_upload`**, `firm/create` — логотип, `review/create` —
   до 10 изображений. Три точки загрузки на разных уровнях прав.
8. **AI-генерация по `review_id`** — если ownership не проверяется, можно получить
   текст, сгенерированный по чужому отзыву (утечка контента) — но контент отзывов
   публичен, поэтому нужен более сильный эффект (утечка системного промпта/чужих данных).

## 5. Что НЕ проверять (напоминание)
- Не массово перебирать `review_id`, `tag_id`, `answer_id`, `firm_id`.
- Не публиковать тестовые отзывы/payload в карточках **чужих** организаций.
- Не трогать тарифы/квоты/демо/парсинг-лимиты/автоответы — вне scope.
- Не считать `firm/view`, виджеты и `firm/services` уязвимостью.
