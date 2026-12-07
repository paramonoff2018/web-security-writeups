# Шаг 8 — протокол: `firm/create` (логотип) + `review/create-negative` (`image[]`)

Дата: 07.12.2026, 15:32–15:52 · Хантер: Al_x_Pv · Аккаунты: ACC1 `44021` / firm `96981`,
`96978`, группа `96979`; ACC2 `44088` / firm `97071`, группа `97072`
**Запросов:** 4 GET публичной статики (api-docs ×1, бандл ×1, myreviews.ru ×2) +
3 GET API (firm/list ×3, firm/view ×2, user/profile ×1) + 5 изменяющих
(`firm/update` ×4, `firm/create` ×1, `review/create-negative` ×2 — 1 отказ, 1 успех).
Все изменяющие — **на своих объектах**, все откачены/проверены.

## Вердикт

| Проверка | Итог |
|---|---|
| `firm/create` `Firm[photo_upload]` — файл на диск? | **НЕТ**, `image` = `data:image/png;base64,…` в БД (как `user/update`) → RCE-класс невозможен |
| Логотип фирмы — контекст рендеринга | только `<img src={…content}>` → XSS-стока нет |
| `review/create-negative` `image[]` — свой валидатор? | **НЕТ**, тот же allowlist: `x.php` → 400 «Значение «Extension» неверно» |
| `Firm[parent_id]` в **update** (BOLA-write) | **защищено**: 400 «Вы не можете подчинять компанию компании другого пользователя!» |
| `Firm[parent_id]` в **create** (обход другой ветки) | **защищено**, тот же 400 |
| `Firm[article]` → stored XSS (идеи/комментарии) | **опровергнуто статикой**: DOMPurify 3.4.12, `ALLOWED_TAGS:[]` |

**Подтверждённых уязвимостей: 0. Отчётов: 0.**

---

## 1. Статика (без изменяющих запросов)

### 1.1 API-docs — контракт
- `review/create-negative?firm_id={id}` — «с тем же форматом», что `review/create`
  (`Review[message,rating,username]` + `image[]` до 10, multipart, публичный).
- `firm/create` — `Firm[name,address,type,photo_upload]`, логотип через multipart.
- `iplocate` в публичной документации **отсутствует**.

### 1.2 Бандл кабинета `/static/js/main.3e3265b5.js` (7 754 157 б, `myreviews.dev`, 200)
Контракт, снятый из кода (а не из доков):

```js
// firm/create
create(e){const t=new FormData;
  t.append("Firm[name]",e.name), t.append("Firm[address]",e.address),
  t.append("Firm[type]",`${e.type}`),
  pf(e.photo_upload)&&t.append("Firm[photo_upload]",e.photo_upload),
  e.parent_id&&t.append("Firm[parent_id]",`${e.parent_id}`),
  e.article&&t.append("Firm[article]",e.article), ... }

// firm/update — то же + все поля перетираются (важно для отката)
update(e,t){const n=new FormData;
  n.append("Firm[name]",t.name), n.append("Firm[address]",t.address),
  void 0!==t.parent_id && n.append("Firm[parent_id]",`${t.parent_id??""}`), ... }
```

### 1.3 Рендеринг логотипа — только `img src`
```
(0,Ma.jsx)("img",{src:ne.image.content,alt:""})     // карточка фильтра
(0,Ma.jsx)("img",{src:ne.logo.content,alt:""})      // логотип виджета
```
`href`/`window.open`/`location` для `image` — не найдено. SVG как `<img>` инертен.

---

## 2. Живые проверки

### 2.1 Логотип фирмы = data-URI в БД (не файл)
`GET /v1/firm/view?id=96981` → `image` = `"data:image/png;base64,iVBORw0KGgo…"`.
Фирмы `96978`/`96979` → `image: null`.

**Механика:** поле хранится как base64-строка в записи организации. Файловой записи нет →
загруженный «.php» физически некуда положить, исполнять нечего. Это **не тот** класс, что
`review/create` (там файл пишется на диск и отдаётся через `review/image`).

### 2.2 `review/create-negative` — allowlist идентичен

| # | файл | filename | HTTP | Ответ |
|---|---|---|---|---|
| C (контроль) | валидный PNG 70 б | `x.png` | **200** | «Отзыв создан c 1 фото» → `images:[{id:515344, extension:"png"}]` |
| A (атака) | тот же PNG | `x.php` | **400** | «Значение «Extension» неверно.» |

Отзыв `13395737` (rating=0, `hidden=true`, `spam=true`) — на **своей** фирме 96978.
Расширение берётся из имени файла клиента, но проверяется тем же allowlist, что в
`review/create`. Обхода нет.

### 2.3 `Firm[parent_id]` — BOLA-write опровергнут

Модель данных (read-only `firm/list`): у каждого аккаунта группа + дочерняя фирма.
ACC1: группа `96979` ← `96978`, отдельная `96981` (`parent_id: null`).
ACC2: группа `97072` ← `97071`.

