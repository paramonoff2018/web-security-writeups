# PROGRESS — журнал Авто.ру (что уже проверено)

> Внешняя память. Обновлять **после каждого шага**. Не дублировать проверки.
> Формат: дата → актив → что проверяли → чем → результат → вердикт.

## Статус
- Программа: **Авто.ру (Т-Банк, Standoff 365)** · Хантер: **Al_x_Pv** (`X-Bug-Bounty: Al_x_Pv`)
- **Скоуп работы (2026-12-12): `auto.ru` + `auth.auto.ru`.** ⛔ Финтех выключен.
  ⛔ `business.auto.ru` недоступен и не будет. Подробно — `01-recon/TARGETS.md`.
- Стадия: **Активное тестирование начато 2026-12-12. 5 векторов закрыто, 0 подтверждено.**
- Отчётов отправлено: **0** · Подтверждённых уязвимостей: **0**
- Аккаунты: #1 seller `id=31715121` (AU_ACC1) · #2 buyer `id=168024786` — **сессии живые, в `.env`**
  (пересняты 2026-12-12 через `_tools/session_import.py`; старые из выгрузок были протухшие)
- Активы к цели: **apex `auto.ru` ловится** (533/385 запросов), `apiauto.ru` — 0
- **Методика теста:** с сессией vs без `autoru_sid` (не «аноним», т.к. антибот режет чистый запрос).
  Публичные данные = не уязвимость. Уязвимость только если авторизованный видит БОЛЬШЕ.

### 2026-12-12 — Первый боевой прогон: 5 векторов закрыто (IDOR/ATO)
- Инструменты: `_tools/au_client.py` (клиент, ≤2 RPS), `session_import.py`, `bola_chat.py`,
  `bola_lk.py`, `anon_compare.py`, `anon_sid_strip.py`, `idor_scan.py`, `sid_forge.py`.
- **Сессии:** `autoru_sid` из выгрузок **протух** (`auth:false`). Пересняты вручную, импортированы.
  Подтверждено: ACC1 `31715121` (alias AU_ACC1), ACC2 `168024786` (alias AU_ACC2), `auth:true`.
- **Что проверено (факты):**
  | Вектор | Метод | Результат | Вердикт |
  |---|---|---|---|
  | Телефон продавца | `getOfferPhones` (чужой `offerIdHash`) | SUCCESS, но **то же без `autoru_sid`** | публично — **не уязвимо** |
  | VIN-отчёт | `getCarfaxOfferReportRaw` (чужой `offer_id`) | SUCCESS, VIN **замаскирован** `X7M***` | публично — **не уязвимо** |
  | Статистика объявления | `getUserOfferStats` | `OFFER_NOT_FOUND` по чужому | проверка владельца — **закрыто** |
  | Подделка сессии | `autoru_sid` `31715121`→`168024786`, 4 варианта | все `auth:false` | подпись привязана — **закрыто** |
  | Публичная карточка | `getCardMixedListing`, `getRichVinReport` | идентично без sid | публично — **не уязвимо** |
- **Ключевой урок:** «чужой объект отдал данные» ≠ уязвимость. Обязателен контроль без `autoru_sid`.
  Первый прогон дал 2 ложных срабатывания именно из-за отсутствия контроля.
- **Состояние объектов:** ACC1 — 0 активных, 2 снятых (`1161190796-f6e628d2`, `1122626276-740455cf`),
  0 комнат чата. ACC2 — 0 объявлений, чата в трафике нет.
- Найдено **153 чужих `offer_id`** в экспорте покупателя (`_tools/extract_offerids2.py`) — запас целей.
- **Следующий шаг:** BOLA по `room_id` — нужен чат, созданный ACC2 (ACC1 читает чужую комнату).
  Требуется живая сессия ACC2 + создать переписку по объявлению.

### 2026-12-12 — Найден ИИ-бот `autoexpert` + пересмотр скоупа
- Что делали: потоково разобрали сырой экспорт на маркеры LLM (`_session/_tmp/ai_stream.py`),
  проверили типы чат-комнат (`chat_ai_check.py`), прочитали лабу `web-llm-attacks/lab-...-llm-apis.md`.
