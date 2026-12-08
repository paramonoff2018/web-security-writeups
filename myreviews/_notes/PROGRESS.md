# PROGRESS — журнал MyReviews (что уже проверено)

> Внешняя память. Обновлять **после каждого шага**. Не дублировать проверки.
> Формат: дата → актив → что проверяли → чем → результат → вердикт.

## Статус
- Программа: MyReviews (Craftum, Standoff 365), #2 / обновлённая
- Хантер: Al_x_Pv (`X-Bug-Bounty: Al_x_Pv`)
- Стадия: **Шаги 7 (7.1–7.6), 8, 11, 12, 13, 14 и 15 закрыты** — RCE/XSS/BOLA не подтверждён нигде,
  путь хранилища **не раскрыт** (5/5 GET → 404), виджеты по XSS **чистые**, публичный API виджетов
  **без утечек** (`tags` — публичная фича-фильтр, BOLA `firm/tags` нет), логотип фирмы — **data-URI в БД**,
  `parent_id` **защищён** в update и create, XSS в идеях **опровергнут статикой** (DOMPurify),
  роли/команда **защищены** (`assignable:false` на владельца), write-каналы `firm/*` и CSV-экспорт
  **скоупятся по владельцу** (`widgetConfigs`, `ids[]`, `delete-config`, `add-clients`, `access`).
  Ответ команды программы 07.12.2026 — `_session/REQUEST-TO-PROGRAM.md`
- Авторизованных запросов к цели: ~260 (шаги 1–7 + вариант A + шаг 12), rate ≤ 2 RPS
- **Ждём письменного результата команды** (они проверяют достижимость директории загрузок и исполняемость)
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
| 7.5 | отдача файла `GET /v1/review/image` | 200 `attachment`, PHP-текст байт-в-байт; нет nosniff |
| 7.6 | Вариант A: 5 GET `review/image` по своим файлам | **все 404**, путь/CDN/редирект не раскрыт → вариант A исчерпан |
| 11 | Виджеты: stored XSS (текст отзыва, имя) + postMessage | **чисто**: React children экранирует; `message`-листенера нет |
| 12.1–12.3 | Публичный API виджета: утечка кабинетных полей | **PII нет**: публично 14 полей; `phone`/`email`/`user_id`/`hidden`/`status` отсутствуют |
| 12.4 | `tags` в публичном ответе виджета | **публичная фича-фильтр**, не утечка (см. журнал 12) |
| 12.5 | XSS через `noun`/`adj` тега (сервер НЕ фильтрует) | **стока нет**: React children; `__html` получает только дату/локали |
| 12.6 | BOLA `GET /firm/tags?id=<UUID чужой фирмы>` | **`id` уважается**, чужие теги не отдаются |
| 8 | `firm/create` логотип (`Firm[photo_upload]`) | **data-URI в БД**, файловой записи нет → RCE невозможен |
| 8 | `review/create-negative` `image[]` | **тот же allowlist** (`x.php` → 400), своего валидатора нет |
| 8 | `Firm[parent_id]` в `firm/update` (BOLA-write) | **защищено**: 400 «нельзя подчинять компанию другого пользователя» |
| 8 | `Firm[parent_id]` в `firm/create` (обход ветки) | **защищено**, тот же 400 |
| 8 | `Firm[article]` → stored XSS (идеи/комментарии) | **DOMPurify 3.4.12**, `ALLOWED_TAGS:[]` → XSS нет |
| 15 | `firm/update` + `Firm[widgetConfigs][*][widget_config]` | **ownership есть**: своя → 200 + эффект, чужая (int/UUID/новый configId) → 403 |
| 15 | `firm/get-data-csv?ids[]` | **поэлементный скоупинг**: смешанный массив → только своя строка |
| 15 | `firm/delete-config` (`widgetId`) | **ownership раньше валидации**: своя 500, чужая 403 |
| 15 | `firm/add-clients` (`phone[]`) | **симметричный контроль**: своя 200 (оба), чужая 403 |
| 15 | `firm/access?level=` (7 значений) | `true` только на своей; `level` игнорируется |
| 15 | `firm/start-service-answer-request` | 403 и на своей → гейт по тарифу → **не проверено** |

