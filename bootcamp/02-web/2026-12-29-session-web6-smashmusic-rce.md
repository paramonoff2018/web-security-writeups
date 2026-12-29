# 2026-12-29 — Сессия Bootcamp: [web-6] RCE на smashmusic.edu.stf (.241)

> День недели: Вт (29.12.2026), неделя 3 спринта. Сессия: ~13:40–14:20 (по чату).
> Реальные значения флагов — в `_SPRINT/.ai-out/flags-new.txt` (gitignored).
> **Флаг в git НЕ попадает.**

## Итог дня

| Задача | Хост | Вектор | Баллы |
|---|---|---|---|
| [web-6] RCE | smashmusic.edu.stf (.241) | слабый JWT-секрет → фо́рж токена `admin` → unrestricted file upload (`.phtml`/`.phar`) | +50 |

**Итого за сессию: +50. Накопленный итог: 8 задач / 450 очков.**

## Разведка

- `smashmusic.edu.stf` → 10.124.1.241 (Apache 2.4.41 Ubuntu), лендинг «SmashMusic».
- JS `js/login_demo_userpanel.js`: `demo_btn` → `POST /core/demo_login.php` → ответ = JWT
  → `Cookies.set("jwt", result)` → редирект на `/userPanel.php`.
- `POST /core/demo_login.php` → JWT HS256:
  header `{"typ":"JWT","alg":"HS256"}`,
  payload `{"name":"demo_user","email":"demo_email","iss":"localhost","aud":"localhost",...}`.

## Шаг 1. Брутфорс слабого JWT-секрета

- `.ai-out/jwt241.py` (список слов + john.lst, 1.79M) — не нашёл.
- `hashcat -m 16500` по `rockyou.txt` (14.3M) → **секрет `hetfield_`** (отсылка к Metallica,
  «SmashMusic»). Pot-файл: `.ai-out/hc241.pot`.
- Уязвимость: **слабый симметричный секрет HMAC-SHA256**. Зная секрет, можно подписать
  токен с любым содержимым.

## Шаг 2. Фо́рж токена и доступ к админ-панели

- `.ai-out/forge241.py` — подписывает токен `name=admin` тем же секретом.
- `GET /secret/` → **открытый directory listing** (200): `secretPanel.php`, `uploadMusic.php`.
- С поддельным токеном (`Cookie: jwt=<admin>`) `/secret/secretPanel.php` и
  `/secret/uploadMusic.php` → 200 (роль берётся из `name` в JWT).

## Шаг 3. Обход фильтра загрузки → webshell

- `uploadMusic.php` принимает файл в поле `userfile` (multipart).
- Фильтр: «`Only types allowed: audio/mpeg, audio/mpeg3, audio/basic.`
  `Extensions not allowed: php, cgi, pl, etc.`».
- Обход (`.ai-out/upload241_bypass.sh`): подменил Content-Type части на `audio/mpeg`
  и перебрал расширения. Прошли и загрузились: **`.phtml`, `.php5`, `.php3`, `.php7`,
  `.pht`, `.phar`, `.php.`** → `uploads/<name>`.
- Проверка исполнения (`?c=id`) → **`.phtml` и `.phar` дают RCE**: `uid=33(www-data)`.

## Шаг 4. Флаг

- `GET /uploads/<shell>.phtml?c=/home/rceflag` → `<FLAG web-6>` (у `rceflag` SUID-бит).
- Флаг: `_SPRINT/.ai-out/flags-new.txt` **(не в git)**.

## Причина (root cause)

1. **Слабый JWT-секрет** `hetfield_` — оффлайн-перебор и подделка токена.
2. **Авторизация по полю `name` из токена** — форж `name=admin` открывает админ-функции.
3. **Unrestricted File Upload** — валидация лишь по клиентскому MIME и чёрному списку
   `.php/.cgi/.pl`; альтернативные исполняемые расширения проходят. Apache исполняет
   `.phtml`/`.phar` как PHP.

## Remediation

- JWT: длинный случайный секрет (≥256 бит), ротация, pinned `alg`.
- Роли: хранить на сервере по id, НЕ доверять `name`/claims; отдельный контроль доступа
  на `/secret/*`.
- Загрузка: whitelist расширений + проверка содержимого (magic bytes), случайное
  переименование, хранение вне webroot, отключение исполнения PHP в uploads.
- Отключить directory listing (`Options -Indexes`).

## Уборка стенда

- Залитые шеллы `uploads/s_*` к концу сессии отдавали **404** (стенд откатился/удалены).
  Стенд чист.

## Артефакты (в `.ai-out/`, gitignored)

- `jwt241.py` — брутфорс секрета; `hc241.pot` — найденный секрет.
- `forge241.py` — фо́рж токена `admin`.
- `upload241.sh`, `upload241_bypass.sh` — загрузка/обход фильтра.
- `cleanup241.py` — попытка уборки.
- `flags-new.txt` — флаг (секрет).
