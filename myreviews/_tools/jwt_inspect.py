#!/usr/bin/env bash
# jwt_inspect.py — разбор структуры JWT без запросов к цели.
# Смотрим: alg, claims, exp/iat, наличие jti/sid (признак отзыва сессии),
# совпадают ли секретные поля между ACC1 и ACC2.
#
# Usage: python3 _tools/jwt_inspect.py   (читать ./.ai-out/jwt_inspect.log)
set -u
cd "$(dirname "$0")/.." || exit 1
set -a; . ./.env; set +a

python3 - "$MR_ACC1_JWT" "$MR_ACC2_JWT" <<'PY'
import sys, json, base64, datetime

def dec(seg):
    seg += '=' * (-len(seg) % 4)
    return base64.urlsafe_b64decode(seg)

def show(name, tok):
    print(f'===== {name} =====')
    parts = tok.split('.')
    print('segments:', len(parts), '| length:', len(tok))
    try:
        hdr = json.loads(dec(parts[0]))
        print('header:', json.dumps(hdr, ensure_ascii=False))
    except Exception as e:
        print('header parse err', e); hdr = {}
    try:
        pl = json.loads(dec(parts[1]))
    except Exception as e:
        print('payload parse err', e); return None
    print('payload:')
    for k, v in pl.items():
        extra = ''
        if k in ('exp','iat','nbf') and isinstance(v, int):
            dt = datetime.datetime.utcfromtimestamp(v)
            extra = f'  -> {dt} UTC'
        print(f'   {k} = {v!r}{extra}')
    now = datetime.datetime.utcnow().timestamp()
    if isinstance(pl.get('exp'), int):
        left = pl['exp'] - now
        print(f'TTL left: {left/3600:.1f} h ({left/86400:.2f} d)')
    # признаки stateless / серверной сессии
    keys = set(pl)
    for marker in ('jti','sid','session','token_id','nonce'):
        print(f'  has {marker}:', marker in keys)
    print()
    return pl

a = show('ACC1', sys.argv[1])
b = show('ACC2', sys.argv[2])

if a and b:
    print('===== СРАВНЕНИЕ =====')
    print('одинаковые claim-имена:', sorted(set(a) & set(b)))
    diff = [k for k in set(a) & set(b) if a[k] != b[k]]
    print('различающиеся значения:', sorted(diff))
    print('только у ACC1:', sorted(set(a) - set(b)))
    print('только у ACC2:', sorted(set(b) - set(a)))
PY
