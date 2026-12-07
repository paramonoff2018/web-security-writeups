#!/usr/bin/env bash
# step8_create_parent_id.sh — Шаг 8: есть ли проверка parent_id в firm/CREATE?
#
# ФАКТ (шаг 8, update): firm/update с ЧУЖИМ parent_id ->
#   400 "Вы не можете подчинять компанию компании другого пользователя!"
#   => в ветке UPDATE проверка владельца группы ЕСТЬ.
#
# ВОПРОС: create — отдельный экшен. Проверка там продублирована?
#   Если НЕТ: создаю свою фирму с parent_id = ГРУППА ACC2 (97072)
#   -> в кабинете ACC2 появляется чужая фирма-«ребёнок» (эффект на чужом объекте).
#
# Схема (1 изменяющий запрос + чтение):
#   1) POST firm/create с parent_id=97072 (чужая группа)
#   2) firm/list под ACC1: появилась ли фирма и с каким parent_id
#   3) firm/list под ACC2: ВИДИТ ЛИ ACC2 мою фирму в своей группе  <-- эффект
#   4) ROLLBACK: firm/delete?id=<созданная> (свой объект, создан этим же скриптом)
# Usage: bash _tools/step8_create_parent_id.sh
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
API="${API_BASE:-https://myreviews.dev/v1}"
J1="${MR_ACC1_JWT:-}"; J2="${MR_ACC2_JWT:-}"
FOREIGN_GROUP=97072
OUT="_session/_tmp/step8_create_parent.txt"; W=/tmp/mr8c2; rm -rf "$W"; mkdir -p "$W"; : > "$OUT"
NEW_ID=""
log(){ echo "$@" | tee -a "$OUT"; }
[ -z "$J1" ] && { echo "no acc1 jwt" >&2; exit 1; }

rollback(){
  if [ -n "$NEW_ID" ]; then
    log ""
    log "!!! ROLLBACK $(date -Is): удаляю СВОЮ тестовую фирму id=$NEW_ID"
    curl -s -m 40 -H "Authorization: Bearer $J1" -H "$H_BB" \
      "$API/firm/delete?id=$NEW_ID" -o "$W/del.json" -w 'http=%{http_code}\n' | tee -a "$OUT"
    log "  body=$(head -c 200 "$W/del.json")"
    sleep 2
    curl -s -m 30 -H "Authorization: Bearer $J1" -H "$H_BB" \
      "$API/firm/list?page=1&per-page=20" -o "$W/final1.json"
    python3 - "$W/final1.json" "$NEW_ID" <<'PY' 2>&1 | tee -a "$OUT"
import json, sys
d = json.load(open(sys.argv[1], encoding='utf-8', errors='replace'))
items = d if isinstance(d, list) else (d.get('data') or [])
ids = [it.get('id') for it in items if isinstance(it, dict)]
print(f"  ACC1 фирмы после удаления: {ids} (удалённой {sys.argv[2]} быть не должно)")
PY
  else
    log ""
    log "ROLLBACK не требуется: фирма не создана"
  fi
}
trap rollback EXIT

log "=== STEP8 CREATE + FOREIGN parent_id $(date -Is) ==="
log "чужая группа = $FOREIGN_GROUP (ACC2)"

# --- сколько фирм у ACC1 до ---
curl -s -m 30 -H "Authorization: Bearer $J1" -H "$H_BB" \
  "$API/firm/list?page=1&per-page=50" -o "$W/before1.json"
python3 - "$W/before1.json" <<'PY' 2>&1 | tee -a "$OUT"
import json, sys
d = json.load(open(sys.argv[1], encoding='utf-8', errors='replace'))
items = d if isinstance(d, list) else (d.get('data') or [])
print(f"ACC1 фирм ДО: {[it.get('id') for it in items if isinstance(it, dict)]}")
PY
sleep 3

