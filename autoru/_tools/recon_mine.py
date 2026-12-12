#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""recon_mine.py — собрать СВОИ объекты (ID) под живой сессией. Только чтение.

Нужно, чтобы к моменту появления второй сессии сразу иметь список целей:
комнаты чата, объявления, счётчики. Ничего не меняет.
"""
import json, os, sys

TOOLS = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "_tools")
sys.path.insert(0, TOOLS)
from au_client import Client

OUT = "_session/_tmp/my_objects.json"


def j(r):
    try:
        return r.json()
    except Exception:
        return None


def main():
    acc = sys.argv[1] if len(sys.argv) > 1 else "ACC1"
    c = Client(acc, verbose=True)
    res = {"acc": acc}

    print("\n--- sessionWithUser ---")
    me = j(c.post("desktop-lk/sessionWithUser/", {"geo_radius": 100, "geo_id": [47]}))
    if not me or not me.get("auth"):
        print("! сессия не авторизована"); return
    res["user"] = {
        "id": me.get("id"),
        "alias": ((me.get("profile") or {}).get("autoru") or {}).get("alias"),
        "encrypted_user_id": me.get("encrypted_user_id"),
        "emails": len(me.get("emails") or []),
        "phones": [p.get("phone") for p in (me.get("phones") or [])],
    }
    print("  id=", me.get("id"), "alias=", res["user"]["alias"])

    print("\n--- chatListLight ---")
    r = c.post("chat/chatListLight/", {})
    d = j(r)
    rooms = []
    if isinstance(d, dict):
        raw = d.get("rooms") or d.get("chats") or d.get("items") or []
        if isinstance(raw, dict):
            raw = list(raw.values())
        for x in raw:
            if not isinstance(x, dict):
                continue
            subj = x.get("subject") or {}
            rooms.append({
                "room_id": x.get("id") or x.get("room_id"),
                "type": x.get("type"),
                "owner": x.get("owner"),
                "title": str(x.get("title") or subj.get("title_v2") or "")[:60],
                "unread": x.get("unread_count"),
            })
    res["rooms"] = rooms
    print(f"  комнат: {len(rooms)}")
    for x in rooms:
        print(f"    {x['room_id']} {x['type']} owner={x['owner']} {x['title']}")

    print("\n--- getPrivateSalesWithCountsAndMarkModels ---")
    for status in ("active", "removed"):
        r = c.post("desktop-lk/getPrivateSalesWithCountsAndMarkModels/",
                   {"category": "cars", "status": status, "geo_radius": 100, "geo_id": [47]})
        d = j(r)
        offers = []
        if isinstance(d, dict):
            for k in ("offers", "sales", "items", "marks"):
                v = d.get(k)
                if isinstance(v, list):
                    for o in v:
                        if isinstance(o, dict):
                            oid = o.get("offer_id") or o.get("id") or o.get("sale_id")
                            if oid:
                                offers.append({"id": oid, "status": status})
                    break
        res.setdefault("offers", []).extend(offers)
        print(f"  status={status}: status_code={r.status_code}, найдено {len(offers)} -> {offers}")

    print("\n--- getUserOffersCategoryCount ---")
    r = c.post("desktop-lk/getUserOffersCategoryCount/",
               {"category": "all", "status": "active", "geo_radius": 100, "geo_id": [47]})
    print("  ", r.status_code, r.text[:200])
    res["offers_count_raw"] = r.text[:300]

    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    json.dump(res, open(OUT, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print(f"\nсохранено: {OUT}")


if __name__ == "__main__":
    main()