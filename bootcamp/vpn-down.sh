#!/usr/bin/env bash
# Standoff Bootcamp — снять VPN-туннель
# Запускать из терминала (нужен sudo-пароль): bash bootcamp/vpn-down.sh
echo "== Снимаю openvpn =="
sudo pkill -f 'openvpn.*standoff_battle_7' && echo "   процесс остановлен" || echo "   процесс не был запущен"
sleep 1
echo "== Проверка =="
ip -br a show tun0 2>/dev/null || echo "   tun0 снят, чисто"
pgrep -a openvpn || echo "   процессов openvpn нет"
