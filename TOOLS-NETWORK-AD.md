# 🧰 Чемоданчик с отмычками — сеть / Windows / Active Directory

> Отфильтровано из курса **Ciber ED (Stepik)**: только инструменты — что делают, где и когда
> применяются. Плюс современные альтернативы, доступные в РФ.
> Всё — только в рамках разрешённого скоупа / учебного полигона.
> Тип: 💻 локальная утилита · 🌐 сервис.

## Карта этапов (когда что берём)

| Этап | Что делаем | Ключевые инструменты |
|---|---|---|
| 1. Сканирование сети | найти живые узлы и сервисы | nmap, masscan, rustscan, naabu, arp-scan |
| 2. Анализ трафика | понять сеть, протоколы, соседей | Wireshark, tcpdump, tshark, Zeek |
| 3. MitM / L2-L3 | перехват/подмена трафика | Responder, bettercap, mitm6, ettercap, ntlmrelayx |
| 4. Pivoting | попасть в смежные сети | ssh, socat, chisel, ligolo-ng, sshuttle, proxychains, 3proxy |
| 5. Windows / AD enum | карта домена, пользователи, пути | netexec, impacket, BloodHound, enum4linux-ng, ldapsearch, rpcclient |
| 6. Windows privesc | повысить права до System/Domain Admin | winPEAS, Seatbelt, GodPotato, Certipy, Rubeus, Mimikatz |
| 7. Секреты на хосте | найти пароли/токены | findstr, Select-String, LaZagne, SessionGopher |
| 8. Обход защиты (осознанность) | не спалиться EDR/IDS | шифрованные каналы, reverse_https |
| 9. Ротация IP | сменить атакующий IP | 3proxy, squid, VPS-туннели |

---

## 1. Сканирование сети (Recon)

| Инструмент | Тип | Что делает / где и когда |
|---|---|---|
| **nmap** | 💻 | Хост-дискавери и порт/сервис-скан. `-sn` (ping/ARP), `-PS` (TCP-пинг), `-sV` (версии), `-T5`/`--min-rate` (скорость). 1-й шаг по любому скоупу. |
| **masscan** | 💻 | Быстрый скан больших диапазонов (10.0.0.0/8) по портам. Когда нужно «где вообще что открыто» за минуты. |
| **rustscan** | 💻 | Обёртка-ускоритель порт-скана (потом скармливает nmap для версий). |
| **naabu** | 💻 | Быстрый порт-скан (ProjectDiscovery), удобен в пайплайне с httpx. |
| **arp-scan / netdiscover** | 💻 | ARP-обнаружение хостов в **локальном сегменте** (когда ICMP режется). |

Порты-маркеры, которые ищем в первую очередь: SSH 22, FTP 21, SMB/RPC 135/445, MSSQL 1433,
PostgreSQL 5432, Redis 6379, Web 80/443, alt-web 8080/8443; сеть: Cisco 4786/22, Mikrotik 5678/8291.
AD-порты Windows: 88 Kerberos, 135 MSRPC, 137 NetBIOS, 389 LDAP, 445 SMB, 1433 MSSQL, 3389 RDP.

```bash
# двухфазный подход: сначала быстро живые узлы, потом сервисы
nmap -n -sn -T5 192.168.0.0/16
nmap -n -Pn -T5 --top-ports=1000 -sV -iL scope.txt
```

---

## 2. Анализ трафика

| Инструмент | Тип | Что делает / когда |
|---|---|---|
| **Wireshark** | 💻 | GUI-анализатор трафика в реальном времени, разбор по протоколам. |
| **tcpdump** | 💻 | CLI-захват трафика с фильтрами (IP/порт). На удалённых/своих узлах без GUI. |
| **tshark** | 💻 | CLI-Wireshark для скриптов/автоматизации. |
| **Zeek** (ex-Bro) | 💻 | Сетевой монитор: пишет логи по протоколам (DNS, HTTP, TLS) — пассивная разведка. |

Что смотрим: широковещательный/мультикаст (mDNS, DHCP, LLMNR, NBT-NS, NDP IPv6, RTP),
L2-протоколы для атак (DTP, STP, CDP), MAC-и (виртуалки), протоколы → определить ПО/железо.

---

## 3. MitM / атаки на L2-L3

