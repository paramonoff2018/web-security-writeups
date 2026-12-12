# TECH — стек и фингерпринт (Авто.ру)

> **Статус: ЗАПОЛНЕНО по реальным выгрузкам Logger++** (`logs/seller/LoggerPlusPlus.json` — 1115 записей,
> `logs/buyer/LoggerPlusPlus.json` — 1466). Wappalyzer как источник **не использовался**: всё снято из
> заголовков ответов, HTML-страниц и inline-JSON `app-config` / `app-config-client`.
> Скрипты разбора: `_session/_tmp/tech_probe2.py`, `tech_probe3.py`, `app_config.py`, `appids.py`,
> `reqh_probe.py`, `httpver.py`, `sid_attrs.py`, `csp_cfg.py` (выжимки — `_session/_tmp/*_seller.txt`).
>
> ⚠️ **Дисциплина отчёта:** версия/servertoken/стектрейс/IP-DNS — **вне вознаграждения**
> (`out_of_scope.txt`: «Разглашение технической/нечувствительной информации (версии ПО, stacktrace)»,
> «Информация об IP-адресах, DNS-записях и открытых портах»). Здесь это **только навигация к PoC**.

## Источники (фактические)
| Источник | Что дал |
|---|---|
| Заголовки ответов (прод) | `Server`, `X-Autoru-App-Id`, `X-Autoru-Host`, CSP, cookie-атрибуты |
| HTML `auto.ru` / `auth.auto.ru` | `<script src>` бандлов, `<meta>`, inline `app-config` / `app-config-client` |
| JSON-тела API `/-/ajax/*` | микрофронтенды, версии, фича-флаги, эксперименты |
| `Request.AsBase64` | версия HTTP, набор request-заголовков, имена cookie |

## Сводка (заполнено)
| Категория | Технология | Версия / значение | Заметка для нас |
|---|---|---|---|
| Веб-сервер / прокси | **`ycalb`** (Yandex Cloud ALB) | — | фронт `auto.ru`, `auth.auto.ru`, `photo.auto.ru` |
| Веб-сервер (CDN/статика) | **nginx** | версия не раскрыта | `avatars.avto.ru`, `st.avto.ru`, `playlist.video.auto.ru` |
| HTTP | **HTTP/2** | 1085 из 1114 | остальное HTTP/1.1 (29) — служебные |
| Backend/фреймворк | **не раскрывается** | — | `X-Powered-By` = **0**; выдаёт только `X-Autoru-App-Id` |
| Архитектура API | **микрофронтенды + серверный AJAX** | `/-/ajax/<app>/` | 9 приложений, у каждого свой `ajaxPath` |
| Frontend | **React** | **19.3.1** | `st.avto.ru/libs/react/19.3.1/react-with-dom.min.js` |
| Frontend-сборка | **webpack** + **@loadable/component** + **core-js** | webpack `65`, core-js `3.47.0` | SSR + code-splitting, бандлы `*_<hash>_1.js` |
| Роутер / стор | **susanin** (Яндекс) + **redux / react-redux / reselect** | — | `shared-libs_susanin`, `shared-libs_react-redux`, `shared-libs_reselect` |
| Даты | dayjs | — | `shared-libs_dayjs_*` |
| SSR | потоковая отдача | `isPipeableStreamingEnabled: true` | `X-Streaming-On: pipe` / `pipe_full` |
| Мета | og/twitter-разметка | — | `fb:app_id=637663043042422` |
| Ошибки/антибот | **Sentry** (`micro-sentry` 0.0.0) + **X-Yafp** + `fp-pixel.js` | — | Sentry-DSN в inline-скрипте — **не отчитываться** |
| CDN | Яндекс CDN (`yccdn-rukzn01mts-1`) | — | `cache-status: HIT/MISS/REVALIDATED/EXPIRED`, NEL/report-to |
| Аналитика | Яндекс.Метрика (`metrikaId=22753222`), ADFOX/targetads | — | вне scope |
| Next.js / Nuxt / Preact | **отсутствуют** | — | проверено: `__NEXT_DATA__`/`next/static` = 0, `preact` = **0** |

> ⚠️ В прежней версии `_program/API.md` указано «Preact» — **не подтверждается** (0 вхождений в обоих
> экспортах). Источник — `<script src>`: React 19.3.1 + Loadable.

