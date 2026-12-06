#!/usr/bin/env bash
# undoc_probe.sh — недокументированные эндпоинты (найдены в Logger++, в API.md их нет).
#
# Логика «а что если»: документация покрывает 18 методов, а живых — больше.
# Недокументированное чаще остаётся без ownership-проверки.
#
# Проверяем READ-часть и IDOR на idea/* (id=302 — НАШ тикет, 301 — чужой публичный):
#   1) user/tg-token, user/carrot-token под ACC1 и ACC2 — привязка токенов к JWT
#   2) idea/view?id=302 (наш) vs 301 (чужой) — публичные ли тикеты
#   3) idea/comments?idea_id=302/301
#   4) idea/?IdeaSearch[...] — скоупится ли список по владельцу
#   5) firm/iplocate-address — единственный серверный lookup (SSRF-кандидат, без эксплуатации)
#
# Только GET. 1 RPS.
#
# Usage: bash _tools/undoc_probe.sh   (читать ./.ai-out/undoc.log)
set -u
cd "$(dirname "$0")/.." || exit 1
set -a; . ./.env; set +a

H_BB="X-Bug-Bounty: Al_x_Pv"
API="https://myreviews.dev/v1"
T1="$MR_ACC1_JWT"
T2="$MR_ACC2_JWT"
PAUSE=1.0

g() { # g <token> <label> <path>
  printf -- '--- %-46s ' "$2"
  curl -s -m 30 -g -H "Authorization: Bearer $1" -H "$H_BB" "$API$3" -o /tmp/ud.json -w 'http=%{http_code} bytes=%{size_download}\n'
  printf '    %s\n' "$(head -c 300 /tmp/ud.json)"
  sleep $PAUSE
}

echo "=== UNDOCUMENTED ENDPOINTS $(date -Is) ==="

echo
echo "### 1. Токены интеграций — привязаны ли к JWT"
g "$T1" "ACC1 user/tg-token"      "/user/tg-token"
g "$T2" "ACC2 user/tg-token"      "/user/tg-token"
g "$T1" "ACC1 user/carrot-token"  "/user/carrot-token"
g "$T2" "ACC2 user/carrot-token"  "/user/carrot-token"

echo
echo "### 2. idea/* — публичность тикетов (302=наш, 301=чужой)"
g "$T1" "ACC1 idea/view?id=302 (наш)"   "/idea/view?id=302"
g "$T2" "ACC2 idea/view?id=302 (чужой)" "/idea/view?id=302"
g "$T1" "ACC1 idea/view?id=301 (чужой)" "/idea/view?id=301"

echo
echo "### 3. Комментарии тикетов"
g "$T2" "ACC2 idea/comments?idea_id=302 (чужой)" "/idea/comments?idea_id=302&page=1"
g "$T1" "ACC1 idea/comments?idea_id=301 (чужой)" "/idea/comments?idea_id=301&page=1"

echo
echo "### 4. Список тикетов — скоупится ли по владельцу"
g "$T1" "ACC1 idea/?per-page=5" "/idea/?per-page=5&page=1"
g "$T2" "ACC2 idea/?per-page=5" "/idea/?per-page=5&page=1"

echo
echo "### 5. iplocate-address — серверный lookup (только фиксация поведения)"
g "$T1" "ACC1 iplocate?ip=8.8.8.8 (контроль)"  "/firm/iplocate-address?ip=8.8.8.8"
g "$T1" "ACC1 iplocate?ip=127.0.0.1"           "/firm/iplocate-address?ip=127.0.0.1"

echo
echo "=== END ==="
