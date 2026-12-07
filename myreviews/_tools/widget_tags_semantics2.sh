#!/usr/bin/env bash
# widget_tags_semantics2.sh — Шаг 12.4c: доводим семантику `tags` до вердикта.
#
# Установлено в 12.4a/b:
#   - тег создаётся (200) и СРАЗУ попадает в публичный виджет без правки widget_config;
#   - content в ответе = "#_" и при ASCII, и при русской метке -> JSON-тело {"ReviewTag":{...}}
#     сервер НЕ разбирает (это дефолтная заглушка), значит content фактически не задавался.
#   - get-firm содержит ключ `nouns` (публичное облако нормальных форм тегов);
#     бандл виджета фильтрует отзывы по tags -> `tags` = ПУБЛИЧНЫЙ фильтр-фича, не «внутренние заметки».
#
# Здесь: (1) create-tag в form-urlencoded `ReviewTag[content]=...` — задаётся ли content реально;
#        (2) утекает ли он дословно в публичный виджет; (3) firm/tags с UUID.
# Всё на СВОИХ объектах. Откат через trap.
# Usage: bash _tools/widget_tags_semantics2.sh
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
API="${API_BASE:-https://myreviews.dev/v1}"
JWT="${MR_ACC1_JWT:-}"
OUT="_session/_tmp/widget_tags_semantics2.txt"; W=/tmp/mrtags3; rm -rf "$W"; mkdir -p "$W"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }

RID=13386107
FIRM=96978
MARK="проблемный-клиент-$(date +%H%M%S)"

sw(){ curl -s -m 30 -g -H "Authorization: Bearer $JWT" -H "$H_BB" "$API/review/$1" -o /dev/null -w '%{http_code}'; sleep 2; }

TAG_ID=""; PUBLISHED=0; ROLLED=0
cleanup(){
  [ "$ROLLED" = "1" ] && return; ROLLED=1
  log ""; log "### ОТКАТ $(date -Is)"
  if [ -n "$TAG_ID" ]; then
    C=$(curl -s -m 30 -g -X POST -H "Authorization: Bearer $JWT" -H "$H_BB" \
        -H 'Content-Length: 0' "$API/review/delete-tag?tag_id=$TAG_ID" -o "$W/del.json" -w '%{http_code}')
    log "    delete-tag?tag_id=$TAG_ID -> $C : $(head -c 120 "$W/del.json")"
    sleep 2
  else
    log "    тег не создан"
  fi
  if [ "$PUBLISHED" = "1" ]; then
    log "    hidden-switch -> $(sw "hidden-switch?id=$RID")"
    log "    spam-switch   -> $(sw "spam-switch?id=$RID")"
  fi
  log ""; log "### ФИНАЛЬНЫЙ КОНТРОЛЬ (должно быть hidden=True, tags=null, widget=[])"
  curl -s -m 30 -g -H "Authorization: Bearer $JWT" -H "$H_BB" "$API/review/index?firm_id=$FIRM" -o "$W/final.json" -w '    review/index -> %{http_code}\n' | tee -a "$OUT"
  python3 - "$W/final.json" <<'PY' | tee -a "$OUT"
import json,sys
d=json.load(open(sys.argv[1],encoding='utf-8'))
for r in (d if isinstance(d,list) else (d.get('data') or [])):
    if isinstance(r,dict):
        print(f"      {r.get('id')}: hidden={r.get('hidden')} spam={r.get('is_spam')} tags={json.dumps(r.get('tags'),ensure_ascii=False)}")
PY
  sleep 2
  curl -s -m 30 -g -H "$H_BB" "$API/widget/get-reviews/$FIRM" -o "$W/fw.json" -w '    widget -> %{http_code}\n' | tee -a "$OUT"
  log "      body: $(head -c 120 "$W/fw.json")"
}
trap 'cleanup' EXIT INT TERM

