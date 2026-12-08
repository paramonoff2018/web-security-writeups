#!/usr/bin/env python3
"""step14_verify.py — финальная проверка состояния ролей после шага 14 (read-only)."""
import json, os, subprocess

API = os.environ.get("API_BASE", "https://myreviews.dev/v1")
H_BB = os.environ.get("BB_HEADER", "X-Bug-Bounty: Al_x_Pv")
OUT = "_session/_tmp/step14_final.txt"
lines = ["=== STEP14 FINAL VERIFY ==="]


def curl(tok, path):
    subprocess.run(
        ["curl", "-s", "-m", "30", "-H", f"Authorization: Bearer {tok}",
         "-H", H_BB, f"{API}/{path}", "-o", "/tmp/v.json", "-w", "%{http_code}"],
        capture_output=True, text=True)
    return json.load(open("/tmp/v.json", encoding="utf-8"))


for acc in (1, 2):
    tok = os.environ.get(f"MR_ACC{acc}_JWT", "")
    d = curl(tok, "user/role-users")
    users = d.get("data") or []
    lines.append(f"\n--- ACC{acc} role-users: пользователей {len(users)}")
    for u in users:
        for r in (u.get("roles") or []):
            lines.append(f"    role_id={r.get('id')} user={r.get('user_id')} "
                         f"owner={r.get('owner_id')} role={r.get('role_id')} "
                         f"firm_ids={r.get('firm_ids')} active={r.get('active')}")

tok2 = os.environ["MR_ACC2_JWT"]
d = curl(tok2, "firm/access?id=96978&level=edit")
lines.append(f"\n--- ACC2 firm/access?id=96978&level=edit -> {json.dumps(d, ensure_ascii=False)}")

d = curl(tok2, "firm/index?per-page=50")
items = d if isinstance(d, list) else (d.get("data") or [])
ids = []
for it in items:
    if it.get("isGroup"):
        ids += [f.get("id") for f in (it.get("firms") or [])]
    else:
        ids.append(it.get("id"))
lines.append(f"--- ACC2 firm/index -> {ids}")

open(OUT, "w", encoding="utf-8").write("\n".join(lines) + "\n")
print("ok")
