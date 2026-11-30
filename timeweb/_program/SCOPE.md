# Timeweb — SCOPE

## ⚠️ Статус: требует подтверждения
Описание программы на Standoff 365 перечисляет **только out-of-scope** хосты и IP.
Явного списка in-scope хостов в тексте нет. До подтверждения у триажа работаем
**только пассивно** по кандидатам ниже.

## Кандидаты in-scope (из ссылок в описании программы)
| Хост | Источник в описании | Приоритет |
|---|---|---|
| `timeweb.com` / `www.timeweb.com` | сайт, /ru/partners/webmasters/, /ru/community/, /ru/docs/ | high |
| `timeweb.ru` | упоминается в out-of-scope как `vds-*.timeweb.ru`, `console*.timeweb.ru` | high |
| `community.timeweb.com` | CSRF исключён, значит хост в программе | medium |
| `mail.timeweb.com` | сервис почты, регистрация ящиков для теста | medium |
| mobile apps (iOS/Android) | раздел «+ Для Mobile App» | medium |

## Явно вне scope (см. `OUT-OF-SCOPE.md`)
- `vds-*.timeweb.ru`, `sentry.timeweb.*`, `webconsole.timeweb.ru`, `console*.timeweb.ru`, `*.timeweb.ru/ide/`
- IP: `92.53.116.0/24`, `176.57.223.0/24`, `193.164.152.0/24`, `45.149.128.0/24`

## Разрешённый приватный адрес
- `192.168.4.72:8000` — единственный адрес, на который разрешено отправлять
  запросы для проверки Blind SSRF и внутренней достижимости.

## Что нужно уточнить у триажа (письмо bugbounty@timeweb.ru)
1. Полный перечень in-scope доменов/поддоменов (wildcard `*.timeweb.com`? `*.timeweb.ru`?).
2. Входят ли API-хосты (`api.timeweb.com` / `api.timeweb.ru`) и панель управления.
3. Входят ли cloud-сервисы (Timeweb Cloud) и их API.
4. Порядок получения бонусного баланса на тестовые аккаунты.
5. Корректный адрес/эндпоинт для SSRF-проверок (192.168.4.72:8000 — http или https, какой путь).
