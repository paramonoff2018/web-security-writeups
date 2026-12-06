#!/usr/bin/env bash
# reset_step2_mixed.sh — email в query + token/password в теле (непроверенная комбинация).
#
# Установлено: forgot-password читает email ТОЛЬКО из query (все варианты тела -> 400).
# Но token/password в query игнорируются (ответ шага 1). Осталась комбинация:
#   ?email=<свой>  +  тело с token/password
#
# Пароль-маркер Zz9! — заведомо невалидный. После каждой попытки проверяем логин маркером.
#
# Usage: bash _tools/reset_step2_mixed.sh   (читать ./.ai-out/reset_mixed.log)
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh

H_BB="X-Bug-Bounty: Al_x_Pv"
API="https://myreviews.dev/v1"
EM="$MR_ACC2_EMAIL"
BOGUS="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
MK="Zz9!"
PAUSE=1.8

chk() {
  local code
  code=$(curl -s -m 40 -g -X POST -H "$H_BB" -H 'Content-Type: application/json' \
    -d "{\"LoginForm\":{\"email\":\"$EM\",\"password\":\"$MK\"}}" "$API/user/login" -o /tmp/rm_l.json -w '%{http_code}')
  echo "    login marker http=$code $(head -c 100 /tmp/rm_l.json | tr -d '\n')"
  sleep $PAUSE
}

echo "=== RESET STEP2 MIXED $(date -Is) ==="

echo
echo "--- M1 ?email + JSON {token,password}"
curl -s -m 40 -g -X POST -H "$H_BB" -H 'Content-Type: application/json' \
  -d "{\"token\":\"$BOGUS\",\"password\":\"$MK\"}" \
  "$API/user/forgot-password?email=$EM" -o /tmp/m1.json -w 'http=%{http_code}\n'
printf '    %s\n' "$(head -c 300 /tmp/m1.json)"; sleep $PAUSE

echo
echo "--- M2 ?email + JSON {ForgotPasswordForm:{token,password}}"
curl -s -m 40 -g -X POST -H "$H_BB" -H 'Content-Type: application/json' \
  -d "{\"ForgotPasswordForm\":{\"token\":\"$BOGUS\",\"password\":\"$MK\"}}" \
  "$API/user/forgot-password?email=$EM" -o /tmp/m2.json -w 'http=%{http_code}\n'
printf '    %s\n' "$(head -c 300 /tmp/m2.json)"; sleep $PAUSE

echo
echo "--- M3 ?email + form-urlencoded token&password"
curl -s -m 40 -g -X POST -H "$H_BB" -H 'Content-Type: application/x-www-form-urlencoded' \
  --data-urlencode "token=$BOGUS" --data-urlencode "password=$MK" \
  "$API/user/forgot-password?email=$EM" -o /tmp/m3.json -w 'http=%{http_code}\n'
printf '    %s\n' "$(head -c 300 /tmp/m3.json)"; sleep $PAUSE

echo
echo "--- M4 ?email&token, password в теле"
curl -s -m 40 -g -X POST -H "$H_BB" -H 'Content-Type: application/json' \
  -d "{\"password\":\"$MK\"}" \
  "$API/user/forgot-password?email=$EM&token=$BOGUS" -o /tmp/m4.json -w 'http=%{http_code}\n'
printf '    %s\n' "$(head -c 300 /tmp/m4.json)"; sleep $PAUSE

echo
echo "### Контроль: применился ли маркер Zz9!"
chk

echo
echo "=== END ==="
echo "Если M1-M4 все = «Письмо с инструкциями отправлено» -> шаг 2 через этот экшен недостижим."
echo "Тогда единственный путь проверки токена — реальная ссылка из письма (нужен доступ к почте)."