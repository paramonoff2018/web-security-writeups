#!/usr/bin/env bash
# widget_public_fields_control.sh — Шаг 12.3: КОНТРОЛЬ полей публичного отзыва.
#
# Зачем: все свои отзывы hidden=true -> widget/get-reviews отдаёт []. Без непустого
# публичного ответа нельзя узнать, какие поля отзыв отдаёт ПУБЛИЧНО (главный риск: phone/email).
#
# Что делает (всё на СВОЕЙ фирме 96978, свой отзыв 13386107):
#   1. снимает hidden/spam у одного своего отзыва (публикует его на СВОЕЙ карточке)
#   2. GET widget/get-reviews/96978 -> полный список полей
#   3. GET widget/get-firm/96978   -> проверка reviews
#   4. ГАРАНТИРОВАННЫЙ откат (trap) -> вернуть hidden/spam даже при ошибке/обрыве
#
# Безопасно: свои объекты, откат встроен, 1 отзыв, безобидный текст.
# Usage: bash _tools/widget_public_fields_control.sh
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
API="${API_BASE:-https://myreviews.dev/v1}"
JWT="${MR_ACC1_JWT:-}"
OUT="_session/_tmp/widget_public_fields.txt"; W=/tmp/mrwpc; rm -rf "$W"; mkdir -p "$W"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }

RID=13386107
FIRM=96978

sw() { curl -s -m 30 -g -H "Authorization: Bearer $JWT" -H "$H_BB" \
        "$API/review/$1" -o /dev/null -w '%{http_code}'; sleep 2; }

# --- ГАРАНТИРОВАННЫЙ ОТКАТ ---
ROLLED=0
rollback() {
  [ "$ROLLED" = "1" ] && return
  ROLLED=1
  log ""
  log "### ОТКАТ (возврат hidden/spam) $(date -Is)"
  log "    hidden-switch?id=$RID -> $(sw "hidden-switch?id=$RID")"
  log "    spam-switch?id=$RID   -> $(sw "spam-switch?id=$RID")"
}
trap 'rollback' EXIT INT TERM

log "=== PUBLIC FIELDS CONTROL $(date -Is) ==="
log "Свой отзыв: $RID · своя фирма: $FIRM"
log ""

# --- 0. состояние ДО ---
log "### [0] состояние ДО"
curl -s -m 30 -g -H "Authorization: Bearer $JWT" -H "$H_BB" \
  "$API/review/index?firm_id=$FIRM&per-page=50" -o "$W/before.json" -w '    http=%{http_code}\n' | tee -a "$OUT"
python3 - "$W/before.json" "$RID" >> "$OUT" 2>&1 <<'PY'
import json,sys
d=json.load(open(sys.argv[1],encoding='utf-8')); rid=int(sys.argv[2])
items=d if isinstance(d,list) else (d.get('data') or [])
for r in items:
    if isinstance(r,dict) and r.get('id')==rid:
        print(f"    review {rid}: hidden={r.get('hidden')} spam={r.get('is_spam')}")
PY
log ""

# --- 1. публикуем свой отзыв (снимаем hidden + spam) ---
log "### [1] публикуем свой отзыв $RID"
log "    spam-switch   -> $(sw "spam-switch?id=$RID")"
log "    hidden-switch -> $(sw "hidden-switch?id=$RID")"
sleep 3

# --- 2. публичный ответ БЕЗ авторизации ---
log ""
log "### [2] GET /widget/get-reviews/$FIRM  (без JWT)"
code=$(curl -s -m 30 -g -H "$H_BB" "$API/widget/get-reviews/$FIRM" -o "$W/wr.json" -w '%{http_code}')
log "    http=$code size=$(wc -c < "$W/wr.json")"
sleep 3

# --- 3. публичный get-firm ---
log ""
log "### [3] GET /widget/get-firm/$FIRM  (без JWT)"
code2=$(curl -s -m 30 -g -H "$H_BB" "$API/widget/get-firm/$FIRM" -o "$W/wf.json" -w '%{http_code}')
log "    http=$code2 size=$(wc -c < "$W/wf.json")"

# --- 4. РАЗБОР: какие поля публичны ---
log ""
log "=== РАЗБОР ПУБЛИЧНЫХ ПОЛЕЙ ==="
python3 - "$W" "$RID" <<'PY' | tee -a "$OUT"
import json, os, sys
W, rid = sys.argv[1], int(sys.argv[2])

def load(n):
    try: return json.load(open(os.path.join(W,n),encoding='utf-8'))
    except Exception as e: return {'__err__':str(e)}

wr, wf = load('wr.json'), load('wf.json')
pub = wr if isinstance(wr,list) else (wr.get('data') or [])

print(f"### Публичных отзывов получено: {len(pub)}")
for r in pub:
    if not isinstance(r,dict): continue
    print(f"\n  id={r.get('id')}")
    print(f"  ВСЕ ключи ({len(r)}): {sorted(r.keys())}")

# --- самое важное: чувствительные поля ---
print("\n### ПРОВЕРКА ЧУВСТВИТЕЛЬНЫХ ПОЛЕЙ (что НЕ должно быть публично)")
SENS = {
    'phone':'телефон автора', 'email':'email автора',
    'telegram_chat_id':'адресат уведомлений', 'chat_id':'адресат уведомлений',
    'token':'токен', 'secret':'секрет', 'api_key':'API-ключ',
    'webhook':'webhook', 'hidden':'флаг скрытия', 'is_spam':'флаг спама',
    'is_delete':'флаг удаления', 'reviewComplain':'жалоба', 'tags':'внутренние теги',
    'status':'внутренний статус', 'user_id':'id пользователя',
}
found = []
for r in pub:
    if not isinstance(r,dict): continue
    for k in r.keys():
        if k in SENS:
            v = r.get(k)
            found.append((k, SENS[k], repr(v)[:70]))
if found:
    for k, why, v in found:
        print(f"  !! {k} ({why}) = {v}")
else:
    print("  чувствительных полей в публичном ответе НЕТ")

print(f"\n### get-firm: reviews = {len(wf.get('reviews') or []) if isinstance(wf,dict) else 'n/a'}")
if isinstance(wf,dict):
    print(f"    counts = {json.dumps(wf.get('counts'),ensure_ascii=False)}")
    print(f"    ratings = {json.dumps(wf.get('ratings'),ensure_ascii=False)}")
PY

log ""
log "### откат выполняется..."