# LOGS — как отдать агенту экспорт Burp / Logger++

> Этот файл коммитится (в отличие от содержимого `logs/` и `filtered/`).
> Инструкция должна быть доступна и на Windows, и после клонирования в Kali/VM.

## 1. Куда класть файл
```
myreviews/logs/loggerpp.json
```
Дополнительные прогоны — с суффиксом: `loggerpp-run2.json`, `loggerpp-api.json`.
Папка `logs/` в `.gitignore` — сырой трафик в репозиторий не попадает.

## 2. Как экспортировать из Burp + Logger++
1. Burp → вкладка **Logger++** → фильтр по хосту `myreviews.dev` (и `myreviews.ru`,
   если нужен кабинет), плюс нужное окно времени.
2. Правый клик по таблице → **Export** → **Export as JSON** (или `Ctrl+E`).
3. Сохранить как `myreviews/logs/loggerpp.json`.
4. Сказать агенту «экспорт готов» — он запустит фильтрацию.

> ⚠️ Burp Community **не хранит историю между сессиями**. Закрыли Burp — данных нет.

## 3. Как агент это обрабатывает
```powershell
# Windows: python из WindowsApps — заглушка, использовать локальный
& "$env:USERPROFILE\.local\bin\python3.15.exe" _notes/parse_burp_log.py logs/loggerpp.json --out 01-recon/filtered
```
```bash
# Kali / Linux
python3 _notes/parse_burp_log.py logs/loggerpp.json --out 01-recon/filtered
```

### Что получится в `01-recon/filtered/`
| Файл | Содержимое |
|---|---|
| `summary.txt` | группировка по (host, status); статика и 4xx/5xx вынесены отдельно |
| `api-map.txt` | все `/v1/...` вызовы: метод, нормализованный путь, коды, был ли `Bearer`, параметры |
| `auth-flags.txt` | записи с `Bearer` / `Cookie` / JWT в URL — проверка утечек токена |

## 4. Что парсер понимает
- JSON-массив записей Logger++;
- объект с массивом внутри (`data`, `items`, `requests`, `entries`, `records`, `results`);
- построчный JSON (NDJSON);
- BOM в начале файла (`utf-8-sig`) — обрабатывается.

Поля, если есть: `request`, `response`, `host`, `url`, `method`, `status`, `mime_type`,
`extension`, `content_length`. Если полей нет — метод, путь, `Host`, наличие
`Authorization`/`Cookie` и JWT-в-URL вытягиваются из сырых `request`.

## 5. Безопасность
- В сыром экспорте будут **рабочие JWT и cookie**. Файл в git не уходит, но
  не вставлять его содержимое в чат целиком.
- При передаче наружу маскировать: `Authorization: Bearer <REDACTED>`.
- Парсер **не** копирует заголовки в выжимки — только флаги `Bearer`/`Cookie`.

## 6. Правило шума
Сырой JSON на тысячи строк **не читается**. Сначала фильтр → `filtered/` → анализ
только по выжимке.
