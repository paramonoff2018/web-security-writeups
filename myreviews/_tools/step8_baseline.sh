#!/usr/bin/env bash
# step8_baseline.sh — Шаг 8, фаза B: БАЗОВЫЙ СРЕЗ (только GET, ничего не меняем)
#
# Цель: понять, как API отдаёт логотип фирмы ДО каких-либо изменений.
#   - firm/list: свои фирмы ACC1 (96978, 96981)
#   - firm/view?id=<UUID своей фирмы>: форма поля логотипа
#     data:image/... = файл в БД (как user/update)
#     https://... / /upload/... = файловая запись (кандидат RCE/XSS)
#
# Только https://myreviews.dev/v1 (in scope), только свои объекты, только GET.
# Usage: bash _tools/step8_baseline.sh
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
API="${API_BASE:-https://myreviews.dev/v1}"
JWT="${MR_ACC1_JWT:-}"
OUT="_session/_tmp/step8_baseline.txt"; W=/tmp/mr8b; mkdir -p "$W"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }
[ -z "$JWT" ] && { echo "no jwt" >&2; exit 1; }
log "=== STEP8 BASELINE $(date -Is) ==="

log ""
log "--- 1. GET firm/list ---"
code=$(curl -s -m 40 -H "Authorization: Bearer $JWT" -H "$H_BB" \
  "$API/firm/list?page=1&per-page=20" -o "$W/list.json" -D "$W/list.h" -w '%{http_code}')
log "http=$code bytes=$(wc -c < "$W/list.json")"
python3 - "$W/list.json" <<'PY' 2>&1 | tee -a "$OUT"
import json, sys
d = json.load(open(sys.argv[1], encoding='utf-8', errors='replace'))
items = d if isinstance(d, list) else (d.get('data') or [])
print(f"firms={len(items)}")
for it in items:
    if not isinstance(it, dict): continue
    img = it.get('image') or it.get('photo') or it.get('logo')
    keys = sorted(it.keys())
    print(f"  id={it.get('id')} uuid={str(it.get('uuid'))[:8]}… name={it.get('name')!r}")
    print(f"    keys={keys}")
    print(f"    image={json.dumps(img, ensure_ascii=False)[:220]}")
PY

sleep 3
log ""
log "--- 2. GET firm/view по своим фирмам (int id и uuid) ---"
python3 - "$W/list.json" <<'PY' > "$W/ids.txt" 2>/dev/null
import json, sys
d = json.load(open(sys.argv[1], encoding='utf-8', errors='replace'))
items = d if isinstance(d, list) else (d.get('data') or [])
for it in items:
    if isinstance(it, dict):
        print(it.get('id'), it.get('uuid') or it.get('guid') or '')
PY
cat "$W/ids.txt" | tee -a "$OUT"
while read -r iid uuid; do
  for q in "$iid" "${uuid:-}"; do
    [ -z "$q" ] && continue
    code=$(curl -s -m 30 -H "Authorization: Bearer $JWT" -H "$H_BB" \
      "$API/firm/view?id=$q" -o "$W/view_$q.json" -w '%{http_code}')
    log "  firm/view?id=$q -> http=$code"
    python3 - "$W/view_$q.json" "$q" <<'PY' 2>&1 | tee -a "$OUT"
import json, sys
try:
    d = json.load(open(sys.argv[1], encoding='utf-8', errors='replace'))
except Exception as e:
    print('   parse fail', e); raise SystemExit
it = d if isinstance(d, dict) and 'id' in d else (d.get('data') or {})
if not isinstance(it, dict):
    print('   data=', json.dumps(d, ensure_ascii=False)[:200]); raise SystemExit
print(f"   id={it.get('id')} keys={sorted(it.keys())}")
for k in list(it.keys()):
    if any(w in k.lower() for w in ('image','photo','logo','file','upload')):
        print(f"   >> {k} = {json.dumps(it[k], ensure_ascii=False)[:300]}")
PY
    sleep 2
  done
done < "$W/ids.txt"

log ""
log "=== END $(date -Is) ==="