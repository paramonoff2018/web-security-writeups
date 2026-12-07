#!/usr/bin/env python3
"""widget_eventbus_origin.py — Шаг 11.7: где нативный message-событие попадает в шину
и фильтруется ли origin.

Логика виджета: window.addEventListener("message", ...) -> _eventBus.publish("message", data)
                                             -> handler(sendStylesAction, styles)

Если publish передаёт e.data и НЕ проверяет e.origin, то любая страница, в которую
встроен виджет (или любое окно, имеющее ссылку на него), может прислать конфиг.

Ищем по ВСЕМ бандлам: определение eventBus, нативный листенер, любые проверки origin.
"""
import os
import re
import sys

W = sys.argv[1] if len(sys.argv) > 1 else '/tmp/mrwidget'
OUT = '_session/_tmp/widget_eventbus_origin.txt'
BUNDLES = ['index.js', 'blockWidget.js', 'tileWidget.js',
           'customBadgeWidget.js', 'badgeWidget.js']

out = []
def w(s=''):
    out.append(s)


for b in BUNDLES:
    p = os.path.join(W, b)
    if not os.path.exists(p):
        continue
    src = open(p, encoding='utf-8', errors='replace').read()
    w('=' * 100)
    w(f'### {b} ({len(src)}b)')
    w('=' * 100)

    # --- 1. любые варианты нативного листенера message ---
    w('\n-- 1. нативный листенер message (все варианты записи) --')
    found = 0
    for pat in (r'addEventListener\(\s*["\'`]message["\'`]',
                r'onmessage\s*=',
                r'\bmessage\s*:\s*function'):
        for m in re.finditer(pat, src):
            ctx = src[max(0, m.start()-200):m.end()+400]
            # отсечь React-планировщик (MessageChannel)
            if 'unstable_now' in ctx or 'port2' in ctx or 'forceFrameRate' in ctx:
                continue
            found += 1
            w(f'\n  [{pat}] offset {m.start()}')
            w('  …' + ctx.replace('\n', ' ') + '…')
    if not found:
        w('  нативных листенеров message нет')

    # --- 2. определение шины: publish/subscribe/listeners ---
    w('\n-- 2. определение _eventBus (publish/subscribe) --')
    for m in list(re.finditer(r'publish\s*[:=]\s*function|subscribe\s*[:=]\s*function', src))[:4]:
        w('\n  …' + src[max(0, m.start()-300):m.end()+500].replace('\n', ' ') + '…')

    # --- 3. ВСЕ проверки origin в бандле с контекстом ---
    w('\n-- 3. все .origin с контекстом --')
    for m in re.finditer(r'\.origin', src):
        ctx = src[max(0, m.start()-180):m.end()+180].replace('\n', ' ')
        w('  …' + ctx + '…')
    w('')

open(OUT, 'w', encoding='utf-8').write('\n'.join(out) + '\n')
print('written', OUT)
