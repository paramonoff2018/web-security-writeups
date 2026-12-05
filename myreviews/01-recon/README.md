# Recon — MyReviews

Материалы разведки. Сырьё не коммитим (`raw/`, `filtered/` в `.gitignore`),
в git попадают только выжимки.

## Файлы
- `RECON-PLAN.md` — пошаговый план (главный документ)
- `TARGETS.md` — таблица целей и приоритетов
- `TOOLS.md` — инструменты, установка, готовые curl-запросы
- `LOGS.md` — **как отдать экспорт Burp/Logger++ и что с ним сделает агент**
- `SUBDOMAINS.md` — выжимка по `*.myreviews.dev`
- `ENDPOINTS.md` — эндпоинты и параметры (сверено с `_program/API.md`)
- `TECH.md` — стек и фингерпринт (заполнен по Wappalyzer)
- `raw/` — сырые выгрузки (`api-docs.html`, `.txt`, DNS) — в git не попадает
- `filtered/` — выжимки после `_notes/parse_burp_log.py` — в git не попадает

## Пайплайн данных
```
Burp/Logger++  →  logs/loggerpp.json  →  _notes/parse_burp_log.py
               →  01-recon/filtered/{summary,api-map,auth-flags}.txt
               →  _program/API.md (дополнить) + _notes/feature-map.md
```
Подробности — `LOGS.md`.

## Статус
Фаза 0 завершена: документация API изучена, стек снят. Ожидаем `.env` и экспорт трафика.
