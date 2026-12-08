#!/usr/bin/env bash
# step14_role_orphan.sh — Шаг 14: записи-сироты add-role (user_id=null).
#
# НАБЛЮДЕНИЕ (из trace):
#   POST user/add-role с UserRole[user_email] -> 200 "Роль добавлена",
#   создаётся запись id=4245/4246 с user_id=null, active=false.
#   user_email = СОБСТВЕННЫЙ email ACC2, который зарегистрирован в системе.
#   Запись НЕ видна ни в role-users владельца, ни в profile.roles приглашённого.
#
# ПОЧЕМУ ЭТО МОЖЕТ БЫТЬ НАХОДКОЙ (а не косметикой):
#   Если приглашаемый пользователь НЕ получает доступ к компаниям владельца,
#   то приглашение — no-op, и это дефект дизайна, но не уязвимость (не в отчёт).
#   Если ЖЕ он получает доступ (data.firm_ids применяется), но запись не видна
#   в UI — это потеря контроля: владелец не может отозвать доступ, которого не видит.
#   Это уже последствие уровня "управление доступом".
#
# Что делаем: создаём одну свежую запись и проверяем ДОСТУП ACC2 к фирме ACC1.
# Используем firm/access (read-only) и firm/index (read-only) — изменяющих нет.
#
# Usage: bash _tools/step14_role_orphan.sh -> _session/_tmp/step14_orphan.txt
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
API="${API_BASE:-https://myreviews.dev/v1}"
OUT="_session/_tmp/step14_orphan.txt"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }

T1="$MR_ACC1_JWT"; T2="$MR_ACC2_JWT"
ACC2_EMAIL="$MR_ACC2_EMAIL"
OWN_FIRM=96978

NEW_ID=""
cleanup(){
  log ""
  log "### CLEANUP"
  if [ -n "$NEW_ID" ]; then
    log "удаляю созданную запись add-role id=$NEW_ID (владелец ACC1)"
    curl -s -m 40 -g -X POST -H "Authorization: Bearer $T1" -H "$H_BB" \
      "$API/user/delete-role?id=$NEW_ID" -o /tmp/cl.json -w 'http=%{http_code} ' | tee -a "$OUT"
    head -c 120 /tmp/cl.json | tee -a "$OUT"; echo | tee -a "$OUT"
    sleep 1
  fi
  log "роли ACC1 в финале:"
  curl -s -m 40 -H "Authorization: Bearer $T1" -H "$H_BB" "$API/user/role-users" -o /tmp/ruf.json
  python3 -c "
import json
d=json.load(open('/tmp/ruf.json'))
for u in (d.get('data') or []):
    for r in (u.get('roles') or []):
        print(f\"    role_id={r.get('id')} user={r.get('user_id')} role={r.get('role_id')} firm_ids={r.get('firm_ids')}\")
" | tee -a "$OUT"
  log "=== END $(date -Is) ==="
}
trap cleanup EXIT

acc_check(){ # acc_check <label> — что видит ACC2 по фирме ACC1
  log "  [$1] ACC2 -> фирма ACC1 ($OWN_FIRM):"
  for lvl in view edit; do
    printf -- '    access level=%-5s ' "$lvl"
    curl -s -m 30 -H "Authorization: Bearer $T2" -H "$H_BB" \
      "$API/firm/access?id=$OWN_FIRM&level=$lvl" -o /tmp/a.json -w 'http=%{http_code} ' | tee -a "$OUT"
    head -c 90 /tmp/a.json | tee -a "$OUT"; echo | tee -a "$OUT"
    sleep 1.2
  done
  printf -- '    firm/index содержит %s? ' "$OWN_FIRM"
  curl -s -m 30 -H "Authorization: Bearer $T2" -H "$H_BB" "$API/firm/index?per-page=50" -o /tmp/fi.json -w 'http=%{http_code} ' | tee -a "$OUT"
  FIRM="$OWN_FIRM" python3 -c "
import json,os
firm=int(os.environ['FIRM'])
d=json.load(open('/tmp/fi.json')); items=d if isinstance(d,list) else (d.get('data') or [])
ids=[]
for it in items:
    if it.get('isGroup'): ids += [f.get('id') for f in (it.get('firms') or [])]
    else: ids.append(it.get('id'))
print('ДА' if firm in ids else f'НЕТ (видит: {ids})')
" | tee -a "$OUT"
  sleep 1.2
}

log "=== STEP14 ROLE ORPHAN $(date -Is) ==="
log "владелец=ACC1(44021) · приглашаемый=ACC2($ACC2_EMAIL) · фирма=$OWN_FIRM"
log "меняющий запрос ровно ОДИН (add-role), дальше только чтение"
log ""
acc_check "ДО приглашения"
log ""
log "### add-role: роль 4 (Наблюдатель), firm_ids=[$OWN_FIRM]"
printf -- '  http='
curl -s -m 50 -g -H "Authorization: Bearer $T1" -H "$H_BB" \
  -F "UserRole[role_id]=4" -F "UserRole[user_email]=$ACC2_EMAIL" \
  -F "UserRole[firm_ids][]=$OWN_FIRM" \
  "$API/user/add-role" -o /tmp/ao.json -w '%{http_code}\n' | tee -a "$OUT"
NEW_ID=$(python3 -c "
import json
try: print((json.load(open('/tmp/ao.json')).get('data') or {}).get('id') or '')
except Exception: print('')
" 2>/dev/null)
python3 -c "
import json
d=json.load(open('/tmp/ao.json'))
print('  тело:', json.dumps(d.get('data'),ensure_ascii=False)[:300])
" | tee -a "$OUT"
log "  созданная запись id=[$NEW_ID]"
sleep 2
log ""
acc_check "ПОСЛЕ приглашения"
log ""
log "### видимость записи"
printf -- '    ACC1 role-users содержит %s? ' "$NEW_ID"
curl -s -m 30 -H "Authorization: Bearer $T1" -H "$H_BB" "$API/user/role-users" -o /tmp/v1.json
NEW="$NEW_ID" python3 -c "
import json,os
n=os.environ['NEW']
d=json.load(open('/tmp/v1.json'))
ids=[str(r.get('id')) for u in (d.get('data') or []) for r in (u.get('roles') or [])]
print('ДА' if n in ids else f'НЕТ (видит: {ids})')
" | tee -a "$OUT"
printf -- '    ACC2 profile.roles непустой? '
curl -s -m 30 -H "Authorization: Bearer $T2" -H "$H_BB" "$API/user/profile" -o /tmp/v2.json
python3 -c "
import json
d=json.load(open('/tmp/v2.json')); r=(d.get('data') or {}).get('roles') or []
print(f'{len(r)} записей', json.dumps(r,ensure_ascii=False)[:200])
" | tee -a "$OUT"
