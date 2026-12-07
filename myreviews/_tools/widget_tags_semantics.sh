#!/usr/bin/env bash
# widget_tags_semantics.sh — Шаг 12.4b: семантика поля `tags` в публичном виджете.
#
# Вопрос: `tags` — публичная фича (фильтр в виджете) или утечка внутренних тегов организации?
# Уже известно (12.4a): созданный вручную тег ПОПАЛ в публичный виджет сразу, без правки
# widget_config; ASCII-метка нормализована сервером до "#_" (морфология: поля adj/noun).
#
# Здесь: (1) русская метка — утекает ли ДОСЛОВНО; (2) что отдаёт firm/tags и get-firm;
# (3) есть ли в widget_config список разрешённых тегов. Всё на СВОИХ объектах + откат.
# Usage: bash _tools/widget_tags_semantics.sh
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
API="${API_BASE:-https://myreviews.dev/v1}"
JWT="${MR_ACC1_JWT:-}"
OUT="_session/_tmp/widget_tags_semantics.txt"; W=/tmp/mrtags2; rm -rf "$W"; mkdir -p "$W"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }

RID=13386107
FIRM=96978
MARK="клиент-мошенник-$(date +%H%M%S)"

sw(){ curl -s -m 30 -g -H "Authorization: Bearer $JWT" -H "$H_BB" "$API/review/$1" -o /dev/null -w '%{http_code}'; sleep 2; }

TAG_ID=""; PUBLISHED=0; ROLLED=0
cleanup(){
  [ "$ROLLED" = "1" ] && return; ROLLED=1
  log ""; log "### ОТКАТ $(date -Is)"
  if [ -n "$TAG_ID" ]; then
    C=$(curl -s -m 30 -g -X POST -H "Authorization: Bearer $JWT" -H "$H_BB" \
        -H 'Content-Length: 0' "$API/review/delete-tag?tag_id=$TAG_ID" -o "$W/del.json" -w '%{http_code}')
    log "    delete-tag?tag_id=$TAG_ID -> $C"
    log "      body: $(head -c 200 "$W/del.json")"
    sleep 2
  else
    log "    тег не создан"
  fi
  if [ "$PUBLISHED" = "1" ]; then
    log "    hidden-switch -> $(sw "hidden-switch?id=$RID")"
    log "    spam-switch   -> $(sw "spam-switch?id=$RID")"
  fi
  log ""
  log "### ФИНАЛЬНЫЙ КОНТРОЛЬ"
  curl -s -m 30 -g -H "Authorization: Bearer $JWT" -H "$H_BB" "$API/review/index?firm_id=$FIRM" -o "$W/final.json" -w '    review/index -> %{http_code}\n' | tee -a "$OUT"
  python3 - "$W/final.json" <<'PY' | tee -a "$OUT"
import json,sys
d=json.load(open(sys.argv[1],encoding='utf-8'))
rows=d if isinstance(d,list) else (d.get('data') or [])
for r in rows:
    if isinstance(r,dict):
        print(f"      {r.get('id')}: hidden={r.get('hidden')} spam={r.get('is_spam')} tags={json.dumps(r.get('tags'),ensure_ascii=False)}")
PY
  sleep 2
  curl -s -m 30 -g -H "$H_BB" "$API/widget/get-reviews/$FIRM" -o "$W/fw.json" -w '    widget (без JWT) -> %{http_code}\n' | tee -a "$OUT"
  log "      body: $(head -c 120 "$W/fw.json")"
}
trap 'cleanup' EXIT INT TERM

log "=== TAGS SEMANTICS $(date -Is) ==="
log "отзыв $RID · фирма $FIRM · метка: $MARK"
log ""

# --- исходное состояние ---
log "### [0] ДО"
curl -s -m 30 -g -H "Authorization: Bearer $JWT" -H "$H_BB" "$API/review/index?firm_id=$FIRM" -o "$W/before.json" -o "$W/before.json" -w '    review/index -> %{http_code}\n' | tee -a "$OUT"
sleep 1

