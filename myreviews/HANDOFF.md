# HANDOFF — MyReviews (Standoff 365)

> **⚡ Новая сессия: сначала `_session/START-HERE.md`** (срез состояния + следующее действие).
> Затем: `scope.txt` → `out_of_scope.txt` → `_program/TESTING-POLICY.md` →
> `_program/API.md` → `01-recon/RECON-PLAN.md` → `_notes/PROGRESS.md` →
> `_session/current_progress.md`.

## Текущий статус
- Программа: MyReviews (Craftum, Standoff 365 Bug Bounty), #2 / обновлённая
- Хантер: Al_x_Pv (`X-Bug-Bounty: Al_x_Pv`)
- Стадия: **Шаги 7 (7.1–7.6), 8, 11, 12, 13, 14, 15, 16 и 17 закрыты** — RCE/XSS/BOLA не подтверждён нигде,
  путь хранилища **не раскрыт** (5/5 GET → 404), виджеты по XSS **чистые**, публичный API виджетов
  **без утечек** (`tags` — публичная фича-фильтр, BOLA `firm/tags` нет). **Шаг 8:** логотип фирмы —
  data-URI в БД (файла нет), `create-negative` — тот же allowlist, `parent_id` защищён в update и create,
  XSS в идеях опровергнут статикой (DOMPurify 3.4.12). **Шаг 13:** AI `generate-answer` —
  контроль пройден (200 «Ответ сгенерирован»), чужое → 403; GET-переключатели
  `pin/hidden/spam-switch` и `set-status` → 403; `download-csv` по чужой фирме → 0 строк.
  **Шаг 14:** управление ролями — `update-role`/`delete-role` по своей записи 200, по моей из ACC2 → 403;
  `role_id=1` не назначается (`assignable:false`); `add-role` создаёт сироту `user_id:null` без эффекта
  (не находка). **Шаг 15:** write-каналы `firm/*` — `Firm[widgetConfigs][*][widget_config]` (своя → 200 +
  эффект в кабинете и в публичном виджете, чужая int/UUID/новый configId → 403), `get-data-csv?ids[]` —
  поэлементный скоупинг, `delete-config` и `add-clients` — 403 на чужой (дифференциальный контроль),
  `access?level=` — `true` только на своей; `start-service-answer-request` — гейт по тарифу (не проверено).
  **Шаг 16:** привязка почты к отзыву — `add-mail-auth`/`retry-mail`/`confirm-mail` **ownership НЕТ**
  (на чужом отзыве доходит до валидации токена), `add-mail-auth` работает **без JWT**, но
  **последствия нет**: подтверждение лишь публикует публичный отзыв, управления отзывом автору не даётся.
  **Шаг 17:** `firm/update-answer-info?id=<firm_id>` — **ownership есть** (своя 200 + эффект в
  `firm/view.answerInfo`, чужая 403 в обе стороны, диф. контроль своя 400 vs чужая 403, без JWT 401);
  `firm/patterns` — публичный справочник, `firm/tags-summary` — нет id фирмы (BOLA нет).
  Ответ команды 07.12.2026 — `_session/REQUEST-TO-PROGRAM.md`, протоколы шагов —
  `_session/STEP13-RESULT.md`, `STEP14-RESULT.md`, `STEP15-RESULT.md`, `STEP16-RESULT.md`, `STEP17-RESULT.md`
- ⛔ **Заблокировано до письменного ответа команды:** загрузка файлов / webroot, вариант B
- **Свободно:** шаг 6 (SSRF `firm/iplocate-address`, `firm/suggest-address`) — низкий приоритет
- **Требует решения человека (не делать самому):** `review/add-auth` (нужен реальный OAuth-токен
  сторонней площадки), `sale/update` (биллинг вне scope), `add-role` по чужому email (согласование)
- Отчётов: 0 · Подтверждённых уязвимостей: **0**
- Выдано аккаунтов: **2** (ACC1 `44021`, ACC2 `44088` — своя регистрация)
- **Срок жизни аккаунта: ~7 дней** → работаем по дневному плану (см. ниже)

## Почему эта цель
33 принятых из 951 сданных → конверсия ~3,5 %, низкая конкуренция по «серверным»
классам (все массово идут в тарифы/квоты, а это прямо исключено).
Максимум 50 000 ₽, но оценивают по последствию, а не по названию класса.

