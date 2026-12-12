#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""extract_post_bodies.py — вытащить JSON-тела запросов для ВСЕХ /-/ajax/ путей
из экспорта Logger++ (Авто.ру), с маскировкой секретов/ПДн.

Выход:
  <outdir>/_all_bodies.txt          — по одному блоку на уникальный (path, body-shape)
  <outdir>/_schemas.txt             — сводка: path -> набор JSON-ключей (структура, без значений)
  <outdir>/_interesting.txt         — только эндпоинты из списка интереса (ownership/роли/платежи)

Usage:
  python extract_post_bodies.py logs/seller/LoggerPlusPlus.json 01-recon/filtered/bodies/seller
  python extract_post_bodies.py logs/buyer/LoggerPlusPlus.json  01-recon/filtered/bodies/buyer
"""
import json
import os
import re
import sys

CHUNK = 4 * 1024 * 1024
MARKER = '{"Entry":{"Tool":"'

SECRET_KEYS = re.compile(
    r'(?i)"(password|password_confirm|old_password|new_password|code|sms_code|'
    r'smsCode|confirmCode|otp|jwt|token|access_token|refresh_token|secret|api_key|'
    r'email|phone|phoneNumber|login|passport|snils|inn|card|pan|last4)"'
    r'(\s*:\s*)("(?:[^"\\]|\\.)*"|\d+)'
)
HDR_SECRET = re.compile(r'(?im)^(authorization|cookie|x-api-key|x-csrf-token)\s*:\s*.*$')
JWT_LIKE = re.compile(r'eyJ[A-Za-z0-9_\-]{5,}\.[A-Za-z0-9_\-]{5,}\.[A-Za-z0-9_\-]{5,}')
EMAIL_LIKE = re.compile(r'[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}')
PHONE_LIKE = re.compile(r'(?<!\d)\+?\d[\d\-\s()]{9,}\d(?!\d)')

# эндпоинты, где вероятен чужой объект / роль / деньги / ownership
INTEREST = (
    'chat', 'offer', 'poffer', 'publish', 'draft', 'lk', 'profile', 'billing',
    'payment', 'promocode', 'credit', 'vin', 'report', 'phone', 'complaint',
    'favorites', 'note', 'subscription', 'dealer', 'session', 'compare',
)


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


def redact(text):
    text = SECRET_KEYS.sub(lambda m: '"%s"%s"<REDACTED>"' % (m.group(1), m.group(2)), text)
    text = HDR_SECRET.sub(lambda m: m.group(1) + ': <REDACTED>', text)
    text = JWT_LIKE.sub('<REDACTED_JWT>', text)
    text = EMAIL_LIKE.sub('<REDACTED_EMAIL>', text)
    text = PHONE_LIKE.sub('<REDACTED_PHONE>', text)
    return text


def shape(body):
    """Структура JSON: ключи в отсортированном виде (значения не нужны)."""
    try:
        o = json.loads(body)
    except Exception:
        return None
    keys = []

    def walk(node, prefix=''):
        if isinstance(node, dict):
            for k, v in node.items():
                keys.append(prefix + k)
                if isinstance(v, (dict, list)):
                    walk(v, prefix + k + '.')
        elif isinstance(node, list):
            if node:
                walk(node[0], prefix + '[].')

    walk(o)
    return tuple(keys)


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        return 1
    src, outdir = sys.argv[1], sys.argv[2]
    os.makedirs(outdir, exist_ok=True)

    seen = set()
    schemas = {}
    allout, intr = [], []
    n = 0

    for raw in iter_records(src):
        try:
            o = json.loads(raw)
        except Exception:
            continue
        req = o.get('Request') or {}
        resp = o.get('Response') or {}
        method = (req.get('Method') or '').upper()
        pathq = req.get('PathQuery') or req.get('Path') or ''
        path = pathq.split('?', 1)[0]
        body = req.get('Body') or ''
        if method not in ('POST', 'PUT', 'PATCH', 'DELETE'):
            continue
        if not path.startswith('/-/ajax/') and 'graphql' not in path.lower():
            continue
        n += 1
        sh = shape(body)
        sig = (path, sh)
        if sig in seen:
            continue
        seen.add(sig)

        # схема
        schemas.setdefault(path, set())
        if sh:
            schemas[path].update(sh)

        blk = []
        blk.append('### %s %s' % (method, pathq))
        blk.append('### status=%s ctype=%s len=%s' % (
            resp.get('Status'), req.get('ContentType'), resp.get('Length')))
        blk.append('--- REQ BODY ---')
        blk.append(redact((body or '').strip())[:2500])
        rb = (resp.get('Body') or '').strip()
        if rb:
            blk.append('--- RESP (first 700) ---')
            blk.append(redact(rb)[:700])
        blk.append('')
        text = '\n'.join(blk)
        allout.append(text)
        if any(k in path.lower() for k in INTEREST):
            intr.append(text)

    with open(os.path.join(outdir, '_all_bodies.txt'), 'w', encoding='utf-8') as f:
        f.write('\n'.join(allout))
    with open(os.path.join(outdir, '_interesting.txt'), 'w', encoding='utf-8') as f:
        f.write('\n'.join(intr))
    with open(os.path.join(outdir, '_schemas.txt'), 'w', encoding='utf-8') as f:
        f.write('# path\tunique_body_shapes\tkeys\n')
        for p, ks in sorted(schemas.items()):
            f.write('%s\t%s\n' % (p, ', '.join(sorted(ks))))

    print('records=%d unique(path,shape)=%d -> %s' % (n, len(seen), outdir))
    return 0


if __name__ == '__main__':
    sys.exit(main())