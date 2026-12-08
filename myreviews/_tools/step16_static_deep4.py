#!/usr/bin/env python3
# step16_static_deep4.py — Шаг 16.0e: полный маппинг объекта отзыва в кабинете.
#
# Зачем: чтобы у привязки почты был ИЗМЕРИМЫЙ признак в ответе review/index.
# Ищем функцию, которая превращает сырой ответ API в объект карточки отзыва,
# и печатаем её целиком (одна функция ~1-2 КБ).
#
# Usage: python3 _tools/step16_static_deep4.py [bundle] [out]

import os
import sys

BUNDLE = sys.argv[1] if len(sys.argv) > 1 else "_session/_tmp/main.js"
OUT = sys.argv[2] if len(sys.argv) > 2 else "_session/_tmp/step16_static_deep4.txt"

ANCHORS = [
    ("review map 1", 'authorName:e.username||"\\u041a\\u043b\\u0438\\u0435\\u043d\\u0442"', 0, 1600),
    ("review map 2", "authorName:e.username", 0, 1600),
    ("review raw fields", "x-pagination-total-count", 0, 1200),
]


def main():
    with open(BUNDLE, "rb") as fh:
        text = fh.read().decode("utf-8", errors="replace")
    log = open(OUT, "w", encoding="utf-8")

    def w(s=""):
        print(s)
        log.write(s + "\n")

    w("=== STEP16.0e: маппинг объекта отзыва (признаки привязки почты) ===")
    w("")

    seen = []
    for label, needle, left, right in ANCHORS:
        pos = text.find(needle)
        w(f"### {label}: первое вхождение @{pos}")
        if pos < 0:
            w("")
            continue
        a = max(0, pos - left)
        chunk = text[a:pos + right].replace("\n", " ")
        if any(chunk[:200] == s[:200] for s in seen):
            w("  (дубликат, пропускаю)")
            w("")
            continue
        seen.append(chunk)
        w("  " + chunk)
        w("")

    log.close()


if __name__ == "__main__":
    main()
