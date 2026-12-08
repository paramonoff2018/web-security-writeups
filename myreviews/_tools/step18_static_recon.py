#!/usr/bin/env python3
# step18_static_recon.py — Шаг 18.0: статические контракты сетевых экшенов firm/*.
#
# Зачем: перед SSRF-проверкой надо знать ТОЧНЫЙ контракт, иначе запрос «вслепую»:
#   - firm/iplocate-address?ip=...   — геолокация IP (2573 б на публичном IP)
#   - firm/suggest-address?query=... — подсказки адреса (второй сетевой экшен, найден в шаге 17)
# Нужно: метод (GET/POST), имя query-параметра, форма тела, гейт F7(...), вызывающий контекст.
#
# ВАЖНО: бандл минифицирован в ОДНУ строку (7.7 МБ) — НЕ использовать grep -E '.{0,N}...'
# (катастрофический перебор). Только str.find() в цикле.
#
# Вход:  _session/_tmp/main.js (кеш с myreviews.dev, sha256 40540057…c6879)
# Выход: _session/_tmp/step18_static.txt
#
# Usage: python3 _tools/step18_static_recon.py [bundle_path] [out_path]

import hashlib
import os
import sys

BUNDLE = sys.argv[1] if len(sys.argv) > 1 else "_session/_tmp/main.js"
OUT = sys.argv[2] if len(sys.argv) > 2 else "_session/_tmp/step18_static.txt"

# Ключевые слова: имена экшенов и признаки сетевых клиентов геолокации
KEYWORDS = [
    "iplocate-address",
    "iplocate",
    "suggest-address",
    "suggestAddress",
    "SuggestAddress",
    "dadata",
    "suggestions",
    "ipapi",
    "ip-api",
    "ipinfo",
]

CTX = 420          # символов контекста с каждой стороны
MAX_HITS = 8       # сколько вхождений печатать на слово
SEEN_RADIUS = 300  # окно дедупликации перекрывающихся вхождений


def load(path):
    if not os.path.exists(path):
        sys.exit(f"step18: нет файла бандла {path} — сначала скачать с myreviews.dev")
    with open(path, "rb") as fh:
        raw = fh.read()
    return raw.decode("utf-8", errors="replace"), raw


def find_all(text, needle):
    """Все вхождения с дедупликацией по окну SEEN_RADIUS."""
    out, start = [], 0
    n = len(needle)
    while True:
        i = text.find(needle, start)
        if i < 0:
            break
        if not out or i - out[-1] > SEEN_RADIUS:
            out.append(i)
        start = i + n
    return out


def main():
    text, raw = load(BUNDLE)
    sha = hashlib.sha256(raw).hexdigest()
    lines = []
    add = lines.append

    add(f"=== step18 static recon {os.path.basename(BUNDLE)} ===")
    add(f"size={len(raw)} sha256={sha}")
    add("")

    total = 0
    for kw in KEYWORDS:
        hits = find_all(text, kw)
        add(f"### keyword '{kw}': {len(hits)} hit(s)")
        if not hits:
            add("")
            continue
        for idx, pos in enumerate(hits[:MAX_HITS]):
            lo = max(0, pos - CTX)
            hi = min(len(text), pos + len(kw) + CTX)
            snippet = text[lo:hi].replace("\n", " ")
            add(f"--- hit {idx + 1}/{len(hits)} @ {pos} ---")
            add(snippet)
            add("")
            total += 1
        if len(hits) > MAX_HITS:
            add(f"(показано {MAX_HITS} из {len(hits)})")
            add("")

    add(f"=== total snippets: {total} ===")

    with open(OUT, "w", encoding="utf-8") as fh:
        fh.write("\n".join(lines) + "\n")
    print(f"OK hits={total} out={OUT}")


if __name__ == "__main__":
    main()
