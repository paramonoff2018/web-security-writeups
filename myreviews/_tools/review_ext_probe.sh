#!/usr/bin/env bash
# review_ext_probe.sh — Шаг 7.4c: откуда берётся extension для image[] ?
#
# Логика: 7.4 показал, что файлы отзыва ПИШУТСЯ в хранилище (id + extension в review/index).
# Если extension берётся из имени файла клиента, можно получить "php" для валидной картинки
# (контент-проверка пройдена, а расширение — наше). Это заготовка RCE-класса (нужен webroot).
# Если extension = реальный тип (png) — сервер нормализует, обхода нет.
#
# Тест: 1 создание на СВОЕЙ фирме 96978, валидный PNG с filename=x.php, затем чтение.
# Usage: bash _tools/review_ext_probe.sh
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
API="${API_BASE:-https://myreviews.dev/v1}"
JWT="${MR_ACC1_JWT:-}"; F=96978
OUT="_session/_tmp/review_ext_probe.txt"; W=/tmp/mr74c; rm -rf "$W"; mkdir -p "$W"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }
[ -z "$JWT" ] && { echo no jwt >&2; exit 1; }
log "=== REVIEW EXT PROBE $(date -Is) firm=$F ==="

printf 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFAAH/q842iQAAAABJRU5ErkJggg==' | base64 -d > "$W/e.png"
log "payload: валидный PNG $(wc -c < "$W/e.png")b, отправляем как filename=x.php"

TP(){ grep -i '^x-pagination-total-count' "$1" | tr -d '\r' | cut -d' ' -f2; }
curl -s -m 30 -g -D "$W/h0.txt" -H "Authorization: Bearer $JWT" -H "$H_BB" \
  "$API/review/index?page=1&per-page=1&ReviewSearch%5Bfirm_id%5D=$F" -o /dev/null
log "reviews BEFORE=$(TP "$W/h0.txt")"; sleep 2

TS=$(date '+%F %T')
code=$(curl -s -m 60 -g -H "Authorization: Bearer $JWT" -H "$H_BB" \
  -F "Review[message]=Extension derivation test (own firm). $TS" \
  -F "Review[rating]=5" \
  -F "Review[username]=ACC1 Ext Test" \
  -F "image[]=@$W/e.png;filename=x.php;type=image/png" \
  "$API/review/create?firm_id=$F" -o "$W/c.json" -w '%{http_code}')
log "create http=$code body=$(head -c 300 "$W/c.json")"
ID=$(python3 -c "import json;print((json.load(open('$W/c.json')) or {}).get('id') or '')" 2>/dev/null)
log "new review id=$ID"
sleep 3

curl -s -m 30 -g -H "Authorization: Bearer $JWT" -H "$H_BB" \
  "$API/review/index?page=1&per-page=2&ReviewSearch%5Bfirm_id%5D=$F&sort=-id" -o "$W/a.json" -w 'index http=%{http_code}\n' | tee -a "$OUT"
log "reviews AFTER=$(TP "$W/h0.txt")"
python3 - "$W/a.json" <<'PY' | tee -a "$OUT"
import json, sys
d = json.load(open(sys.argv[1], encoding='utf-8', errors='replace'))
items = d if isinstance(d, list) else (d.get('data') or [])
for it in items[:2]:
    if isinstance(it, dict):
        print(f"  review {it.get('id')} username={it.get('username')!r} images={json.dumps(it.get('images'), ensure_ascii=False)}")
PY
log ""
log "Трактовка: extension=php -> имя файла клиента влияет на путь хранения (кандидат RCE, нужен webroot)"
log "            extension=png -> сервер нормализует по реальному типу (обхода нет)"
log "=== END $(date -Is) ==="