## Микрофронтенды (`X-Autoru-App-Id` из ответов, `app-config.appId` из HTML)
| appId | Версия | `ajaxPath` | Запросов (seller / buyer) | Что это |
|---|---|---|---|---|
| `af-desktop` | `1593.0.ac566965` | `/-/ajax/desktop/` | 44 / 27 | общий каркас страницы |
| `af-desktop-search` | `1585.0.107d1277` | `/-/ajax/desktop-search/` | 129 / 109 | каталог, карточка, избранное |
| `af-ugc` | `1588.0.107d1277` | `/-/ajax/ugc/` | 92 / 185 | логбук, реакции, комментарии |
| `af-desktop-lk` | `1571.0.107d1277` | `/-/ajax/desktop-lk/` | 98 / 21 | личный кабинет, профиль, кошелёк |
| `af-desktop-compare` | `1558.0.107d1277` | `/-/ajax/desktop-compare/` | 30 / — | сравнение |
| `af-chat` | `1547.0.9861d946` | `/-/ajax/chat/` | 67 / 10 | чат/переписка |
| `af-poffer` | `1553.0.9861d946` | `/-/ajax/poffer/` | 11 / 14 | мастер размещения объявления |
| `af-auth` | `1538.0.107d1277` | `/-/ajax/auth/` | 17 / 9 | вход, регистрация, смена email |
| `af-billing` | `1537.0.5b8f2b96` | `/-/ajax/billing/` | 36 / — | оплата, статус платежа |

**Вывод:** схема `/-/ajax/<appId без «af-»>/` → границы сервисов видны по префиксу пути.
Один объект доступен из разных приложений: `desktop`, `desktop-search`, `desktop-lk`, `ugc`,
`desktop-compare` **дублируют** `getUserOffersCategoryCount`, `getAutoLoanOffers`,
`getUserCreditApplicationsCounter`. Это ось BOLA: забытая проверка прав в одном из пяти приложений.

## Конфигурация, вшитая в HTML (`id="app-config"`, серверная)
| Ключ | Значение | Заметка для нас |
|---|---|---|
| `baseDomain` | `auto.ru` | apex — единственная «база» |
| `authDomain` | `auth.auto.ru` | SSO вынесен на отдельный хост |
| `cookiesDomain` | `.auto.ru` | **cookie сессии живёт на весь `.auto.ru`** → доступна всем поддоменам |
| `staticPathReact` | `https://st.avto.ru/autoru` | бандлы |
| `ecreditCabinetDomain` | `go.e-credit.one` | кредитный кабинет — **отдельный контур** (в трафике 0) |
| `cmeDomain` | `cm.expert` | виджеты дилеров, `frame-src *.cm.expert` |
| `moderationFrameHost` | `autoru-moderation.vertis.yandex-team.ru` | внутренний контур — **вне scope** |
| `trustDiehardHostname` | `https://card-form.diehard.yandex.net` | платёжная форма — **вне scope** |
| `trustPaymentApiHostname` | `https://trust.yandex.ru/web` | **вне scope** |
| `map3ApiKey` / `mapsGeosearchApiKey` | клиентские ключи Яндекс.Карт | публичные по дизайну — **не отчитываться** |
| `metrikaId` | `22753222` | аналитика |
| `env` / `envProd` / `envTesting` | `production` / `true` / `false` | тест-контуров в трафике нет |

Второй JSON — `id="app-config-client"` (браузерный): `sentryContext{page, platform, region, blocker}`,
`experimentsData.experiments` (≈60 флагов), `featureToggles.*`, `devFeaturesConfig.*`.
**Полезно:** в `devFeaturesConfig` есть `raw-requests`, `no-internal-network`, `keep-initial-state-in-html`,
`event-logs-debug-logs` — в прод все `false`.

## Модель авторизации/сессии (факт из заголовков)
| Артефакт | Атрибуты (наблюдаемые) | Заметка |
|---|---|---|
| `autoru_sid` | `Domain=.auto.ru`, `Path=/`, `HttpOnly`, `Secure`, `Max-Age=15552000` (180 дн.) | сессия на весь `.auto.ru`; на `/logout/` — `Max-Age=1209600` (14 дн.) |
| `_csrf_token` | `Domain=.auto.ru`, `Path=/`, `Secure`, `SameSite=Lax`, **без HttpOnly** | читается JS (нужен для `X-CSRF-Token`) |
| `_yasc`, `_ym_uid`, `_ym_d` | `SameSite=None`, `Secure` | аналитика/кросс-домен |
| `X-CSRF-Token` | **483/483** POST | CSRF-защита есть на всех наблюдаемых POST |
| `Authorization: Bearer` | **0** | API только на cookie-сессии |
| `_cookie_exchange`, `cycada`, `autoru_crashreport` | сессионные/служебные | механизмы обмена |
| **SameSite у `autoru_sid`** | **не установлен** | кандидат для CSRF-цепочки, но «CSRF без impact» вне наград |

