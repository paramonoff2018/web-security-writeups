# ENDPOINTS MAP — MyReviews (Шаг 1, маппинг по экспорту Logger++)

> Источник: `LoggerPlusPlus.json` (294 МБ, 440 записей), окно **05.12.2026 02:25–03:03**.
> Разбор: `_notes/parse_loggerpp2.py` → `01-recon/filtered/{api-map,endpoints-detail,params,summary,hosts}.txt`,
> тела whitelisted-запросов (секреты замаскированы) → `01-recon/filtered/bodies/`.
> Сырьё и выжимки в git не попадают (`.gitignore`).
> **Все выводы ниже — из лога. Что не проверено — помечено «не проверено».**

---

## 0. Санитарная проверка лога

| Проверка | Результат |
|---|---|
| Записей | 438 разобрано (1 битая), 12 статики |
| Хосты | `myreviews.dev` 430 · `myreviews.ru` 4 · **`nuc-cdp.digital.gov.ru` 2 · `nuc-cdp.voskhod.ru` 2** |
| ⛔ Вне scope | `nuc-cdp.*` (сертификаты НУЦ Минцифры) — **в анализ не берём, в отчёты не идут** |
| Статусы | 200×425 · 206×11 (видео) · 502×1 · **-1×1** (`POST /v1/user/login` — запрос оборван/не отвечен) |
| Авторизация | `Bearer` в 395 запросах, `Cookie` в 425, `X-Bug-Bounty` в 434 → лог **авторизованный** |
| Тела запросов | `AsBase64` присутствует, но мы его **не декодировали**; тела брали из поля `Body` |

**Найденные секреты в логе (НЕ копировать в отчёты):** JWT в `POST /auto-login?jwt=<JWT>`,
пароли в телах `user/login`, `user/update-password`. В выжимках замаскированы, скан на утечку — 0 совпадений.

---

## 1. Свои объекты (из лога — факты)

| Объект | Значение | Где видно |
|---|---|---|
| `profile.id` аккаунта #1 | **44021** | payload JWT в `auto-login` (base64) |
| email аккаунта #1 | `alek.paramonoff2018@yandex.ru` | `LoginForm[email]`, JWT payload |
| Организация #1 (основная) | **96978** | `firm/access?id=96978`, `review/index?firm_id=96978` |
| Организация #2 (создана и **удалена**) | 96980 | `firm/create` 02:56:13 → `firm/delete?id=96980` 02:56:41 |
| Организация #3 | **96981** | `firm/create` 02:58:24 → `firm/update?id=96981` 02:58:25 |
| Survey | **2009** | `POST /v1/surveys` → `GET /v1/surveys/2009` |
| Idea | **301** (чужая), **302** (своя) | `idea/view?id=301` до `idea/create` |
| Второй аккаунт (`role-users`) | есть (`GET /v1/user/role-users` 200, 78 байт) | 02:26:41 |

⚠️ **Важно:** все `firm/*` в логе шли по **числовому** `id` (96978), хотя документация обещает UUID.
UUID своей фирмы встречается только в публичном виджете: `ef33b14a-c1e5-4096-9214-1ab2d81c7845`.
→ гипотеза «смешение int/UUID» **подтверждена наблюдением**, но не проверена на чужом объекте.

---

## 2. ВЕКТОР A — IDOR / Tenant Isolation

> Правило: публичное (`firm/view`, виджеты, `firm/services`, `firm/access=false`) — **не IDOR**.
> Ищем только write/read **кабинетных** данных чужой организации.

### A1. Write / delete — высший приоритет (действие от имени чужой фирмы)

| Метод | Endpoint | Параметр | Наш объект | Что подставить | Риск |
|---|---|---|---|---|---|
| POST | `/v1/firm/update` | `id` (query) + multipart `Firm[...]` | 96978 | чужой `id` | правка чужой карточки |
| GET | `/v1/firm/delete` | `id` (query) | 96980 (уже удалена) | чужой `id` | **удаление чужой фирмы GET-запросом** |
| POST | `/v1/firm/add-service` | `id` (query) + `{"service":N,"url":"..."}` | 96978 | чужой `id` | привязка площадки чужой фирме |
| POST | `/v1/firm/delete-service` | `id` (query) + `service` | 96978 | чужой `id` | отвязка чужой площадки |
| GET | `/v1/firm/delete-config` | `id`, `widgetId` | 96978 | чужой `id` | удаление конфига виджета |
| POST | `/v1/user/add-role` | multipart `UserRole[role_id]`,`[user_email]` | — | **свой email + чужой role_id** | выдача себе роли чужого тенанта |

