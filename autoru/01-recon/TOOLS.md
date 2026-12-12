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

## Burp Community — что реально стоит
> Общая шпаргалка по инструментам (OSINT/recon, email, dorking, гигиена) — **`TOOLS-SHORTCUT.md`**.
> Внешние ветки: `../../TOOLS.md` (общий справочник), `../../timeweb/01-recon/TOOLS.md`,
> `../../_shared/` (шаблоны отчётов/PoC/чек-листы).

Устанавливается (BApp Store → Install):
- **Logger++** (обязательно) · **Param Miner** · **Turbo Intruder** (race conditions)
- **HTTP Request Smuggler** · **JWT Editor** · **Hackvertor**

⛔ **НЕ устанавливается** (кнопка Install неактивна): **Autorize**, **JS Link Finder**.
Во всех наших доках, где Autorize указан как инструмент IDOR, заменяем на **ручную матрицу**
(две сессии в Burp → Repeater → смена cookie) — см. `TOOLS-SHORTCUT.md` §1.3.

⛔ **GraphQL Raider** не нужен: `/graphql` в трафике = 0, GQL-методы идут как `/-/ajax/*`.

Ограничения Community:
- нет **Collaborator** → blind SSRF/XXE/OOB-SQLi подтверждать нечем (и без impact не принимаются);
- нет **Active Scanner** → «настройка сканера» = scope + `X-Bug-Bounty` + throttling + Logger++;
- история **не сохраняется** между перезапусками → экспорт сразу после прогона.

Границы: работаем по **авто-сегменту + `business.auto.ru`**; **финтех (e-credit/ecredit/bankbus) не трогаем**.

## Заметки по окружению (важно)
- Вывод терминала в чат **не возвращается** → писать в файл (`ai-run`/`ai-bg`), читать файловым инструментом.
- Шелл — zsh; для циклов со списками использовать `bash -c '...'` или явные аргументы.
- `~` в инструментах создания файлов раскрывается от корня workspace — не использовать.
- Cookie/сессии Авто.ру короткоживущие — обновлять перед каждой сессией, экспорт сразу после прогона.
