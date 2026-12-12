#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Достаёт ПУБЛИЧНЫЕ offer_id (чужие объявления) из полного экспорта Logger++.
Публичные ID объявлений — не ПДн, это то, что видно в каталоге.
Потоковое чтение больших JSON, без загрузки в память целиком.
"""
import json, re, sys, collections

PATH = sys.argv[1] if len(sys.argv) > 1 else "logs/buyer/LoggerPlusPlus.json"
PAT = re.compile(r'"(?:saleId|offerId|offer_id)"\s*:\s*"(\d{9,10}-[0-9a-f]{8})"')

counter = collections.Counter()
raw = open(PATH, encoding="utf-8", errors="replace")
buf = ""
n = 0
for chunk in iter(lambda: raw.read(1 << 20), ""):
    buf += chunk
    for m in PAT.finditer(buf):
        counter[m.group(1)] += 1
    buf = buf[-200:]
    n += 1

print(f"прочитано чанков: {n}, уникальных offer_id: {len(counter)}")
for oid, cnt in counter.most_common(30):
    print(f"  {oid}  x{cnt}")