| # | Действие | HTTP | Ответ |
|---|---|---|---|
| B | ACC1 читает агрегаты чужой группы `97072` | **403** | «Данные не доступны для просмотра» |
| C | контроль: `firm/update?id=96981` `parent_id=96979` (своя группа) | **200** | `96981.parent_id` → `96979`, в `firm/list` появился child |
| R | откат: `parent_id=""` | **200** | `parent_id` → `null` |
| **A** | **атака: `firm/update?id=96981` `parent_id=97072` (чужая группа)** | **400** | **«Вы не можете подчинять компанию компании другого пользователя!»** |
| E | ACC1 читает агрегаты `97072` после атаки | **403** | по-прежнему нет доступа |
| **A2** | **`firm/create` с `parent_id=97072`** | **400** | **тот же текст** — проверка есть и в create |

Проверка после атаки: ACC1 `96981.parent_id = null` (не изменилось), ACC2 группа `97072`
содержит только свою `97071`. **Мой объект в чужую группу не попал.**

**Почему это ценно:** в шагах 2–3 `firm/update` проверялся только по `name/address`
(→ 403 на чужой `id`). Поле `parent_id` — отдельный канал записи, и в update, и в create
он закрыт **явной бизнес-проверкой владельца группы**, а не только проверкой владельца
фирмы. Это единственная найденная за сессию проверка с осмысленным текстом ошибки.

### 2.4 `Firm[article]` / идеи — stored XSS опровергнут статикой

В бандле три `dangerouslySetInnerHTML` с пользовательскими данными:
`Q6(i.content)` (идея), `I6(o)` (комментарий), `j6(de)` (AI-саммари).
**Все три — не identity, а DOMPurify:**

```js
const E6 = e => e ? e.replace(/\r?\n/g,"<br>")
                     .split(/<br\s*\/?>/gi)
                     .map(x => b6.sanitize(x, C6)).join("<br>") : "";
I6 = e => E6(e);  Q6 = e => E6(e);           // b6 = DOMPurify 3.4.12
j6 = e => b6.sanitize(escaped, w6);
```

| Политика | ALLOWED_TAGS | ALLOWED_ATTR |
|---|---|---|
| `C6` (идеи, комментарии) | `[]` — **пусто** | `[]` — **пусто** |
| `w6` (AI-саммари) | `br,p,strong,em,u,s,code,pre` | `[]` — **пусто** |
| `k6` (редактор) | +`a,img,ul,ol,li,h2,h3,blockquote,cite` | `src,alt,class,href,target,rel` |

Плюс `FORBID_TAGS: [style,script,iframe,object,embed,form,input,button,select,textarea,img,
video,audio,canvas,svg,link,meta,base]` и `FORBID_ATTR: [style,onerror,onload,onclick,
onmouseover,onfocus,onblur,src,href]`, `USE_PROFILES:{html:!0, svg:!1, mathMl:!1}`.

**Вывод:** пользовательский HTML в идеях/комментариях полностью вырезается (теги
отбрасываются, остаётся текст). XSS-класс в этом разделе закрыт **на клиенте**.
По письму команды программы («нет валидации содержимого без исполнения» = не уязвимость)
серверная сторона здесь неинтересна: исполнения нет.

**Остаточное наблюдение (не в отчёт, hardening):** `ALLOWED_URI_REGEXP` не задан →
DOMPurify использует дефолтный, который пропускает `tel:`, `mailto:`, `ftp:` и
**относительные** ссылки. `ALLOW_DATA_ATTR` не выставлен в `false` → `data-*` разрешены по
умолчанию (в `k6`, где `ALLOWED_ATTR` непустой). Практического impact без исполнения нет.

---

## 3. Откат / состояние после шага

| Объект | Состояние |
|---|---|
| `96981` (ACC1) | `parent_id = null`, `name='Test-user'`, `address='Без адреса'`, `type=5`, `product_category=chr` — как было |
| `96979` (группа ACC1) | состав прежний: только `96978` |
| `97072` (группа ACC2) | состав прежний: только `97071` |
| `review/create-negative` C | отзыв `13395737` — **свой**, `hidden=true`, `spam=true`, публично не виден |
| `firm/create` A2 | фирма **не создана** (400) → откат не требовался |
| Новые теги/ответы | нет |

`firm/update` перетирает все переданные поля, поэтому в каждом запросе передавались
`name/address/type/product_category` — значения восстановлены из `01-recon/filtered/bodies/`
и `firm/view` до изменений.

---

## 4. Что НЕ проверено (осознанно)

- `firm/iplocate-address?ip=192.168.4.72` — SSRF (шаг 6, низкий приоритет). Уже известно:
  `?ip=5.227.47.2` → 200, 2573 б; нужен защищённый результат, а не факт достижимости.
- `add-service.url` как SSRF — в шаге 6 `url` вёл себя как флаг (`"enabled"`), настоящий
  URL парсера не подтверждён.
- webroot / исполняемость — **заблокировано** до письменного ответа команды.

## 5. Артефакты

- `_tools/step8_static_recon.sh`, `step8_baseline.sh`, `step8_negative_upload.sh`,
  `step8_groups_recon.sh`, `step8_parent_id_bola.sh`, `step8_create_parent_id.sh`
- `_tools/step8_bundle_scan.py`, `step8_render_scan.py`, `step8_contract_scan.py`,
  `step8_article_scan.py`, `step8_sanitizer_check.py`, `step8_purify_config.py`
- логи: `_session/_tmp/step8_{static,pages,bundles,dev,subs,baseline,negative,groups,
  parent_id,create_parent,bundle_scan,contract,article,sanitizer,purify}.txt`
