#!/usr/bin/env python3
"""extract_bodies_autoru.py — вытащить тела запросов для auth-эндпоинтов Авто.ру
из экспорта Logger++ с маскировкой секретов и ПДн.

Адаптация _notes/extract_bodies.py под auto.ru:
  * whitelist = эндпоинты auth.auto.ru (publicApiAuth* и смена e-mail);
  * маскируются: пароль, sms-код, token/jwt, cookie/authorization, email, phone.

Выход: <outdir>/<path>_<METHOD>.txt  (тела уникальные, секреты = <REDACTED_*>)

Usage:
  python3 _notes/extract_bodies_autoru.py logs/seller/LoggerPlusPlus.json 01-recon/filtered/bodies/seller
  python3 _notes/extract_bodies_autoru.py logs/buyer/LoggerPlusPlus.json  01-recon/filtered/bodies/buyer
"""
import json
import os
import re
import sys

CHUNK = 4 * 1024 * 1024
MARKER = '{"Entry":{"Tool":"'

# эндпоинты (без query), которые нас интересуют
WHITELIST = {
    '/-/ajax/auth/publicApiAuthLoginOrRegister/',
    '/-/ajax/auth/publicApiAuthConfirm/',
    '/-/ajax/auth/sendUserChoice/',
    '/-/ajax/auth/publicApiAuthEmailRequestChangeCode/',
    '/-/ajax/auth/publicApiAuthEmailChange/',
}

# JSON-ключи, значение которых маскируем
SECRET_KEYS = re.compile(
    r'(?i)"(password|password_confirm|old_password|new_password|code|sms_code|'
    r'smsCode|confirmCode|otp|jwt|token|access_token|refresh_token|secret|api_key|'
    r'email|phone|phoneNumber|login)"(\s*:\s*)"(?:[^"\\]|\\.)*"'
)
# значения в form/multipart
FORM_SECRET = re.compile(
    r'(?i)((?:password|password_confirm|old_password|code|sms_code|confirmCode|'
    r'token|email|phone|login)"?\s*[:=]\s*"?)([^&\r\n"]+)'
)
HDR_SECRET = re.compile(r'(?im)^(authorization|cookie|x-api-key)\s*:\s*.*$')
JWT_LIKE = re.compile(r'eyJ[A-Za-z0-9_\-]{5,}\.[A-Za-z0-9_\-]{5,}\.[A-Za-z0-9_\-]{5,}')
EMAIL_LIKE = re.compile(r'[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}')
PHONE_LIKE = re.compile(r'(?<!\d)\+?\d[\d\-\s()]{9,}\d(?!\d)')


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
    text = SECRET_KEYS.sub(r'"\1"\2"<REDACTED>"', text)
    text = FORM_SECRET.sub(r'\1<REDACTED>', text)
    text = HDR_SECRET.sub(r'\1: <REDACTED>', text)
    text = JWT_LIKE.sub('<REDACTED_JWT>', text)
    text = EMAIL_LIKE.sub('<REDACTED_EMAIL>', text)
    text = PHONE_LIKE.sub('<REDACTED_PHONE>', text)
    return text


def match_path(p):
    p = (p or '').split('?', 1)[0]
    for w in WHITELIST:
        if p == w or p.rstrip('/') == w.rstrip('/'):
            return w
    return None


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
        path = match_path(req.get('Path') or req.get('PathQuery'))
        if not path:
            continue
        body = req.get('Body') or ''
        method = (req.get('Method') or '').upper()
        pathq = req.get('PathQuery') or req.get('Path') or path
        ctype = req.get('ContentType') or ''
        sig = (method, pathq, body[:600])
        if sig in seen:
            continue
        seen[sig] = True
        name = path.strip('/').replace('/', '_').replace('-', '') + f'_{method}.txt'
        with open(os.path.join(outdir, name), 'a', encoding='utf-8') as f:
            f.write(f'### {method} {pathq}\n')
            f.write(f'### status={resp.get("Status")} content-type={ctype} time={req.get("Time")}\n')
            f.write('--- REQUEST BODY ---\n')
            f.write(redact(body.strip())[:4000] + '\n')
            rbody = resp.get('Body') or ''
            if rbody:
                f.write('--- RESPONSE (first 800) ---\n')
                f.write(redact(rbody.strip())[:800] + '\n')
            f.write('\n')
    print('bodies written (unique):', len(seen), '->', outdir)
    return 0


if __name__ == '__main__':
    sys.exit(main())
