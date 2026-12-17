# ТЕРМИНАЛ — памятка агента (этот проект)

> Кратко, чтобы не вспоминать с нуля. Полный глобальный регламент —
> `../myreviews/_tools/GLOBAL-RULES.md` (установлен в `~/.continue/rules/`, действует везде).

## Суть проблемы
- Continue/VSCodium по **SSH на kali-vm**. Прямой вывод `run_terminal_command` в чат **не возвращается**
  («Output capture is not yet available»). Шелл **однопоточный** (завис — всё встало в очередь).

## Как работать (обязательно)
- Любую команду, чей вывод нужен: **`ai-run "cmd"`** → пишет лог → я читаю **файлом**.
- Лог по умолчанию: **`$PWD/.ai-out/last.log`** (читаю как `.ai-out/last.log`).
- Долгие (>30 с): **`ai-bg "cmd" <имя>`** + `ai-bg-status <имя>`; логи `.ai-out/<имя>.log`, маркер `.done`.
- Таймаут по умолчанию 300 с; при необходимости `AI_TIMEOUT=900 ai-run "..."`.
- Прямой вызов допустим для «тихих» команд (mkdir/cp/rm/git add).

## ⚠️ ЛОВУШКА CWD (главная причина «застывшего лога»)
- `ai-run` кладёт лог в `$PWD/.ai-out/last.log`, а шелл **помнит последний `cd`**.
- Если cwd ушёл в другую папку → лог уходит туда, а я читаю `_SPRINT/.ai-out/last.log`
  и вижу **старый** вывод (timestamp не меняется). Это НЕ поломка.
- **Лечение:** начинать команду с `cd /home/kali/pentest-ai/web-security-writeups/_SPRINT && ...`
  (или в конце команды возвращать cwd в `_SPRINT`).
- Признак проблемы: timestamp в шапке `.ai-out/last.log` не обновляется.

## Пути
- Workspace = `_SPRINT`. Инструменты (read/edit/create) — по **относительному** пути от `_SPRINT`.
- `../`, `~`, `file:///` в инструментах **не работают**. Файлы вне workspace — только через терминал.
- ⚠️ **НЕ передавать `create_new_file` абсолютный путь!** Он не «уважает» `/home/...` — создаёт файл
  ВНУТРИ workspace по хвосту пути (было: `_SPRINT/home/kali/.../authentication/x.md`). Для файлов
  вне `_SPRINT` (напр. `authentication/`, `csrf/`) — создавать через терминал (heredoc/printf) или
  создать в workspace и `cp` по нужному пути, потом убрать лишнее.
- Kali-путь репо: `/home/kali/pentest-ai/web-security-writeups` (на уровень выше `_SPRINT`).

## Если срочно нужен вывод, а `ai-run` не виден
- Записать вывод **явно** в файл в workspace:
  `{ echo ...; cat ...; } > /home/kali/pentest-ai/web-security-writeups/_SPRINT/.ai-out/manual.log 2>&1`
  (просто прочитать `read_file` → `.ai-out/manual.log`).

## Быстрый шаблон
```bash
cd /home/kali/pentest-ai/web-security-writeups/_SPRINT && ai-run "<команда>"
# затем прочитать .ai-out/last.log
```
