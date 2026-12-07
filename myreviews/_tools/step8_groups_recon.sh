#!/usr/bin/env bash
# step8_groups_recon.sh — Шаг 8: READ-ONLY разведка групп компаний (parent_id)
#
# Зачем: в контракте firm/create (из бандла) есть поле Firm[parent_id]:
#   create(e){ ...; e.parent_id && t.append("Firm[parent_id]", `${e.parent_id}`); ... }
# В шагах 2-3 проверялся firm/update?id=<чужой> -> 403, но parent_id НЕ проверялся.
# Если сервер не валидирует владельца parent_id, можно привязать СВОЮ фирму
# к ЧУЖОЙ группе компаний -> серверный эффект на чужом объекте (BOLA-write).
#
# Этот скрипт НИЧЕГО не меняет: только GET firm/list под обоими аккаунтами.
# Usage: bash _tools/step8_groups_recon.sh
set -u
cd "$(dirname "$0")/.." || exit 1
. _tools/envload.sh
H_BB="${BB_HEADER:-X-Bug-Bounty: Al_x_Pv}"
API="${API_BASE:-https://myreviews.dev/v1}"
OUT="_session/_tmp/step8_groups.txt"; W=/tmp/mr8g; mkdir -p "$W"; : > "$OUT"
log(){ echo "$@" | tee -a "$OUT"; }
log "=== STEP8 GROUPS RECON (read-only) $(date -Is) ==="

dump() { # dump <label> <jwt>
  local label=$1 jwt=$2 code
  code=$(curl -s -m 40 -H "Authorization: Bearer $jwt" -H "$H_BB" \
    "$API/firm/list?page=1&per-page=20" -o "$W/$label.json" -w '%{http_code}')
  log ""
  log "--- $label firm/list http=$code ---"
  python3 - "$W/$label.json" "$label" <<'PY' 2>&1 | tee -a "$OUT"
import json, sys
d = json.load(open(sys.argv[1], encoding='utf-8', errors='replace'))
items = d if isinstance(d, list) else (d.get('data') or [])
print(f"total={len(items)}")
for it in items:
    if not isinstance(it, dict):
        continue
    sub = it.get('firms') or []
    print(f"  id={it.get('id')} uuid={it.get('uuid')} isGroup={it.get('isGroup')} "
          f"parent_id={it.get('parent_id')} name={it.get('name')!r}")
    if sub:
        for s in sub:
            if isinstance(s, dict):
                print(f"     └ child id={s.get('id')} uuid={s.get('uuid')} "
                      f"parent_id={s.get('parent_id')} name={s.get('name')!r}")
PY
  sleep 2
}

dump acc1 "${MR_ACC1_JWT:-}"
dump acc2 "${MR_ACC2_JWT:-}"

log ""
log "=== END $(date -Is) ==="