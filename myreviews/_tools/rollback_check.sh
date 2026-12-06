#!/usr/bin/env bash
# rollback_check.sh — Шаг 5.0 (контроль): путь отката существует?
# Ничего не меняет по сути: update-password old->old.
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh
H_BB="X-Bug-Bounty: Al_x_Pv"
API="${API_BASE:-https://myreviews.dev/v1}"
EM="$MR_ACC2_EMAIL"; PW="$MR_ACC2_PASSWORD"; T2="$MR_ACC2_JWT"
OUT="_session/_tmp/rollback_check.txt"; mkdir -p _session/_tmp; : > "$OUT"

mask() { python3 - "$1" <<'PY'
import json,sys
try: d=json.load(open(sys.argv[1]))
except Exception: print("(не JSON)"); raise SystemExit
if isinstance(d,dict):
    v=d.get('data')
    if isinstance(v,dict) and v.get('jwt'): d['data']['jwt']='<JWT:%dch>'%len(v['jwt'])
print(json.dumps(d,ensure_ascii=False)[:260])
PY
}

echo "=== ROLLBACK CHECK $(date -Is) ===" | tee -a "$OUT"

printf -- '--- %-34s ' "login old (контроль)" | tee -a "$OUT"
curl -s -m 40 -g -X POST -H "$H_BB" -H 'Content-Type: application/json' \
  --data-binary "{\"LoginForm\":{\"email\":\"$EM\",\"password\":\"$PW\"}}" \
  "$API/user/login" -o /tmp/rb_l1.json -w 'http=%{http_code} ' | tee -a "$OUT"
mask /tmp/rb_l1.json | tee -a "$OUT"
sleep 2

printf -- '--- %-34s ' "update-password old->old (JWT)" | tee -a "$OUT"
curl -s -m 40 -g -X POST -H "Authorization: Bearer $T2" -H "$H_BB" \
  -F "UpdatePasswordForm[old_password]=$PW" \
  -F "UpdatePasswordForm[password]=$PW" \
  -F "UpdatePasswordForm[password_confirm]=$PW" \
  "$API/user/update-password" -o /tmp/rb_up.json -w 'http=%{http_code} ' | tee -a "$OUT"
mask /tmp/rb_up.json | tee -a "$OUT"
sleep 2

printf -- '--- %-34s ' "login old (после отката)" | tee -a "$OUT"
curl -s -m 40 -g -X POST -H "$H_BB" -H 'Content-Type: application/json' \
  --data-binary "{\"LoginForm\":{\"email\":\"$EM\",\"password\":\"$PW\"}}" \
  "$API/user/login" -o /tmp/rb_l2.json -w 'http=%{http_code} ' | tee -a "$OUT"
mask /tmp/rb_l2.json | tee -a "$OUT"

echo | tee -a "$OUT"
echo "ВЫВОД: откат доступен, если update-password = 200 и оба login = 200." | tee -a "$OUT"
