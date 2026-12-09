# SUBDOMAINS — выжимка по `*.myreviews.dev`

> Заполняется в Фазе 1. Сырьё — в `raw/`, отфильтрованное — в `filtered/`.
> In-scope: `myreviews.dev` и любые `*.myreviews.dev`.
> ⛔ Вне scope: сторонние сервисы (selcdn, метрика, carrot quest, dashly, sentry),
> CDN, платёжные шлюзы, площадки отзывов.

## Источники
- crt.sh / CT-логи
- пассивный subfinder
- wayback / Common Crawl

## Известно на Фазе 0 (из документации и описания)
| Хост | Источник | In-scope? | Статус | Заметка |
|---|---|---|---|---|
| `myreviews.dev` | документация API (Base URL) | ✅ да | не проверен | API `/v1` |
| `www.myreviews.dev` | предположение | ✅ да (поддомен) | не проверен | |
| `api.myreviews.dev` | предположение по Base URL | ✅ да (поддомен) | не проверен | проверить, отдаёт ли то же API |
| `myreviews.ru` | описание программы | ✅ да | HTTP 200 (`/api-docs`) | Craftum CMS, nginx 1.18 |
| `www.myreviews.ru` | предположение | ✅ да | не проверен | |

## Таблица (заполнить)
| Поддомен | Источник | In-scope? | HTTP | Server | Заметка |
|---|---|---|---|---|---|
| | | | | | |

## Исключено (вне scope)
| Хост | Причина |
|---|---|
| `274418.selcdn.ru` | сторонний CDN (Selectel), не `myreviews.*` |
| Carrot quest / Dashly / Yandex.Metrika | сторонняя аналитика/чат |
| Sentry-хосты | сторонний баг-трекер |
| Площадки отзывов (Яндекс, 2ГИС, Google, Zoon и т.д.) | не инфраструктура MyReviews |

## Итог пассивного enum *.myreviews.dev / *.myreviews.ru  [09.12.2026]

Источники: CertSpotter API (crt.sh отдавал 502/timeout). Сырьё: raw/certspotter_myreviews_dev.json,
raw/certspotter_ru.json, raw/crtsh_ru.json, raw/crtsh_dev2.json.
Логи: _session/_tmp/ct2.txt, recon2.txt, hostfix.txt, metabase_probe.txt, vhost.txt.

| Хост | DNS | HTTP | Вердикт |
|---|---|---|---|
| myreviews.dev | 94.241.169.241 | 301 -> / | API, основной |
| www.myreviews.dev | 94.241.169.241 | 301 -> / | алиас |
| metabase.myreviews.dev | 83.147.244.207 | :443 и :80 -> TCP timeout (000); как vhost на 94.241.169.241 -> тоже timeout | внешне недостижим (внутр. сеть/фильтр). Скан портов запрещён без письменного согласования -> только зафиксировано |
| feed.myreviews.ru | 94.241.169.241 | 301 -> https://myreviews.ru/ | legacy-алиас, тот же сайт |
| www.feed.myreviews.ru | 94.241.169.241 | timeout | протухший/некорректный |
| comments.myreviews.ru | не резолвится | - | мёртвый (есть только в старом CT) |
| api.myreviews.dev | не резолвится | - | не существует (API живёт на myreviews.dev/v1) |

Вывод: новая достижимая поверхность = 0. Единственный ранее неизвестный хост
metabase.myreviews.dev резолвится в отдельный IP, но снаружи закрыт по TCP (80/443 timeout).
Это либо внутренний BI-инстанс, либо строго фильтрованный. По правилам (раздел 4/8 политики)
сканировать порты/внутренние диапазоны запрещено -> направление остаётся недостижимым без
письменного согласования. feed/comments - старые алиасы myreviews.ru, новых данных не несут.
