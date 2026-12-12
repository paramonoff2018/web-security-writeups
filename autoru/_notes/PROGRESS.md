# PROGRESS — журнал Авто.ру (что уже проверено)

> Внешняя память. Обновлять **после каждого шага**. Не дублировать проверки.
> Формат: дата → актив → что проверяли → чем → результат → вердикт.

## Статус
- Программа: **Авто.ру (Т-Банк, Standoff 365)** · Хантер: **Al_x_Pv** (`X-Bug-Bounty: Al_x_Pv`)
- Стадия: **Пересбор трафика выполнен; `01-recon/TECH.md` заполнен фактами.** Дальше — карта API
  по бандлам и матрица IDOR/BOLA.
- Отчётов отправлено: **0** · Подтверждённых уязвимостей: **0**
- Аккаунты: #1 seller `id=31715121` (AU_ACC1) · #2 buyer `id=168024786` — залогинены в логах
- Активы к цели: **apex `auto.ru` теперь ловится** (533/385 запросов), `apiauto.ru` — по-прежнему 0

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
1. Нужны аккаунты (пользователь создаёт) и `.env`.
2. Нужен первый экспорт трафика по каждому аккаунту в `logs/{seller,buyer}/`.
3. Публичной API-документации нет — карта API собирается из бандлов и логов.

## Наблюдения для письма команде (по мере необходимости)
- (пусто)
