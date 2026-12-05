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
