# Env-шаблон (Timeweb)

> Скопировать значения в локальный `.env` в корне `timeweb/` — он в `.gitignore`.
> **Реальные креды/токены в этот файл не писать.**

## Переменные
| Переменная | Назначение |
|---|---|
| `TW_ACC1_LOGIN` / `TW_ACC1_PASS` | тестовый аккаунт №1 |
| `TW_ACC1_COOKIE` | сессионная кука аккаунта №1 (для curl/Repeater) |
| `TW_ACC1_ID` | ID аккаунта №1 (для IDOR-проверок) |
| `TW_ACC2_LOGIN` / `TW_ACC2_PASS` | тестовый аккаунт №2 |
| `TW_ACC2_COOKIE` | сессионная кука аккаунта №2 |
| `TW_ACC2_ID` | ID аккаунта №2 |
| `TW_API_TOKEN_ACC1` / `TW_API_TOKEN_ACC2` | токены API |
| `BURP_PROXY` | `http://127.0.0.1:8080` |
| `BB_HEADER` | `X-Bug-Bounty: Al_x_Pv` |
| `RATE_LIMIT_RPS` | `2` |
| `SSRF_TARGET` | `http://192.168.4.72:8000` (единственный разрешённый) |

## Пример локального `.env`
```
TW_ACC1_LOGIN=<login1>
TW_ACC1_PASS=<pass1>
TW_ACC1_COOKIE=<cookie1>
TW_ACC2_LOGIN=<login2>
TW_ACC2_PASS=<pass2>
TW_ACC2_COOKIE=<cookie2>
BURP_PROXY=http://127.0.0.1:8080
BB_HEADER=X-Bug-Bounty: Al_x_Pv
RATE_LIMIT_RPS=2
SSRF_TARGET=http://192.168.4.72:8000
```

## Правила
- `.env` не коммитить (проверено в `.gitignore`).
- В отчётах указывать **ID** аккаунтов, но не пароли/куки.
- Куки протухают — обновлять перед каждой сессией.
