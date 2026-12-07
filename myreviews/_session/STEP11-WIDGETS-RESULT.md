# Шаг 11 — Виджеты: stored XSS / postMessage. РЕЗУЛЬТАТ

**Дата:** 07.12.2026, 13:20–13:45 VM · **Хантер:** Al_x_Pv · **Аккаунт:** ACC1 `44021`
**Вердикт: кандидатов нет (0 из 0).** Виджеты рендерят пользовательский текст безопасно,
обработчик `postMessage` из чужой страницы недостижим.
**Запросов к цели:** 11 GET публичной статики (`/widget/dist/*.js`), 0 авторизованных,
0 изменяющих. Rate ≤1 rps.

---

## 11.1 — Сбор бандлов

Скрипт: `_tools/widget_enum_bundles.sh` · лог: `_session/_tmp/widget_enum.txt`

| Файл | Размер | Настоящий бандл |
|---|---|---|
| `index.js` | 928 337 б | **да** (основной рантайм) |
| `blockWidget.js` | 433 148 б | **да** |
| `tileWidget.js` | 500 831 б | **да** |
| `customBadgeWidget.js` | 350 052 б | **да** |
| `badgeWidget.js` | 267 686 б | **да** |
| `sliderWidget.js`, `reviewsWidget.js`, `carouselWidget.js`, `widget.js`, `loader.js`, `main.js` | по 4 038 б | нет — SPA-заглушка (одинаковый размер) |

Страницы установки (`/widget`, `/widgets`, `/vidzhet` на `myreviews.ru`) → **404**;
список бандлов получен перебором известных имён (11 GET, все in-scope).

---

## 11.2 — HTML-синки: первая гипотеза ОПРОВЕРГНУТА

Скрипты: `_tools/widget_sinks_scan.py`, `widget_html_sinks_exact.py`
Логи: `_session/_tmp/widget_sinks_scan.txt`, `_session/_tmp/widget_sinks_exact.txt`

Первичный скан показал `dangerouslySetInnerHTML` рядом с `review-description` — выглядело как
XSS через текст отзыва. **При точном разборе это оказалось ложным срабатыванием.**

Фактическая раскладка (после отсева React-боилерплейта, `react-dom`):

| Что подаётся в `__html` | Источник | Опасность |
|---|---|---|
| `(0,un.n)(xe,$)`, `(0,l.n)(S,s.date_create)`, `(0,he.n)(ue,I)`, `(0,ke.n)(M,S)` | **форматтер даты** | нет |
| `Se.xf[I]`, `M.fR[lang]`, `te.w[x]`, `te.wB[Y]`, `Le[g]`, `c.xf[b]` | статические словари локализации | нет |
| `e.instance.toString()` | styled-components (SSR-стили) | нет |
| `M.fR[...]` из `window.parent.myReviews` | конфиг, который задаёт владелец сайта | не XSS (это его страница) |

**Текст отзыва, имя автора, ответ компании идут в React `children`, а не в `__html`:**
```js
o.createElement(wn,{ref:pe,className:"review-description",...},Y)   // Y = текст отзыва
... i.createElement(Xn,null, s.username)                            // имя автора
```
React экранирует `children` по умолчанию → HTML из отзыва не исполняется.

**Форматтер даты (модуль 439) проверен целиком** — берёт только `day` и `month`:
```js
if(/^\d{2}\.\d{2}\.\d{4}/.test(e)){ ... n=new Date(...) } else n=new Date(e);
return isNaN(n.getTime()) ? e : n.toLocaleDateString("ru-RU",{day:"numeric",month:"long"})
```
Выход — строка вида «7 декабря». HTML-инъекция невозможна.

---

## 11.3 — postMessage: вторая гипотеза ОПРОВЕРГНУТА

Скрипты: `_tools/widget_postmessage_audit.py`, `widget_msg_handler_extract.py`,
`widget_eventbus_origin.py` · Логи: `_session/_tmp/widget_postmessage_audit.txt`,
`_session/_tmp/widget_msg_handler.txt`, `_session/_tmp/msg_raw.txt`

