#!/usr/bin/env python3
# static_slice.py — вырезать непрерывный кусок бандла по смещению (для чтения объектов-клиентов API).
#
# Зачем: `static_lookup.py` даёт контекст вокруг ключевого слова, но когда нужен ВЕСЬ
# объект-клиент (например `n4={path:"idea/", ... }`), проще вырезать окно по смещению.
#
# Usage:
#   python3 _tools/static_slice.py --at 2854086 --len 9000 --out _session/_tmp/slice_idea.txt
#   python3 _tools/static_slice.py --from-str 'path:"idea/"' --len 9000

import argparse
import os
import sys


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--bundle", default="_session/_tmp/main.js")
    ap.add_argument("--at", type=int, default=None, help="смещение начала")
    ap.add_argument("--from-str", dest="from_str", default=None, help="найти смещение по подстроке")
    ap.add_argument("--back", type=int, default=200, help="отступить назад от --from-str")
    ap.add_argument("--len", type=int, default=6000)
    ap.add_argument("--width", type=int, default=200, help="переносов строк в выводе (читаемость)")
    ap.add_argument("--out", default="_session/_tmp/static_slice.txt")
    a = ap.parse_args()

    if not os.path.exists(a.bundle):
        sys.exit(f"нет файла {a.bundle}")
    text = open(a.bundle, encoding="utf-8", errors="replace").read()

    if a.from_str:
        i = text.find(a.from_str)
        if i < 0:
            sys.exit(f"подстрока не найдена: {a.from_str!r}")
        start = max(0, i - a.back)
    elif a.at is not None:
        start = max(0, a.at)
    else:
        sys.exit("нужен --at или --from-str")

    chunk = text[start:start + a.len]

    # мягкие переносы: после `,` `){` `}` — чтобы читалось глазами
    out, line = [], ""
    for ch in chunk:
        line += ch
        if len(line) >= a.width and ch in ",)};":
            out.append(line)
            line = ""
    if line:
        out.append(line)
    body = "\n".join(out)

    with open(a.out, "w", encoding="utf-8") as fh:
        fh.write(f"### slice at={start} len={a.len} of {a.bundle}\n")
        fh.write(body + "\n")
    print(f"OK start={start} out={a.out} lines={len(out)}")


if __name__ == "__main__":
    main()