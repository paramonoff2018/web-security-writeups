# ENDPOINTS — эндпоинты и параметры (MyReviews)

> Основной конспект — `../_program/API.md` (из официальной документации).
> Здесь — то, что найдём сверх документации (JS-бандлы, wayback, живые ответы).
> Только выжимка, без сырых логов.

## Из документации (краткая шпаргалка)
| Метод | Путь | Авторизация | Ключевые параметры |
|---|---|---|---|
| POST | `/v1/user/login` | — | `LoginForm[email]`, `LoginForm[password]` |
| POST | `/v1/user/join-by-email` | — | `RegistrationForm[email,password,timezone,language,screen]` |
| POST | `/v1/user/forgot-password` | — | `ForgotPasswordForm[email]` / `[token,password]` |
| GET | `/v1/user/profile` | JWT | — |
| POST | `/v1/user/update` | JWT | `ProfileForm[name,surname,phone,about,photo_upload]` |
| GET | `/v1/firm/list` | JWT | `per-page` |
| GET | `/v1/firm/view` | публичный | `id` (UUID) |
| POST | `/v1/firm/create` | JWT | `Firm[name,address,type,photo_upload]` |
| POST | `/v1/firm/update` | JWT | `id`(UUID,query), `Firm[...]` |
| GET | `/v1/firm/delete` | JWT | `id` (UUID, query) |
| GET | `/v1/firm/services` | публичный | — |
| POST | `/v1/firm/add-service` | JWT | `id`(UUID,query), `service`, `url` |
| POST | `/v1/firm/delete-service` | JWT | `id`(UUID,query), `service` |
| GET | `/v1/firm/tags` | JWT | `id` (UUID) |
| GET | `/v1/review/index` | JWT | `ReviewSearch[firm_id,service,username,date_create]`, `sort`, `page`, `per-page` |
| POST | `/v1/review/create` | публичный | `firm_id`(query), `Review[message,rating,username]`, `image[]` |
| POST | `/v1/review/create-negative` | публичный | как `review/create` |
| POST | `/v1/review/create-tag` | JWT | `review_id`(int,query), `ReviewTag[content]` |
| POST | `/v1/review/delete-tag` | JWT | `tag_id` (int, плоский JSON) |
| POST | `/v1/review/create-answer` | JWT | `review_id`(int,query), `complain`(0/1), `ReviewAnswer[message]` |
| GET | `/v1/review/generate-answer` | JWT | `review_id`(int,query), `complain` |
| POST | `/v1/review/delete-answer` | JWT | `answer_id` (int, плоский JSON) |

## Найдено сверх документации
| Метод | Путь | Источник | Параметры | Заметка |
|---|---|---|---|---|
| | | | | |

## Кандидаты на проверку (по типам)
| Параметр | Где | Тип | Кандидат на |
|---|---|---|---|
| `id` (UUID) | `firm/update`, `firm/delete`, `add-service`, `delete-service`, `firm/tags` | UUID | **BOLA/IDOR write/delete** |
| `firm_id` | `review/index`, `review/create` | UUID | **BOLA read**, запись в чужую фирму |
| `review_id` | `create-tag`, `create-answer`, `generate-answer` | int | **IDOR**, действие от чужой фирмы |
| `tag_id` / `answer_id` | `delete-tag`, `delete-answer` | int | **IDOR delete** |
| `sort` | `review/index` | `+`/`-` + поле | SQLi (ORDER BY) |
| `ReviewSearch[username]`, `[date_create]` | `review/index` | string | SQLi, wildcard |
| `url` | `firm/add-service` | URL | **SSRF** (только `192.168.4.72:8000`) |
| `photo_upload`, `image[]` | `user/update`, `firm/create`, `review/create` | file | RCE / traversal |
| `profile.id`, `role`, `email`, `telegram_chat_id` | `user/update` | — | mass assignment |

## Идентификаторы объектов
| Объект | Формат ID | Пример из доков | Где встречается |
|---|---|---|---|
| организация | **UUID** | `550e8400-e29b-41d4-a716-446655440000` | `firm/*`, `review/index` |
| организация (при создании) | **int** | `{ "id": 43 }` | ответ `firm/create` ⚠️ смешение типов |
| пользователь | **int** | `"id": 1` | `user/profile` |
| отзыв | **int** | `1` / `1234` | `review/*` |
| тег | **int** | `5` | `delete-tag` |
| ответ | **int** | `1` | `delete-answer` |
| площадка | **int** | 1–24 | `firm/services` |
