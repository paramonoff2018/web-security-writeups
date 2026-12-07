#!/usr/bin/env python3
"""widget_html_sinks_exact.py — Шаг 11.4: ТОЧНАЯ выборка app-уровня dangerouslySetInnerHTML.

Отсекаем React-боилерплейт (react-dom проверки типов). Оставляем только места, где
разработчик MyReviews сам подаёт __html. Для каждого — определяем источник данных:
дата / текст отзыва / имя / ответ компании / конфиг.

Плюс: разбираем функции-форматтеры (un.n, he.n), которые возвращают HTML —
и проверяем, может ли в них попасть пользовательский ввод.
"""
import os
import re
import sys

W = sys.argv[1] if len(sys.argv) > 1 else '/tmp/mrwidget'
OUT = '_session/_tmp/widget_sinks_exact.txt'

BUNDLES = ['index.js', 'blockWidget.js', 'tileWidget.js',
           'customBadgeWidget.js', 'badgeWidget.js']

# признаки библиотечного кода react-dom (там dangerouslySetInnerHTML только валидируется)
LIB_MARKERS = ('Error(a(', 'Error(r(', 'Error(n(', 'Error(t(', '_wrapperState',
               'mustUseProperty', 'suppressContentEditableWarning')

out = []
def w(s=''):
    out.append(s)


def is_library(ctx):
    return any(mk in ctx for mk in LIB_MARKERS)


for b in BUNDLES:
    p = os.path.join(W, b)
    if not os.path.exists(p):
        continue
    src = open(p, encoding='utf-8', errors='replace').read()
    w('=' * 100)
    w(f'### {b} ({len(src)}b)')
    w('=' * 100)

    app_hits = []
    lib_hits = 0
    for m in re.finditer(r'dangerouslySetInnerHTML', src):
        a = max(0, m.start() - 320)
        bb = min(len(src), m.end() + 200)
        ctx = src[a:bb]
        if is_library(ctx):
            lib_hits += 1
            continue
        app_hits.append((m.start(), ctx))

    w(f'\n  библиотечных вхождений (react-dom): {lib_hits}')
    w(f'  ПРИКЛАДНЫХ вхождений: {len(app_hits)}')

    for i, (off, ctx) in enumerate(app_hits, 1):
        w(f'\n  --- [{i}] offset {off} ---')
        w('  ' + ctx.replace('\n', ' '))

    # ---- какие className рядом с app-синком ----
    w('\n  -- className рядом с прикладными синками --')
    for off, ctx in app_hits:
        cls = re.findall(r'className:\s*"([^"]{0,60})"', ctx)
        w(f'    offset {off}: {cls}')

    # ---- форматтеры даты: что возвращают ----
    w('\n  -- форматтеры, возвращающие HTML для даты --')
    for pat in (r'__html:\(0,(\w+)\.(\w+)\)\(([^)]{0,60})\)',):
        for m in re.finditer(pat, src):
            w(f'    {m.group(1)}.{m.group(2)}({m.group(3)})')
    w('')

open(OUT, 'w', encoding='utf-8').write('\n'.join(out) + '\n')
print('written', OUT)
