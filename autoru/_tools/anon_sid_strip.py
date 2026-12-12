#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""anon_sid_strip.py — корректный тест "публично или нет".

Берём cookie ACC1 (они проходят антибот), вырезаем ТОЛЬКО autoru_sid -> это
"незалогиненный пользователь с валидными антибот-cookie". Если данные те же,
значит они публичные и IDOR нет.
"""
import json, os, sys

TOOLS = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "_tools")
sys.path.insert(0, TOOLS)
from au_client import Client

FOREIGN = sys.argv[1] if len(sys.argv) > 1 else "1132178624-a18b7521"

CASES = [
    ("getOfferPhones", "desktop-lk/getOfferPhones/", {"offerIdHash": FOREIGN, "category": "cars"}),
    ("getCarfaxOfferReportRaw", "desktop-lk/getCarfaxOfferReportRaw/", {"offer_id": FOREIGN, "category": "cars"}),
    ("getUserOfferStats", "desktop-lk/getUserOfferStats/", {"offerId": FOREIGN, "category": "cars"}),
    ("getCardMixedListing", "desktop/getCardMixedListing/", {"offerId": FOREIGN, "category": "cars"}),
]

c_auth = Client("ACC1", verbose=False)
full = dict(c_auth.cookies)
no_sid = {k: v for k, v in full.items() if k != "autoru_sid"}

print(f"чужое объявление: {FOREIGN}")
print(f"cookie всего: {len(full)}, без autoru_sid: {len(no_sid)}\n")


def run(label, method, body):
    out = {}
    for tag, ck in (("AUTH", full), ("NO_SID", no_sid)):
        r = Client("ACC1", verbose=False).post(method, body, cookie_override=ck
                                               if tag == "NO_SID" else None)
        try:
            d = r.json()
        except Exception:
            d = None
        st = (d or {}).get("status") if isinstance(d, dict) else "HTML/не JSON"
        extra = ""
        if isinstance(d, dict):
            if "phones" in d:
                extra = f"phones={len(d.get('phones') or [])}"
            elif "report" in d:
                extra = f"report={(d.get('report') or {}).get('header', {}).get('title', '')[:25]}"
            elif "items" in d:
                extra = f"items={len(d.get('items') or [])}"
            elif "offer" in d:
                extra = "offer=present"
        out[tag] = (r.status_code, st, extra)
    return out


print(f"{'метод':24} {'AUTH':32} {'БЕЗ SID':32} вердикт")
print("-" * 118)
for name, method, body in CASES:
    o = run(name, method, body)
    sa = f"{o['AUTH'][1]} {o['AUTH'][2]}".strip()
    sb = f"{o['NO_SID'][1]} {o['NO_SID'][2]}".strip()
    a_has = o["AUTH"][1] in ("SUCCESS",) or "phones=" in o["AUTH"][2] or "report=" in o["AUTH"][2]
    b_has = o["NO_SID"][1] in ("SUCCESS",) or "phones=" in o["NO_SID"][2] or "report=" in o["NO_SID"][2]
    if a_has and b_has:
        v = "публично — НЕ уязвимость"
    elif a_has and not b_has:
        v = "!! получаем больше как авторизованный — смотреть impact"
    elif not a_has and not b_has:
        v = "закрыто"
    else:
        v = "аномально"
    print(f"{name:24} {sa[:30]:32} {sb[:30]:32} {v}")