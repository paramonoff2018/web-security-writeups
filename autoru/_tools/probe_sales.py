#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Разбор ответа getPrivateSalesWithCountsAndMarkModels: где лежат offer_id."""
import json, os, sys

TOOLS = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "_tools")
sys.path.insert(0, TOOLS)
from au_client import Client

c = Client("ACC1", verbose=False)
r = c.post("desktop-lk/getPrivateSalesWithCountsAndMarkModels/",
           {"category": "cars", "status": "removed", "geo_radius": 100, "geo_id": [47]})
d = r.json()


def walk(o, path="", depth=0, found=None):
    if found is None:
        found = []
    if depth > 6:
        return found
    if isinstance(o, dict):
        for k, v in o.items():
            if k.lower() in ("offer_id", "offerid", "sale_id", "saleid", "id") and \
                    isinstance(v, (str, int)) and str(v).strip():
                found.append((path + "/" + k, str(v)[:40]))
            walk(v, path + "/" + k, depth + 1, found)
    elif isinstance(o, list):
        for i, v in enumerate(o[:5]):
            walk(v, path + f"[{i}]", depth + 1, found)
    return found


print("top keys:", sorted(d.keys()) if isinstance(d, dict) else type(d))
for k, v in d.items():
    if isinstance(v, list):
        print(f"  {k}: list len={len(v)}")
    elif isinstance(v, dict):
        print(f"  {k}: dict keys={sorted(v.keys())[:10]}")
    else:
        print(f"  {k}: {str(v)[:60]}")

fr = walk(d)
print(f"\nнайдено ID-полей: {len(fr)}")
seen = set()
for path, val in fr:
    if (path, val) in seen:
        continue
    seen.add((path, val))
    print(f"  {path} = {val}")
    if len(seen) > 40:
        break

# структура первого объявления целиком
def first_offer(o, depth=0):
    if isinstance(o, dict):
        for k, v in o.items():
            if isinstance(v, list) and v and isinstance(v[0], dict):
                return v[0]
        for v in o.values():
            r2 = first_offer(v, depth + 1)
            if r2:
                return r2
    return None

fo = first_offer(d)
if fo:
    print("\n--- структура первого объекта ---")
    print(json.dumps(fo, ensure_ascii=False)[:1500])