- **Факты:** бот **`autoexpert`**, модель **DeepSeek** (`AUTOEXPERT_CUSTOM_PROGRAM_autoexpert-inline-suggests-deepseek`,
  541 вхождение), стриминг (`AUTOEXPERT_STREAMING`, ×408), бот отдаёт **карточки объявлений**
  (`AUTORUFRONT-37011_ai_chat_with_offers`) и **анализирует изображения** (`withAnalyzingCaptions`).
  Метод `chatBotPresets/` (`chatBotName`, `withAnalyzingCaptions`), `chatOfferSuggest/` (`offer_id`).
- **Почему важно:** это **excessive agency** — LLM вызывает API от имени пользователя. Аналог лабы
  PortSwigger (LLM → Newsletter API → `$(whoami)@`). Наш тест: управляет ли ботом текст **моего**
  объявления, который видит **другой** покупатель → stored prompt injection.
- **Скоуп пересмотрен:** финтех (`e-credit`/`ecredit`/`bankbus`) **выключен**, дилерский кабинет
  **недоступен**. Остаётся `auto.ru` + `auth.auto.ru`. Гонки на квотах/промокодах сняты
  (вне выплат без чужого impact).
- Переписаны: `01-recon/TARGETS.md` (режим скоупа), `_notes/impact-candidates.md` (вектор №1 — бот),
  `01-recon/ENDPOINTS.md` (§5.0 — бот), `01-recon/TOOLS-SHORTCUT.md` (шпаргалка под наш скоуп).
