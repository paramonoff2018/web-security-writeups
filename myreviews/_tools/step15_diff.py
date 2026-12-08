#!/usr/bin/env python3
# step15_diff.py — Шаг 15, ветки 15.2 (delete-config), 15.4 (add-clients), 15.6 (start-service-answer-request)
#
# ПРОБЛЕМА ЭТИХ ВЕТОК: обычный контроль (свой объект -> 200) требует необратимых действий:
#   - delete-config реально удаляет виджет (id 22595 — единственный у моей фирмы);
#   - add-clients отправляет запрос клиенту (SMS/письмо) на указанный телефон.
# Делать это ради контроля нельзя: мусор в данных + сообщения третьим лицам.
#
# РЕШЕНИЕ — дифференциальный контроль на НЕВАЛИДНОМ параметре:
#   шаг 1: своя фирма + заведомо невалидный параметр  -> ждём 400/404 (бизнес-валидация).
#           Значит запрос ДОШЁЛ до логики: JWT принят, экшен существует, ownership пройден.
#   шаг 2: чужая фирма + тот же невалидный параметр    -> если 403, то проверка владельца
#           стоит РАНЬШЕ валидации параметра => ownership есть.
#           Если 400/404 (как на своей) — ownership НЕ проверяется => кандидат на BOLA-write.
# Ноль записей, ноль сообщений, ничего не удаляется.
#
# Usage: python3 _tools/step15_diff.py

import json
import os
import sys
import time

import requests

API = os.environ.get("API_BASE", "https://myreviews.dev/v1")
H_BB = os.environ.get("BB_HEADER", "X-Bug-Bounty: Al_x_Pv")
OUT = "_session/_tmp/step15_diff.txt"
PAUSE = 2.0

F1 = 96978
F2 = 97071
F2_UUID = "5ab0802f-c3a2-4a87-aade-116d32ada740"

BAD_PHONE = "1"        # заведомо невалидный номер: 1 цифра
BAD_WIDGET = "999999"  # несуществующий widgetId
BAD_SERVICE = "999"    # несуществующая площадка


def load_env(path=".env"):
    if not os.path.exists(path):
        sys.exit("step15: .env не найден")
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


_log = open(OUT, "w", encoding="utf-8")


def log(*a):
    line = " ".join(str(x) for x in a)
    print(line)
    _log.write(line + "\n")
    _log.flush()


S = requests.Session()
S.headers.update({"X-Bug-Bounty": H_BB})


def get(token, path):
    h = {"Authorization": f"Bearer {token}"} if token else {}
    r = S.get(f"{API}/{path}", headers=h, timeout=60)
    time.sleep(PAUSE)
    return r


def post(token, path, fields):
    h = {"Authorization": f"Bearer {token}"}
    files = [(k, (None, str(v))) for k, v in fields]
    r = S.post(f"{API}/{path}", headers=h, files=files, timeout=60)
    time.sleep(PAUSE)
    return r


def show(label, r):
    try:
        d = r.json()
        msg = str(d.get("message"))[:90]
        data = str(d.get("data"))[:80]
        log(f"  {label:56s} -> {r.status_code}  msg={msg!r} data={data}")
        return r.status_code, msg
    except Exception:
        log(f"  {label:56s} -> {r.status_code}  {r.text[:120]!r}")
        return r.status_code, r.text[:120]


