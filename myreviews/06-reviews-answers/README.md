# 06-reviews-answers — Отзывы, теги, ответы, жалобы

## Эндпоинты
| Метод | Путь | Авторизация | Параметры |
|---|---|---|---|
| GET | `/v1/review/index` | JWT | `ReviewSearch[firm_id,service,username,date_create]`, `sort`, `page`, `per-page` |
| POST | `/v1/review/create` | **публичный** | `firm_id`(query), `Review[message,rating,username]`, `image[]` ×10 |
| POST | `/v1/review/create-negative` | **публичный** | как выше |
| GET | `/v1/firm/tags` | JWT | `id` (UUID) |
| POST | `/v1/review/create-tag` | JWT | `review_id`(int, query), `ReviewTag[content]` |
| POST | `/v1/review/delete-tag` | JWT | `tag_id` (int, плоский JSON) |
| POST | `/v1/review/create-answer` | JWT | `review_id`(int, query), `complain`(0/1), `ReviewAnswer[message]` |
| GET | `/v1/review/generate-answer` | JWT | `review_id`(int, query), `complain` |
| POST | `/v1/review/delete-answer` | JWT | `answer_id` (int, плоский JSON) |

## Векторы
### Чтение (BOLA)
- [ ] `review/index?ReviewSearch[firm_id]=<UUID чужой>` — отдаёт чужие отзывы?
      Если `firm_id` не указан — «отзывы по всем организациям пользователя»;
      проверить, скоупится ли по владельцу.
- [ ] `firm/tags?id=<UUID чужой>` — облако тегов чужой фирмы.
- [ ] `per-page` > 250 / отрицательный / `page=0` — ошибки, утечки объёма.
- [ ] `sort` (`+id`, `-id`, `+date_create`, `-date_create`) — **SQLi-кандидат** (ORDER BY).
- [ ] `ReviewSearch[username]`, `[date_create]` — инъекции, wildcard-поиск (`%`, `_`).

### Действия от имени чужой организации (приоритет!)
- [ ] `create-answer?review_id=<чужой int>&complain=0` — публикация ответа от чужой фирмы.
- [ ] `complain=1` — жалоба на чужой отзыв от чужого имени.
- [ ] `create-tag?review_id=<чужой>` — тег на чужой отзыв.
- [ ] `delete-tag` с чужим `tag_id`; `delete-answer` с чужим `answer_id`.
- [ ] `generate-answer?review_id=<чужой>` — AI по чужому контексту.

### Создание (публичное)
- [ ] `review/create` с `firm_id` **чужой реальной** организации — ⛔ **запрещено**
      без согласования (публикация видна пользователям). Только свои тестовые фирмы.
- [ ] `Review[rating]` вне 1–5, строка, массив; `Review[username]` — XSS-кандидат.
- [ ] `image[]` до 10 файлов → см. `09-file-upload/`.
- [ ] `firm_id` в query vs body; несколько `firm_id`; UUID другой фирмы.

## Доказательство impact
Для «действия от чужой организации» обязательно:
1. запрос от аккаунта #2 с ID объекта #1 → `200`;
2. **второй запрос** от аккаунта #1, показывающий созданный/удалённый объект;
3. желательно — публичный ответ `review/index` / карточка, подтверждающая эффект.

## ⛔ Не считать уязвимостью
- Тексты/ссылки/аватары/фото/метаданные отзывов с публичных площадок.
- Публичный endpoint создания отзыва и форма обратной связи сами по себе.
- `200 OK` без серверного эффекта.
- Изменение счётчика/статуса/технической записи без защищённого последствия.

## Журнал
| Дата | Endpoint | Объект | Аккаунт | Результат | Вердикт |
|---|---|---|---|---|---|
| | | | | | |
