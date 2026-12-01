# CURRENT PROGRESS — Timeweb (Standoff 365)

> Актуальное состояние работы. Перезаписывается после каждого шага.
> История шагов — в git-коммитах (`git log --oneline -- _session/`).

**Хантер:** Al_x_Pv · **Заголовок:** `X-Bug-Bounty: Al_x_Pv`
**Прокси:** `http://127.0.0.1:8080` (Burp Community)
**Стадия:** Шаг 0 завершён → ждём команды на Шаг 1
**Отчётов:** 0 · **Активных запросов к цели:** 0

---

## Шаг 0 — Протокол + план разведки

**Что делали:** зафиксировали рабочий протокол, сверили ограничения, спланировали
первые 3 шага recon.

**Чем:** чтение `HANDOFF.md`, `scope.txt`, `out_of_scope.txt`,
`_program/TESTING-POLICY.md`, `_notes/PROGRESS.md`, `01-recon/RECON-PLAN.md`,
`_notes/env-template.md`; `git check-ignore` по `.env` и `logs/`.

**Результат:**
- Создан `_session/protocol.md` (итерации, git, логи, ограничения).
- Git-репозиторий: `origin` = `github.com/paramonoff2018/web-security-writeups`, ветка `main`.
- Подтверждено: `.env` игнорируется (`timeweb/.gitignore:2`), `logs/` игнорируется
  (`timeweb/.gitignore:12`) → секреты и сырой трафик в git не попадут.
- `logs/` создана пользователем, пуста. `.env` ещё не создан (агент его не пишет —
  только пользователь, вручную).

**Вывод / вердикт:**
- Скоуп от пользователя: `*.timeweb.com`, `*.timeweb.ru`; исключения — `vds-*`,
  `sentry`, `/ide/`, `console*`, `webconsole*` + сервисные IP из `out_of_scope.txt`.
  Детальный список исключений берём из `../out_of_scope.txt` (он полнее).
- Приоритет: серверная сторона (биллинг, IDOR/BOLA, access control, SSRF).
  XSS/CSRF на `mail.timeweb.com` и `community.timeweb.com` — не оплачиваются.

**Следующий шаг:** Шаг 1 — пассивный recon (без запросов к целевым хостам).

---

## План первых 3 шагов (утвердить)

### Шаг 1 — Пассивный recon (0 запросов к цели)
- crt.sh / certspotter по `timeweb.com`, `timeweb.ru` → инвентарь поддоменов.
- Отсев out-of-scope: `vds-*`, `console*`, `webconsole*`, `sentry*`, `*/ide/*`.
- Wayback/CDX + публичный GitHub: исторические URL, старые API, утёкшие эндпоинты.
- `timeweb.com/ru/docs/` → карта продуктов, API, лимитов.
- Проверка связки Burp: **один** `GET https://timeweb.com/` через прокси с
  заголовком `X-Bug-Bounty: Al_x_Pv` (подтвердить, что прокси и заголовок работают).
- **Артефакты:** `01-recon/SUBDOMAINS.md`, `01-recon/ENDPOINTS.md`; сырьё → `logs/`.

### Шаг 2 — Аутентифицированное картографирование (Burp, 2 аккаунта)
- Логин: панель `<PANEL_LOGIN>` + почта `<MAIL_LOGIN>`.
- Ручной проход: биллинг, услуги, панель, API, почта — только **GET/навигация**,
  без изменения данных.
- Экспорт Logger++ → `logs/LoggerPlusPlus.json` → фильтрация → `filtered/`.
- **Артефакт:** `_notes/feature-map.md` (эндпоинты, параметры, роли, ID).

### Шаг 3 — Первая гипотеза по карте
- Кандидаты: (a) бизнес-логика биллинга `<PANEL_LOGIN>`, (b) IDOR/BOLA в API,
  (c) SSRF в серверных fetch-эндпоинтах (только `<SSRF_TARGET>`).
- Выбор — по данным Шага 2. Начинаем с (b) IDOR: два своих аккаунта,
  минимальный blast radius, быстрый сигнал.

---

## Что нужно от пользователя перед Шагом 1
1. Создать `timeweb/.env` вручную по `_notes/env-template.md`
   (пароль панели `<PANEL_LOGIN>` — только там, не в чат/логи).
2. Подтвердить: Шаг 1 запускаем как есть (пассивно + 1 контрольный GET)?