`session.id` в теле `publicApiAuthConfirm` = `<user_id>|<phone>.7776000.<sign>` — внутренняя структура токена
(вектор A4 в `_notes/impact-candidates.md`), не «уязвимость» сама по себе.

## Request-контракт клиента (факт, 483 POST)
| Заголовок | Частота | Значение (наблюдаемое) |
|---|---|---|
| `X-CSRF-Token` | 483/483 | присутствует (значение не выгружалось) |
| `X-Requested-With` | 493 | `XMLHttpRequest` |
| `X-Page-Request-Id` | 483 | hex32, уникален на страницу |
| `X-Retpath-Y` | 483 | URL возврата после действия |
| `X-Client-Date` | 483 | ms-timestamp клиента |
| `X-Client-App-Version` | 483 | версия микрофронтенда (напр. `1585.0.107d1277`) |
| `X-Yafp` | 173 из 483 POST | антифрод-токен, ставится не всегда |
| `X-Susanin-React` | 10 | `true` — признак SPA-перехода |
| `Content-Type` | 483 | `application/json` |
| `Origin` / `Referer` | 481 / 415 | `https://auto.ru`, `https://auth.auto.ru` |
| `sec-fetch-storage-access` | 511 | `active` |

**Для тестов:** `X-Retpath-Y`, `X-Client-Date`, `X-Page-Request-Id` — клиентские (слабая валидация возможна,
но сами по себе — не находка).

## Политика безопасности контента (CSP) — факты
- CSP есть на **40 из 522** ответов `auto.ru` (HTML-страницы) и **17/19** на `auth.auto.ru`.
  JSON-ответы API CSP не отдают.
- В `script-src` одновременно: **`'nonce-<random>'`**, **`'unsafe-inline'`**, **`'unsafe-eval'`**,
  `'report-sample'`. Nonce есть, но `unsafe-inline` его **обесценивает** → внедрённый inline-скрипт выполнится.
  Это **не** отдельная находка (нужен XSS с impact), но ключевой факт для XSS-вектора.
- `report-uri https://csp.yandex.net/csp?...&project=auto_ru&version=<appVersion>` — CSP-репорты наружу.
- `reporting-endpoints: default="https://auto.ru/browserCrashReport/?pageRequestId=…"` — crash-эндпоинт **наш**, in-scope.
- Разрешённые контуры (`frame-src`): `*.cm.expert` (виджеты дилеров), `*.e-credit.one`
  (**кредитный кабинет фреймится в `auto.ru`**), `forms.yandex-team.ru`, `*.vertis.yandex-team.ru`,
  `*.t-static.ru`, `*tbank*`, `*.targetads.io`.
- `frame-ancestors` включает `*.vertis.yandex-team.ru`, `*.cm.expert`, `auth.auto.ru` → clickjacking через
  эти домены всё равно **не** даст награды (clickjacking исключён политикой).

## Заголовки «безопасности» — состояние (только наблюдение)
| Заголовок | Покрытие | Комментарий |
|---|---|---|
| `Strict-Transport-Security` | 520/522 `auto.ru` (**без `includeSubDomains`**) | на CDN `nginx` — с `includeSubDomains` |
| `Referrer-Policy` | 507/522 | `no-referrer-when-downgrade` |
| `X-Frame-Options` | **2/522** | почти нет; роль закрывает `frame-ancestors` |
| `X-Content-Type-Options` | **2/522** | почти нет |
| `Access-Control-Allow-Origin` | 466/522 = `https://auto.ru`, `ACAC: true` | для `auth.auto.ru` — `https://auth.auto.ru` |
| `Access-Control-Allow-Origin` (CDN) | `*` | + `ACAC: true` на 6 ответах `avatars` → браузер отклонит |
| `Vary` | 507 = `User-Agent` | кэш зависит от UA (важно для cache-poisoning гипотез) |
| `Cache-Control` (HTML) | `no-store, private` (161) | у CDN — `max-age=31536000, immutable` |
| `ETag` / `Last-Modified` | 479 / 12 | — |

> ❗ `out_of_scope.txt`: «Отсутствие рекомендованных механизмов защиты (security headers, флаги cookie,
> анти-CSRF) — без рабочей эксплуатации» и «Ошибки в настройке CORS» **не претендуют на выплату**.
> Таблица — контекст для цепочек, а не находка.

