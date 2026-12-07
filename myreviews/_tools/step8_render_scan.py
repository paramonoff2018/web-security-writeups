#!/usr/bin/env python3
"""step8_render_scan.py — Шаг 8: где рендерится логотип фирмы (stored XSS?).

Только str.find() в цикле: бандл 7.7 МБ в одну строку, регэксп .{0,N} = катастрофа.

Ищем контексты использования поля image у фирмы:
  firm.image / .image} / image.content / data:image / img src
и сравниваем с тем, что уже установлено для профиля (7.3: только {src:...}).

Usage: python3 _tools/step8_render_scan.py /tmp/mr8/main.js
"""
import sys

PATTERNS = [
    'image.content',
    'firm.image',
    'company.image',
    'data:image',
    'srcAvatar',
    'middle_page_config',
]

CTX = 320


def main():
    path = sys.argv[1]
    s = open(path, encoding='utf-8', errors='replace').read()
    print(f"[bundle] length={len(s)}")
    for p in PATTERNS:
        print(f"\n{'=' * 70}\n===== PATTERN: {p}")
        i, n = 0, 0
        while n < 8:
            i = s.find(p, i)
            if i < 0:
                break
            print(f"--- off {i}")
            print(s[max(0, i - CTX):i + CTX])
            i += len(p)
            n += 1
        if n == 0:
            print('(нет вхождений)')


if __name__ == '__main__':
    main()
