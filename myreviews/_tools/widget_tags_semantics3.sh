#!/usr/bin/env bash
# widget_tags_semantics3.sh — Шаг 12.4d: задать content через нормализованные поля adj/noun.
#
# Установлено (12.4a-c): тег создаётся и СРАЗУ виден в публичном виджете, но content="#_",
# adj="" noun="", при любой передаче ReviewTag[content] (JSON и form). firm/tags отдаёт
# {"noun":"","adj":"","amount":1} -> сервер хранит ИМЕННО adj/noun (морфологическая форма),
# а content — производное поле, которое не заполнилось, т.к. парсер не получил форму.
#
# Здесь: пробуем задать ReviewTag[noun] и ReviewTag[adj] (по одному, чтобы не плодить теги),
# и смотрим, появится ли текст в ПУБЛИЧНОМ виджете. Всё на СВОИХ объектах, откат через trap.
# Usage: bash _tools/widget_tags_semantics3.sh
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
API="${API_BASE:-https://myreviews.dev/v1}"
JWT="${MR_ACC1_JWT:-}"
OUT="_session/_tmp/widget_tags_semantics3.txt"; W=/tmp/mrtags4; rm -rf "$W"; mkdir -p "$W"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }

RID=13386107
FIRM=96978
UUID_FIRM="ef33b14a-c1e5-4096-9214-1ab2d81c7845"
NOUN="мошенник"
ADJ="проблемный"

sw(){ curl -s -m 30 -g -H "Authorization: Bearer $JWT" -H "$H_BB" "$API/review/$1" -o /dev/null -w '%{http_code}'; sleep 2; }

TAG_IDS=""; PUBLISHED=0; ROLLED=0
cleanup(){
  [ "$ROLLED" = "1" ] && return; ROLLED=1
  log ""; log "### ОТКАТ $(date -Is)"
  if [ -n "$TAG_IDS" ]; then
    for t in $TAG_IDS; do
      C=$(curl -s -m 30 -g -X POST -H "Authorization: Bearer $JWT" -H "$H_BB" \
          -H 'Content-Length: 0' "$API/review/delete-tag?tag_id=$t" -o "$W/del_$t.json" -w '%{http_code}')
      log "    delete-tag?tag_id=$t -> $C : $(head -c 120 "$W/del_$t.json")"
      sleep 2
    done
  else
    log "    теги не созданы"
  fi
  if [ "$PUBLISHED" = "1" ]; then
    log "    hidden-switch -> $(sw "hidden-switch?id=$RID")"
    log "    spam-switch   -> $(sw "spam-switch?id=$RID")"
  fi
  log ""; log "### ФИНАЛЬНЫЙ КОНТРОЛЬ (ожидаем hidden=True, tags=null, widget=[])"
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
  sleep 2
  curl -s -m 30 -g -H "Authorization: Bearer $JWT" -H "$H_BB" "$API/firm/tags?id=$UUID_FIRM" -o "$W/ft_final.json" -w '    firm/tags -> %{http_code}\n' | tee -a "$OUT"
  log "      body: $(head -c 300 "$W/ft_final.json")"
}
trap 'cleanup' EXIT INT TERM

log "=== TAGS SEMANTICS-3 $(date -Is) ==="
log "отзыв $RID · фирма $FIRM · noun=$NOUN · adj=$ADJ"
log ""

log "### [0] публикуем свой отзыв"
PUBLISHED=1
log "    spam-switch   -> $(sw "spam-switch?id=$RID")"
log "    hidden-switch -> $(sw "hidden-switch?id=$RID")"

mk(){ # $1 = curl --data-urlencode аргументы, $2 = имя файла, $3 = подпись
  local CT
  CT=$(curl -s -m 30 -g -X POST -H "Authorization: Bearer $JWT" -H "$H_BB" \
    $1 "$API/review/create-tag?review_id=$RID" -o "$W/$2" -w '%{http_code}')
  log "    [$3] http=$CT : $(head -c 300 "$W/$2")"
  local id
  id=$(python3 -c "
import json
try: d=json.load(open('$W/$2',encoding='utf-8'))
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
  [ -n "$id" ] && TAG_IDS="$TAG_IDS $id"
  log "      TAG_ID=${id:-?}"
  sleep 3
}

log ""
log "### [1] create-tag с ReviewTag[noun]"
mk "--data-urlencode ReviewTag[noun]=$NOUN" tag_noun.json "noun"

log ""
log "### [2] публичный виджет после noun"
curl -s -m 30 -g -H "$H_BB" "$API/widget/get-reviews/$FIRM" -o "$W/wr1.json" -w '    get-reviews -> %{http_code} size=%{size_download}\n' | tee -a "$OUT"
sleep 2
curl -s -m 30 -g -H "Authorization: Bearer $JWT" -H "$H_BB" "$API/firm/tags?id=$UUID_FIRM" -o "$W/ft1.json" -w '    firm/tags   -> %{http_code}\n' | tee -a "$OUT"
log "      body: $(head -c 300 "$W/ft1.json")"

log ""
log "### [3] create-tag с ReviewTag[adj]"
mk "--data-urlencode ReviewTag[adj]=$ADJ" tag_adj.json "adj"

log ""
log "### [4] публичный виджет после adj"
curl -s -m 30 -g -H "$H_BB" "$API/widget/get-reviews/$FIRM" -o "$W/wr2.json" -w '    get-reviews -> %{http_code} size=%{size_download}\n' | tee -a "$OUT"
sleep 2
curl -s -m 30 -g -H "Authorization: Bearer $JWT" -H "$H_BB" "$API/firm/tags?id=$UUID_FIRM" -o "$W/ft2.json" -w '    firm/tags   -> %{http_code}\n' | tee -a "$OUT"
log "      body: $(head -c 400 "$W/ft2.json")"

log ""
log "=== РАЗБОР ==="
python3 - "$W" "$NOUN" "$ADJ" <<'PY' | tee -a "$OUT"
import json, os, sys
W, noun, adj = sys.argv[1], sys.argv[2], sys.argv[3]
def load(n):
    try: return json.load(open(os.path.join(W,n),encoding='utf-8'))
    except Exception as e: return {'__err__':str(e)}
for f, lbl in (('wr1.json','после noun'), ('wr2.json','после adj')):
    wr = load(f)
    raw = json.dumps(wr, ensure_ascii=False)
    pub = wr if isinstance(wr,list) else (wr.get('data') or [])
    print(f"--- {lbl} ---")
    for r in pub:
        if isinstance(r,dict):
            for t in (r.get('tags') or []):
                print(f"  тег id={t.get('id')} content='{t.get('content')}' adj='{t.get('adj')}' "
                      f"noun='{t.get('noun')}' manual={t.get('manual')}")
    print(f"  >>> '{noun}' в публичном: {'ДА' if noun in raw else 'нет'} | "
          f"'{adj}' в публичном: {'ДА' if adj in raw else 'нет'}")
for f, lbl in (('ft1.json','firm/tags после noun'), ('ft2.json','firm/tags после adj')):
    print(f"\n{lbl}: {json.dumps(load(f), ensure_ascii=False)[:400]}")
PY

log ""
log "### cleanup..."