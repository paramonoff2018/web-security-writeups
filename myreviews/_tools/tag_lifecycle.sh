#!/usr/bin/env bash
# tag_lifecycle.sh — почему delete-tag говорит «Такого тега нет!» для своего тега.
#
# Гипотезы:
#  H1: формат delete-tag — тоже POST + query (как у delete-answer), и тег 47862903
#      действительно удалён одним из предыдущих вызовов.
#  H2: тег с «мусорным» content («ctrl-own-tag» -> "#_") отбраковывается модерацией.
#  H3: id из create-tag и id для delete-tag — разные пространства.
#
# Проверка: берём СВОЙ тег ACC1 47864558 (content нормализован в "#_") и СВОЙ свежий
# тег с осмысленным словом. Оба — на отзыве ACC1 13386107.
#
# Usage: bash _tools/tag_lifecycle.sh   (читать ./.ai-out/tag_lifecycle.log)
set -u
cd "$(dirname "$0")/.." || exit 1
set -a; . ./.env; set +a

H_BB="X-Bug-Bounty: Al_x_Pv"
API="https://myreviews.dev/v1"
T1="$MR_ACC1_JWT"
R1=13386107
F1=96978
TAG_OLD=47864558
PAUSE=1.0

echo "=== TAG LIFECYCLE $(date -Is) ==="

show_tags() {
  curl -s -m 30 -g -H "Authorization: Bearer $T1" -H "$H_BB" \
    "$API/review/index?page=1&per-page=5&ReviewSearch%5Bfirm_id%5D=$F1" \
  | python3 -c "
import sys,json
d=json.load(sys.stdin)
for r in d:
    print('  review',r['id'],'tags=',json.dumps(r.get('tags'),ensure_ascii=False)[:300])
"
}

echo "--- tags на R1 сейчас:"; show_tags; sleep $PAUSE

echo
echo "--- [1] Создаём тег с осмысленным словом (ACC1, свой отзыв)"
curl -s -m 30 -g -X POST -H "Authorization: Bearer $T1" -H "$H_BB" -H 'Content-Type: application/json' \
  -d '{"ReviewTag":{"content":"обслуживание"}}' "$API/review/create-tag?review_id=$R1" -o /tmp/t1.json -w 'http=%{http_code}\n'
cat /tmp/t1.json; echo
TAG_NEW=$(python3 -c "import json;d=json.load(open('/tmp/t1.json'));print((d.get('data') or {}).get('id') or '')" 2>/dev/null)
echo "TAG_NEW=${TAG_NEW:-нет}"
sleep $PAUSE

echo
echo "--- tags на R1 после создания:"; show_tags; sleep $PAUSE

echo
echo "--- [2] delete-tag: старый тег $TAG_OLD (POST + query)"
curl -s -m 30 -g -X POST -H "Authorization: Bearer $T1" -H "$H_BB" -H 'Content-Length: 0' \
  "$API/review/delete-tag?tag_id=$TAG_OLD" -o /tmp/t2.json -w 'http=%{http_code}\n'
cat /tmp/t2.json; echo
sleep $PAUSE

echo
echo "--- [3] delete-tag: новый тег $TAG_NEW (POST + query)"
if [ -n "${TAG_NEW:-}" ]; then
curl -s -m 30 -g -X POST -H "Authorization: Bearer $T1" -H "$H_BB" -H 'Content-Length: 0' \
  "$API/review/delete-tag?tag_id=$TAG_NEW" -o /tmp/t3.json -w 'http=%{http_code}\n'
cat /tmp/t3.json; echo
sleep $PAUSE
fi

echo
echo "--- tags на R1 после удалений:"; show_tags

echo
echo "=== END ==="
echo "Если [2]/[3] = 200 -> формат подтверждён (POST+query), H1 верна."
echo "Если снова «Такого тега нет!» -> id из create-tag не тот, что ждёт delete-tag (H3)."
