#!/usr/bin/env python3
"""step8_bundle_scan.py — Шаг 8: статический разбор бандла кабинета.

Только str.find() в цикле (файл 7.7 МБ в одну строку — регэкспы дают
катастрофический перебор, урок шага 12).

Ищем:
  create-negative   — как форма создаёт негативный отзыв (поля, query)
  photo_upload      — как отправляется логотип/аватар (multipart? поле?)
  firm/create       — создание организации
  firm/update       — правка организации (логотип)
  logo              — контекст рендеринга логотипа (img src / css / href)
  .content          — как используется content файла (data-URI)

Usage: python3 _tools/step8_bundle_scan.py /tmp/mr8/main.js
"""
import sys

KW = ['create-negative', 'photo_upload', 'firm/create', 'firm/update',
      'firm/delete', 'review/image', 'logo']

CTX = 500


def main():
    path = sys.argv[1]
    s = open(path, encoding='utf-8', errors='replace').read()
    print(f"[bundle] {path} length={len(s)}")
    for kw in KW:
        print(f"\n{'='*70}\n===== KEYWORD: {kw}")
        i, n = 0, 0
        while n < 6:
            i = s.find(kw, i)
            if i < 0:
                break
            print(f"--- offset {i}")
            print(s[max(0, i - CTX):i + CTX])
            i += len(kw)
            n += 1
        if n == 0:
            print("(нет вхождений)")


if __name__ == '__main__':
    main()
