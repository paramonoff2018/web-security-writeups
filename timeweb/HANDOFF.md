# HANDOFF — Timeweb (Standoff 365)

> Точка входа в начале каждой сессии. Читать ПЕРВЫМ, затем:
> `scope.txt` → `out_of_scope.txt` → `_program/TESTING-POLICY.md` →
> `01-recon/RECON-PLAN.md` → `_notes/PROGRESS.md`.

## Текущий статус
- Программа: Timeweb (Standoff 365 Bug Bounty), обновлённая
- Хантер: Al_x_Pv (`X-Bug-Bounty: Al_x_Pv`)
- Стадия: **Фаза 0** — каркас создан, активных запросов к цели не было
- Отчётов: 0

## Почему эта цель
Программа обновлена, «недостаточно оценок», сдано 538 / принято 85 — мало кто
отработал, риск дубликатов низкий. Средние выплаты 25 422 ₽, RCE до 500 000 ₽.

## Скоуп (кратко)
- Кандидаты: `timeweb.com`, `timeweb.ru`, `community.timeweb.com`, `mail.timeweb.com`
- ⚠️ Явного in-scope списка в описании нет — только out-of-scope. Подтвердить у триажа.
- Out-of-scope: `vds-*.timeweb.ru`, `sentry.timeweb.*`, `webconsole.timeweb.ru`,
  `console*.timeweb.ru`, `*.timeweb.ru/ide/`, IP `92.53.116.0/24`, `176.57.223.0/24`,
  `193.164.152.0/24`, `45.149.128.0/24`

## Приоритетные векторы
1. Бизнес-логика биллинга (списание средств, снятие лимитов) — оценивается индивидуально
2. IDOR / BOLA в панели и API (10–75 тыс.)
3. Broken access control между своими аккаунтами
4. Race conditions с impact на биллинг/квоты
5. SSRF (только `192.168.4.72:8000`), SQLi по политике, RCE, LFI

## Что уже сделано
- [x] Каркас `timeweb/` (структура по образцу PT AF Cloud)
- [x] Разобраны правила, выплаты, спец-политики (SQL / файлы / SSRF)
- [x] Проверен инструментарий: curl/python/git OK, Go-утилиты отсутствуют

## Следующий шаг (для агента)
1. Подтвердить in-scope (письмо на `bugbounty@timeweb.ru`), получить тестовые аккаунты
2. Пассивный recon: crt.sh + wayback + GitHub + docs → `01-recon/SUBDOMAINS.md`, `ENDPOINTS.md`
3. Отсеять out-of-scope, зафиксировать в `_notes/PROGRESS.md`

## Жёсткие ограничения (напоминание)
- Только подтверждённые домены; rate ≤ 2 RPS; никакого DoS/брутфорса
- Весь трафик через Burp `127.0.0.1:8080`
- SQLi: только `SELECT database()/@@version/user()/system_user()/@@hostname` + схема
- Чтение файлов: только `/etc/ufw/user6.rules`
- SSRF: только `192.168.4.72:8000`
- Креды — только в `.env`; не DELETE / массовые POST/PUT без подтверждения
