#!/usr/bin/env python3
"""step14_profile_roles.py — вывести profile.roles обоих аккаунтов (read-only)."""
import json, os, subprocess, sys

API = os.environ.get("API_BASE", "https://myreviews.dev/v1")
H_BB = os.environ.get("BB_HEADER", "X-Bug-Bounty: Al_x_Pv")
OUT = "_session/_tmp/step14_profile.txt"

lines = ["=== STEP14 PROFILE.ROLES ==="]
for acc in (1, 2):
    tok = os.environ.get(f"MR_ACC{acc}_JWT", "")
    if not tok:
        lines.append(f"ACC{acc}: нет токена")
        continue
    code = subprocess.run(
        ["curl", "-s", "-m", "40", "-H", f"Authorization: Bearer {tok}",
         "-H", H_BB, f"{API}/user/profile", "-o", f"/tmp/p{acc}.json",
         "-w", "%{http_code}"],
        capture_output=True, text=True).stdout
    lines.append(f"\n=== ACC{acc} profile http={code} ===")
    try:
        d = json.load(open(f"/tmp/p{acc}.json", encoding="utf-8"))
    except Exception as e:
        lines.append(f"parse_error {e}")
        continue
    data = d.get("data") or {}
    lines.append(f"keys: {sorted(data.keys())}")
    lines.append("roles: " + json.dumps(data.get("roles"), ensure_ascii=False, indent=2)[:2000])
    perm = data.get("permissions")
    if perm is not None:
        lines.append("permissions: " + json.dumps(perm, ensure_ascii=False)[:500])

open(OUT, "w", encoding="utf-8").write("\n".join(lines) + "\n")
print("ok", OUT)