| Инструмент | Тип | Что делает / когда |
|---|---|---|
| **Responder** | 💻 | Отравляет LLMNR/NBT-NS/mDNS → ловит NTLM-хэши. Классика внутренней сети Windows. |
| **mitm6** | 💻 | DHCPv6/IPv6-спуфинг → WPAD → relay. Когда Responder мало, IPv6-вектор. |
| **ntlmrelayx** (impacket) | 💻 | Relay перехваченного NTLM на SMB/LDAP/HTTP. В связке Responder/mitm6. |
| **bettercap** | 💻 | «Швейцарский нож» MitM: ARP-spoof, sniff, proxy. Современнее ettercap. |
| **ettercap** | 💻 | Классический ARP-spoof / MitM (GUI). |
| **arpspoof** (dsniff) | 💻 | Точечный ARP-спуфинг под Linux. |
| **Yersinia** | 💻 | Атаки на L2: STP/DTP/VLAN hopping/DHCP. |
| **Scapy** | 💻 | Python-кухня для кастомных пакетов (NDP/SLAAC/etc.). |

Виды атак (для понимания, что ищем на защите): ARP/NDP spoofing, VLAN hopping, SLAAC attack,
HSRP/VRRP hijack, routing protocol spoofing (BGP/RIP/OSPF/EIGRP), ICMP redirect, DHCP spoofing.

---

## 4. Pivoting / туннелирование

| Инструмент | Тип | Что делает / когда |
|---|---|---|
| **ssh** (`-L/-R/-D`, ProxyJump) | 💻 | Встроенный проброс портов и SOCKS. Минимум — уже есть на любой *nix. |
| **socat** | 💻 | Универсальный релей/порт-форвард. Port2Port/Port2Hostnet. |
| **chisel** | 💻 | TCP/UDP-туннель через HTTP/WebSocket. Когда есть только HTTP-выход. |
| **ligolo-ng** | 💻 | Современный TUN-пивот (полноценный интерфейс в удалённую сеть). |
| **sshuttle** | 💻 | «VPN по SSH» без настроек на цели. |
| **proxychains-ng** | 💻 | Пустить любой инструмент через SOCKS/HTTP-прокси. |
| **Metasploit** (autoroute/portfwd) | 💻 | Маршрутизация и проброс в сессии Meterpreter. |
| **3proxy** | 💻 | Лёгкий прокси-сервер (Windows/Linux), **российская разработка (3APA3A)**. |

---

## 5. Windows / Active Directory — разведка

| Инструмент | Тип | Что делает / когда |
|---|---|---|
| **netexec (nxc)** | 💻 | Замена CrackMapExec: перебор по SMB/WinRM/LDAP/MSSQL, авторизация, исполнение. |
| **impacket** | 💻 | Python-набор: `GetADUsers`, `GetNPUsers` (AS-REP), `GetUserSPNs` (Kerberoast), `secretsdump`, `psexec/smbexec/wmiexec`, `ntlmrelayx`. |
| **BloodHound + SharpHound** | 💻 | Сбор и визуализация атакующих путей в AD (граф). BloodHound CE — текущая версия. |
| **enum4linux-ng** | 💻 | Энумерация SMB/NetBIOS: юзеры, шары, политики. |
| **rpcclient** / **ldapsearch** | 💻 | Низкоуровневый RPC / LDAP-запрос к домену. |
| **ldapdomaindump** | 💻 | Выгрузка объектов AD через LDAP. |
| **Kerbrute** | 💻 | Энумерация/брут пользователей через Kerberos (тихий способ). |
| **PingCastle** | 💻 | Аудит безопасности AD (правила, слабые настройки). |
| **hashcat / John** | 💻 | Оффлайн-взлом NTLM/Kerberos-хэшей. |
| **Certipy** | 💻 | Атаки на AD CS (шаблоны сертификатов, ESC1+). |
| **Rubeus / Mimikatz** | 💻 | Kerberos-тикеты / извлечение кредов из LSASS (+ PassTheTicket). |
| **evil-winrm** | 💻 | Шелл по WinRM (5985/5986). |

Что собираем по домену: политики, DC, пользователи, компьютеры, группы, GPO, OU, ACL,
trusts, лес, сессии, DNS.

---

## 6. Windows / AD — повышение привилегий и эксплуатация

