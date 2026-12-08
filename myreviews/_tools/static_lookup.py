#!/usr/bin/env python3
# static_lookup.py — универсальный поиск по минифицированному бандлу (str.find, без regex).
#
# Зачем: бандл кабинета — ОДНА строка 7.7 МБ. `grep -E '.{0,N}...'` уходит в катастрофический
# перебор на минуты. Здесь только str.find() + срезы контекста.
#
# Usage:
#   python3 _tools/static_lookup.py --out _session/_tmp/out.txt --ctx 400 \
#       confirm-mail verify-email resend-email-confirm email-confirm
#
# Опции:
#   --bundle PATH   (default _session/_tmp/main.js)
#   --out PATH      (default _session/_tmp/static_lookup.txt)
#   --ctx N         символов контекста с каждой стороны (default 400)
#   --max N         максимум вхождений на слово (default 6)
#   --radius N      окно дедупликации (default 300)

import argparse
import hashlib
import os
import sys


def load(path):
    if not os.path.exists(path):
        sys.exit(f"static_lookup: нет файла {path}")
    with open(path, "rb") as fh:
        raw = fh.read()
    return raw.decode("utf-8", errors="replace"), raw


def find_all(text, needle, radius):
    out, start = [], 0
    n = len(needle)
    while True:
        i = text.find(needle, start)
        if i < 0:
            break
        if not out or i - out[-1] > radius:
            out.append(i)
        start = i + n
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("keywords", nargs="+")
    ap.add_argument("--bundle", default="_session/_tmp/main.js")
    ap.add_argument("--out", default="_session/_tmp/static_lookup.txt")
    ap.add_argument("--ctx", type=int, default=400)
    ap.add_argument("--max", type=int, default=6, dest="maxhits")
    ap.add_argument("--radius", type=int, default=300)
    a = ap.parse_args()

    text, raw = load(a.bundle)
    sha = hashlib.sha256(raw).hexdigest()
    lines = []
    add = lines.append
    add(f"=== static_lookup {os.path.basename(a.bundle)} size={len(raw)} sha256={sha} ===")
    add(f"keywords: {a.keywords}  ctx={a.ctx} max={a.maxhits}")
    add("")

    total = 0
    for kw in a.keywords:
        hits = find_all(text, kw, a.radius)
        add(f"### '{kw}': {len(hits)} hit(s)")
        if not hits:
            add("")
            continue
        for idx, pos in enumerate(hits[: a.maxhits]):
            lo = max(0, pos - a.ctx)
            hi = min(len(text), pos + len(kw) + a.ctx)
            add(f"--- {idx + 1}/{len(hits)} @ {pos} ---")
            add(text[lo:hi].replace("\n", " "))
            add("")
            total += 1
        if len(hits) > a.maxhits:
            add(f"(показано {a.maxhits} из {len(hits)})")
            add("")

    add(f"=== snippets: {total} ===")
    with open(a.out, "w", encoding="utf-8") as fh:
        fh.write("\n".join(lines) + "\n")
    print(f"OK hits={total} out={a.out}")


if __name__ == "__main__":
    main()
