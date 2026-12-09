#!/usr/bin/env python3
"""
parse_loggerpp.py — потоковый разбор экспорта Burp Logger++ (JSON-массив).

Стратегия: файл режется по маркеру начала записи '{"Entry":{"Tool":"',
каждая запись разбирается json.loads отдельно (~0.7 МБ памяти на запись).
Тела (AsBase64) НЕ декодируются. Из заголовков берутся только флаги
(есть ли Authorization/Bearer, Cookie, X-Bug-Bounty) — значения токенов
никуда не пишутся.

Usage:
  python3 _notes/parse_loggerpp.py LoggerPlusPlus.json 01-recon/filtered
"""
import collections
import json
import os
import re
import sys

CHUNK = 4 * 1024 * 1024
MARKER = '{"Entry":{"Tool":"'

UUID_RE = re.compile(r'[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}')
NUM_RE = re.compile(r'(?<=/)\d+(?=/|$)')

STATIC_EXT = {
    '.js', '.mjs', '.css', '.png', '.jpg', '.jpeg', '.gif', '.svg', '.ico', '.webp',
    '.woff', '.woff2', '.ttf', '.eot', '.map', '.mp4', '.webm', '.mov', '.avif',
    '.bmp', '.pdf', '.wasm',
}


def iter_records(path):
    """Потоково выдаёт JSON-строки отдельных записей Logger++."""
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


def norm_path(p):
    p = p.split('?', 1)[0]
    p = UUID_RE.sub('{uuid}', p)
    p = NUM_RE.sub('{int}', p)
    return p


def parse_record(raw):
    try:
        o = json.loads(raw)
    except Exception:
        return None
    req = o.get('Request') or {}
    resp = o.get('Response') or {}
    entry = o.get('Entry') or {}
    url = req.get('URL') or ''
    if not url:
        return None
    pathq = req.get('PathQuery') or req.get('Path') or '/'
    hdrs = (req.get('Headers') or '').lower()
    return {
        'tool': entry.get('Tool') or '',
        'host': req.get('Hostname') or '',
        'method': (req.get('Method') or '').upper(),
        'pathq': pathq,
        'path': pathq.split('?', 1)[0],
        'status': str(resp.get('Status') or ''),
        'mime': resp.get('MimeType') or '',
        'time': req.get('Time') or '',
        'rlen': str(resp.get('Length') or ''),
        'bearer': 1 if ('authorization:' in hdrs and 'bearer' in hdrs) else 0,
        'cookie': 1 if 'cookie:' in hdrs else 0,
        'bb': 1 if 'x-bug-bounty' in hdrs else 0,
    }


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        return 1
    src, outdir = sys.argv[1], sys.argv[2]
    os.makedirs(outdir, exist_ok=True)

    agg = collections.defaultdict(lambda: {
        'n': 0, 'status': collections.Counter(), 'bearer': 0, 'cookie': 0, 'bb': 0,
        'mime': collections.Counter(), 'qkeys': set(), 'tmin': None, 'tmax': None,
    })
    rows = []
    hosts = collections.Counter()
    other = collections.Counter()
    tools = collections.Counter()
    qvalues = collections.defaultdict(collections.Counter)
    bad = 0
    total = 0
    static = 0

    for raw in iter_records(src):
        r = parse_record(raw)
        if r is None:
            bad += 1
            continue
        total += 1
        path = r['path']
        key = (r['host'], r['method'], norm_path(path))
        a = agg[key]
        a['n'] += 1
        a['status'][r['status']] += 1
        a['mime'][r['mime']] += 1
        a['bearer'] += r['bearer']
        a['cookie'] += r['cookie']
        a['bb'] += r['bb']
        t = r['time']
        if t:
            if a['tmin'] is None or t < a['tmin']:
                a['tmin'] = t
            if a['tmax'] is None or t > a['tmax']:
                a['tmax'] = t
        if '?' in r['pathq']:
            for pair in r['pathq'].split('?', 1)[1].split('&'):
                if not pair:
                    continue
                k, _, v = pair.partition('=')
                a['qkeys'].add(k)
                qvalues[(r['method'], norm_path(path), k)][v[:60]] += 1
        hosts[r['host']] += 1
        tools[r['tool']] += 1
        if os.path.splitext(path)[1].lower() in STATIC_EXT:
            static += 1
        elif not (path.startswith('/v1/') or path.startswith('/api/')):
            other[(r['host'], norm_path(path))] += 1
        rows.append((t, r['host'], r['method'], r['pathq'], r['status'], r['mime'],
                     r['rlen'], r['bearer'], r['cookie']))

    with open(os.path.join(outdir, 'api-map.txt'), 'w', encoding='utf-8') as f:
        f.write('# host\tmethod\tpath\tcount\tstatuses\tauth B=Bearer C=Cookie BB=header'
                '\tmime\tquery_keys\twindow\n')
        for (host, method, path), a in sorted(agg.items(), key=lambda kv: (-kv[1]['n'], kv[0])):
            st = ','.join(f'{k or "?"}x{v}' for k, v in a['status'].most_common(5))
            mime = ','.join(m for m, _ in a['mime'].most_common(2))
            f.write(f'{host}\t{method}\t{path}\t{a["n"]}\t{st}\tB{a["bearer"]}/C{a["cookie"]}/BB{a["bb"]}'
                    f'\t{mime}\t{",".join(sorted(a["qkeys"]))}\t{a["tmin"]} .. {a["tmax"]}\n')

    rows.sort(key=lambda r: r[0])
    with open(os.path.join(outdir, 'endpoints-detail.txt'), 'w', encoding='utf-8') as f:
        f.write('# time\thost\tmethod\tpath+query\tstatus\tmime\tlen\tbearer\tcookie\n')
        for r in rows:
            f.write('\t'.join(str(x) for x in r) + '\n')

    with open(os.path.join(outdir, 'params.txt'), 'w', encoding='utf-8') as f:
        f.write('# method\tpath\tparam\tobserved_values(count)\n')
        for (method, path, k), ctr in sorted(qvalues.items()):
            vals = ', '.join(f'{v or "<empty>"}({c})' for v, c in ctr.most_common(8))
            f.write(f'{method}\t{path}\t{k}\t{vals}\n')

    with open(os.path.join(outdir, 'hosts.txt'), 'w', encoding='utf-8') as f:
        f.write('host\tcount\n')
        for h, c in hosts.most_common():
            f.write(f'{h}\t{c}\n')
        f.write('\n# other (non /v1) paths\nhost\tpath\tcount\n')
        for (h, p), c in other.most_common(200):
            f.write(f'{h}\t{p}\t{c}\n')

    with open(os.path.join(outdir, 'summary.txt'), 'w', encoding='utf-8') as f:
        f.write(f'total_entries={total}\nunparsed={bad}\nstatic_assets={static}\n'
                f'unique_endpoints={len(agg)}\nunique_hosts={len(hosts)}\ntools={dict(tools)}\n')
        f.write('status_overall:\n')
        for k, v in collections.Counter(r[4] for r in rows).most_common():
            f.write(f'  {k or "?"}\t{v}\n')
        f.write('auth_overall: bearer=%d cookie=%d bb_header=%d\n' % (
            sum(r[7] for r in rows), sum(r[8] for r in rows),
            sum(a['bb'] for a in agg.values())))
        f.write('top_hosts:\n')
        for h, c in hosts.most_common(20):
            f.write(f'  {h}\t{c}\n')

    print(f'OK entries={total} unparsed={bad} static={static} endpoints={len(agg)} hosts={len(hosts)}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
