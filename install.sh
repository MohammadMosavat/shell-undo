#!/usr/bin/env bash
set -e
SRC="$(cd "$(dirname "$0")" && pwd)/undo.sh"
DEST="$HOME/.undo.sh"
LINE='source ~/.undo.sh'

cp "$SRC" "$DEST"
echo "installed $DEST"

for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
  [ -f "$rc" ] || continue
  if grep -qxF "$LINE" "$rc"; then
    echo "already hooked into $rc"
  else
    printf '\n# shell-undo\n%s\n' "$LINE" >> "$rc"
    echo "hooked into $rc"
  fi
done

echo "done. restart your shell or run: source ~/.bashrc  (or ~/.zshrc)"
