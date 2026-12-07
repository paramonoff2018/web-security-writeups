#!/usr/bin/env python3
"""widget_msg_handler_extract.py — Шаг 11.6: полный разбор обработчика postMessage.

Задача: вытащить ЦЕЛИКОМ функцию-обработчик message и место её регистрации,
и определить, проверяется ли event.origin / event.source перед применением данных.

Почему критично: загрузчик виджета исполняется на домене КЛИЕНТА. Если он применит
присланные извне стили/конфиг без проверки origin — это воздействие на чужой сайт.

Никаких запросов к цели: только локальный файл бандла.
"""
import os
import re
import sys

W = sys.argv[1] if len(sys.argv) > 1 else '/tmp/mrwidget'
OUT = '_session/_tmp/widget_msg_handler.txt'
B = 'index.js'
src = open(os.path.join(W, B), encoding='utf-8', errors='replace').read()

out = []
def w(s=''):
    out.append(s)

w(f'=== MESSAGE HANDLER EXTRACT ({B}, {len(src)}b) ===')

# ---------- 1. все места регистрации слушателя message ----------
w('\n' + '=' * 90)
w('## 1. регистрация слушателя "message"')
w('=' * 90)
for pat in (r'addEventListener\("message"', r"addEventListener\('message'",
            r'_eventBus\.subscribe\("message"', r'iframeMessageHandler'):
    ms = list(re.finditer(pat, src))
    w(f'\n[{pat}] -> {len(ms)}')
    for m in ms:
        a = max(0, m.start() - 400)
        b = min(len(src), m.end() + 500)
        w('  …' + src[a:b].replace('\n', ' ') + '…\n')

# ---------- 2. полный текст обработчика ----------
# он присваивается: var i = function(e) {...}  и затем subscribe("message", i)
w('\n' + '=' * 90)
w('## 2. тело обработчика (ищем объявление перед subscribe)')
w('=' * 90)
idx = src.find('_eventBus.subscribe("message"')
if idx == -1:
    w('  subscribe("message") не найден')
else:
    # обработчик объявлен выше; берём широкое окно назад
    a = max(0, idx - 3000)
    w(src[a:idx + 200].replace('\n', ' '))

# ---------- 3. есть ли проверка origin внутри окна обработчика ----------
w('\n' + '=' * 90)
w('## 3. проверка origin/source рядом с обработчиком')
w('=' * 90)
if idx != -1:
    win = src[max(0, idx - 4000):idx + 500]
    for pat in (r'\.origin', r'\.source', r'origin\s*[!=]==', r'event\.origin',
                r'e\.origin', r'data\.type', r'\.data\b'):
        ms = list(re.finditer(pat, win))
        w(f'  /{pat}/ -> {len(ms)}')
        for m in ms[:6]:
            w('     …' + win[max(0, m.start()-120):m.end()+160].replace('\n', ' ') + '…')

# ---------- 4. addFontForWidget: что делает со styles ----------
w('\n' + '=' * 90)
w('## 4. addFontForWidget — применение стилей')
w('=' * 90)
for m in list(re.finditer(r'addFontForWidget\s*=\s*function|addFontForWidget\s*\(', src))[:4]:
    a = max(0, m.start() - 200)
    b = min(len(src), m.end() + 900)
    w('\n--- …' + src[a:b].replace('\n', ' ') + '…')

# ---------- 5. config.styles -> innerHTML ----------
w('\n' + '=' * 90)
w('## 5. config.styles -> <style>.innerHTML')
w('=' * 90)
for m in list(re.finditer(r'\.styles', src))[:12]:
    a = max(0, m.start() - 200)
    b = min(len(src), m.end() + 260)
    ctx = src[a:b].replace('\n', ' ')
    if 'innerHTML' in ctx or 'appendChild' in ctx or 'createElement("style")' in ctx:
        w('\n--- ' + ctx + '…')

open(OUT, 'w', encoding='utf-8').write('\n'.join(out) + '\n')
print('written', OUT)
