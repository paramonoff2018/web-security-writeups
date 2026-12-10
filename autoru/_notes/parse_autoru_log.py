#!/usr/bin/env python3
"""parse_autoru_log.py — фильтрация экспорта Burp/Logger++ для Авто.ру.

Отличия от myreviews-версии:
  * хосты берутся из scope.txt (маски *.auto.ru и т.п.), а не захардкожены;
  * разбирает папки аккаунтов logs/seller|buyer и пишет выжимку в
    01-recon/filtered/seller|buyer/ раздельно;
  * понимает формат Logger++ ({"Entry":..., "Request":..., "Response":...})
    и «плоский» формат Burp (request/response сырыми строками).

Сырые тела НЕ декодируются, заголовки не копируются — только флаги
(Bearer / Cookie / X-Bug-Bounty / JWT-в-URL).

Usage:
  python3 _notes/parse_autoru_log.py logs/seller --out 01-recon/filtered/seller
  python3 _notes/parse_autoru_log.py logs/buyer  --out 01-recon/filtered/buyer
  python3 _notes/parse_autoru_log.py logs/seller --out 01-recon/filtered/seller --scope scope.txt
"""
import argparse
import collections
import json
import os
import re
import sys

CHUNK = 4 * 1024 * 1024
LPP_MARKER = '{"Entry":{"Tool":"'

UUID_RE = re.compile(r'[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-'
                     r'[0-9a-fA-F]{4}-[0-9a-fA-F]{12}')
NUM_RE = re.compile(r'(?<=/)\d+(?=/|$)')
JWT_IN_URL = re.compile(r'(?i)\b(jwt|token|access_token|refresh_token|session|sid)='
                        r'([A-Za-z0-9_\-\.%]{16,})')

STATIC_EXT = {
    '.js', '.mjs', '.css', '.png', '.jpg', '.jpeg', '.gif', '.svg', '.ico', '.webp',
    '.woff', '.woff2', '.ttf', '.eot', '.map', '.mp4', '.webm', '.mov', '.avif',
    '.bmp', '.pdf', '.wasm', '.gz', '.zip',
}


# ---------------------------------------------------------------- scope

def load_scope(path):
    """Возвращает список масок из scope.txt (без комментариев/пустых)."""
    masks = []
    if not os.path.exists(path):
        return masks
    for raw in open(path, encoding='utf-8', errors='replace'):
        s = raw.strip()
        if not s or s.startswith('#'):
            continue
        masks.append(s.lower().rstrip('.'))
    return masks


def host_in_scope(host, masks):
    """Проверка хоста по маскам: точное совпадение или *.suffix."""
    if not host:
        return False
    h = host.lower().split(':')[0]
    for m in masks:
        if m.startswith('*.'):
            suffix = m[2:]
            if h == suffix or h.endswith('.' + suffix):
                return True
        elif h == m:
            return True
    return False


# ---------------------------------------------------------------- loading

def iter_lpp_records(path):
    """Потоково выдаёт JSON-строки отдельных записей Logger++."""
    buf = ''
    with open(path, 'r', encoding='utf-8-sig', errors='replace') as fh:
        while True:
            data = fh.read(CHUNK)
            if not data:
                break
            buf += data
            parts = buf.split(LPP_MARKER)
            if len(parts) == 1:
                if len(buf) > 2 * len(LPP_MARKER):
                    buf = buf[-len(LPP_MARKER):]
                continue
            for piece in parts[1:-1]:
                yield LPP_MARKER + piece.rstrip().rstrip(',')
            buf = LPP_MARKER + parts[-1]
    if buf.startswith(LPP_MARKER) and len(buf) > len(LPP_MARKER) + 2:
        yield buf.rstrip().rstrip(',')


