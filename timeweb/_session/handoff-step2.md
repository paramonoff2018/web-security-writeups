# HANDOFF — Шаг 2 (Картографирование)

> ЧИТАТЬ ПЕРВЫМ в чистой сессии. Порядок чтения:
> HANDOFF.md → scope.txt → out_of_scope.txt → _program/TESTING-POLICY.md
> → _session/protocol.md → _session/handoff-step2.md → _session/current_progress.md

## Роли (новый протокол)
- **Стратег (агент):** анализ, файлы, формулировка команд. Терминалом НЕ управляет.
- **Инженер (пользователь):** Kali, Burp, сбор трафика.
- **Обмен:** инженер сохраняет крупные выводы в файлы внутри `_session/`,
  стратег читает их файловыми инструментами.

## ТЕКУЩИЙ БЛОКЕР (проверить в первую очередь)
Файловые инструменты агента указывают на Windows-путь
`D:/Pentest_Work/web-security-writeups/` — это УСТАРЕВШАЯ копия.
Рабочий клон: `~/pentest-ai/web-security-writeups` (Kali).
Терминал агента не работает: возвращает
"Output capture is not yet available for remote environments".
Проверка в начале сессии: агент делает `ls ~/pentest-ai/.../timeweb/_session`
и сверяет с тем, что видит пользователь. Если расходится — разрыв НЕ закрыт,
работать только через чат (пользователь присылает вывод).
Решение: открыть Kali-папку как воркспейс Continue (Remote-SSH).

## СРОК
Тестовый доступ выдан на 6 дней, осталось ~5.
Критический путь: ЗАПРОС ВТОРОГО АККАУНТА (bugbounty@timeweb.ru).
Ответ триажа 1-3 дня. Без второго аккаунта IDOR/BOLA не доказать —
политика разрешает только свои аккаунты.

## Статус
- Шаг 0: протокол + план — ВЫПОЛНЕНО (коммит 95a23d8).
- Шаг 1.1: обезличивание данных — ВЫПОЛНЕНО (b102cf8). Проверено: grep = 0.
- Шаг 1: пассивный OSINT (gau/waybackurls) — ПРОВАЛ, архивы отдают 0 байт.
  НЕ ПОВТОРЯТЬ. Замена: timeweb.com/ru/docs/ + аутентифицированное картографирование.
- Шаг 1.3: роли + провал OSINT задокументированы (04dad9d).
- Шаг 2: НЕ НАЧАТ. Активных запросов к цели: 0. Отчётов: 0.

## Решение по видимости репозитория
Остаётся PRIVATE на время работы. Публикация — после триажа и разрешения.
Если открывать: сначала `git filter-repo` (креды в истории 95a23d8, d07d063),
потом pre-commit хук, потом Change visibility.
ВАЖНО: не добавлять `_session/` в .gitignore, пока репо приватный —
протокол требует коммитить `_session/`.

## Шаг 2 — что делаем завтра
Логин в панель <PANEL_LOGIN> и почту <MAIL_LOGIN>, ручной проход, сбор
трафика в Burp. Только GET и навигация. Без изменения данных.

### Разделы для обхода
1. Логин и сессия: формат тела, CSRF-токен, account_id в JSON/JWT, флаги куки
2. Биллинг (ПРИОРИТЕТ): баланс, история платежей, счета/PDF, способы оплаты,
   пополнение (ТОЛЬКО форма, не отправлять), промокоды, тарифы/цены
3. Услуги: список, карточка, настройки; заказ — дойти до экрана подтверждения
   и ОСТАНОВИТЬСЯ (списание с 1000 руб., нужно согласование)
4. Панель хостинга: файловый менеджер (КРОМЕ старого fileman/AJAX — out-of-scope),
   БД, FTP/SSH, cron, бэкапы (выгрузка в S3/WebDAV = SSRF-кандидат), SSL
5. Домены и DNS: список, записи, проверка владения/валидация
6. Почта (ПРИОРИТЕТ для SSRF): ящики, алиасы, пересылка, фильтры,
   сбор с внешнего POP3/IMAP (прямой SSRF), импорт контактов по URL, вложения
7. Профиль и API: user_id, токены, уведомления, реферальная программа
8. Поддержка: тикеты, вложения (attachment_id)

### Что фиксировать в каждом запросе
Метод, полный URL, все параметры (query + body), cookies, кастомные заголовки,
статус, ключи JSON-ответа.

### Watchlist IDOR
id, uid, uuid, guid, account_id, user_id, service_id, order_id, invoice_id,
transaction_id, payment_id, card_id, domain_id, record_id, mailbox_id,
backup_id, cert_id, ticket_id, attachment_id, db_id

### Watchlist SSRF
url, uri, host, hostname, domain, ip, port, endpoint, callback, webhook,
redirect, return_url, target, source, import, fetch, preview, screenshot,
ping, check, validate, remote, server

### Процедура Burp / Logger++
1. Intercept OFF, заголовок X-Bug-Bounty: Al_x_Pv
2. Темп <= 2 RPS
3. Обход чек-листа сверху вниз, ничего не пропуская
4. Экспорт Logger++ -> logs/LoggerPlusPlus.json (в .gitignore)
5. Агент: фильтрация -> filtered/, затем 01-recon/ENDPOINTS.md,
   _notes/feature-map.md

## Ограничения (жёсткие, нарушение = потеря выплаты)
- Scope: *.timeweb.com, *.timeweb.ru
- Out-of-scope: vds-*, console*, webconsole*, sentry*, */ide/*,
  сервисные IP 92.53.116.0/24, 176.57.223.0/24, 193.164.152.0/24, 45.149.128.0/24
- Не оплачивается: XSS/CSRF на community.timeweb.com и mail.timeweb.com,
  self-XSS, logout CSRF, clickjacking без impact, security-заголовки,
  blind SSRF без подтверждённого impact, версии ПО без PoC, brute force,
  enumeration без доступа к защищённым данным, DMARC/SPF/DKIM
- SQLi: только database(), @@version, user(), system_user(), @@hostname, схема БД
- LFI: только /etc/ufw/user6.rules
- SSRF: только <SSRF_TARGET>
- Секреты только в .env (в .gitignore)

## Следующий шаг после Шага 2
Шаг 3 — первая гипотеза. Приоритет: IDOR/BOLA (два своих аккаунта,
минимальный blast radius, быстрый сигнал). Затем бизнес-логика биллинга.
