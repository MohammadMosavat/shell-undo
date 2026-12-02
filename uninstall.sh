#!/usr/bin/env bash
set -e
for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
  [ -f "$rc" ] || continue
  sed -i '/^# shell-undo$/d;/^source ~\/\.undo\.sh$/d' "$rc"
  echo "cleaned $rc"
done
rm -f "$HOME/.undo.sh"
echo "removed ~/.undo.sh"
echo "your trash and journal are kept in ${XDG_DATA_HOME:-$HOME/.local/share}/undo (delete manually if you want)"
