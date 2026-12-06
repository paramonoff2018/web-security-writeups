#!/usr/bin/env bash
# forgot_pw_probe.sh — Шаг 5 (часть 2): forgot-password.
#
# Что проверяем (2 запроса, только СВОИ email):
#   1) не возвращает ли сервер сам токен восстановления в ответе
#      (утечка токена = прямой ATO любого аккаунта)
#   2) различает ли ответ существующий/несуществующий email (enumeration)
#
# НЕ делаем: подбор токена, смену пароля, перебор email.
# Второй запрос — заведомо несуществующий адрес на нашем же домене.
#
# Usage: bash _tools/forgot_pw_probe.sh   (читать ./.ai-out/forgot_pw.log)
set -u
cd "$(dirname "$0")/.." || exit 1
set -a; . ./.env; set +a

H_BB="X-Bug-Bounty: Al_x_Pv"
API="https://myreviews.dev/v1"
PAUSE=1.5

fp() { # fp <label> <email>
  printf -- '--- %-40s ' "$1"
  curl -s -m 40 -g -X POST -H "$H_BB" -H 'Content-Type: application/json' \
    -d "{\"ForgotPasswordForm\":{\"email\":\"$2\"}}" \
    "$API/user/forgot-password" -o /tmp/fp.json -w 'http=%{http_code} bytes=%{size_download}\n'
  printf '    %s\n' "$(head -c 400 /tmp/fp.json)"
  echo "    [полный ответ сохранён в /tmp/fp_$3.json]"
  cp /tmp/fp.json "/tmp/fp_$3.json"
  sleep $PAUSE
}

echo "=== FORGOT-PASSWORD PROBE $(date -Is) ==="

echo
echo "### 1. Свой существующий email (ACC2)"
fp "ACC2 существующий" "alekparamonoff474@gmail.com" existing

echo
echo "### 2. Несуществующий email (контроль enumeration)"
fp "несуществующий @yandex.ru" "no-such-user-alxpv-$(date +%s)@yandex.ru" nonexisting

echo
echo "### Разбор: есть ли в ответе токен/ссылка"
python3 - <<'PY'
import json, re
for tag in ('existing','nonexisting'):
    try:
        raw = open(f'/tmp/fp_{tag}.json', encoding='utf-8').read()
    except FileNotFoundError:
        print(tag, 'нет файла'); continue
    print(f'--- {tag}: {raw[:300]}')
    low = raw.lower()
    for marker in ('token','reset','code','link','hash','key'):
        if marker in low:
            print(f'    !! содержит "{marker}"')
    m = re.findall(r'[A-Za-z0-9_\-]{20,}', raw)
    if m:
        print(f'    длинные строки-кандидаты: {[x[:12]+"..." for x in m[:5]]}')
PY

echo
echo "=== END ==="
echo "Если ответы на существующий/несуществующий РАЗЛИЧАЮТСЯ -> enumeration (сам по себе вне scope)."
echo "Если в ответе есть токен -> утечка токена восстановления (критично)."
