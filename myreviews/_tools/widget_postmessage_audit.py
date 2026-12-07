#!/usr/bin/env python3
"""widget_postmessage_audit.py — Шаг 11.5: postMessage + опасные синки в виджет-бандлах.

Почему это главный вектор для виджета:
  Загрузчик (customBadgeWidget.js / blockWidget.js / ...) исполняется НА ДОМЕНЕ КЛИЕНТА.
  Если он слушает message и что-то из данных исполняет/вставляет как HTML без проверки
  event.origin — это XSS в контексте сайта клиента (не MyReviews!).

Проверяем:
  1. addEventListener("message" / onmessage — есть ли проверка origin
  2. eval / new Function / document.write / setTimeout(string) / setAttribute(on*)
  3. href / src / location из полей данных (javascript: вектор)
  4. postMessage(..., "*") — куда и что отправляется
  5. определение форматтера даты (подтвердить, что это дата, а не текст)
"""
import os
import re
import sys

W = sys.argv[1] if len(sys.argv) > 1 else '/tmp/mrwidget'
OUT = '_session/_tmp/widget_postmessage_audit.txt'
BUNDLES = ['index.js', 'blockWidget.js', 'tileWidget.js',
           'customBadgeWidget.js', 'badgeWidget.js']

out = []
def w(s=''):
    out.append(s)


def show(src, m, before=260, after=260, label=''):
    a = max(0, m.start() - before)
    b = min(len(src), m.end() + after)
    w(f'    [{label}] …' + src[a:b].replace('\n', ' ') + '…')


for b in BUNDLES:
    p = os.path.join(W, b)
    if not os.path.exists(p):
        continue
    src = open(p, encoding='utf-8', errors='replace').read()
    w('=' * 100)
    w(f'### {b} ({len(src)}b)')
    w('=' * 100)

    # ---------- 1. message listeners ----------
    w('\n-- 1. message listeners --')
    n = 0
    for pat in (r'addEventListener\(\s*["\']message["\']', r'\.onmessage\s*=',
                r'["\']message["\']\s*,'):
        ms = list(re.finditer(pat, src))
        if ms:
            w(f'  /{pat}/ -> {len(ms)}')
        for m in ms:
            n += 1
            show(src, m, label=pat[:22])
    if n == 0:
        w('  message listeners НЕ найдено')

    # ---------- 2. origin-проверки ----------
    w('\n-- 2. проверки origin --')
    for pat in (r'\.origin', r'origin\s*[!=]==?\s*["\']', r'targetOrigin',
                r'allowedOrigin', r'postMessage\('):
        c = len(re.findall(pat, src))
        w(f'  /{pat}/ -> {c}')

    # ---------- 3. опасные исполняющие синки ----------
    w('\n-- 3. исполняющие синки --')
    for pat in (r'\beval\s*\(', r'new\s+Function\s*\(', r'document\.write\s*\(',
                r'setTimeout\s*\(\s*["\']', r'setInterval\s*\(\s*["\']',
                r'setAttribute\s*\(\s*["\']on', r'javascript:'):
        ms = list(re.finditer(pat, src))
        w(f'  /{pat}/ -> {len(ms)}')
        for m in ms[:4]:
            show(src, m, before=150, after=150, label=pat[:18])

    # ---------- 4. href/location из данных ----------
    w('\n-- 4. href / location из полей данных --')
    for pat in (r'href:\s*[a-zA-Z_$][\w$.]{0,30}', r'location\.href\s*=',
                r'location\.replace\(', r'location\.assign\('):
        ms = list(re.finditer(pat, src))
        w(f'  /{pat}/ -> {len(ms)}')
        seen = set()
        for m in ms:
            key = m.group(0)
            if key in seen:
                continue
            seen.add(key)
            show(src, m, before=90, after=140, label=pat[:16])
            if len(seen) >= 6:
                break

    # ---------- 5. postMessage отправка ----------
    w('\n-- 5. postMessage отправка (что и куда) --')
    for m in list(re.finditer(r'postMessage\s*\(', src))[:8]:
        show(src, m, before=120, after=200, label='postMessage')
    w('')

open(OUT, 'w', encoding='utf-8').write('\n'.join(out) + '\n')
print('written', OUT)
