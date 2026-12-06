# CURRENT PROGRESS — MyReviews (Standoff 365)

> Актуальное состояние. Перезаписывать после каждого шага.
> **Продолжение работы:** «Прочитай `_session/current_progress.md` и продолжи».

**Хантер:** Al_x_Pv · **Заголовок:** `X-Bug-Bounty: Al_x_Pv`
**Прокси:** `http://127.0.0.1:8080` (Burp Community)
**Окружение:** Kali VM, `~/pentest-ai/web-security-writeups/myreviews`, Python 3.14.8
**Стадия:** Шаг 2 — Tenant Isolation (IDOR) **проверен, уязвимости нет** на `firm/*` и `surveys/*`
**Отчётов:** 0 · **Аккаунты активны:** ACC1 `44021`, ACC2 `44088`
**Дедлайн:** аккаунт ~7 дней

---

## Шаг 2 — Tenant Isolation (IDOR): READ + WRITE  [06.12.2026]

**Что делали:** проверили, может ли ACC2 прочитать/изменить данные ACC1.
Матрица — `03-access-control-idor/idor-matrix.md`, скрипт — `_tools/idor_probe.sh`.

**Объекты:**
- ACC1: firm `96981` Test-user, firm `96978` Bug-Bounty, survey `2009`
- ACC2: **создана своя** firm `97071` (+ автогруппа `97072`) — для корректного контроля

**READ (13 эндпоинтов, 200 vs 403/404):**
- `firm/get-{counts-data,line-chart,pie-chart}` → ACC2 **403** ✅
- `surveys/2009{,/results,/export}`, `survey/responses` → ACC2 **404** «не найден» ✅
- `firm/access` → `data:true` у ACC1, `data:false` у ACC2 ✅
- `user/get-firm` → скоупится по JWT ✅
- `firm/tags`, `review/index` — пусто у обоих ⚠️ тест неинформативен

**WRITE (контроль + атака):**
- Контроль: ACC2 → **своя** `97071` = **200** ✅ (эндпоинт работает)
- `firm/update?id=96981` → **403**; `id=96978` → **403**; по **UUID** → **403** ✅
- `firm/add-service`, `firm/delete-service`, `firm/delete-config` → **403** ✅
- `firm/update` без `id` → 400 «Отсутствуют обязательные параметры: id» ✅
- Целостность: имена `96981`/`96978` под ACC1 **не изменились** ✅
- `user/add-role` со своим email → 400 «Нельзя назначить роль самому себе» ⚠️

**Вывод:** Tenant Isolation на `firm/*` и `surveys/*` реализован **корректно**.
Гипотеза «смешение int/UUID обходит проверку» — **опровергнута** (оба формата защищены).

**Важный методологический урок:** первый прогон дал `403`, но был **невалиден** — у ACC2 не было
своих фирм, поэтому отказ мог означать «нет объектов», а не «чужая фирма». После создания фирмы
ACC2 тест стал чистым. Правило: `403` доверяем только при наличии контроля (свой объект → 200)
и контекста (есть объекты того же типа).

---

## Шаг 1.5 — Автономный терминал (глобально)  [05.12.2026]

**Что делали:** устранили две инфраструктурные проблемы, мешавшие работать автономно.

**Чем / результат:**
- Созданы обёртки `_tools/{ai-run,ai-bg,ai-bg-status}` + установщик `_tools/ai-install-global.sh`.
- Установлены **глобально**: `~/.local/bin/` (уже в `PATH`), правила `~/.continue/rules/ai-terminal.md`,
  глобальный git-ignore `~/.config/git/ignore` (`.ai-out/`).
- Проверено: `ai-run` ловит вывод в `./.ai-out/last.log`; `AI_TIMEOUT=3 ai-run "sleep 60"` → `exit=124`,
  шелл **остаётся жив**; `ai-bg` + `ai-bg-status` — задача в фоне, статус `RUNNING`→`FINISHED`;
  боевой прогон парсинга 294 МБ → `exit=0`, 16 с.
- Документация: `_tools/README.md`.

**Вывод:** агент теперь работает без ручных команд Инженера; правила действуют во всех проектах
(`timeweb/`, `ptaf/`, новые). Коммит `567f7f0`.

**Ограничения (осознанные):** вывод команд в чат не вернётся (ограничение Continue для remote) —
обходим чтением файла; `~` в инструментах создания файлов раскрывается от корня workspace.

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
1. ~~Аккаунт #2~~ — **получен**, работает (ACC2 `44088`).
2. ~~`.env`~~ — **нормализован** (`_tools/normalize_env.py`): `MR_ACC1_JWT`, `MR_ACC2_JWT`.
3. Подтверждение на `add-role` с email **чужого** пользователя (доступ к чужому аккаунту, раздел 3/8).
4. ~~Откуда JWT для `auto-login`~~ — уже неактуально, оба JWT получены легально.

## Окружение / известные проблемы
- ✅ Вывод терминала → `ai-run` / `ai-bg` (лог `./.ai-out/last.log`).
- ⚠️ **`ai-run` теряет значения из `.env`, если не сделать `set -a; . ./.env; set +a;`** —
  в каждой команде, где нужны токены, sourcing обязателен. Без него `Bearer` пустой → **401**.
- ⚠️ Не использовать `~` в путях инструментов — раскроется от корня workspace.
- `main` общая с `timeweb/`, `ptaf/` → коммит выборочный, **без** `git add -A`.
- Логи `.ai-out/` могут содержать секреты → в отчёты не копировать.

## План дальше (кратко)
| Шаг | Действие | Почему |
|---|---|---|
| 3 | `review/create-answer` / `delete-answer` по своим отзывам | int-ID, действие от имени чужой фирмы — **не проверено** |
| 4 | `review/create-tag` / `delete-tag` | int-ID, не проверено |
| 5 | JWT/ATO: инвалидация после `update-password`, mass assignment в `user/update` | ATO-класс, высокая ценность |
| 6 | SSRF `iplocate-address?ip=192.168.4.72` | единственный серверный lookup |
| 7 | `review/create` — загрузка файлов (до 10) | RCE-класс |
| 8 | Отчёт по шаблону | `14-reports/` |