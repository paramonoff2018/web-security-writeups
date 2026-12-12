#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""headers.py — собрать уникальные ЗАГОЛОВКИ ОТВЕТОВ по хостам (без cookie/token значений).

Нужно, чтобы понять backend/прокси/CDN и флаги cookie (Wappalyzer backend не показал).
"""
import collections
import json
import re
import sys

CHUNK = 4 * 1024 * 1024
MARKER = '{"Entry":{"Tool":"'

SECRET_HDR = re.compile(r'(?im)^(set-cookie|authorization|x-csrf-token)\s*:\s*.*$')
INTEREST = re.compile(r'(?i)^(server|x-powered-by|via|x-cache|x-served-by|x-request-id|'
                      r'content-type|set-cookie|x-frame-options|content-security-policy|'
                      r'strict-transport-security|x-content-type-options|referrer-policy|'
                      r'access-control-allow-origin|x-vhost|x-backend|x-upstream|cf-ray|'
                      r'x-yandex-|x-varnish|server-timing|x-runtime|permissions-policy)')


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
    per_host = collections.defaultdict(collections.Counter)
    cookies = collections.Counter()
    for raw in iter_records(src):
        try:
            o = json.loads(raw)
        except Exception:
            continue
        req = o.get('Request') or {}
        resp = o.get('Response') or {}
        host = req.get('Hostname') or ''
        hdrs = resp.get('Headers') or ''
        if not hdrs:
            continue
        for line in hdrs.replace('\r\n', '\n').split('\n'):
            if ':' not in line:
                continue
            name, _, val = line.partition(':')
            name = name.strip()
            val = val.strip()
            if not INTEREST.match(name):
                continue
            if name.lower() == 'set-cookie':
                # только имя и флаги, значение = <value>
                cname = val.split('=', 1)[0]
                flags = [f for f in ('httponly', 'secure', 'samesite', 'domain', 'path',
                                     'max-age', 'expires') if f in val.lower()]
                cookies['%s [%s]' % (cname, ','.join(flags))] += 1
                continue
            per_host[host]['%s: %s' % (name, val[:90])] += 1
    lines = []
    for host in sorted(per_host):
        lines.append('===== %s =====' % host)
        for h, c in per_host[host].most_common(14):
            lines.append('  %-100s x%d' % (h[:100], c))
        lines.append('')
    lines.append('===== SET-COOKIE (имена + флаги, значения скрыты) =====')
    for c, n in cookies.most_common(30):
        lines.append('  %-70s x%d' % (c, n))
    open(out, 'w', encoding='utf-8').write('\n'.join(lines))
    print('ok ->', out, 'hosts=', len(per_host), 'cookies=', len(cookies))


if __name__ == '__main__':
    main()