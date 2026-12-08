#!/usr/bin/env python3
# step18c_suggest.py — Шаг 18.3: проверка, не утекает ли ключ внешнего сервиса в firm/suggest-address.
#
# Контекст: ответ firm/iplocate-address и firm/suggest-address — дословный формат DaData
# (value / unrestricted_value / data.fias_id / kladr_id). Значит сервер проксирует DaData
# со СВОИМ ключом. Вопрос: попадает ли ключ/токен/внутренний хост в тело ответа.
#
# Что делаем (1 POST):
#   - верхнеуровневые ключи ответа;
#   - поиск в теле подстрок, похожих на секрет (token, api_key, apikey, secret, Bearer,
#     Authorization, "Token ", dadata-ключи длиной 40 hex);
#   - заголовки ответа на предмет X-* с ключами.
#
# Если ключ есть -> это раскрытие секрета третьей стороны (раздел 7, info disclosure).
# Если нет -> фиксируем «утечки нет» и закрываем направление.
#
# Usage: python3 _tools/step18c_suggest.py

import json
import os
import re
import time

import requests

API = os.environ.get("API_BASE", "https://myreviews.dev/v1")
BB = os.environ.get("BB_HEADER", "X-Bug-Bounty: Al_x_Pv")
OUT = "_session/_tmp/step18c_suggest.txt"

_l = None


def log(*a):
    s = " ".join(str(x) for x in a) if a else ""
    print(s)
    if _l:
        _l.write(s + "\n")
        _l.flush()


def load_env(path=".env"):
    for raw in open(path, encoding="utf-8"):
        s = raw.strip()
        if not s or s.startswith("#") or "=" not in s:
            continue
        k, v = s.split("=", 1)
        k = k.strip()
        if not k.replace("_", "").isalnum():
            continue
        v = v.strip()
        if len(v) >= 2 and v[0] == v[-1] and v[0] in ('"', "'"):
            v = v[1:-1]
        os.environ.setdefault(k, v)


S = requests.Session()
S.headers.update({"X-Bug-Bounty": BB, "Accept": "application/json"})

SUSPECT = re.compile(
    r"(token|api[_-]?key|apikey|secret|bearer|authorization|password|passwd|"
    r"[\"']?[A-Za-z0-9]{40}[\"']?)",
    re.IGNORECASE,
)


def main():
    global _l
    os.makedirs("_session/_tmp", exist_ok=True)
    _l = open(OUT, "w", encoding="utf-8")
    load_env()
    T1 = os.environ["MR_ACC1_JWT"]

    log("=== STEP18.3: firm/suggest-address — утечка ключа? ===")
    log("время:", time.strftime("%Y-%m-%dT%H:%M:%S%z"))
    log("")

    r = S.post(
        f"{API}/firm/suggest-address",
        headers={"Authorization": f"Bearer {T1}", "Content-Type": "application/json"},
        json={"query": "Москва", "locations_boost": [], "count": 2},
        timeout=60,
    )
    time.sleep(3)

    log(f"http={r.status_code} bytes={len(r.text)}")
    log("")
    log("--- заголовки ответа ---")
    for k, v in r.headers.items():
        log(f"  {k}: {v}")
    log("")

    try:
        d = r.json()
        log(f"--- верхнеуровневые ключи: {sorted(d.keys())} ---")
        sug = d.get("suggestions") or []
        log(f"    suggestions: {len(sug)} шт.")
        if sug:
            log(f"    ключи элемента: {sorted(sug[0].keys())}")
            log(f"    ключи data: {sorted((sug[0].get('data') or {}).keys())}")
    except Exception as e:
        log(f"разбор json: {e}")
    log("")

    log("--- поиск подозрительных подстрок в теле ---")
    found = set()
    for m in SUSPECT.finditer(r.text):
        found.add(m.group(0)[:60])
    if found:
        for f in sorted(found)[:40]:
            log(f"  HIT: {f!r}")
    else:
        log("  совпадений нет")

    log("")
    log("--- контроль: есть ли вообще 40-hex последовательности (формат ключа DaData) ---")
    hex40 = re.findall(r"\b[0-9a-f]{40}\b", r.text)
    log(f"  40-hex найдено: {len(hex40)}")

    _l.close()


if __name__ == "__main__":
    main()
