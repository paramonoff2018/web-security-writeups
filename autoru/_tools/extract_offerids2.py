#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Поиск offer_id в сыром экспорте с учётом экранирования JSON-в-строке.

Logger++ хранит тела как строки, поэтому там '\"offerId\\\":\\\"1234-abcdef\\\"'.
Ищем оба варианта и собираем ID вместе с контекстом (какой хост/метод).
"""
import json, re, sys, collections

PATH = sys.argv[1] if len(sys.argv) > 1 else "logs/buyer/LoggerPlusPlus.json"
LIMIT = int(sys.argv[2]) if len(sys.argv) > 2 else 25

# 1234567890-abcdef12
PAT = re.compile(r'(\d{9,10})-([0-9a-f]{8})')

print(f"файл: {PATH}")
print("читаю потоково...")

counter = collections.Counter()
raw = open(PATH, encoding="utf-8", errors="replace")
buf = ""
total = 0
for chunk in iter(lambda: raw.read(1 << 22), ""):
    total += len(chunk)
    buf += chunk
    for m in PAT.finditer(buf):
        counter[m.group(0)] += 1
    buf = buf[-300:]

print(f"прочитано {total/1e6:.1f} MB, уникальных ID: {len(counter)}")
for oid, cnt in counter.most_common(LIMIT):
    print(f"  {oid}  x{cnt}")