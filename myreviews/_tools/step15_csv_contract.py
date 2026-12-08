#!/usr/bin/env python3
# step15_csv_contract.py — найти в бандле кабинета, как UI вызывает firm/downloadCSV (from/to/ids[]).
# Только чтение локального файла, запросов к цели нет.
import glob
import os
import sys

CAND = [
    "static/js/main.3e3265b5.js",
    "01-recon/raw/main.3e3265b5.js",
    "/tmp/main.3e3265b5.js",
    ".ai-out/bundle.js",
]

path = None
for c in CAND:
    if os.path.exists(c):
        path = c
        break
if not path:
    hits = glob.glob("**/main.3e3265b5.js", recursive=True)
    path = hits[0] if hits else None
print("bundle:", path)
if not path:
    sys.exit("bundle не найден локально")

s = open(path, encoding="utf-8", errors="replace").read()
print("len:", len(s))

for key in ("downloadCSV(", "get-data-csv", "access?id="):
    print("\n" + "=" * 70)
    print("KEY:", key)
    start = 0
    n = 0
    while n < 6:
        i = s.find(key, start)
        if i == -1:
            break
        print(f"--- @{i}")
        print(s[max(0, i - 500):i + 400].replace("\n", " "))
        start = i + 1
        n += 1
