#!/usr/bin/env python3
"""
extract_bodies.py — вытащить тела запросов для whitelisted эндпоинтов
из экспорта Logger++ с маскировкой секретов.

Нужен, чтобы собрать точные Repeater-запросы (какие поля шлёт UI).
Секреты (JWT, пароли, токены, cookie) заменяются на <REDACTED_*>.
Выход: 01-recon/filtered/bodies/<path>.txt

Usage:
  python3 _notes/extract_bodies.py LoggerPlusPlus.json 01-recon/filtered/bodies
"""
import json
import os
import re
import sys

CHUNK = 4 * 1024 * 1024
MARKER = '{"Entry":{"Tool":"'

WHITELIST = {
    '/v1/user/add-role',
    '/v1/user/update-password',
    '/v1/user/update',
    '/v1/user/login',
    '/v1/user/search',
    '/v1/firm/update',
    '/v1/firm/add-service',
    '/v1/firm/create',
    '/v1/surveys',
    '/v1/idea/create',
    '/auto-login',
    '/v1/visit',
    '/v1/plan/calc-price',
    '/v1/plan/buy',
}

# ключи, значение которых маскируем (регистронезависимо)
SECRET_KEYS = re.compile(
    r'(?i)("(?:password|password_confirm|old_password|new_password|jwt|token|'
    r'access_token|refresh_token|authorization|secret|api_key|tg_token)"\s*:\s*)"(?:[^"\\]|\\.)*"'
)
HDR_SECRET = re.compile(r'(?im)^(authorization|cookie|x-api-key)\s*:\s*.*$')
JWT_LIKE = re.compile(r'eyJ[A-Za-z0-9_\-]{5,}\.[A-Za-z0-9_\-]{5,}\.[A-Za-z0-9_\-]{5,}')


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


MULTIPART_SECRET = re.compile(
    r'(?is)(name="[^"]*(?:password|passwd|token|secret|jwt)[^"]*"\s*\r?\n\r?\n)(.*?)(\r?\n--)'
)
FORM_SECRET = re.compile(
    r'(?i)((?:Login|Registration|UpdatePassword|ForgotPassword)Form\[(?:password|password_confirm|old_password|token)\])(\s*\r?\n\r?\n)(.*?)(\r?\n)'
)
QS_SECRET = re.compile(r'(?i)\b(jwt|token|password|secret)=([^&\s"]+)')


def redact(text):
    text = SECRET_KEYS.sub(r'\1"<REDACTED>"', text)
    text = MULTIPART_SECRET.sub(r'\1<REDACTED>\3', text)
    text = FORM_SECRET.sub(r'\1\2<REDACTED>\4', text)
    text = QS_SECRET.sub(r'\1=<REDACTED>', text)
    text = JWT_LIKE.sub('<REDACTED_JWT>', text)
    text = HDR_SECRET.sub(r'\1: <REDACTED>', text)
    return text


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        return 1
    src, outdir = sys.argv[1], sys.argv[2]
    os.makedirs(outdir, exist_ok=True)

    seen = {}
    for raw in iter_records(src):
        try:
            o = json.loads(raw)
        except Exception:
            continue
        req = o.get('Request') or {}
        resp = o.get('Response') or {}
        path = (req.get('Path') or '').split('?')[0]
        if path not in WHITELIST:
            continue
        body = req.get('Body') or ''
        if not body.strip():
            continue
        ctype = req.get('ContentType') or ''
        sig = (path, body[:400])
        if sig in seen:
            continue
        seen[sig] = True
        method = (req.get('Method') or '').upper()
        status = resp.get('Status')
        pathq = req.get('PathQuery') or path
        name = path.strip('/').replace('/', '_') + f'_{method}.txt'
        with open(os.path.join(outdir, name), 'a', encoding='utf-8') as f:
            f.write(f'### {method} {pathq}\n')
            f.write(f'### status={status} content-type={ctype} time={req.get("Time")}\n')
            f.write(redact(body.strip())[:3000] + '\n\n')
    print('bodies written:', len(seen))
    return 0


if __name__ == '__main__':
    sys.exit(main())
