# Bootcamp Standoff365 — разведка стенда «edu.stf» (26.12.2026)

Scope: **10.124.1.224/27**. Всё ниже — только внутри scope.
Метод: ICMP sweep → nmap top-100 `-sV` → AXFR с `10.124.1.240` → curl по vhost'ам.

---

## 1. Ключевая находка: DNS-сервер отдаёт AXFR (zone transfer)

```
dig @10.124.1.240 edu.stf AXFR
→ 18 records, весь домен edu.stf
```

**Почему это важно.** DNS-сервер должен отвечать переносом зоны только доверенным
секундарным серверам. Здесь `allow-transfer` открыт всем → любой в сети получает
полный список внутренних имён и их IP. Это классическая ошибка конфигурации
(MITRE ATT&CK **T1590.002 — Gather Victim Network Information: DNS**), она не «взлом»,
но резко сокращает фазу разведки: вместо брутфорса имён мы просто читаем карту.

**Фикс:** `allow-transfer { <IP секундарного NS>; };` + `allow-query` по нужным сетям,
плюс `notify` только на свои NS. Проверка: `dig @ns AXFR domain` с чужого хоста → `Transfer failed`.

**Отдельная зацепка:** `mail.edu.stf = 10.124.1.203` — **адрес ВНЕ scope** (scope: .224/27).
К нему не ходим. Фиксируем как факт и игнорируем.

---

## 2. Инвентарь хостов и сервисов

| Домен | IP | Порт | Стек | Заголовок / что это | Гипотеза |
|---|---|---|---|---|---|
| `aircraft.edu.stf` | .231 | 80 | nginx 1.25.4 + JSESSIONID | Bootstrap Login Form | Java-приложение, логин; JSESSIONID → session-логика, IDOR? |
| `calculator.edu.stf` | .232 | 80 | Apache **2.4.49** Unix | Apache2 Debian Default Page | ⚠️ CVE-2021-41773/42013 (path traversal → RCE) |
| — | .232 | 8080 | **Golang net/http** | 619 байт, статика | отдельный сервис/API, вероятно без auth |
| `library.edu.stf` | .233 | 80 | Apache 2.4.54 + WordPress | Digital Crafts company | WP: REST `/wp-json/`, юзеры, плагины |
| `wp.edu.stf` | .234 | 80 | Apache 2.4.51 + **PHP 7.4.27** | Just another WordPress site | WP + старый PHP |
| `www.edu.stf` | .235 | 80 | Apache 2.4.57 | Heavy Logistics | бизнес-логика (логистика), + FTP 21 на том же хосте |
| — | .235 | 21 | **vsftpd 3.0.3** | — | анонимный вход / запись |
| `gallery.edu.stf` | .236 | 80 | Apache 2.4.29 | (без title) | файловый сервер/галерея → upload, LFI |
| `utils.edu.stf` | .237 | 80 | nginx 1.14.2 | **PDF converter** | ⚠️ конвертер = SSRF / command injection / LFI |
| `shop.edu.stf` | .238 | 80 | Apache 2.4.56 | BCORE Admin Dashboard | магазин: логика цен, IDOR, admin-панель |
| `tokenizer.edu.stf` | .239 | 80 | Apache 2.4.41 | **Test auth Server** | ⚠️ auth-сервер + открытый PostgreSQL 5432 |
| — | .239 | 5432 | PostgreSQL 12.x | — | trust-auth? дефолтные креды (1 попытка) |
| `smashmusic.edu.stf` | .241 | 80 | Apache 2.4.41 | SmashMusic | контент-сайт, upload |
| `test-webserver.edu.stf` | .242 | 80 | Apache 2.4.29 | Offline | «offline» — возможно debug/заглушка |
| `vpn.edu.stf` | .253 | 443 | TLS | не опознан | VPN-портал/веб-интерфейс |
| `bind.edu.stf` | .240 | 53 | BIND 9.16.48 | DNS | AXFR ✅ |
| `mail.edu.stf` | **.203** | — | — | ⛔ ВНЕ SCOPE | не трогаем |

Пустые по top-100: .224–.230, .243–.252, .254, .255 (up по ICMP).

---

## 3. Приоритет для первого разбора (web/API — наш фокус)

1. **`utils.edu.stf` (.237) — PDF converter.** Конвертер — самая частая точка SSRF,
   инъекции команд и чтения файлов. Один сервис, понятная бизнес-функция, легко доказать риск.
2. **`calculator.edu.stf` (.232:80) — Apache 2.4.49.** CVE известный, проверка 1–2 запросами.
   Даже если не сработает — зафиксируем как «проверено».
3. **`aircraft.edu.stf` (.231) — Bootstrap Login.** Java + сессии: логика аутентификации,
   перебор не нужен — смотрим на обход через параметры/IDOR.
4. **`shop.edu.stf` (.238)** — бизнес-логика цен (наш позиционируемый профиль).
5. **`tokenizer.edu.stf` (.239)** — auth-сервер + Postgres: связка «веб + БД».

## 4. Чего НЕ делаем
- Не сканируем `10.124.1.203` (mail) — вне scope.
- Не брутфорсим (SSH, FTP, Postgres, логины) — запрещено правилами.
- Не `-T5`, не DoS, не фаззинг без паузы.