- Следующий шаг: тест prompt injection по плану §3 в `_notes/impact-candidates.md` (своё объявление, #1→#2).

### 2026-12-12 — ENDPOINTS.md + SUBDOMAINS.md + коммит `1eb1210`
- Что делали: слили `api-map.txt` обоих аккаунтов (`_session/_tmp/merge_api.py`), вытащили схемы
  buyer-only методов из `bodies/buyer/_schemas.txt`, описали хосты по `hosts.txt` + CSP/`app-config`.
- Результат: **129 API-эндпоинтов** (seller 483 / buyer 363 запроса). Найдено **17 методов, которых
  не было в прошлой карте** (`catalogSuggest`, `prometheus`, `searchlineSuggest`, `ugcGetLogbookFeedPage`,
  `getTopicsGql`, `listingBlockGroupOffers`, `getCreditProductList`, `getCatalogTwin`,
  `getCatalogJournalTagUrlPart`, `getSearchlineHistory`, `addToSearchlineHistory`, `getLogbookDiscussions`,
  `addToFavorites`, `getFavoritesCount`); описаны их реальные параметры.
- SUBDOMAINS: **6 хостов** реально отдали ответ, 2 вне scope отброшены. DNS/CT/bruteforce **не запускались**.
- Вывод/вердикт: карта API и хостов готова, всё — по фактам из трафика. Приоритет 1 для IDOR:
  `room_id` (чтение **и запись** в чужой чат), `id[]` в `chatListByIds`, `offerIdHash`
  (телефон/VIN владельца), и **дублирование проверок прав в 5 приложениях**.
- Следующий шаг: матрица BOLA по своим объектам → `_notes/feature-map.md` + `03-access-control-idor/`.

### 2026-12-12 — Заполнение `01-recon/TECH.md` (стек и фингерпринт)
- Что делали: сняли фингерпринт из **реальных** выгрузок (seller 1115 / buyer 1466 записей):
  заголовки ответов, HTML-страницы, inline `app-config` / `app-config-client`, `Request.AsBase64`.
- Чем: `_session/_tmp/tech_probe2.py`, `tech_probe3.py`, `app_config.py`, `appids.py`, `reqh_probe.py`,
  `httpver.py`, `sid_attrs.py`, `csp_cfg.py`, `cookienames.py`, `setcookie_attrs.py`, `proto_probe.py`.
- Результат (факты): `Server: ycalb` (Yandex Cloud ALB) + CDN `nginx`; **HTTP/2** (1085/1114);
  **React 19.3.1** + webpack 65 + @loadable + core-js 3.47.0 + susanin/redux; **9 микрофронтендов
  `af-*`** со схемой `/-/ajax/<app>/`; `X-Powered-By` отсутствует; **Preact/Next.js — 0**;
  `cookiesDomain=.auto.ru`, `autoru_sid` HttpOnly/Secure/без SameSite, `_csrf_token` SameSite=Lax;
  CSP с `nonce` **и** `unsafe-inline` одновременно; `X-CSRF-Token` в 483/483 POST; Bearer — 0.
- Вывод/вердикт: стек задокументирован как **навигация к PoC**, не как находка (версии/техинфо вне выплат).
  Исправлены устаревшие утверждения: «Preact» в `_program/API.md`, «Wappalyzer» в
  `01-recon/README.md` и `_program/CHECKLIST.md`.
- Следующий шаг: разбор JS-бандлов `st.avto.ru/autoru/*_1.js` → полный список `/-/ajax/*`, затем BOLA.

### 2026-12-11 — Изучение двух выгрузок Logger++ (первый прогон 939 / 563)
- Что делали: разобрали оба JSON, отфильтровали по scope, классифицировали трафик.
- Чем: `_notes/parse_autoru_log.py` + диагностика сырья (`_session/_tmp/diag.py`, `regex_test.py`).
- Результат: ~97–99% CDN (avatars/st/photo/playlist) + `auth.auto.ru`. **apex `auto.ru`=0, `apiauto.ru`=0.**
  Не-картинок 27/939 и 5/563. Найдено: регэкспы `^.*\.auto\.ru$` не матчат apex → прод-приложение вне скоупа.
- Вывод/вердикт: данные изучены; в `_notes/impact-candidates.md` — векторы (A1/A4/A5 auth/ATO приоритет),
  в `01-recon/PRE-SCAN-CHECKLIST.md` — исправления скоупа и сбор реального трафика.
- Следующий шаг: пересбор трафика по чек-листу, ловля `auto.ru`+`apiauto.ru`, затем векторы auth.

## Сводка закрытых шагов (НЕ перепроверять)
| Шаг | Вектор | Вердикт |
|---|---|---|
| Стек/фингерпринт | TECH.md | **закрыт 2026-12-12** — React 19.3.1, ycalb, 9 микрофронтендов, `cookiesDomain=.auto.ru` |
| «Preact в стеке» | TECH/API.md | **опровергнуто** — 0 вхождений в обоих экспортах |
| Документация API | apiauto.ru | подтверждено повторно: **0 запросов**, весь API — apex `auto.ru/-/ajax/*` |
| Чужой телефон продавца | `getOfferPhones` | **закрыт 2026-12-12** — публичные данные (одинаково без `autoru_sid`) |
| Чужой VIN-отчёт | `getCarfaxOfferReportRaw` | **закрыт 2026-12-12** — публично, VIN маскируется `X7M***` |
| Чужая статистика оффера | `getUserOfferStats` | **закрыт 2026-12-12** — `OFFER_NOT_FOUND`, проверка владельца есть |
| Подделка `autoru_sid` | ATO через cookie | **закрыт 2026-12-12** — 4 варианта подмены `user_id` → `auth:false` |

## Журнал

### YYYY-MM-DD — Фаза 0: каркас программы создан
- По эталону `../myreviews/` развёрнута структура `autoru/` (01-recon…14-reports, `_program`,
  `_notes`, `_session`, `_templates`, `_tools`, `logs/{seller,buyer}`).
- Заполнены `scope.txt`, `out_of_scope.txt`, `_program/{README,SCOPE,OUT-OF-SCOPE,RULES,
  TESTING-POLICY,CHECKLIST,API}.md`, шаблоны, `_notes/{env-template,ACCOUNTS,feature-map}.md`,
  `logs/README.md`, `_session/START-HERE.md`, `HANDOFF.md`.
- Скопированы обёртки `_tools/` (`ai-run/ai-bg/ai-bg-status/envload.sh`) и парсеры логов `_notes/`.
- **Активных запросов к цели — 0.** Ждём от пользователя: регистрация аккаунтов (#1 продавец,
  #2 покупатель), заполнение `.env`, первый экспорт трафика в `logs/seller/` и `logs/buyer/`.
- Следующий шаг: пассивный recon (`01-recon/RECON-PLAN.md`) + разбор первых выгрузок.

## Блокеры
1. ~~Нужны аккаунты и `.env`~~ — **снято**: сессии #1/#2 есть в выгрузках.
2. ~~Нужен первый экспорт~~ — **снято**: есть два полных экспорта (seller/buyer).
3. Публичной API-документации нет — **частично снято**: 129 эндпоинтов описаны по трафику (`01-recon/ENDPOINTS.md`).
4. **Контуры не собраны:** `business.auto.ru` (дилеры), `e-credit.one` (кредит), `bankbus.ru` (банк) —
   в трафике 0 запросов. Нужен отдельный прогон по ним.

## Наблюдения для письма команде (по мере необходимости)
- (пусто)