## Журнал

### 08.12.2026 — Шаг 15 (`firm/*`: `widgetConfigs`, CSV, `delete-config`, `add-clients`, `access`): ЗАКРЫТ
Протокол: `_session/STEP15-RESULT.md` · журнал: `05-firms-services/README.md` ·
скрипты: `_tools/step15_{widgetcfg_recon.sh,widget_config.py,csv_access.py,diff.py,csv_contract.py}` ·
логи: `_session/_tmp/step15_{recon,widget_config,csv_access,diff}.txt`

- **`firm/update` + `Firm[widgetConfigs][*][widget_config]` — ownership ЕСТЬ (новый канал записи).**
  В шаге 8 проверялся только `parent_id` — «соседнее» поле того же экшена. Здесь контроль: своя фирма
  + `widgetConfigs[1][widget_config].siteLink=<маркер>` → **200**, эффект виден и в `firm/view`,
  и в **публичном** `widget/get-firm?config_id=1` (`widgetConfig.id=22595`); откат исходным JSON →
  `siteLink=''`, `styles_len=1951` байт-в-байт. Атаки: чужая фирма по **int**, по **UUID**,
  **создание нового** `configId=9`, `Firm[middle_page_config]`, ACC2 → моя (`widgetConfigs`,
  `widget_places`) → **403 все шесть**. Проверка стоит на входе экшена, до разбора `configId`.
- **`firm/get-data-csv?ids[]` — поэлементный скоупинг.** Отдельная ветка, не `review/download-csv`
  (там `ReviewSearch[firm_id]`). Своя фирма → строка `Bug-Bounty;96978;4.6;4;2`; без `ids[]` → все
  свои (96978, 96979); чужая в `ids[]` → **только шапка**; **смешанный** `ids[]=96978&ids[]=97071` →
  **одна строка, своя**. Фильтрация по каждому id, а не «всё или ничего». `ids[]=<UUID>` → 500 (generic).
- **`firm/delete-config` — GET с побочным эффектом, ownership раньше валидации.** Контроль «свой → 200»
  потребовал бы удалить единственный виджет, поэтому применён **дифференциальный контроль**:
  `widgetId=999999` на своей фирме → **500** (дошло до обработки id), на чужой (int и UUID) → **403**.
- **`firm/add-clients` (`phone[]`) — симметричный контроль.** Своя фирма → **200** у обоих аккаунтов,
  чужая (int и UUID) → **403**. Сервер **не валидирует формат телефона** (маска только в клиенте).
  ⚠️ `phone[]=1` реально записал клиента `"1"` в 96978 и 97071; read/delete-эндпоинта в бандле нет — откат невозможен.
- **`firm/access?level=` — 24 GET по 7 значениям** (`view/edit/admin/owner/delete/manage/""`) в обе
  стороны: `true` только на своей фирме, `false` на чужой при любом `level` → сервер `level`
  **игнорирует**, проверка строже интерфейса. Несуществующая → 404 (оракул существования, enumeration вне scope).
- **`firm/start-service-answer-request` — НЕ ПРОВЕРЕНО:** 403 и на **своей** фирме (`service=999`) →
  гейт по правам/тарифу, а не ownership; тарифы вне scope.
- **Методический урок:** когда контроль требует необратимого действия (удаление виджета, сообщение
  клиенту), контроль строится на **невалидном параметре** — разница кодов «своя 500/400 vs чужая 403»
  доказывает порядок проверок без единого изменения данных.

### 07.12.2026 — Шаг 8 (`firm/create` логотип + `review/create-negative`): ЗАКРЫТ — кандидатов нет
Протокол: `_session/STEP8-RESULT.md` · журнал: `09-file-upload/README.md` ·
скрипты: `_tools/{step8_static_recon,step8_baseline,step8_negative_upload,step8_groups_recon,
step8_parent_id_bola,step8_create_parent_id}.sh`, `_tools/step8_{bundle_scan,render_scan,
contract_scan,article_scan,sanitizer_check,purify_config}.py`
Запросов: 4 GET статики + 6 GET API + 7 изменяющих (все на **своих** объектах, все откачены/проверены).