def load_flat_records(path):
    """JSON-массив / объект с массивом / NDJSON (формат Burp-экспорта)."""
    with open(path, 'r', encoding='utf-8-sig', errors='ignore') as f:
        raw = f.read().strip().lstrip('\ufeff')

    def as_list(obj):
        if isinstance(obj, list):
            return obj
        if isinstance(obj, dict):
            for k in ('data', 'items', 'requests', 'entries', 'records', 'results', 'log'):
                if isinstance(obj.get(k), list):
                    return obj[k]
            if any(k in obj for k in ('request', 'response', 'url', 'host')):
                return [obj]
        return []

    try:
        return as_list(json.loads(raw))
    except Exception:
        pass
    out = []
    for line in raw.splitlines():
        line = line.strip().rstrip(',')
        if not line or line in ('[', ']'):
            continue
        try:
            out.extend(as_list(json.loads(line)))
        except Exception:
            continue
    return out


def norm_path(p):
    p = (p or '').split('?', 1)[0]
    p = UUID_RE.sub('{uuid}', p)
    p = NUM_RE.sub('{int}', p)
    return p


# ---------------------------------------------------------------- record -> dict

def from_lpp(raw):
    try:
        o = json.loads(raw)
    except Exception:
        return None
    req = o.get('Request') or {}
    resp = o.get('Response') or {}
    entry = o.get('Entry') or {}
    url = req.get('URL') or ''
    if not url and not req.get('Hostname'):
        return None
    pathq = req.get('PathQuery') or req.get('Path') or '/'
    hdrs = (req.get('Headers') or '').lower()
    return {
        'tool': entry.get('Tool') or 'Logger++',
        'host': req.get('Hostname') or '',
        'method': (req.get('Method') or '').upper(),
        'pathq': pathq,
        'status': str(resp.get('Status') or ''),
        'mime': resp.get('MimeType') or '',
        'time': req.get('Time') or '',
        'rlen': str(resp.get('Length') or ''),
        'bearer': 1 if ('authorization:' in hdrs and 'bearer' in hdrs) else 0,
        'cookie': 1 if 'cookie:' in hdrs else 0,
        'bb': 1 if 'x-bug-bounty' in hdrs else 0,
        'jwt_url': 1 if JWT_IN_URL.search(pathq) else 0,
    }


def from_flat(rec):
    if not isinstance(rec, dict):
        return None
    req = rec.get('request') or rec.get('raw_request') or ''
    resp = rec.get('response') or rec.get('raw_response') or ''
    host = rec.get('host') or ''
    method = (rec.get('method') or '').upper()
    pathq = ''
    bearer = cookie = bb = 0
    time = rec.get('time') or rec.get('timestamp') or ''
    if req:
        lines = req.replace('\r\n', '\n').split('\n')
        m = re.match(r'^([A-Z]+)\s+(\S+)', lines[0]) if lines else None
        if m:
            method = method or m.group(1)
            pathq = m.group(2)
        for line in lines[1:]:
            if not line.strip():
                break
            low = line.lower()
            if low.startswith('host:') and not host:
                host = line.split(':', 1)[1].strip()
            elif low.startswith('authorization:') and 'bearer' in low:
                bearer = 1
            elif low.startswith('cookie:'):
                cookie = 1
            elif low.startswith('x-bug-bounty:'):
                bb = 1
    pathq = pathq or rec.get('url') or rec.get('path') or '/'
    status = str(rec.get('status') or '')
    if not status and resp:
        first = resp.replace('\r\n', '\n').split('\n')[0]
        mm = re.match(r'^HTTP/[\d\.]+\s+(\d{3})', first)
        status = mm.group(1) if mm else ''
    return {
        'tool': rec.get('tool') or 'Burp',
        'host': host,
        'method': method,
        'pathq': pathq,
        'status': status,
        'mime': rec.get('mime_type') or rec.get('mime') or '',
        'time': time,
        'rlen': str(rec.get('content_length') or rec.get('length') or len(resp or '')),
        'bearer': bearer or (1 if rec.get('authorization') else 0),
        'cookie': cookie,
        'bb': bb,
        'jwt_url': 1 if JWT_IN_URL.search(pathq) else 0,
    }


