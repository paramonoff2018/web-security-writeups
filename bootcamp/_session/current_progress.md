# Bootcamp Standoff365 — текущий прогресс

> Ведём по правилам `bootcamp/README.md`. Агент читает этот файл первым при старте сессии.
> **Секреты (пароли, токены, флаги) сюда НЕ пишем** — только в `.env` или в чат.

---

## Статус: НАСТРОЕНО, VPN ПРОВЕРЕН, ЖДЁМ ЛОГИН → ЗАДАЧИ
**Дата:** 23.12.2026 (Ср, неделя 2 спринта)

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

### Проверено 23.12
- [x] `openvpn 2.7.8` есть, `/dev/net/tun` есть, VPN-сервер доступен (TCP 443)
- [x] `.env` чистый (ASCII, без CRLF/кавычек); auth-файл = 2 строки, `chmod 600`
- [x] `bootcamp/.env` в `.gitignore` — в публичный репо не уходит
- [x] Скрипты `vpn-up.sh / vpn-status.sh / vpn-down.sh` созданы, syntax-check OK
- [x] VPN **поднят**: `tun0 = 10.127.214.114/18`, маршруты `10.124.0.0/16`, `10.127.0.0/16` via tun0
- [x] VPN **снят**: `tun0 DOWN`, процессов openvpn нет

### Окружение
`nmap`, `ffuf`, `gobuster`, `feroxbuster`, `burpsuite`, `python3.14`, `curl`, `firefox` — есть;
`jq` — нет (парсим python3). `sudo` требует пароль (агент его не имеет и не запрашивает).

### Следующий шаг (следующая сессия)
1. `cd /home/kali/pentest-ai/web-security-writeups && bash bootcamp/vpn-up.sh` (sudo-пароль)
2. `bash bootcamp/vpn-status.sh` — проверить tun0
3. **Логин аккаунта `Al_x_Pv` на hackbase** → Critical events → выписать 31 задачу
   в `bootcamp/01-recon/tasks.md`: `id | [web]/[infra] | название | подсказка`
4. Первая `[web]` задача → разбор с агентом
5. `bash bootcamp/vpn-down.sh` → коммит

### Жёсткие рамки
- Только `10.124.1.224/27`. Никаких сканов за пределами, никакой всей `10.124.x.x`.
- Никакого DoS/брутфорса/`nmap -T5` по подсети.
- Пароли/флаги — только `.env` или чат, никогда в git.

### Журнал
| Время | Событие |
|---|---|
| 13:34 | старт сессии, git чистый (`502cae7`, `main...origin/main`) |
| 13:37 | найдена `bootcamp/`, конфиг VPN в `~/Downloads` |
| 13:41 | VPN-сервер `93.186.49.156:443` отвечает по TCP |
| 13:47 | скрипты `vpn-up/status/down` созданы, syntax OK |
| 13:54 | **VPN поднят** (Александр): `tun0 10.127.214.114/18`, 2 с |
| 13:56 | маршруты `10.124.0.0/16`, `10.127.0.0/16` via tun0 |
| 13:58 | найдено: scope `10.124.1.224/27`, 31 задача, business risk |
| 14:18 | **VPN снят** (Александр): tun0 DOWN, openvpn нет |
| 14:23 | QUICKSTART + конспект, трек Bootcamp вписан в спринт |