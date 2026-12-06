#!/usr/bin/env bash
# preflight_acc2.sh — контроль состояния ACC2 перед ATO-тестом. Ничего не меняет.
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh
H_BB="X-Bug-Bounty: Al_x_Pv"
API="${API_BASE:-https://myreviews.dev/v1}"
EM="$MR_ACC2_EMAIL"
OUT="_session/_tmp/preflight.txt"
mkdir -p _session/_tmp
: > "$OUT"

try_login() { # try_login <label> <pass>  -> код + первые символы ответа (без секретов)
  local label="$1" pass="$2" code
  code=$(curl -s -m 40 -g -X POST -H "$H_BB" -H 'Content-Type: application/json' \
    --data-binary @- "$API/user/login" -o /tmp/pf_l.json -w '%{http_code}' <<JSON
{"LoginForm":{"email":"$EM","password":"$pass"}}
JSON
)
  # маскируем jwt в выводе
  local body
  body=$(python3 - <<'PY' /tmp/pf_l.json
import json,sys
try:
    d=json.load(open(sys.argv[1]))
except Exception:
    print("(не JSON)"); raise SystemExit
if isinstance(d,dict):
    data=d.get('data')
    if isinstance(data,dict) and data.get('jwt'):
        d['data']['jwt']='<JWT:'+str(len(data['jwt']))+'ch>'
    print(json.dumps(d,ensure_ascii=False)[:220])
PY
)
  printf 'login %-18s http=%-4s %s\n' "$label" "$code" "$body" | tee -a "$OUT"
  sleep 2
}
echo "=== PREFLIGHT $(date -Is) ===" | tee -a "$OUT"
echo "host=$API email=$EM" | tee -a "$OUT"
try_login "env_password" "$MR_ACC2_PASSWORD" | tail -n1 >/dev/null
try_login "marker_Zz9" 'Zz9!xQ7' | tail -n1 >/dev/null

# JWT: декодируем только claims (без подписи)
python3 - "$MR_ACC2_JWT" >> "$OUT" 2>&1 <<'PY'
import base64,json,sys,time
t=sys.argv[1]; p=t.split('.')
if len(p)!=3: print("JWT: неверный формат"); raise SystemExit
def d(s): return json.loads(base64.urlsafe_b64decode(s+'='*(-len(s)%4)))
c=d(p[1]); now=int(time.time())
print("JWT claims:", {k:c.get(k) for k in ('iat','nbf','exp','iss','aud')})
print("JWT data:", c.get('data'))
print("JWT exp in days: %.1f" % ((c.get('exp',0)-now)/86400) if c.get('exp') else "n/a")
PY
cat "$OUT"
