#!/usr/bin/env python3
"""step8_article_scan.py — Шаг 8: как рендерятся текстовые поля фирмы.

Контракт firm/create|update (из бандла) принимает, кроме name/address/type:
  Firm[article], Firm[brand], Firm[product_category], Firm[parent_id]

Вопрос: article — это «статья о компании» (вероятно rich-text/HTML).
Если сервер не санитизирует, а фронт вставляет как HTML -> stored XSS
на ПУБЛИЧНОЙ карточке (её видят клиенты).

Ищем: article, dangerouslySetInnerHTML, __html — и смотрим, ЧТО попадает в __html.

Только str.find() в цикле: бандл 7.7 МБ в одну строку.
Usage: python3 _tools/step8_article_scan.py /tmp/mr8/main.js
"""
import sys

PATTERNS = ['article', '__html', 'dangerouslySetInnerHTML']
CTX = 380
LIMIT = 12


def main():
    s = open(sys.argv[1], encoding='utf-8', errors='replace').read()
    print(f"[bundle] length={len(s)}")
    for p in PATTERNS:
        print(f"\n{'=' * 70}\n===== PATTERN: {p}  (первые {LIMIT})")
        i, n = 0, 0
        while n < LIMIT:
            i = s.find(p, i)
            if i < 0:
                break
            print(f"--- off {i}")
            print(s[max(0, i - CTX):i + CTX])
            i += len(p)
            n += 1
        print(f"[всего вхождений: {s.count(p)}]")


if __name__ == '__main__':
    main()
