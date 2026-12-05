# Prioritized Targets — Timeweb

> Заполняется по мере разведки. Пока — кандидаты из описания программы.
> **Все хосты требуют подтверждения in-scope.**

## Приоритет 1 — Биллинг и платные услуги
| Цель | Что смотреть | Папка |
|---|---|---|
| `timeweb.com` (личный кабинет) | пополнение, тарифы, апгрейд, промокоды, возвраты, списание средств | `04-billing-business-logic/` |
| `timeweb.com/ru/partners/webmasters/` | партнёрская программа, начисления | `04-billing-business-logic/` |

## Приоритет 2 — Панель управления и хостинг
| Цель | Что смотреть | Папка |
|---|---|---|
| панель управления | IDOR по сайтам/БД/FTP/SSL/доменам, доступ к чужим объектам | `03-access-control-idor/`, `05-hosting-panel/` |
| файловый менеджер | загрузка/чтение файлов (кроме старого fileman/AJAX — вне scope) | `09-file-upload-lfi/` |
| DNS-менеджмент | подмена записей чужой зоны | `05-hosting-panel/` |

## Приоритет 3 — API и cloud
| Цель | Что смотреть | Папка |
|---|---|---|
| API (по документации `timeweb.com/ru/docs/`) | BOLA/BFLA, токены, лимиты, IAM-модель | `06-cloud-api/` |
| cloud-сервисы | выход за tenant-контекст, ограниченные токены | `06-cloud-api/`, `03-access-control-idor/` |

## Приоритет 4 — Auth / сессии
| Цель | Вектор | Папка |
|---|---|---|
| логин/регистрация/восстановление | логика, фиксация сессии, account takeover с impact | `02-auth-session/` |
| OAuth/SSO | redirect_uri, state, утечка токенов | `02-auth-session/` |

## Приоритет 5 — Инъекции и RCE
| Цель | Вектор | Папка |
|---|---|---|
| поиск/фильтры/сортировка/экспорт | SQLi (по политике), NoSQL | `07-injection/sqli/` |
| импорт по URL, вебхуки, проверка домена | SSRF → только `<SSRF_TARGET>` | `07-injection/ssrf/` |
| XML/SOAP/SAML/офисные файлы | XXE | `07-injection/xxe/` |
| узлы API, обработчики | RCE, десериализация, шаблонизаторы | `10-rce/` |

## Приоритет 6 — Прочее
| Цель | Вектор | Папка |
|---|---|---|
| `community.timeweb.com`, `timeweb.com/ru/community/` | Stored XSS с impact (CSRF исключён) | `08-xss-csrf/` |
| `mail.timeweb.com` | серверная логика почты (без спама/DoS) | `11-mail/` |
| мобильные приложения | только серверный/API-impact | `13-mobile/` |

## Вне scope (не трогать)
`vds-*.timeweb.ru`, `sentry.timeweb.*`, `webconsole.timeweb.ru`, `console*.timeweb.ru`,
`*.timeweb.ru/ide/`, IP `92.53.116.0/24`, `176.57.223.0/24`, `193.164.152.0/24`, `45.149.128.0/24`.
