#!/usr/bin/env python3
"""js_sinks.py — есть ли навигационный синк для image (href/window.open/download)
и что представляет собой whitelist MIME-метки на сервере (по бандлу).
Чтение только локальных файлов."""
import re, os

J = '/tmp/mr73js/js_2.js'
OUT = '_session/_tmp/render_js_sinks.txt'
src = open(J, encoding='utf-8', errors='replace').read()
out = []
w = out.append
w(f'=== JS SINKS {len(src)}b ===')

w('\n## 1. image как цель навигации (href / window.open / location)')
for pat in (r'href:[^,}]{0,60}\.image\b',
            r'window\.open\([^)]{0,80}image',
            r'location\.[a-z]+\s*=\s*[^;]{0,60}image'):
    ms = list(re.finditer(pat, src))
    w(f'/{pat}/ -> {len(ms)}')
    for m in ms[:5]:
        w('   …' + src[max(0, m.start()-90):m.end()+90].replace('\n', ' ') + '…')

w('\n## 2. шаблоны "<img" в HTML-строках (кто собирает HTML вручную)')
for i, m in enumerate(re.finditer(r'["\'`]([^"\'`]{0,40}<img[^"\'`]{0,160})', src), 1):
    w(f'  [{i}] ' + m.group(1)[:200])
    if i >= 8: break

w('\n## 3. клиентская валидация файла перед upload (accept/mime/размер)')
for pat in ('accept=', 'image/svg', 'image/png', 'image/jpeg', 'ALLOWED', 'allowedMime',
            'maxSize', 'fileSize', 'beforeUpload', 'onBeforeUpload'):
    w(f'  {pat}: {src.count(pat)}')
for m in list(re.finditer(r'accept:[^,}]{0,120}', src))[:6]:
    w('   accept → ' + m.group(0))

w('\n## 4. как читается файл перед отправкой (FileReader/readAsDataURL)')
for pat in ('readAsDataURL', 'readAsArrayBuffer', 'readAsText', 'FileReader', 'getBase64'):
    w(f'  {pat}: {src.count(pat)}')
for m in list(re.finditer(r'readAsDataURL', src))[:4]:
    w('   …' + src[max(0, m.start()-130):m.end()+170].replace('\n', ' ') + '…')

open(OUT, 'w', encoding='utf-8').write('\n'.join(out) + '\n')
print('ok')
