# Tools — Timeweb

## Проверено на рабочей машине (2026-11-30)
| Инструмент | Статус |
|---|---|
| `curl` | OK |
| `python` | OK |
| `git` | OK |
| `subfinder` / `httpx` / `amass` / `assetfinder` / `katana` / `gau` / `waybackurls` / `nuclei` / `ffuf` / `sqlmap` | **MISSING — установить** |

## Установка Go-стека (по желанию)
```powershell
# нужен Go: https://go.dev/dl/
go install -v github.com/projectdiscovery/subfinder/v2/cmd/subfinder@latest
go install -v github.com/projectdiscovery/httpx/cmd/httpx@latest
go install -v github.com/projectdiscovery/katana/cmd/katana@latest
go install -v github.com/projectdiscovery/nuclei/v3/cmd/nuclei@latest
go install -v github.com/ffuf/ffuf/v2@latest
```
> При любом запуске: `-rate-limit 2` (или `-rl 2`). Без этого не запускать.

## Fallback без Go (только curl + python)
### Поддомены через crt.sh
```powershell
curl -s "https://crt.sh/?q=%25.timeweb.com&output=json" --proxy http://127.0.0.1:8080 -o raw_logs/crt_timeweb_com.json
python -c "import json;d=json.load(open('raw_logs/crt_timeweb_com.json'));print('\n'.join(sorted({n.strip() for e in d for n in e['name_value'].splitlines()})))"
```
### Живость пачкой (аккуратно, ≤2 RPS)
```powershell
Get-Content subs.txt | ForEach-Object {
  $r = curl.exe -sS -o NUL -w "%{http_code} %{size_download} %{url_effective}`n" --max-time 10 --proxy http://127.0.0.1:8080 "https://$_"
  $r; Start-Sleep -Milliseconds 600
}
```

## Burp Community
Расширения — см. корневой `../../TOOLS.md` (Turbo Intruder, Logger++, Param Miner,
HTTP Request Smuggler, JWT Editor, Hackvertor).
**Нет Collaborator и встроенного сканера** — внешние callback'и и автоскан недоступны.
Для SSRF использовать только разрешённый `192.168.4.72:8000`.

## Обязательные флаги
- `--proxy http://127.0.0.1:8080` — весь трафик в Burp
- `X-Bug-Bounty: Al_x_Pv` — заголовок идентификации
- `-rate-limit 2` / `-rl 2` / `Start-Sleep` — ограничение скорости
