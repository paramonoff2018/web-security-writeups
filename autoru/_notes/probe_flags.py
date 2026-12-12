#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""probe_flags.py — вытащить ЗНАЧЕНИЯ конкретных флагов из тел запросов/ответов Logger++
(без вывода секретов). Нужен для проверки гипотез о модерации/квотах/ownership.

Usage: python probe_flags.py <json> <out.txt>
"""
import json
import re
import sys

CHUNK = 4 * 1024 * 1024
MARKER = '{"Entry":{"Tool":"'

# ключи, значения которых нас интересуют (регэксп по телу целиком)
KEYS = r'(is_on_moderation|hidden|can_view|quota_left|purchase_forbidden|redirect_phones|' \
       r'status|seller_type|user_ref|private_seller|trusted_dealer_calls_accepted|' \
       r'calls_and_messages_only_from_verified|chat_only|app2app_calls_disabled|' \
       r'is_hot|days_on_sale|availability|moderation_status|confirmed|is_official|' \
       r'payment_status|to_pay_price|amount|effective_price|base_price|product)'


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


def mask(t):
    t = re.sub(r'[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}', '<EMAIL>', t)
    t = re.sub(r'eyJ[A-Za-z0-9_\-]{5,}\.[A-Za-z0-9_\-]{5,}\.[A-Za-z0-9_\-]{5,}', '<JWT>', t)
    t = re.sub(r'(?<!\d)\+?\d[\d\-\s()]{9,}\d(?!\d)', '<PHONE>', t)
    t = re.sub(r'"(vin)"\s*:\s*"[^"]*"', r'"\1":"<VIN>"', t)
    return t


def main():
    src, out = sys.argv[1], sys.argv[2]
    lines = []
    pat = re.compile(r'"(?:%s)"\s*:\s*("(?:[^"\\]|\\.)*"|true|false|null|-?\d+(?:\.\d+)?|[{}\[\]])'
                     % KEYS)
    seen = set()
    for raw in iter_records(src):
        try:
            o = json.loads(raw)
        except Exception:
            continue
        req = o.get('Request') or {}
        resp = o.get('Response') or {}
        for which, blob in (('REQ', req.get('Body') or ''), ('RESP', resp.get('Body') or '')):
            if not blob:
                continue
            hits = []
            for m in pat.finditer(blob):
                key = re.search(r'"([^"]+)"', m.group(0)).group(1)
                val = m.group(0).split(':', 1)[1].strip()
                if key in ('status',) and val not in ('"REMOVED"', '"ACTIVE"', '"IN_STOCK"',
                                                      '"MODERATION"', '"BLOCKED"', '"SOLD"'):
                    continue
                hits.append(key + '=' + val[:40])
            if not hits:
                continue
            sig = (which, req.get('PathQuery') or '', tuple(hits[:12]))
            if sig in seen:
                continue
            seen.add(sig)
            lines.append('### %s %s' % (which, (req.get('PathQuery') or '')[:110]))
            lines.append('   ' + mask(', '.join(hits[:14]))[:1200])
    lines.append('\ntotal unique=%d' % len(seen))
    open(out, 'w', encoding='utf-8').write('\n'.join(lines))
    print('ok ->', out, 'unique=', len(seen))


if __name__ == '__main__':
    main()