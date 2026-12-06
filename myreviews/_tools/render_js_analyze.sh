#!/usr/bin/env bash
# render_js_analyze.sh — Шаг 7.3b: статический анализ SPA-бандла публичной карточки
#
# Вопрос: как публичная карточка вставляет поле `image` (data-URI)?
#   везде <img src> / background-image -> SVG-скрипт инертен (XSS нет)
#   через innerHTML/dangerouslySetInnerHTML/<object> -> потенциальный XSS
#
# Только GET публичной статики, без авторизации.
# Usage: bash _tools/render_js_analyze.sh
set -u
cd "$(dirname "$0")/.." || exit 1
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
OUT="_session/_tmp/render_js.txt"; W=/tmp/mr73js; rm -rf "$W"; mkdir -p "$W"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }

log "=== JS ANALYZE $(date -Is) ==="
# 1. shell страницы -> список скриптов
curl -s -m 40 -g -H "$H_BB" "https://myreviews.dev/firm/96981" -o "$W/shell.html" -w 'shell http=%{http_code} size=%{size_download}\n' | tee -a "$OUT"
grep -o 'src="[^"]*\.js[^"]*"' "$W/shell.html" | sed 's/src="//;s/"$//' | sort -u | tee -a "$OUT"

# 2. скачать найденные бандлы
i=0
for u in $(grep -o 'src="[^"]*\.js[^"]*"' "$W/shell.html" | sed 's/src="//;s/"$//' | sort -u); do
  i=$((i+1)); f="$W/js_$i.js"
  case "$u" in
    http*) url="$u" ;;
    /*)    url="https://myreviews.dev$u" ;;
    *)     url="https://myreviews.dev/$u" ;;
  esac
  curl -s -m 90 -g -H "$H_BB" "$url" -o "$f" -w "  $url -> %{http_code} %{size_download}b\n" | tee -a "$OUT"
  sleep 2
done

log ""
log "### паттерны опасной вставки HTML в бандлах"
for f in "$W"/js_*.js; do
  [ -f "$f" ] || continue
  log "--- $(basename "$f") ($(wc -c < "$f") bytes)"
  for p in dangerouslySetInnerHTML innerHTML outerHTML insertAdjacentHTML 'v-html' 'document.write' '<object' '<iframe' srcdoc createContextualFragment DOMParser; do
    n=$(grep -o -- "$p" "$f" 2>/dev/null | wc -l)
    [ "$n" -gt 0 ] && log "  $p: $n"
  done
done

log ""
log "### контекст вокруг обработки image/data:URI"
for f in "$W"/js_*.js; do
  [ -f "$f" ] || continue
  log "--- $(basename "$f")"
  grep -o -E '.{90}(data:image|\.image|"image").{90}' "$f" 2>/dev/null | head -12 | tee -a "$OUT"
done

log ""
log "=== END $(date -Is) ==="
