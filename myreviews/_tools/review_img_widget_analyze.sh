#!/usr/bin/env bash
# review_img_widget_analyze.sh — Шаг 7.4g/7.5: как виджет собирает URL картинки отзыва
# Скачиваем публичный /widget/dist/index.js (GET), ищем сборку URL из {id, extension}.
# Usage: bash _tools/review_img_widget_analyze.sh
set -u
cd "$(dirname "$0")/.." || exit 1
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
OUT="_session/_tmp/review_img_widget.txt"; W=/tmp/mr74g; rm -rf "$W"; mkdir -p "$W"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }
log "=== WIDGET BUNDLE $(date -Is) ==="

for u in "https://myreviews.dev/widget/dist/index.js" \
         "https://myreviews.dev/widget/dist/customBadgeWidget.js" ; do
  f="$W/$(basename "$u")"
  curl -s -m 90 -g -H "$H_BB" "$u" -o "$f" -w "GET $u -> http=%{http_code} type=%{content_type} size=%{size_download}\n" | tee -a "$OUT"
  sleep 2
done

log ""; log "### сборка URL картинки отзыва"
python3 - "$W" <<'PY' | tee -a "$OUT"
import os, re, sys
W = sys.argv[1]
for f in sorted(os.listdir(W)):
    p = os.path.join(W, f)
    if not f.endswith('.js'): continue
    src = open(p, encoding='utf-8', errors='replace').read()
    print(f"--- {f}: {len(src)}b")
    for pat in ('extension', 'selcdn', '/upload', 'review-image', 'imageUrl'):
        ms = list(re.finditer(re.escape(pat), src))
        print(f"  /{pat}/ -> {len(ms)}")
        for m in ms[:4]:
            print("     …" + src[max(0, m.start()-140):m.end()+140].replace('\n', ' ') + '…')
PY

log ""; log "=== END $(date -Is) ==="
