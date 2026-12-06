#!/usr/bin/env bash
# render_recon.sh — Шаг 7.3a: где и как рендерится image/логотип (публичные GET)
#
# Цель: без загрузок выяснить контекст использования data-URI:
#   - что отдаёт GET /v1/firm/view?id=<своя> про логотип;
#   - как публичная карточка (SPA) вставляет изображение:
#     <img src> (SVG-скрипт инертен) vs innerHTML/v-html/object (выполнится).
# Только GET, только свои фирмы (96978, 96981), ≤2 RPS.
# Usage: bash _tools/render_recon.sh
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
API="${API_BASE:-https://myreviews.dev/v1}"
JWT="${MR_ACC1_JWT:-}"

OUT="_session/_tmp/render_recon.txt"; W=/tmp/mr73; rm -rf "$W"; mkdir -p "$W"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }

g() { # g <tag> <url> [auth]
  local tag=$1 url=$2 auth=${3:-}
  local args=(-s -m 40 -g -H "$H_BB" -D "$W/h_$tag.txt" -o "$W/b_$tag.bin" -w '%{http_code} %{size_download}')
  [ -n "$auth" ] && args+=(-H "Authorization: Bearer $JWT")
  local r; r=$(curl "${args[@]}" "$url")
  log "GET $url -> $r  ctype=$(grep -i '^content-type' "$W/h_$tag.txt" | tr -d '\r' | cut -d' ' -f2-)"
  sleep 2
}

log "=== RENDER RECON $(date -Is) ==="

# 1. JSON своей карточки (публичный)
g firmview96981 "$API/firm/view?id=96981"
g firmview96978 "$API/firm/view?id=96978"

# 2. Публичные HTML-страницы карточки (пробуем вероятные маршруты)
g card96981_a "https://myreviews.ru/firm/96981"
g card96981_b "https://myreviews.dev/firm/96981"
g root_ru      "https://myreviews.ru/"

log ""
log "### ключевые поля image/logo в firm/view JSON"
python3 - "$W" <<'PY' | tee -a "$OUT"
import json, re, sys, os
W = sys.argv[1]
for tag in ('firmview96981', 'firmview96978'):
    p = os.path.join(W, f'b_{tag}.bin')
    try: raw = open(p, encoding='utf-8', errors='replace').read()
    except Exception as e: print(tag, 'ERR', e); continue
    try: d = json.loads(raw)
    except Exception:
        print(f"{tag}: not JSON, first 160: {raw[:160]!r}"); continue
    data = d.get('data') or {}
    if not isinstance(data, dict): print(f"{tag}: data is {type(data).__name__}"); continue
    hit = {}
    for k, v in data.items():
        if isinstance(v, str) and ('data:' in v or 'base64' in v):
            hit[k] = v[:40] + '…'
    print(f"{tag}: keys={sorted(data.keys())[:24]}")
    print(f"  image-like fields: {hit or '—'}")
    # ищем вложенные структуры с картинками
    def walk(o, path=''):
        if isinstance(o, dict):
            for k, v in o.items(): walk(v, f'{path}.{k}')
        elif isinstance(o, list):
            for i, v in enumerate(o[:3]): walk(v, f'{path}[{i}]')
        elif isinstance(o, str) and o.startswith('data:'):
            print(f"  nested {path} = {o[:48]}…")
    walk(data)
PY

log ""
log "### как публичная карточка вставляет изображение (HTML/JS)"
python3 - "$W" <<'PY' | tee -a "$OUT"
import os, re, sys
W = sys.argv[1]
for tag in ('card96981_a', 'card96981_b', 'root_ru'):
    p = os.path.join(W, f'b_{tag}.bin')
    if not os.path.exists(p): print(f"{tag}: нет файла"); continue
    t = open(p, encoding='utf-8', errors='replace').read()
    print(f"--- {tag}: {len(t)} bytes, title={re.findall(r'<title>(.*?)</title>', t, re.S)[:1]}")
    for pat, name in [(r'<script[^>]+src="([^"]+)"', 'script src'),
                      (r':src="[^"]*image[^"]*"', ':src bind'),
                      (r'v-html', 'v-html'),
                      (r'innerHTML', 'innerHTML'),
                      (r'<img[^>]+>', 'img tag')]:
        m = re.findall(pat, t)
        if m: print(f"  {name}: {m[:4]}")
PY

log ""
log "=== END $(date -Is) ==="
