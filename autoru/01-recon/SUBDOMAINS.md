# SUBDOMAINS — выжимка по `*.auto.ru`, `*.apiauto.ru`, `*.avto.ru`, `*.ecredit.*`, `bankbus`

> **Статус: ЗАПОЛНЕНО по фактам.** Источник — два экспорта Logger++ (seller 1115 / buyer 1466 записей),
> `01-recon/filtered/{seller,buyer}/hosts.txt`, плюс упоминания хостов в HTML/CSP/`app-config`.
>
> ⚠️ **Важно:** это **не** результат DNS-разведки и **не** перечисление поддоменов.
> DNS/CT/bruteforce **не запускались** — по `out_of_scope.txt` «Информация об IP-адресах,
> DNS-записях и открытых портах» вне выплат, а сканирование в программе не заявлено.
> Здесь только то, что **реально отдало HTTP-ответ** в наших сессиях, + отдельно гипотезы
> из конфигурации приложения (помечены как гипотезы, не как факт).

## Источники
- `logs/{seller,buyer}/LoggerPlusPlus.json` → `filtered/*/hosts.txt` (поле `Hostname`)
- `filtered/*/headers.txt` (серверные заголовки по хостам)
- inline `app-config` / `app-config-client` (домены в конфиге)
- CSP-политика `frame-src` / `connect-src` (разрешённые домены)

## Факт: хосты, отдавшие ответ (in-scope)
| Поддомен | Запросов S/B | HTTP | Server | Стек / что отдаёт | Заметка |
|---|---|---|---|---|---|
| `auto.ru` (apex) | 533 / 385 | 200/302/307 | `ycalb` | React 19.3.1 SSR + `/‑/ajax/*` API | **главная поверхность**; `cookiesDomain=.auto.ru` |
| `auth.auto.ru` | 19 / 9 | 200/302/307 | `ycalb` | SSO: login/register/confirm/email-change | `appId=af-auth` |
| `avatars.avto.ru` | 401 / 970 | 200 | `nginx` | фото (webp/png/jpeg), `CORS: *` | CDN, `cache-status: HIT` |
| `st.avto.ru` | 116 / 52 | 200 | `nginx` | JS-бандлы, `.webp`, `.wasm` | CDN ассетов |
| `photo.auto.ru` | 29 / 7 | 200 | `ycalb` | фото объявлений | `X-Upstream-Addr` другой |
| `playlist.video.auto.ru` | 4 / 40 | 200 | `nginx` | `application/dash+xml` | видео-манифесты |

## Факт: хосты вне scope (отброшены парсером)
| Хост | Запросов S/B | Причина |
|---|---|---|
| `nuc-cdp.voskhod.ru` | 8 / — | НГЕНIX-хранилище сертификатов, сторонний |
| `nuc-cdp.digital.gov.ru` | 4 / — | гос-сервис, сторонний; `Server: nginx/1.31.9` |

## Упоминаются в конфиге/CSP, но HTTP-ответа в сессиях НЕ было (гипотезы)
> Эти хосты **не подтверждены запросами**. Указаны как навигация для следующего сбора трафика.
> Любое обращение — только если хост попадает под маску `scope.txt`.

