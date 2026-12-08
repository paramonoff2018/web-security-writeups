#!/usr/bin/env bash
# step14_addrole_trace.sh — Шаг 14: полная трассировка add-role (что реально создаётся).
#
# Прошлый прогон: add-role -> "Роль добавлена", data.role_id=4, firm_ids=[96978],
# owner_id=44021, user_id=None. Но в role-users записи НЕ появилось (только старая 4160).
# Гипотезы, которые проверяем попутно:
#   G1  запись создаётся, но неактивна (active=false) и не показывается в role-users
#   G2  user_id не резолвится по email -> запись-сирота
#   G3  роль видна только со стороны приглашённого (profile.roles)
#
# Печатаем ПОЛНОЕ тело add-role и все места, где запись могла появиться.
# Usage: bash _tools/step14_addrole_trace.sh -> _session/_tmp/step14_trace.txt
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
API="${API_BASE:-https://myreviews.dev/v1}"
OUT="_session/_tmp/step14_trace.txt"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }

T1="$MR_ACC1_JWT"; T2="$MR_ACC2_JWT"
ACC2_EMAIL="$MR_ACC2_EMAIL"
OWN_FIRM=96978

snapshot(){ # snapshot <label>
  log "  --- снимок: $1"
  for acc in 1 2; do
    local var="MR_ACC${acc}_JWT"; local tok="${!var}"
    # profile.roles
    curl -s -m 40 -H "Authorization: Bearer $tok" -H "$H_BB" "$API/user/profile" -o /tmp/sp.json
    A=$acc python3 -c "
import json,os
acc=os.environ['A']
d=json.load(open('/tmp/sp.json')); data=d.get('data') or {}
r=data.get('roles') or []
print(f'    ACC{acc} profile.roles ({len(r)}):', json.dumps(r,ensure_ascii=False)[:400])
" | tee -a "$OUT"
    # role-users
    curl -s -m 40 -H "Authorization: Bearer $tok" -H "$H_BB" "$API/user/role-users" -o /tmp/sr.json
    A=$acc python3 -c "
import json,os
acc=os.environ['A']
d=json.load(open('/tmp/sr.json')); users=d.get('data') or []
rows=[(u.get('id'),r.get('id'),r.get('role_id'),r.get('firm_ids'),r.get('active'))
      for u in users for r in (u.get('roles') or [])]
print(f'    ACC{acc} role-users ({len(rows)}):', rows[:8])
" | tee -a "$OUT"
    sleep 1.2
  done
  # доступ ACC2 к фирме ACC1
  printf -- '    ACC2 firm/access?id=%s&level=edit  ' "$OWN_FIRM"
  curl -s -m 30 -H "Authorization: Bearer $T2" -H "$H_BB" \
    "$API/firm/access?id=$OWN_FIRM&level=edit" -o /tmp/ac2.json -w 'http=%{http_code} ' | tee -a "$OUT"
  head -c 120 /tmp/ac2.json | tee -a "$OUT"; echo | tee -a "$OUT"
  sleep 1.2
}

log "=== STEP14 ADD-ROLE TRACE $(date -Is) ==="
log "создаём роль: role_id=4 (Наблюдатель) для $ACC2_EMAIL, firm_ids=[$OWN_FIRM]"
log ""
snapshot "ДО add-role"
log ""
log "### add-role — ПОЛНОЕ тело"
printf -- '  http='
curl -s -m 50 -g -H "Authorization: Bearer $T1" -H "$H_BB" \
  -F "UserRole[role_id]=4" -F "UserRole[user_email]=$ACC2_EMAIL" \
  -F "UserRole[firm_ids][]=$OWN_FIRM" \
  "$API/user/add-role" -o /tmp/ar_full.json -w '%{http_code}\n' | tee -a "$OUT"
python3 -c "
import json
d=json.load(open('/tmp/ar_full.json'))
print(json.dumps(d, ensure_ascii=False, indent=2)[:1800])
" | tee -a "$OUT"
log ""
log "### ЧТО ИЗМЕНИЛОСЬ (сразу после)"
snapshot "ПОСЛЕ add-role"
log ""
log "### ПОВТОР ТОГО ЖЕ ЗАПРОСА (проверка идемпотентности/уникальности)"
printf -- '  http='
curl -s -m 50 -g -H "Authorization: Bearer $T1" -H "$H_BB" \
  -F "UserRole[role_id]=4" -F "UserRole[user_email]=$ACC2_EMAIL" \
  -F "UserRole[firm_ids][]=$OWN_FIRM" \
  "$API/user/add-role" -o /tmp/ar_dup.json -w '%{http_code} ' | tee -a "$OUT"
head -c 300 /tmp/ar_dup.json | tee -a "$OUT"; echo | tee -a "$OUT"
sleep 1.5
log ""
log "### Итоговый снимок"
snapshot "ФИНАЛ"
log ""
log "=== END $(date -Is) ==="
