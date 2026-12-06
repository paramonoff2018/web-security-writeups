#!/usr/bin/env bash
# upload_baseline.sh — Шаг 7.1: базовая точка для загрузки файлов.
#
# Цель: понять механику загрузки на СВОЁМ профиле, прежде чем пробовать обходы.
#   1. GET /v1/user/profile        -> текущее значение image (baseline)
#   2. POST /v1/user/update        -> photo_upload=<валидный 1x1 PNG>
#   3. GET /v1/user/profile        -> изменилось ли image, какой URL
#   4. GET по полученному URL      -> Content-Type, отдаётся ли как есть
#
# Ничего не ломает: только свой профиль (ACC1), валидный PNG, 1 файл.
# Usage: bash _tools/upload_baseline.sh
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh

H_BB="X-Bug-Bounty: Al_x_Pv"
API="${API_BASE:-https://myreviews.dev/v1}"
JWT="$MR_ACC1_JWT"
OUT="_session/_tmp/upload_baseline.txt"
mkdir -p _session/_tmp
: > "$OUT"
PNG=/tmp/mr_probe.png

# 1x1 прозрачный PNG (валидные magic bytes)
printf 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFAAH/q842iQAAAABJRU5ErkJggg==' | base64 -d > "$PNG" 2>/dev/null

echo "=== UPLOAD BASELINE $(date -Is) ===" | tee -a "$OUT"
echo "API=$API  acc=ACC1  file=$PNG ($(wc -c < "$PNG") bytes, $(file -b "$PNG" 2>/dev/null))" | tee -a "$OUT"

show() { # show <file> <label> — печатает JSON с маскировкой jwt
  python3 - "$1" "$2" <<'PY' | tee -a "$OUT"
import json,sys
f,label=sys.argv[1],sys.argv[2]
try:
    d=json.load(open(f))
except Exception:
    print(f"{label}: (не JSON) {open(f,encoding='utf-8',errors='replace').read()[:200]}"); raise SystemExit
if isinstance(d,dict) and isinstance(d.get('data'),dict) and d['data'].get('jwt'):
    d['data']['jwt']='<JWT:%dch>'%len(d['data']['jwt'])
print(f"{label}: "+json.dumps(d,ensure_ascii=False)[:400])
PY
}

echo | tee -a "$OUT"
echo "### 1. profile BEFORE" | tee -a "$OUT"
code=$(curl -s -m 40 -g -H "Authorization: Bearer $JWT" -H "$H_BB" "$API/user/profile" -o /tmp/ub_p1.json -w '%{http_code}')
echo "http=$code" | tee -a "$OUT"
show /tmp/ub_p1.json "profile_before"
python3 - <<'PY' >> "$OUT" 2>&1
import json
try: d=json.load(open('/tmp/ub_p1.json'))
except Exception: raise SystemExit
dd=d.get('data') or {}
print("image_before =", repr(dd.get('image')))
PY
sleep 2

echo | tee -a "$OUT"
echo "### 2. POST user/update photo_upload=probe.png" | tee -a "$OUT"
code=$(curl -s -m 60 -g -X POST -H "Authorization: Bearer $JWT" -H "$H_BB" \
  -F "ProfileForm[name]=$(python3 -c "import json;print((json.load(open('/tmp/ub_p1.json')).get('data') or {}).get('name') or '')")" \
  -F "ProfileForm[photo_upload]=@$PNG;filename=probe.png;type=image/png" \
  "$API/user/update" -o /tmp/ub_u.json -w '%{http_code}')
echo "http=$code" | tee -a "$OUT"
show /tmp/ub_u.json "update"
sleep 2

echo | tee -a "$OUT"
echo "### 3. profile AFTER" | tee -a "$OUT"
code=$(curl -s -m 40 -g -H "Authorization: Bearer $JWT" -H "$H_BB" "$API/user/profile" -o /tmp/ub_p2.json -w '%{http_code}')
echo "http=$code" | tee -a "$OUT"
python3 - <<'PY' >> "$OUT" 2>&1
import json
try: d=json.load(open('/tmp/ub_p2.json'))
except Exception: raise SystemExit
dd=d.get('data') or {}
print("image_after  =", repr(dd.get('image')))
open('/tmp/ub_img.txt','w').write(dd.get('image') or '')
PY
IMG=$(cat /tmp/ub_img.txt 2>/dev/null)
echo "IMG=$IMG" >> "$OUT"

if [ -n "$IMG" ]; then
  case "$IMG" in
    http*) URL="$IMG" ;;
    /*)    URL="https://myreviews.dev$IMG" ;;
    *)     URL="https://myreviews.dev/$IMG" ;;
  esac
  echo | tee -a "$OUT"
  echo "### 4. GET $URL" | tee -a "$OUT"
  curl -s -m 40 -g -D /tmp/ub_h.txt -o /tmp/ub_body.bin -w 'http=%{http_code} type=%{content_type} size=%{size_download}\n' "$URL" | tee -a "$OUT"
  grep -i -E '^(HTTP/|content-type|content-disposition|server|x-)' /tmp/ub_h.txt | tee -a "$OUT"
  echo "--- первые байты тела (hex) ---" | tee -a "$OUT"
  head -c 32 /tmp/ub_body.bin | xxd | head -3 | tee -a "$OUT"
fi

echo | tee -a "$OUT"
echo "=== END ===" | tee -a "$OUT"
