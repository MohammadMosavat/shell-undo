# undo.sh — safe rm/mv/cp with `undo`. Source from ~/.bashrc or ~/.zshrc
UNDO_HOME="${XDG_DATA_HOME:-$HOME/.local/share}/undo"
UNDO_TRASH="$UNDO_HOME/trash"
UNDO_JOURNAL="$UNDO_HOME/journal.tsv"
command mkdir -p "$UNDO_TRASH" && command touch "$UNDO_JOURNAL"

# ---------- helpers ----------
_undo_id() { printf 'u%s' "$(date +%s%N)"; }

_undo_abs() {
  local p="$1"
  while [ "${#p}" -gt 1 ] && [ "${p%/}" != "$p" ]; do p="${p%/}"; done
  case "$p" in /*) printf '%s' "$p" ;; *) printf '%s/%s' "$PWD" "$p" ;; esac
}

_undo_exists() { [ -e "$1" ] || [ -L "$1" ]; }

# id kind a b c  (empty fields stored as "-")
_undo_log() {
  printf '%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "${4:--}" "${5:--}" >> "$UNDO_JOURNAL"
}

_undo_slot() {
  local s="$UNDO_TRASH/$1.$RANDOM$RANDOM"
  command mkdir -p "$s" && printf '%s' "$s"
}

# move path into trash, print new location
_undo_stash() {
  local src="$1" slot
  slot="$(_undo_slot "$2")" || return 1
  command mv -- "$src" "$slot/" || return 1
  printf '%s/%s' "$slot" "${src##*/}"
}

# copy path into trash (original stays), print backup location
_undo_backup() {
  local src="$1" slot
  slot="$(_undo_slot "$2")" || return 1
  command cp -a -- "$src" "$slot/" || return 1
  printf '%s/%s' "$slot" "${src##*/}"
}

# ---------- rm ----------
rm() {
  local arg end=0 rec=0 force=0 id f p backup rc=0
  local -a files=()
  for arg in "$@"; do
    if [ $end = 1 ]; then files+=("$arg"); continue; fi
    case "$arg" in
      --) end=1 ;;
      --recursive) rec=1 ;;
      --force) force=1 ;;
      --*) ;;
      -?*)
        case "$arg" in *[rR]*) rec=1 ;; esac
        case "$arg" in *f*) force=1 ;; esac ;;
      *) files+=("$arg") ;;
    esac
  done
  [ ${#files[@]} -eq 0 ] && { command rm "$@"; return; }

  id="$(_undo_id)"
  for f in "${files[@]}"; do
    p="$(_undo_abs "$f")"
    if ! _undo_exists "$p"; then
      [ $force = 1 ] || { echo "rm: cannot remove '$f': No such file or directory" >&2; rc=1; }
      continue
    fi
    if [ -d "$p" ] && [ ! -L "$p" ] && [ $rec = 0 ]; then
      echo "rm: cannot remove '$f': Is a directory" >&2; rc=1; continue
    fi
    if backup="$(_undo_stash "$p" "$id")"; then
      _undo_log "$id" trash "$p" - "$backup"
    else
      echo "rm: failed to trash '$f'" >&2; rc=1
    fi
  done
  return $rc
}

# ---------- mv / cp ----------
_undo_xfer() {
  local op="$1"; shift
  local arg end=0 ok=1 have=0 last="" rc=0 id dst s s_abs target backup kind
  local -a flags=() srcs=()
  for arg in "$@"; do
    if [ $end = 0 ]; then
      case "$arg" in
        --) end=1; continue ;;
        -?*) case "$arg" in -*[!rRavfpi-]*) ok=0 ;; esac; flags+=("$arg"); continue ;;
      esac
    fi
    [ $have = 1 ] && srcs+=("$last")
    last="$arg"; have=1
  done
  # unsupported flags or too few args -> hand off to the real command
  [ $ok = 1 ] && [ ${#srcs[@]} -gt 0 ] || { command "$op" "$@"; return; }

  id="$(_undo_id)"
  dst="$(_undo_abs "$last")"
  for s in "${srcs[@]}"; do
    s_abs="$(_undo_abs "$s")"
    if ! _undo_exists "$s_abs"; then
      echo "$op: cannot stat '$s': No such file or directory" >&2; rc=1; continue
    fi
    if [ ${#srcs[@]} -gt 1 ] || [ -d "$dst" ]; then
      target="$dst/${s_abs##*/}"
    else
      target="$dst"
    fi
    if [ "$s_abs" = "$target" ]; then
      command "$op" -- "$s" "$last"; rc=1; continue
    fi

    backup="-"
    if _undo_exists "$target"; then
      if [ "$op" = mv ]; then
        backup="$(_undo_stash "$target" "$id")"
      else
        backup="$(_undo_backup "$target" "$id")"
      fi || { echo "$op: could not back up '$target'" >&2; rc=1; continue; }
    fi

    if [ "$op" = mv ]; then
      command mv -- "$s_abs" "$target"
    else
      command cp "${flags[@]}" -- "$s_abs" "$target"
    fi
    if [ $? -eq 0 ]; then
      [ "$op" = mv ] && kind=moved || kind=copied
      _undo_log "$id" "$kind" "$s_abs" "$target" "$backup"
    else
      rc=1
      [ "$op" = mv ] && [ "$backup" != "-" ] && command mv -- "$backup" "$target"
    fi
  done
  return $rc
}
mv() { _undo_xfer mv "$@"; }
cp() { _undo_xfer cp "$@"; }

# ---------- undo ----------
_undo_list() {
  local id kind a b c ts when
  command tail -n 30 "$UNDO_JOURNAL" | while IFS=$'\t' read -r id kind a b c; do
    ts="${id#u}"; ts="${ts%?????????}"
    when="$(date -d "@$ts" '+%m-%d %H:%M:%S')"
    case "$kind" in
      trash)  printf '%s  rm  %s\n' "$when" "$a" ;;
      moved)  printf '%s  mv  %s -> %s\n' "$when" "$a" "$b" ;;
      copied) printf '%s  cp  %s -> %s\n' "$when" "$a" "$b" ;;
    esac
  done
}

