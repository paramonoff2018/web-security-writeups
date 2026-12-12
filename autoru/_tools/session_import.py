#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""session_import.py — импорт свежей сессии Авто.ру в .env + валидация.

Зачем: cookie из старых выгрузок протухают (autoru_sid инвалидируется), а документировать
«auth:false» бессмысленно. Нужен быстрый путь: взял из браузера → вставил → проверили.

Два формата на входе:
  1) cURL из DevTools → Network → любой запрос на /-/ajax/ → Copy as cURL (bash)
     (это лучший вариант: там есть HttpOnly autoru_sid и X-CSRF-Token)
  2) просто строка Cookie: "a=b; c=d" (+ отдельно csrf, если есть)

Использование:
    python3 _tools/session_import.py ACC1 --curl-file _session/_tmp/a1.curl
    python3 _tools/session_import.py ACC1 --curl "curl 'https://auto.ru/...' -H 'cookie: ...'"
    python3 _tools/session_import.py ACC2 --cookie "a=b; c=d" --csrf <token>

После импорта сразу проверяет: POST /-/ajax/desktop-lk/sessionWithUser/ → ждём auth:true
и сверяем id с AU_ACCn_USER_ID. Печатает только имена cookie, значения маскируются.
"""
import argparse, json, os, re, shlex, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ENV = os.path.join(ROOT, ".env")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))


def parse_curl(text):
    """Достаёт cookie и csrf из cURL. Работает и с '\\' переносами."""
    text = text.replace("\\\n", " ").replace("^\n", " ").replace("`\n", " ")
    cookie, csrf = None, None
    # -H 'Cookie: ...' | --header 'Cookie: ...' (Chrome + Firefox "Copy as cURL")
    m = re.search(r"(?:-H|--header)\s+[\"']cookie:\s*([^\"']+)[\"']", text, re.I)
    if m:
        cookie = m.group(1)
    if not cookie:
        # -b '...' | --cookie '<name>=<val>; ...'
        m = re.search(r"(?:^|\s)(?:-b|--cookie)\s+[\"']?([^\"'\s]+)", text, re.I)
        if m:
            cookie = m.group(1)
    m = re.search(r"(?:-H|--header)\s+[\"']x-csrf-token:\s*([^\"']+)[\"']", text, re.I)
    if m:
        csrf = m.group(1).strip()
    # --- фолбэк: сырой HTTP-заголовок (Burp/Repeater) ---
    if not cookie:
        m = re.search(r"^\s*cookie:\s*(.+)$", text, re.I | re.M)
        if m:
            cookie = m.group(1).strip()
    if not csrf:
        m = re.search(r"^\s*x-csrf-token:\s*(\S+)\s*$", text, re.I | re.M)
        if m:
            csrf = m.group(1).strip()
    # --- фолбэк: файл содержит просто "a=b; c=d" ---
    if not cookie:
        stripped = text.strip()
        if "=" in stripped and " " not in stripped.split("=", 1)[0] and (";" in stripped or len(stripped) > 40):
            cookie = " ".join(stripped.split())
    return cookie, csrf


REQ_START = re.compile(r"^(GET|POST|PUT|DELETE|PATCH|OPTIONS)\s+\S+\s+HTTP/", re.I)


def _split_requests(lines):
    """Делит строки секции на отдельные HTTP-запросы (по строке-стартеру)."""
    blocks, cur = [], None
    for line in lines:
        if REQ_START.match(line.strip()):
            if cur:
                blocks.append(cur)
            cur = [line]
        elif cur is not None:
            cur.append(line)
    if cur:
        blocks.append(cur)
    return blocks


def _block_info(blk):
    """Возвращает (host, cookie, csrf) блока."""
    host = cookie = csrf = None
    for line in blk:
        ls = line.strip()
        low = ls.lower()
        if low.startswith("host:") and host is None:
            host = ls.split(":", 1)[1].strip()
        elif low.startswith("cookie:") and cookie is None:
            cookie = ls.split(":", 1)[1].strip()
        elif low.startswith("x-csrf-token:") and csrf is None:
            csrf = ls.split(":", 1)[1].strip()
    return host, cookie, csrf


def parse_sections(text):
    """Файл в формате 'Продавец: <запросы...> \n\nПокупатель: <запросы...>'.

    В каждой секции берём ТОЛЬКО запрос с Host: auto.ru и cookie, где есть autoru_sid.
    Возвращает {'1': {...}, '2': {...}} — по номеру секции.
    """
    # 1. режем на секции по меткам
    sections = {}
    cur = None
    for line in text.splitlines():
        low = line.strip().lower()
        if low.startswith("продавец") or low.startswith("seller"):
            cur = "1"
            sections.setdefault(cur, [])
            rest = line.split(":", 1)[1] if ":" in line else ""
            if rest.strip():
                sections[cur].append(rest.strip())
            continue
        if low.startswith("покупатель") or low.startswith("buyer"):
            cur = "2"
            sections.setdefault(cur, [])
            rest = line.split(":", 1)[1] if ":" in line else ""
            if rest.strip():
                sections[cur].append(rest.strip())
            continue
        if cur:
            sections[cur].append(line)

    # 2. в каждой секции ищем запрос к auto.ru с autoru_sid (auth.auto.ru — только запасной)
    out, diag = {}, {}
    for sec, lines in sections.items():
        best, alt = None, None
        stat = []
        for blk in _split_requests(lines):
            host, cookie, csrf = _block_info(blk)
            has_sid = bool(cookie and "autoru_sid=" in cookie)
            stat.append((host or "-", has_sid))
            if not (host and has_sid):
                continue
            rec = {"cookie": cookie, "csrf": csrf, "host": host,
                   "n_cookies": len(cookie.split(";"))}
            if host == "auto.ru" and best is None:
                best = rec
            elif host.endswith("auth.auto.ru") and alt is None:
                alt = rec
        diag[sec] = stat
        if best:
            out[sec] = best
        elif alt:
            out[sec] = alt
    return out, diag


def read_env(keys=None):
    out = {}
    for raw in open(ENV, encoding="utf-8", errors="replace"):
        s = raw.strip()
        if not s or s.startswith("#") or "=" not in s:
            continue
        k, v = s.split("=", 1)
        if re.match(r"^[A-Za-z][A-Za-z0-9_]*$", k.strip()):
            out.setdefault(k.strip(), v.strip())
    return out


def write_env(vals, acc):
    """Обновляет только ключи AU_<acc>_COOKIE / _CSRF, остальное не трогает."""
    lines = open(ENV, encoding="utf-8").read().splitlines()
    tgt = {f"AU_{acc}_COOKIE": vals.get("cookie"), f"AU_{acc}_CSRF": vals.get("csrf")}
    seen = set()
    res = []
    for line in lines:
        m = re.match(r"^([A-Za-z][A-Za-z0-9_]*)\s*=", line)
        if m and m.group(1) in tgt:
            k = m.group(1)
            v = tgt.get(k)
            res.append(f"{k}={v or ''}")
            seen.add(k)
            continue
        res.append(line)
    for k, v in tgt.items():
        if k not in seen:
            res.append(f"{k}={v or ''}")
    open(ENV, "w", encoding="utf-8", newline="\n").write("\n".join(res) + "\n")


def validate(acc):
    """Свежий клиент из .env → sessionWithUser. Возвращает dict результата."""
    import importlib
    import au_client
    importlib.reload(au_client)
    c = au_client.Client(acc, env=au_client.load_env(), verbose=False)
    r = c.post("desktop-lk/sessionWithUser/", {"geo_radius": 100, "geo_id": [47]})
    try:
        data = r.json()
    except Exception:
        return {"status": r.status_code, "auth": None, "raw": r.text[:200]}
    prof = ((data.get("profile") or {}).get("autoru") or {})
    return {
        "status": r.status_code,
        "auth": data.get("auth"),
        "id": data.get("id"),
        "expect_id": c.user_id,
        "alias": prof.get("alias"),
        "emails": len(data.get("emails") or []),
        "phones": len(data.get("phones") or []),
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("acc", choices=["ACC1", "ACC2"])
    ap.add_argument("--curl")
    ap.add_argument("--curl-file")
    ap.add_argument("--cookie")
    ap.add_argument("--csrf")
    ap.add_argument("--no-validate", action="store_true")
    a = ap.parse_args()

    cookie, csrf = a.cookie, a.csrf
    raw_text = ""
    if a.curl_file:
        raw_text = open(a.curl_file, encoding="utf-8", errors="replace").read()
    elif a.curl:
        raw_text = a.curl

    if raw_text:
        low = raw_text.lower()
        if "продавец" in low or "покупатель" in low or "seller" in low or "buyer" in low:
            secs, diag = parse_sections(raw_text)
            want = a.acc[-1]  # ACC1 -> '1', ACC2 -> '2'
            print("Секции в файле:")
            for sec in sorted(diag):
                reqs = ", ".join(f"{h}{'✔sid' if s else ''}" for h, s in diag[sec]) or "пусто"
                print(f"  #{sec}: {reqs}")
            got = secs.get(want)
            found = ", ".join(f"#{k}" for k in sorted(secs)) or "нет"
            print(f"→ валидных auto.ru-запросов: {found}; берём #{want}")
            if not got:
                print(f"\n❗ В секции #{want} нет запроса к auto.ru с cookie autoru_sid.")
                print("   Нужен запрос с 'Host: auto.ru' и заголовком 'Cookie: ... autoru_sid=...'.")
                print("   В Firefox: F12 → Network → фильтр '-ajax' → POST на auto.ru → Copy as cURL.")
                sys.exit(2)
            cookie, csrf = got["cookie"], got["csrf"]
            print(f"   host={got['host']}, cookie пар: {got['n_cookies']}")
        else:
            cookie, csrf = parse_curl(raw_text)

    if not cookie:
        print("НЕ НАЙДЕН cookie. Дай --curl-file с 'Copy as cURL' или --cookie '...'")
        sys.exit(2)

    names = sorted({p.split("=", 1)[0].strip() for p in cookie.split(";") if "=" in p})
    print(f"cookie-имён: {len(names)}; autoru_sid: {'ДА' if 'autoru_sid' in names else 'НЕТ ❗'}")
    print(f"csrf: {'есть, len=%d' % len(csrf) if csrf else 'НЕТ (возьмём из cookie _csrf_token)'}")
    if not csrf:
        m = re.search(r"(?:^|;\s*)_csrf_token=([^;]+)", cookie)
        if m:
            csrf = m.group(1).strip()
            print(f"csrf взят из cookie _csrf_token, len={len(csrf)}")

    write_env({"cookie": cookie, "csrf": csrf}, a.acc)
    print(f".env обновлён: AU_{a.acc}_COOKIE ({len(cookie)} байт), AU_{a.acc}_CSRF")

    if a.no_validate:
        return
    res = validate(a.acc)
    print("\n--- проверка sessionWithUser ---")
    print(json.dumps(res, ensure_ascii=False, indent=2))
    if res.get("auth") is True:
        same = str(res.get("id")) == str(res.get("expect_id"))
        print(f"\n✅ СЕССИЯ ЖИВАЯ. id={res.get('id')} "
              f"({'совпал с .env' if same else '⚠️ НЕ совпал с AU_%s_USER_ID' % a.acc})")
    else:
        print("\n❌ Сессия не принята. Проверь, что копировал из того же браузера/профиля "
              "и что не вышел из аккаунта.")


if __name__ == "__main__":
    main()