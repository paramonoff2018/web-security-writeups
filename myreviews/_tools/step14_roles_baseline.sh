#!/usr/bin/env bash
# step14_roles_baseline.sh — Шаг 14, фаза 0: READ-ONLY снимок ролей/команд.
#
# Гипотеза (из бандла): UserRole[firm_ids][] — скоуп роли по фирмам, null = "Все компании".
# add-role принимает user_email ИЛИ ?userId=, т.е. канал "выдать роль другому пользователю".
# Клиентский фильтр скрывает только owner_id==ты и role_id==1 — сервер может не проверять.
#
# Здесь НИЧЕГО не меняем: 6 GET, чтобы понять форму данных и найти id ролей для следующей фазы.
# Usage: bash _tools/step14_roles_baseline.sh -> _session/_tmp/step14_base.txt
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
API="${API_BASE:-https://myreviews.dev/v1}"
OUT="_session/_tmp/step14_base.txt"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }

T1="$MR_ACC1_JWT"; T2="$MR_ACC2_JWT"

show(){ # show <label> <token> <path>
  local lab="$1" tok="$2" path="$3"
  printf -- '--- %-32s ' "$lab"
  curl -s -m 40 -g -H "Authorization: Bearer $tok" -H "$H_BB" "$API/$path" \
    -o /tmp/rb.json -w 'http=%{http_code} bytes=%{size_download}\n' | tee -a "$OUT"
  python3 - <<'PY' | tee -a "$OUT"
import json
raw=open('/tmp/rb.json',encoding='utf-8',errors='replace').read()
try: d=json.loads(raw)
except Exception: print("    RAW:",raw[:200]); raise SystemExit
data = d.get('data') if isinstance(d,dict) else d
print("    message:", str(d.get('message'))[:80] if isinstance(d,dict) else '-')
if isinstance(data,list):
    print(f"    list[{len(data)}]")
    for it in data[:8]:
        if isinstance(it,dict):
            keep={k:it.get(k) for k in ('id','role_id','owner_id','firm_ids','active','user_id','email','name') if k in it}
            print("    ", keep if keep else sorted(it.keys())[:12])
else:
    print("    data:", str(data)[:400])
PY
  sleep 1.5
}

log "=== STEP14 ROLES BASELINE $(date -Is) ==="
log ""
log "### ЧТО ЕСТЬ У КАЖДОГО (read-only)"
show "ACC1 user/roles"        "$T1" "user/roles"
show "ACC1 user/role-users"   "$T1" "user/role-users"
show "ACC2 user/roles"        "$T2" "user/roles"
show "ACC2 user/role-users"   "$T2" "user/role-users"
log ""
log "### ПРОФИЛЬ: какие роли видит сам пользователь (поле roles)"
show "ACC1 user/profile"      "$T1" "user/profile"
show "ACC2 user/profile"      "$T2" "user/profile"
log ""
log "=== END $(date -Is) ==="
