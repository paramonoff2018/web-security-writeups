#!/usr/bin/env bash
# review_image_path_probe.sh — ВАРИАНТ A, разрешён программой 07.12.2026.
#
# Разрешение (дословно): «не более пяти GET существующего эндпоинта для ваших собственных
# файлов, только анализ ответов, заголовков и редиректов. Не переходите по обнаруженным
# путям или на домены вне опубликованного scope и не загружайте для этой проверки новые файлы.»
#
# Что делает скрипт:
#   - ТОЛЬКО GET к https://myreviews.dev/v1/review/image?id=<свой id>
#   - БЕЗ -L: редиректы НЕ разворачиваются, читаем только сам ответ и заголовки
#   - считает запросы и жёстко обрывается на 5-м (budget guard)
#   - НЕ загружает никаких файлов, НЕ меняет состояние объектов (никаких switch)
#
# Свои файлы (отзывы на своей фирме 96978):
#   515312, 515313 (отзыв 13388018), 515314 (13388127), 515315 (13388128, PHP-текст под .jpg)
#
# Usage: bash _tools/review_image_path_probe.sh
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
API="${API_BASE:-https://myreviews.dev/v1}"
OUT="_session/_tmp/review_image_path_probe.txt"
W=/tmp/mr_varA; rm -rf "$W"; mkdir -p "$W"; : > "$OUT"

log(){ echo "$@" | tee -a "$OUT"; }

BUDGET=5
USED=0

# --- guard: хост в scope ---
case "$API" in
  https://myreviews.dev/v1|https://myreviews.ru/v1|https://api.myreviews.dev/v1) : ;;
  *) log "ABORT: API вне scope -> $API"; exit 1 ;;
esac

log "=== VARIANT A — review/image headers probe $(date -Is) ==="
log "API=$API"
log "Бюджет: $BUDGET GET к review/image · -L выключен · загрузок нет · switch нет"
log ""

# probe <label> <id> <extra_query>
probe() {
  local label=$1 id=$2 extra=${3:-}
  if [ "$USED" -ge "$BUDGET" ]; then
    log "### $label — ПРОПУЩЕНО (бюджет $BUDGET исчерпан)"
    return
  fi
  USED=$((USED+1))
  local url="$API/review/image?id=$id$extra"
  local res
  res=$(curl -s -m 30 -g --max-redirs 0 -H "$H_BB" \
        -D "$W/h_$label.txt" -o "$W/b_$label.bin" \
        -w 'http=%{http_code} redirects=%{num_redirects} redir_url=[%{redirect_url}] type=[%{content_type}] size=%{size_download} ip=%{remote_ip} port=%{remote_port} time=%{time_total}' \
        "$url")
  log "### [$USED/$BUDGET] $label"
  log "    GET $url"
  log "    $res"
  log "    --- все заголовки ответа ---"
  tr -d '\r' < "$W/h_$label.txt" | grep -v '^$' | sed 's/^/    | /' | tee -a "$OUT" >/dev/null
  log "    --- тело (первые 48 байт) ---"
  log "    | $(head -c 48 "$W/b_$label.bin" | cat -v | tr -d '\n')"
  log "    sha256_16=$(sha256sum "$W/b_$label.bin" | cut -c1-16) bytes=$(wc -c < "$W/b_$label.bin")"
  log ""
  sleep 3
}

# --- Шаг 0: состояние своих отзывов (другой эндпоинт, read-only, свои данные) ---
log "### состояние своих отзывов (GET review/index?firm_id=96978) — вне бюджета 5"
curl -s -m 30 -g -H "Authorization: Bearer ${MR_ACC1_JWT:-}" -H "$H_BB" \
  "$API/review/index?firm_id=96978&per-page=50" -o "$W/reviews.json" -w '    http=%{http_code} size=%{size_download}\n' | tee -a "$OUT"
python3 - "$W/reviews.json" >> "$OUT" 2>&1 <<'PY'
import json,sys
try:
    d=json.load(open(sys.argv[1]))
    items=d if isinstance(d,list) else (d.get('data') or [])
    for it in items:
        imgs=it.get('images') or []
        print(f"    review {it.get('id')}: hidden={it.get('hidden')} spam={it.get('is_spam')} "
              f"images={[(i.get('id'),i.get('extension')) for i in imgs]}")
except Exception as e:
    print("    parse_error:", e)
PY
log ""

# --- Шаг 1..5: только отдача своих файлов ---
probe ctl_515314 515314        # реальный PNG, ext=jpg  (контроль)
probe tst_515315 515315        # PHP-текст, ext=jpg    (проверяемый)
probe tst_515315_prev 515315 "&preview=1"
probe ctl_515312 515312        # PNG
probe ctl_515313 515313        # PNG

log "=== ИСПОЛЬЗОВАНО GET к review/image: $USED / $BUDGET ==="
log "=== END $(date -Is) ==="
