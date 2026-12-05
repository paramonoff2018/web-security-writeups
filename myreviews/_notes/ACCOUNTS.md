# Test Accounts — MyReviews

## Назначение
Минимум **2 аккаунта** для межаккаунтных проверок (BOLA/IDOR, действия от чужого имени).
Раздел 12 правил разрешает регистрировать собственные тестовые учётные записи.

## Учётные данные (заполнить локально в `.env`, НЕ КОММИТИТЬ)
| # | Email | `profile.id` | UUID организации | Роль | Заметки |
|---|---|---|---|---|---|
| 1 | | | | владелец | выданный/основной аккаунт |
| 2 | | | | владелец | своя регистрация, для проверки доступа |

## Объекты для матрицы IDOR (создать свои)
| Объект | Аккаунт #1 | Аккаунт #2 | Заметка |
|---|---|---|---|
| организация (UUID) | | | `AlxPv Test 1` / `AlxPv Test 2` |
| отзыв (int) | | | создаём на **своей** тестовой фирме |
| тег (int) | | | `review/create-tag` |
| ответ (int) | | | `review/create-answer` |
| площадка (int) | | | `service` 1–24 |

## Переменные `.env` (шаблон — `env-template.md`)
```
MR_ACC1_EMAIL= / MR_ACC1_PASS= / MR_ACC1_JWT= / MR_ACC1_USER_ID= / MR_ACC1_FIRM_UUID=
MR_ACC2_EMAIL= / MR_ACC2_PASS= / MR_ACC2_JWT= / MR_ACC2_USER_ID= / MR_ACC2_FIRM_UUID=
MR_REVIEW_ID= / MR_TAG_ID= / MR_ANSWER_ID= / MR_WIDGET_ID=
BURP_PROXY=http://127.0.0.1:8080
BB_HEADER=X-Bug-Bounty: Al_x_Pv
RATE_LIMIT_RPS=2
SSRF_TARGET=http://192.168.4.72:8000
API_BASE=https://myreviews.dev/v1
```

## Правила использования
- Только свои аккаунты; чужие данные не выгружать и не модифицировать.
- **Не публиковать** отзывы/payload в карточках реальных клиентов — только свои тестовые фирмы.
- Не коммитить реальные email/пароли/JWT в Git (`.env` в `.gitignore`).
- ID тестовых аккаунтов и объектов указывать в отчёте (требование раздела 9).

## Как получить второй аккаунт
```bash
curl -X POST "https://myreviews.dev/v1/user/join-by-email" \
  -H "Content-Type: application/json" \
  -H "X-Bug-Bounty: Al_x_Pv" \
  -d '{"RegistrationForm":{"email":"<email2>","password":"<pass2>","timezone":"Europe/Moscow","language":"ru"}}'
```

## Продление тестового времени (раздел 12)
1. Зарегистрировать собственные тестовые учётные записи.
2. Сообщить email регистрации + ссылку на верифицированный профиль Standoff365
   на `bugbounty@myreviews.ru`.
3. Команда может зачислить дополнительное тестовое время тарифа.
