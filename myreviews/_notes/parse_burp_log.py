#!/usr/bin/env python3
"""parse_burp_log.py - фильтрация экспорта Burp/Logger++ для MyReviews.

Принимает JSON-массив, объект с массивом внутри (data/items/requests/entries)
или NDJSON. Удаляет дубли и статику, группирует по (host, status, length) и
дополнительно строит карту API (/v1/...) и список записей с авторизационными
заголовками.

Usage:
  python parse_burp_log.py logs/loggerpp.json --out 01-recon/filtered
"""
import sys
import os
import re
import json
from collections import defaultdict, OrderedDict

STATIC_EXT = re.compile(r"\.(js|css|png|jpe?g|gif|svg|webp|woff2?|ttf|eot|ico|map)(\?|$)", re.I)
NOISE_CODE = re.compile(r"^(400|401|403|404|405|429|5\d\d)$")
AUTH_HDR = re.compile(r"(authorization\s*:\s*bearer\s+\S+|cookie\s*:\s*\S+)", re.I)
JWT_IN_URL = re.compile(r"(jwt|token|access_token|refresh_token)=([A-Za-z0-9_\-\.]{20,})", re.I)


def load_records(path):
    """Толерантная загрузка: JSON-массив / объект с массивом / NDJSON."""
    # utf-8-sig снимает BOM (PowerShell и часть экспортов пишут его в начало файла)
    with open(path, "r", encoding="utf-8-sig", errors="ignore") as f:
        raw = f.read().strip().lstrip("\ufeff")

    def as_list(obj):
        if isinstance(obj, list):
            return obj
        if isinstance(obj, dict):
            for k in ("data", "items", "requests", "entries", "records", "results"):
                if isinstance(obj.get(k), list):
                    return obj[k]
            # единственная запись
            if any(k in obj for k in ("request", "response", "url", "host")):
                return [obj]
        return []

    try:
        return as_list(json.loads(raw))
    except Exception:
        pass

    out = []
    for line in raw.splitlines():
        line = line.strip().rstrip(",")
        if not line or line in ("[", "]"):
            continue
        try:
            out.extend(as_list(json.loads(line)))
        except Exception:
            continue
    return out


def first_line_of(raw):
    if not raw:
        return ""
    return raw.replace("\r\n", "\n").split("\n")[0].strip()


def parse_request(req):
    """Достаёт метод, путь+query, host, наличие auth-заголовков из сырого запроса."""
    info = {"method": "", "path": "", "host": "", "auth": False, "cookie": False, "jwt_url": False}
    if not req:
        return info
    lines = req.replace("\r\n", "\n").split("\n")
    info["method"] = first_line_of(req)
    m = re.match(r"^([A-Z]+)\s+(\S+)", lines[0]) if lines else None
    if m:
        info["method"] = m.group(1)
        info["path"] = m.group(2)
    for line in lines[1:]:
        if not line.strip():
            break
        low = line.lower()
        if low.startswith("host:"):
            info["host"] = line.split(":", 1)[1].strip()
        if low.startswith("authorization:"):
            info["auth"] = True
        if low.startswith("cookie:"):
            info["cookie"] = True
    if JWT_IN_URL.search(info["path"] or ""):
        info["jwt_url"] = True
    return info


def parse_status(resp):
    if not resp:
        return "", ""
    first = first_line_of(resp)
    m = re.match(r"^HTTP/[\d\.]+\s+(\d{3})", first)
    return (m.group(1) if m else ""), first


