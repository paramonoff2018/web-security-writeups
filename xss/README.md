# XSS — Cross-Site Scripting

Внедрение скрипта в страницу (Reflected / Stored / DOM).

## Лабы PortSwigger

- [Stored XSS в HTML-контексте](./stored-xss-html-context.md) ✅
- [Reflected XSS, HTML-контекст без кодирования](./reflected-xss-html-nothing-encoded/README.md) ✅
- [DOM XSS в document.write (source: location.search)](./dom-xss-document-write-location-search/README.md) ✅

## Прогресс: 3/30

## ⚠️ Честная пометка

Эти разборы сделаны при помощи ИИ — на момент выполнения я их **не запомнил**
(шёл «для галочки»). Считать их «освоенным материалом» нельзя, пока не переделаю
своими руками и не перескажу механику по памяти. Кандидаты на **переработку**.

## Ключевые концепции

- **Reflected** — payload в запросе отражается в ответе.
- **Stored** — payload оседает на сервере, срабатывает у всех, кто откроет страницу.
- **DOM** — payload не уходит на сервер, живёт в клиентском JS (source -> sink).
- Защита: выходное кодирование, контекстная экранизация, CSP, HttpOnly.
