#!/usr/bin/env bash
# review_publish_img.sh — Шаг 7.4f: публикация своего отзыва -> как отдаётся картинка
#
# Отзыв 13388128 (PHP-контент, extension=jpg) сейчас hidden=1, is_spam=1 -> не виден публично.
# Снимаем флаги СВОЕГО отзыва и смотрим публичный виджет: там должен появиться URL картинки.
# Затем — прямая отдача файла: Content-Type / Content-Disposition / nosniff (шаг 7.5).
#
# ⚠️ Действие в собственной организации, 1 отзыв. Откат: вернуть hidden/spam.
# Usage: bash _tools/review_publish_img.sh
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
API="${API_BASE:-https://myreviews.dev/v1}"
JWT="${MR_ACC1_JWT:-}"; F=96978; RID=13388128
OUT="_session/_tmp/review_publish_img.txt"; W=/tmp/mr74f; rm -rf "$W"; mkdir -p "$W"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }
[ -z "$JWT" ] && { echo no jwt >&2; exit 1; }
log "=== REVIEW PUBLISH/IMG $(date -Is) firm=$F review=$RID ==="

sw() { # sw <endpoint> <label>
  local code
  code=$(curl -s -m 30 -g -H "Authorization: Bearer $JWT" -H "$H_BB" "$API/review/$1" -o "$W/r_$2.json" -w '%{http_code}')
  log "GET review/$1 -> http=$code body=$(head -c 160 "$W/r_$2.json")"
  sleep 3
}
sw "spam-switch?id=$RID" spam
sw "hidden-switch?id=$RID" hidden

log ""; log "### публичный виджет отзывов (своя фирма)"
for u in "https://myreviews.dev/v1/widget/get-reviews/$F" \
         "https://myreviews.dev/v1/widget/get-reviews/ef33b14a-c1e5-4096-9214-1ab2d81c7845"; do
  tag=$(echo "$u" | md5sum | cut -c1-6)
  curl -s -m 40 -g -H "$H_BB" "$u" -o "$W/w_$tag.json" -w "  $u -> http=%{http_code} type=%{content_type} size=%{size_download}\n" | tee -a "$OUT"
  sleep 2
done

log ""; log "### картинки/URL в публичном виджете"
python3 - "$W" <<'PY' | tee -a "$OUT"
import json, os, re, sys
W = sys.argv[1]
for f in sorted(os.listdir(W)):
    if not f.startswith('w_') or not f.endswith('.json'): continue
    raw = open(os.path.join(W, f), encoding='utf-8', errors='replace').read()
    print(f"--- {f}: {len(raw)}b")
    if not raw.strip() or raw.strip() == '[]': print("   (пусто)"); continue
    try: d = json.loads(raw)
    except Exception: print('   not json:', raw[:120]); continue
    items = d if isinstance(d, list) else (d.get('data') or [])
    print(f"   items: {len(items)}")
    for it in (items if isinstance(items, list) else [])[:3]:
        if not isinstance(it, dict): continue
        print(f"   id={it.get('id')} images={json.dumps(it.get('images'), ensure_ascii=False)[:200]}")
        for k, v in it.items():
            if isinstance(v, str) and (v.startswith('http') or v.startswith('/')):
                print(f"     .{k} = {v[:150]}")
    urls = sorted(set(re.findall(r'https?://[^"\s\\]+', raw)))
    for u in urls[:8]: print("   URL:", u[:140])
PY

log ""; log "### откат: вернуть hidden/spam"
sw "hidden-switch?id=$RID" hidden_back
sw "spam-switch?id=$RID" spam_back
log ""; log "=== END $(date -Is) ==="
