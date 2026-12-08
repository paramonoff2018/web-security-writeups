#!/usr/bin/env python3
# step16_static_deep2.py — Шаг 16.0c: авторизация вызовов + источник id.
#
# Вопросы:
#   Q1. Отправляет ли axios-инстанс `cf` JWT автоматически (request interceptor)?
#       Если НЕТ — add-mail-auth/retry-mail/confirm-mail уходят БЕЗ авторизации
#       (в отличие от review/index, где Authorization задан явно).
#   Q2. Чем является `lle()` — id отзыва? откуда берётся (localStorage/context)?
#   Q3. Чем является `dle()` — предзаполненное имя автора отзыва?
#   Q4. Какие поля состояния привязки есть в объекте отзыва (auth/mail/email/verified)?
#
# Только str.find() в цикле.
#
# Usage: python3 _tools/step16_static_deep2.py [bundle] [out]

import os
import sys

BUNDLE = sys.argv[1] if len(sys.argv) > 1 else "_session/_tmp/main.js"
OUT = sys.argv[2] if len(sys.argv) > 2 else "_session/_tmp/step16_static_deep2.txt"

PROBES = [
    ("interceptors.request.use", "interceptors.request.use", 500, 900, 4),
    ("baseURL",                 "baseURL",                 300, 500, 6),
    ("lle definition",          "lle=",                    400, 700, 6),
    ("function lle",            "function lle(",            100, 900, 3),
    ("dle definition",          "dle=",                    300, 700, 6),
    ("MAIL/AUTH review fields", "mailAuth",                150, 150, 8),
    ("auth field (review)",     ".auth",                   150, 150, 8),
    ("is_verified",             "is_verified",             150, 150, 5),
    ("email_verified",          "email_verified",          150, 150, 5),
    ("review.email",            "email:",                  150, 200, 8),
]


def load(path):
    if not os.path.exists(path):
        sys.exit(f"step16c: нет бандла {path}")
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

    w("=== STEP16.0c: авторизация GET-вызовов + источник id ===")
    w(f"bundle={BUNDLE} size={len(text)}")
    w("")

    for label, needle, left, right, limit in PROBES:
        pos = find_all(text, needle)
        w(f"### {label} ({needle!r}) — вхождений {len(pos)}")
        if not pos:
            w("")
            continue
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
