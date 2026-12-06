#!/usr/bin/env bash
# token_liveness.sh — проверка, что JWT ACC1/ACC2 ещё принимаются (read-only).
# 2 GET /user/profile. Нужно, чтобы завтра не тратить запросы на login (риск 429).
# Usage: bash _tools/token_liveness.sh
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
API="${API_BASE:-https://myreviews.dev/v1}"
OUT="_session/_tmp/token_liveness.txt"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }

log "=== TOKEN LIVENESS $(date -Is) ==="
for acc in 1 2; do
  var="MR_ACC${acc}_JWT"; tok="${!var:-}"
  if [ -z "$tok" ]; then log "ACC$acc: нет $var в .env"; continue; fi
  code=$(curl -s -m 25 -g -H "Authorization: Bearer $tok" -H "$H_BB" \
    "$API/user/profile" -o "/tmp/tl_$acc.json" -w '%{http_code}')
  id=$(python3 -c "import json;print((json.load(open('/tmp/tl_$acc.json')).get('data') or {}).get('id') or '')" 2>/dev/null)
  msg=$(python3 -c "import json;print(str(json.load(open('/tmp/tl_$acc.json')).get('message'))[:60])" 2>/dev/null)
  log "ACC$acc: http=$code profile_id=${id:-—} msg=${msg}"
  sleep 2
done

log ""
log "### сколько своих объектов доступно (для контроля в тестах)"
for acc in 1 2; do
  var="MR_ACC${acc}_JWT"; tok="${!var:-}"
  code=$(curl -s -m 25 -g -H "Authorization: Bearer $tok" -H "$H_BB" \
    "$API/firm/index?per-page=50" -o "/tmp/tf_$acc.json" -w '%{http_code}')
  ids=$(python3 -c "
import json
try:
    d=json.load(open('/tmp/tf_$acc.json'))
    items=d if isinstance(d,list) else (d.get('data') or [])
    out=[]
    for it in (items if isinstance(items,list) else []):
        if isinstance(it,dict): out.append(str(it.get('id')))
    print(','.join(out) or '—')
except Exception: print('parse_error')
" 2>/dev/null)
  log "ACC$acc firm/index: http=$code firms=[$ids]"
  sleep 2
done
log ""; log "=== END ==="
