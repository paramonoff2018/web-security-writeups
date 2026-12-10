# LOGS — как отдать агенту экспорт Burp / Logger++ (по аккаунтам)

> Этот файл коммитится (в отличие от содержимого `logs/` и `filtered/`).

## 1. Куда класть файл (два канала — по аккаунтам)
```
autoru/logs/seller/loggerpp-seller.json    # аккаунт #1 — продавец
autoru/logs/buyer/loggerpp-buyer.json      # аккаунт #2 — покупатель
```
Доп. прогоны — с суффиксом `-run2`, `-run3`. Подробнее — `../logs/README.md`.

## 2. Как экспортировать из Burp + Logger++
1. Burp → вкладка **Logger++** → фильтр по хостам из `../scope.txt` и по **одному** аккаунту
   (см. «как отделить аккаунты» в `../logs/README.md`).
2. Правый клик по таблице → **Export** → **Export as JSON** (`Ctrl+E`).
3. Сохранить в `autoru/logs/seller/` или `autoru/logs/buyer/`.
4. Сказать агенту «экспорт готов» — он запустит фильтрацию.

> ⚠️ Burp Community **не хранит историю между сессиями**. Закрыли Burp — данных нет.

## 3. Как агент это обрабатывает
```bash
# по аккаунтам раздельно, хосты фильтруются по scope.txt
python3 _notes/parse_autoru_log.py logs/seller --out 01-recon/filtered/seller
python3 _notes/parse_autoru_log.py logs/buyer  --out 01-recon/filtered/buyer
```

### Что появится в `01-recon/filtered/<acc>/`
| Файл | Содержимое |
|---|---|
| `summary.txt` | группировка по (host, status); статика и 4xx/5xx отдельно; отброшенные out-of-scope хосты |
| `api-map.txt` | все вызовы: метод, нормализованный путь, коды, Bearer/Cookie/BB/JWT-in-URL, параметры |
| `endpoints-detail.txt` | построчно: время, host, метод, путь, статус, mime, длина |
| `params.txt` | наблюдаемые значения query-параметров |
| `hosts.txt` | хосты + отброшенные out-of-scope |
| `auth-flags.txt` | записи с Bearer/Cookie/JWT-in-URL (флаги, без значений) |

## 4. Что понимает парсер
- **Logger++**: записи `{"Entry":..., "Request":..., "Response":...}` (потоково, большие файлы ок).
- **Burp-плоский**: JSON-массив/объект с `request`/`response` строками или NDJSON.
- Хосты фильтруются по `scope.txt` (маски `*.auto.ru` и т.п.). Отброшенные — в `hosts.txt`/`summary.txt`.

## 5. Безопасность
- В сыром экспорте — **рабочие cookie/сессии/JWT** и ПДн тестовых аккаунтов. Файл в git не уходит.
- Не вставлять содержимое в чат целиком; при передаче маскировать
  `Cookie: <REDACTED>`, `Authorization: Bearer <REDACTED>`.
- Парсер **не** копирует значения секретных заголовков — только флаги.

## 6. Правило шума
Сырой JSON на тысячи строк **не читается**. Сначала фильтр → `filtered/` → анализ только по выжимке.
