# Bootcamp Standoff365 — текущий прогресс

> Ведём по правилам `bootcamp/README.md`. Агент читает этот файл первым при старте сессии.
> **Секреты (пароли, токены, флаги) сюда НЕ пишем** — только в `.env` или в чат.

---

## Статус: 2 ЗАДАЧИ ВЗЯТЫ (LFR + RCE от root) → ЖДЁМ СДАЧИ В БРАУЗЕРЕ
**Дата:** 26.12.2026 (Сб, неделя 2 спринта)

### Полигон
| Параметр | Значение |
|---|---|
| Платформа | `https://hackbase.standoff365.com` (en-US / ru-RU) |
| Battle | `battle/7` = «Bootcamp», `status: in_progress`, `finishedAt: null` |
| **Scope (ТОЛЬКО ЭТО!)** | **`10.124.1.224/27`** (32 адреса) |
| Задач | **31** critical event (префиксы `[web]` / `[infra]`, есть подсказки) |
| Формат | single_player (redSolo), регистрация открыта |
| Сдача | **business risk** (`autoRisks: true`, `stepsRisks: true`), не «уязвимости» |
| Возвраты | `enableRevert: true`, лимит 3/сутки, интервал 60 мин |
| Простой | 05:00–09:00 UTC+3 (не работаем) |
| VPN-сервер | `93.186.49.156:443/tcp`, cipher AES-256-CBC |
| Гайд | `https://guide.cb.stf365.com/en/` |

### Что найдено 26.12 (подробно — в `01-recon/` и `02-web/`)

**Домен стенда:** `edu.stf` (DNS `bind.edu.stf` = 10.124.1.240).
**Ключевая ошибка конфигурации:** BIND отдаёт **AXFR всем** → полная карта домена
одной командой (18 записей, 12 хостов с сервисами). Документировано в
`01-recon/2026-12-26-recon-edu-stf.md`.

| Домен | IP | Что | Статус |
|---|---|---|---|
| `utils.edu.stf` | .237 | PDF converter (`convert.php`, mPDF 8.0.10) | ✅ **Local File Read** (без auth) |
| — (.232:8080) | .232 | Go-«симулятор АЭС» | ✅ **RCE от root** через загрузку «прошивки» |
| `calculator.edu.stf` | .232:80 | Apache 2.4.49 | ❌ CVE-2021-41773 не сработал (403/500) |
| `aircraft.edu.stf` | .231 | Bootstrap Login (JSESSIONID, Java) | — не разбирали |
| `library.edu.stf` | .233 | WordPress (Digital Crafts) | — |
| `wp.edu.stf` | .234 | WordPress + PHP 7.4.27 | — |
| `www.edu.stf` | .235 | Heavy Logistics + **vsftpd 3.0.3** | — |
| `gallery.edu.stf` | .236 | Apache 2.4.29, без title | — |
| `shop.edu.stf` | .238 | BCORE Admin Dashboard (магазин) | — |
| `tokenizer.edu.stf` | .239 | «Test auth Server» + **PostgreSQL 5432** | — |
| `smashmusic.edu.stf` | .241 | SmashMusic | — |
| `test-webserver.edu.stf` | .242 | «Offline» | — |
| `vpn.edu.stf` | .253:443 | TLS-сервис, не опознан | — |
| `bind.edu.stf` | .240:53 | BIND 9.16.48 | ✅ AXFR |
| `mail.edu.stf` | **.203** | ⛔ **ВНЕ SCOPE** — не трогаем | — |

### Задача 1 — `utils.edu.stf` (10.124.1.237): Local File Read
`POST /convert.php` (без аутентификации), поле `url` → `curl_init($_REQUEST['url'])`
без валидации схемы/адреса → `file://` читает файлы, содержимое уходит в PDF.

```bash
curl -s --resolve utils.edu.stf:80:10.124.1.237 -X POST \
  -F 'url=file:///etc/passwd' http://utils.edu.stf/convert.php -o p.pdf
pdftotext p.pdf -
```
Прочитано: `/etc/passwd`, `/var/www/html/convert.php` (**исходник**),
`composer.json` (mPDF 8.0.10), `nginx.conf`, `/etc/hosts`, **`/var/log/nginx/access.log`**.
Не прочитано (нет прав): `/etc/shadow`, `id_rsa`, `auth.log`.
HTTP-SSRF не работает (любой `http://` → 500 через 30 с).

