# WATCHLIST для Шага 2 (картографирование в Burp)

> Цель шага: найти параметры, где (а) сервер сам ходит по URL — SSRF,
> (б) принимаются деньги/цены/периоды/промокоды — бизнес-логика.
> Аккаунт: один (ya368022). Только GET/навигация + безопасные пробы.
> Хантер-заголовок: `X-Bug-Bounty: Al_x_Pv`. Темп ≤ 2 RPS.

---

## 0. Правила сбора (чтобы ничего не потерять)

1. Burp: `Proxy > Options > Match and Replace` → add header
   `X-Bug-Bounty: Al_x_Pv` для regex `.*timeweb\.(com|ru).*` (request header).
2. Сохранить проект Burp в `logs/timeweb.burp` (gitignored) — Community не хранит историю.
3. Intercept OFF, работаем через Logger++. Интересное — красить highlight'ом
   (цвет на каждый раздел: биллинг / профиль / партнёрка).
4. В Logger++ фильтр для отчёта:
   `request.url CONTAINS "timeweb" AND (request.method == "POST" OR request.body CONTAINS "{")`
5. **Первый вопрос к любому запросу: на какой хост он идёт?**
   Если хост не из `scope.txt` (например `api.timeweb.com`, `hosting.timeweb.ru`,
   `apps.timeweb.ru`) — стоп, сообщить мне ДО продолжения по этому хосту.

## 1. Что фиксировать по каждому интересному запросу

| Поле | Зачем |
|---|---|
| Метод + полный URL + query | восстановить эндпоинт |
| Тело целиком (JSON/форма) | найти скрытые поля (price, plan_id, url, ...) |
| `Content-Type` и формат | JSON vs form vs multipart |
| Все заголовки запроса | CSRF-токен, `X-Request-Id`, `Idempotency-Key`, tenant/account-id |
| Cookies (имена + атрибуты) | сессия, привязка к аккаунту |
| Статус + ключи JSON-ответа (без простыни) | где сервер вернул свои расчёты |
| Время ответа | тайминги = признак серверного fetch |

Формат присылки: raw request + response (Burp → Copy). Большое — в файл
`_session/req-<N>.txt`, я прочитаю.

---

## 2. SSRF — где сервер может ходить по URL

### 2.1 Приоритетные разделы панели
| # | Раздел | Что искать |
|---|---|---|
| S-1 | Почта: подключение внешнего ящика (сбор с POP3/IMAP), пересылка, алиасы, импорт контактов | host/port/логин внешнего сервера, `import_url` CSV |
| S-2 | Бэкапы: экспорт/восстановление, «облачное хранилище» (S3/WebDAV/FTP) | endpoint/host/url хранилища, restore-from-URL |
| S-3 | Домены: проверка владения (метатег/файл), проверка DNS/NS, whois, перенос домена | domain/host в проверке |
| S-4 | Хостинг: клонирование/перенос сайта, git-deploy, мониторинг доступности/uptime, превью-скриншот, SSL-чекер | repo URL, site URL, host для проверки |
| S-5 | Биллинг: платёжные callback'и | `return_url`, `callback_url`, `notify_url`, `redirect_uri`, `success_url`, `fail_url` |
| S-6 | Профиль/интеграции: аватар по URL, вебхуки уведомлений (Telegram/Slack/Discord/HTTP) | `webhook`, `avatar_url`, `logo_url` |
| S-7 | Партнёрка: postback/webhook о событиях | `postback_url`, `webhook_url`, `ref_url` |

### 2.2 Имена параметров (grep по Logger++ / Burp search)
`url, uri, link, href, host, hostname, domain, fqdn, ip, addr, port, scheme,
server, endpoint, origin, base_url, baseUrl, site_url, source, src, from,
target, dest, destination, path, file, remote, import, importUrl, feed, rss,
callback, callbackUrl, webhook, webhookUrl, notify, notify_url, return,
return_url, returnUrl, redirect, redirect_uri, success_url, cancel_url,
preview, screenshot, thumbnail, image, img, avatar, logo, proxy, proxyUrl,
ping, check, test, validate, verify, resolve, lookup, dns, ns, whois, ssl,
cert, connect, ssh_host, db_host, smtp_host, pop3_host, imap_host`

### 2.3 Признаки, что это server-side fetch (а не просто поле)
- принимает полный URL или `host:port`, а не выбирает из списка;
- ответ содержит данные, полученные извне (title страницы, заголовки, размер, RTT);
- в ответе ошибки вида «connection refused / timeout / no route» — значит сервер сам коннектился;
- «Проверить»-кнопка с задержкой ответа;
- путь вида `/api/.../check`, `/api/.../test`, `/api/.../validate`, `/api/.../preview`.

### 2.4 Как проверять (когда дойдём)
- Разрешён **только** `<SSRF_TARGET>` (192.168.4.72:8000). Любые другие
  приватные адреса — вне scope.
