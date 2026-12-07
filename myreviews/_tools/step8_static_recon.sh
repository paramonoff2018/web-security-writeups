#!/usr/bin/env bash
# step8_static_recon.sh — Шаг 8, фаза A: контракт firm/create и review/create-negative
#
# Вопросы, на которые отвечает скрипт (без изменяющих запросов, только GET публичной статики):
#   A1. Какие поля шлёт форма для create-negative (wrapping? query? файлы?)
#   A2. Что делает firm/create с Firm[photo_upload] — data-URI в БД (как user/update)
#       или файловая запись (как review/create)?
#   A3. В каком КОНТЕКСТЕ рендерится логотип фирмы (img src / css url / href) —
#       это решает вопрос stored XSS через SVG-логотип.
#
# Никаких изменяющих запросов. Только https://myreviews.ru (in scope).
# Usage: bash _tools/step8_static_recon.sh
set -u
cd "$(dirname "$0")/.." || exit 1
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
OUT="_session/_tmp/step8_static.txt"
W=/tmp/mr8; mkdir -p "$W"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }
log "=== STEP8 STATIC RECON $(date -Is) ==="

# --- 1. api-docs ---
code=$(curl -s -m 40 -H "$H_BB" "https://myreviews.ru/api-docs" -o "$W/docs.html" -w '%{http_code}')
log "api-docs http=$code bytes=$(wc -c < "$W/docs.html")"
sleep 2

python3 - "$W/docs.html" <<'PY' 2>&1 | tee -a "$OUT"
import re, sys, html
raw = open(sys.argv[1], encoding='utf-8', errors='replace').read()
# убрать теги, оставить текст
txt = re.sub(r'(?is)<(script|style)[^>]*>.*?</\1>', ' ', raw)
txt = re.sub(r'(?s)<[^>]+>', ' ', txt)
txt = html.unescape(txt)
txt = re.sub(r'[ \t\xa0]+', ' ', txt)
txt = re.sub(r'\n\s*\n+', '\n', txt)
for kw in ['create-negative', 'photo_upload', 'Firm[', 'iplocate', 'logo']:
    print(f"\n===== KEYWORD: {kw}")
    idx = 0; hits = 0
    low = txt.lower(); k = kw.lower()
    while hits < 4:
        i = low.find(k, idx)
        if i < 0: break
        print('---')
        print(txt[max(0, i-500):i+700].replace('\n', ' | '))
        idx = i + 1; hits += 1
    if hits == 0:
        print('(нет вхождений в тексте страницы)')
PY

# --- 2. список бандлов SPA ---
code=$(curl -s -m 40 -H "$H_BB" "https://myreviews.ru/" -o "$W/index.html" -w '%{http_code}')
log ""
log "spa root http=$code bytes=$(wc -c < "$W/index.html")"
grep -oE 'src="[^"]+\.js"' "$W/index.html" | sort -u | tee -a "$OUT"
sleep 2

BUNDLE=$(grep -oE '/static/js/main\.[a-f0-9]+\.js' "$W/index.html" | head -1)
[ -z "$BUNDLE" ] && BUNDLE=/static/js/main.3e3265b5.js
log "bundle=$BUNDLE"
code=$(curl -s -m 120 -H "$H_BB" "https://myreviews.ru$BUNDLE" -o "$W/main.js" -w '%{http_code}')
log "bundle http=$code bytes=$(wc -c < "$W/main.js")"

# --- 3. поиск по бандлу (только str.find, без регэкспов по мегабайтной строке) ---
python3 - "$W/main.js" <<'PY' 2>&1 | tee -a "$OUT"
import sys
s = open(sys.argv[1], encoding='utf-8', errors='replace').read()
print(f"\n[bundle] length={len(s)}")
for kw in ['create-negative', 'photo_upload', 'Firm[name]', 'iplocate', 'firm/create']:
    print(f"\n===== BUNDLE KEYWORD: {kw}")
    i = 0; n = 0
    while n < 5:
        i = s.find(kw, i)
        if i < 0: break
        print('---', i)
        print(s[max(0, i-420):i+420])
        i += 1; n += 1
    if n == 0:
        print('(нет вхождений)')
PY

log ""
log "=== END $(date -Is) ==="
