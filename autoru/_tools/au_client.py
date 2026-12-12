#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""au_client.py — минимальный HTTP-клиент к API Авто.ру для легального pentest.

Что делает:
  * читает .env (AU_ACC1_* / AU_ACC2_*) без печати секретов;
  * собирает заголовки, которые реально шлёт фронтенд (см. 01-recon/filtered/*/reqh.txt):
      Origin, Referer, X-Requested-With, X-CSRF-Token, X-Client-App-Version,
      X-Retpath-Y, X-Client-Date, X-Page-Request-Id, Content-Type: application/json;
  * добавляет обязательный X-Bug-Bounty;
  * держит rate <= RATE_LIMIT_RPS (по умолчанию 2 RPS);
  * логирует каждый запрос/ответ в файл (JSONL) — без cookie, но с телом ответа (может
    содержать ПДн своих аккаунтов, файл в _session/_tmp/ => gitignored).

Использование как библиотеки:
    from au_client import Client
    c = Client("ACC1")
    r = c.post("desktop-lk/sessionWithUser/", {"geo_radius": 100, "geo_id": [47]})
"""
import json, os, re, sys, time, uuid, random
from datetime import datetime, timezone

import requests

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ENV_PATH = os.path.join(ROOT, ".env")
LOG_DIR = os.path.join(ROOT, "_session/_tmp/http")
UA = ("Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) "
      "Chrome/154.0.0.0 Safari/537.36")
APP_VERSION = "1538.0.107d1277"


def load_env(path=ENV_PATH):
    """Только KEY=VALUE, без source/eval. Значения не печатаются."""
    out = {}
    if not os.path.exists(path):
        return out
    for raw in open(path, encoding="utf-8", errors="replace"):
        s = raw.strip()
        if not s or s.startswith("#") or "=" not in s:
            continue
        k, v = s.split("=", 1)
        k = k.strip()
        if not re.match(r"^[A-Za-z][A-Za-z0-9_]*$", k):
            continue
        v = v.strip()
        if len(v) >= 2 and v[0] == v[-1] and v[0] in ("\"", "'"):
            v = v[1:-1]
        out[k] = v
    return out


class Client:
    def __init__(self, acc="ACC1", env=None, rps=None, verbose=True):
        env = env or load_env()
        self.env = env
        self.acc = acc
        self.rps = float(rps or env.get("RATE_LIMIT_RPS") or 2)
        self._min_interval = 1.0 / self.rps
        self._last = 0.0
        self.verbose = verbose

        self.cookies = self._parse_cookie(env.get(f"AU_{acc}_COOKIE", ""))
        self.csrf = env.get(f"AU_{acc}_CSRF", "")
        self.user_id = env.get(f"AU_{acc}_USER_ID", "")
        self.bb = env.get("BB_HEADER") or "X-Bug-Bounty: Al_x_Pv"

        self.s = requests.Session()
        self.s.headers.update({
            "User-Agent": UA,
            "Accept": "*/*",
            "Accept-Language": "en-US,en;q=0.9",
            "Accept-Encoding": "gzip, deflate, br",
            "Content-Type": "application/json",
            "Origin": "https://auto.ru",
            "Referer": "https://auto.ru/",
            "X-Requested-With": "XMLHttpRequest",
            "X-Client-App-Version": APP_VERSION,
            "X-Client-Date": str(int(time.time() * 1000)),
            "X-Retpath-Y": "https://auto.ru/",
            "Sec-Ch-Ua": '"Not A(Brand";v="99", "Chromium";v="154"',
            "Sec-Ch-Ua-Mobile": "?0",
            "Sec-Ch-Ua-Platform": '"Linux"',
            "Sec-Fetch-Site": "same-origin",
            "Sec-Fetch-Mode": "cors",
            "Sec-Fetch-Dest": "empty",
        })
        if self.csrf:
            self.s.headers["X-CSRF-Token"] = self.csrf
        # X-Bug-Bounty — обязательный заголовок программы
        if ":" in self.bb:
            hn, hv = self.bb.split(":", 1)
            self.s.headers[hn.strip()] = hv.strip()

        os.makedirs(LOG_DIR, exist_ok=True)
        self.log_path = os.path.join(LOG_DIR, f"{acc}.jsonl")

    @staticmethod
    def _parse_cookie(header):
        out = {}
        for part in (header or "").split(";"):
            if "=" not in part:
                continue
            k, v = part.strip().split("=", 1)
            if k:
                out[k] = v
        return out

    def _throttle(self):
        dt = time.time() - self._last
        if dt < self._min_interval:
            time.sleep(self._min_interval - dt)
        self._last = time.time()

    def _log(self, rec):
        with open(self.log_path, "a", encoding="utf-8") as f:
            f.write(json.dumps(rec, ensure_ascii=False) + "\n")

    def post(self, method, body=None, base="https://auto.ru", path_prefix="/-/ajax/",
             allow_redirects=False, timeout=30, cookie_override=None, extra_headers=None):
        """POST JSON на /-/ajax/<method>/. Возвращает requests.Response.

        cookie_override — dict, чтобы подменить/добавить cookie (для межаккаунтных тестов
        при краже/подмене сессии — только в разрешённых сценариях).
        """
        url = base.rstrip("/") + path_prefix + method.lstrip("/")
        body = {} if body is None else body
        cookies = dict(self.cookies)
        if cookie_override:
            cookies.update(cookie_override)

        hdrs = {
            "X-Page-Request-Id": uuid.uuid4().hex,
            "X-Client-Date": str(int(time.time() * 1000)),
            "Referer": base.rstrip("/") + "/",
        }
        if extra_headers:
            hdrs.update(extra_headers)

        self._throttle()
        payload = json.dumps(body, ensure_ascii=False, separators=(",", ":")).encode()
        t0 = time.time()
        try:
            r = self.s.post(url, data=payload, headers=hdrs, cookies=cookies,
                            allow_redirects=allow_redirects, timeout=timeout)
        except requests.RequestException as e:
            self._log({"ts": datetime.now(timezone.utc).isoformat(), "acc": self.acc,
                       "method": method, "url": url, "req": body, "error": str(e)})
            raise

        txt = r.text
        rec = {
            "ts": datetime.now(timezone.utc).isoformat(),
            "acc": self.acc,
            "method": method,
            "url": url,
            "req": body,
            "status": r.status_code,
            "ctype": r.headers.get("Content-Type", ""),
            "len": len(txt),
            "resp": txt[:4000],
            "ms": int((time.time() - t0) * 1000),
        }
        self._log(rec)
        if self.verbose:
            print(f"[{self.acc}] {method:<45} {r.status_code} {r.headers.get('Content-Type','')[:30]:<30} {len(txt):>6}B {rec['ms']:>5}ms")
        return r


def main():
    acc = sys.argv[1] if len(sys.argv) > 1 else "ACC1"
    method = sys.argv[2] if len(sys.argv) > 2 else "desktop-lk/sessionWithUser/"
    body = json.loads(sys.argv[3]) if len(sys.argv) > 3 else {"geo_radius": 100, "geo_id": [47]}
    c = Client(acc)
    r = c.post(method, body)
    print("--- resp (first 1200) ---")
    print(r.text[:1200])


if __name__ == "__main__":
    main()