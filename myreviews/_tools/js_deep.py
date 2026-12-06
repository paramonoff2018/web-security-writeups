#!/usr/bin/env python3
"""js_deep.py — быстрый анализ SPA-бандла: контексты dangerouslySetInnerHTML,
потребление поля image/image.content, наличие санитайзера.
Только чтение локального файла бандла (скачан публичным GET)."""
import re, sys, os

J = '/tmp/mr73js/js_2.js'
OUT = '_session/_tmp/render_js_deep.txt'
if not os.path.exists(J):
    sys.exit(f'нет {J}')

src = open(J, encoding='utf-8', errors='replace').read()
out = []
def w(s=''):
    out.append(s)

w(f'=== JS DEEP {len(src)} bytes ===')

# 1. dangerouslySetInnerHTML контексты
w('\n## dangerouslySetInnerHTML — все вхождения (контекст ±130)')
for i, m in enumerate(re.finditer(r'dangerouslySetInnerHTML', src), 1):
    a, b = max(0, m.start()-130), min(len(src), m.end()+90)
    ctx = src[a:b].replace('\n', ' ')
    w(f'[{i}] …{ctx}…')
    if i >= 25: break

# 2. innerHTML (не React) рядом с image/review/answer/message
w('\n## innerHTML рядом с динамикой')
for i, m in enumerate(re.finditer(r'\.innerHTML\s*=', src), 1):
    a, b = max(0, m.start()-120), min(len(src), m.end()+90)
    ctx = src[a:b].replace('\n', ' ')
    if re.search(r'image|photo|logo|review|answer|message|content|text|html', ctx, re.I):
        w(f'[{i}] …{ctx}…')
    if i >= 40: break

# 3. санитайзеры
w('\n## санитайзеры')
for p in ('DOMPurify', 'sanitize', 'sanitizeHtml', 'xss(', 'escapeHtml',
          'createContextualFragment', 'insertAdjacentHTML', 'srcdoc', 'document.write'):
    w(f'  {p}: {src.count(p)}')

# 4. где рендерится firm logo: ищем элементы вокруг '.image' с firm-контекстом
w('\n## потребление поля image (не CSS data:image)')
pats = [r'\{src:[a-zA-Z_$][\w$.]{0,18}\.image\}',
        r'image\.content',
        r'middle_page_config',
        r'photo_upload',
        r'\.image\b']
for p in pats:
    ms = list(re.finditer(p, src))
    w(f'\n### /{p}/ -> {len(ms)}')
    for m in ms[:6]:
        a, b = max(0, m.start()-110), min(len(src), m.end()+110)
        w('   …' + src[a:b].replace('\n', ' ') + '…')

# 5. есть ли вставка image в HTML-строку (img src внутри шаблона)
w('\n## image внутри HTML-строки (шаблон "<img")')
for i, m in enumerate(re.finditer(r'["\'`][^"\'`]{0,80}<img[^"\'`]{0,200}', src), 1):
    w('  [' + str(i) + '] ' + m.group(0)[:240])
    if i >= 10: break

open(OUT, 'w', encoding='utf-8').write('\n'.join(out) + '\n')
print('written', OUT)
