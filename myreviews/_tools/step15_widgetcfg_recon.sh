#!/usr/bin/env bash
# step15_widgetcfg_recon.sh — Шаг 15, фаза 1: READ-ONLY разведка формы widgetConfigs.
#
# Зачем: firm/update принимает Firm[widgetConfigs][<configId>][widget_config] (JSON)
#        и Firm[widgetConfigs][<configId>][widget_places][] (см. updateConfig в бандле).
#        В шаге 8 проверялось только parent_id — «рядом» лежит целый второй канал записи.
#
# Фаза 1 — только GET, ничего не меняем:
#   R1 ACC1 firm/index  -> какие widgetConfigs-ключи есть у моей 96978
#   R2 ACC1 firm/view 96978 -> состав widget_config (кратко, без styles)
#   R3 ACC2 firm/view 97071 -> состав widget_config у чужой (для меня) фирмы
#   R4 публичный widget/get-firm 96978?config_id=<свой>  -> что из конфига уходит наружу
#
# Usage: bash _tools/step15_widgetcfg_recon.sh -> _session/_tmp/step15_recon.txt
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
API="${API_BASE:-https://myreviews.dev/v1}"
OUT="_session/_tmp/step15_recon.txt"; W=/tmp/mr15recon; rm -rf "$W"; mkdir -p "$W"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }

T1="$MR_ACC1_JWT"; T2="$MR_ACC2_JWT"
F1=96978   # моя фирма (ACC1)
F2=97071   # фирма ACC2

get(){ # get <token|-> <label> <path>
  local tok="$1" lab="$2" path="$3"
  local args=(-s -m 40 -g -H "$H_BB")
  [ "$tok" != "-" ] && args+=(-H "Authorization: Bearer $tok")
  local code; code=$(curl "${args[@]}" "$API/$path" -o "$W/$lab.json" -w '%{http_code}')
  log "  $lab  http=$code  size=$(wc -c < "$W/$lab.json")  $path"
  sleep 2
}

log "=== STEP15 ФАЗА 1: widgetConfigs recon (READ-ONLY) $(date -Is) ==="
log ""
log "### R1. ACC1 firm/index (fields=id,name,uuid,widgetConfigs)"
get "$T1" r1_index "firm/index?fields=id,name,uuid,isGroup,widgetConfigs&per-page=50"
log ""
log "### R2. ACC1 firm/view?id=$F1 (моя фирма)"
get "$T1" r2_view1 "firm/view?id=$F1"
log ""
log "### R3. ACC2 firm/view?id=$F2 (фирма ACC2)"
get "$T2" r3_view2 "firm/view?id=$F2"

log ""
log "### Разбор конфигов"
python3 - "$W" >> "$OUT" 2>&1 <<'PY'
import json, sys, os
W = sys.argv[1]

def brief(cfg):
    if not isinstance(cfg, dict):
        return f"<{type(cfg).__name__}> {str(cfg)[:60]}"
    out = {}
    for k, v in cfg.items():
        if k == 'styles':
            out['styles'] = f"<str len={len(v) if isinstance(v,str) else '?'}>"
        elif k == 'logo':
            out['logo'] = {kk: (f"<str len={len(vv)}>" if isinstance(vv,str) and len(vv)>40 else vv)
                           for kk, vv in (v.items() if isinstance(v,dict) else [])}
        elif k == 'tags':
            out['tags'] = f"<list len={len(v) if isinstance(v,list) else '?'}> {str(v)[:60]}"
        elif isinstance(v, str) and len(v) > 60:
            out[k] = f"<str len={len(v)}> {v[:40]!r}"
        else:
            out[k] = v
    return out

for lab in ('r2_view1', 'r3_view2'):
    p = os.path.join(W, lab + '.json')
    try:
        d = json.load(open(p, encoding='utf-8'))
    except Exception as e:
        print(f"\n[{lab}] parse_error {e}"); continue
    data = d.get('data') or {}
    print(f"\n[{lab}] firm id={data.get('id')} name={data.get('name')!r} uuid={data.get('uuid')}")
    wcs = data.get('widgetConfigs')
    if not isinstance(wcs, dict):
        print(f"  widgetConfigs = {wcs!r}"); continue
    print(f"  widgetConfigs keys = {sorted(wcs.keys())}")
    for cid, c in sorted(wcs.items()):
        print(f"   -- config_id={cid}: fields={sorted(c.keys()) if isinstance(c,dict) else c}")
        print(f"      {json.dumps(brief(c.get('widget_config')), ensure_ascii=False)[:900]}")
        wp = c.get('widget_places')
        print(f"      widget_places = {json.dumps(wp, ensure_ascii=False)[:200]}")
PY

log ""
log "### R4. публичный виджет get-firm для своей фирмы (без JWT)"
for CID in "" "?config_id=1" "?config_id=2"; do
  lab="r4_pub$(echo "$CID" | tr -d '?=')"
  get "-" "$lab" "widget/get-firm/$F1$CID"
done
python3 - "$W" >> "$OUT" 2>&1 <<'PY'
import json, sys, os
W = sys.argv[1]
base = None
for lab in ('r4_pub', 'r4_pubconfig_id1', 'r4_pubconfig_id2'):
    p = os.path.join(W, lab + '.json')
    if not os.path.exists(p):
        continue
    try:
        d = json.load(open(p, encoding='utf-8'))
    except Exception as e:
        print(f"\n[{lab}] parse_error {e}"); continue
    data = d.get('data') if isinstance(d, dict) else d
    keys = sorted(data.keys()) if isinstance(data, dict) else type(data).__name__
    print(f"\n[{lab}] top_keys={sorted(d.keys()) if isinstance(d,dict) else '?'}")
    print(f"  data_keys={keys}")
    wc = data.get('widgetConfig') if isinstance(data, dict) else None
    if wc:
        wcfg = wc.get('widget_config') if isinstance(wc, dict) else None
        print(f"  widgetConfig.id={wc.get('id') if isinstance(wc,dict) else '?'} "
              f"name={wc.get('name') if isinstance(wc,dict) else '?'}")
        if isinstance(wcfg, dict):
            print(f"  widget_config keys={sorted(wcfg.keys())}")
            print(f"  lang={wcfg.get('lang')!r} color={wcfg.get('color')!r} "
                  f"tags={str(wcfg.get('tags'))[:60]} styles_len={len(wcfg.get('styles') or '')}")
PY

log ""
log "=== END $(date -Is) ==="
