# Шаги 7.1–7.5 — загрузка файлов: РЕЗУЛЬТАТ

**Дата:** 06.12.2026, 12:03–12:45 (VM local) · **Хантер:** Al_x_Pv · **Аккаунт:** ACC1 `44021`
**Объекты:** своя фирма `96978`, свой профиль, свои отзывы `13388018/13388127/13388128`
**Вердикт:** **кандидатов нет (0 из 0)**. Механика загрузки разобрана полностью; RCE/XSS-класс
на `user/update` и `review/create` **не подтверждён по архитектуре**.
**Запросов к цели:** ~45 (из них 10 POST-записей, все — на свои объекты), rate ≤ 2 RPS.

---

## 7.1 — `user/update` (`ProfileForm[photo_upload]`): файловой записи нет

| Шаг | Запрос | Ответ |
|---|---|---|
| profile BEFORE | `GET /v1/user/profile` | 200, `image: ""` |
| upload | `POST /v1/user/update` + `photo_upload=probe.png` (70 б, валидный 1×1 PNG) | 200 «Данные пользователя отредактированы.» |
| profile AFTER | `GET /v1/user/profile` | `image = data:image/png;base64,iVBORw0KGgo…` (70 б) |

**Механика:** сервер не пишет файл на диск и не возвращает URL. Байты инлайнятся в БД как
`data:`-URI, **байт-в-байт** (`sha_match=yes`), без ре-энкодинга.
**Следствие:** классическая цепочка «загрузил `.php` → попал в webroot → RCE» здесь невозможна
по архитектуре. Логотип фирмы (`firm/create` → `Firm[photo_upload]`) — тот же механизм
(`firm/view` отдаёт `image` как data-URI).

---

## 7.2 — валидация типа в `user/update`

Скрипт: `_tools/upload_mime_probe.sh` · лог: `_session/_tmp/upload_mime_probe.txt`

| # | Содержимое | Имя | Заявленный `Content-Type` | HTTP | Что сохранилось |
|---|---|---|---|---|---|
| A | SVG + `<script>` | `probe.svg` | `image/svg+xml` | **200** | `data:image/svg+xml;base64,…`, 153 б, `sha_match=yes`, `<script>` на месте |
| B | `<?php echo "MR72_PHP"; ?>` | `probe.php` | `image/png` | **400** | `message: "image/tiff"` (сервер сам снюхал тип) |
| C | PNG-magic + PHP | `probe.png` | `image/png` | **400** | `message: "image/tiff"` |
| D | эталонный 1×1 PNG | `probe.png` | `image/png` | **200** | восстановление |

**Разграничение «чей MIME»** (`_tools/upload_mime_matrix.sh`):

| # | Содержимое | Имя | `Content-Type` | HTTP | MIME в `data:` |
|---|---|---|---|---|---|
| E | **SVG со скриптом** | `x.png` | `image/png` | 200 | **`image/png`** (`script=yes`) |
| F | PNG | `x.svg` | `image/svg+xml` | 200 | `image/svg+xml` |

**Вывод:** MIME для `data:`-URI берётся из **клиентского `Content-Type`**, а не из содержимого.
Отдельно есть серверная проверка *реального* типа (finfo) с allowlist'ом — не-картинка
(PHP, PNG+PHP) отбивается `400`. Итог: клиент управляет MIME, но **только внутри
картиночного allowlist'а** (SVG разрешён, PHP — нет).

**Побочно (info leak, low):** текст ошибки возвращает определённый сервером MIME
(`message: "image/tiff"`) — раскрывает работу finfo. Не находка сама по себе.

---

## 7.3 — где рендерится `image` (impact)

Скрипты: `_tools/render_recon.sh`, `render_js_analyze.sh`, `js_deep.py`, `js_sinks.py`
Логи: `_session/_tmp/render_recon.txt`, `render_js_deep.txt`, `render_js_sinks.txt`

**Факты:**
1. `GET /v1/firm/view?id=96981` отдаёт `image` как `data:image/png;base64,…` — публичный эндпоинт.
2. Публичная карточка — SPA (`/static/js/main.3e3265b5.js`, 7.75 МБ, React).
3. В бандле поле потребляется **только как `src` у `<img>`**:
   - `{src:e.image}` (лайтбокс-просмотр логотипа),
   - `{src:ne.image.content}` (превью в форме редактирования),
   - `{src:k}` где `k = firm.middle_page_config.filterPage.logo.content`.
4. **Навигационных синков для `image` нет:** `href:*.image` → 0, `window.open(...image)` → 0,
   `location.*= ...image` → 0. В `dangerouslySetInnerHTML` идёт только даты/HTML-контент статей
   (`j6()`, `I6()`, `D6()`), не изображения.

**Вывод:** `data:image/svg+xml` без base64-декодирования попадает в `src` у `<img>`.
Скрипты в SVG, загруженном как **изображение**, браузеры не исполняют → **stored XSS нет**.
Self-XSS в кабинете тоже отсутствует (тот же `<img>`).

---

## 7.4 — `review/create` (`image[]`, до 10): другое хранилище, файловая запись есть

Скрипты: `review_upload_baseline.sh`, `review_ext_probe.sh`, `review_ext_matrix.sh`,
`review_content_check.sh` · логи: одноимённые в `_session/_tmp/`

