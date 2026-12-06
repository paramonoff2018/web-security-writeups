#!/usr/bin/env python3
"""
normalize_env.py — приводит свободный .env к формату KEY=VALUE.

Зачем: .env был заполнен как заметка (строки «Логин: …», «Ваш пароль: …», «jwt=…»),
а скриптам нужны переменные MR_ACC1_JWT и т.п.

Секреты НЕ печатаются в stdout. Скрипт только раскладывает найденные значения
по переменным и пишет маскированную сводку.

Usage:
  python3 _tools/normalize_env.py [путь_к_.env]
"""
import os
import re
import sys
import shutil

JWT_RE = re.compile(r'eyJ[A-Za-z0-9_\-]{5,}\.[A-Za-z0-9_\-]{5,}\.[A-Za-z0-9_\-]{5,}')
EMAIL_RE = re.compile(r'[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}')


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else '.env'
    if not os.path.exists(path):
        print(f'ERROR: {path} not found')
        return 1

    raw = open(path, 'r', encoding='utf-8', errors='replace').read()

    emails = []
    for m in EMAIL_RE.finditer(raw):
        e = m.group(0)
        if e not in emails:
            emails.append(e)

    tokens = []
    for m in JWT_RE.finditer(raw):
        t = m.group(0)
        if t not in tokens:
            tokens.append(t)

    if len(tokens) < 2:
        print(f'ERROR: found {len(tokens)} JWT, need 2')
        return 1

    shutil.copy(path, path + '.bak')

    lines = [
        '# MyReviews — тестовые аккаунты (НЕ КОММИТИТЬ, в .gitignore)',
        '# создано _tools/normalize_env.py',
        '',
        f'MR_ACC1_EMAIL={emails[0]}',
        f'MR_ACC1_JWT={tokens[0]}',
        '',
        f'MR_ACC2_EMAIL={emails[1] if len(emails) > 1 else ""}',
        f'MR_ACC2_JWT={tokens[1]}',
        '',
        'API_BASE=https://myreviews.dev/v1',
        'BB_HEADER=X-Bug-Bounty: Al_x_Pv',
        'RATE_LIMIT_RPS=2',
        'SSRF_TARGET=http://192.168.4.72:8000',
        '',
    ]
    open(path, 'w', encoding='utf-8').write('\n'.join(lines))

    print(f'OK written {path}')
    print(f'  accounts found: {len(emails)}  tokens found: {len(tokens)}')
    for i, (e, t) in enumerate(zip(emails, tokens), 1):
        print(f'  acc{i}: email={e}  jwt=...{t[-8:]} (len={len(t)})')
    print(f'  backup: {path}.bak')
    return 0


if __name__ == '__main__':
    sys.exit(main())
