#!/usr/bin/env bash
# step16_static_recon.sh — Шаг 16.0: скачать бандл кабинета и вытащить контракты GET-веток.
#
# ВАЖНО (из прошлых сессий): кабинетный бандл живёт на myreviews.dev, а не на myreviews.ru.
#   myreviews.ru/static/js/main.3e3265b5.js  -> 404 (лендинг Craftum)
#   myreviews.dev/static/js/main.3e3265b5.js -> 200, ~7.7 МБ
#
# Запросов к API: 0. Один GET статики (in-scope).
# Результат: _session/_tmp/main.js + _session/_tmp/step16_static.txt

set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

OUT=_session/_tmp
mkdir -p "$OUT"
BUNDLE_URL="https://myreviews.dev/static/js/main.3e3265b5.js"
BUNDLE="$OUT/main.js"

echo "== 1. download bundle =="
if [ -s "$BUNDLE" ]; then
  echo "  уже скачан: $(stat -c%s "$BUNDLE") б — пропускаю"
else
  code=$(curl -sS -o "$BUNDLE" -w '%{http_code}' \
    --max-time 120 \
    -H 'X-Bug-Bounty: Al_x_Pv' \
    -H 'User-Agent: Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/120 Safari/537.36' \
    "$BUNDLE_URL")
  echo "  http=$code size=$(stat -c%s "$BUNDLE" 2>/dev/null || echo 0)"
  if [ "$code" != "200" ]; then
    echo "  !! не 200 — статику взять не удалось, дальше смысла нет"
    exit 2
  fi
  sleep 2
fi

echo "== 2. sanity: размер и sha256 =="
stat -c '%s bytes' "$BUNDLE"
sha256sum "$BUNDLE"

echo "== 3. extract call sites (python, str.find в цикле) =="
python3 _tools/step16_static_recon.py "$BUNDLE" "$OUT/step16_static.txt" >/dev/null 2>&1
echo "  -> $OUT/step16_static.txt ($(wc -l < "$OUT/step16_static.txt") строк)"
