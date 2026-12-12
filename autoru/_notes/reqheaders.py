#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""reqheaders.py — имена заголовков запросов для POST /-/ajax/* (есть ли CSRF-токен/Origin)."""
import collections
import json
import sys

CHUNK = 4 * 1024 * 1024
MARKER = '{"Entry":{"Tool":"'
SKIP = {'host', 'content-length', 'connection', 'accept-encoding', 'user-agent',
        'accept-language', 'accept', 'cookie'}


def iter_records(path):
    buf = ''
    with open(path, 'r', encoding='utf-8-sig', errors='replace') as fh:
        while True:
            data = fh.read(CHUNK)
            if not data:
                break
            buf += data
            parts = buf.split(MARKER)
            if len(parts) == 1:
                if len(buf) > 2 * len(MARKER):
                    buf = buf[-len(MARKER):]
                continue
            for piece in parts[1:-1]:
                yield MARKER + piece.rstrip().rstrip(',')
            buf = MARKER + parts[-1]
    if buf.startswith(MARKER) and len(buf) > len(MARKER) + 2:
        yield buf.rstrip().rstrip(',')


def main():
    src, out = sys.argv[1], sys.argv[2]
    names = collections.Counter()
    origin_vals = collections.Counter()
    has_csrf = collections.Counter()
    n = 0
    for raw in iter_records(src):
        try:
            o = json.loads(raw)
        except Exception:
            continue
        req = o.get('Request') or {}
        if (req.get('Method') or '').upper() != 'POST':
            continue
        path = req.get('PathQuery') or ''
        if not path.startswith('/-/ajax/'):
            continue
        n += 1
        hdrs = (req.get('Headers') or '').replace('\r\n', '\n').split('\n')
        got_csrf = False
        for line in hdrs:
            if ':' not in line:
                continue
            name, _, val = line.partition(':')
            ln = name.strip().lower()
            if ln in SKIP:
                continue
            names[ln] += 1
            if ln in ('origin', 'referer'):
                origin_vals['%s: %s' % (ln, val.strip()[:40])] += 1
            if 'csrf' in ln or 'xsrf' in ln:
                got_csrf = True
        has_csrf['with_csrf_token' if got_csrf else 'no_csrf_token'] += 1
    lines = ['POST /-/ajax/* total=%d' % n, '', '-- header names --']
    for h, c in names.most_common(30):
        lines.append('  %-32s x%d' % (h, c))
    lines.append('\n-- origin/referer --')
    for h, c in origin_vals.most_common(12):
        lines.append('  %-60s x%d' % (h, c))
    lines.append('\n-- csrf --')
    for h, c in has_csrf.most_common():
        lines.append('  %-20s x%d' % (h, c))
    open(out, 'w', encoding='utf-8').write('\n'.join(lines))
    print('ok', out, 'posts=', n)


if __name__ == '__main__':
    main()