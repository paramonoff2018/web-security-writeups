#!/usr/bin/env bash
# reset_step2_format.sh — где вообще живёт шаг 2 сброса пароля (token+password)?
#
# Факт: ?token=&email=&password= на forgot-password -> 200 «Письмо отправлено»,
# т.е. token/password ИГНОРИРУЮТСЯ, эндпоинт всегда работает как шаг 1.
# Значит либо шаг 2 — другой экшен, либо другой формат тела.
#
# Проверяем форматы на forgot-password (мусорный токен, свой email, пароль-маркер):
#   F1 плоский JSON, F2 JSON c обёрткой, F3 form-urlencoded, F4 multipart
# Дополнительно — вероятные альтернативные пути шага 2 (только OPTIONS/GET, без записи).
#
# Пароль-маркер Zz9! — заведомо невалидный; если применится, фиксируем и откатываем.
#
# Usage: bash _tools/reset_step2_format.sh   (читать ./.ai-out/reset_step2.log)
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh

H_BB="X-Bug-Bounty: Al_x_Pv"
API="https://myreviews.dev/v1"
EM="$MR_ACC2_EMAIL"
BOGUS="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
MK="Zz9!"
PAUSE=1.8

echo "=== RESET STEP2 FORMAT $(date -Is) ==="
echo "email: $EM  (свой), пароль-маркер: $MK"

echo
echo "--- F1 плоский JSON {token,email,password}"
curl -s -m 40 -g -X POST -H "$H_BB" -H 'Content-Type: application/json' \
  -d "{\"token\":\"$BOGUS\",\"email\":\"$EM\",\"password\":\"$MK\"}" \
  "$API/user/forgot-password" -o /tmp/s2a.json -w 'http=%{http_code}\n'
printf '    %s\n' "$(head -c 300 /tmp/s2a.json)"; sleep $PAUSE

echo
echo "--- F2 JSON с обёрткой ForgotPasswordForm"
curl -s -m 40 -g -X POST -H "$H_BB" -H 'Content-Type: application/json' \
  -d "{\"ForgotPasswordForm\":{\"token\":\"$BOGUS\",\"email\":\"$EM\",\"password\":\"$MK\"}}" \
  "$API/user/forgot-password" -o /tmp/s2b.json -w 'http=%{http_code}\n'
printf '    %s\n' "$(head -c 300 /tmp/s2b.json)"; sleep $PAUSE

echo
echo "--- F3 form-urlencoded"
curl -s -m 40 -g -X POST -H "$H_BB" -H 'Content-Type: application/x-www-form-urlencoded' \
  --data-urlencode "token=$BOGUS" --data-urlencode "email=$EM" --data-urlencode "password=$MK" \
  "$API/user/forgot-password" -o /tmp/s2c.json -w 'http=%{http_code}\n'
printf '    %s\n' "$(head -c 300 /tmp/s2c.json)"; sleep $PAUSE

echo
echo "--- F4 multipart"
curl -s -m 40 -g -X POST -H "$H_BB" \
  -F "token=$BOGUS" -F "email=$EM" -F "password=$MK" \
  "$API/user/forgot-password" -o /tmp/s2d.json -w 'http=%{http_code}\n'
printf '    %s\n' "$(head -c 300 /tmp/s2d.json)"; sleep $PAUSE

echo
echo "### Проверка, не применился ли маркер (логин маркером)"
code=$(curl -s -m 40 -g -X POST -H "$H_BB" -H 'Content-Type: application/json' \
  -d "{\"LoginForm\":{\"email\":\"$EM\",\"password\":\"$MK\"}}" "$API/user/login" -o /tmp/s2l.json -w '%{http_code}')
echo "    login marker http=$code $(head -c 120 /tmp/s2l.json)"

echo
echo "### Альтернативные пути шага 2 (только чтение метода, без записи)"
for path in "/user/reset-password" "/user/set-password" "/user/forgot-password/step2" "/user/password-reset"; do
  printf -- '--- OPTIONS %-32s ' "$path"
  curl -s -m 20 -g -X OPTIONS -H "$H_BB" "$API$path" -o /tmp/s2o.json -w 'http=%{http_code}\n'
  printf '    %s\n' "$(head -c 150 /tmp/s2o.json)"
  sleep $PAUSE
done

echo
echo "=== END ==="
echo "Признак шага 2: ответ отличается от «Письмо с инструкциями отправлено»"
echo "(например «Пароль изменён» / «Неверный токен»)."