def iter_all_records(path):
    """Пробует Logger++ построчно; если маркер не найден — плоский загрузчик."""
    with open(path, 'r', encoding='utf-8-sig', errors='replace') as fh:
        head = fh.read(4096)
    if LPP_MARKER in head or '"Entry"' in head:
        for raw in iter_lpp_records(path):
            r = from_lpp(raw)
            if r:
                yield r
        return
    for rec in load_flat_records(path):
        r = from_flat(rec)
        if r:
            yield r


# ---------------------------------------------------------------- main

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('indir', help='logs/seller или logs/buyer (или один json-файл)')
    ap.add_argument('--out', default='01-recon/filtered')
    ap.add_argument('--scope', default='scope.txt')
    ap.add_argument('--include-out-of-scope', action='store_true',
                    help='не отбрасывать хосты вне scope (по умолчанию отбрасываются)')
    args = ap.parse_args()

    masks = load_scope(args.scope)
    if not masks:
        print('[!] scope.txt не найден или пуст: {}'.format(args.scope))
    os.makedirs(args.out, exist_ok=True)

    files = []
    if os.path.isdir(args.indir):
        for name in sorted(os.listdir(args.indir)):
            if name.lower().endswith(('.json', '.har')):
                files.append(os.path.join(args.indir, name))
    elif os.path.isfile(args.indir):
        files.append(args.indir)
    if not files:
        print('[!] нет .json/.har в {}'.format(args.indir))
        return 2

    agg = collections.defaultdict(lambda: {
        'n': 0, 'status': collections.Counter(), 'bearer': 0, 'cookie': 0, 'bb': 0,
        'jwt_url': 0, 'mime': collections.Counter(), 'qkeys': set(),
        'tmin': None, 'tmax': None,
    })
    rows = []
    hosts = collections.Counter()
    oos = collections.Counter()
    total = bad = static = 0
    qvalues = collections.defaultdict(collections.Counter)

    for path in files:
        for r in iter_all_records(path):
            total += 1
            host = r['host']
            in_scope = host_in_scope(host, masks) if masks else True
            if not in_scope and not args.include_out_of_scope:
                oos[host] += 1
                continue
            hosts[host] += 1
            p = r['pathq']
            key = (host, r['method'], norm_path(p))
            a = agg[key]
            a['n'] += 1
            a['status'][r['status']] += 1
            a['mime'][r['mime']] += 1
            a['bearer'] += r['bearer']
            a['cookie'] += r['cookie']
            a['bb'] += r['bb']
            a['jwt_url'] += r['jwt_url']
            t = r['time']
            if t:
                if a['tmin'] is None or t < a['tmin']:
                    a['tmin'] = t
                if a['tmax'] is None or t > a['tmax']:
                    a['tmax'] = t
            if '?' in p:
                for pair in p.split('?', 1)[1].split('&'):
                    if not pair:
                        continue
                    k, _, v = pair.partition('=')
                    a['qkeys'].add(k)
                    qvalues[(r['method'], norm_path(p), k)][v[:60]] += 1
            if os.path.splitext(p.split('?')[0])[1].lower() in STATIC_EXT:
                static += 1
                continue
            rows.append((t, host, r['method'], p, r['status'], r['mime'],
                         r['rlen'], r['bearer'], r['cookie'], r['jwt_url']))

    # api-map.txt
    with open(os.path.join(args.out, 'api-map.txt'), 'w', encoding='utf-8') as f:
        f.write('# host\tmethod\tpath\tcount\tstatuses\tauth(B=Bearer/C=Cookie/'
                'BB=header/J=JWT-in-url)\tmime\tquery_keys\twindow\n')
        for (host, method, path), a in sorted(agg.items(), key=lambda kv: (-kv[1]['n'], kv[0])):
            st = ','.join('{}x{}'.format(k or '?', v) for k, v in a['status'].most_common(5))
            mime = ','.join(m for m, _ in a['mime'].most_common(2))
            f.write('{}\t{}\t{}\t{}\t{}\tB{}/C{}/BB{}/J{}\t{}\t{}\t{} .. {}\n'.format(
                host, method, path, a['n'], st, a['bearer'], a['cookie'], a['bb'],
                a['jwt_url'], mime, ','.join(sorted(a['qkeys'])),
                a['tmin'] or '', a['tmax'] or ''))

    # endpoints-detail.txt
    rows.sort(key=lambda r: r[0] or '')
    with open(os.path.join(args.out, 'endpoints-detail.txt'), 'w', encoding='utf-8') as f:
        f.write('# time\thost\tmethod\tpath+query\tstatus\tmime\tlen\tbearer\tcookie\tjwt_url\n')
        for r in rows:
            f.write('\t'.join(str(x) for x in r) + '\n')

    # params.txt
    with open(os.path.join(args.out, 'params.txt'), 'w', encoding='utf-8') as f:
        f.write('# method\tpath\tparam\tobserved_values(count)\n')
        for (method, path, k), ctr in sorted(qvalues.items()):
            vals = ', '.join('{}({})'.format(v or '<empty>', c) for v, c in ctr.most_common(8))
            f.write('{}\t{}\t{}\t{}\n'.format(method, path, k, vals))

    # hosts.txt
    with open(os.path.join(args.out, 'hosts.txt'), 'w', encoding='utf-8') as f:
        f.write('host\tcount\n')
        for h, c in hosts.most_common():
            f.write('{}\t{}\n'.format(h, c))
        if oos:
            f.write('\n# OUT-OF-SCOPE (отброшено, для контроля recon)\nhost\tcount\n')
            for h, c in oos.most_common(100):
                f.write('{}\t{}\n'.format(h, c))

    # auth-flags.txt
    with open(os.path.join(args.out, 'auth-flags.txt'), 'w', encoding='utf-8') as f:
        f.write('AUTH / TOKEN FLAGS (только флаги, значения не копируются)\n' + '=' * 60 + '\n')
        for r in rows:
            flags = []
            if r[7]:
                flags.append('Bearer')
            if r[8]:
                flags.append('Cookie')
            if r[9]:
                flags.append('JWT-IN-URL')
            if flags:
                f.write('{:6} {} {} [{}]\n'.format(r[2], r[4], r[3][:120], ','.join(flags)))

    # summary.txt
    with open(os.path.join(args.out, 'summary.txt'), 'w', encoding='utf-8') as f:
        f.write('INPUT: {}\n'.format(args.indir))
        f.write('files={} total={} unparsed_or_skipped={} static={} in_scope_hosts={} '
                'out_of_scope_hosts={} unique_endpoints={}\n'.format(
                    len(files), total, bad, static, len(hosts), len(oos), len(agg)))
        f.write('status_overall:\n')
        for k, v in collections.Counter(r[4] for r in rows).most_common():
            f.write('  {}\t{}\n'.format(k or '?', v))
        f.write('auth_overall: bearer={} cookie={} bb_header={} jwt_in_url={}\n'.format(
            sum(r[7] for r in rows), sum(r[8] for r in rows),
            sum(a['bb'] for a in agg.values()), sum(r[9] for r in rows)))
        f.write('top_hosts:\n')
        for h, c in hosts.most_common(20):
            f.write('  {}\t{}\n'.format(h, c))
        if oos:
            f.write('dropped_out_of_scope (top):\n')
            for h, c in oos.most_common(20):
                f.write('  {}\t{}\n'.format(h, c))

    print('OK files={} total={} static={} endpoints={} hosts={} out_of_scope={}'.format(
        len(files), total, static, len(agg), len(hosts), len(oos)))
    return 0


if __name__ == '__main__':
    sys.exit(main())