### Задача 2 — Go-симулятор (10.124.1.232:8080): RCE от root
`temp=99999999999999999999` (переполнение; валидация `min/max` только в HTML) →
скрытая ветка «firmware update»: `GET /firmware` отдаёт **Go-бинарник симулятора**
(2.6 МБ, not stripped), форма грузит его на `POST /DNx4Vbb3bQbXstaUf9YkppEV`.

Реверс `main.main` (`go tool objdump`): zip `./firmware/update.zip` → запись
`Cxg6mbHM8UQXuCwefEDJS3QR` (содержимое = `SJazau2GzHT7vaD7XdMq7zwC`) + запись `sim.sh` →
`WriteFile("./firmware/sim.sh", ..., 0777)` → `exec.Command("./firmware/sim.sh", ...)` →
stdout в HTTP-ответ.

PoC: zip с маркером + своим `sim.sh` → `uid=0(root)`, `pwd=/backend`.
**Штатный `sim.sh` восстановлен из `firmware/firm.zip`**, сервис проверен — работает.
Флага в контейнере нет: задача про business risk, не про строку.

### Окружение
`nmap`, `ffuf`, `gobuster`, `feroxbuster`, `burpsuite`, `python3.14`, `curl`, `firefox`,
`go`, `objdump`, `pdftotext` — есть; `jq` — нет (парсим python3).
`sudo` требует пароль (агент его не имеет и не запрашивает).

### Следующий шаг (следующая сессия)
1. **Александр: сдать 2 находки на платформе** (business risk, структура — в
   `02-web/2026-12-26-...md`, разделы «Business risk»). Записать формат отчёта в `_notes/`.
2. `bash bootcamp/vpn-up.sh` → `vpn-status.sh`.
3. Следующая цель: `shop.edu.stf` (бизнес-логика) / `tokenizer.edu.stf` (auth + Postgres) /
   `www.edu.stf` (FTP 21 + логистика) / `aircraft.edu.stf` (Java-сессия).
4. `bash bootcamp/vpn-down.sh` → коммит.

### Жёсткие рамки
- Только `10.124.1.224/27`. Никаких сканов за пределами, никакой всей `10.124.x.x`.
  (`mail.edu.stf` = 10.124.1.203 — вне scope; мониторинг `10.159.3.25` и чужие
  VPN-адреса участников `10.127.x.x` — тоже не наши, только зафиксированы.)
- Никакого DoS/брутфорса/`nmap -T5` по подсети.
- Пароли/флаги — только `.env` или чат, никогда в git.
- Задача не пошла >1.5 ч → гипотезу в заметки, берём следующую (их 31).

### Журнал
| Время | Событие |
|---|---|
| 13:34 (23.12) | старт сессии, git чистый (`502cae7`) |
| 13:47 (23.12) | скрипты `vpn-up/status/down` созданы |
| 13:54 (23.12) | **VPN поднят**: `tun0 10.127.214.114/18`, маршруты `10.124.0.0/16` |
| 13:58 (23.12) | найдено: scope `10.124.1.224/27`, 31 задача, business risk |
| 14:18 (23.12) | VPN снят, QUICKSTART + конспект |
| 20:27 (26.12) | VPN поднят (Александр), маршруты проверены |
| 20:29 (26.12) | ping-sweep /27 → **14 хостов up** |
| 20:33 (26.12) | порт-скан top-100 → **21 сервис на 12 хостах** |
| 20:38 (26.12) | **AXFR с 10.124.1.240** → полная карта `edu.stf` (12 vhost'ов) |
| 20:45 (26.12) | `utils.edu.stf`: форма PDF-конвертера, поле `url` |
| 20:55 (26.12) | `url=file:///etc/passwd` → **200 + PDF с содержимым** (LFR) |
| 20:57 (26.12) | прочитан исходник `convert.php` (причина — 1 строка) |
| 21:09 (26.12) | `.232:8080`: переполнение `temp` → скрытая ветка firmware |
| 21:11 (26.12) | `/firmware` = Go-бинарник 2.6 МБ, реверс `main.main` |
| 21:22 (26.12) | zip с маркером + `sim.sh` → **RCE от root**, `uid=0(root)` |
| 21:29 (26.12) | штатный `sim.sh` восстановлен, сервис проверен — работает |
| 21:33 (26.12) | заметки в `01-recon/` и `02-web/`, летопись обновлена |
