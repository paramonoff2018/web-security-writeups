#!/usr/bin/env python3
# step16_static_deep.py — Шаг 16.0b: семантика GET-веток привязки почты (UI-вызовы, гейты, тексты).
#
# Вопросы к бандлу:
#   1. Какой `this.path` у классов, где объявлены addMailAuth/confirmEmailAuth/addAuth?
#      (т.е. это review/* или что-то ещё)
#   2. Откуда берётся `id` в вызовах — id отзыва, id фирмы, id сервиса?
#   3. Какой UI-гейт (права) перед вызовом: F7("review.edit", firmId) или иное?
#   4. Человеческие строки рядом («Подтвердите почту», «Письмо отправлено») — что за фича.
#   5. Есть ли в формах/ответах поля is_mail_auth / mail_auth / email_auth (состояние привязки).
#
# Только str.find() в цикле, никаких регэкспов по 7.7 МБ одной строки.
#
# Usage: python3 _tools/step16_static_deep.py [bundle] [out]

import os
import sys

BUNDLE = sys.argv[1] if len(sys.argv) > 1 else "_session/_tmp/main.js"
OUT = sys.argv[2] if len(sys.argv) > 2 else "_session/_tmp/step16_static_deep.txt"

# (метка, needle, контекст_влево, контекст_вправо, максимум)
PROBES = [
    ("CALL addMailAuth(",      "addMailAuth(",      700, 700, 6),
    ("CALL confirmEmailAuth(", "confirmEmailAuth(", 900, 500, 6),
    ("CALL retryMailAuth(",    "retryMailAuth(",    600, 400, 6),
    ("CALL addAuth(",          "addAuth(",          700, 700, 6),
    ("CALL verifyEmail(",      "verifyEmail(",      600, 400, 6),
    ("CALL resendEmail(",      "resendEmail(",      600, 400, 6),
    # семантика
    ("PATH review",            "review/",           200, 200, 0),   # только счётчик
    ("mail-auth state fields", "mailAuth",          200, 200, 8),
    ("isMailAuth",             "isMailAuth",        200, 200, 6),
    ("emailAuth",              "emailAuth",         200, 200, 6),
]


def load(path):
    if not os.path.exists(path):
        sys.exit(f"step16b: нет бандла {path}")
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

    w("=== STEP16.0b static deep: привязка почты / авторизация площадок ===")
    w(f"bundle={BUNDLE} size={len(text)}")
    w("")

    for label, needle, left, right, limit in PROBES:
        pos = find_all(text, needle)
        w(f"### {label} — вхождений {len(pos)}")
        if limit == 0:
            w("  (только счётчик)")
            w("")
            continue
        if not pos:
            w("")
            continue
        shown = 0
        last = -10**9
        for p in pos:
            if p - last < 250:      # дедуп перекрытий
                continue
            last = p
            a, b = max(0, p - left), min(len(text), p + len(needle) + right)
            snip = text[a:b].replace("\n", " ")
            w(f"  [{shown+1}] @{p}")
            w(f"      …{snip}…")
            shown += 1
            if shown >= limit:
                break
        if len(pos) > shown:
            w(f"  … ещё {len(pos) - shown} вхождений не печатаю")
        w("")

    log.close()


if __name__ == "__main__":
    main()
