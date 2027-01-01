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

## 2. ГДЕ МЫ (на 01.01.2027, Пт недели 3)

- **Bootcamp Standoff365: 10 задач / 500 очков / место 909** (10 × 50; порог 300 взят 27.12).
  Закрыто: web-3-1 (SSRF .237), web-10 (CVE-2021-42013 .232), web-2-1 (LFI .235),
  web-2-2 (LFI→RCE log poisoning .235), infra-1, web-4 (upload→RCE .238), infra-3 (VPN конфиг),
  web-3-2 (RCE .237 — SSRF gopher→PHP-FPM), web-6 (RCE .241 — JWT `hetfield_` → форж admin → upload `.phtml`),
  **web-8 (RCE .236 — phar-десериализация → `usort(...,"system")`, 01.01)**.
- **⚠️ ГОТОВИМ ПЛАТФОРМУ И К СОРЕВНОВАНИЮ (с 01.01.2027):**
  - **Турнир Standoff — 8 января 2027 (пт)**, на Hackbase. Зарегистрирован в 3 местах (01.01):
    Hackbase + Портал CyberED (кабинет «Атакующий, январь 2027», логин `RAJ27`, обязательных 0/5)
    + **Telegram-группа CyberED** (инфа по турниру + розыгрыши призов: деньги, подписки, софт, лекции).
    План подготовки и модули — `05_LEARNING/TOURNAMENT-2027-01-08.md`.
  - **Спринт — основа, турнир — плюсом.** Неделю 4 под турнир НЕ перестраиваем: подготовка
    CyberED идёт сверх спринт-плана. Приоритет в вечер: спринт-пункт дня → потом подготовка.
  - **Окна:** 02–04.01 — только вечера; 05–10.01 — весь день (каникулы дают запас).
  - **Задача-максимум:** слизать материалы CyberED (модули «Подготовка к турниру», «Профессия
    Пентестер», «Анализ веб-приложений», «Атаки на AD», «AI Pentest») в единую папку **`TOOLS/`**.
- **Лимит отчётов:** смотреть на платформе (было 1 из 3 на 28.12).
- **Запарковано:** [web-2-3] LPE .235 (CVE-2023-4911; PoC под Ubuntu glibc 2.35, у цели Debian 12
  glibc 2.36). Разбор — `_SPRINT/.ai-out/park-web-2-3.md`.
- **Публикации (01.01):** «Хакер» — поддержка переслала редактору, ответа нет (письмо 28.12).
  Решение: **не ждать — параллельно выбираем рабочий канал** (Я.Дзен / VC.ru и аналоги).
- **Следующий шаг (вечер 02.01, Сб):** по плану дня 6 — Bootcamp 2 задачи + PS 2–3 лабы API +
  каркас разбора #2; сверху — модуль №2 Портала (регламент турнира) и сведение тулз в `TOOLS/`.
  Кандидаты Bootcamp: [web-8] gallery .236 (phar-десериализация), [web-9] wp .234 (Docker escape),
  [web-7] .242, [web-5] tokenizer .239, [web-1-1] library .233 (когда поднимется порт 80).

## 3. ПЛАЦДАРМЫ (не переоткрывать)

| Хост | Что есть | Как |
|---|---|---|
| .236 gallery | RCE www-data (phar-десериализация) | `ajax.php` `action=uploadImage`; `imageURL=file://` — чтение файлов; `imageURL=phar:///var/www/html/images/<f>.txt` — триггер; `.ai-out/g236_build_phar.php` + `.ai-out/g236_s3.sh` |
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
2. **Помнить: готовим платформу и к турниру 8 января** — `05_LEARNING/TOURNAMENT-2027-01-08.md`
   (спринт первым, турнир сверху; окна: 02–04.01 вечера, 05–10.01 весь день).
3. Поднять VPN → Bootcamp: 1 задача → запись в `bootcamp/02-web/2027-01-XX-*.md` + летопись
   `bootcamp/_session/current_progress.md`.
4. Фоном: PortSwigger access control/API (2 лабы), черновики 2 ответов в чатах.
5. Вечером: `[x]` в MICRO-SPRINTS + «Итог дня», VPN снять, коммит + пуш.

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