- **`firm/create`/`update` `Firm[photo_upload]` — логотип в БД, не файл.** `firm/view?id=96981` →
  `image = "data:image/png;base64,…"`. Файловой записи нет → RCE-класс через логотип невозможен
  (в отличие от `review/create`, где файл пишется на диск). Контекст рендеринга в бандле —
  только `<img src={…content}>`, навигационных синков нет → XSS нет.
- **`review/create-negative` `image[]` — тот же allowlist, что в `review/create`.**
  Контроль: PNG как `x.png` → **200** («Отзыв создан c 1 фото», `extension:"png"`, review `13395737`).
  Атака: тот же PNG как `x.php` → **400** «Значение «Extension» неверно». Своего валидатора нет.
- **`Firm[parent_id]` — BOLA-write опровергнут (новый канал записи, ранее не проверялся).**
  Модель: у аккаунта группа + дочерняя фирма (ACC1 `96979`←`96978`; ACC2 `97072`←`97071`).
  Контроль: `firm/update?id=96981 parent_id=96979` (своя группа) → **200**, child появился.
  **Атака: `parent_id=97072` (чужая группа ACC2) → `400 "Вы не можете подчинять компанию компании
  другого пользователя!"`** — проверка владельца группы **явная и текстовая**.
  Обход через другую ветку: `firm/create` с тем же `parent_id` → **тот же 400**. Состояние после:
  `96981.parent_id=null`, группа ACC2 содержит только `97071`.
  (В шагах 2–3 `firm/update` проверялся только по `name/address` → 403; `parent_id` — отдельный канал.)
- **`Firm[article]`/идеи — stored XSS опровергнут СТАТИКОЙ.** В бандле три `__html` с
  пользовательскими данными (`Q6(i.content)`, `I6(o)`, `j6(de)`), но все три — **DOMPurify 3.4.12**,
  а не identity: `E6 = e => e.replace(/\r?\n/g,"<br>").split(/<br\s*\/?>/gi).map(x=>b6.sanitize(x,C6)).join("<br>")`.
  Политики: `C6` — `ALLOWED_TAGS:[]`, `ALLOWED_ATTR:[]`; `w6` — только `br,p,strong,em,u,s,code,pre`;
  `FORBID_TAGS` включает `script,style,iframe,svg,img,...`; `USE_PROFILES:{html:!0,svg:!1,mathMl:!1}`.
  **Вывод без единого запроса** — если бы пошли в живые тесты, получили бы ложноположительный отчёт.
- **Откат:** `96981` = `parent_id:null, name:'Test-user', address:'Без адреса', type:5,
  product_category:chr`; составы групп обеих аккаунтов прежние; новый отзыв `13395737` — свой,
  `hidden/spam`. `firm/update` перетирает все переданные поля → в каждом запросе передавались
  `name/address/type/product_category` (восстановлены из `01-recon/filtered/bodies/`).

### 07.12.2026 — Шаг 12 (публичный API виджетов): ЗАКРЫТ — кандидатов нет
Протокол: `_session/STEP12-TAGS-RESULT.md` · журнал: `11-widgets-public/README.md` ·
скрипты: `_tools/{widget_internal_tags_leak.sh,widget_tags_semantics.sh,widget_tags_semantics2.sh,
widget_tags_semantics3.sh,widget_tag_xss.sh,firm_tags_bola.sh,firm_tags_bola2.sh}`
Запросов: ~60 (12 изменяющих — все на **своих** объектах, все откачены).

- **Контракт `create-tag` в `_program/API.md` неполон.** `ReviewTag[content]` **игнорируется**
  (в ответе всегда `"#_"`). Реально работают `ReviewTag[noun]` и `ReviewTag[adj]` — установлено
  по исходнику кабинета: `addTag(){ r.append("ReviewTag[noun]",t); r.append("ReviewTag[adj]",n) }`,
  рендер `["#", (adj||noun||"").replace(/^#+_?/,"")]`. Тег = `#<adj>_<noun>`, `content` — производное.
