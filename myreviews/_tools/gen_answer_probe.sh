#!/usr/bin/env bash
# gen_answer_probe.sh — контроль для generate-answer (AI-ветка).
#
# Прошлый контроль упал с «Неверный статус ответа!» на отзыве, у которого УЖЕ был ответ.
# Теперь состояние другое:
#   R1=13386107 (ACC1) — ответ 3364645 ЕСТЬ
#   R2=13386108 (ACC2) — ответ удалён, ответа НЕТ
# Плюс отдельно проверяем complain=0/1 на обоих.
#
# Сначала контроль на СВОЁМ (ACC2 -> R2), затем атака на чужом (ACC2 -> R1).
#
# Usage: bash _tools/gen_answer_probe.sh   (читать ./.ai-out/gen_answer.log)
set -u
cd "$(dirname "$0")/.." || exit 1
set -a; . ./.env; set +a

H_BB="X-Bug-Bounty: Al_x_Pv"
API="https://myreviews.dev/v1"
T1="$MR_ACC1_JWT"
T2="$MR_ACC2_JWT"
R1=13386107
R2=13386108
PAUSE=1.0

ga() { # ga <token> <review_id> <complain> <label>
  local tok="$1" rid="$2" cmp="$3" label="$4"
  printf -- '--- %-52s ' "$label"
  curl -s -m 60 -g -H "Authorization: Bearer $tok" -H "$H_BB" \
    "$API/review/generate-answer?review_id=$rid&complain=$cmp" -o /tmp/ga.json -w 'http=%{http_code}\n'
  printf '    %s\n' "$(head -c 400 /tmp/ga.json)"
  sleep $PAUSE
}

echo "=== GENERATE-ANSWER PROBE $(date -Is) ==="
echo
echo "### КОНТРОЛЬ (свой объект ACC2 -> R2=$R2, ответа нет)"
ga "$T2" "$R2" 0 "C1 ACC2 own R2 complain=0"
ga "$T2" "$R2" 1 "C2 ACC2 own R2 complain=1"
echo
echo "### КОНТРОЛЬ (свой объект ACC1 -> R1=$R1, ответ есть)"
ga "$T1" "$R1" 0 "C3 ACC1 own R1 complain=0"
ga "$T1" "$R1" 1 "C4 ACC1 own R1 complain=1"
echo
echo "### АТАКА (чужой объект: ACC2 -> R1)"
ga "$T2" "$R1" 0 "A1 ACC2 -> R1 (чужой) complain=0"
ga "$T2" "$R1" 1 "A2 ACC2 -> R1 (чужой) complain=1"
echo
echo "### АТАКА (чужой объект: ACC1 -> R2)"
ga "$T1" "$R2" 0 "A3 ACC1 -> R2 (чужой) complain=0"

echo
echo "=== END ==="
echo "Контроль пройден, если хотя бы один C* = 200 с текстом генерации."
echo "Только после этого A1-A3 = 403 считается доказательством защиты."
