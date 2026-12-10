# filtered/ — выжимки после парсинга логов

> Содержимое этой папки (кроме этого README) в git **не попадает** — там рабочие данные.

Сюда `_notes/parse_burp_log.py` / `_notes/parse_loggerpp.py` кладут результат фильтрации
экспортов Burp/Logger++ (по каждому аккаунту отдельно):

| Файл | Содержимое |
|---|---|
| `summary.txt` | группировка по (host, status); статика и 4xx/5xx вынесены отдельно |
| `api-map.txt` | все API-вызовы: метод, нормализованный путь, коды, был ли Bearer, параметры |
| `endpoints-detail.txt` | построчный список с временем/статусом/длиной |
| `params.txt` | наблюдаемые значения query-параметров |
| `hosts.txt` | хосты и не-API пути |
| `auth-flags.txt` | записи с Bearer/Cookie/JWT-in-URL (проверка утечек токена) |

Разделять по аккаунтам: `01-recon/filtered/seller/…` и `01-recon/filtered/buyer/…`.
