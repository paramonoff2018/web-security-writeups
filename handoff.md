# Handoff — Web Security Writeups (точка входа)

> Единый репозиторий: обучение (PortSwigger) + разборы bug bounty.
> Начало сессии: читать этот файл → нужную программу → её `_session/START-HERE.md`.

## Структура репозитория

```
web-security-writeups/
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
- **ПОИСК НОВОЙ ПРОГРАММЫ** — Flowwow приостановлена вендором (VPN-гейт недоступен,
  Bootcamp на площадке тоже упал, ориентир ~6 дней).
- **Bootcamp (Standoff365)** — набивка рейтинга. Площадка временно недоступна, вернуться позже.

## Архив программ
| Программа | Статус | Где |
|---|---|---|
| MyReviews (Standoff365) | закрыта 09.12.2026 | `myreviews/` — эталон структуры |
| Timeweb | архив | `timeweb/` |
| **Flowwow (Standoff365)** | **приостановлена вендором 09.12.2026** | git-тег `flowwow-archive-20261209` |

Контекст Flowwow (из тега): конфиг VPN получен и провалидирован (`remote 185.71.55.202:443`,
inline `<ca> <cert> <key> <tls-crypt>`), но гейт не отвечал — TCP timeout / RST на ~21-й с,
ICMP 100% loss. Наша сторона проверена и чиста: интернет OK, `185.71.55.1/.2` дают RST из сети,
контрольный `93.186.49.156:443` коннектится за 12 мс. Остановились на Шаге 1 (VPN);
аккаунты не заводились, отчётов 0.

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

**Flowwow (09.12.2026, вечер):** папка `flowwow/` удалена из рабочего клона Kali — программа
приостановлена вендором. Вся работа сохранена в git-теге `flowwow-archive-20261209`
(`git show flowwow-archive-20261209 --stat`, восстановление: `git checkout flowwow-archive-20261209 -- flowwow`).
Локально также вычищены VPN-конфиги (`~/vpn/`, `~/Downloads/flowwow.ovpn`, `/tmp/flowwow-vpn.*`).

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
