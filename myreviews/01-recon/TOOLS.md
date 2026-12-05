# Tools — MyReviews

## Проверено на рабочей машине (Фаза 0)
| Инструмент | Статус | Заметка |
|---|---|---|
| `curl` | OK | основной инструмент |
| `git` | OK | репозиторий `web-security-writeups` |
| Python | **с нюансом** | `python.exe` в `WindowsApps` — заглушка Microsoft Store. Рабочий: `%USERPROFILE%\.local\bin\python3.15.exe` (Python 3.15.2). В Kali — `python3` |
| Burp Suite Community | OK | без Collaborator и автосканера; история не сохраняется |
| `subfinder` / `httpx` / `katana` / `gau` / `nuclei` / `ffuf` | **MISSING** | доустановить в Kali/VM |
| Postman / Insomnia | опционально | для матрицы API |

## Обязательные флаги при любом запуске
- `--proxy http://127.0.0.1:8080` — весь трафик в Burp
- `-H "X-Bug-Bounty: Al_x_Pv"` — идентификация
- `-rate-limit 2` / `-rl 2` / `Start-Sleep -Milliseconds 600` — скорость

## Базовые запросы к API

### Логин → JWT
```bash
curl -X POST "https://myreviews.dev/v1/user/login" \
  -H "Content-Type: application/json" \
  -H "X-Bug-Bounty: Al_x_Pv" \
  --proxy http://127.0.0.1:8080 \
  -d '{"LoginForm":{"email":"<email>","password":"<pass>"}}'
# => { "status": 200, "data": { "jwt": "eyJ..." } }
```

### Свой профиль
```bash
curl "https://myreviews.dev/v1/user/profile" \
  -H "Authorization: Bearer $JWT" \
  -H "X-Bug-Bounty: Al_x_Pv" --proxy http://127.0.0.1:8080
```

### Свои организации
```bash
curl "https://myreviews.dev/v1/firm/list?per-page=20" \
  -H "Authorization: Bearer $JWT" -H "X-Bug-Bounty: Al_x_Pv" --proxy http://127.0.0.1:8080
```

### Свои отзывы (query-скобки кодировать!)
```bash
curl "https://myreviews.dev/v1/review/index?ReviewSearch%5Bfirm_id%5D=<UUID>&page=1&per-page=25" \
  -H "Authorization: Bearer $JWT" -H "X-Bug-Bounty: Al_x_Pv" --proxy http://127.0.0.1:8080
```

### Плоский эндпоинт (без обёртки формы)
```bash
curl -X POST "https://myreviews.dev/v1/review/delete-tag" \
  -H "Authorization: Bearer $JWT" \
  -H "Content-Type: application/json" \
  -H "X-Bug-Bounty: Al_x_Pv" --proxy http://127.0.0.1:8080 \
  -d '{"tag_id":<свой_id>}'
```

## Fallback без Go (curl + python)
### Живость поддоменов (≤2 RPS)
```powershell
Get-Content subs.txt | ForEach-Object {
  curl.exe -sS -o NUL -w "%{http_code} %{size_download} %{url_effective}`n" --max-time 10 --proxy http://127.0.0.1:8080 "https://$_"
  Start-Sleep -Milliseconds 600
}
```
### crt.sh по `myreviews.dev`
```powershell
curl.exe -s "https://crt.sh/?q=%25.myreviews.dev&output=json" --proxy http://127.0.0.1:8080 -o raw/crt_myreviews_dev.json
& "$env:USERPROFILE\.local\bin\python3.15.exe" -c "import json;d=json.load(open('raw/crt_myreviews_dev.json',encoding='utf-8-sig'));print('\n'.join(sorted({n.strip() for e in d for n in e['name_value'].splitlines()})))"
```

## Обработка логов Burp
```powershell
& "$env:USERPROFILE\.local\bin\python3.15.exe" _notes/parse_burp_log.py logs/loggerpp.json --out 01-recon/filtered
```
Подробности — `LOGS.md`.

## Burp Community
Расширения (см. корневой `../../TOOLS.md`): **Autorize** (матрица IDOR), **Logger++**,
**JWT Editor**, Param Miner, Turbo Intruder, Hackvertor, HTTP Request Smuggler.
**Нет Collaborator** → SSRF только на разрешённый `192.168.4.72:8000`, без OOB-доменов.

## Особенности API, которые ломают запросы
- Тело POST **всегда** обёрнуто именем формы (`LoginForm`, `Firm`, `Review`,
  `ReviewTag`, `ReviewAnswer`, `ProfileForm`, `RegistrationForm`, `ForgotPasswordForm`),
  иначе `400 «Ошибка загрузки формы.»`.
- **Плоские** эндпоинты (без обёртки): `firm/add-service`, `firm/delete-service`,
  `review/create-tag` (query), `review/create-answer`, `review/delete-tag`,
  `review/delete-answer`, `review/generate-answer`.
- Query-параметры кодировать: `ReviewSearch%5Bfirm_id%5D=...`.
- В ответах есть `X-Pagination-*` — удобно проверять лимиты и объём данных.
- Файлы — только `multipart/form-data`.
