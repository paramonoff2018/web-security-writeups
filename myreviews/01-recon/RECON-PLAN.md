# Recon Plan — MyReviews (Standoff 365)

**Создано:** Фаза 0
**Статус:** документация API изучена; активных авторизованных запросов к цели не было
**Стек атакующей машины:** Burp Community (Win), переход в Kali/VM; curl, python
(Go-утилиты при необходимости доустановить — см. `TOOLS.md`)

## Предпосылки
- [x] Разобрать описание программы (разделы 1–12) → `../_program/`
- [x] Снять и законспектировать `https://myreviews.ru/api-docs` → `../_program/API.md`
- [ ] Заполнить `../.env` (аккаунт #1) — вручную, пользователь
- [ ] Зарегистрировать аккаунт #2 (`POST /v1/user/join-by-email`, раздел 12)
- [ ] Письмо на `bugbounty@myreviews.ru`: email + верифицированный профиль Standoff365

## Фаза 0. Scope & rules
- In-scope: `myreviews.ru`, `myreviews.dev`, `*.myreviews.dev` — и всё.
- ⛔ Тарифы, оплата, квоты, демо — вне scope даже при работающей функции.
- ⛔ Публичные карточки/виджеты/`firm/services`/`firm/access=false` — не IDOR.
- SSRF-цель: только `192.168.4.72:8000`; файлы: чтение только `/etc/ufw/user6.rules`.
- Приоритет: **межаккаунтные write-IDOR/BOLA** и действия от имени чужой организации.

## Фаза 1. Пассивная разведка (без авторизации)
1. **Subdomain enum** по `myreviews.dev`: crt.sh / certspotter / DNS-дампы, пассивный subfinder.
   - Отсечь не-in-scope: `selcdn`, сторонние CDN, метрику, carrot quest, dashly, sentry.
2. **Wayback / Common Crawl / gau** по `myreviews.ru`, `myreviews.dev` — старые/скрытые пути.
3. **JS-бандлы** сайта и кабинета: `/v1/`-пути, которых нет в доках, ключи, внутренние хосты,
   feature-флаги, имена форм Yii (`*Form`).
4. **Публичные страницы**: `/blog`, `/vopros-otvet`, `/shablony-otvetov`, страницы виджетов —
   понять продуктовую логику (кто владелец, что публично).
5. **robots.txt / sitemap.xml / well-known** — карта путей.

**Артефакты:** `raw/` (сырьё), `filtered/` (выжимка), `SUBDOMAINS.md`, `ENDPOINTS.md`.
Сырьё и выжимки в git не попадают.

## Фаза 2. Живость и фингерпринт (активно, ≤2 RPS)
- `httpx -l subs.txt -title -tech-detect -status-code -rate-limit 2`
- Fallback без httpx:
  `curl.exe -sS -o NUL -w "%{http_code} %{size_download} %{url_effective}\n" --max-time 10 --proxy http://127.0.0.1:8080 https://<host>`
- Отдельно зафиксировать различия dev/prod: `myreviews.ru` (Craftum CMS, nginx 1.18)
  vs `myreviews.dev` (API, nginx 1.28.3).
- **Не трогать** хосты вне `../scope.txt`.

## Фаза 3. Аутентифицированная карта объектов (Burp, только GET)
1. `GET /v1/user/profile` → `id`, наличие `telegram_chat_id`.
2. `GET /v1/firm/list` → UUID своих организаций.
3. Создать свои объекты: `firm/create`, `review/create` (свой отзыв), `review/create-tag`,
   `review/create-answer` — **только на своих тестовых организациях**.
4. Зафиксировать все идентификаторы (UUID + int) → `../_notes/feature-map.md`.
5. Экспорт Logger++ → фильтрация → `filtered/`.

## Фаза 4. Матрица IDOR/BOLA (ядро работы)
Для каждого своего объекта под аккаунтом #2 повторить запрос с ID от аккаунта #1.
Разрешённые методы (по документации):
| Endpoint | Параметр | Что проверяем |
|---|---|---|
| `POST /v1/firm/update` | `id` (UUID, query) | правка чужой фирмы |
| `GET /v1/firm/delete` | `id` (UUID, query) | удаление чужой фирмы (GET!) |
| `POST /v1/firm/add-service` | `id` (UUID, query) | привязка площадки чужой фирме |
| `POST /v1/firm/delete-service` | `id` (UUID, query) | отвязка чужой площадки |
| `GET /v1/firm/tags` | `id` (UUID, query) | чтение чужих тегов |
| `GET /v1/review/index` | `ReviewSearch[firm_id]` | чтение чужих отзывов |
| `POST /v1/review/create-tag` | `review_id` (int) | тег на чужой отзыв |
| `POST /v1/review/delete-tag` | `tag_id` (int) | удаление чужого тега |
| `POST /v1/review/create-answer` | `review_id` (int), `complain` | **ответ/жалоба от чужой фирмы** |
| `POST /v1/review/delete-answer` | `answer_id` (int) | удаление чужого ответа |
| `GET /v1/review/generate-answer` | `review_id` (int) | AI по чужому контексту |

Правила: минимальное число запросов, никакого перебора ID, стоп после подтверждения.

## Фаза 5. Приоритизация гипотез
1. **Write/delete-IDOR по `firm/*`** — прямое попадание в раздел 3 (действие от чужого имени).
2. **`review/create-answer` / `delete-answer` по int-ID** — публичная публикация от чужой фирмы.
3. **`review/index?ReviewSearch[firm_id]`** — массовое чтение чужих отзывов.
4. **JWT/ATO** — `user/update` mass assignment, `forgot-password` token, инвалидация сессий.
5. **Загрузка файлов** — 3 точки (`review/create`, `user/update`, `firm/create`) → RCE.
6. **SSRF** через `add-service.url` — только с защищённым последствием.
7. **AI-фичи** — инъекция/утечка контекста с impact.
8. ⛔ Тарифы/квоты/демо — не тратить время.

## Фаза 6. Отчётность
- `../_templates/report.md`, `../_templates/poc.md`
- Обязательно: подтверждённое последствие из раздела 3, два запроса
  (действие + подтверждение), ID аккаунтов и их права, дата/время, маскировка секретов.

## Правила безопасности в работе
- Rate ≤ 2 RPS, паузы между фазами, никакого DoS/брутфорса.
- Только свои аккаунты и организации; никаких payload в карточках реальных клиентов.
- Никаких DELETE / массовых POST/PUT без подтверждения пользователя.
- Весь трафик — через Burp `127.0.0.1:8080`, заголовок `X-Bug-Bounty: Al_x_Pv`.
- Стоп сразу после подтверждения результата.
