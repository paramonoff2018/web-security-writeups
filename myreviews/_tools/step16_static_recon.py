#!/usr/bin/env python3
# step16_static_recon.py — Шаг 16.0: статические контракты GET-веток привязки почты/авторизации.
#
# Зачем: ветки review/{add-mail-auth,retry-mail,confirm-mail,add-auth} и
# user/{confirm-mail,verify-email,resend-email-confirm} — GET-запросы с ПОБОЧНЫМ ЭФФЕКТОМ
# (меняют состояние объекта/аккаунта по ссылке). Перед любым запросом надо знать:
#   - точный метод, путь, имена query-параметров и тела;
#   - есть ли проверка владельца в клиенте (какой гейт F7(...)) и какой id уходит;
#   - что именно меняется (привязка email к отзыву / подтверждение почты аккаунта).
#
# ВАЖНО: бандл минифицирован в одну строку (7.7 МБ) — НЕ использовать grep -E '.{0,N}...',
# только str.find() в цикле (иначе катастрофический перебор на минуты).
#
# Вход:  _session/_tmp/main.js  (скачивается step16_static_recon.sh с myreviews.dev)
# Выход: _session/_tmp/step16_static.txt
#
# Usage: python3 _tools/step16_static_recon.py [bundle_path] [out_path]

import hashlib
import os
import sys

BUNDLE = sys.argv[1] if len(sys.argv) > 1 else "_session/_tmp/main.js"
OUT = sys.argv[2] if len(sys.argv) > 2 else "_session/_tmp/step16_static.txt"

# Ключевые слова: эндпоинты + имена параметров, которые нас интересуют
KEYWORDS = [
    "add-mail-auth",
    "retry-mail",
    "confirm-mail",
    "add-auth",
    "verify-email",
    "resend-email-confirm",
    "confirm-email",
    "email-confirm",
    "mail-auth",
    "is_mail_auth",
    "mail_auth",
]

CTX = 320          # символов контекста с каждой стороны
MAX_HITS = 12      # сколько вхождений печатать на слово
SEEN_RADIUS = 200  # окно дедупликации перекрывающихся вхождений


def load(path):
    if not os.path.exists(path):
        sys.exit(f"step16: нет файла бандла {path} — сначала запусти step16_static_recon.sh")
    with open(path, "rb") as fh:
        raw = fh.read()
    return raw.decode("utf-8", errors="replace"), raw


def hits(text, needle):
    out, start = [], 0
    low = text
    n = len(needle)
    while True:
        i = low.find(needle, start)
        if i < 0:
            break
        out.append(i)
        start = i + 1
    return out


def dedupe(positions):
    kept = []
    for p in positions:
        if all(abs(p - q) > SEEN_RADIUS for q in kept):
            kept.append(p)
    return kept


def main():
    text, raw = load(BUNDLE)
    log = open(OUT, "w", encoding="utf-8")

    def w(line=""):
        print(line)
        log.write(line + "\n")

    w("=== STEP16.0 static recon: GET-ветки привязки почты/авторизации ===")
    w(f"bundle: {BUNDLE}")
    w(f"size:   {len(raw)} bytes")
    w(f"sha256: {hashlib.sha256(raw).hexdigest()}")
    w("")

    total = 0
    for kw in KEYWORDS:
        pos = dedupe(hits(text, kw))
        w(f"### {kw!r}: вхождений {len(pos)} (уникальных позиций: {len(pos)})")
        if not pos:
            w("")
            continue
        for idx, p in enumerate(pos[:MAX_HITS], 1):
            a = max(0, p - CTX)
            b = min(len(text), p + len(kw) + CTX)
            snippet = text[a:b].replace("\n", " ")
            w(f"  [{idx}] @{p}")
            w(f"      …{snippet}…")
            total += 1
        if len(pos) > MAX_HITS:
            w(f"  … ещё {len(pos) - MAX_HITS} вхождений не печатаю")
        w("")

    w(f"=== всего сниппетов: {total} ===")
    log.close()


if __name__ == "__main__":
    main()
