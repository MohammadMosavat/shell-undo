
#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

TMP="$(mktemp -d)"
trap 'command rm -rf -- "$TMP"' EXIT

export HOME="$TMP/home"
export XDG_DATA_HOME="$HOME/.local/share"

mkdir -p "$HOME" "$TMP/work"

source "$ROOT/src/undo.sh"

cd "$TMP/work"

echo "Running Shell-Undo tests..."

# Check configuration
[[ -n "$UNDO_FILES" ]]
[[ -n "$UNDO_INFO" ]]
[[ -n "$UNDO_JOURNAL" ]]

echo "[PASS] Configuration initialized"

# Test 1: rm
printf 'hello\n' > sample.txt

rm sample.txt

[[ ! -e sample.txt ]]
[[ -f "$UNDO_FILES/sample.txt" ]]

echo "[PASS] rm moves files to Trash"

undo "$TMP/work/sample.txt"

[[ -f sample.txt ]]
[[ ! -e "$UNDO_FILES/sample.txt" ]]

echo "[PASS] Undo rm restores files"

# Test 2: rm -r
mkdir -p directory/subdirectory
printf 'test\n' > directory/subdirectory/file.txt

rm -r directory

[[ ! -e directory ]]

undo "$TMP/work/directory"

[[ -f directory/subdirectory/file.txt ]]

echo "[PASS] Undo rm -r restores directories"

# Test 3: cp
printf 'copy test\n' > original.txt

cp original.txt copied.txt

[[ -f copied.txt ]]

undo "$TMP/work/copied.txt"

[[ ! -e copied.txt ]]
[[ -f original.txt ]]

echo "[PASS] Undo cp removes copied files"

# Test 4: mv
mv original.txt moved.txt

[[ -f moved.txt ]]
[[ ! -e original.txt ]]

undo "$TMP/work/moved.txt"

[[ -f original.txt ]]
[[ ! -e moved.txt ]]

echo "[PASS] Undo mv restores original location"

# Test 5: history
printf 'history test\n' > history.txt

rm history.txt

undo list > "$TMP/history-output.txt"

grep -q "RM" "$TMP/history-output.txt"

echo "[PASS] History records operations"

undo "$TMP/work/history.txt"

[[ -f history.txt ]]

echo "[PASS] Path-based undo"

echo
echo "All Shell-Undo tests passed!"
