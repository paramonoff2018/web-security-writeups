#!/usr/bin/env bash
# ai-install — установка обёрток ai-run / ai-bg / ai-bg-status в PATH.
#
# Копирует скрипты из этого каталога (_tools/) в ~/.local/bin (он в PATH)
# и делает исполняемыми. Идемпотентно — можно запускать повторно.
#
# Использование:
#   bash _tools/ai-install.sh
#
# Глобально (для всех проектов на этой машине) достаточно установить один раз:
# скрипты кладутся в ~/.local/bin, который уже в PATH (см. ~/.bashrc).
set -eu

SRC="$(cd "$(dirname "$0")" && pwd)"
DEST="$HOME/.local/bin"
mkdir -p "$DEST"

for f in ai-run ai-bg ai-bg-status; do
  cp "$SRC/$f" "$DEST/$f"
  chmod +x "$DEST/$f"
  echo "installed: $DEST/$f"
done

echo "OK. Проверка: ai-run \"echo hi\" && cat .ai-out/last.log"