## Транспорт и реальное время
- **HTTP/2** на всём прод-фронте: `ycalb` терминирует TLS, upstream — IPv6 `[2a02:6b8:…]` по **:80**.
- **WebSocket push:** `wss://push.yandex.ru/v2/subscribe/websocket?sign=<JWT HS256>` (21 вхождение) —
  `push.yandex.ru` **вне scope**, но модель важна: события чата приходят из внешнего push-сервиса.
- **Отдельного GraphQL-транспорта нет:** `/graphql` = 0. Есть AJAX-методы с «Gql» в имени
  (`chatUserDealerRatingGql`, `deleteLogbookEntityGQL`, `logbookUnsubscribeGQL`) — обычные POST `/-/ajax/*`
  с JSON. Флаг `AUTORUFRONT-33323_use_gql_listing=true` → GQL-выдача каталога внутри тех же путей.
- **DASH-видео:** `playlist.video.auto.ru` → `application/dash+xml` + `cdn.video.auto.ru` (preconnect).

## Загрузка файлов — где искать (по стеку)
| Точка | Наблюдение | Гипотеза |
|---|---|---|
| `poffer` мастер | `state.image_urls[].name = "autoru-vos:<int>-<hex>"` | имена фото генерирует сервер; `disable_photo_reorder` — флаг клиента |
| `/-/ajax/ugc/getCommentImageUploadUrl/` | метод существует (ответ `-1`, не состоялся) | выдаёт URL загрузки → валидация типа/размера |
| `interior_panorama.panoramas[]` | панорамы салона | отдельный пайплайн обработки |
| `avatars.avto.ru/get-autoru-vos/{int}/{hash}/{size}` | `{int}` — int-ID фото | перебор `{int}` отдаёт только публичные фото (низкий IDOR) |

## Что проверить по стеку (по приоритету)
| # | Проверка | Зачем | Статус |
|---|---|---|---|
| 1 | JS-бандлы `st.avto.ru/autoru/*_1.js` → списки методов `/-/ajax/*`, имена GQL-операций | методы за пределами собранных 479 | **не начато** |
| 2 | `cookiesDomain=.auto.ru` → все поддомены видят `autoru_sid` | поддомен с более слабой проверкой прав | **не начато** |
| 3 | `app-config`: `ecreditCabinetDomain=go.e-credit.one`, `*e-credit.one` во `frame-src` | перенос сессии/IDOR в кредитный контур | **не начато** |
| 4 | Лишние поля ответов: `hashEmail`, `encrypted_user_id`, `social_profiles`, `phones[].added` | утечка чужих ПДн при IDOR | **не начато** |
| 5 | Дублирование `/-/ajax/*` между 5 приложениями | забытая проверка прав → BOLA | **не начато** |
| 6 | `devFeaturesConfig.*` (`raw-requests`, `event-logs-debug-logs`) | включение клиентом → debug-эндпоинты | **не начато** |
| 7 | `api.auto.ru`, `apiauto.ru`, `m.auto.ru` (в CSP есть `m.auto.ru`) | другая авторизация/скоупинг | **не начато**, в трафике 0 |
| 8 | `business.auto.ru` + медиа-контур `cm.expert` | лиды, статистика, роли | **не начато**, в трафике 0 |

## Что НЕ считать находкой (по этой программе)
- `Server: ycalb` / `nginx`, версии React/webpack/core-js, `X-Upstream-Addr` (IPv6), `X-Request-Id` — техинфо.
- Отсутствие `X-Frame-Options` / `X-Content-Type-Options`, CSP с `unsafe-inline`, отсутствие `SameSite`,
  HSTS без `includeSubDomains`, CORS `*` на CDN — «отсутствие защиты» без эксплуатации.
- Sentry-DSN, `map3ApiKey`, `mapsGeosearchApiKey`, `metrikaId` — публичные клиентские идентификаторы.
- `nuc-cdp.digital.gov.ru` (`nginx/1.31.9`), `push.yandex.ru`, `csp.yandex.net` — **вне scope**.

## Влияние на стратегию
- Основной удар — **backend-API `auto.ru/-/ajax/<app>/*`**, не маркетинговые страницы.
  Каждое приложение = свой набор прав → **ось BOLA/IDOR**: один объект, пять приложений.
- **Сессия на `.auto.ru`** — ключевой архитектурный факт: ищем поддомен (`business.auto.ru`,
  `api.auto.ru`, `m.auto.ru`), принимающий ту же cookie с более слабой авторизацией.
- **Кредитный контур отделён** (`go.e-credit.one`), но **фреймится в `auto.ru`** → переход
  «сессия `auto.ru` → действия в `e-credit`» проверять только при появлении трафика (сейчас 0).
- Версии ПО — **только подсказка к PoC**, никогда не содержимое отчёта.