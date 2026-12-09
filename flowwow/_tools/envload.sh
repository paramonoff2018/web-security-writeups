#!/usr/bin/env bash
# envload.sh — безопасная загрузка .env БЕЗ `source`.
#
# Зачем: `. ./.env` падает на паролях с спецсимволами (например `P456i852t0))#`),
# и при этом печатает значение пароля в stderr -> секрет утекает в логи.
# Здесь значения читает python и экспортирует через `export KEY=...` построчно,
# без eval и без печати значений.
#
# Использование в скрипте:
#   . "$(dirname "$0")/envload.sh"
#   # дальше доступны $MR_ACC1_JWT, $MR_ACC1_PASSWORD и т.д.
#
# Значения в .env можно писать с кавычками или без — кавычки снимаются.

__envload_file="${ENVLOAD_FILE:-}"
if [ -z "$__envload_file" ]; then
  if [ -f ./myreviews/.env ]; then __envload_file=./myreviews/.env
  elif [ -f ./.env ]; then __envload_file=./.env
  else echo "envload: .env не найден" >&2; return 1 2>/dev/null || exit 1
  fi
fi

while IFS='=' read -r __k __v; do
  case "$__k" in
    ''|'#'*) continue ;;
  esac
  export "$__k=$__v"
done < <(python3 - "$__envload_file" <<'PY'
import sys
p = sys.argv[1]
for raw in open(p, encoding='utf-8'):
    s = raw.strip()
    if not s or s.startswith('#') or '=' not in s:
        continue
    k, v = s.split('=', 1)
    k = k.strip()
    if not k.replace('_', '').isalnum():
        continue
    v = v.strip()
    if len(v) >= 2 and v[0] == v[-1] and v[0] in ('"', "'"):
        v = v[1:-1]
    # значения пишем как есть; `read -r` не интерпретирует содержимое
    print(f'{k}={v}')
PY
)

unset __envload_file __line