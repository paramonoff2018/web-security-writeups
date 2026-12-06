#!/usr/bin/env bash
# forgot_pw_formats.sh — подбор формата тела для forgot-password.
# Yii2-обёртка не сработала -> пробуем плоский JSON, form-urlencoded, query.
# Только СВОЙ email. 4 запроса.
#
# Usage: bash _tools/forgot_pw_formats.sh   (читать ./.ai-out/forgot_fmt.log)
set -u
cd "$(dirname "$0")/.." || exit 1
set -a; . ./.env; set +a

H_BB="X-Bug-Bounty: Al_x_Pv"
API="https://myreviews.dev/v1"
EM="alekparamonoff474@gmail.com"
PAUSE=1.5

echo "=== FORGOT-PASSWORD FORMATS $(date -Is) ==="

echo
echo "--- F1 плоский JSON {email}"
curl -s -m 40 -g -X POST -H "$H_BB" -H 'Content-Type: application/json' \
  -d "{\"email\":\"$EM\"}" "$API/user/forgot-password" -o /tmp/ff1.json -w 'http=%{http_code}\n'
cat /tmp/ff1.json; echo; sleep $PAUSE

echo
echo "--- F2 form-urlencoded email"
curl -s -m 40 -g -X POST -H "$H_BB" -H 'Content-Type: application/x-www-form-urlencoded' \
  --data-urlencode "email=$EM" "$API/user/forgot-password" -o /tmp/ff2.json -w 'http=%{http_code}\n'
cat /tmp/ff2.json; echo; sleep $PAUSE

echo
echo "--- F3 query ?email=, пустое тело"
curl -s -m 40 -g -X POST -H "$H_BB" -H 'Content-Length: 0' \
  "$API/user/forgot-password?email=$EM" -o /tmp/ff3.json -w 'http=%{http_code}\n'
cat /tmp/ff3.json; echo; sleep $PAUSE

echo
echo "--- F4 GET ?email= (проверка, что метод вообще POST)"
curl -s -m 40 -g -H "$H_BB" "$API/user/forgot-password?email=$EM" -o /tmp/ff4.json -w 'http=%{http_code}\n'
cat /tmp/ff4.json; echo

echo
echo "=== END ==="
echo "Ответ без 400 «Отсутствуют параметры» = формат найден."
