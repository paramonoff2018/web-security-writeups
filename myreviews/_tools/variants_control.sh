#!/usr/bin/env bash
# variants_control.sh — контроль для V1 (complain=1) и V2 (create-tag).
# Без него 403 на чужом объекте = ложноотрицательный результат.
#
# R2 = 13386108 — отзыв ACC2 на своей фирме 97071.
# 1) ACC2 create-tag по СВОЕМУ отзыву  -> если 200, ветка рабочая
# 2) ACC2 complain=1 по СВОЕМУ отзыву  -> если 200, ветка жалобы рабочая
# 3) cleanup: delete-tag по СВОЕМУ tag_id (свой объект, разрешено)
#
# Usage: bash _tools/variants_control.sh   (читать ./.ai-out/variants_control.log)
set -u
cd "$(dirname "$0")/.." || exit 1
set -a; . ./.env; set +a

H_BB="X-Bug-Bounty: Al_x_Pv"
API="https://myreviews.dev/v1"
R2=13386108
T2="$MR_ACC2_JWT"
PAUSE=0.9

echo "=== VARIANTS CONTROL $(date -Is) ==="

echo
echo "--- [C1] POST review/create-tag?review_id=$R2 (ACC2 -> СВОЙ отзыв)"
curl -s -m 40 -g -H "Authorization: Bearer $T2" -H "$H_BB" -H 'Content-Type: application/json' \
  -d "{\"ReviewTag\":{\"content\":\"ctrl-own-tag\"}}" \
  "$API/review/create-tag?review_id=$R2" -o /tmp/c1.json -w 'http=%{http_code}\n'
head -c 500 /tmp/c1.json; echo
TAG=$(python3 -c "
import json
d=json.load(open('/tmp/c1.json'))
print(d.get('id') or (d.get('data') or {}).get('id') or '')
" 2>/dev/null)
echo "tag_id=${TAG:-нет}"
sleep $PAUSE

echo
echo "--- [C2] POST review/create-answer?review_id=$R2&complain=1 (ACC2 -> СВОЙ отзыв)"
curl -s -m 40 -g -H "Authorization: Bearer $T2" -H "$H_BB" -H 'Content-Type: application/json' \
  -d "{\"ReviewAnswer\":{\"message\":\"ctrl complain own $(date '+%T')\"}}" \
  "$API/review/create-answer?review_id=$R2&complain=1" -o /tmp/c2.json -w 'http=%{http_code}\n'
head -c 500 /tmp/c2.json; echo
sleep $PAUSE

# cleanup своего же тега (свой объект)
if [ -n "${TAG:-}" ]; then
  echo
  echo "--- [C3] cleanup: POST review/delete-tag tag_id=$TAG (СВОЙ тег)"
  curl -s -m 30 -g -H "Authorization: Bearer $T2" -H "$H_BB" -H 'Content-Type: application/json' \
    -d "{\"tag_id\":$TAG}" "$API/review/delete-tag" -o /tmp/c3.json -w 'http=%{http_code}\n'
  head -c 300 /tmp/c3.json; echo
fi

echo
echo "=== Трактовка ==="
echo "C1 200 -> create-tag рабочая => V2 403 на чужом реально означает защиту"
echo "C1 не 200 -> V2 неинформативен (возможен другой формат тела)"
echo "C2 200 -> ветка complain рабочая => V1 403 на чужом означает защиту"
echo "=== END ==="
