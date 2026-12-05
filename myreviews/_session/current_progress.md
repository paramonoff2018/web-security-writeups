# CURRENT PROGRESS — MyReviews (Standoff 365)

> Актуальное состояние. Перезаписывать после каждого шага.
> **Продолжение работы:** «Прочитай `_session/current_progress.md` и продолжи».

**Хантер:** Al_x_Pv · **Заголовок:** `X-Bug-Bounty: Al_x_Pv`
**Прокси:** `http://127.0.0.1:8080` (Burp Community)
**Окружение:** Kali VM, `~/pentest-ai/web-security-writeups/myreviews`, Python 3.14.8
**Стадия:** Шаг 1 (маппинг эндпоинтов) — **ЗАВЕРШЁН**
**Отчётов:** 0 · **Дедлайн:** аккаунт ~7 дней

---

## Шаг 1 — Маппинг эндпоинтов по Logger++  [05.12.2026]

**Что делали:** разобрали экспорт Burp Logger++ (`LoggerPlusPlus.json`, 294 МБ, 440 записей),
отфильтровали API-эндпоинты, разложили по векторам, выделили Топ-3 для Repeater.

**Чем:**
- `_notes/parse_loggerpp2.py LoggerPlusPlus.json 01-recon/filtered` → `api-map.txt`, `endpoints-detail.txt`,
  `params.txt`, `hosts.txt`, `summary.txt` (потоковый разбор по маркеру записи, без чтения base64-тел).
- `_notes/extract_bodies.py` → `01-recon/filtered/bodies/*` — тела whitelisted-запросов с маскировкой
  паролей/JWT (скан на утечку: 0 совпадений).

**Результат:**
- 438 разобрано, 71 уникальный эндпоинт, 4 хоста. Из них **2 хоста вне scope**
  (`nuc-cdp.digital.gov.ru`, `nuc-cdp.voskhod.ru` — сертификаты НУЦ, случайный трафик браузера).
- Статусы: 200×425, 206×11 (видео), 502×1, **-1×1** (`POST /v1/user/login` — не завершён).
- Лог **авторизованный**: `Bearer` 395, `Cookie` 425, `X-Bug-Bounty` 434.
- Новые эндпоинты сверх `_program/API.md` (**+30**): `user/{get-firm,role-users,roles,add-role,
  update-password,search,tg-token,carrot-token}`, `POST /auto-login?jwt=`, `firm/index`, `firm/delete-config`,
  `firm/get-{avg,line,pie}-chart`, `firm/get-counts-data`, `firm/iplocate-address?ip=`, `surveys*`, `survey/responses`,
  `idea/*`, `visit`.
- Идентификаторы: **acc#1 `profile.id=44021`**, фирмы **96978** (основная), 96980 (создана+удалена),
  **96981**, survey **2009**, idea 301/302 (301 — чужая, только чтение публичного).
- Наблюдение: `firm/*` в UI ходят по **числовому** `id`, а не по UUID (доки обещают UUID) — смешение типов
  подтверждено, на чужом объекте не проверено.
- Секреты, попавшие в лог: JWT в `POST /auto-login?jwt=`, пароли в `user/login`, `user/update-password`
  (в выжимках замаскированы, в отчёты не идут).

**Вывод:** карта готова → `_session/endpoints_map.md`. Топ-3 для Repeater:
`POST /v1/firm/update?id=` (write-IDOR), `POST /v1/user/add-role` (эскалация роли),
`GET /v1/firm/iplocate-address?ip=192.168.4.72` (SSRF-кандидат).

**Следующий шаг:** Шаг 2 — получить/подтвердить аккаунт #2 (своя регистрация), зафиксировать его
`profile.id` и `firm.id`, затем выполнить Топ-1 в Repeater.

---

## Блокеры (нужно от Инженера)
1. **Аккаунт #2** — создан ли? Нужны `profile.id` + `firm.id` (без них «чужой ID» брать неоткуда).
2. `.env` с JWT аккаунта #1 (в логе JWT есть, но мог протухнуть; `exp` из payload ≈ 2027-05).
3. Подтверждение на `add-role` с email **чужого** пользователя (это доступ к чужому аккаунту — раздел 3/8).
4. Откуда взят JWT для `POST /auto-login?jwt=` (логин в логе не завершился, status -1).

## Окружение / известные проблемы
- Вывод терминала в этой сессии **не возвращается в чат** → результат команд писать в файл
  (`_session/_tmp/*.txt`) и читать инструментом.
- Первая версия парсера ушла в O(n²) и заблокировала шелл → **всегда** запускать потоковые скрипты
  с прогрессом в файл и `nohup`, не держать шелл занятым.
- `main`-ветка репозитория общая с `timeweb/`, `ptaf/` → коммит только путей `myreviews/`, **без** `git add -A`.

## План дальше (кратко)
| Шаг | Действие | Артефакт |
|---|---|---|
| 2 | аккаунт #2 + фиксация ID | `_notes/ACCOUNTS.md` |
| 3 | Топ-1 write-IDOR `firm/update` | `05-firms-services/` |
| 4 | `add-role` эскалация | `02-auth-session/` |
| 5 | SSRF `iplocate-address` / `add-service.url` | `07-injection/ssrf/` |
| 6 | `review/create-answer` / `delete-answer` по своим объектам | `06-reviews-answers/` |
| 7 | Отчёт по шаблону | `14-reports/` |