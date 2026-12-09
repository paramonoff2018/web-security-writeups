# Handoff — Web Security Writeups (точка входа)

> Единый репозиторий: обучение (PortSwigger) + разборы bug bounty.
> Начало сессии: читать этот файл → нужную программу → её `_session/START-HERE.md`.

## Структура репозитория

```
web-security-writeups/
├─ flowwow/             # АКТИВНАЯ программа (Flowwow, Standoff365). См. её _session/START-HERE.md
├─ myreviews/           # ЭТАЛОН программы bug bounty (Standoff365 MYREVIEWS, закрыта 09.12.2026)
│                       #   структура 01-recon..14-reports + _program/_notes/_session/_tools
│                       #   стиль работы: шаг=протокол в _session/, журнал в _notes/PROGRESS.md
├─ timeweb/             # программа bug bounty (архив)
├─ bootcamp/            # Standoff365 Bootcamp (обучение)
├─ <vector>/            # обучение PortSwigger: xss, sqli, csrf, access-control, authentication,
│                       #   api-testing, web-llm-attacks, web-cache-deception, path-traversal,
│                       #   nosql-injection, race-conditions, xxe
├─ _shared/             # общие шаблоны: report.md, poc.md, checklist.md
├─ templates/           # шаблон write-up
├─ TOOLS.md             # шпаргалка по инструментам
├─ ENVIRONMENT.md       # памятка по сетапу (Kali/Windows, терминал)
└─ README.md            # обзор прогресса PortSwigger
```

## Активные задачи
- **Flowwow (Standoff365)** — АКТИВНАЯ программа. Точка входа: `flowwow/_session/START-HERE.md`.
  Стадия: Фаза 0 (подготовка — VPN, 2 аккаунта в Kali, 2 JSON по очереди). Скоуп: 8 веб-доменов.
  **VPN обязателен, тестовый город Сусуман.**
- **Bootcamp (Standoff365)** — набивка рейтинга. Площадка временно недоступна, вернуться позже.

## Как заводить новую программу (по эталону myreviews)
1. Скопировать скелет структуры из `myreviews/` (01-recon..14-reports, _program, _notes, _session, _tools).
2. Заполнить `scope.txt`, `out_of_scope.txt`, прочитать описание программы → `_program/`.
3. `_session/START-HERE.md` — срез состояния и следующее действие.
4. Каждый шаг → протокол в `_session/STEPn-*.md`, журнал в `_notes/PROGRESS.md`.

## Ограничения (напоминание)
- Только scope программы; rate ≤ 1–2 RPS; никакого DoS/брутфорса.
- Заголовок `X-Bug-Bounty: Al_x_Pv` в каждом запросе к цели.
- Креды/токены — только в `.env` (gitignore), не в отчёты.
- Стоп сразу после подтверждения результата.

## История очистки (09.12.2026)
Старая структура `~/pentest-ai/*` (программы avito-bizone, bug-bounty-vk-max, pt-af-cloud-standoff,
setka-bb, standoff365, real-world; служебные папки) удалена, всё сведено в этот репозиторий.
Полный бэкап: `/home/kali/pentest-ai-BACKUP-20261209-1259.tar.gz` (12 МБ, включает старый .git).
Сырой лог Burp `LoggerPlusPlus.json` (295 МБ) удалён — не нужен для образца.

## Терминал в этом окружении (важно — читать до команд)

- **Вывод команд НЕ возвращается в чат** (VSCodium/Continue по SSH). Всегда: команда пишет
  результат в файл → агент читает файл инструментом `read_file`. Пример:
  `команда > _session/_tmp/out.txt 2>&1` затем читать `_session/_tmp/out.txt`.
- Обёртки (таймаут + фон, чтобы не подвесить однопоточный шелл): `ai-run "<cmd>"` →
  `./.ai-out/last.log`; `ai-bg "<cmd>" name` + `ai-bg-status name`. Канон: `myreviews/_tools/`,
  установка глобально — `bash myreviews/_tools/ai-install-global.sh`.
- **Шелл — zsh.** Unquoted `$VAR` НЕ делится на слова (в отличие от bash). Для циклов со
  списком: `bash -c '...'` или массив/явные аргументы.
- **`read_file` работает только внутри workspace.** Пути `../` и `/home/...` маппятся криво.
  Нужен внешний файл → скопировать внутрь workspace и читать там.
- Логи `.ai-out/` и `_session/_tmp/` — не коммитить (git-ignore уже настроен).
