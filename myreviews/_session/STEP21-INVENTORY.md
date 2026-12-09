<stdin>:12: SyntaxWarning: "\`" is an invalid escape sequence. Such sequences will not work in the future. Did you mean "\\`"? A raw string is also an option.
# Шаг 21 — Полный инвентарь API-эндпоинтов из бандла кабинета (статика, 0 запросов к цели)

**Дата:** 2026-12-09 · **Источник:** `myreviews.dev/static/js/main.3e3265b5.js`
(7 755 785 б, sha256 `40540057…c6879` — тот же артефакт, что в шагах 13–20)
**Скрипт:** inline-python срез (`this.path` + шаблоны + литералы `ns/action`)
**Логи:** `_session/_tmp/bundle_paths.txt`, `bundle_paths2.txt`, `bundle_ctx.txt`

## Метод
В минифицированном SPA пути собираются как `this.path` (namespace класса) + шаблон.
Простой `grep ns/action` ловит только литералы — поэтому снято три слоя:
A) `this.path="…"`, B) шаблоны `${this.path}…` и `this.path+\`…\``, C) литералы `ns/action`,
D) полные литералы `/v1/…`. Итог — 71 уникальный экшен, полное совпадение с картой шага 1.

## Классификация (полное покрытие)

### Проверено (отрицательно, см. PROGRESS)
| Namespace | Экшены | Шаг |
|---|---|---|
| user | login, profile, update, update-password, forgot-password, join-by-email, roles, role-users, add-role, update-role, delete-role, search, get-firm | 2–5,14,19 |
| firm | list, view, create, update, delete, services, add-service, delete-service, tags, tags-summary, patterns, access, update-answer-info, get-data-csv, delete-config, add-clients, start-service-answer-request, get-*-chart, get-counts-data, iplocate-address, suggest-address | 2,8,15,17,18 |
| review | index, create, create-negative, create-tag, delete-tag, create-answer, delete-answer, generate-answer, pin/hidden/spam-switch, set-status, download-csv, add-mail-auth, retry-mail, confirm-mail | 3,7,13,16 |
| idea | view, comments, tags, statuses, create, like, unlike, comment, not-view-count | 8,20 |
| log | create | 20 |
| widget | get-firm, get-reviews, dist/* | 11,12 |

### Вне scope (биллинг/тарифы/партнёрство — раздел 6)
`plan/{buy,calc-price,close,current,option-list,start-demo,index,history}`
`plan/{wmid-act,wmid-act-align,wmid-act-align-start,wmid-balance,wmid-count,wmid-plans,wmid-users}`
`user/{update-firm(UserFirm[inn,kpp,ogrn]), tg-token, carrot-token}`
`sale/update` — подтверждение оплаты.

### Заблокировано (нужен реальный токен из письма — раздел 8)
`user/verify-email?token=` · `user/resend-email-confirm?email=` (привязка/подтверждение почты)

### Не представляет impact (публичные данные / нет последствия)
- `firm/qr?id=` — QR ведёт на публичную карточку/виджет (публичный URL) → не BOLA по impact
- `firm/suggest-party` — DaData-подсказки (как `suggest-address` в шаге 18, ключ не утекает)
- `public/surveys`, `survey/responses`, `visit` — публичные/телеметрия
- `user/connect-telegram?chatId=` — привязка уведомлений (свой аккаунт)

## Вывод
**Достижимая веб-поверхность исчерпана.** Все интерактивные эндпоинты либо:
1) проверены отрицательно с контролем (20 шагов);
2) относятся к биллингу/партнёрству — вне scope;
3) требуют реального токена из письма — блокировано отсутствием разрешения команды;
4) публичны по дизайну без последствия.

Свободных, in-scope, тестируемых-без-письма эндпоинтов с ожидаемым impact — **не осталось**.

