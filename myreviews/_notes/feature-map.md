# Feature Map — MyReviews

> Карта функционала: где данные, где права, где логика.
> Заполняется по экспорту из Burp (`01-recon/LOGS.md`) и живому проходу по кабинету.
> Сейчас — скелет по официальной документации API.

## Продукты (по документации и описанию программы)
| Функция | Эндпоинт / URL | Что интересно | Папка |
|---|---|---|---|
| Регистрация/вход | `/v1/user/login`, `/v1/user/join-by-email` | mass assignment, выдача JWT | `02-auth-session/` |
| Восстановление пароля | `/v1/user/forgot-password` | токен = авторизационные данные | `02-auth-session/` |
| Профиль | `/v1/user/profile`, `/v1/user/update` | `telegram_chat_id`, `photo_upload` | `02-auth-session/`, `09-file-upload/` |
| Организации | `/v1/firm/*` | владение, UUID↔int, delete через GET | `05-firms-services/` |
| Площадки отзывов | `/v1/firm/add-service` | `url` → SSRF | `07-injection/ssrf/` |
| Отзывы | `/v1/review/index`, `/v1/review/create` | BOLA по `firm_id`, загрузка файлов | `06-reviews-answers/`, `09-` |
| Теги | `/v1/firm/tags`, `/v1/review/create-tag`, `delete-tag` | IDOR по int | `06-reviews-answers/` |
| Ответы/жалобы | `/v1/review/create-answer`, `delete-answer` | действие от чужой фирмы | `06-reviews-answers/` |
| AI-генератор | `/v1/review/generate-answer` | чужой контекст, prompt injection | `13-ai-features/` |
| Виджеты / QR | `/v1/widget/*` | публично; искать утечки кабинетных данных | `11-widgets-public/` |
| Кабинет (React SPA) | `myreviews.ru` | эндпоинты сверх документации в бандлах | `01-recon/` |

## Денежные потоки — ⛔ ВНЕ SCOPE
Обход оплаты, тарифы, квоты парсинга и автоответов, демо/триал — не проверять ради отчёта.
(Отличие от Timeweb/PT AF Cloud: там это был приоритет №1.)

## Объекты с идентификаторами (кандидаты на IDOR)
| Объект | Формат | Пример из доков | Где |
|---|---|---|---|
| организация | **UUID** | `550e8400-e29b-41d4-a716-446655440000` | `firm/*` |
| организация (create) | **int** ⚠️ | `{"id": 43}` | ответ `firm/create` |
| пользователь | int | `1` | `user/profile` |
| отзыв | int | `1234` | `review/*` |
| тег | int | `5` | `delete-tag` |
| ответ | int | `1` | `delete-answer` |
| площадка | int | 1–24 | `firm/services` |

## Точки ввода (кандидаты на инъекции/загрузку)
- `sort` в `review/index` (`+id`, `-date_create`) → ORDER BY.
- `ReviewSearch[username]`, `[date_create]` → LIKE/сравнение.
- `add-service.url` → SSRF / парсер.
- `image[]` (до 10), `photo_upload` → загрузка.
- Текстовые поля (`Review[message]`, `ReviewAnswer[message]`, `ReviewTag[content]`,
  `Firm[name]`, `ProfileForm[about]`) → stored XSS с impact.

## Реальные объекты (заполнить после Шага 3)
| Объект | Аккаунт #1 | Аккаунт #2 |
|---|---|---|
| `profile.id` | | |
| UUID организации | | |
| `review_id` | | |
| `tag_id` | | |
| `answer_id` | | |

## Заметки
<заполнять по ходу>
