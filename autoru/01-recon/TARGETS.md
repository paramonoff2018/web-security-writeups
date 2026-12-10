# TARGETS — стартовый список целей (Авто.ру)

> Из `../scope.txt`. Статус/живость заполнять по факту recon. Не выдумывать хосты.

## Из scope (проверять живость в Фазе 1–2)
| Хост / маска | Что это | In-scope | Приоритет | Статус |
|---|---|---|---|---|
| `auto.ru` | основной сайт | ✅ | high | не проверен |
| `*.auto.ru` | поддомены (уточнить перечень) | ✅ | high | не проверен |
| `apiauto.ru` / `*.apiauto.ru` | API | ✅ | **high** | не проверен |
| `avto.ru` / `*.avto.ru` | алиас | ✅ | high | не проверен |
| `business.auto.ru` | бизнес-кабинет (дилеры) | ✅ | **high** | не проверен |
| `e-credit.one` / `*.e-credit.one` | кредитный контур | ✅ | high | не проверен |
| `ecredit.one` / `*.ecredit.one` | кредитный контур | ✅ | high | не проверен |
| `ecredit.dev` / `*.ecredit.dev` | кредитный контур (dev) | ✅ | medium | не проверен |
| `bankbus.ru` | Банк Авто | ✅ | high | не проверен |
| `api.bankbus.ru` | API Банка Авто | ✅ | **high** | не проверен |
| `api-int.bankbus.ru` | internal API | ✅ | high | не проверен |
| `apiold-int.bankbus.ru` | old internal API | ✅ | high (часто слабее) | не проверен |
| `bde.bankbus.ru` | сервис | ✅ | medium | не проверен |
| `mbb.bankbus.ru` | mobile backend | ✅ | **high** | не проверен |

## Кандидаты поддоменов (проверить по CT/DNS, НЕ выдумки — только как гипотезы)
`api.auto.ru`, `prod.auto.ru`, `back.auto.ru`, `mobile.auto.ru`, `m.auto.ru`, `auth.auto.ru`,
`id.auto.ru`, `passport.auto.ru`, `media.auto.ru`, `cdn.auto.ru`, `dealers.auto.ru`, `b2b.auto.ru`.
> Любой найденный хост, попадающий под `*.auto.ru` / `*.apiauto.ru` и т.п., — in-scope.
> Хост вне масок scope — вне программы.

## Исключено (вне scope)
CDN (Selectel и пр.), аналитика (Метрика/AppMetrica), чат-виджеты, партнёрские площадки,
платёжные шлюзы, Sentry-хосты, любые чистые IP вне доменов scope, `pdd.auto.ru` (carve-out для тренажёра).
