#!/usr/bin/env bash
# Standoff Bootcamp — статус VPN без sudo
REPO="/home/kali/pentest-ai/web-security-writeups"
LOG="/tmp/standoff-vpn.log"
echo "== процесс openvpn =="
pgrep -a openvpn || echo "   нет процесса openvpn"
echo "== интерфейс tun0 =="
ip -br a show tun0 2>/dev/null || echo "   tun0 отсутствует"
echo "== маршруты через tun0 =="
ip route | grep -E 'tun0|10\.124\.|192\.168\.' || echo "   маршрутов через tun0 нет"
echo "== последние строки лога =="
tail -n 12 "$LOG" 2>/dev/null || echo "   лога нет"
echo
echo "Правило Bootcamp: сканируем ТОЛЬКО IP из задания, не всю подсеть 10.124.x.x."