- **12.4 `tags` в публичном виджете — ДА, отдаётся дословно и сразу** (без правки `widget_config`):
  `{"content":"#_мошенник","noun":"мошенник","manual":true}`; `get-firm` → `nouns:["мошенник"]`;
  `firm/tags?id=<UUID>` → `[{"noun":"мошенник","amount":1}]`.
  **Но это задуманная публичная фича:** в `index.js` теги — фильтр отзывов
  (`reviews.filter(n => jn(n.tags, e))`, `filterReviewsByTagHandler`, `clearFilterHandler`),
  список для UI берётся из `widget_config.tags`. По разделу 7 это не «внутренние теги» → **не в отчёт**.
- **12.5 XSS через `noun`/`adj` — закрыт.** Сервер **не фильтрует**: `noun=q"<i>mrx2</i>q` сохранён
  и отдан в публичный JSON дословно, без `&lt;`. Но стока нет: тег рендерится React-детьми;
  в `index.js` все 18 `__html` — внутренности React/styled-components, форматтер даты и статические
  словари локализации; `outerHTML`=0, `document.write`=0, `insertAdjacentHTML` — только статические
  `<style>`. «Нет валидации без исполнения» по письму команды = **не уязвимость**.
- **12.6 BOLA `firm/tags` (кандидат №16) — закрыт.** Ранее был «неинформативен» (нечем наполнить).
  Теперь: свой JWT + UUID **чужой** фирмы ACC2 → 200, но вернулся **пустой** список, свой тег
  не утёк → **`id` уважается**. Без JWT → корректный 401. Наблюдение (не в отчёт): на чужой UUID
  отдаётся 200 вместо 403 — расхождение в модели отказа без раскрытия данных.
- **Откат проверен:** все теги удалены (`delete-tag` → 200), 5 отзывов `hidden=true spam=true tags=null`,
  `firm/tags` → `[]`, публичный виджет → `[]`.


### 07.12.2026 — Шаг 11 (виджеты, XSS): ЗАКРЫТ — кандидатов нет
Протокол: `_session/STEP11-WIDGETS-RESULT.md` · журнал: `11-widgets-public/README.md` ·
скрипты: `_tools/{widget_enum_bundles.sh,widget_sinks_scan.py,widget_html_sinks_exact.py,
widget_xss_trace.py,widget_postmessage_audit.py,widget_msg_handler_extract.py,widget_eventbus_origin.py}`
Запросов: **11 GET публичной статики** `/widget/dist/*.js`, 0 авторизованных, 0 изменяющих.

- Собрано **5 настоящих бандлов**: `index.js` (928К), `blockWidget.js` (433К), `tileWidget.js` (501К),
  `customBadgeWidget.js` (350К), `badgeWidget.js` (268К). Остальные имена (`sliderWidget`, `reviewsWidget`,
  `carouselWidget`, `widget`, `loader`, `main`) — **SPA-заглушка 4038 б**.
- **Гипотеза «stored XSS через текст отзыва» — ОПРОВЕРГНУТА.** Первичный скан дал
  `dangerouslySetInnerHTML` рядом с `review-description` — **ложное срабатывание**. В `__html` идут
  только форматтер даты `(0,un.n)(lang,date_create)` и статические словари локализации. Текст отзыва
  и `username` передаются React `children` → экранируются. Форматтер даты (модуль 439) возвращает
  только `toLocaleDateString({day,month})`.
- **Гипотеза «XSS через postMessage» — ОПРОВЕРГНУТА.** Обработчик `_subscribeIframeMessage`
  (`subscribe("message", i)`, принимает `sendStylesAction`+`styles` **без проверки origin**) подписан
  на **внутреннюю `_eventBus`**, не на `window`. Сплошной поиск по 5 бандлам:
  `addEventListener("message")` → **0**, `publish("message")` → **0** → обработчик извне недостижим.
- `eval` → 0, `document.write` → 0, `setTimeout("str")` → 0, `javascript:` → 0, `location.*=` → 0.
- Побочно (hardening): `addFontForWidget` подставляет `fontFamily` в `<link href="fonts.googleapis.com">`
  (конфиг владельца сайта → не XSS, но внешний запрос).

**Вердикт:** класс XSS в виджетах закрыт. Статикой не перепроверять — все бандлы разобраны.

