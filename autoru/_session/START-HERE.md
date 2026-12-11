# СТАРТ НОВОЙ СЕССИИ — Авто.ру (Standoff 365)

> Прочитай этот файл ПЕРВЫМ, затем `../HANDOFF.md` → `../_notes/PROGRESS.md` →
> `current_progress.md`. Здесь только срез состояния и следующее действие.

## Где мы сейчас
**Хантер:** Al_x_Pv · заголовок `X-Bug-Bounty: Al_x_Pv`
**Стадия:** Анализ первых выгрузок Logger++ завершён. Выявлена **проблема скоупа** (регэкспы не матчат apex).
**Отчётов:** 0 · **Подтверждённых уязвимостей:** 0
**Аккаунты:** #1 seller `id=31715121` · #2 buyer `id=168024786` (залогинены в логах, `.env` — у пользователя).

## ⏭ ПЕРВЫЙ ВОПРОС ЭТОЙ СЕССИИ
Пользователь спросит: **«дай данные для настройки сканера для Burp»** →
выдай готовые значения из **`01-recon/BURP-SETUP-DATA.md`**. Помни: у него **Burp Community**
(Active Scanner есть только в Pro) — «настройка» = scope + `X-Bug-Bounty` + throttling≤2RPS + Logger++ + Autorize/Param Miner.

## Ключевой вывод (не потерять)
- В обоих JSON почти весь трафик — **CDN (картинки/видео) + `auth.auto.ru`**. **apex `auto.ru`=0, `apiauto.ru`=0.**
- Причина: Scope-регэкспы `^.*\.auto\.ru$` не матчат сам `auto.ru`/`avto.ru`/`apiauto.ru`.
- Исправление и порядок сбора — **`01-recon/PRE-SCAN-CHECKLIST.md`**. Векторы — `_notes/impact-candidates.md`.

## Следующее действие агента (после пересбора)
1. Пользователь пересобирает трафик по `01-recon/PRE-SCAN-CHECKLIST.md` (Scope `^(.*\.)?auto\.ru$` и т.п.).
2. Разбор: `python _notes/parse_autoru_log.py logs/seller --out 01-recon/filtered/seller` (и `buyer`).
3. Заполнить `_program/API.md`, `_notes/feature-map.md`; векторы A1/A4/A5 (auth/ATO) — точечно.

## Что готово
- `scope.txt` / `out_of_scope.txt` (из описания программы Авто.ру, Т-Банк).
- `_program/`: README, SCOPE, OUT-OF-SCOPE, RULES, TESTING-POLICY (RCE/SQLi/файлы), CHECKLIST, API (каркас).
- `_templates/`: report, poc, checklist.
- `_notes/`: env-template, ACCOUNTS, feature-map, PROGRESS + парсеры логов.
- `01-recon/`: RECON-PLAN, README, TARGETS, SUBDOMAINS, ENDPOINTS, TECH, TOOLS, LOGS.
- `logs/seller/`, `logs/buyer/` — два места под выгрузки трафика по аккаунтам.
- `_tools/`: ai-run/ai-bg/ai-bg-status/envload.sh (скопированы, исполняемые).

## Требует пользователя перед старстом recon
1. Зарегистрировать 2 аккаунта (продавец/покупатель — свои), заполнить `.env` (`_notes/env-template.md`).
2. Сделать первые выгрузки Burp/Logger++ в `logs/seller/` и `logs/buyer/` (см. `logs/README.md`).

## Следующее действие агента (после `.env`/логов)
1. Пассивный recon: поддомены `*.auto.ru`/`*.apiauto.ru`/`*.ecredit.*`/`bankbus`, JS-бандлы,
   публичные страницы → `01-recon/SUBDOMAINS.md`, `ENDPOINTS.md`, `_program/API.md`.
2. Разбор выгрузок: `python3 _notes/parse_autoru_log.py logs/seller --out 01-recon/filtered/seller`
   (и `buyer`) → карта объектов/прав в `_notes/feature-map.md`.
3. Матрица IDOR/BOLA по своим объектам → `03-access-control-idor/`.

## Важные ограничения
- Только хосты из `scope.txt`; rate ≤ 2 RPS; `X-Bug-Bounty: Al_x_Pv` в каждом запросе.
- RCE/SQLi/файлы — строго по `_program/TESTING-POLICY.md`.
- Никаких DELETE / массовых POST/PUT без подтверждения пользователя.
- Вывод терминала в чат не возвращается → `ai-run`/`ai-bg` + чтение файла.
