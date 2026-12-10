# CURRENT PROGRESS — Авто.ру (Standoff 365)

> Актуальное состояние. Перезаписывать после каждого шага.
> **Продолжение работы:** «Прочитай `_session/current_progress.md` и продолжи».

**Хантер:** Al_x_Pv · **Заголовок:** `X-Bug-Bounty: Al_x_Pv`
**Прокси:** `http://127.0.0.1:8080` (Burp Community)
**Стадия:** Фаза 0 — каркас создан, recon не начат
**Отчётов:** 0 · **Подтверждённых уязвимостей:** 0
**Аккаунты:** #1 продавец / #2 покупатель — не заведены (`.env` заполняет пользователь)
**Активов к цели:** 0 запросов

## Что сделано (Фаза 0)
- Структура `autoru/` развёрнута по эталону `../myreviews/`.
- Заполнены `scope.txt`, `out_of_scope.txt`, `_program/*`, `_templates/*`,
  `_notes/{env-template,ACCOUNTS,feature-map,PROGRESS}.md`, `01-recon/*`,
  `logs/README.md` + `logs/{seller,buyer}/`, все `0X-*/README.md`.
- `_tools/` (ai-run/ai-bg/ai-bg-status/envload.sh) и `_notes/` парсеры (`parse_autoru_log.py`,
  `parse_burp_log.py`, `parse_loggerpp.py`, `extract_bodies.py`).

## Следующий шаг
1. Пользователь: регистрирует аккаунты #1/#2, заполняет `.env`, делает первые экспорты в
   `logs/seller/` и `logs/buyer/`.
2. Агент: пассивный recon (`01-recon/RECON-PLAN.md` Фаза 1) — поддомены, JS-бандлы, публичные страницы.
3. Разбор первых выгрузок: `python3 _notes/parse_autoru_log.py logs/seller --out 01-recon/filtered/seller`
   (и `buyer`) → заполнить `_program/API.md`, `_notes/feature-map.md`.