def main():
    load_env()
    T1 = os.environ.get("MR_ACC1_JWT")
    T2 = os.environ.get("MR_ACC2_JWT")
    if not T1 or not T2:
        sys.exit("step15: нет токенов")

    log("=== STEP15 / дифференциальный контроль (ничего не меняем) ===")
    log("старт:", time.strftime("%Y-%m-%dT%H:%M:%S%z"))
    log("приём: невалидный параметр на СВОЕЙ фирме -> 400/404 = запрос дошёл до логики;")
    log("       тот же параметр на ЧУЖОЙ -> 403 = ownership проверяется первым.")

    # ---------------------------------------------------------------- 15.2 delete-config
    log("\n" + "=" * 70)
    log("15.2  firm/delete-config?id=&widgetId=  (GET с побочным эффектом)")
    log("      widgetId=999999 не существует -> удалять нечего, состояние не меняется")
    log("=" * 70)
    show("D1 ACC1 -> своя 96978, widgetId=999999", get(T1, f"firm/delete-config?id={F1}&widgetId={BAD_WIDGET}"))
    show("D2 ACC1 -> ЧУЖАЯ 97071, widgetId=999999", get(T1, f"firm/delete-config?id={F2}&widgetId={BAD_WIDGET}"))
    show("D3 ACC2 -> ЧУЖАЯ 96978, widgetId=999999", get(T2, f"firm/delete-config?id={F1}&widgetId={BAD_WIDGET}"))
    show("D4 ACC2 -> своя 97071, widgetId=999999 (контроль 2-й стороны)",
         get(T2, f"firm/delete-config?id={F2}&widgetId={BAD_WIDGET}"))
    show("D5 ACC1 -> ЧУЖАЯ 97071 по UUID, widgetId=999999",
         get(T1, f"firm/delete-config?id={F2_UUID}&widgetId={BAD_WIDGET}"))
    r = get(None, f"firm/delete-config?id={F1}&widgetId={BAD_WIDGET}")
    show("D6 без JWT -> 96978", r)

    # ---------------------------------------------------------------- 15.4 add-clients
    log("\n" + "=" * 70)
    log("15.4  firm/add-clients?id= (phone[]) — запись контактов/рассылка")
    log("      phone=1 невалиден -> валидация отвергнет, никому ничего не уйдёт")
    log("=" * 70)
    show("D7 ACC1 -> своя 96978, phone=1",
         post(T1, f"firm/add-clients?id={F1}", [("phone[]", BAD_PHONE)]))
    show("D8 ACC1 -> ЧУЖАЯ 97071, phone=1",
         post(T1, f"firm/add-clients?id={F2}", [("phone[]", BAD_PHONE)]))
    show("D9 ACC2 -> ЧУЖАЯ 96978, phone=1",
         post(T2, f"firm/add-clients?id={F1}", [("phone[]", BAD_PHONE)]))
    show("D10 ACC2 -> своя 97071, phone=1 (контроль 2-й стороны)",
         post(T2, f"firm/add-clients?id={F2}", [("phone[]", BAD_PHONE)]))
    show("D11 ACC1 -> ЧУЖАЯ 97071 по UUID, phone=1",
         post(T1, f"firm/add-clients?id={F2_UUID}", [("phone[]", BAD_PHONE)]))

    # ---------------------------------------------------------------- 15.6 start-service-answer-request
    log("\n" + "=" * 70)
    log("15.6  firm/start-service-answer-request?id= (service+login+password)")
    log("      service=999 не существует -> заявка не создаётся")
    log("=" * 70)
    show("D12 ACC1 -> своя 96978, service=999",
         post(T1, f"firm/start-service-answer-request?id={F1}", [("service", BAD_SERVICE)]))
    show("D13 ACC1 -> ЧУЖАЯ 97071, service=999",
         post(T1, f"firm/start-service-answer-request?id={F2}", [("service", BAD_SERVICE)]))
    show("D14 ACC2 -> ЧУЖАЯ 96978, service=999",
         post(T2, f"firm/start-service-answer-request?id={F1}", [("service", BAD_SERVICE)]))
    show("D15 ACC2 -> своя 97071, service=999 (контроль 2-й стороны)",
         post(T2, f"firm/start-service-answer-request?id={F2}", [("service", BAD_SERVICE)]))

    # ---------------------------------------------------------------- целостность
    log("\n" + "=" * 70)
    log("ЦЕЛОСТНОСТЬ: ничего не удалено и не создано")
    log("=" * 70)
    for tok, fid, who in ((T1, F1, "ACC1/96978"), (T2, F2, "ACC2/97071")):
        r = get(tok, f"firm/view?id={fid}")
        try:
            d = r.json().get("data") or {}
            wcs = d.get("widgetConfigs")
            keys = sorted(wcs.keys()) if isinstance(wcs, dict) else wcs
            log(f"  {who}: http={r.status_code} widgetConfigs keys={keys} "
                f"widget_places={d.get('widget_places')!r} name={d.get('name')!r}")
        except Exception:
            log(f"  {who}: http={r.status_code} {r.text[:100]!r}")

    log("\n### ИНТЕРПРЕТАЦИЯ")
    log("  D1/D7/D12 = 400..4xx (валидация) И D2/D8/D13 = 403")
    log("      -> ownership проверяется раньше валидации => BOLA-write нет")
    log("  D1/D7/D12 = 400 И D2/D8/D13 = тоже 400/404 (как на своей)")
    log("      -> ownership НЕ проверяется => кандидат, требует отдельного подтверждения")
    log("=== END ===")


if __name__ == "__main__":
    main()
