# КОНСПЕКТ ДЛЯ НОВОЙ ТЕМЫ (вставить в начало сессии)

> Если файл в репо доступен — агент читает сам. Если нет — текст ниже.
> Полный контекст — `HANDOFF.md` (читать первым), план — `MICRO-SPRINTS.md`.

---

## 1. ОКРУЖЕНИЕ (критично — не забыть)

- Репо: `/home/kali/pentest-ai/web-security-writeups`
- Workspace инструментов (read/create/edit): `/home/kali/pentest-ai/web-security-writeups/_SPRINT`
- Вывод команд в чат **НЕ возвращается**. Цикл: `cd .../_SPRINT && ai-run "cd .../web-security-writeups && <команда>"` → читать `.ai-out/last.log`.
- **CWD-ловушка:** каждую команду начинать с `cd /home/kali/pentest-ai/web-security-writeups/_SPRINT &&` (иначе лог уходит в чужую `.ai-out/`). Признак «лог застыл» — timestamp в шапке не меняется.
- **ai-run рвёт команды >30–60 с.** Долгое — в фон: `nohup ... </dev/null > file.log 2>&1 &`, потом опрос.
- **Пайп `cmd | head` подвешивает терминал** — не использовать; писать в файл и читать файл.
- **Вложенные кавычки в `curl -F` через ai-run ломаются** → скрипт файлом в `.ai-out/`, затем `cp` в `/tmp/` и `bash`.
- Файлы внутри `_SPRINT` — инструментами (относительный путь). Файлы вне `_SPRINT` (bootcamp/, корень) — `create_new_file` в `.ai-out/` + `cp`, либо python-замена через ai-run. `read_file` с `../` НЕ работает (читать через ai-run + sed/cat). `~` в инструментах не раскрывается.
- **`create_new_file` с абсолютным путём — НЕЛЬЗЯ** (создаст внутри workspace по хвосту). Только относительный.
- Секреты (флаги, пароли) — только `.env`, чат, `_SPRINT/.ai-out/` (gitignored). В tracked-файлах — плейсхолдеры.
- Git: `cd .../web-security-writeups && git add -A && git commit -m "..." && git push origin main` → `git status -sb` = `## main...origin/main` без ahead.

## 2. ГДЕ МЫ (на 28.12.2026, ночь)

- **Bootcamp Standoff365: 7 задач / 400 очков / место 909** (порог 300 взят 27.12).
  Закрыто: web-3-1 (SSRF .237), web-10 (CVE-2021-42013 .232), web-2-1 (LFI .235),
  web-2-2 (LFI→RCE log poisoning .235), infra-1, web-4 (upload→RCE .238), infra-3 (VPN конфиг),
  **web-3-2 (RCE .237 — SSRF gopher→PHP-FPM, флаг `0bf39033-9c8f-4cda-9a91-d6b77eeb00d5`)**.
- **Лимит отчётов: осталось 1 из 3** (интервал 60 мин, 3/сутки).
- **Запарковано:** [web-2-3] LPE .235 (CVE-2023-4911; PoC под Ubuntu glibc 2.35, у цели Debian 12
  glibc 2.36). Разбор — `_SPRINT/.ai-out/park-web-2-3.md`.
- **Следующий шаг (вечер 29.12, Вт):** VPN поднять → 1 задача Bootcamp. Кандидаты:
  [web-1-1] library .233 (WordPress, хинт CVE-2023-2068 в Metasploit), [web-9] wp .234,
  [web-5] tokenizer .239 (SQLi — тупик JWT HS256, нужен хинт), [web-6] smashmusic .241,
  [web-8] gallery .236. Затем ядро AppSec/API (PortSwigger access control) + 2–3 ответа в чатах.
- Неделя 3 (28.12–03.01) — идёт, план по дням в `MICRO-SPRINTS.md`.

## 3. ПЛАЦДАРМЫ (не переоткрывать)

| Хост | Что есть | Как |
|---|---|---|
| .235 www | RCE www-data (log poisoning) | LFI `/api/read.php?file=...&ci=<cmd>` + vsftpd log; `_SPRINT/.ai-out/r.sh "cmd"` |
| .238 shop | RCE через upload (EDB-50106) | `ExChangePicture.php` → `assets/img/Profile_Uploaded/`; **шелл откачен (404)** |
| .237 utils | file-read + RCE | `convert.php` SSRF `url=file://`; gopher→PHP-FPM:9000; `_SPRINT/.ai-out/final237.py` |
| .232 calc | RCE daemon + root | CVE-2021-42013 `POST /cgi-bin/.%2e/.../bin/sh` |
| .240 DNS | карта домена | `dig @10.124.1.240 edu.stf AXFR` |

Хинты по заданиям: `http://10.127.2.150/edu/web/<X>/<Y>/<N>-ru.html` (VPN поднят, тянуть curl'ом).
Scope Bootcamp: `10.124.1.224/27`. Полигон недоступен 05:00–09:00 UTC+3.

## 4. ПОДКЛЮЧЕНИЕ К СТЕНДУ

```bash
cd /home/kali/pentest-ai/web-security-writeups && bash bootcamp/vpn-up.sh   # sudo-пароль
bash bootcamp/vpn-status.sh    # tun0 10.127.214.114/18, маршруты 10.124.0.0/16
# ... работа ...
bash bootcamp/vpn-down.sh      # в конце — обязательно снять
```

## 5. ЧТО ДЕЛАЕМ В НОВОЙ ТЕМЕ

1. Прочитать `HANDOFF.md` → `MICRO-SPRINTS.md` (день недели 3) → `00_STRATEGY/METRICS.md`.
2. Поднять VPN → Bootcamp: 1 задача (1 отчёт из оставшихся 3) → запись в
   `bootcamp/02-web/2026-12-29-*.md` + летопись `bootcamp/_session/current_progress.md`.
3. Фоном: PortSwigger access control (2 лабы), черновики 2 ответов в чатах (D3–D4).
4. Вечером: `[x]` в MICRO-SPRINTS + «Итог дня», VPN снять, коммит + пуш.

## 6. ТЕКУЩИЕ ХВОСТЫ

- [ ] Запись сессии 28.12 в `bootcamp/02-web/2026-12-28-*.md` + летопись (по факту сделано, дописать).
- [ ] Ответ «Хакера» (письмо 28.12) → ссылка в METRICS/HANDOFF/README/PITCH.
- [ ] 2–3 ответа в чатах (`04_OUTREACH/CHANNELS.md`, `LOG.md`) — метрика всё ещё 0.
- [ ] Портфолио: вплести Bootcamp-трек (7 задач/400 очков) в PITCH.
- [ ] Ветка LLM/RAG, статья про кликджекинг → Я.Дзен/VC.ru (резервный канал).
- [ ] Хвост: переписать git-историю (флаг в старом коммите ddec7af) или приватизировать репо.

## 7. АРТЕФАКТЫ СЕССИИ 28.12 (в `.ai-out/`, gitignored)

- `park-web-2-3.md` — парковка LPE .235 (вектор, факты, что пробовали, как продолжить).
- `fcgi237.py`, `final237.py`, `probe5.py` — RCE .237 (SSRF→gopher→PHP-FPM).
- `cleanup238.sh`, `cleanup237.py` — уборка стенда.
- `flags.txt` — все флаги (секреты, не в git).
