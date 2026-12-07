#!/usr/bin/env python3
"""widget_xss_trace.py — Шаг 11.3: трассировка review-description -> dangerouslySetInnerHTML.

Цель: понять, что за функция подаёт текст отзыва в __html, и есть ли в ней экранирование.

Ищем:
  1. точный контекст review-description (±1200) — откуда берутся xe и $
  2. кандидаты "подсветки": <mark>, highlight, replace( с HTML
  3. определение модуля un / функцию n в нём
  4. есть ли escape/encode перед вставкой
Только локальный файл.
"""
import os
import re
import sys

W = sys.argv[1] if len(sys.argv) > 1 else '/tmp/mrwidget'
B = 'index.js'
OUT = '_session/_tmp/widget_xss_trace.txt'
src = open(os.path.join(W, B), encoding='utf-8', errors='replace').read()

out = []
def w(s=''):
    out.append(s)

w(f'=== TRACE {B} ({len(src)}b) ===')

# ---------- 1. контекст review-description ----------
w('\n' + '=' * 90)
w('## 1. review-description: полный контекст')
w('=' * 90)
for i, m in enumerate(re.finditer(r'review-description', src), 1):
    a = max(0, m.start() - 1400)
    b = min(len(src), m.end() + 700)
    w(f'\n--- вхождение {i} (offset {m.start()}) ---')
    w(src[a:b].replace('\n', ' '))
    if i >= 4:
        break

# ---------- 2. признаки подсветки / HTML-сборки ----------
w('\n' + '=' * 90)
w('## 2. признаки "подсветки" поиска и ручной сборки HTML')
w('=' * 90)
for pat in (r'<mark', r'mark>', r'highlight', r'\.replace\(', r'<span', r'<b>', r'<strong'):
    ms = list(re.finditer(pat, src, re.I))
    w(f'\n[{pat}] -> {len(ms)}')
    for m in ms[:5]:
        w('   …' + src[max(0, m.start()-130):m.end()+130].replace('\n', ' ') + '…')

# ---------- 3. функция форматирования: ищем рядом с xe ----------
w('\n' + '=' * 90)
w('## 3. объявление xe / $ и вызов un.n')
w('=' * 90)
for pat in (r'un\.n\b', r'\bxe\s*=', r'\$\s*=\s*'):
    ms = list(re.finditer(pat, src))
    w(f'\n[{pat}] -> {len(ms)}')
    for m in ms[:6]:
        w('   …' + src[max(0, m.start()-160):m.end()+200].replace('\n', ' ') + '…')

# ---------- 4. escape-функции ----------
w('\n' + '=' * 90)
w('## 4. экранирование')
w('=' * 90)
for pat in ('escapeHtml', 'escape', '&amp;', '&lt;', '&gt;', '&quot;', '&#',
            'DOMPurify', 'sanitizeHtml', 'textContent'):
    w(f'  {pat}: {src.count(pat)}')

open(OUT, 'w', encoding='utf-8').write('\n'.join(out) + '\n')
print('written', OUT)
