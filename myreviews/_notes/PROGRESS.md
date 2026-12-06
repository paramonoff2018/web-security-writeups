# PROGRESS — журнал MyReviews (что уже проверено)

> Внешняя память. Обновлять **после каждого шага**. Не дублировать проверки.
> Формат: дата → актив → что проверяли → чем → результат → вердикт.

## Статус
- Программа: MyReviews (Craftum, Standoff 365), #2 / обновлённая
- Хантер: Al_x_Pv (`X-Bug-Bounty: Al_x_Pv`)
- Стадия: **Шаг 7 закрыт** — загрузка файлов разобрана, RCE/XSS **не подтверждён** (ATO на 5.1 тоже нет)
- Авторизованных запросов к цели: ~195 (шаги 1–7), rate ≤ 2 RPS
- Отчётов отправлено: 0
- Дедлайн: аккаунт ~7 дней (старт 05.12.2026)

### Сводка закрытых шагов (НЕ перепроверять)
| Шаг | Вектор | Вердикт |
|---|---|---|
| 1 | Маппинг эндпоинтов по Logger++ (71 уникальный) | карта готова, `_session/endpoints_map.md` |
| 2 | Tenant isolation `firm/*`, `surveys/*` (READ+WRITE) | **защищено**: чужое → 403/404, своё → 200 |
| 3 | `review/*`: create-answer / create-tag / complain / generate-answer | **ownership централизован**, 403 |
| 3.1 | `review/delete-answer`, `review/delete-tag` (параметры в query) | **403 на чужое** |
| 4 | SQLi: `sort`, `ReviewSearch[username]`, пагинация | **SQLi нет** (whitelist) |
| 5 | Mass assignment в `user/update` | **whitelist полей**, эскалации нет |
| 5 | `forgot-password` enumeration 200 vs 404 | ⛔ **вне scope** (раздел 6) |
| 5.1 | ATO через `token`+`password` в `forgot-password` | **шаг 2 недостижим**, ATO нет |
| 7.1–7.2 | `user/update` `photo_upload`: механика + валидация типа | **data-URI в БД**, диска нет; MIME из клиента, но finfo-allowlist |
| 7.3 | контекст рендеринга `image` на публичной карточке | **только `<img src>`**, навигационных синков 0 → XSS нет |
| 7.4 | `review/create` `image[]`: хранилище + валидация | **файловая запись есть**; extension из имени, allowlist; **содержимое не проверяется** |
| 7.5 | отдача файла `GET /v1/review/image` | 200 `attachment`, PHP-текст байт-в-байт; нет nosniff; вне webroot |

## Журнал

### 06.12.2026 — Шаги 7.1–7.5: загрузка файлов — ЗАКРЫТ (кандидатов нет, 0 из 0)
Полный протокол: `_session/STEP7-UPLOAD-RESULT.md`; журнал — `09-file-upload/README.md`.
Скрипты: `_tools/{upload_mime_probe,upload_mime_matrix,render_recon,render_js_analyze,js_deep,js_sinks,review_upload_baseline,review_ext_probe,review_ext_matrix,review_content_check,review_image_fetch,review_image_serving,review_img_widget_analyze}.sh`

**7.1 `user/update` `photo_upload`** → 200; `profile.image = data:image/png;base64,…`, байт-в-байт.
**Файловой записи нет** — файл инлайнится в БД. Классическое «.php в webroot → RCE» здесь невозможно.

**7.2 валидация типа** → SVG+`<script>` принят (200, `image/svg+xml`); PHP и PNG+PHP → 400 `message:"image/tiff"`.
**MIME для `data:`-URI берётся из клиентского `Content-Type`** (SVG-со-скриптом сохранён как `image/png`),
но есть отдельная finfo-проверка содержимого по картиночному allowlist.

**7.3 контекст рендеринга** → бандл `/static/js/main.3e3265b5.js` использует `image` **только как `src` у `<img>`**
(`{src:e.image}`, `{src:ne.image.content}`, `{src: middle_page_config.filterPage.logo.content}`).
`href`/`window.open`/`location` с `image` — **0 вхождений** → навигационного синка нет.
**Stored XSS через SVG не подтверждён.**

**7.4 `review/create` `image[]`** → другое хранилище, **файловая запись есть** (`images:[{id,review_id,extension,type}]`).
`extension` берётся из **имени файла клиента** (PNG как `x.jpg` → `extension:"jpg"`), проверяется по allowlist
(`php`, `svg` → 400 «Значение «Extension» неверно»). **Содержимое не проверяется:** PHP-текст как `x.jpg` → **200**.

**7.5 отдача файла** → публичный `GET /v1/review/image?id=<int>[&preview=1]` (найден в `/widget/dist/index.js`).
`id=515315` (PHP-текст, ext=jpg) → **200**, `Content-Type: image/jpeg`, `Content-Disposition: attachment; filename="515315.jpg"`,
26 б **байт-в-байт** `<?php echo "MR74E_PHP"; ?>`. `nosniff` нет, но `attachment` → инлайн-рендеринга нет.

