#!/usr/bin/env bash
# review_content_check.sh — Шаг 7.4e: валидируется ли СОДЕРЖИМОЕ image[] или только расширение?
#
# Контекст:
#   7.4c: PNG-контент + x.php  -> 400 (расширение вне allowlist)
#   7.4d: PNG-контент + x.jpg  -> 200 (extension=jpg)
# Не проверено: не-картинка (PHP) + разрешённое расширение x.jpg.
#   I1: PHP-текст + x.jpg              -> 200 = только расширение; 400 = есть content-проверка
#   I2 (если I1=200): HTML+JS + x.gif  -> 200 = можно хранить активный контент под .gif
# Только своя фирма 96978, по одному запросу.
# Usage: bash _tools/review_content_check.sh
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
API="${API_BASE:-https://myreviews.dev/v1}"
JWT="${MR_ACC1_JWT:-}"; F=96978
OUT="_session/_tmp/review_content_check.txt"; W=/tmp/mr74e; rm -rf "$W"; mkdir -p "$W"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }
[ -z "$JWT" ] && { echo no jwt >&2; exit 1; }
log "=== REVIEW CONTENT CHECK $(date -Is) firm=$F ==="

printf '<?php echo "MR74E_PHP"; ?>' > "$W/i1.jpg"
printf '<html><body><script>alert("MR74E_HTML")</script></body></html>' > "$W/i2.gif"
log "I1: $(file -b "$W/i1.jpg") ($(wc -c < "$W/i1.jpg")b) as x.jpg"
log "I2: $(file -b "$W/i2.gif") ($(wc -c < "$W/i2.gif")b) as x.gif"

try() {
  local label=$1 file=$2 fn=$3
  log ""; log "### $label  file=$fn  content=$(file -b "$file")"
  local code
  code=$(curl -s -m 60 -g -H "Authorization: Bearer $JWT" -H "$H_BB" \
    -F "Review[message]=Content check $label (own firm) $(date '+%F %T')" \
    -F "Review[rating]=5" \
    -F "Review[username]=ACC1 Content $label" \
    -F "image[]=@$file;filename=$fn;type=image/jpeg" \
    "$API/review/create?firm_id=$F" -o "$W/c_$label.json" -w '%{http_code}')
  log "create http=$code body=$(head -c 300 "$W/c_$label.json")"
  sleep 4
  local id
  id=$(python3 -c "import json;print((json.load(open('$W/c_$label.json')) or {}).get('id') or '')" 2>/dev/null)
  if [ -n "$id" ]; then
    curl -s -m 30 -g -H "Authorization: Bearer $JWT" -H "$H_BB" \
      "$API/review/index?page=1&per-page=1&ReviewSearch%5Bfirm_id%5D=$F&sort=-id" -o "$W/i_$label.json"
    python3 - "$W/i_$label.json" "$label" <<'PY' | tee -a "$OUT"
import json, sys
d = json.load(open(sys.argv[1], encoding='utf-8', errors='replace'))
items = d if isinstance(d, list) else (d.get('data') or [])
for it in items[:1]:
    if isinstance(it, dict):
        print(f"  [{sys.argv[2]}] review {it.get('id')} images={json.dumps(it.get('images'), ensure_ascii=False)}")
PY
    sleep 2
  fi
}

try I1 "$W/i1.jpg" "x.jpg"
# I2 запускаем только если I1 разрешил содержимое (иначе смысла нет — прикроем шум)
if grep -q 'create http=200' <<< "$(grep 'I1' "$OUT")"; then
  try I2 "$W/i2.gif" "x.gif"
else
  log ""; log "I2 пропущен: I1 вернул не-200 => есть проверка содержимого, серия не нужна."
fi

log ""; log "=== END $(date -Is) ==="
