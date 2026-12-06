#!/usr/bin/env bash
# review_upload_baseline.sh — Шаг 7.4: механика загрузки image[] в POST /review/create
#
# Отличие от 7.1: user/update инлайнит файл в БД как data-URI (файловой записи нет).
# Здесь другой эндпоинт — публичный, до 10 файлов, вероятно ИНОЕ хранилище (CDN/диск).
# Вопросы:
#   1. Что возвращает create (id отзыва? URL картинок?)
#   2. Как review/index отдаёт картинку: data-URI или URL вида /uploads/…, CDN?
#   3. Если URL — какой Content-Type/Disposition/nosniff при прямой отдаче (→ 7.5).
#
# GUARD: создаём ТОЛЬКО на своей фирме 96978 (проверка через firm/index).
# 1 отзыв, 2 валидных PNG. Только свой объект.
# Usage: bash _tools/review_upload_baseline.sh
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh

H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
API="${API_BASE:-https://myreviews.dev/v1}"
JWT="${MR_ACC1_JWT:-}"
F=96978
OUT="_session/_tmp/review_upload_baseline.txt"; W=/tmp/mr74; rm -rf "$W"; mkdir -p "$W"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }
[ -z "$JWT" ] && { echo "no JWT" >&2; exit 1; }

# payload: два разных валидных PNG (1x1 красный и синий), чтобы отличить по sha
b64r='iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFAAH/q842iQAAAABJRU5ErkJggg=='
printf "$b64r" | base64 -d > "$W/r1.png" 2>/dev/null
cp "$W/r1.png" "$W/r2.png"
printf 'MR74MARK' >> "$W/r2.png"   # добавляем хвост-метку (PNG остаётся валидным по magic)
log "payload: r1.png $(wc -c < "$W/r1.png")b sha=$(sha256sum "$W/r1.png"|cut -c1-12) $(file -b "$W/r1.png")"
log "payload: r2.png $(wc -c < "$W/r2.png")b sha=$(sha256sum "$W/r2.png"|cut -c1-12) $(file -b "$W/r2.png")"

log ""
log "=== REVIEW UPLOAD BASELINE $(date -Is)  firm=$F ==="

# ---------- 0. GUARD: фирма своя ----------
curl -s -m 30 -g -H "Authorization: Bearer $JWT" -H "$H_BB" "$API/firm/index" -o "$W/firms.json" -w 'firm/index http=%{http_code} bytes=%{size_download}\n' | tee -a "$OUT"
if ! grep -q "\"id\":$F[^0-9]" "$W/firms.json"; then
  log "!!! STOP: firm $F не в firm/index под ACC1 — загрузка отменена"; exit 2
fi
log "GUARD ok: $F — своя организация"
sleep 2

# ---------- 1. baseline: сколько отзывов ДО ----------
TP() { grep -i '^x-pagination-total-count' "$1" | tr -d '\r' | cut -d' ' -f2; }
curl -s -m 30 -g -D "$W/h0.txt" -H "Authorization: Bearer $JWT" -H "$H_BB" \
  "$API/review/index?page=1&per-page=5&ReviewSearch%5Bfirm_id%5D=$F" -o "$W/before.json" -w '' 
log "reviews BEFORE = $(TP "$W/h0.txt")"
sleep 2

# ---------- 2. create с image[] ----------
TS=$(date '+%F %T')
code=$(curl -s -m 60 -g -D "$W/h1.txt" -H "Authorization: Bearer $JWT" -H "$H_BB" \
  -F "Review[message]=Upload baseline test (own firm). $TS" \
  -F "Review[rating]=5" \
  -F "Review[username]=ACC1 Upload Test" \
  -F "image[]=@$W/r1.png;filename=base1.png;type=image/png" \
  -F "image[]=@$W/r2.png;filename=base2.png;type=image/png" \
  "$API/review/create?firm_id=$F" -o "$W/create.json" -w '%{http_code}')
log ""; log "POST review/create?firm_id=$F  http=$code"
sed -n '1,20p' "$W/create.json" | tee -a "$OUT" >/dev/null
log "body: $(head -c 500 "$W/create.json")"
grep -iE '^(location|content-type|set-cookie)' "$W/h1.txt" | tr -d '\r' | tee -a "$OUT"
sleep 3

# ---------- 3. как отдаётся отзыв с картинками ----------
curl -s -m 30 -g -D "$W/h2.txt" -H "Authorization: Bearer $JWT" -H "$H_BB" \
  "$API/review/index?page=1&per-page=3&ReviewSearch%5Bfirm_id%5D=$F&sort=-id" -o "$W/after.json" -w 'review/index http=%{http_code} bytes=%{size_download}\n' | tee -a "$OUT"
log "reviews AFTER = $(TP "$W/h2.txt")"

log ""
log "### как хранится картинка в review/index (data-URI vs URL)"
python3 - "$W/after.json" <<'PY' | tee -a "$OUT"
import json, sys, re
raw = open(sys.argv[1], encoding='utf-8', errors='replace').read()
try: d = json.loads(raw)
except Exception:
    print("not JSON:", raw[:200]); raise SystemExit
items = d.get('data') or []
if isinstance(items, dict): items = items.get('items') or list(items.values())
if not isinstance(items, list): print('data type', type(items)); raise SystemExit
print(f"items: {len(items)}")
for it in items[:3]:
    if not isinstance(it, dict): continue
    print(f"  id={it.get('id')} username={it.get('username')!r} rating={it.get('rating')}")
    for k, v in it.items():
        if isinstance(v, (list,)) and v and isinstance(v[0], (dict, str)):
            print(f"    .{k} = {str(v)[:220]}")
        elif isinstance(v, str) and (v.startswith('data:') or re.search(r'\.(png|jpe?g|gif|webp|svg)$', v) or '/uploads/' in v):
            print(f"    .{k} = {v[:120]}")
PY

# сохраняем найденные URL картинок для шага 7.5
python3 - "$W/after.json" "$W/urls.txt" <<'PY'
import json, sys, re
d = json.load(open(sys.argv[1], encoding='utf-8', errors='replace'))
raw = json.dumps(d, ensure_ascii=False)
urls = set(re.findall(r'https?://[^"\'\\ ]+\.(?:png|jpe?g|gif|webp|svg)', raw))
urls |= set(re.findall(r'/[^"\'\\ ]*uploads[^"\'\\ ]+', raw))
open(sys.argv[2], 'w').write('\n'.join(sorted(urls)))
print(f"urls found: {len(urls)}")
PY
cat "$W/urls.txt" 2>/dev/null | head -10 | sed 's/^/  URL: /' | tee -a "$OUT"

log ""; log "=== END $(date -Is) ==="