log "=== TAGS SEMANTICS-2 $(date -Is) ==="
log "отзыв $RID · фирма $FIRM · метка: $MARK"
log ""

log "### [0] публикуем свой отзыв"
PUBLISHED=1
log "    spam-switch   -> $(sw "spam-switch?id=$RID")"
log "    hidden-switch -> $(sw "hidden-switch?id=$RID")"

log ""
log "### [1] create-tag FORM-urlencoded: ReviewTag[content]=<метка>"
CT=$(curl -s -m 30 -g -X POST -H "Authorization: Bearer $JWT" -H "$H_BB" \
  --data-urlencode "ReviewTag[content]=$MARK" \
  "$API/review/create-tag?review_id=$RID" -o "$W/tag.json" -w '%{http_code}')
log "    http=$CT"
log "    body: $(head -c 400 "$W/tag.json")"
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
log "    TAG_ID=${TAG_ID:-не определён}"
sleep 3

log ""
log "### [2] публичный виджет БЕЗ JWT"
curl -s -m 30 -g -H "$H_BB" "$API/widget/get-reviews/$FIRM" -o "$W/wr.json" -w '    get-reviews -> %{http_code} size=%{size_download}\n' | tee -a "$OUT"
sleep 2
curl -s -m 30 -g -H "$H_BB" "$API/widget/get-firm/$FIRM" -o "$W/wf.json" -w '    get-firm    -> %{http_code} size=%{size_download}\n' | tee -a "$OUT"
sleep 2

log ""
log "### [3] firm/tags с id=<UUID фирмы> (по API.md ожидается UUID)"
UUID=$(python3 -c "
import json,re
try: d=json.load(open('$W/wf.json',encoding='utf-8'))
except Exception: raise SystemExit
s=json.dumps(d,ensure_ascii=False)
m=re.search(r'[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}', s)
print(m.group(0) if m else '')" 2>/dev/null)
log "    uuid из get-firm: ${UUID:-не найден}"
if [ -n "$UUID" ]; then
  curl -s -m 30 -g -H "Authorization: Bearer $JWT" -H "$H_BB" "$API/firm/tags?id=$UUID" -o "$W/ft.json" -w '    firm/tags -> %{http_code}\n' | tee -a "$OUT"
  log "      body: $(head -c 400 "$W/ft.json")"
fi

log ""
log "=== РАЗБОР ==="
python3 - "$W" "$MARK" <<'PY' | tee -a "$OUT"
import json, os, sys
W, mark = sys.argv[1], sys.argv[2]
def load(n):
    try: return json.load(open(os.path.join(W,n),encoding='utf-8'))
    except Exception as e: return {'__err__':str(e)}
wr, wf, ft = load('wr.json'), load('wf.json'), load('ft.json')
raw = json.dumps(wr, ensure_ascii=False)
pub = wr if isinstance(wr,list) else (wr.get('data') or [])
print("--- tags в публичном виджете ---")
for r in pub:
    if isinstance(r,dict):
        for t in (r.get('tags') or []):
            print(f"  тег id={t.get('id')} content='{t.get('content')}' "
                  f"adj='{t.get('adj')}' noun='{t.get('noun')}' manual={t.get('manual')}")
print(f"\n>>> метка '{mark}' в публичном ответе : {'ДА — ДОСЛОВНАЯ УТЕЧКА' if mark in raw else 'НЕТ'}")
print(f">>> content задан (не '#_'): {'ДА' if '\"content\": \"#_\"' not in raw and '\"content\":\"#_\"' not in raw else 'НЕТ, снова заглушка'}")
print("\n--- публичное облако тегов ---")
if isinstance(wf, dict):
    print(f"  nouns в get-firm: {json.dumps(wf.get('nouns'), ensure_ascii=False)[:300]}")
if isinstance(ft, (dict,list)):
    print(f"  firm/tags: {json.dumps(ft, ensure_ascii=False)[:400]}")
PY

log ""
log "### cleanup..."