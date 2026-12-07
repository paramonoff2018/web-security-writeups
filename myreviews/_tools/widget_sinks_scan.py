#!/usr/bin/env python3
"""widget_sinks_scan.py — Шаг 11.2: статический анализ виджет-бандлов на stored XSS.

Вектор: виджет вставляется на сайт КЛИЕНТА. Если текст отзыва / имя автора / ответ
компании попадает в HTML-синк (innerHTML, dangerouslySetInnerHTML, insertAdjacentHTML,
srcdoc, document.write, outerHTML), то HTML из отзыва исполнится на домене клиента.

Что делает:
  1. по каждому бандлу: ищет HTML-синки и печатает контекст ±160 симв.
  2. ищет React-создание элементов с dangerouslySetInnerHTML и определяет, ЧТО в него идёт.
  3. ищет санитайзеры (DOMPurify, escapeHtml, sanitize) — их наличие/отсутствие важно.
  4. отдельно: поля отзыва (message, text, username, name, author, answer, content)
     в контексте HTML-синков.

Только локальные файлы. Никаких запросов к цели.
"""
import os
import re
import sys

W = sys.argv[1] if len(sys.argv) > 1 else '/tmp/mrwidget'
OUT = '_session/_tmp/widget_sinks_scan.txt'

# настоящие бандлы (4038 б — SPA-заглушка)
BUNDLES = ['index.js', 'blockWidget.js', 'tileWidget.js',
           'customBadgeWidget.js', 'badgeWidget.js']

SINKS = [
    r'dangerouslySetInnerHTML',
    r'\.innerHTML\s*=',
    r'\.outerHTML\s*=',
    r'insertAdjacentHTML',
    r'document\.write',
    r'srcdoc',
    r'createContextualFragment',
]

SANITIZERS = ['DOMPurify', 'sanitize', 'escapeHtml', 'escapeHTML', 'xssFilter',
              'purify', 'encodeURIComponent', 'textContent']

FIELDS = ['message', 'review_text', 'text', 'username', 'author', 'answer',
          'content', 'title', 'description', 'name']

out = []
def w(s=''):
    out.append(s)


def ctx(src, m, before=160, after=160):
    a = max(0, m.start() - before)
    b = min(len(src), m.end() + after)
    return src[a:b].replace('\n', ' ').replace('\r', ' ')


for b in BUNDLES:
    p = os.path.join(W, b)
    if not os.path.exists(p):
        w(f'\n### {b}: НЕТ ФАЙЛА')
        continue
    src = open(p, encoding='utf-8', errors='replace').read()
    w('=' * 100)
    w(f'### {b}  ({len(src)} байт)')
    w('=' * 100)

    # --- 1. HTML-синки ---
    w('\n-- 1. HTML-синки --')
    total = 0
    for pat in SINKS:
        ms = list(re.finditer(pat, src))
        if not ms:
            continue
        total += len(ms)
        w(f'\n  [{pat}] -> {len(ms)}')
        for m in ms[:6]:
            w('    …' + ctx(src, m) + '…')
    if total == 0:
        w('  HTML-синков не найдено (React text-only рендер)')
    w(f'\n  ИТОГО вхождений синков: {total}')

    # --- 2. санитайзеры ---
    w('\n-- 2. санитайзеры/экранирование --')
    for s in SANITIZERS:
        c = src.count(s)
        if c:
            w(f'  {s}: {c}')

    # --- 3. поля отзыва рядом с HTML-синками (окно 400 симв) ---
    w('\n-- 3. поля отзыва в окне ±400 от HTML-синка --')
    hits = 0
    for pat in SINKS:
        for m in re.finditer(pat, src):
            a = max(0, m.start() - 400)
            b = min(len(src), m.end() + 400)
            win = src[a:b]
            for f in FIELDS:
                for fm in re.finditer(r'[\w$.\[\]]{0,25}\b' + re.escape(f) + r'\b', win):
                    hits += 1
                    if hits <= 25:
                        w(f'  [{pat} ~ {f}] ' + win[max(0, fm.start()-90):fm.end()+90]
                          .replace('\n', ' ') + '…')
    if hits == 0:
        w('  совпадений нет')
    w(f'  всего совпадений: {hits}')

    # --- 4. React-компоненты с dangerouslySetInnerHTML: что внутрь ---
    w('\n-- 4. dangerouslySetInnerHTML: содержимое __html --')
    n = 0
    for m in re.finditer(r'__html\s*:\s*([^,}]{0,140})', src):
        n += 1
        w(f'  [{n}] __html: ' + m.group(1).replace('\n', ' ')[:140])
    if n == 0:
        w('  __html не найден')

    w('')

open(OUT, 'w', encoding='utf-8').write('\n'.join(out) + '\n')
print('written', OUT, len(out), 'lines')
