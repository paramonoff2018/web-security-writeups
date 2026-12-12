# Recon — Авто.ру

Материалы разведки. Сырьё не коммитим (`raw/`, `filtered/` в `.gitignore`),
в git попадают только выжимки.

## Файлы
- `RECON-PLAN.md` — пошаговый план (главный документ)
- `TARGETS.md` — таблица целей и приоритетов (стартовый список хостов из scope)
- `TOOLS.md` — инструменты, установка, готовые заготовки запросов
- `LOGS.md` — **как отдать экспорт Burp/Logger++ по каждому аккаунту**
- `SUBDOMAINS.md` — выжимка по `*.auto.ru`, `*.apiauto.ru`, `*.ecredit.*`, `bankbus`
- `ENDPOINTS.md` — эндпоинты и параметры (по мере нахождения)
- `TECH.md` — **стек и фингерпринт (заполнено по заголовкам/HTML/`app-config` из выгрузок Logger++)**
- `raw/` — сырые выгрузки (в git не попадает)
- `filtered/` — выжимки после парсинга (`seller/`, `buyer/`) — в git не попадает

## Пайплайн данных
```
Burp/Logger++  →  logs/{seller,buyer}/*.json  →  _notes/parse_autoru_log.py
               →  01-recon/filtered/{seller,buyer}/{summary,api-map,params,hosts,auth-flags}.txt
               →  _program/API.md (дополнить) + _notes/feature-map.md
```
Подробности — `LOGS.md`.

## Статус
Фаза 0: каркас создан, документации API нет (собираем из бандлов/логов). Ждём `.env` и первые выгрузки.