- Метод: подставить `http://<SSRF_TARGET>/ssrf-<rand>` и смотреть
  воспроизводимый маркер/тайминг. Нужен способ подтверждения: спросить у
  триажа, как наблюдать попадание в целевой сервис (лог/страница/эндпоинт).
- Свой внешний листенер (Collaborator) — только как индикатор «сервер ходил»,
  в отчёт без impact не идёт.
- **Не** трогать: скан внутренней сети, любые приватные подсети кроме разрешённой,
  `169.254.169.254` и прочие метадата-адреса.

---

## 3. Бизнес-логика (биллинг) — что искать в телах запросов

### 3.1 Имена полей (grep)
**Деньги/цена:** `price, amount, sum, cost, total, subtotal, grand_total, debt,
fee, currency, currency_id, rate, exchange_rate, discount, discount_amount,
discount_percent, bonus, bonus_amount, use_bonus, use_balance,
pay_from_balance, balance`
**Скидки:** `promo, promocode, promo_code, coupon, coupon_code, certificate,
gift, voucher, referral, ref, ref_code, partner_id, agent_id, invite`
**Период/количество:** `period, period_id, months, duration, term, years, days,
quantity, count, qty, seats, users, license, ip_count, backup_count`
**Тариф/конфиг:** `plan_id, tariff_id, tariff, product_id, preset_id, config_id,
region, location, datacenter, dc, os_id, iso_id, cpu, ram, disk, disk_type,
bandwidth, channel, ipv4, ipv6, order_type, action`
**Заказ/оплата:** `order_id, invoice_id, bill_id, payment_id, transaction_id,
receipt_id, method_id, payment_method, gateway, provider, autopay,
auto_renew, is_trial, trial, free, test, agree, accept_terms`
**Аккаунт/владелец:** `account_id, user_id, uid, client_id, owner_id,
company_id, project_id`
**Статус:** `status, state, is_paid, paid, confirmed, applied, processed, active`

### 3.2 Проверки (по одной, на своём аккаунте)
| # | Проба | Что смотрим |
|---|---|---|
| L-1 | Подмена `price/amount/total` в заказе/пополнении на 0, 1, -1, 0.01 | счёт/чек считает сервер или берёт наше значение |
| L-2 | Отрицательное/дробное `amount` при пополнении | знак/округление, не начислится ли баланс |
| L-3 | `period/months/quantity` = 0, -1, 0.5, 999999 | пересчёт цены, бесплатный длинный период |
| L-4 | Смена `currency/currency_id` без смены цены | пересчёт по курсу или приём как есть |
| L-5 | `promo_code` повторно / на другой тариф / регистр / с бонусами | срабатывает ли второй раз, стакается ли |
| L-6 | Апгрейд/даунгрейд без prorate, смена тарифа в середине периода | недоспис/двойной возврат |
| L-7 | Повторная отправка создания заказа (idempotency) | дубль заказа/счёта, двойное списание (осторожно) |
| L-8 | Оплата с баланса при недостатке средств / частичная | уход в минус |
| L-9 | Бесплатный/триальный продукт повторно после отмены | обход лимита «один раз» |
| L-10 | `account_id/user_id/owner_id` в теле запроса | принимает ли сервер чужой/подменённый id (см. ограничение ниже) |

### 3.3 Ограничение по одному аккаунту
IDOR/BOLA в чистом виде (доступ к чужим данным) **не проверяем** — нет второго
аккаунта и политика запрещает чужие данные. Максимум — смотреть, доверяет ли
сервер идентификатору из тела (L-10), и фиксировать это как гипотезу без
эксплуатации. Перечисление чужих id (`.../invoice/1001`, `1002`, ...) не делаем:
не оплачивается и выглядит как enumeration.

---

## 4. Стоп-сигналы (немедленно остановиться и сообщить)

- Появились чужие данные (имя/почта/сумма другого клиента) — СТОП, не продолжать.
- Предложение подтвердить оплату/списание реальных средств — СТОП.
- Удаление услуги/домена/бэкапа, массовые PUT/POST — СТОП.
- 403/429/капча/блокировка — снизить темп, сообщить.
- Запрос уходит на хост вне `scope.txt` — сообщить до продолжения.

## 5. Чего НЕ делаем
- Никаких вторых аккаунтов, чужих id, чужих данных.
- Не отправляем реальную оплату, не заказываем услугу дальше экрана подтверждения.
- Не жмём DELETE. Не брутфорсим промокоды. Не сканируем порты/UDP.
- Никаких приватных адресов, кроме `<SSRF_TARGET>`.

---

## 6. Что я жду от тебя после прохода
1. Список хостов, которые увидел в трафике (проверить на scope).
2. `logs/LoggerPlusPlus.json` (я фильтрую в `filtered/`).
3. 3–5 самых «денежных» и 3–5 самых «URL-ных» запросов — raw.
4. Заполненный `_notes/feature-map.md` (или сырьё для него).