def norm_path(path):
    """Схлопывает идентификаторы, чтобы группировать однотипные запросы."""
    p = path.split("?")[0]
    p = re.sub(r"/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}", "/{uuid}", p, flags=re.I)
    p = re.sub(r"/\d+(?=/|$)", "/{id}", p)
    return p


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)

    inp = sys.argv[1]
    outdir = "01-recon/filtered"
    if "--out" in sys.argv:
        outdir = sys.argv[sys.argv.index("--out") + 1]
    os.makedirs(outdir, exist_ok=True)

    records = load_records(inp)
    if not records:
        print("[!] Не удалось разобрать файл: {}".format(inp))
        print("    Ожидается JSON-массив записей Logger++.")
        sys.exit(2)

    seen = set()
    uniq = []
    for rec in records:
        if not isinstance(rec, dict):
            continue
        req = rec.get("request") or rec.get("raw_request") or ""
        resp = rec.get("response") or rec.get("raw_response") or ""
        ri = parse_request(req)
        status, status_line = parse_status(resp)
        status = str(rec.get("status") or status or "")
        host = rec.get("host") or ri["host"]
        method = rec.get("method") or ri["method"]
        path = ri["path"] or rec.get("url", "")
        ext = (rec.get("extension") or "").lower()
        key = (host, method, path.split("?")[0], status)
        if key in seen:
            continue
        seen.add(key)
        uniq.append({
            "host": host, "method": method, "path": path, "status": status,
            "ext": ext, "auth": ri["auth"] or bool(rec.get("authorization")),
            "cookie": ri["cookie"], "jwt_url": ri["jwt_url"],
            "resp_len": str(rec.get("content_length") or len(resp or "")),
            "raw": rec,
        })

    static, noise, interesting = [], [], []
    for r in uniq:
        target = r["path"]
        if STATIC_EXT.search(target) or r["ext"] in ("js", "css", "png", "jpg", "jpeg",
                                                     "gif", "svg", "woff", "woff2", "ico", "map"):
            static.append(r)
        elif NOISE_CODE.match(r["status"]):
            noise.append(r)
        else:
            interesting.append(r)

    groups = defaultdict(list)
    for r in interesting:
        groups[(r["host"], r["status"])].append(r)

    lines = []
    lines.append("INPUT: {} (total={}, unique={})".format(inp, len(records), len(uniq)))
    lines.append("STATIC: {} | NOISE(4xx/5xx): {} | INTERESTING: {}".format(
        len(static), len(noise), len(interesting)))
    lines.append("")
    lines.append("=== INTERESTING (grouped by host + status) ===")
    for (host, status), rows in sorted(groups.items(), key=lambda x: (-len(x[1]), x[0][0] or "")):
        lines.append("")
        lines.append("[{} | {} | count={}]".format(host or "-", status or "-", len(rows)))
        for r in rows[:20]:
            mark = "AUTH" if r["auth"] else "    "
            lines.append("  {} {:6} {:8} {}".format(mark, r["method"], r["status"], r["path"][:160]))
        if len(rows) > 20:
            lines.append("  ... +{} more".format(len(rows) - 20))

    if noise:
        lines.append("")
        lines.append("=== NOISE (4xx/5xx, для контекста) ===")
        for r in noise[:60]:
            lines.append("  {:6} {} {} {}".format(r["method"], r["status"], r["host"] or "-", r["path"][:140]))

    with open(os.path.join(outdir, "summary.txt"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines))

    # Карта API: только /v1/... внутри in-scope хостов
    api = OrderedDict()
    for r in uniq:
        if "/v1/" not in (r["path"] or ""):
            continue
        if "myreviews" not in (r["host"] or ""):
            continue
        key = (r["method"], norm_path(r["path"]))
        entry = api.setdefault(key, {"codes": set(), "params": set(), "auth": False, "count": 0})
        entry["codes"].add(r["status"])
        entry["auth"] = entry["auth"] or r["auth"]
        q = r["path"].split("?", 1)[1] if "?" in r["path"] else ""
        if q:
            for pair in q.split("&"):
                entry["params"].add(pair.split("=", 1)[0])
        entry["count"] += 1

    api_lines = ["API MAP (myreviews.*, /v1/...)", "=" * 60]
    for (method, path), e in sorted(api.items(), key=lambda x: (x[0][1], x[0][0])):
        api_lines.append("{:6} {:45} codes={:12} auth={:3} n={}{}".format(
            method, path[:45], ",".join(sorted(e["codes"])),
            "yes" if e["auth"] else "no", e["count"],
            "  params: " + ", ".join(sorted(e["params"])) if e["params"] else ""))
    with open(os.path.join(outdir, "api-map.txt"), "w", encoding="utf-8") as f:
        f.write("\n".join(api_lines))

    # Auth-флаги: где светился Bearer/Cookie/JWT-в-URL
    auth_lines = ["AUTH / TOKEN FLAGS", "=" * 60]
    for r in uniq:
        if r["auth"] or r["cookie"] or r["jwt_url"]:
            flags = []
            if r["auth"]:
                flags.append("Bearer")
            if r["cookie"]:
                flags.append("Cookie")
            if r["jwt_url"]:
                flags.append("JWT-IN-URL")
            auth_lines.append("{:6} {} {} [{}]".format(
                r["method"], r["status"], r["path"][:120], ",".join(flags)))
    with open(os.path.join(outdir, "auth-flags.txt"), "w", encoding="utf-8") as f:
        f.write("\n".join(auth_lines))

    print("[+] summary   -> {}".format(os.path.join(outdir, "summary.txt")))
    print("[+] api-map   -> {}".format(os.path.join(outdir, "api-map.txt")))
    print("[+] auth-flags-> {}".format(os.path.join(outdir, "auth-flags.txt")))
    print("[i] unique={}, api-endpoints={}".format(len(uniq), len(api)))


if __name__ == "__main__":
    main()
