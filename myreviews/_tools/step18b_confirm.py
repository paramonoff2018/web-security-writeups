#!/usr/bin/env python3
# step18b_confirm.py — Шаг 18.2: доказать, что firm/iplocate-address — ГЕОЛОКАТОР, а не фетчер URL.
#
# Логика доказательства (без выхода за рамки политики):
#   Если сервер делает HTTP-запрос по адресу из `ip` (SSRF), то:
#     - строка со схемой http://... должна давать ошибку соединения/таймаут ИЛИ данные сервиса;
#     - закрытый порт должен вести себя иначе, чем неразрешимый мусор;
#     - loopback 127.0.0.1 должен быть «достижим» (там точно что-то слушает).
#   Если сервер передаёт `ip` параметром во внешний геолокатор (DaData), то:
#     - любой публичный IP -> геоданные этого IP;
#     - приватный/loopback/мусор -> одинаковый {"location":null} за одинаковое время.
#
# Проверки (4 GET, пауза 3 с):
#   V1 ip=8.8.8.8      — публичный, не российский: ожидаем НЕ Нижний Новгород (значит смотрит на ip, а не на клиента)
#   V2 ip=127.0.0.1    — loopback: при SSRF это «живой» адрес, при геолокаторе -> null
#   V3 ip=192.168.4.72:9999 — тот же хост, ЗАКРЫТЫЙ порт: при SSRF -> отказ соединения/таймаут
#   V4 ip=notanip      — эталон «мусор» (уже известно: null, ~0.2 с)
#
# Usage: python3 _tools/step18b_confirm.py

import json
import os
import time

import requests

API = os.environ.get("API_BASE", "https://myreviews.dev/v1")
BB = os.environ.get("BB_HEADER", "X-Bug-Bounty: Al_x_Pv")
OUT = "_session/_tmp/step18b_confirm.txt"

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


def probe(ip, token):
    h = {"Authorization": f"Bearer {token}"}
    t0 = time.time()
    try:
        r = S.get(f"{API}/firm/iplocate-address", params={"ip": ip}, headers=h, timeout=60)
        el = time.time() - t0
        try:
            d = r.json()
        except Exception:
            d = None
        loc = (d or {}).get("location")
        if isinstance(loc, dict):
            city = (loc.get("data") or {}).get("city")
            country = (loc.get("data") or {}).get("country")
            val = loc.get("value")
            return r.status_code, el, len(r.text), f"value={val!r} city={city!r} country={country!r}"
        return r.status_code, el, len(r.text), f"location={loc!r}"
    except Exception as e:
        return -1, time.time() - t0, 0, f"EXC {type(e).__name__}: {e}"


def main():
    global _l
    os.makedirs("_session/_tmp", exist_ok=True)
    _l = open(OUT, "w", encoding="utf-8")
    load_env()
    T1 = os.environ["MR_ACC1_JWT"]

    log("=== STEP18.2: геолокатор или фетчер? ===")
    log("время:", time.strftime("%Y-%m-%dT%H:%M:%S%z"))
    log("")

    cases = [
        ("V1 публичный не-РФ", "8.8.8.8"),
        ("V2 loopback", "127.0.0.1"),
        ("V3 тот же хост, закрытый порт", "192.168.4.72:9999"),
        ("V4 эталон-мусор", "notanip"),
    ]
    for tag, ip in cases:
        st, el, n, desc = probe(ip, T1)
        log(f"### {tag}: ip={ip!r}  http={st}  {el:.2f}s  bytes={n}")
        log(f"    {desc}")
        log("")
        time.sleep(3)

    _l.close()


if __name__ == "__main__":
    main()
