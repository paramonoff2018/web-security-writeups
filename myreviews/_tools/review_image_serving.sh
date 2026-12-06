#!/usr/bin/env bash
# review_image_serving.sh — Шаг 7.5 (матрица отдачи файла)
#
# Контроль: 515314 — реальный PNG-контент, extension=jpg (отзыв 13388127)
# Тест:     515315 — PHP-контент,     extension=jpg (отзыв 13388128)
# Сначала публикуем СВОИ отзывы (снять hidden/spam), затем GET /v1/review/image,
# затем откат (вернуть hidden/spam).
#
# Смысл: отдаёт ли сервер не-картинку как файл; Content-Type/Disposition/nosniff;
# и совпадают ли байты с исходником (PHP-текст байт-в-байт => прямой stored XSS/заготовка RCE).
# Usage: bash _tools/review_image_serving.sh
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
API="${API_BASE:-https://myreviews.dev/v1}"
JWT="${MR_ACC1_JWT:-}"
OUT="_session/_tmp/review_image_serving.txt"; W=/tmp/mr75b; rm -rf "$W"; mkdir -p "$W"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }
[ -z "$JWT" ] && { echo no jwt >&2; exit 1; }
log "=== REVIEW IMAGE SERVING $(date -Is) ==="
printf '<?php echo "MR74E_PHP"; ?>' > "$W/orig_php.bin"

sw() { curl -s -m 30 -g -H "Authorization: Bearer $JWT" -H "$H_BB" "$API/review/$1" -o /dev/null -w '%{http_code}'; sleep 2; }

log ""; log "### публикуем свои отзывы"
log "13388128 spam-switch -> $(sw "spam-switch?id=13388128")  hidden-switch -> $(sw "hidden-switch?id=13388128")"
log "13388127 spam-switch -> $(sw "spam-switch?id=13388127")  hidden-switch -> $(sw "hidden-switch?id=13388127")"

fetch() { # fetch <label> <id> <preview>
  local label=$1 id=$2 prev=$3
  local url="$API/review/image?id=$id"; [ "$prev" = "1" ] && url="$url&preview=1"
  local r; r=$(curl -s -m 40 -g -H "$H_BB" -D "$W/h_$label.txt" -o "$W/b_$label.bin" -w '%{http_code} | %{content_type} | %{size_download}' "$url")
  log ""
  log "### $label  GET review/image?id=$id$([ "$prev" = 1 ] && echo '&preview=1')"
  log "   $r"
  tr -d '\r' < "$W/h_$label.txt" | grep -iE '^(content-type|content-disposition|x-content-type|content-length|content-security|permissions-policy)' | sed 's/^/   /' | tee -a "$OUT"
  log "   sha=$(sha256sum "$W/b_$label.bin" | cut -c1-16) first=$(head -c 32 "$W/b_$label.bin" | cat -v | tr -d '\n')"
  sleep 3
}

fetch ctl_515314_prev 515314 1
fetch ctl_515314_orig 515314 0
fetch tst_515315_prev 515315 1
fetch tst_515315_orig 515315 0

log ""; log "### байт-в-байт с исходным PHP-текстом?"
for f in "$W"/b_tst_*.bin; do
  [ -f "$f" ] || continue
  if cmp -s "$W/orig_php.bin" "$f"; then log "  $(basename "$f"): ИДЕНТИЧЕН (не-картинка отдана как есть)"
  else log "  $(basename "$f"): отличается ($(wc -c < "$f")b)"; fi
done

log ""; log "### откат"
log "13388127 hidden -> $(sw "hidden-switch?id=13388127")  spam -> $(sw "spam-switch?id=13388127")"
log "13388128 hidden -> $(sw "hidden-switch?id=13388128")  spam -> $(sw "spam-switch?id=13388128")"
log ""; log "=== END $(date -Is) ==="
