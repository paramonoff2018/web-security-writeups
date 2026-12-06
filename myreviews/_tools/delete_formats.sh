#!/usr/bin/env bash
# delete_formats.sh — Шаг 3.1: подбор фактического формата тела delete-tag / delete-answer.
#
# Работаем ТОЛЬКО на своих объектах ACC2:
#   tag_id=47862903    (тег на своём отзыве 13386108, фирма 97071)
#   answer_id=3364611  (ответ на своём отзыве 13386108)
# После каждого варианта проверяем, жив ли объект — чтобы понять, сработал ли вызов.
#
# Форматы: form-urlencoded, плоский JSON, JSON с обёрткой модели, query без тела.
# 1 RPS. Максимум ~8 запросов на эндпоинт.
#
# Usage: bash _tools/delete_formats.sh   (читать ./.ai-out/delete_formats.log)
set -u
cd "$(dirname "$0")/.." || exit 1
set -a; . ./.env; set +a

H_BB="X-Bug-Bounty: Al_x_Pv"
API="https://myreviews.dev/v1"
T2="$MR_ACC2_JWT"
TAG=47862903
ANS=3364611
R2=13386108
F2=97071
PAUSE=1.0

tag_alive() {
  curl -s -m 30 -g -H "Authorization: Bearer $T2" -H "$H_BB" "$API/firm/tags?id=$F2" \
    | grep -q "$TAG" && echo "ALIVE" || echo "GONE"
}
ans_alive() {
  curl -s -m 30 -g -H "Authorization: Bearer $T2" -H "$H_BB" \
    "$API/review/index?page=1&per-page=5&ReviewSearch%5Bfirm_id%5D=$F2" \
    | grep -q "$ANS" && echo "ALIVE" || echo "GONE"
}

try() { # try <endpoint> <label> <curl args...>
  local ep="$1" label="$2"; shift 2
  printf -- '--- %-38s ' "$label"
  local code
  code=$(curl -s -m 30 -g -H "Authorization: Bearer $T2" -H "$H_BB" "$@" \
    "$API/review/$ep" -o /tmp/df.json -w '%{http_code}')
  printf 'http=%s  %s\n' "$code" "$(head -c 220 /tmp/df.json)"
  sleep $PAUSE
}

echo "=== DELETE FORMAT DISCOVERY $(date -Is) ==="
echo "tag=$TAG answer=$ANS (оба — СВОИ, ACC2)"
echo
echo ">>> delete-tag"
echo "state before: tag=$(tag_alive)"
try delete-tag "1 form-urlencoded tag_id" \
  -H 'Content-Type: application/x-www-form-urlencoded' --data-urlencode "tag_id=$TAG"
echo "   state: tag=$(tag_alive)"; sleep $PAUSE
[ "$(tag_alive)" = "GONE" ] && { echo ">>> ФОРМАТ НАЙДЕН, дальше не пробуем"; }

if [ "$(tag_alive)" = "ALIVE" ]; then
try delete-tag "2 JSON ReviewTag{id}" \
  -H 'Content-Type: application/json' -d "{\"ReviewTag\":{\"id\":$TAG}}"
echo "   state: tag=$(tag_alive)"; sleep $PAUSE
fi
if [ "$(tag_alive)" = "ALIVE" ]; then
printf -- '--- %-38s ' "3 query tag_id"
code=$(curl -s -m 30 -g -H "Authorization: Bearer $T2" -H "$H_BB" \
  "$API/review/delete-tag?tag_id=$TAG" -o /tmp/df.json -w '%{http_code}')
echo "http=$code  $(head -c 220 /tmp/df.json)"
sleep $PAUSE
echo "   state: tag=$(tag_alive)"; sleep $PAUSE
fi
if [ "$(tag_alive)" = "ALIVE" ]; then
try delete-tag "4 JSON {id}" \
  -H 'Content-Type: application/json' -d "{\"id\":$TAG}"
echo "   state: tag=$(tag_alive)"; sleep $PAUSE
fi

echo
echo ">>> delete-answer"
echo "state before: answer=$(ans_alive)"
try delete-answer "1 JSON flat {answer_id}" \
  -H 'Content-Type: application/json' -d "{\"answer_id\":$ANS}"
echo "   state: answer=$(ans_alive)"; sleep $PAUSE
if [ "$(ans_alive)" = "ALIVE" ]; then
try delete-answer "2 form answer_id" \
  -H 'Content-Type: application/x-www-form-urlencoded' --data-urlencode "answer_id=$ANS"
echo "   state: answer=$(ans_alive)"; sleep $PAUSE
fi
if [ "$(ans_alive)" = "ALIVE" ]; then
try delete-answer "3 JSON ReviewAnswer{id}" \
  -H 'Content-Type: application/json' -d "{\"ReviewAnswer\":{\"id\":$ANS}}"
echo "   state: answer=$(ans_alive)"; sleep $PAUSE
fi
if [ "$(ans_alive)" = "ALIVE" ]; then
try delete-answer "4 query answer_id" -G
printf -- '--- %-38s ' "4 query answer_id (explicit)"
code=$(curl -s -m 30 -g -H "Authorization: Bearer $T2" -H "$H_BB" \
  "$API/review/delete-answer?answer_id=$ANS" -o /tmp/df.json -w '%{http_code}')
echo "http=$code  $(head -c 220 /tmp/df.json)"
sleep $PAUSE
echo "   state: answer=$(ans_alive)"
fi

echo
echo "=== END ==="
