#!/usr/bin/env bash
# verify_acc2.sh — проверка, что пароль ACC2 в .env рабочий, и что старый JWT жив.
#
# 2 запроса: login (пароль из .env) + /user/profile (JWT из .env).
# Пароль в вывод НЕ печатается — только длина и код ответа.
#
# Usage: bash _tools/verify_acc2.sh   (читать ./.ai-out/verify_acc2.log)
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh

H_BB="X-Bug-Bounty: Al_x_Pv"
API="https://myreviews.dev/v1"
EM="$MR_ACC2_EMAIL"
PW="$MR_ACC2_PASSWORD"
T2="$MR_ACC2_JWT"

echo "=== VERIFY ACC2 $(date -Is) ==="
echo "email: $EM | password len: ${#PW} | jwt len: ${#T2}"

echo
echo "--- 1. login паролем из .env"
code=$(curl -s -m 40 -g -X POST -H "$H_BB" -H 'Content-Type: application/json' \
  -d "{\"LoginForm\":{\"email\":\"$EM\",\"password\":\"$PW\"}}" \
  "$API/user/login" -o /tmp/v1.json -w '%{http_code}')
echo "http=$code"
python3 - <<'PY'
import json
try:
    d = json.load(open('/tmp/v1.json'))
except Exception:
    print('  (не JSON)'); raise SystemExit
msg = d.get('message')
jwt = (d.get('data') or {}).get('jwt') or d.get('jwt')
print('  message:', msg)
print('  jwt получен:', 'да, len=%d' % len(jwt) if jwt else 'нет')
if jwt:
    open('/tmp/acc2_fresh.jwt', 'w').write(jwt)
PY
sleep 1.5

echo
echo "--- 2. старый JWT из .env всё ещё работает?"
code=$(curl -s -m 30 -g -H "Authorization: Bearer $T2" -H "$H_BB" \
  "$API/user/profile" -o /tmp/v2.json -w '%{http_code}')
echo "http=$code $(head -c 160 /tmp/v2.json)"

echo
echo "--- 3. Сравнение: старый JWT vs свежий JWT (совпадают ли)"
python3 - "$T2" <<'PY'
import sys
old = sys.argv[1]
try:
    new = open('/tmp/acc2_fresh.jwt').read().strip()
except FileNotFoundError:
    print('  свежий JWT не получен'); raise SystemExit
print('  идентичны:', old == new)
print('  старый len=%d, свежий len=%d' % (len(old), len(new)))
PY

echo
echo "=== END ==="
echo "Если login = 200 и profile = 200 -> пароль и JWT валидны, можно двигаться к ATO-тесту."