| # | Содержимое | Имя | HTTP | `images[]` в `review/index` |
|---|---|---|---|---|
| база | 2× валидный PNG | `base1/2.png` | 200 «Отзыв создан c 2 фото» | `id 515312/515313, extension "png"` |
| 7.4c | валидный PNG | **`x.php`** | **400** «Значение «Extension» неверно.» | — |
| G | SVG + `<script>` | **`x.svg`** | **400** «Значение «Extension» неверно.» | — |
| H | PNG | `x.jpg` | 200 | `id 515314, extension "jpg"` |
| **I1** | **`<?php echo "MR74E_PHP"; ?>`** | **`x.jpg`** | **200** «Отзыв создан c 1 фото» | `id 515315, extension "jpg"` |

**Вывод (3 факта):**
1. `extension` берётся из **имени файла клиента** (H: PNG-контент стал `jpg`).
2. Значение проверяется по **allowlist'у** расширений (php/svg → 400).
3. **Содержимое НЕ проверяется вообще** (I1: PHP-текст принят как `.jpg` → 200).

Файлы отзыва хранятся **не в БД** (в отличие от профиля): в JSON только `{id, review_id, extension, type}`.

---

## 7.5 — как сервер отдаёт файл: `GET /v1/review/image?id=<id>[&preview=1]`

Скрипты: `review_image_fetch.sh`, `review_image_serving.sh` · лог: `_session/_tmp/review_image_serving.txt`
Эндпоинт найден в публичном виджете: `_tools/review_img_widget_analyze.sh` → `/widget/dist/index.js`
(`getImage: r().get(apiPath + "review/image?id=" + e + (preview ? "&preview=1" : ""), {responseType:"blob"})`).

| Запрос | HTTP | `Content-Type` | `Content-Disposition` | Тело |
|---|---|---|---|---|
| `?id=515314` (реальный PNG, ext=jpg) | 200 | `image/jpeg` | `attachment; filename="515314.jpg"` | 70 б, sha совпал с исходником |
| **`?id=515315` (PHP-текст, ext=jpg)** | **200** | `image/jpeg` | `attachment; filename="515315.jpg"` | **26 б, байт-в-байт `<?php echo "MR74E_PHP"; ?>`** |
| `?id=515315&preview=1` | 404 | `application/json` | — | «Указанного фото не существует.» |

- Авторизация **не требуется** (публичный, как и отзывы).
- Для скрытых (`hidden=1`) отзывов — 404 (проверено до публикации) → скрытые фото не утекают.
- `X-Content-Type-Options: nosniff` в ответе отсутствует, **но** `Content-Disposition: attachment`
  вынуждает скачивание → инлайн-рендеринга нет.
- `Content-Type` выставляется **сервером по сохранённому расширению** (`jpg` → `image/jpeg`),
  а не по содержимому. Расширение `svg`/`php` в этот путь не попадает (отбито на 7.4c/G).

---

## Итоговая оценка

| Гипотеза | Статус | Основание |
|---|---|---|
| RCE через `user/update` | **невозможна** | файловой записи нет, только data-URI в БД |
| Stored XSS через SVG в профиле/логотипе | **не подтверждена** | рендер только `<img src>`, навигационных синков 0 |
| RCE через `review/create` | **не подтверждена** | хранилище не в webroot (отдача только через `review/image` blob), расширение по allowlist'у |
| Обход allowlist'а расширений | **заблокирован** | `php`, `svg` → 400 |
| Слабые проверки | **подтверждены** | содержимое не валидируется; MIME `data:`-URI — из клиента; nosniff нет |

**Что честно осталось непроверенным:** физический путь хранения файлов отзыва (не отдаётся ни в API,
ни в бандле; CDN-путь не раскрыт). Если хранилище окажется в webroot с исполнением PHP — I1 станет
предусловием RCE. Проверять это можно только по прямому согласованию (выход за рамки «чтения
`/etc/ufw/user6.rules`»).

---

## Побочные изменения состояния (свои объекты)

| Объект | Было | Стало | Откат |
|---|---|---|---|
| `profile.image` ACC1 | `""` | `data:image/png;base64,…` (1×1) | `ProfileForm[image]=` игнорируется → **не откатить** (безвредно) |
| Отзывы `13388018/13388127/13388128` (фирма 96978) | — | 3 тех. отзыва, `hidden=1, is_spam=1` | эндпоинта удаления отзывов нет; публично не видны |

---

## Remediation (что писать в рекомендациях)

1. **Валидировать содержимое, а не только расширение**: пере-энкодировать любое принятое изображение
   (GD/Imagick `imagecreatefromstring` → `imagejpeg`) и сохранять результат; исходные байты не хранить.
   Это одновременно закрывает I1 (PHP под `.jpg`) и SVG-полиглоты.
2. **Не доверять клиентскому `Content-Type`** при формировании `data:`-URI — вычислять MIME
   серверным finfo и отдавать только `image/png|jpeg|webp`.
3. **`X-Content-Type-Options: nosniff`** на всех ответах, отдающих пользовательский контент,
   и `Content-Security-Policy: sandbox` на эндпоинт отдачи файлов.
4. **Расширение — только из allowlist'а растра** (`png/jpg/webp`), SVG — запретить или
   санитизировать (`<script>`, `on*`, `xlink:href`).
5. Хранить файлы **вне webroot** и отдавать через контроллер (как сейчас) — сохранить это поведение,
   не «оптимизировать» в прямую раздачу из web-директории.
