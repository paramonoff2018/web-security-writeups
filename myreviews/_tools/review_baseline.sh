#!/usr/bin/env bash
# review_baseline.sh — READ-ONLY снимок состояния перед тестами review/*.
# Ничего не создаёт и не меняет: только GET.
# Нужен, чтобы (а) убедиться, что JWT живы, (б) знать ТОЧНЫЕ исходные значения
# (кол-во отзывов, тегов), (в) иметь эталон имени фирмы для проверки целостности.
#
# Usage: bash _tools/review_baseline.sh   (затем читать ./.ai-out/last.log)
set -u
cd "$(dirname "$0")/.." || exit 1
set -a; . ./.env; set +a

H_BB="X-Bug-Bounty: Al_x_Pv"
PAUSE=0.7
API="https://myreviews.dev/v1"
F_BB=96978        # Bug-Bounty (владелец ACC1) — на ней будем делать baseline-отзыв
T1="$MR_ACC1_JWT"
T2="$MR_ACC2_JWT"

hdr() { printf '\n===== %s =====\n' "$1"; }

get() { # get <label> <token> <url>
  local label="$1" tok="$2" url="$3"
  printf -- '--- %s\n' "$label"
  curl -s -m 30 -g -D /tmp/h.$$ -H "Authorization: Bearer $tok" -H "$H_BB" "$url" \
    -o /tmp/b.$$ -w 'http=%{http_code} bytes=%{size_download}\n'
  grep -i '^x-pagination-total-count' /tmp/h.$$ 2>/dev/null
  head -c 500 /tmp/b.$$; echo
  rm -f /tmp/h.$$ /tmp/b.$$
  sleep $PAUSE
}

echo "=== REVIEW BASELINE (read-only) $(date -Is) ==="
echo "ACC1 tokens set: $([ -n "$T1" ] && echo yes || echo NO) | ACC2: $([ -n "$T2" ] && echo yes || echo NO)"

hdr "1. JWT живы? /profile"
get "ACC1 /user/profile" "$T1" "$API/user/profile"
get "ACC2 /user/profile" "$T2" "$API/user/profile"

hdr "2. Фирмы ACC1 (эталон имён для проверки целостности)"
get "ACC1 /firm/index" "$T1" "$API/firm/index"
get "ACC2 /firm/index" "$T2" "$API/firm/index"

hdr "3. Сколько отзывов СЕЙЧАС на 96978 (до нашего baseline-отзыва)"
get "ACC1 /review/index?firm_id=96978" "$T1" \
  "$API/review/index?page=1&per-page=5&ReviewSearch%5Bfirm_id%5D=96978"
get "ACC1 /review/index БЕЗ firm_id (все свои)" "$T1" \
  "$API/review/index?page=1&per-page=5"

hdr "4. Табы/теги на 96978 (до создания тега)"
get "ACC1 /firm/tags?id=96978" "$T1" "$API/firm/tags?id=96978"

hdr "5. Контроль доступа ACC2 к 96978 (эталон 403)"
get "ACC2 /review/index?firm_id=96978" "$T2" \
  "$API/review/index?page=1&per-page=5&ReviewSearch%5Bfirm_id%5D=96978"
get "ACC2 /firm/tags?id=96978" "$T2" "$API/firm/tags?id=96978"

echo
echo "=== END BASELINE ==="
echo "Ожидания: ACC1 200 + фирмы 96978/96981; review/index 96978 — запомнить X-Pagination-Total-Count;"
echo "ACC2 на 96978 — не должен получать данные ACC1."