## Ключевое отличие от Timeweb / PT AF Cloud
| Timeweb / PT AF | MyReviews |
|---|---|
| Биллинг, обход оплаты — главный вектор | **Биллинг/тарифы/квоты — ВНЕ SCOPE** |
| RCE до 200–500 тыс. | максимум 50 тыс., но Critical — индивидуально |
| Много поддоменов | 1 домен + `*.myreviews.dev`, API на `myreviews.dev/v1` |
| Один аккаунт хостинга | 1 аккаунт + своя вторая регистрация для межаккаунтных проверок |

## Скоуп (кратко)
- `myreviews.ru`, `myreviews.dev`, `*.myreviews.dev` — и всё.
- API: `https://myreviews.dev/v1`, JWT Bearer, Yii2-обёртка форм.
- Вне scope: всё остальное + тарифы/квоты/демо + публичные данные карточек и виджетов.

## Приоритетные векторы (под этот скоуп)
1. **BOLA/IDOR между организациями** — `firm/*`, `review/index?ReviewSearch[firm_id]`,
   `review/create-tag?review_id=<int>`, `review/delete-tag`, `review/delete-answer`,
   `review/create-answer?review_id=<int>` (ответ от имени чужой организации).
2. **JWT / ATO** — claims, подпись, `user/update` mass assignment, `join-by-email`,
   `forgot-password` (токен восстановления = авторизационные данные).
3. **Действия от имени чужой фирмы** — `firm/update`, `firm/add-service`,
   `review/delete` (серверный эффект на чужом объекте).
4. **Загрузка изображений** — `review/create` (до 10 файлов), `user/update`,
   `firm/create` → RCE / traversal / stored XSS с impact.
5. **SSRF через парсер/привязку площадки** — только `192.168.4.72:8000`,
   только с защищённым последствием (не blind-callback).
6. **AI-фичи** (`review/generate-answer`) — утечка чужого контекста, инъекция с impact.

## Что уже сделано
- [x] Каркас `myreviews/` (структура по образцу `timeweb/`, адаптирована под SaaS-отзывы)
- [x] Прочитана и законспектирована документация API (`_program/API.md`)
- [x] Стек снят Wappalyzer → `01-recon/TECH.md`
- [x] Шаги 2–5.1: IDOR/tenant isolation, `review/*`, SQLi, mass assignment, ATO — **всё защищено**
- [x] Шаги 7.1–7.5: загрузка файлов разобрана — **RCE/XSS не подтверждён**
- [x] Запрос согласования отправлен и **получен ответ** (`_session/REQUEST-TO-PROGRAM.md`)
- [x] Шаг 7.6 (Вариант A): 5/5 GET → 404, путь хранилища не раскрыт (`_session/VARIANT-A-RESULT.md`)
- [x] Шаг 11 (виджеты): XSS **не подтверждён** — React children + нет `message`-листенера
      (`_session/STEP11-WIDGETS-RESULT.md`)
- [x] Шаг 12 (публичный API виджетов): PII нет, `tags` = публичная фича-фильтр, XSS-стока нет,
      BOLA `firm/tags` нет (`_session/STEP12-TAGS-RESULT.md`)
- [x] Шаг 8: `firm/create` логотип — **data-URI в БД**; `create-negative` — **тот же allowlist**;
      `parent_id` **защищён**; XSS в идеях — DOMPurify (`_session/STEP8-RESULT.md`)
- [x] Шаг 13: AI `generate-answer` — **контроль пройден** (генерация только для жалоб `rating=0`),
      чужое → 403; `pin/hidden/spam-switch` + `set-status` → 403; `download-csv` чужая фирма →
      0 строк (`_session/STEP13-RESULT.md`)
- [x] Шаг 14: роли/команда — `update-role`/`delete-role` по чужой записи → **403** (контроль: своя → 200,
      повтор → 400 «не найдена»); `role_id=1` `assignable:false`; `add-role` создаёт сироту
      `user_id:null` без доступа (не находка) (`_session/STEP14-RESULT.md`)
