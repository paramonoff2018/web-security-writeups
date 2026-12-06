# 09-file-upload — Загрузка файлов, LFI/RFI

## Три точки загрузки
| Эндпоинт | Поле | Формат | Прав |
|---|---|---|---|
| `POST /v1/review/create` | `image[]` (до 10) | multipart | **публичный** |
| `POST /v1/review/create-negative` | `image[]` | multipart | **публичный** |
| `POST /v1/user/update` | `ProfileForm[photo_upload]` | multipart | JWT |
| `POST /v1/firm/create` | `Firm[photo_upload]` | multipart | JWT |

## Векторы
### Обход валидации
- [ ] Расширение: `.php`, `.phtml`, `.php5`, `.phar`, `.svg`, `.html`, `.js`
- [ ] Двойное расширение: `x.php.jpg`, `x.jpg.php`, `x.php%00.jpg`
- [ ] MIME в `Content-Type` vs реальное содержимое (magic bytes)
- [ ] Регистр: `.PhP`, `.pHp5`; юникод/точки в конце (`x.php.`, `x.php::$DATA`)
- [ ] Polyglot: GIF89a + PHP, JPEG + `<script>`, SVG с `<script>`/`<foreignObject>`

### Путь и запись
- [ ] Path traversal в имени файла: `../../`, `..\\`, URL-кодирование, двойное кодирование
- [ ] Запись в web-доступную директорию → прямая отдача файла
- [ ] Перезапись существующих файлов (⛔ нельзя, кроме своих)

### Последствия
- [ ] **RCE** — исполнение загруженного файла (максимальный приоритет)
- [ ] **Stored XSS через SVG** — только с impact (см. `08-xss-csrf/`)
- [ ] **LFI** — если найдено чтение файлов, разрешено прочитать **только**
      `/etc/ufw/user6.rules`
- [ ] Обработка изображений (thumbnail/resize) → ImageMagick/GD CVE с PoC

## ⛔ Ограничения программы
- Не загружать малварь, шпионское ПО, большие/опасные файлы.
- Не изменять/удалять/заменять серверные файлы, кроме файлов своих аккаунтов.
- Чтение файлов — только `/etc/ufw/user6.rules`.
- Всё остальное — после письменного согласования.

## План проверки
1. Загрузить обычный `test.jpg` на своём аккаунте → понять, где хранится и как отдаётся.
2. Проверить, отдаётся ли файл с исходным расширением/содержимым.
3. По одному пробовать обходы (не серией).
4. Если файл отдаётся как есть и содержит активный контент → оценить impact:
   кто и в каком контексте его открывает (кабинет, публичная карточка, CDN-домен).
5. ⛔ Не оставлять «закладок» на сервере; свои тестовые файлы удалять, если возможно.

## Журнал (шаг 7, 06.12.2026 — полный протокол: `_session/STEP7-UPLOAD-RESULT.md`)

| # | Эндпоинт | Файл | Обход | Результат | Вердикт |
|---|---|---|---|---|---|
| 1 | `user/update` `photo_upload` | 1x1 PNG | baseline | 200; `profile.image = data:image/png;base64,...`, 70 b, sha совпал | на диск не пишется, файл в БД |
| 2 | `user/update` | SVG + `<script>` | MIME `image/svg+xml` | 200; `data:image/svg+xml;base64,...`, 153 b, байт-в-байт | SVG принимается |
| 3 | `user/update` | PHP-текст | заявлен `image/png` | 400, `message:"image/tiff"` | finfo-проверка содержимого есть |
| 4 | `user/update` | PNG-magic + PHP | заявлен `image/png` | 400, `message:"image/tiff"` | проверка не по первым байтам |
| 5 | `user/update` | SVG+script как `x.png` | чей MIME | 200; `data:image/png` + `<script>` внутри | MIME берётся от клиента |
| 6 | `review/create` `image[]` | 2x PNG | baseline | 200 «Отзыв создан c 2 фото»; `images:[{id,extension:"png"}]` | файловая запись есть |
| 7 | `review/create` | PNG как `x.php` | расширение | 400 «Значение «Extension» неверно.» | allowlist расширений |
| 8 | `review/create` | SVG+script как `x.svg` | активный контент | 400 «Значение «Extension» неверно.» | SVG в отзывах запрещён |
| 9 | `review/create` | PNG как `x.jpg` | рассинхрон тип/расширение | 200; `extension:"jpg"` | расширение из имени файла |
| 10 | `review/create` | PHP-текст как `x.jpg` | содержимое | 200; `extension:"jpg"` | содержимое НЕ проверяется |
| 11 | `GET review/image?id=515315` | PHP-текст, ext=jpg | отдача | 200; `image/jpeg`, `attachment; filename="515315.jpg"`, 26 b байт-в-байт | отдаётся как файл, nosniff нет |
| 12 | `GET review/image?id=515315&preview=1` | — | режим preview | 404 «Указанного фото не существует.» | — |

**Эндпоинт отдачи файлов отзыва:** `GET /v1/review/image?id=<int>[&preview=1]` — публичный, блоб;
`preview=1` -> 404; у скрытого отзыва (`hidden=1`) -> 404. Найден в `/widget/dist/index.js`.

**Итог шага 7:** RCE/XSS-класс НЕ подтверждён.
- `user/update` — data-URI в БД, файловой записи нет (п. 1-5).
- `review/create` — файл вне webroot, отдаётся только через `review/image` с `Content-Disposition: attachment`,
  расширение по allowlist (php/svg -> 400), но содержимое не валидируется (п. 6-11).

**Контекст рендеринга data-URI (для XSS):** бандл `/static/js/main.3e3265b5.js` использует `image`
только как `src` у `<img>`: `{src:e.image}`, `{src:ne.image.content}`,
`{src: middle_page_config.filterPage.logo.content}`. `href`/`window.open`/`location` для `image` —
0 вхождений -> навигационного синка нет, SVG-как-изображение инертен.
Скрипты: `_tools/render_recon.sh`, `_tools/js_deep.py`, `_tools/js_sinks.py`.

**Не проверено:** физический путь хранилища отзывов (ни API, ни бандл его не раскрывают).