### A2. Read — кабинетные данные (не публичные)

| Метод | Endpoint | Параметр | Наш объект | Что подставить |
|---|---|---|---|---|
| GET | `/v1/firm/tags` | `id` | 96978 | чужой `id` |
| GET | `/v1/review/index` | `ReviewSearch[firm_id]` | 96978 | чужой `firm_id` |
| GET | `/v1/firm/get-counts-data` | `id`, `from`, `to`, `period` | 96978 | чужой `id` |
| GET | `/v1/firm/get-line-chart` | `id`, `service`, `rating`, … | 96978 | чужой `id` |
| GET | `/v1/firm/get-avg-chart` | `id`, `history`, … | 96978 | чужой `id` |
| GET | `/v1/firm/get-pie-chart` | `id`, … | 96978 | чужой `id` |
| GET | `/v1/survey/responses` | `id` | 2009 | чужой `id` |
| GET | `/v1/surveys/{int}/results` | path | 2009 | чужой `int` |
| GET | `/v1/surveys/{int}/export` | path + `format` | 2009 | чужой `int` |
| GET | `/v1/user/get-firm` | — | свой | чужой контекст (не проверено) |
| GET | `/v1/user/role-users` | — | свой | список юзеров фирмы |
| GET | `/v1/firm/index` | `FirmSearch[type]`, `fields`, `per-page` | свои | `fields=*`, `per-page=500` |

### A3. Отзывы/теги/ответы (int-ID) — из документации, в логе не встречались

`review/create-tag?review_id=`, `review/delete-tag {tag_id}`, `review/create-answer?review_id=&complain=`,
`review/delete-answer {answer_id}`, `review/generate-answer?review_id=` — **не проверено** (нет своих отзывов в логе).

### A4. Наблюдение «объём данных» (для отчёта важно)

`GET /v1/firm/index?FirmSearch[type]=5&per-page=50` → **250 750 байт** ответа,
`GET /v1/firm/view?id=96981&demo=1` → **251 178 байт**. Это аномально много для одной карточки —
вероятно, вложенные `firms`/`widgetConfigs`/`services`. Проверить, нет ли в ответе чужих данных.
`per-page=500` принимается (7 запросов) — но массовая выгрузка = нарушение правил, не делаем.

---

## 3. ВЕКТОР B — SSRF (парсер)

| Метод | Endpoint | Параметр | Статус в логе | Комментарий |
|---|---|---|---|---|
| POST | `/v1/firm/add-service` | **`url`** | `{"service":6,"url":"enabled"}` — 200 | Поле `url` шлётся как флаг, не URL. **Настоящий URL парсера не подтверждён** |
| GET | `/v1/firm/iplocate-address` | **`ip`** | `?ip=5.227.47.2` → 200, 2573 б. | Сервер сам делает lookup по нашему IP → **SSRF-кандидат** |
| GET | `/v1/widget/get-firm/{uuid}` | `LogCreateForm[*][url]` | `https://myreviews.dev` | URL из query уходит в лог-форму (возможен outbound) |

**Разрешено:** только `192.168.4.72:8000`, только с защищённым последствием (не blind).
**Запрещено:** другие приватные адреса, metadata, сканирование портов, OOB-callback.

Что проверить (по одному запросу, без серий):
1. `add-service` с `url` = `http://192.168.4.72:8000/` → есть ли признак, что сервер **сходил** по адресу
   (в ответе/времени/последующем `firm/view`).
2. `iplocate-address?ip=192.168.4.72` → отдаёт ли внутренние данные локатора.
3. Поля `service` (int 1–24) — не URL, SSRF маловероятен.

---

## 4. ВЕКТОР C — Account Takeover (ATO)