| Хост / маска | Откуда известно | In-scope по маске? | Что проверить |
|---|---|---|---|
| `business.auto.ru` | `scope.txt` (явно) | ✅ да | дилерский кабинет: лиды, статистика, роли — **приоритет high** |
| `api.auto.ru` | CSP `*.auto.ru` + типовое | ✅ да | отдельный API-вход? |
| `m.auto.ru` | CSP `m.auto.ru` (явно в списке) | ✅ да | мобильная версия — другая авторизация |
| `mag.auto.ru` | тела ответов (ссылки на журнал) | ✅ да | контент-раздел |
| `s.avto.ru` | CSP `connect-src s.avto.ru` | ✅ да | статика/скрипты, в CSP рядом с `st.avto.ru` |
| `photo.avto.ru` | CSP `img-src photo.avto.ru` | ✅ да | второй фотохост (не `auto.ru`!) |
| `cdn.video.auto.ru` | CSP + `link: rel=preconnect` с `playlist.video` | ✅ да | видео-CDN |
| `apiauto.ru`, `*.apiauto.ru` | `scope.txt` | ✅ да | **0 запросов** — если существует, нужен отдельный сбор |
| `avto.ru`, `*.avto.ru` | `scope.txt` | ✅ да | **0 запросов** к apex `avto.ru` |
| `e-credit.one`, `*.e-credit.one` | CSP `frame-src *.e-credit.one`, `app-config:ecreditCabinetDomain=go.e-credit.one` | ✅ да | кредитный кабинет; **фреймится в `auto.ru`** |
| `ecredit.one`, `ecredit.dev` | `scope.txt` | ✅ да | **0 запросов** |
| `bankbus.ru`, `api.bankbus.ru`, `api-int.bankbus.ru`, `apiold-int.bankbus.ru`, `bde.bankbus.ru`, `mbb.bankbus.ru` | `scope.txt` | ✅ да | **0 запросов** — контур не собран |

## Явно вне scope (встречались в трафике/конфиге — трогать нельзя)
| Хост | Откуда | Почему вне scope |
|---|---|---|
| `push.yandex.ru` | `wss://push.yandex.ru/v2/subscribe/websocket` (21 раз) | внешний push-сервис Яндекса |
| `csp.yandex.net` | `report-uri` в CSP | CSP-коллектор Яндекса |
| `mc.yandex.ru`, `mc.avto.ru`, `yastatic.net`, `avatars.mds.yandex.net` | CSP/тела | аналитика и CDN |
| `trust.yandex.ru`, `card-form.diehard.yandex.net` | `app-config` | платёжная форма |
| `cm.expert` (и `widgets.cm.expert`) | `app-config:cmeDomain`, CSP `frame-src` | виджеты дилеров, сторонний SaaS |
| `autoru-moderation.vertis.yandex-team.ru` | `app-config:moderationFrameHost` | внутренний контур Яндекса |
| `*.vertis.yandex-team.ru`, `forms.yandex-team.ru` | CSP `frame-src` | внутренняя инфраструктура |
| `autoru-public.storage.yandexcloud.net`, `autoru-mag.storage.yandexcloud.net` | CSP/тела | объектное хранилище |
| `t-static.ru`, `*.tbank.ru`, `*.tinkoff.ru`, `*.targetads.io` | CSP | Т-Банк/реклама |
| `sso-forms-prod.t-static.ru` | `<script src>` (fp-pixel) | внешний антифрод-скрипт |
| `adfox.yandex.ru`, `an.yandex.ru`, `yandexadexchange.net`, `doubleverify.com`, `adsafeprotected.com` | CSP | реклама |

## Исключено по правилам программы (даже если in-scope по маске)
| Хост | Причина |
|---|---|
| `pdd.auto.ru` | carve-out: обход логики тренажёра — вне выплат |
| `api-int.bankbus.ru`, `apiold-int.bankbus.ru` | in-scope по маске, но **внутренние** — проверять только если отдают HTTP публично |

## Не делали (и почему)
- ❌ **DNS-разведка / CT-логи / subfinder** — не запускались: DNS-информация вне выплат, автоскан в программе не заявлен.
- ❌ **Перебор поддоменов** — запрещён как brute-force.
- ❌ **Проверка «живости» по списку из `TARGETS.md`** — там были гипотезы; реально подтверждено только 6 хостов.

## Что даёт эта картина
1. **Реальная поверхность узкая:** 6 хостов, из них API — только `auto.ru` и `auth.auto.ru`.
2. **Три контура вообще не собраны:** `business.auto.ru` (дилеры), `e-credit.one` (кредит), `bankbus.ru` (банк).
   Именно там максимальный impact (ПДн, финансы) — и именно их надо ловить следующим прогоном.
3. **`apiauto.ru` — 0 запросов.** Либо не существует для веба, либо нужен мобильный клиент.
4. **`m.auto.ru` и `photo.avto.ru` есть в CSP**, но не в трафике → вероятно, отдаются по другим страницам/устройствам.
