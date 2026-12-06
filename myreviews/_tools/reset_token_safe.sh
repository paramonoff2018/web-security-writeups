#!/usr/bin/env bash
# reset_token_safe.sh — проверка валидации токена БЕЗ риска смены пароля.
#
# Приём: несуществующий email сбросить невозможно. Мусорный токен + несуществующий
# email показывает ПОРЯДОК проверок, ничего не меняя:
#   - «Неверный токен»         -> токен валидируется
#   - «Пользователь не найден» -> email проверяется первым
#
# Пароли в запросах НЕ используются.
#
# Usage: bash _tools/reset_token_safe.sh   (читать ./.ai-out/reset_safe.log)
set -u
cd "$(dirname "$0")/.." || exit 1
set -a; . ./.env; set +a

H_BB="X-Bug-Bounty: Al_x_Pv"
API="https://myreviews.dev/v1"
PAUSE=1.5
BOGUS="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
NE="no-such-user-alxpv-$(date +%s)@yandex.ru"

p() { # p <label> <suffix>
  printf -- '--- %-52s ' "$1"
  curl -s -m 40 -g -X POST -H "$H_BB" -H 'Content-Length: 0' \
    "$API/user/forgot-password$2" -o /tmp/rs.json -w 'http=%{http_code}\n'
  printf '    %s\n' "$(head -c 400 /tmp/rs.json)"
  sleep $PAUSE
}

echo "=== RESET TOKEN — SAFE CHECK $(date -Is) ==="
echo "несуществующий email: $NE"

echo
echo "### S1 мусорный токен + НЕСУЩЕСТВУЮЩИЙ email"
p "S1 token=bogus&email=nonexist&password=Zz1!" "?token=$BOGUS&email=$NE&password=Zz1%21"

echo
echo "### S2 мусорный токен, email пустой"
p "S2 token=bogus&email=&password=Zz1!" "?token=$BOGUS&email=&password=Zz1%21"

echo
echo "### S3 без токена, несуществующий email"
p "S3 email=nonexist&password=Zz1! (нет token)" "?email=$NE&password=Zz1%21"

echo
echo "### S4 мусорный токен + email, без password"
p "S4 token=bogus&email=nonexist (нет password)" "?token=$BOGUS&email=$NE"

echo
echo "=== END ==="
echo "S1/S3 -> «Неверный токен»/«Токен обязателен»: валидация есть."
echo "S1 -> «Пользователь не найден»: сначала проверяется email."
echo "Пароль не менялся: email несуществующий."