- [x] Шаг 15: `firm/*` — новый канал записи `Firm[widgetConfigs][*][widget_config]` **защищён**
      (своя → 200 + эффект, откат байт-в-байт; чужая int/UUID/новый `configId`/`middle_page_config` → 403);
      `get-data-csv?ids[]` — **поэлементный** скоупинг (смешанный массив → только своя строка);
      `delete-config` — ownership раньше валидации; `add-clients` — симметричный контроль;
      `access` — `level` игнорируется, `true` только на своей (`_session/STEP15-RESULT.md`)
- [x] Шаг 16: привязка почты к отзыву (`add-mail-auth`/`retry-mail`/`confirm-mail`) — ownership **нет**
      (на чужом отзыве → «неверный токен», а не «нет доступа»), `add-mail-auth` работает **без JWT**,
      но последствия нет: подтверждение лишь публикует публичный отзыв, управления отзывом автору не даётся
      (`_session/STEP16-RESULT.md`). `review/add-auth` — **не проверено** (нужен реальный OAuth-токен)
- [x] Шаг 17: `firm/update-answer-info?id=<firm_id>` — **ownership есть** (своя 200 + эффект в
      `firm/view.answerInfo`; чужая 403 в обе стороны; диф. контроль своя 400 vs чужая 403; без JWT 401);
      `firm/patterns` — публичный справочник; `firm/tags-summary` — нет id фирмы (`_session/STEP17-RESULT.md`)
- [ ] Шаг 6: SSRF `firm/iplocate-address?ip=192.168.4.72` (+ `firm/suggest-address`) — низкий приоритет
- [ ] `.env` заполняет пользователь (логин/пароль) — файл в `.gitignore`
- [ ] Письмо на `bugbounty@myreviews.ru`: email + ссылка на верифицированный профиль
      Standoff365 → доп. тестовое время тарифа (раздел 12)

## 7-дневный план (аккаунт протухает)
| День | Что делаем | Папка |
|---|---|---|
| 0 | Каркас, `.env`, второй аккаунт, карта эндпоинтов по API-докам | `01-recon/`, `_program/API.md` |
| 1 | Пассивный recon: `*.myreviews.dev`, JS-бандлы, docs, `/v1/user/*` | `01-recon/` |
| 2 | Аутентифицированный проход (только GET), карта объектов + UUID/ID | `_notes/feature-map.md` |
| 3 | BOLA/IDOR-матрица: аккаунт #1 vs #2 по всем `?id=`, `?firm_id=`, `?review_id=` | `03-access-control-idor/` |
| 4 | Действия от имени чужой организации: update/delete/add-service/answer/tag | `05-`, `06-` |
| 5 | Загрузка файлов + JWT/ATO + SSRF (`192.168.4.72:8000`) | `09-`, `02-`, `07-injection/ssrf` |
| 6 | Сборка PoC и отчёт по шаблону, проверка на дубликаты | `14-reports/` |
| 7 | Отправка отчёта / запрос продления тестового времени | — |

## Жёсткие ограничения (напоминание)
- Только `myreviews.ru`, `myreviews.dev`, `*.myreviews.dev`; rate ≤ 1–2 RPS
- Никакого DoS/брутфорса/массового перебора ID и email
- **Не публиковать** тестовые отзывы/payload в карточках чужих организаций
- Внутренняя сеть: только `192.168.4.72:8000`; файлы: только чтение `/etc/ufw/user6.rules`
- Креды — только в `.env`; не DELETE / массовые POST/PUT без подтверждения пользователя
- Остановиться сразу после подтверждения результата

## Ограничения из ответа команды программы (07.12.2026) — приоритет над прежними планами
- **Вариант A исчерпан**: бюджет 5 GET к `review/image` израсходован, повторять нельзя.
- ⛔ Не переходить по обнаруженным путям и на домены вне scope (никаких `-L`, ручных переходов).
- ⛔ Не загружать новые файлы «для этой проверки».
- ⛔ Вариант B (в т.ч. безвредный маркер-файл) **запрещён** — они проверяют сами.
- ⛔ Не снимать `hidden` у своих отзывов ради получения 200 (смена состояния).
- `/etc/ufw/user6.rules` — только при **уже найденном** произвольном чтении; искать способ нельзя.
- «Нет валидации содержимого + нет nosniff» — **не уязвимость** по их правилам, в отчёт не идёт.
