# Env-шаблон (MyReviews)

> Скопировать значения в локальный `.env` в корне `myreviews/` — он в `.gitignore`.
> **Реальные креды/токены в этот файл не писать.** Пользователь заполняет `.env` сам.

## Переменные
| Переменная | Назначение |
|---|---|
| `MR_ACC1_EMAIL` / `MR_ACC1_PASS` | тестовый аккаунт №1 (выдан программой) |
| `MR_ACC1_JWT` | JWT аккаунта №1 (из `POST /v1/user/login` → `data.jwt`) |
| `MR_ACC1_USER_ID` | `data.id` из `GET /v1/user/profile` |
| `MR_ACC1_FIRM_UUID` | UUID организации на аккаунте №1 |
| `MR_ACC2_*` | то же для второго своего аккаунта (нужен для BOLA/IDOR) |
| `MR_REVIEW_ID` / `MR_TAG_ID` / `MR_ANSWER_ID` | int-идентификаторы своих объектов |
| `BURP_PROXY` | `http://127.0.0.1:8080` |
| `BB_HEADER` | `X-Bug-Bounty: Al_x_Pv` |
| `RATE_LIMIT_RPS` | `2` |
| `SSRF_TARGET` | `http://192.168.4.72:8000` (единственный разрешённый адрес) |
| `API_BASE` | `https://myreviews.dev/v1` |

## Как получить JWT
```bash
curl -X POST "https://myreviews.dev/v1/user/login" \
  -H "Content-Type: application/json" \
  -H "X-Bug-Bounty: Al_x_Pv" \
  -d '{"LoginForm":{"email":"<email>","password":"<pass>"}}'
# => { "status": 200, "data": { "jwt": "eyJ..." } }
```

## Правила
- `.env` не коммитить (в `.gitignore`).
- В отчётах указывать **ID** аккаунтов и объектов, но не пароли/JWT.
- JWT живёт ~7 дней вместе с аккаунтом — обновлять перед каждой сессией.
- JWT в URL не передавать (документация прямо это запрещает и это утечка в логи).