**Что нашли (выглядело как дыра):**
```js
// подписка на внутреннюю шину
window.myReviews._eventBus.subscribe("message", i), this.iframeMessageHandler = i
// обработчик: принимает конфиг стилей от «родителя» и применяет его
if (i.sendStylesAction && l && i.styles) { ...; window.myReviews[t.id].config = _;
    t.addFontForWidget("#"+e, S); window.myReviews._eventBus.publish("updDesignEditorStyle",{styles:S}) }
```
В обработчике **нет проверки `origin`/`source`** (`.origin` → 0 в окне обработчика).

**Почему это не эксплуатируется:** обработчик подписан на **внутреннюю** `_eventBus`
(простой объект `{listeners:{}}` с `subscribe/publish/unlisten`), а не на `window`.

Сплошной поиск по всем 5 бандлам (`_session/_tmp/msg_raw.txt`):

| Проверка | Результат |
|---|---|
| `addEventListener("message"` | **0** во всех бандлах |
| `publish("message"` | **0** во всех бандлах |
| `subscribe("message"` | 1 на бандл |
| `removeEventListener("message",...)` | есть, но парной регистрации нет |

Все `addEventListener` в бандлах: `progress, abort, resize, DOMContentLoaded, load, error,
test, transitionend, DOMSubtreeModified, keydown, wheel, mousedown` — **`message` отсутствует**.

**Вывод:** событие `message` из чужого окна/страницы в шину никто не транслирует.
`subscribe("message")` — мёртвый код; `removeEventListener("message")` снимает листенер,
который никогда не вешался. Из внешнего контекста `sendStylesAction` недостижим → **XSS нет**.

**Побочно (не уязвимость, hardening):** если позже появится нативный `addEventListener("message")`
без проверки `event.origin`, обработчик станет точкой инъекции конфига. Сейчас этого кода нет.

---

## 11.4 — Остальные проверки бандлов

| Синк | Результат |
|---|---|
| `eval(` | **0** |
| `document.write(` | **0** |
| `setTimeout("string")` / `setInterval("string")` | **0** |
| `javascript:` | **0** |
| `new Function(` | 1 — webpack-боилерплейт (`globalThis`), не данные |
| `setAttribute("oninput",...)` | 1 — фича-детект React, константа |
| `location.href=` / `location.replace` / `location.assign` | **0** |
| `DOMPurify` / `sanitizeHtml` | **0** (не нужны: рендер через React children) |
| `href:` из данных | `href:J` (ссылка на отзыв), `href:W`, `href:m` — строятся из `uri` отзыва |
| `insertAdjacentHTML` | только статические `<style>` (медиа-запрос мобильной вьюхи) |

`addFontForWidget` подставляет `fontFamily` в `<link href="https://fonts.googleapis.com/...">`
внутри iframe виджета. Источник — конфиг **владельца сайта** (его же страница) → не XSS,
но это внешний запрос на сторонний домен (наблюдение для hardening, вне scope как уязвимость).

---

## Итоговая таблица гипотез

| Гипотеза | Статус | Основание |
|---|---|---|
| Stored XSS через текст отзыва (`message`) в виджете | **опровергнута** | React `children`, не `__html` |
| Stored XSS через имя автора (`username`) | **опровергнута** | `i.createElement(Xn, null, s.username)` |
| XSS через `dangerouslySetInnerHTML` на дате | **опровергнута** | форматтер возвращает только `day/month` |
| XSS через `sendStylesAction`/`styles` из postMessage | **опровергнута** | нет нативного `message`-листенера и `publish("message")` |
| XSS через словари локализации | **опровергнута** | статические константы |
| `eval` / `document.write` / `javascript:` | **отсутствуют** | 0 вхождений |

**Вердикт: виджеты по классу XSS чистые.** Направление закрыто, повторять не нужно.
Остаётся непроверенным только поведение **на реальной странице клиента** (динамика iframe),
но статический анализ всех 5 бандлов не оставил места для инъекции в HTML.
