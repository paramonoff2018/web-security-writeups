#!/usr/bin/env bash
# answer_variants.sh — Шаг 3.2: варианты, которые могли остаться без ownership-проверки.
#
# Все объекты СВОИ:
#   R1=13386107 — отзыв ACC1 (фирма 96978)
#   A1          — ответ ACC2 на СВОЙ отзыв (создан ранее, id 3364611) → контроль для delete-answer
# Проверяем 3 ветки, по 1 запросу на ветку:
#   V1 complain=1 (жалоба) по отзыву ACC1 от ACC2   — отдельный code path
#   V2 create-tag по отзыву ACC1 от ACC2            — int-ID, тег на чужой отзыв
#   V3 generate-answer (GET) по отзыву ACC1 от ACC2 — AI-эндпоинт по чужому контексту
#
# Ничего не удаляем. 3 запроса + 2 подтверждения.
#
# Usage: bash _tools/answer_variants.sh   (читать ./.ai-out/variants.log)
set -u
cd "$(dirname "$0")/.." || exit 1
set -a; . ./.env; set +a

H_BB="X-Bug-Bounty: Al_x_Pv"
API="https://myreviews.dev/v1"
R1=13386107
F1=96978
T1="$MR_ACC1_JWT"
T2="$MR_ACC2_JWT"
PAUSE=0.9

echo "=== ANSWER VARIANTS $(date -Is) ==="

# ---------- V1: complain=1 (жалоба на отзыв ACC1 от имени ACC2) ----------
echo
echo "--- [V1] POST review/create-answer?review_id=$R1&complain=1 (ACC2)"
curl -s -m 40 -g -H "Authorization: Bearer $T2" -H "$H_BB" -H 'Content-Type: application/json' \
  -d "{\"ReviewAnswer\":{\"message\":\"Проверка ветки жалобы, ACC2. $(date '+%F %T')\"}}" \
  "$API/review/create-answer?review_id=$R1&complain=1" -o /tmp/v1.json -w 'http=%{http_code}\n'
head -c 500 /tmp/v1.json; echo
sleep $PAUSE

# ---------- V2: create-tag по отзыву ACC1 от ACC2 ----------
echo
echo "--- [V2] POST review/create-tag?review_id=$R1 (ACC2)"
curl -s -m 40 -g -H "Authorization: Bearer $T2" -H "$H_BB" -H 'Content-Type: application/json' \
  -d "{\"ReviewTag\":{\"content\":\"acctest-acc2\"}}" \
  "$API/review/create-tag?review_id=$R1" -o /tmp/v2.json -w 'http=%{http_code}\n'
head -c 500 /tmp/v2.json; echo
sleep $PAUSE

# ---------- V2b: подтверждение — видит ли ACC1 чужой тег ----------
echo
echo "--- [V2b] GET firm/tags?id=$F1 (ACC1) — появился ли тег от ACC2"
curl -s -m 30 -g -H "Authorization: Bearer $T1" -H "$H_BB" "$API/firm/tags?id=$F1" -o /tmp/v2b.json -w 'http=%{http_code}\n'
head -c 600 /tmp/v2b.json; echo
sleep $PAUSE

# ---------- V3: generate-answer (AI) по отзыву ACC1 от ACC2 ----------
echo
echo "--- [V3] GET review/generate-answer?review_id=$R1&complain=0 (ACC2) — AI по чужому контексту"
curl -s -m 60 -g -H "Authorization: Bearer $T2" -H "$H_BB" \
  "$API/review/generate-answer?review_id=$R1&complain=0" -o /tmp/v3.json -w 'http=%{http_code}\n'
head -c 700 /tmp/v3.json; echo
sleep $PAUSE

# ---------- V3b: контроль AI на СВОЁМ отзыве (иначе 403 неинформативен) ----------
echo
echo "--- [V3b] GET review/generate-answer по отзыву ACC2 (свой, 13386108) — контроль"
curl -s -m 60 -g -H "Authorization: Bearer $T2" -H "$H_BB" \
  "$API/review/generate-answer?review_id=13386108&complain=0" -o /tmp/v3b.json -w 'http=%{http_code}\n'
head -c 500 /tmp/v3b.json; echo

echo
echo "=== ИТОГ ПО ВЕТКАМ ==="
for f in v1 v2 v3 v3b; do
  printf '%-4s %s\n' "$f" "$(head -c 200 /tmp/$f.json 2>/dev/null)"
done
echo "=== END ==="
