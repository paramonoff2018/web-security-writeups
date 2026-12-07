#!/usr/bin/env python3
"""step8_contract_scan.py — Шаг 8: точный контракт update/create фирмы и удаление отзыва.

Ищем:
  'Firm[name]'      — какие поля шлёт update/create (есть ли photo_upload в update)
  'review/delete'   — можно ли удалить свой отзыв (нужно для отката)
  'create-negative' — точное написание (может быть иначе)
  'negative'        — как называется негативная ветка на фронте

Usage: python3 _tools/step8_contract_scan.py /tmp/mr8/main.js
"""
import sys

PATTERNS = ['Firm[name]', 'review/delete', 'negative', 'Firm[photo_upload]']
CTX = 450


def main():
    s = open(sys.argv[1], encoding='utf-8', errors='replace').read()
    print(f"[bundle] length={len(s)}")
    for p in PATTERNS:
        print(f"\n{'=' * 70}\n===== PATTERN: {p}")
        i, n = 0, 0
        while n < 6:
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
