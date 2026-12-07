#!/usr/bin/env bash
# widget_public_leak_probe.sh — Шаг 12.1: публичный API виджета vs кабинет.
#
# Ищем УТЕЧКУ, а не IDOR: публичный эндпоинт не должен отдавать кабинетные данные.
# Что НЕ публично по разделу 7 правил:
#   адресаты уведомлений (telegram_chat_id, email), токены, содержание приватных
#   уведомлений, СКРЫТЫЕ/отрицательные отзывы (перехват негатива), внутренние заметки/теги.
#
# Контроль: своя фирма 96978, на ней 3 отзыва с hidden=true / is_spam=true
# (13388018, 13388127, 13388128) — если публичный виджет их отдаст, это утечка.
#
# Безопасность: только СВОИ фирмы (96978, 96981, 97071). Никакого перебора.
# Публичные запросы — без авторизации. Rate ≤1 rps, паузы 3 с.
#
# Usage: bash _tools/widget_public_leak_probe.sh
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
API="${API_BASE:-https://myreviews.dev/v1}"
JWT="${MR_ACC1_JWT:-}"
OUT="_session/_tmp/widget_public_leak.txt"
W=/tmp/mrwl; rm -rf "$W"; mkdir -p "$W"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }

log "=== WIDGET PUBLIC LEAK PROBE $(date -Is) ==="
log "Своя фирма: 96978 (3 отзыва hidden=true, is_spam=true)"
log ""

# --- 1. публичный widget/get-reviews по СВОЕЙ фирме (без авторизации) ---
log "### [1] GET /widget/get-reviews/96978  (публично, без JWT)"
code=$(curl -s -m 30 -g -H "$H_BB" "$API/widget/get-reviews/96978" -o "$W/wr.json" -w '%{http_code}')
log "    http=$code size=$(wc -c < "$W/wr.json")"
sleep 3

# --- 2. кабинетный review/index по той же фирме (контроль: что реально есть) ---
log ""
log "### [2] GET /review/index?firm_id=96978  (JWT — контроль, что есть в кабинете)"
code2=$(curl -s -m 30 -g -H "Authorization: Bearer $JWT" -H "$H_BB" \
        "$API/review/index?firm_id=96978&per-page=50" -o "$W/ri.json" -w '%{http_code}')
log "    http=$code2 size=$(wc -c < "$W/ri.json")"
sleep 3

# --- 3. публичный widget/get-firm по СВОЕЙ фирме ---
log ""
log "### [3] GET /widget/get-firm/96978  (публично, без JWT)"
code3=$(curl -s -m 30 -g -H "$H_BB" "$API/widget/get-firm/96978" -o "$W/wf.json" -w '%{http_code}')
log "    http=$code3 size=$(wc -c < "$W/wf.json")"
sleep 3

# --- 4. кабинетный user/get-firm (контроль набора полей) ---
log ""
log "### [4] GET /user/get-firm  (JWT — контроль набора полей кабинета)"
code4=$(curl -s -m 30 -g -H "Authorization: Bearer $JWT" -H "$H_BB" \
        "$API/user/get-firm" -o "$W/ugf.json" -w '%{http_code}')
log "    http=$code4 size=$(wc -c < "$W/ugf.json")"
sleep 3

# --- 5. сравнение ---
log ""
log "=== РАЗБОР ==="
python3 - "$W" <<'PY' | tee -a "$OUT"
import json, sys, os

W = sys.argv[1]

def load(n):
    p = os.path.join(W, n)
    try:
        return json.load(open(p, encoding='utf-8'))
    except Exception as e:
        return {'__error__': str(e)}

wr, ri, wf, ugf = load('wr.json'), load('ri.json'), load('wf.json'), load('ugf.json')

def items(d):
    if isinstance(d, list):
        return d
    if isinstance(d, dict):
        for k in ('data', 'items', 'reviews'):
            v = d.get(k)
            if isinstance(v, list):
                return v
        # Yii-обёртка: {"Review": [...]}
        for v in d.values():
            if isinstance(v, list):
                return v
    return []

print("### A. Публичный widget/get-reviews vs кабинет review/index")
pub = items(wr)
cab = items(ri)
print(f"    публичных отзывов: {len(pub)}   кабинетных: {len(cab)}")

pub_ids = [r.get('id') for r in pub if isinstance(r, dict)]
cab_ids = [r.get('id') for r in cab if isinstance(r, dict)]
hidden_cab = [r.get('id') for r in cab if isinstance(r, dict) and (r.get('hidden') or r.get('is_spam'))]

print(f"    id публично: {pub_ids}")
print(f"    id в кабинете: {cab_ids}")
print(f"    скрытые/spam в кабинете: {hidden_cab}")

leak = [i for i in pub_ids if i in hidden_cab]
print(f"    >>> СКРЫТЫЕ ОТЗЫВЫ В ПУБЛИЧНОМ ОТВЕТЕ: {leak if leak else 'НЕТ'}")

# какие поля отдаёт публичный эндпоинт
if pub and isinstance(pub[0], dict):
    print(f"    поля публичного отзыва: {sorted(pub[0].keys())}")
if cab and isinstance(cab[0], dict):
    print(f"    поля кабинетного отзыва: {sorted(cab[0].keys())}")

# --- чувствительные ключи в публичном ответе (рекурсивно) ---
SENS = ('telegram_chat_id', 'chat_id', 'token', 'secret', 'api_key', 'apikey',
        'password', 'passwd', 'webhook', 'smtp', 'email', 'phone', 'private',
        'internal', 'note', 'comment', 'notification', 'recipient', 'address_to')

def walk(o, path=''):
    hits = []
    if isinstance(o, dict):
        for k, v in o.items():
            kl = str(k).lower()
            if any(s in kl for s in SENS):
                hits.append((path + '.' + str(k), repr(v)[:90]))
            hits += walk(v, path + '.' + str(k))
    elif isinstance(o, list):
        for i, v in enumerate(o[:5]):
            hits += walk(v, path + f'[{i}]')
    return hits

print("\n### B. Чувствительные ключи в ПУБЛИЧНЫХ ответах (get-reviews, get-firm)")
for name, d in (('widget/get-reviews', wr), ('widget/get-firm', wf)):
    hits = walk(d)
    print(f"    {name}: {len(hits)} совпадений")
    for p, v in hits[:20]:
        print(f"      {p} = {v}")

print("\n### C. Публичный widget/get-firm vs кабинет user/get-firm")
def keys_of(o, depth=0):
    ks = set()
    if isinstance(o, dict):
        for k, v in o.items():
            ks.add(k)
            if depth < 3:
                ks |= keys_of(v, depth + 1)
    elif isinstance(o, list) and o:
        ks |= keys_of(o[0], depth + 1)
    return ks

kp, kc = keys_of(wf), keys_of(ugf)
print(f"    поля публичного get-firm:  {sorted(kp)}")
print(f"    поля кабинета user/get-firm: {sorted(kc)}")
extra = kp - kc
print(f"    >>> есть в публичном, НЕТ в кабинете: {sorted(extra) if extra else 'нет'}")
PY

log ""
log "=== END $(date -Is) ==="
