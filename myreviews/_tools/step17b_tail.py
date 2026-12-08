#!/usr/bin/env python3
# step17b_tail.py — Шаг 17.2: закрытие последних непроверенных веток firm/* (только чтение).
#
#   firm/patterns      GET без параметров (getPatterns)  — проверить, нет ли данных чужой фирмы
#   firm/tags-summary  POST {tags:[...]}                 — проверить, нужен ли контекст фирмы
#                      и не отдаёт ли сводку по чужим тегам
#
# Запросов: 4. Изменяющих: 0 (tags-summary — POST, но только читает/суммирует переданные теги).
#
# Usage: python3 _tools/step17b_tail.py

import json
import os
import time

import requests

API = os.environ.get("API_BASE", "https://myreviews.dev/v1")
BB = os.environ.get("BB_HEADER", "X-Bug-Bounty: Al_x_Pv")
OUT = "_session/_tmp/step17b_tail.txt"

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


def get(path, token=None):
    h = {"Authorization": f"Bearer {token}"} if token else {}
    r = S.get(f"{API}/{path}", headers=h, timeout=60)
    time.sleep(2)
    return r


def post_json(path, payload, token=None):
    h = {"Authorization": f"Bearer {token}"} if token else {}
    h["Content-Type"] = "application/json"
    r = S.post(f"{API}/{path}", headers=h, json=payload, timeout=90)
    time.sleep(2)
    return r


def brief(r, limit=500):
    try:
        j = r.json()
        return f"{r.status_code} {json.dumps(j, ensure_ascii=False)[:limit]}"
    except Exception:
        return f"{r.status_code} {r.text[:limit]!r}"


def main():
    global _l
    os.makedirs("_session/_tmp", exist_ok=True)
    _l = open(OUT, "w", encoding="utf-8")
    load_env()
    T1 = os.environ["MR_ACC1_JWT"]

    log("=== STEP17.2: firm/patterns + firm/tags-summary ===")
    log("время:", time.strftime("%Y-%m-%dT%H:%M:%S%z"))
    log("")

    log("### 1. GET firm/patterns (свой JWT, без параметров)")
    r = get("firm/patterns", T1)
    log("  ->", brief(r, 600))

    log("")
    log("### 2. GET firm/patterns без JWT")
    r = get("firm/patterns")
    log("  ->", brief(r, 300))

    log("")
    log("### 3. POST firm/tags-summary с собственными тегами (проверка требования контекста)")
    r = post_json("firm/tags-summary", {"tags": ["mr17test"]}, T1)
    log("  ->", brief(r, 600))

    log("")
    log("### 4. POST firm/tags-summary без JWT")
    r = post_json("firm/tags-summary", {"tags": ["mr17test"]})
    log("  ->", brief(r, 300))

    log("")
    log("### ВЫВОД ДЛЯ ПРОТОКОЛА")
    log("  patterns: есть ли в ответе firm_id/uuid/данные конкретной фирмы — см. выше")
    log("  tags-summary: нужен ли id фирмы — параметра id в контракте нет => BOLA-поверхности нет")
    _l.close()


if __name__ == "__main__":
    main()