| Инструмент | Тип | Что делает / когда |
|---|---|---|
| **winPEAS / linPEAS** (PEASS-ng) | 💻 | Авто-энумерация путей повышения прав. |
| **Seatbelt / SharpUp** (GhostPack) | 💻 | Сбор конфигурации/находок для привилегий. |
| **PowerUp** (PowerSploit) | 💻 | Проверки Service paths, AlwaysInstallElevated, DLL hijack. |
| **GodPotato / JuicyPotato** | 💻 | Эксплуатация `SeImpersonatePrivilege` (GodPotato — под современные ОС). |
| **Certipy** | 💻 | Выпуск сертификата на имя админа (AD CS misconfig). |
| **mimikatz / Rubeus** | 💻 | Кража токенов/тикетов, lateral movement. |

Классические векторы: SeBackupPrivilege, weak service perms, SeImpersonate, AlwaysInstallElevated,
Service Binary Path, DLL Hijacking, Unquoted Service Paths.
Известные CVE: PrintNightmare (CVE-2021-34527), ZeroLogon (CVE-2020-1472), MS14-068, MS16-014/032,
MS17-010 (EternalBlue), SamAccountName spoofing, Drop The MIC.

---

## 7. Поиск секретов и учётных данных на хосте

| Инструмент | Тип | Что делает / когда |
|---|---|---|
| **findstr** (`/s /p /i /n /m`) | 💻 | «Греп» по диску Windows: пароли в `.xml/.ini/.txt/.config`. |
| **PowerShell `Select-String`** | 💻 | То же в современном PowerShell. |
| **LaZagne** | 💻 | Вытаскивает пароли из приложений (браузеры, FTP, БД и т.д.). |
| **SessionGopher** | 💻 | Сессии PuTTY/WinSCP/FileZilla/SuperPuTTY. |
| **Seatbelt / winPEAS** | 💻 | Автоматический поиск секретов/кредов. |

Плюс не забыть: история команд, логи, оперативная память (LSASS), файл SAM/хэши, GPO-конфиги.

---

## 8. Осознанность про защиту (EDR/EPP/SIEM/IDS/NGFW)

- **EDR** — обнаружение/изучение вредоносной активности на конечных точках.
- **EPP** — «умный антивирус» + контроль приложений/устройств.
- **SIEM** — сбор и анализ событий безопасности.
- **IDS/IPS** — обнаружение (IDS) / предотвращение (IPS) вторжений; **NGFW** — фильтр с IDS/IPS.
- **Песочница** — изолированная среда для запуска подозрительного.

Принципы «снижения шума»: не гонять шумный скан, не палить ARP/MitM, шифровать канал
(HTTPS, SMB 3.1.1, SSH, STARTTLS), использовать reverse_https (TLS), думать о honeypot.
> Это осознанность для полигона/отчёта, а не готовое руководство по обходу EDR.

---

## 9. Ротация IP

- **3proxy** (RU) — локальный прокси/ротатор; **Squid** (RU-совместим) — классический прокси.
- Собственный VPS (Timeweb / Selectel / Reg.ru) + `ssh -D` / chisel — держим «свой» выходной IP.
- Коммерческие ротируемые прокси (RU-провайдеры) — когда нужны большие пулы.

---

## 10. Доступность в РФ (что и откуда брать)

- **Kali Linux** — почти всё перечисленное уже в apt/докере (nmap, masscan, wireshark, responder,
  bettercap, impacket, netexec, bloodhound, hashcat, john, hydra, certipy, evil-winrm и др.).
- **Доменные зеркала кода:** gitflic.ru, gitverse.ru — зеркала части инструментов; иначе — сборки/Docker.
- **exploit-db** — локально через `searchsploit` (пакет exploitdb в Kali).
- **Свой стенд:** локальные ВМ/Docker + изолированная сеть для отработки техник.

---

## Мини-workflow внутренней сети (с чего начать)

```
1. nmap -sn/-PS -> живые узлы (ARP, если локально)
2. nmap -sV --top-ports=1000 -> сервисы и версии
3. Wireshark/tcpdump -> протоколы, соседи, имена
4. Responder/mitm6 + ntlmrelayx -> NTLM (если AD, разрешено)
5. impacket/netexec/BloodHound -> карта домена и путей
6. Правы -> winPEAS/GodPotato/Certipy -> System/Domain Admin
7. Секреты -> findstr/LaZagne/Seatbelt
8. Pivot -> chisel/ligolo/3proxy в смежные сети
```
