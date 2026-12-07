#!/usr/bin/env bash
# firm_tags_bola2.sh — Шаг 12.6b: разрешаем неоднозначность firm/tags.
#
# 12.6a: firm/tags?id=<UUID чужой фирмы> вернул 200 с пустым списком — но у ACC2 тегов нет,
# поэтому нельзя отличить «параметр уважается» от «параметр игнорируется».
#
# Разрешаем: создаём тег на СВОЁМ отзыве и запрашиваем firm/tags дважды — со своим UUID
# и с ЧУЖИМ. Если в обоих случаях вернётся МОЙ тег -> id игнорируется (не BOLA).
# Если с чужим пусто -> id уважается, но тогда отсутствие 403 всё равно надо оценить.
# Откат тега через trap.
# Usage: bash _tools/firm_tags_bola2.sh
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
API="${API_BASE:-https://myreviews.dev/v1}"
J1="${MR_ACC1_JWT:-}"
OUT="_session/_tmp/firm_tags_bola2.txt"; W=/tmp/mrtagb2; rm -rf "$W"; mkdir -p "$W"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }

RID=13386107
MY_UUID="ef33b14a-c1e5-4096-9214-1ab2d81c7845"    # ACC1 / 96978
OTHER_UUID="5ab0802f-c3a2-4a87-aade-116d32ada740" # ACC2 / 97071
MARK="bola-probe-$(date +%H%M%S)"

sw(){ curl -s -m 30 -g -H "Authorization: Bearer $J1" -H "$H_BB" "$API/review/$1" -o /dev/null -w '%{http_code}'; sleep 2; }

TAG_ID=""; PUBLISHED=0; ROLLED=0
cleanup(){
  [ "$ROLLED" = "1" ] && return; ROLLED=1
  log ""; log "### ОТКАТ $(date -Is)"
  if [ -n "$TAG_ID" ]; then
    C=$(curl -s -m 30 -g -X POST -H "Authorization: Bearer $J1" -H "$H_BB" \
        -H 'Content-Length: 0' "$API/review/delete-tag?tag_id=$TAG_ID" -o "$W/del.json" -w '%{http_code}')
    log "    delete-tag?tag_id=$TAG_ID -> $C : $(head -c 100 "$W/del.json")"
    sleep 2
  else
    log "    тег не создан"
  fi
  if [ "$PUBLISHED" = "1" ]; then
    log "    hidden-switch -> $(sw "hidden-switch?id=$RID")"
    log "    spam-switch   -> $(sw "spam-switch?id=$RID")"
  fi
  log ""; log "### ФИНАЛЬНЫЙ КОНТРОЛЬ"
  curl -s -m 30 -g -H "Authorization: Bearer $J1" -H "$H_BB" "$API/firm/tags?id=$MY_UUID" -o "$W/ftf.json" -w '    firm/tags (своя) -> %{http_code}\n' | tee -a "$OUT"
  log "      body: $(head -c 200 "$W/ftf.json")"
  sleep 2
  curl -s -m 30 -g -H "Authorization: Bearer $J1" -H "$H_BB" "$API/review/index?firm_id=96978" -o "$W/rif.json" -w '    review/index -> %{http_code}\n' | tee -a "$OUT"
  python3 - "$W/rif.json" <<'PY' | tee -a "$OUT"
import json,sys
d=json.load(open(sys.argv[1],encoding='utf-8'))
for r in (d if isinstance(d,list) else (d.get('data') or [])):
    if isinstance(r,dict):
        print(f"      {r.get('id')}: hidden={r.get('hidden')} spam={r.get('is_spam')} tags={json.dumps(r.get('tags'),ensure_ascii=False)}")
PY
}
trap 'cleanup' EXIT INT TERM

log "=== FIRM/TAGS BOLA-2 $(date -Is) ==="
log "метка: $MARK · отзыв $RID"
log ""

log "### [0] публикуем свой отзыв"
PUBLISHED=1
log "    spam-switch   -> $(sw "spam-switch?id=$RID")"
log "    hidden-switch -> $(sw "hidden-switch?id=$RID")"

log ""
log "### [1] create-tag (noun) на своём отзыве"
CT=$(curl -s -m 30 -g -X POST -H "Authorization: Bearer $J1" -H "$H_BB" \
  --data-urlencode "ReviewTag[noun]=$MARK" \
  "$API/review/create-tag?review_id=$RID" -o "$W/tag.json" -w '%{http_code}')
log "    http=$CT : $(head -c 300 "$W/tag.json")"
TAG_ID=$(python3 -c "
import json
try: d=json.load(open('$W/tag.json',encoding='utf-8'))
except Exception: raise SystemExit
def dig(o):
    if isinstance(o,dict):
        for k in ('id','tag_id'):
            if o.get(k): return o[k]
        for v in o.values():
            r=dig(v)
            if r: return r
    return None
print(dig(d) or '')" 2>/dev/null)
log "    TAG_ID=${TAG_ID:-?}"
sleep 3

log ""
log "### [2] firm/tags со СВОИМ uuid (контроль — тег должен быть виден)"
C1=$(curl -s -m 30 -g -H "Authorization: Bearer $J1" -H "$H_BB" "$API/firm/tags?id=$MY_UUID" -o "$W/mine.json" -w '%{http_code}')
log "    -> $C1 : $(head -c 300 "$W/mine.json")"
sleep 3

log ""
log "### [3] firm/tags с ЧУЖИМ uuid (ACC2) — вернётся ли МОЙ тег"
C2=$(curl -s -m 30 -g -H "Authorization: Bearer $J1" -H "$H_BB" "$API/firm/tags?id=$OTHER_UUID" -o "$W/other.json" -w '%{http_code}')
log "    -> $C2 : $(head -c 300 "$W/other.json")"
sleep 2

log ""
log "=== ВЕРДИКТ ==="
python3 - "$W" "$MARK" "$C1" "$C2" <<'PY' | tee -a "$OUT"
import json, os, sys
W, mark, c1, c2 = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
def load(n):
    try: return json.load(open(os.path.join(W,n),encoding='utf-8'))
    except Exception as e: return {'__err__':str(e)}
mine, other = load('mine.json'), load('other.json')
sm, so = json.dumps(mine, ensure_ascii=False), json.dumps(other, ensure_ascii=False)

print(f"своя  (HTTP {c1}): {sm[:200]}")
print(f"чужая (HTTP {c2}): {so[:200]}")
print()
mine_has, other_has = mark in sm, mark in so
if mine_has and other_has:
    print("=> МОЙ тег вернулся и на ЧУЖОЙ uuid -> параметр id ИГНОРИРУЕТСЯ,")
    print("   эндпоинт всегда отдаёт теги фирмы из токена. Это НЕ BOLA (утечки чужих данных нет).")
elif mine_has and not other_has:
    print("=> id УВАЖАЕТСЯ: на чужой uuid вернулся пустой список без 403.")
    print("   Утечки нет, но нет и явного отказа — оценить как отсутствие авторизации при пустом результате.")
else:
    print("=> Контроль не сработал (свой тег не виден) — тест неинформативен, разобрать отдельно.")
PY

log ""
log "### cleanup..."