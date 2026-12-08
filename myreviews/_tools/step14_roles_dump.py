#!/usr/bin/env python3
"""step14_roles_dump.py — полный read-only дамп user/roles и user/role-users обоих аккаунтов."""
import json, os, subprocess

API = os.environ.get("API_BASE", "https://myreviews.dev/v1")
H_BB = os.environ.get("BB_HEADER", "X-Bug-Bounty: Al_x_Pv")
OUT = "_session/_tmp/step14_roles_dump.txt"

lines = ["=== STEP14 ROLES DUMP (read-only) ==="]
for acc in (1, 2):
    tok = os.environ.get(f"MR_ACC{acc}_JWT", "")
    for path in ("user/roles", "user/role-users"):
        code = subprocess.run(
            ["curl", "-s", "-m", "40", "-H", f"Authorization: Bearer {tok}",
             "-H", H_BB, f"{API}/{path}", "-o", "/tmp/rd.json", "-w", "%{http_code}"],
            capture_output=True, text=True).stdout
        lines.append(f"\n=== ACC{acc} {path} http={code} ===")
        try:
            d = json.load(open("/tmp/rd.json", encoding="utf-8"))
            lines.append(json.dumps(d, ensure_ascii=False, indent=2)[:2500])
        except Exception as e:
            lines.append(f"parse_error {e}: " + open("/tmp/rd.json", encoding="utf-8", errors="replace").read()[:200])

open(OUT, "w", encoding="utf-8").write("\n".join(lines) + "\n")
print("ok", OUT)