**Вердикт:** RCE/XSS-класс **не подтверждён**. Слабые места зафиксированы (нет валидации содержимого,
MIME `data:`-URI из клиента, нет nosniff) — remediation в отчёте.
**Не проверено:** физический путь хранилища отзывов (не раскрывается). Требует согласования.
**Побочно:** в `profile.image` ACC1 остался тестовый 1×1 PNG (сбросить нельзя — `ProfileForm[image]` игнорируется);
на фирме 96978 три технических отзыва `13388018/13388127/13388128` (hidden/spam, публично не видны).

### 06.12.2026 — Шаг 5.1: ATO через токен сброса пароля — ЗАКРЫТ (не подтверждён)
Подробности: `_session/STEP5.1-RESULT.md`.
- Предусловие: `MR_ACC2_PASSWORD` валиден (`POST /v1/user/login` → **200**), маркер `Zz9!xQ7` → **400**.
- Контроль отката (`_tools/rollback_check.sh`): `update-password` old→old → **200**, логин до/после → **200**.
- Атака (`_tools/ato_reset_probe.sh`): `POST /v1/user/forgot-password?email=<свой>&token=<пусто|мусор>&password=MK`
  → **200 «Письмо с инструкциями отправлено»** в обоих случаях (сервер выполняет шаг 1, параметры игнорирует).
- Эффект: `login` маркером → **400**. Пароль не изменён → **ATO нет**.
- Побочно: серия auth-запросов → **429** «Слишком много запросов» (лимит по IP, окно тесное).
- Вердикт: шаг 2 через API недостижим **по дизайну**; направление закрыто, не повторять.

### 06.12.2026 — Шаг 5: JWT / mass assignment / forgot-password
- JWT: `alg HS256`, claims `iat,iss,aud,nbf,exp,data{id,email},jti`; `jti` = id пользователя,
  не идентификатор сессии → отзыва сессий нет по дизайну. TTL ≈ **166 дней**.
- Смена пароля **не отзывает старые JWT** (старый токен продолжал работать после смены).
- `user/update`: whitelist полей — `id/isPaid/isAdmin/role/email/telegram_chat_id` игнорируются.
- `forgot-password` шаг 1: только `?email=` в query (JSON/form/multipart → 400); токен в ответе не отдаётся.

### 06.12.2026 — Шаги 2–4 (кратко)
- `firm/*` и `surveys/*`: чужое → 403/404, своё → 200 (контроль обязателен). Защищено.
- `review/*`: на чужом объекте 403 приходит **раньше** бизнес-валидации → проверка в начале экшена.
- SQLi: `sort` — whitelist (работает только `id`), мусор игнорируется молча; фильтры параметризованы.

### Фаза 0 — создание каркаса и конспект API
- Создана структура `myreviews/` по образцу `timeweb/`, адаптирована под SaaS-отзывы:
  вместо биллинга — `05-firms-services/`, `06-reviews-answers/`, `11-widgets-public/`,
  `13-ai-features/`.
- Прочитано описание программы (разделы 1–12). Главное отличие зафиксировано:
  **тарифы/квоты/демо вне scope**, зачёт только по подтверждённому последствию.
- Снята документация API `https://myreviews.ru/api-docs` (HTTP 200, `nginx/1.28.3 (Ubuntu)`),
  законспектирована в `_program/API.md`. Сырьё — `01-recon/raw/api-docs.{html,txt}`.
- Стек (Wappalyzer от пользователя) зафиксирован в `01-recon/TECH.md`.
- Созданы `logs/` и `01-recon/filtered/` + парсер `_notes/parse_burp_log.py`
  (проверен на синтетическом примере: 5 записей → summary/api-map/auth-flags OK).
- **Активных запросов с авторизацией к цели не выполнялось.**

### Технические заметки по окружению
- Работа идёт на Kali VM (`/home/kali/pentest-ai/web-security-writeups/myreviews`), Python 3.14.8.
- Вывод терминала в чат не возвращается → пишем в файл и читаем; синхронизация `_session/` идёт с задержкой.
- `.env` грузить только через `_tools/envload.sh` (пароли со спецсимволами; значения не печатать).

## Блокеры
1. ~~`MR_ACC2_PASSWORD` неверный~~ — **снят 06.12.2026**: логин → 200, путь отката проверен.
2. ~~Нужна ссылка из письма для шага 2~~ — **не нужно**: шаг 2 через API недостижим, направление закрыто.
3. `user/add-role` по чужому email — нужно письменное согласование (раздел 3/8). Не делаем.
4. Rate-limit: достигнут **429** на auth-запросах — выдерживать паузы.

## Следующий шаг
Шаг 6 (понижён) — SSRF: `firm/iplocate-address?ip=`, `firm/add-service.url` (только `192.168.4.72:8000`,
нужно защищённое последствие). Далее Шаг 8 — второй/третий уровни загрузки (`firm/create` логотип — тот же
data-URI-механизм, что и профиль).

**Открытый вопрос для согласования:** физический путь хранилища файлов отзыва (кандидат RCE только если
webroot). Выходит за рамки «чтения `/etc/ufw/user6.rules`» — нужен письменный ответ.
