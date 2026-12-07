#!/usr/bin/env python3
"""step8_purify_config.py — разбор конфигов DOMPurify в бандле кабинета.

Найдено: E6(e) = e.replace(/\\r?\\n/g,"<br>").split(/<br\\s*\\/?>/gi)
                      .map(x => b6.sanitize(x, C6)).join("<br>")
         I6 = Q6 = E6        (комментарии к идеям, content идей)
         j6 -> b6.sanitize(t, w6)  (AI-саммари)

Т.е. санитайзер ЕСТЬ. Вопрос: политика C6/w6/k6 не оставляет ли дыру
(ALLOWED_TAGS / ALLOWED_ATTR / ADD_ATTR / ALLOW_DATA_ATTR).

ВАЖНО: split("<br>") + отдельный sanitize каждого куска — классический источник
байпас-логики (мультичастный payload, где тег открыт в одном куске, закрыт в другом).
Проверяем именно это.

Usage: python3 _tools/step8_purify_config.py /tmp/mr8/main.js
"""
import sys

KEYS = ['C6=', 'w6=', 'k6=', 'b6=', 'ADD_ATTR', 'ALLOW_DATA_ATTR',
        'ALLOWED_URI_REGEXP', 'ALLOW_UNKNOWN_PROTOCOLS', 'USE_PROFILES']

CTX = 900


def main():
    s = open(sys.argv[1], encoding='utf-8', errors='replace').read()
    print(f"[bundle] length={len(s)}")
    for k in KEYS:
        print(f"\n{'=' * 70}\n===== {k!r}  (всего {s.count(k)})")
        i, n = 0, 0
        while n < 3:
            i = s.find(k, i)
            if i < 0:
                break
            print(f"--- off {i}")
            print(s[max(0, i - 200):i + CTX])
            i += len(k)
            n += 1


if __name__ == '__main__':
    main()
