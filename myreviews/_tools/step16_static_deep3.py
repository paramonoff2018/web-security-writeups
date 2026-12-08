#!/usr/bin/env python3
# step16_static_deep3.py — Шаг 16.0d: базовый путь API-классов и поля состояния привязки почты.
#
# Нужно знать ДО запросов:
#   Q1. this.path класса, где объявлены addMailAuth/confirmEmailAuth/addAuth/retryMailAuth
#       (ожидаем "review/" — рядом стоит index?… и downloadReviews).
#   Q2. Как в объекте отзыва выглядит признак привязки почты — чтобы иметь ЧЕМ подтвердить
#       серверный эффект (иначе «200 OK» = не доказательство, раздел 7 политики).
#   Q3. Тексты UI-степпера (шаг 0..4), чтобы понять бизнес-смысл: подтверждение автора отзыва?
#
# Usage: python3 _tools/step16_static_deep3.py [bundle] [out]

import os
import sys

BUNDLE = sys.argv[1] if len(sys.argv) > 1 else "_session/_tmp/main.js"
OUT = sys.argv[2] if len(sys.argv) > 2 else "_session/_tmp/step16_static_deep3.txt"

PROBES = [
    ("class path review",   'path="review',         120, 300, 6),
    ("path:review/",        'path:"review/',         100, 300, 4),
    ("authorEmail",         "authorEmail",           200, 200, 6),
    ("authorName\'",        "authorName:",           200, 200, 3),
    ("isAuthorized",        "isAuthorized",          200, 200, 4),
    ("authType",            "authType",              200, 200, 4),
    ("verified",            "verified",              150, 150, 6),
    ("serviceAuth",         "serviceAuth",           200, 200, 4),
    ("reviewAuth",          "reviewAuth",            200, 200, 4),
    ("STEP0 strings",       "\\u041f\\u043e\\u0434\\u0442\\u0432\\u0435\\u0440\\u0434\\u0438\\u0442\\u0435", 200, 400, 6),
]


def load(path):
    if not os.path.exists(path):
        sys.exit(f"step16d: нет бандла {path}")
    with open(path, "rb") as fh:
        return fh.read().decode("utf-8", errors="replace")


def find_all(text, needle):
    out, i = [], 0
    while True:
        i = text.find(needle, i)
        if i < 0:
            return out
        out.append(i)
        i += 1


def main():
    text = load(BUNDLE)
    log = open(OUT, "w", encoding="utf-8")

    def w(s=""):
        print(s)
        log.write(s + "\n")

    w("=== STEP16.0d: path класса + поля состояния привязки почты ===")
    w("")

    for label, needle, left, right, limit in PROBES:
        pos = find_all(text, needle)
        w(f"### {label} ({needle!r}) — вхождений {len(pos)}")
        shown, last = 0, -10**9
        for p in pos:
            if p - last < 300:
                continue
            last = p
            a, b = max(0, p - left), min(len(text), p + len(needle) + right)
            w(f"  [{shown+1}] @{p}")
            w("      …" + text[a:b].replace("\n", " ") + "…")
            shown += 1
            if shown >= limit:
                break
        if len(pos) > shown:
            w(f"  … ещё {len(pos) - shown} не печатаю")
        w("")

    log.close()


if __name__ == "__main__":
    main()