### 07.12.2026 — Шаг 7.6 (Вариант A): отдача своих файлов — ЗАКРЫТ (путь не раскрыт)
Протокол: `_session/VARIANT-A-RESULT.md` · скрипт: `_tools/review_image_path_probe.sh` ·
лог: `_session/_tmp/review_image_path_probe.txt`.
Основание: ответ команды — «не более пяти GET … для ваших собственных файлов, только анализ
ответов, заголовков и редиректов … не переходить по обнаруженным путям … новые файлы не загружать».

- **5/5 GET** `GET /v1/review/image?id=<свой>` (515312, 515313, 515314, 515315, 515315&preview=1),
  **без `-L`**, без загрузок, без `*-switch` (состояние объектов не менялось), пауза 3 с.
- **Все 5 → 404** `{"name":"Not Found","message":"Изображение не найдено"}` (111 б, sha `c4b779…`).
  Заголовки: `server: nginx/1.18.0 (Ubuntu)`, HSTS, `access-control-expose-headers`, `vary`.
  **Нет** `Location`, `X-Accel-Redirect`, `X-Sendfile`, CDN-домена, видимого пути.
- **Причина 404:** все свои отзывы снова `hidden=true`/`is_spam=true` (авто-модерация); отдача
  файла скрытого отзыва → 404 (тот же признак, что в 7.5). Получить 200 = снять `hidden`
  (смена состояния + запросы сверх бюджета) → **не делаем**.
- **Вердикт:** физический путь хранилища **не раскрыт**, вариант A исчерпан. Направление закрыто
  до письменного ответа команды (они сами проверят достижимость директории и исполняемость кода).

### 07.12.2026 — Ответ команды программы: что изменилось в границах
- **Q1** «нет валидации содержимого + нет nosniff» — **само по себе не уязвимость**; в отчёт не идёт.
  Шаг 7.x → **N/A** (ожидаемость уточняют у команды сервиса).
- **Q2** `/etc/ufw/user6.rules` — правило применяется **только при уже найденном** произвольном
  чтении файлов; искать способ «дополнительными опасными проверками» **нельзя**; читать только этот
  файл; одного достоверного ответа достаточно; не публиковать целиком.
- **Q3** Вариант A (≤5 GET) — **разрешён и выполнен** (см. выше).
- **Q4** Вариант B (в т.ч. безвредный маркер-файл) — **запрещён**; PoC согласуют отдельно письменно.
- **Q5** Чужие данные, перебор путей/объектов, выход за scope, опасные загрузки, изменение чужих
  файлов, влияние на доступность — **запрещены** (без изменений).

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

**Блокировка:** направление «загрузка файлов / webroot» закрыто до письменного ответа команды
(они сами проверяют достижимость директории и исполняемость кода). Вариант B запрещён.
Правило `/etc/ufw/user6.rules` неактивно — произвольного чтения файлов не найдено.

Свободные (незаблокированные) направления, не требующие согласования:
1. **Шаг 6 (SSRF)** — `firm/iplocate-address?ip=192.168.4.72`; только с защищённым последствием,
   иначе фиксируем «не подтверждено». Уже известно: `?ip=5.227.47.2` → 200, 2573 б.
2. **Шаг 13 (AI-фичи)** — `review/generate-answer`: контроль в шаге 3 не удался
   («Неверный статус ответа»), направление ни подтверждено, ни опровергнуто.
   Требует отзыва в подходящем статусе; квоты — вне scope, смотреть только утечку контекста.

~~3. Публичный API виджетов~~ — **закрыто шагом 12** (см. журнал): PII нет, `tags` — публичная
фича-фильтр, XSS-стока нет, BOLA `firm/tags` нет.
~~4. Шаг 8~~ — **закрыт 07.12.2026**: логотип в БД, `create-negative` = общий allowlist,
`parent_id` защищён и в update, и в create, XSS в идеях опровергнут статикой (DOMPurify).

**Закрыто и не перепроверять:** IDOR `firm/*`/`surveys/*`/`review/*`, SQLi, mass assignment,
ATO через сброс пароля, загрузка файлов (7.1–7.6), **XSS в виджетах (11)**,
**публичный API виджетов (12)**, **шаг 8 (`firm/create`, `create-negative`, `parent_id`, `article`)**.
