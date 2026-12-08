#!/usr/bin/env python3
# step16_shape.py — Шаг 16: диагностика формы ответов (только чтение + поиск созданного отзыва).
#
# Нужно: (1) понять реальную структуру review/index и widget/get-reviews,
#        (2) найти id отзыва, созданного публично на 97071 (в ответе create был data:null).
#
# Usage: python3 _tools/step16_shape.py

import json
import os
import sys
import time

import requests

API = os.environ.get("API_BASE", "https://myreviews.dev/v1")
BB = os.environ.get("BB_HEADER", "X-Bug-Bounty: Al_x_Pv")
OUT = "_session/_tmp/step16_shape.txt"

_l = open(OUT, "w", encoding="utf-8")


def log(*a):
    s = " ".join(str(x) for x in a) if a else ""
    print(s)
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


def shape(obj, depth=0):
    pad = "  " * depth
    if isinstance(obj, dict):
        return "{" + ", ".join(f"{k}:{type(v).__name__}" for k, v in list(obj.items())[:40]) + "}"
    if isinstance(obj, list):
        if not obj:
            return "[]"
        return f"[{len(obj)} x {shape(obj[0], depth+1)}]"
    return type(obj).__name__


def main():
    load_env()
    T1 = os.environ["MR_ACC1_JWT"]
    T2 = os.environ["MR_ACC2_JWT"]

    log("=== SHAPE DIAG ===")

    # 1. review/index — что реально приходит
    r = S.get(f"{API}/review/index?ReviewSearch[firm_id]=96978&per-page=50",
              headers={"Authorization": f"Bearer {T1}"}, timeout=40)
    time.sleep(2)
    log(f"\n### review/index 96978  http={r.status_code} len={len(r.text)}")
    try:
        j = r.json()
        log(f"  top type={type(j).__name__}")
        log(f"  top={json.dumps(j, ensure_ascii=False)[:1200]}")
        log(f"  shape={shape(j)}")
    except Exception as e:
        log(f"  не JSON: {e} :: {r.text[:300]}")

    # 2. widget/get-reviews 97071 — есть ли созданный отзыв
    r = S.get(f"{API}/widget/get-reviews/97071", timeout=40)
    time.sleep(2)
    log(f"\n### widget/get-reviews/97071  http={r.status_code} len={len(r.text)}")
    try:
        j = r.json()
        log(f"  top type={type(j).__name__} shape={shape(j)}")
        log(f"  body={json.dumps(j, ensure_ascii=False)[:1500]}")
    except Exception as e:
        log(f"  не JSON: {e} :: {r.text[:300]}")

    # 3. widget/get-firm 97071 с отзывами
    r = S.get(f"{API}/widget/get-firm/97071?withReviews=1&cache=0", timeout=40)
    time.sleep(2)
    log(f"\n### widget/get-firm/97071?withReviews=1  http={r.status_code} len={len(r.text)}")
    try:
        j = r.json()
        log(f"  shape={shape(j)}")
        txt = json.dumps(j, ensure_ascii=False)
        log(f"  body={txt[:1500]}")
        log(f"  есть 'mr16' в теле: {'mr16' in txt}")
    except Exception as e:
        log(f"  не JSON: {e} :: {r.text[:300]}")

    # 4. review/index 97071 под ACC2 — там ли отзыв
    r = S.get(f"{API}/review/index?ReviewSearch[firm_id]=97071&per-page=50",
              headers={"Authorization": f"Bearer {T2}"}, timeout=40)
    time.sleep(2)
    log(f"\n### review/index 97071 (ACC2)  http={r.status_code}")
    try:
        j = r.json()
        log(f"  shape={shape(j)}")
        log(f"  body={json.dumps(j, ensure_ascii=False)[:1500]}")
    except Exception as e:
        log(f"  не JSON: {e} :: {r.text[:300]}")

    _l.close()


if __name__ == "__main__":
    main()
