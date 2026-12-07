#!/usr/bin/env bash
# step8_negative_upload.sh — Шаг 8: валидация image[] в review/create-negative
#
# Гипотеза: create-negative — ОТДЕЛЬНЫЙ экшен (публичный, «перехват негатива»).
# Если в нём свой валидатор, allowlist расширений может отличаться от review/create.
# В review/create: x.php -> 400 «Значение «Extension» неверно», x.jpg -> 200
# (расширение из имени файла клиента, содержимое не проверяется).
#
# Схема (минимум запросов, только СВОЯ фирма 96978):
#   C — контроль: валидный PNG, filename=x.png  -> ожидаем 200 (эндпоинт работает)
#   A — атака:    валидный PNG, filename=x.php  -> 400 = тот же allowlist (закрыто)
#                                                 200 = другой валидатор (кандидат)
#   R — чтение review/index: extension у созданных отзывов
#
# Откат: отзывы на своей фирме остаются hidden/spam (как в шагах 3-7), удалять
# их через API нечем. Никаких чужих объектов не затрагивается.
# Usage: bash _tools/step8_negative_upload.sh
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
API="${API_BASE:-https://myreviews.dev/v1}"
JWT="${MR_ACC1_JWT:-}"; F=96978
OUT="_session/_tmp/step8_negative.txt"; W=/tmp/mr8n; rm -rf "$W"; mkdir -p "$W"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }
[ -z "$JWT" ] && { echo "no jwt" >&2; exit 1; }

trap 'log ""; log "!! ПРЕРВАНО $(date -Is) — состояние: отзывы на своей фирме $F, откат не требуется"' EXIT

log "=== STEP8 CREATE-NEGATIVE $(date -Is) firm=$F ==="

# --- предусловие: JWT жив ---
code=$(curl -s -m 30 -H "Authorization: Bearer $JWT" -H "$H_BB" "$API/user/profile" -o "$W/prof.json" -w '%{http_code}')
log "preflight user/profile http=$code"
[ "$code" != "200" ] && { log "JWT невалиден — стоп"; exit 1; }
sleep 2

# --- количество отзывов до ---
TP(){ grep -i '^x-pagination-total-count' "$1" | tr -d '\r' | awk '{print $2}'; }
curl -s -m 30 -g -D "$W/h0.txt" -H "Authorization: Bearer $JWT" -H "$H_BB" \
  "$API/review/index?page=1&per-page=1&ReviewSearch%5Bfirm_id%5D=$F" -o /dev/null
log "reviews BEFORE=$(TP "$W/h0.txt")"
sleep 2

# --- файлы ---
printf 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFAAH/q842iQAAAABJRU5ErkJggg==' | base64 -d > "$W/e.png"
log "payload: валидный PNG $(wc -c < "$W/e.png") b"

try() { # try <label> <filename>
  local label=$1 fn=$2 ts code
  ts=$(date '+%F %T')
  log ""
  log "### $label  filename=$fn"
  code=$(curl -s -m 60 -g -H "Authorization: Bearer $JWT" -H "$H_BB" \
    -F "Review[message]=Step8 negative upload $label (own firm). $ts" \
    -F "Review[rating]=1" \
    -F "Review[username]=ACC1 Step8 $label" \
    -F "image[]=@$W/e.png;filename=$fn;type=image/png" \
    "$API/review/create-negative?firm_id=$F" -o "$W/c_$label.json" -w '%{http_code}')
  log "http=$code body=$(head -c 320 "$W/c_$label.json")"
  sleep 3
}

try C "x.png"
try A "x.php"

# --- что записалось ---
curl -s -m 30 -g -H "Authorization: Bearer $JWT" -H "$H_BB" \
  "$API/review/index?page=1&per-page=3&ReviewSearch%5Bfirm_id%5D=$F&sort=-id" -o "$W/i.json" -w 'index http=%{http_code}\n' | tee -a "$OUT"
curl -s -m 30 -g -D "$W/h1.txt" -H "Authorization: Bearer $JWT" -H "$H_BB" \
  "$API/review/index?page=1&per-page=1&ReviewSearch%5Bfirm_id%5D=$F" -o /dev/null
log "reviews AFTER=$(TP "$W/h1.txt")"

python3 - "$W/i.json" <<'PY' 2>&1 | tee -a "$OUT"
import json, sys
d = json.load(open(sys.argv[1], encoding='utf-8', errors='replace'))
items = d if isinstance(d, list) else (d.get('data') or [])
for it in items[:3]:
    if not isinstance(it, dict):
        continue
    print(f"  review {it.get('id')} rating={it.get('rating')} hidden={it.get('hidden')} spam={it.get('is_spam')}")
    print(f"    username={it.get('username')!r}")
    print(f"    images={json.dumps(it.get('images'), ensure_ascii=False)}")
PY

log ""
log "Трактовка:"
log "  A=400 'Extension неверно' -> у create-negative ТОТ ЖЕ allowlist, обхода нет"
log "  A=200                    -> другой валидатор, смотреть extension в images[]"
log "=== END $(date -Is) ==="