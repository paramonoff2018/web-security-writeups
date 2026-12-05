# 07-injection — Инъекции

Раздел 6 правил: SQLi, SSRF, XXE и прочие известные классы **не входят в scope
автоматически**. Нужно подтверждённое последствие из раздела 3.

- `sqli/` — SQL-инъекции (`sort`, `ReviewSearch[*]`, `id`, `per_page`)
- `ssrf/` — серверные запросы (парсинг площадок, `add-service.url`)
- `xxe/` — XML-векторы (документацией не заявлены — только если найдётся импорт)

## Где искать в этом продукте
| Точка | Параметр | Тип |
|---|---|---|
| `GET /v1/review/index` | `sort` (`+id`, `-date_create`) | ORDER BY |
| `GET /v1/review/index` | `ReviewSearch[username]`, `[date_create]` | фильтры/LIKE |
| `GET /v1/review/index` | `page`, `per-page` | LIMIT/OFFSET |
| `POST /v1/firm/add-service` | `service` (int) | числовой параметр |
| `POST /v1/review/create-tag` | `review_id` (int) | числовой параметр |
| `POST /v1/firm/add-service` | `url` | **SSRF** |

## Правила
- Минимум запросов, ≤2 RPS, никаких массовых серий (`sqlmap` без нужды).
- Стоп сразу после подтверждения.
- Результат без чужого impact (например, только `SLEEP`) — **не отчёт**.
