#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Достаёт room_id (hex-32) из экспорта Logger++ вместе с контекстом метода/хоста.
Нужно, чтобы найти комнаты, принадлежащие ДРУГОМУ аккаунту, для кросс-проверки BOLA.
"""
import re, sys, collections

PATH = sys.argv[1] if len(sys.argv) > 1 else "logs/buyer/LoggerPlusPlus.json"
OUT = sys.argv[2] if len(sys.argv) > 2 else "_session/_tmp/rooms_buyer.txt"

HEX = re.compile(r'\b([0-9a-f]{32})\b')
# контекст: ищем рядом ключи chat/room
KEYS = re.compile(r'(room_id|roomId|ROOM_TYPE_[A-Z_]+|chatMessages|chatListLight|chatOpenRoom|createChatForOffer|source|id)', re.I)

counter = collections.Counter()
ctx = collections.defaultdict(set)

raw = open(PATH, encoding="utf-8", errors="replace")
buf = ""
for chunk in iter(lambda: raw.read(1 << 22), ""):
    buf += chunk
    for m in HEX.finditer(buf):
        v = m.group(1)
        counter[v] += 1
        s = max(0, m.start() - 120)
        e = min(len(buf), m.end() + 120)
        window = buf[s:e]
        for k in KEYS.findall(window):
            ctx[v].add(k.lower())
    buf = buf[-400:]

with open(OUT, "w", encoding="utf-8") as f:
    f.write(f"# hex32 из {PATH}: {len(counter)} уникальных\n")
    for v, c in counter.most_common(200):
        tags = ",".join(sorted(ctx[v]))[:90]
        f.write(f"{v}\tx{c}\t{tags}\n")

print(f"уникальных hex32: {len(counter)} -> {OUT}")
print("\nтоп-30, у которых есть признаки чата:")
shown = 0
for v, c in counter.most_common(200):
    tags = ctx[v]
    if tags & {"room_id", "roomid", "chatmessages", "chatlight", "chatopenroom",
               "createchatforoffer", "room_type_offer", "room_type_tech_support"}:
        print(f"  {v}  x{c}  {','.join(sorted(tags))[:70]}")
        shown += 1
        if shown >= 30:
            break
if shown == 0:
    print("  (признаков чата нет — все hex32 это hash/uid аватарок)")