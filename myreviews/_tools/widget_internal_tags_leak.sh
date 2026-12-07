#!/usr/bin/env bash
# widget_internal_tags_leak.sh — Шаг 12.4: утекают ли ВНУТРЕННИЕ теги в публичный виджет.
#
# По разделу 7 правил НЕ публичны: «Внутренние заметки/теги организации, приватные ответы».
# Публичный ответ виджета содержит поле "tags" (у меня null — тегов нет).
# Проверяем: если создать внутренний тег на своём отзыве, попадёт ли он в публичный ответ.
#
# Всё на СВОИХ объектах. Полный откат: удаление тега + возврат hidden/spam.
# Usage: bash _tools/widget_internal_tags_leak.sh
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
API="${API_BASE:-https://myreviews.dev/v1}"
JWT="${MR_ACC1_JWT:-}"
OUT="_session/_tmp/widget_tags_leak.txt"; W=/tmp/mrtags; rm -rf "$W"; mkdir -p "$W"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }

RID=13386107
FIRM=96978
TAGNAME="internal-note-test-20261207"

sw() { curl -s -m 30 -g -H "Authorization: Bearer $JWT" -H "$H_BB" "$API/review/$1" -o /dev/null -w '%{http_code}'; sleep 2; }

TAG_ID=""
ROLLED=0
cleanup() {
  [ "$ROLLED" = "1" ] && return
  ROLLED=1
  log ""
  log "### ОТКАТ $(date -Is)"
  if [ -n "$TAG_ID" ]; then
    log "    delete-tag?tag_id=$TAG_ID -> $(sw "delete-tag?tag_id=$TAG_ID")"
  else
    log "    тег не создан — удалять нечего"
  fi
  log "    hidden-switch?id=$RID -> $(sw "hidden-switch?id=$RID")"
  log "    spam-switch?id=$RID   -> $(sw "spam-switch?id=$RID")"
}
trap 'cleanup' EXIT INT TERM

log "=== INTERNAL TAGS LEAK TEST $(date -Is) ==="
log "свой отзыв $RID · своя фирма $FIRM · тег: $TAGNAME"
log ""

# --- 1. публикуем свой отзыв ---
log "### [1] публикуем свой отзыв"
log "    spam-switch   -> $(sw "spam-switch?id=$RID")"
log "    hidden-switch -> $(sw "hidden-switch?id=$RID")"
sleep 2

# --- 2. создаём ВНУТРЕННИЙ тег на своём отзыве ---
log ""
log "### [2] create-tag на своём отзыве"
curl -s -m 30 -g -X POST -H "Authorization: Bearer $JWT" -H "$H_BB" \
  "$API/review/create-tag?review_id=$RID&name=$TAGNAME" \
  -o "$W/tag.json" -w '    http=%{http_code}\n' | tee -a "$OUT"
cat "$W/tag.json" | head -c 400 | tee -a "$OUT"; echo | tee -a "$OUT"
TAG_ID=$(python3 -c "
import json
try:
    d=json.load(open('$W/tag.json',encoding='utf-8'))
    for k in ('id','tag_id'):
        if isinstance(d,dict) and d.get(k): print(d[k]); break
    else:
        dd=d.get('data') if isinstance(d,dict) else None
        if isinstance(dd,dict):
            for k in ('id','tag_id'):
                if dd.get(k): print(dd[k]); break
except Exception: pass
" 2>/dev/null)
log "    TAG_ID=${TAG_ID:-не определён}"
sleep 3

# --- 3. публичный ответ: есть ли тег? ---
log ""
log "### [3] GET /widget/get-reviews/$FIRM  (без JWT) — ищем тег"
curl -s -m 30 -g -H "$H_BB" "$API/widget/get-reviews/$FIRM" -o "$W/wr.json" -w '    http=%{http_code} size=%{size_download}\n' | tee -a "$OUT"
sleep 3

log ""
log "### [4] GET /widget/get-firm/$FIRM  (без JWT)"
curl -s -m 30 -g -H "$H_BB" "$API/widget/get-firm/$FIRM" -o "$W/wf.json" -w '    http=%{http_code} size=%{size_download}\n' | tee -a "$OUT"

log ""
log "=== РАЗБОР: утёк ли внутренний тег ==="
python3 - "$W" "$TAGNAME" <<'PY' | tee -a "$OUT"
import json, os, sys
W, tag = sys.argv[1], sys.argv[2]

def load(n):
    try: return json.load(open(os.path.join(W,n),encoding='utf-8'))
    except Exception as e: return {'__err__':str(e)}

wr, wf = load('wr.json'), load('wf.json')
raw = json.dumps(wr, ensure_ascii=False) + json.dumps(wf, ensure_ascii=False)

pub = wr if isinstance(wr,list) else (wr.get('data') or [])
print(f"публичных отзывов: {len(pub)}")
for r in pub:
    if isinstance(r,dict):
        print(f"  tags = {json.dumps(r.get('tags'),ensure_ascii=False)}")

print(f"\n>>> строка '{tag}' в публичном ответе: {'ДА — УТЕЧКА' if tag in raw else 'нет'}")
print(f">>> поле tags непустое: "
      f"{'ДА' if any((isinstance(r,dict) and r.get('tags')) for r in pub) else 'нет'}")
PY

log ""
log "### cleanup выполняется..."