#!/usr/bin/env python3
"""step8_sanitizer_check.py — что такое Q6 / I6 / j6 ?

В бандле кабинета найдены три вставки HTML из пользовательских данных:
  dangerouslySetInnerHTML:{__html: Q6(i.content)}   -- content ИДЕИ
  dangerouslySetInnerHTML:{__html: I6(o)}           -- комментарий к идее
  dangerouslySetInnerHTML:{__html: j6(de)}          -- AI-саммари отзыва

Вопрос: Q6/I6/j6 — это санитайзер (DOMPurify/sanitize-html) или identity?
Если identity -> stored XSS в разделе «идеи» (публичный?).

Ищем определения: "Q6=", "I6=", "j6=", "function Q6", "DOMPurify", "sanitize".
Usage: python3 _tools/step8_sanitizer_check.py /tmp/mr8/main.js
"""
import sys

DEFS = ['Q6=', 'I6=', 'j6=', 'Q6 =', 'I6 =', 'j6 =']
VENDOR = ['DOMPurify', 'dompurify', 'sanitize-html', 'sanitizeHtml', 'xss-filters']

CTX = 420


def main():
    s = open(sys.argv[1], encoding='utf-8', errors='replace').read()
    print(f"[bundle] length={len(s)}\n")

    for d in DEFS:
        print(f"\n===== DEF: {d!r}  (всего {s.count(d)})")
        i, n = 0, 0
        while n < 4:
            i = s.find(d, i)
            if i < 0:
                break
            print(f"--- off {i}")
            print(s[max(0, i - CTX):i + CTX])
            i += len(d)
            n += 1

    print("\n\n" + "=" * 70)
    print("===== САНИТАЙЗЕРЫ В БАНДЛЕ")
    for v in VENDOR:
        print(f"  {v}: {s.count(v)}")


if __name__ == '__main__':
    main()
