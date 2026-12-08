#!/usr/bin/env bash
# step13_static_recon.sh — Шаг 13, фаза A: контракт review/generate-answer из бандла кабинета.
#
# Зачем: контроль в шаге 3 упал с 403 «Неверный статус ответа!» на СВОЁМ отзыве.
# Без пройденного контроля атака (чужой review_id) ничего не доказывает.
# Гипотезы, которые проверяем статически (0 изменяющих запросов, только GET статики):
#   H1. Метод/формат не тот (POST вместо GET, тело вместо query).
#   H2. Есть обязательный доп. параметр (answer_id, type, tone, lang).
#   H3. Генерация доступна только при определённом статусе отзыва (published, не hidden/spam).
#   H4. Фича вызывает другой путь (например create-answer с флагом generate=true).
#
# Только https://myreviews.ru (in scope), rate ≤ 2 RPS.
# Usage: bash _tools/step13_static_recon.sh   → _session/_tmp/step13_static.txt
set -u
cd "$(dirname "$0")/.." || exit 1
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
OUT="_session/_tmp/step13_static.txt"
W=/tmp/mr13; mkdir -p "$W"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }
log "=== STEP13 STATIC RECON $(date -Is) ==="

code=$(curl -s -m 40 -H "$H_BB" "https://myreviews.ru/" -o "$W/index.html" -w '%{http_code}')
log "spa root http=$code bytes=$(wc -c < "$W/index.html")"
sleep 2

BUNDLE=$(grep -oE '/static/js/main\.[a-f0-9]+\.js' "$W/index.html" | head -1)
[ -z "$BUNDLE" ] && BUNDLE=/static/js/main.3e3265b5.js
log "bundle=$BUNDLE"
code=$(curl -s -m 120 -H "$H_BB" "https://myreviews.ru$BUNDLE" -o "$W/main.js" -w '%{http_code}')
log "bundle http=$code bytes=$(wc -c < "$W/main.js")"

# --- контракт + тексты ошибок: только str.find в цикле (файл 7.7 МБ одной строкой) ---
python3 - "$W/main.js" "$OUT" <<'PY'
import sys
p, out = sys.argv[1], sys.argv[2]
s = open(p, encoding='utf-8', errors='replace').read()
lines = [f"[bundle] {p} length={len(s)}"]

def grab(kw, n=5, ctx=700, label=None):
    lines.append(f"\n{'='*70}\n===== {label or kw}  (n<={n}, ctx={ctx})")
    i = 0; c = 0
    while c < n:
        i = s.find(kw, i)
        if i < 0:
            break
        lines.append(f"--- offset {i}")
        lines.append(s[max(0, i - ctx):i + ctx])
        i += len(kw); c += 1
    if c == 0:
        lines.append("(нет вхождений)")

# 1. сам эндпоинт и его вызов из UI
grab('generate-answer', 6, 900)
# 2. русские тексты ошибок, связанные со статусом/генерацией
grab('Неверный статус', 4, 500)
grab('статус ответа', 4, 500)
# 3. флаги, которые могут быть обязательны
grab('complain', 4, 400)
grab('generate', 8, 300)
# 4. как UI решает, показывать ли кнопку (условие статуса)
grab('canGenerate', 4, 400)
grab('isGenerated', 4, 400)
grab('ai_', 6, 300)

open(out, 'a', encoding='utf-8').write('\n'.join(lines) + '\n')
print(f"written {len(lines)} lines")
PY

log ""
log "=== END $(date -Is) ==="