| Метод | Endpoint | Что в логе | Вектор |
|---|---|---|---|
| POST | `/v1/user/login` | `LoginForm[email]`,`[password]` multipart, **status -1** | rate limit/блокировка — не перебирать |
| POST | `/auto-login` | **`?jwt=<JWT>&return_to=%2Ffirm%2Flist`** | JWT в URL → Referer/логи/история; сессия без пароля |
| GET | `/login?return_to=` | `return_to=%2Ffirm%2Flist` | open redirect (вне scope сам по себе) |
| POST | `/v1/user/update-password` | `UpdatePasswordForm[password,password_confirm,old_password]` | смена пароля; инвалидация старых JWT? |
| POST | `/v1/user/update` | `ProfileForm[name,surname,about,phone,timezone,url]` | **mass assignment** (`email`, `id`, `telegram_chat_id`) |
| POST | `/v1/user/add-role` | `UserRole[role_id]=2`, `UserRole[user_email]` | **выдача роли по email** — эскалация/чужой юзер |
| GET | `/v1/user/tg-token` | 200, 110 б. | токен Telegram-бота = адресат уведомлений |
| GET | `/v1/user/carrot-token` | 200, 126 б. | сторонний токен |
| GET | `/v1/user/search` | `?query=reclamayan%40yandex.ru` → 200 | **поиск юзера по email** (enumeration вне scope, но утечка — да) |
| — | `/v1/user/forgot-password`, `/v1/user/join-by-email` | **в логе отсутствуют** | не проверено |
| GET | `/v1/user/profile` | 200, 790 б. | claims/JWT |

---

## 5. Эндпоинты вне трёх векторов (зафиксированы, не приоритет)

- **Тарифы/оплата — ⛔ вне scope:** `plan/current`, `plan/last`, `plan/list`, `plan/index`,
  `plan/calc-price`, `plan/buy`, `/paywall`, `demo=1`.
- **Идеи/фидбек:** `idea/`, `idea/view`, `idea/comments`, `idea/tags`, `idea/statuses`, `idea/create`.
- **Прочее:** `visit` (POST/OPTIONS), `manifest.json`, `/videos/*.mov`, `firm/services`,
  `firm/service-image`, `widget/get-reviews/{int}`.

---

## 6. ТОП-3 ДЛЯ BURP REPEATER (проверить прямо сейчас)

> Все запросы — через прокси `127.0.0.1:8080`, с заголовком `X-Bug-Bounty: Al_x_Pv`.
> **Нужен второй аккаунт (#2) со своей организацией** — иначе проверка «чужого» ID невозможна.
> Номера 96978/96981 — **свои**; «чужой» берём из аккаунта #2 (создаём сами).

### 🥇 Приоритет 1 — `POST /v1/firm/update?id=<ЧУЖОЙ_ID>` (write-IDOR)
Почему: прямое попадание в раздел 3 «действие от имени чужой организации», серверный эффект
подтверждается вторым запросом. В логе этот эндпоинт уже отрабатывал 200 на **своей** фирме.

```http
POST /v1/firm/update?id=96978 HTTP/1.1
Host: myreviews.dev
Authorization: Bearer <JWT_ACC1>
X-Bug-Bounty: Al_x_Pv
Content-Type: multipart/form-data; boundary=----X

------X
Content-Disposition: form-data; name="Firm[name]"

AlxPv IDOR probe
------X--
```
Шаги: 1) под acc#1 — убедиться, что 200 и имя изменилось (baseline на **своей** фирме);
2) подставить `id` фирмы acc#2 → ожидаемо 403/404; если 200 → 3) `GET /v1/firm/view?id=<id>` **под acc#2**
и проверить, что имя реально изменилось. **Стоп после подтверждения.**
Точный набор полей формы — `01-recon/filtered/bodies/v1_firm_update_POST.txt`.

### 🥈 Приоритет 2 — `POST /v1/user/add-role` (эскалация роли / чужой юзер)
Почему: единственный найденный эндпоинт, который принимает **чужой email** и выдаёт роль.
Тело уже известно из лога (200 OK): `UserRole[role_id]=2`, `UserRole[user_email]=<свой второй email>`.

