# Recon Plan — Timeweb (Standoff 365)

**Создано:** 2026-11-30
**Статус:** NOT STARTED (каркас готов, активных запросов к цели не было)
**Стек:** Burp Community, Windows + PowerShell, curl, python (Go-утилиты — доустановить)

## Предпосылки
- [ ] Подтвердить in-scope список у триажа (см. `../_program/SCOPE.md`, п. «уточнить»)
- [ ] Получить тестовые аккаунты + бонусный баланс (письмо на `bugbounty@timeweb.ru`)
- [ ] Заполнить `../.env` (креды, куки, токены) — файл в `.gitignore`
- [ ] Доустановить Go-утилиты или использовать fallback на curl/python (см. `TOOLS.md`)

## Фаза 0. Scope & rules
- Кандидаты in-scope: `timeweb.com`, `timeweb.ru`, `community.timeweb.com`, `mail.timeweb.com`
- Out-of-scope: `vds-*.timeweb.ru`, `sentry.timeweb.*`, `webconsole.timeweb.ru`,
  `console*.timeweb.ru`, `*.timeweb.ru/ide/`, сервисные IP `92.53.116.0/24`,
  `176.57.223.0/24`, `193.164.152.0/24`, `45.149.128.0/24`
- Разрешённый SSRF-эндпоинт: `192.168.4.72:8000`
- **Приоритет: серверная сторона.** XSS/CSRF/UI — только с подтверждённым impact.

## Фаза 1. Пассивная разведка (без запросов к цели)
1. **Certificate Transparency** — crt.sh / certspotter по `timeweb.com`, `timeweb.ru`
   → список поддоменов, отсеять out-of-scope (`vds-*`, `console*`, `webconsole`, `sentry`)
2. **Wayback / Common Crawl** — исторические URL, параметры, старые API
3. **Публичный GitHub** — поиск по `timeweb.com`, `timeweb.ru`, `api.timeweb` (ключи, эндпоинты, схемы)
4. **Документация** — `timeweb.com/ru/docs/`: карта продуктов, API, лимитов
5. **Партнёрские страницы** — `timeweb.com/ru/partners/webmasters/`, `timeweb.com/ru/community/`

**Артефакты:** `raw_logs/` (сырьё), `filtered/` (выжимка) — обе папки в `.gitignore`.
Итоги — в `SUBDOMAINS.md`, `ENDPOINTS.md`, `TECH.md` этой папки.

## Фаза 2. Живость и фингерпринт (активно, ≤2 RPS)
- `httpx -l subs.txt -title -tech-detect -status-code -rate-limit 2`
- Fallback без httpx: `curl -sS -o /dev/null -w "%{http_code} %{size_download} %{url_effective}\n"`
- Скриншоты (по возможности), tech stack → `TECH.md`
- **Не трогать** хосты из `out_of_scope.txt`

## Фаза 3. Карта функционала (ручной проход, Burp)
Цель — понять, где деньги и где данные:
1. **Биллинг**: пополнение, тарифы, апгрейд/даунгрейд, промокоды, возвраты
2. **Услуги**: VDS, хостинг, домены, SSL, почта, бэкапы
3. **Панель**: файловый менеджер (кроме исключённого старого fileman/AJAX), БД, FTP/SSH, cron
4. **API**: документация, авторизация (токены), версионирование
5. **Community / вебмастера / mail** — серверная логика

Результат → `../_notes/feature-map.md`

## Фаза 4. Гипотезы и приоритизация
Порядок по соотношению «выплата / риск дубликата / трудозатраты»:
1. **Бизнес-логика биллинга** (оценивается индивидуально, редко дублируется, свежая программа)
2. **IDOR / BOLA** в панели и API (10–75 тыс., массовый класс)
3. **Broken access control** между своими аккаунтами
4. **Race conditions** с impact на биллинг/квоты
5. **SSRF** (только `192.168.4.72:8000`, нужен воспроизводимый маркер)
6. **SQLi** (строго по политике: только разрешённые SELECT'ы)
7. **RCE / загрузка файлов / LFI** (максимальные выплаты, высокий порог)
8. **Stored XSS с impact**

## Фаза 5. Отчётность
- `../_templates/report.md`, `../_templates/poc.md`
- Обязательно: запросы/ответы, дата/время, ID тестовых аккаунтов, рекомендации

## Правила безопасности в работе
- Rate ≤ 2 RPS, паузы между фазами, никакого DoS/брутфорса
- Только свои аккаунты; чужие данные не выгружать
- Никаких DELETE / массовых POST/PUT без подтверждения пользователя
- Весь трафик — через Burp `127.0.0.1:8080`, заголовок `X-Bug-Bounty: Al_x_Pv`
