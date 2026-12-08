#!/usr/bin/env python3
# step17_baseline.py — Шаг 17.0: форма AnswerInfo в firm/view (только чтение).
#
# Контекст: в бандле найден не проверявшийся ранее write-экшен
#   POST review/update-answer-info?id=<firm_id>   (тело: AnswerInfo[*])
# Он лежит в namespace review/*, но параметр — id ФИРМЫ. Классический профиль BOLA-write:
# «экшен в чужой группе, ownership на входе мог не повториться».
# Эффект читается через firm/view?id=<firm_id> → services[<service>].answerInfo.
#
# Здесь только читаем: какая структура, есть ли answerInfo у моих фирм и у фирмы ACC2.
#
# Usage: python3 _tools/step17_baseline.py

import json
import os
import time

import requests

API = os.environ.get("API_BASE", "https://myreviews.dev/v1")
BB = os.environ.get("BB_HEADER", "X-Bug-Bounty: Al_x_Pv")
OUT = "_session/_tmp/step17_baseline.txt"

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
    r = S.get(f"{API}/{path}", headers=h, timeout=40)
    time.sleep(2)
    return r


def main():
    global _l
    os.makedirs("_session/_tmp", exist_ok=True)
    _l = open(OUT, "w", encoding="utf-8")
    load_env()
    T1 = os.environ["MR_ACC1_JWT"]
    T2 = os.environ["MR_ACC2_JWT"]

    log("=== STEP17.0: baseline AnswerInfo ===")
    log("время:", time.strftime("%Y-%m-%dT%H:%M:%S%z"))
    log("")

    for label, tok, fid in [("ACC1 -> своя 96978", T1, 96978),
                            ("ACC2 -> своя 97071", T2, 97071)]:
        r = get(f"firm/view?id={fid}", tok)
        log(f"### {label}  http={r.status_code}")
        try:
            d = (r.json() or {}).get("data") or {}
            log(f"  ключи фирмы: {sorted(d.keys())}")
            svcs = d.get("services")
            log(f"  services тип={type(svcs).__name__}")
            if isinstance(svcs, dict):
                for k, v in svcs.items():
                    if isinstance(v, dict):
                        log(f"    service[{k}] ключи: {sorted(v.keys())}")
                        ai = v.get("answerInfo")
                        log(f"      answerInfo: {json.dumps(ai, ensure_ascii=False)[:500] if ai else ai}")
            elif isinstance(svcs, list):
                for v in svcs[:5]:
                    if isinstance(v, dict):
                        log(f"    service ключи: {sorted(v.keys())}")
                        ai = v.get("answerInfo")
                        log(f"      answerInfo: {json.dumps(ai, ensure_ascii=False)[:500] if ai else ai}")
        except Exception as e:
            log(f"  разбор: {e} :: {r.text[:300]}")
        log("")

    _l.close()


if __name__ == "__main__":
    main()