```http
POST /v1/user/add-role HTTP/1.1
Host: myreviews.dev
Authorization: Bearer <JWT_ACC1>
X-Bug-Bounty: Al_x_Pv
Content-Type: multipart/form-data; boundary=----X

------X
Content-Disposition: form-data; name="UserRole[role_id]"

2
------X
Content-Disposition: form-data; name="UserRole[user_email]"

<email аккаунта #2>
------X--
```
Шаги: 1) отправить на **свой** acc#2; 2) под acc#2 `GET /v1/user/roles` / `user/role-users` — появилась ли роль;
3) **ключевая проверка:** `role_id` чужой роли / email **чужого** пользователя (только после согласования —
это уже доступ к чужому аккаунту). Ожидаемо 403; 200 = эскалация.

### 🥉 Приоритет 3 — `GET /v1/firm/iplocate-address?ip=192.168.4.72` (SSRF-кандидат)
Почему: единственный эндпоинт, где сервер сам обрабатывает **произвольный IP** из параметра.
В логе — 200 и 2573 байта на публичный IP `5.227.47.2`.

```http
GET /v1/firm/iplocate-address?ip=192.168.4.72 HTTP/1.1
Host: myreviews.dev
Authorization: Bearer <JWT_ACC1>
X-Bug-Bounty: Al_x_Pv
```
Что смотреть: ответ на приватный адрес vs публичный (разные ли тела/ошибки/время).
**Blind/просто достижимость — не принимается.** Нужно защищённое последствие: данные из `192.168.4.72:8000`
в ответе. Если ответ пустой/ошибка — фиксируем «не подтверждено» и идём дальше.
Альтернатива для парсера: `POST /v1/firm/add-service?id=<своя>` с `{"service":N,"url":"http://192.168.4.72:8000/"}`.

---

## 7. Софт и методы (разрешённые скоупом, прикручены к векторам)

| Вектор | Инструмент / метод | Зачем | Ограничение |
|---|---|---|---|
| A (IDOR) | **Burp Repeater** вручную, 1–2 запроса на объект | сравнение ответов acc1/acc2 | без перебора ID |
| A | **Autorize** (Burp BApp) | автоматически ловит рассинхрон прав по всей сессии | не долбить массово |
| A | `diff` ответов (Burp Comparer) | отличить «своё» от «чужого» | — |
| B (SSRF) | ручной Repeater + `192.168.4.72:8000` | проверка outbound | только этот адрес |
| B | `curl` через прокси для тайминга (`-w %{time_total}`) | косвенный признак запроса | ≤2 RPS |
| C (ATO) | **jwt_tool** (проверка подписи/`alg:none`/kid) | JWT-анализ | не брутить секрет |
| C | **Burp JWT Editor** | правка claims в Repeater | — |
| C | ручной mass assignment (`user/update`) | лишние поля | 1 запрос |
| Все | `ffuf`/`gobuster` — **только** по своим путям, не по ID | — | перебор ID запрещён |
| Все | **Logger++** + `_notes/parse_loggerpp2.py` | персистентность (Burp Community не хранит историю) | — |

⛔ Не используем: сканеры с активными payload (DoS-риск), брутфорс, `nuclei` по чужим путям,
перебор ID/email, нагрузочные серии.

---

## 8. Что НЕ делать (напоминание из scope)

- Не считать уязвимостью: `firm/view`, `widget/*`, `firm/services`, `firm/access=false`, `demo=1`.
- Не трогать тарифы/квоты/оплату (`plan/*`, `paywall`).
- Не публиковать отзывы/payload в карточках **чужих** организаций.
- Не перебирать `id`, `review_id`, `tag_id`, `answer_id`, `firm_id`, email.
- Не ходить на `nuc-cdp.*` (вне scope, случайно попали в лог).
- Не делать DELETE/массовые POST без подтверждения Инженера.

---

## 9. Открытые вопросы (нужен ответ Инженера)

1. **Второй аккаунт** — создан? Нужен `profile.id` и `firm.id` аккаунта #2 для честной проверки «чужого» ID.
2. `.env` — заполнен JWT аккаунта #1? (в логе JWT есть, но он мог протухнуть: `exp` из payload = 2027-05).
3. Подтвердить: `add-role` с email **чужого** пользователя — только после письменного согласования
   (это уже доступ к чужому аккаунту, раздел 3/8).
4. Логин `POST /v1/user/login` в логе **не завершился** (status -1) — вход был через `/auto-login?jwt=`.
   Это штатный механизм или обход? Уточнить, откуда взялся JWT для `auto-login`.
