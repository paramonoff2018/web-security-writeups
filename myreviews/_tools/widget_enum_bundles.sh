#!/usr/bin/env bash
# widget_enum_bundles.sh — Шаг 11.1: собрать список виджет-бандлов и скачать их.
#
# Вектор: виджет вставляется на сайты КЛИЕНТОВ. Если рендер текста отзыва/имени идёт
# в HTML-синк (innerHTML / dangerouslySetInnerHTML) — stored XSS бьёт по чужим доменам.
#
# Что делает:
#   - GET страниц установки/демо виджета (myreviews.ru, in-scope) → ищем /widget/dist/*.js
#   - GET сами бандлы (публичная статика, без авторизации)
#   - всё складывает в /tmp/mrwidget/
# Запросов: ~3 страницы + N бандлов, rate ≤1 rps. Ничего не меняет, авторизация не нужна.
#
# Usage: bash _tools/widget_enum_bundles.sh
set -u
cd "$(dirname "$0")/.." || exit 1
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
OUT="_session/_tmp/widget_enum.txt"; W=/tmp/mrwidget; rm -rf "$W"; mkdir -p "$W"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }

log "=== WIDGET BUNDLE ENUM $(date -Is) ==="

# --- 1. страницы, где обычно лежит код вставки ---
for p in "https://myreviews.ru/widget" \
         "https://myreviews.ru/widgets" \
         "https://myreviews.ru/vidzhet" ; do
  code=$(curl -s -m 30 -g -H "$H_BB" "$p" -o "$W/page_$(echo "$p" | md5sum | cut -c1-8).html" -w '%{http_code}')
  log "page $p -> http=$code"
  sleep 2
done

# --- 2. что нашли в HTML ---
log ""
log "### script src / widget/dist ссылки в страницах"
python3 - "$W" <<'PY' | tee -a "$OUT"
import os, re, sys
W = sys.argv[1]
found = set()
for f in sorted(os.listdir(W)):
    if not f.endswith('.html'): continue
    s = open(os.path.join(W, f), encoding='utf-8', errors='replace').read()
    if len(s) < 200: continue
    print(f"--- {f}: {len(s)}b")
    for m in re.finditer(r'[^"\'(\s]*widget/dist/[A-Za-z0-9_.\-]+\.js', s):
        found.add(m.group(0))
    for m in re.finditer(r'[^"\'(\s]*/(?:dist|build)/[A-Za-z0-9_.\-]+\.js', s):
        found.add(m.group(0))
print("\nFOUND:", len(found))
for u in sorted(found): print("  ", u)
open(os.path.join(W, 'found.txt'), 'w').write('\n'.join(sorted(found)))
PY

# --- 3. известные имена (из прошлых шагов) + найденные ---
CANDS="index.js customBadgeWidget.js blockWidget.js tileWidget.js
sliderWidget.js reviewsWidget.js carouselWidget.js badgeWidget.js
widget.js loader.js main.js"

log ""
log "### скачивание бандлов"
for b in $CANDS; do
  url="https://myreviews.dev/widget/dist/$b"
  code=$(curl -s -m 90 -g -H "$H_BB" "$url" -o "$W/$b" -w '%{http_code}|%{size_download}')
  sz=$(echo "$code" | cut -d'|' -f2); cd_=$(echo "$code" | cut -d'|' -f1)
  if [ "$cd_" = "200" ] && [ "$sz" -gt 1000 ] 2>/dev/null; then
    log "  OK   $b  http=$cd_ size=$sz"
  else
    log "  skip $b  http=$cd_ size=$sz"
    rm -f "$W/$b"
  fi
  sleep 2
done

log ""
log "### скачано:"
ls -la "$W"/*.js 2>/dev/null | awk '{print "  "$5" "$9}' | tee -a "$OUT"
log ""; log "=== END $(date -Is) ==="
