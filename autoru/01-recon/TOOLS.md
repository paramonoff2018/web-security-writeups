# Tools — Авто.ру

## Обязательные флаги при любом запуске
- `--proxy http://127.0.0.1:8080` (Burp) — весь трафик в HTTP History на время сессии
- `-H "X-Bug-Bounty: Al_x_Pv"` — идентификация трафика (требование программы)
- rate ≤ 2 RPS (программа: автоскан ≤ 5 RPS) — паузы между запросами/фазами

## Базовые заготовки (уточнить хост/формат по recon)

### Публичная карточка объявления (без логина — как baseline)
```bash
curl -sS "https://auto.ru/<путь-объявления>" \
  -H "X-Bug-Bounty: Al_x_Pv" --proxy http://127.0.0.1:8080 -o /dev/null -w "%{http_code} %{size_download}\n"
```

### Свой профиль (cookie-сессия)
```bash
. ./_tools/envload.sh
curl -sS "https://<in-scope host>/<api путь>" \
  -H "Cookie: $AU_ACC1_COOKIE" \
  -H "X-Bug-Bounty: Al_x_Pv" --proxy http://127.0.0.1:8080
```

### Bearer (если API на JWT)
```bash
curl -sS "https://<in-scope host>/<api путь>" \
  -H "Authorization: Bearer $AU_ACC1_JWT" \
  -H "X-Bug-Bounty: Al_x_Pv" --proxy http://127.0.0.1:8080
```

## Fallback без Go (curl + python)
### Живость поддоменов (≤2 RPS, только in-scope)
```bash
while read -r h; do
  [ -z "$h" ] && continue
  curl -sS -o /dev/null -w "%{http_code} %{size_download} %{url_effective}\n" \
    --max-time 10 --proxy http://127.0.0.1:8080 -H "X-Bug-Bounty: Al_x_Pv" "https://$h"
  sleep 0.6
done < subs.txt
```

## Обработка логов Burp/Logger++
```bash
python3 _notes/parse_autoru_log.py logs/seller --out 01-recon/filtered/seller
python3 _notes/parse_autoru_log.py logs/buyer  --out 01-recon/filtered/buyer
```
Подробности — `LOGS.md`.

## Burp Community
Расширения: **Autorize** (матрица IDOR), **Logger++**, **JWT Editor**, **Param Miner**,
**Turbo Intruder**, **Hackvertor**, **GraphQL Raider** (если GraphQL).
Нет Collaborator → SSRF только на подтверждённый impact, без OOB-доменов.

## Заметки по окружению (важно)
- Вывод терминала в чат **не возвращается** → писать в файл (`ai-run`/`ai-bg`), читать файловым инструментом.
- Шелл — zsh; для циклов со списками использовать `bash -c '...'` или явные аргументы.
- `~` в инструментах создания файлов раскрывается от корня workspace — не использовать.
- Cookie/сессии Авто.ру короткоживущие — обновлять перед каждой сессией, экспорт сразу после прогона.
