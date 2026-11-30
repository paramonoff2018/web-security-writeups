#!/usr/bin/env python3
"""filter_noise.py - очистка сырых логов сканеров перед анализом.

Удаляет дубли и статику, группирует по (status_code, content_length),
выводит компактную сводку. Адаптирован из avito-bizone/_tmp_scripts.

Usage:
  python filter_noise.py <input_file> [--out filtered/summary.txt]
"""
import sys
import os
import re
from collections import defaultdict

STATIC_EXT = re.compile(r"\.(js|css|png|jpe?g|gif|svg|woff2?|ttf|eot|ico|map)(\?|$)", re.I)
NOISE_CODES = re.compile(r"(404|403|400|401|405)\b")


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)

    inp = sys.argv[1]
    out = None
    if "--out" in sys.argv:
        out = sys.argv[sys.argv.index("--out") + 1]

    with open(inp, errors="ignore") as f:
        lines = [l.rstrip() for l in f if l.strip()]

    seen = set()
    uniq = []
    for l in lines:
        if l not in seen:
            seen.add(l)
            uniq.append(l)

    static, interesting, noise = [], [], []
    for l in uniq:
        if STATIC_EXT.search(l):
            static.append(l)
        elif NOISE_CODES.search(l):
            noise.append(l)
        else:
            interesting.append(l)

    groups = defaultdict(list)
    for l in interesting:
        m = re.match(r"^\s*(\d{3})\s+(\d+)\s+(.+)$", l)
        if m:
            groups[(m.group(1), m.group(2))].append(m.group(3))
        else:
            groups[("raw", "")].append(l)

    result = [
        "INPUT: {} (total={}, unique={})".format(inp, len(lines), len(uniq)),
        "STATIC: {} | NOISE(4xx): {} | INTERESTING: {}".format(
            len(static), len(noise), len(interesting)),
        "",
        "=== INTERESTING (grouped by status+length) ===",
    ]
    for (code, ln), urls in sorted(groups.items(), key=lambda x: -len(x[1])):
        result.append("\n[{} | len={} | count={}]".format(code, ln, len(urls)))
        for u in urls[:15]:
            result.append("  {}".format(u))
        if len(urls) > 15:
            result.append("  ... +{} more".format(len(urls) - 15))

    text = "\n".join(result)
    if out:
        os.makedirs(os.path.dirname(out) or ".", exist_ok=True)
        with open(out, "w", encoding="utf-8") as f:
            f.write(text)
        print("[+] saved to {}".format(out))
    else:
        print(text)


if __name__ == "__main__":
    main()