_undo_clean() {
  local days="${1:-30}"
  command find "$UNDO_TRASH" -mindepth 1 -maxdepth 1 -mtime +"$days" -exec rm -rf {} +
  echo "purged trash older than $days days"
}

undo() {
  case "${1:-}" in
    list|-l) _undo_list; return ;;
    clean)   _undo_clean "${2:-30}"; return ;;
    -h|--help) echo "usage: undo | undo list | undo clean [days]"; return ;;
  esac

  local id _id kind a b c lines rc=0
  id="$(command tail -n 1 "$UNDO_JOURNAL" | command cut -f1)"
  [ -n "$id" ] || { echo "undo: nothing to undo"; return 1; }
  lines="$(command awk -F'\t' -v id="$id" '$1==id' "$UNDO_JOURNAL" | command tac)"

  while IFS=$'\t' read -r _id kind a b c; do
    case "$kind" in
      trash)
        if _undo_exists "$a"; then
          echo "undo: '$a' already exists; your copy is in $c" >&2; rc=1
        else
          command mkdir -p "$(dirname "$a")" && command mv -- "$c" "$a" \
            && echo "restored $a" || rc=1
        fi ;;
      moved)
        if _undo_exists "$a"; then
          echo "undo: '$a' exists, can't move back (file is still at $b)" >&2; rc=1
        else
          command mkdir -p "$(dirname "$a")" && command mv -- "$b" "$a" \
            && echo "moved back $a" || { rc=1; continue; }
          if [ "$c" != "-" ]; then command mv -- "$c" "$b" && echo "restored overwritten $b"; fi
        fi ;;
      copied)
        if _undo_exists "$b"; then _undo_stash "$b" "$_id" >/dev/null && echo "removed copy $b"; fi
        if [ "$c" != "-" ]; then command mv -- "$c" "$b" && echo "restored overwritten $b"; fi ;;
    esac
  done <<< "$lines"

  command awk -F'\t' -v id="$id" '$1!=id' "$UNDO_JOURNAL" > "$UNDO_JOURNAL.tmp" \
    && command mv "$UNDO_JOURNAL.tmp" "$UNDO_JOURNAL"
  return $rc
}
