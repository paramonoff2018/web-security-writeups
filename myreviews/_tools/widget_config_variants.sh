#!/usr/bin/env bash
# widget_config_variants.sh — Шаг 12.2: влияет ли config_id/demo на состав публичного ответа.
#
# Контроль: фирма 96978 имеет widgetConfigs {"1": ...} и 5 отзывов (все hidden=true).
# Вопрос: даёт ли config_id=1 больше данных, чем без него? Меняет ли demo?
#
# Безопасность: только СВОЯ фирма 96978. 4 GET, rate ≤1 rps.
# Usage: bash _tools/widget_config_variants.sh
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
API="${API_BASE:-https://myreviews.dev/v1}"
OUT="_session/_tmp/widget_config_variants.txt"; W=/tmp/mrwcv; rm -rf "$W"; mkdir -p "$W"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }

log "=== WIDGET CONFIG VARIANTS $(date -Is) ==="

probe() { # probe <label> <url>
  local label=$1 url=$2
  local code; code=$(curl -s -m 30 -g -H "$H_BB" "$url" -o "$W/$label.json" -w '%{http_code}')
  local size; size=$(wc -c < "$W/$label.json")
  log ""
  log "### $label  http=$code size=$size"
  log "    $url"
  python3 - "$W/$label.json" >> "$OUT" 2>&1 <<'PY'
import json,sys
try:
    d=json.load(open(sys.argv[1],encoding='utf-8'))
except Exception as e:
    print("    parse_error:",e); raise SystemExit
if isinstance(d,dict):
    print("    top keys:", sorted(d.keys()))
    rv=d.get('reviews')
    if isinstance(rv,list):
        print(f"    reviews: {len(rv)}")
        for r in rv[:5]:
            if isinstance(r,dict):
                print(f"      id={r.get('id')} hidden={r.get('hidden')} spam={r.get('is_spam')} "
                      f"msg={str(r.get('message'))[:40]!r}")
    wc=d.get('widgetConfig')
    print("    widgetConfig:", json.dumps(wc,ensure_ascii=False)[:200] if wc else wc)
elif isinstance(d,list):
    print(f"    list len={len(d)}")
    for r in d[:5]:
        if isinstance(r,dict):
            print(f"      id={r.get('id')} hidden={r.get('hidden')} msg={str(r.get('message'))[:40]!r}")
PY
  sleep 3
}

probe base        "$API/widget/get-reviews/96978"
probe cfg1        "$API/widget/get-reviews/96978?config_id=1"
probe cfg0        "$API/widget/get-reviews/96978?config_id=0"
probe demo        "$API/widget/get-reviews/96978?config_id=1&demo=1"

log ""
log "### get-firm с config_id (своя фирма)"
probe firm_cfg1   "$API/widget/get-firm/96978?config_id=1"
probe firm_demo   "$API/widget/get-firm/96978?config_id=1&demo=1"

log ""; log "=== END $(date -Is) ==="
