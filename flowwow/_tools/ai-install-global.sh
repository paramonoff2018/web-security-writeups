#!/usr/bin/env bash
# ai-install-global — установка обёрток и глобальных правил для ВСЕХ проектов.
#
# Что делает:
#   1) копирует ai-run / ai-bg / ai-bg-status в ~/.local/bin (он в PATH);
#   2) ставит глобальные правила Continue в ~/.continue/rules/;
#   3) добавляет .ai-out/ в глобальный git-ignore.
#
# Идемпотентно — можно запускать повторно.
# Использование:  bash _tools/ai-install-global.sh
set -eu

SRC="$(cd "$(dirname "$0")" && pwd)"

# 1. скрипты в PATH
DEST="$HOME/.local/bin"
mkdir -p "$DEST"
for f in ai-run ai-bg ai-bg-status; do
  cp "$SRC/$f" "$DEST/$f"
  chmod +x "$DEST/$f"
  echo "installed: $DEST/$f"
done

# 2. глобальные правила Continue
RULES_DIR="$HOME/.continue/rules"
mkdir -p "$RULES_DIR"
cp "$SRC/GLOBAL-RULES.md" "$RULES_DIR/ai-terminal.md"
echo "installed: $RULES_DIR/ai-terminal.md"

# 3. глобальный git-ignore
IGN="$HOME/.config/git/ignore"
mkdir -p "$(dirname "$IGN")"
touch "$IGN"
if ! grep -qxF '.ai-out/' "$IGN"; then
  echo '.ai-out/' >> "$IGN"
  echo "added .ai-out/ to $IGN"
fi
git config --global core.excludesFile "$IGN"
echo "core.excludesFile = $(git config --global --get core.excludesFile)"

echo
echo "OK. Проверка:"
echo '  ai-run "echo hi" && cat .ai-out/last.log'