# --- облако тегов фирмы ДО (есть ли публичный список) ---
log ""
log "### [1] firm/tags ДО (свой JWT) — облако тегов организации"
FID=$(python3 -c "
import json
try:
    d=json.load(open('$W/before.json',encoding='utf-8'))
    rows=d if isinstance(d,list) else (d.get('data') or [])
    print(next((r.get('firm_id') for r in rows if isinstance(r,dict) and r.get('firm_id')),''))
except Exception: pass" 2>/dev/null)
log "    firm_id из выдачи: ${FID:-?}"
curl -s -m 30 -g -H "Authorization: Bearer $JWT" -H "$H_BB" "$API/firm/tags" -o "$W/tags_before.json" -w '    firm/tags -> %{http_code}\n' | tee -a "$OUT"
log "      body: $(head -c 300 "$W/tags_before.json")"
sleep 2

# --- публикуем свой отзыв ---
log ""
log "### [2] публикуем свой отзыв"
PUBLISHED=1
log "    spam-switch   -> $(sw "spam-switch?id=$RID")"
log "    hidden-switch -> $(sw "hidden-switch?id=$RID")"

# --- создаём РУССКИЙ тег ---
log ""
log "### [3] create-tag с русской меткой"
CT=$(curl -s -m 30 -g -X POST -H "Authorization: Bearer $JWT" -H "$H_BB" \
  -H 'Content-Type: application/json' \
  --data "{\"ReviewTag\":{\"content\":\"$MARK\"}}" \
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
sleep 2

# --- публичный виджет: утёк ли русский тег ДОСЛОВНО ---
log ""
log "### [4] публичный виджет БЕЗ JWT"
curl -s -m 30 -g -H "$H_BB" "$API/widget/get-reviews/$FIRM" -o "$W/wr.json" -w '    get-reviews -> %{http_code} size=%{size_download}\n' | tee -a "$OUT"
sleep 2

log ""
log "### [5] get-firm БЕЗ JWT — есть ли widget_config.tags (список разрешённых)"
curl -s -m 30 -g -H "$H_BB" "$API/widget/get-firm/$FIRM" -o "$W/wf.json" -w '    get-firm -> %{http_code} size=%{size_download}\n' | tee -a "$OUT"
sleep 2

log ""
log "### [6] firm/tags ПОСЛЕ создания тега"
curl -s -m 30 -g -H "Authorization: Bearer $JWT" -H "$H_BB" "$API/firm/tags" -o "$W/tags_after.json" -w '    firm/tags -> %{http_code}\n' | tee -a "$OUT"
log "      body: $(head -c 400 "$W/tags_after.json")"

log ""
log "=== РАЗБОР ==="
python3 - "$W" "$MARK" <<'PY' | tee -a "$OUT"
import json, os, sys
W, mark = sys.argv[1], sys.argv[2]
def load(n):
    try: return json.load(open(os.path.join(W,n),encoding='utf-8'))
    except Exception as e: return {'__err__':str(e)}
wr, wf = load('wr.json'), load('wf.json')
raw = json.dumps(wr, ensure_ascii=False)
pub = wr if isinstance(wr,list) else (wr.get('data') or [])
print("--- tags в публичных отзывах ---")
for r in pub:
    if isinstance(r,dict):
        print(f"  review {r.get('id')}: tags={json.dumps(r.get('tags'),ensure_ascii=False)}")
print(f"\n>>> метка целиком '{mark}' в публичном ответе : {'ДА' if mark in raw else 'НЕТ'}")
# морфология: сервер может разбить на adj/noun
for r in pub:
    if isinstance(r,dict) and r.get('tags'):
        for t in r['tags']:
            if isinstance(t,dict):
                parts = [t.get('content',''), t.get('adj',''), t.get('noun','')]
                hit = [p for p in parts if p and p in mark]
                print(f"    тег id={t.get('id')} content='{t.get('content')}' adj='{t.get('adj')}' "
                      f"noun='{t.get('noun')}' type={t.get('type')} manual={t.get('manual')}"
                      f" -> пересечение с меткой: {hit if hit else 'нет'}")
print("\n--- get-firm: конфиг виджета ---")
if isinstance(wf, dict):
    print(f"  верхние ключи ({len(wf)}): {sorted(wf.keys())}")
    s = json.dumps(wf, ensure_ascii=False)
    print(f"  есть ключ 'tags' в get-firm : {'ДА' if '\"tags\"' in s else 'НЕТ'}")
    for k in ('widget_config','widgetSettings','settings'):
        if k in wf:
            print(f"  {k}: {json.dumps(wf[k], ensure_ascii=False)[:400]}")
PY

log ""
log "### cleanup..."