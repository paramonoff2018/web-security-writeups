#!/usr/bin/env bash
# review_image_fetch.sh — Шаг 7.5: как сервер ОТДАЁТ файл отзыва
#   GET /v1/review/image?id=<id>[&preview=1]
# Файл 515315 = PHP-контент, extension=jpg (загружен на свою фирму).
# Смотрим: Content-Type, Content-Disposition, nosniff, X-Content-Type-Options,
#          и первые байты тела (совпадают ли с исходником байт-в-байт).
# Только GET, свои id.
# Usage: bash _tools/review_image_fetch.sh
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
API="${API_BASE:-https://myreviews.dev/v1}"
JWT="${MR_ACC1_JWT:-}"
OUT="_session/_tmp/review_image_fetch.txt"; W=/tmp/mr75; rm -rf "$W"; mkdir -p "$W"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }
log "=== REVIEW IMAGE FETCH $(date -Is) ==="

# исходник для сверки
printf '<?php echo "MR74E_PHP"; ?>' > "$W/orig.bin"
log "orig sha=$(sha256sum "$W/orig.bin" | cut -c1-16) bytes=$(wc -c < "$W/orig.bin")"

fetch() { # fetch <label> <url> <auth|noauth>
  local label=$1 url=$2 auth=${3:-}
  local args=(-s -m 40 -g -H "$H_BB" -D "$W/h_$label.txt" -o "$W/b_$label.bin" -w '%{http_code} %{content_type} %{size_download}')
  [ "$auth" = "auth" ] && args+=(-H "Authorization: Bearer $JWT")
  local r; r=$(curl "${args[@]}" "$url")
  log ""
  log "### $label ($auth)  $url"
  log "   http/type/size = $r"
  tr -d '\r' < "$W/h_$label.txt" | grep -iE '^(content-type|content-disposition|content-length|x-content-type|server|permissions-policy|content-security)' | sed 's/^/   /' | tee -a "$OUT"
  log "   sha=$(sha256sum "$W/b_$label.bin" | cut -c1-16)  first: $(head -c 40 "$W/b_$label.bin" | tr -d '\0' | cat -v)"
  sleep 3
}

fetch img515315_preview "$API/review/image?id=515315&preview=1" noauth
fetch img515315_auth    "$API/review/image?id=515315" auth
fetch img515312_auth    "$API/review/image?id=515312" auth

log ""
log "### сравнение с исходником (байт-в-байт?)"
for f in "$W"/b_*.bin; do
  [ -f "$f" ] || continue
  if cmp -s "$W/orig.bin" "$f"; then log "  $(basename "$f"): ИДЕНТИЧЕН исходнику (PHP-текст отдан как есть)"; else
    log "  $(basename "$f"): отличается ($(wc -c < "$f")b vs $(wc -c < "$W/orig.bin")b)"; fi
done
log ""; log "=== END $(date -Is) ==="
