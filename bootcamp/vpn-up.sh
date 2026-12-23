#!/usr/bin/env bash
# ---------------------------------------------------------------
# Standoff Bootcamp — подъём VPN (battle 7)
# Запускать ИЗ ТЕРМИНАЛА: bash bootcamp/vpn-up.sh
# Потребует sudo-пароль (tun-интерфейс создаётся только от root).
# ---------------------------------------------------------------
set -uo pipefail

REPO="/home/kali/pentest-ai/web-security-writeups"
ENV_FILE="$REPO/bootcamp/.env"
CONF="$HOME/Downloads/standoff_battle_7_config.ovpn"
AUTH="$HOME/.standoff-bootcamp.auth"
LOG="/tmp/standoff-vpn.log"
PID="/tmp/standoff-vpn.pid"

echo "== 1. Проверка исходников =="
[ -f "$ENV_FILE" ] || { echo "НЕТ ФАЙЛА: $ENV_FILE"; exit 1; }
[ -f "$CONF" ]     || { echo "НЕТ КОНФИГА: $CONF"; exit 1; }
echo "   .env: ok   ovpn: ok"

echo "== 2. Готовлю auth-файл (логин/пароль из .env, пароль не печатаю) =="
umask 077
grep -E '^STANDOFF_(USERNAME|PASSWORD)=' "$ENV_FILE" \
  | sed -E 's/^[^=]*=//' \
  | sed -E 's/^"(.*)"$/\1/' \
  > "$AUTH"
chmod 600 "$AUTH"
LINES=$(wc -l < "$AUTH")
if [ "$LINES" -ne 2 ]; then
  echo "   ОШИБКА: в auth-файле $LINES строк (нужно 2). Проверь .env"; exit 1
fi
echo "   auth: ok (2 строки, chmod 600)"

echo "== 3. Снимаю старый туннель, если был =="
sudo pkill -f 'openvpn.*standoff_battle_7' 2>/dev/null && echo "   старый процесс снят" || echo "   старых процессов нет"
sleep 1

echo "== 4. Поднимаю openvpn (в фоне, лог: $LOG) =="
sudo openvpn \
  --config "$CONF" \
  --auth-user-pass "$AUTH" \
  --auth-nocache \
  --data-ciphers 'AES-256-CBC:AES-256-GCM' \
  --daemon standoff-vpn \
  --writepid "$PID" \
  --log "$LOG" \
  --verb 4
RC=$?
echo "   openvpn exit=$RC"

echo "== 5. Жду появления tun0 (до 25 с) =="
for i in $(seq 1 25); do
  if ip -br a show tun0 >/dev/null 2>&1; then
    echo "   tun0 поднялся через ${i}с"
    break
  fi
  sleep 1
done

echo "== 6. Итог =="
ip -br a show tun0 2>/dev/null || echo "   tun0 НЕ ПОДНЯЛСЯ"
echo "   --- последние строки лога ---"
tail -n 15 "$LOG" 2>/dev/null
echo
echo "Дальше: bash bootcamp/vpn-status.sh   (статус) / bash bootcamp/vpn-down.sh (снять)"