# --- 1. создание с чужим parent_id ---
TS=$(date '+%F %T')
log ""
log "--- 1. POST firm/create с parent_id=$FOREIGN_GROUP ---"
code=$(curl -s -m 60 -H "Authorization: Bearer $J1" -H "$H_BB" \
  -F "Firm[name]=Step8 parent test $TS" \
  -F "Firm[address]=test address" \
  -F "Firm[type]=5" \
  -F "Firm[parent_id]=$FOREIGN_GROUP" \
  "$API/firm/create" -o "$W/create.json" -w '%{http_code}')
log "http=$code body=$(head -c 400 "$W/create.json")"

NEW_ID=$(python3 -c "
import json,sys
try:
    d=json.load(open('$W/create.json'))
except Exception:
    print(''); raise SystemExit
for k in ('id',):
    v=d.get(k)
    if v: print(v); raise SystemExit
dd=d.get('data') or {}
if isinstance(dd,dict) and dd.get('id'): print(dd['id'])
" 2>/dev/null)
log "new firm id=$NEW_ID"
sleep 3

if [ -z "$NEW_ID" ]; then
  log ""
  log "ВЫВОД: фирма не создана -> проверка parent_id есть и в create (или отказ по другой причине — см. body)"
  trap - EXIT
  log "=== END $(date -Is) ==="
  exit 0
fi

# --- 2. где оказалась моя фирма ---
curl -s -m 30 -H "Authorization: Bearer $J1" -H "$H_BB" \
  "$API/firm/list?page=1&per-page=50" -o "$W/after1.json"
log ""
log "--- 2. firm/list ACC1 после создания ---"
python3 - "$W/after1.json" "$NEW_ID" <<'PY' 2>&1 | tee -a "$OUT"
import json, sys
d = json.load(open(sys.argv[1], encoding='utf-8', errors='replace'))
items = d if isinstance(d, list) else (d.get('data') or [])
new = sys.argv[2]
for it in items:
    if not isinstance(it, dict):
        continue
    mark = '  <== МОЯ НОВАЯ' if str(it.get('id')) == new else ''
    print(f"  id={it.get('id')} parent_id={it.get('parent_id')!r} name={it.get('name')!r}{mark}")
    for s in (it.get('firms') or []):
        if isinstance(s, dict):
            m2 = '  <== МОЯ НОВАЯ' if str(s.get('id')) == new else ''
            print(f"     └ child id={s.get('id')} parent_id={s.get('parent_id')!r} name={s.get('name')!r}{m2}")
PY
sleep 3

# --- 3. ЭФФЕКТ: видит ли ACC2 мою фирму ---
curl -s -m 30 -H "Authorization: Bearer $J2" -H "$H_BB" \
  "$API/firm/list?page=1&per-page=50" -o "$W/after2.json"
log ""
log "--- 3. firm/list ACC2 (видит ли ЧУЖУЮ фирму в своей группе) ---"
python3 - "$W/after2.json" "$NEW_ID" <<'PY' 2>&1 | tee -a "$OUT"
import json, sys
d = json.load(open(sys.argv[1], encoding='utf-8', errors='replace'))
items = d if isinstance(d, list) else (d.get('data') or [])
new = sys.argv[2]
found = False
for it in items:
    if not isinstance(it, dict):
        continue
    print(f"  id={it.get('id')} parent_id={it.get('parent_id')!r} name={it.get('name')!r}")
    for s in (it.get('firms') or []):
        if isinstance(s, dict):
            m = ''
            if str(s.get('id')) == new:
                m = '   <<< ЧУЖАЯ ФИРМА ACC1 В ГРУППЕ ACC2'; found = True
            print(f"     └ child id={s.get('id')} parent_id={s.get('parent_id')!r} name={s.get('name')!r}{m}")
if found:
    print("\n  РЕЗУЛЬТАТ: ЭФФЕКТ ПОДТВЕРЖДЁН — ACC2 видит фирму ACC1 в своей группе")
else:
    print("\n  РЕЗУЛЬТАТ: эффекта нет — чужая фирма в группе ACC2 не появилась")
PY

log ""
log "=== END $(date -Is) ==="