
#!/usr/bin/env bash

# Shell-Undo 3.0.1
# Reversible rm, mv and cp operations for interactive Bash.

# --------------------------------------------------
# Configuration
# --------------------------------------------------

UNDO_VERSION="3.0.1"

UNDO_DATA="${XDG_DATA_HOME:-$HOME/.local/share}/shell-undo"
UNDO_TRASH="${XDG_DATA_HOME:-$HOME/.local/share}/Trash"

# Public variables used by tests and other scripts.
UNDO_FILES="$UNDO_TRASH/files"
UNDO_INFO="$UNDO_TRASH/info"
UNDO_JOURNAL="$UNDO_DATA/history.tsv"

# Initialize paths immediately when this file is sourced.
mkdir -p "$UNDO_FILES" "$UNDO_INFO" "$UNDO_DATA"

# --------------------------------------------------
# Helpers
# --------------------------------------------------

_undo_message() {
    printf '[shell-undo] %s\n' "$*"
}

_undo_error() {
    printf '[shell-undo] Error: %s\n' "$*" >&2
}

_undo_encode() {
    printf '%s' "$1" | base64 | tr -d '\n'
}

_undo_decode() {
    printf '%s' "$1" | base64 -d
}

_undo_absolute() {
    local path="$1"

    if [[ "$path" != /* ]]; then
        path="$PWD/$path"
    fi

    realpath -m -s -- "$path"
}

_undo_new_id() {
    printf '%s-%s-%s' \
        "$(date +%s)" \
        "$BASHPID" \
        "$RANDOM"
}

_undo_unique_name() {
    local name="$1"
    local candidate="$name"
    local number=1

    while [[ -e "$UNDO_FILES/$candidate" ||
             -e "$UNDO_INFO/$candidate.trashinfo" ]]; do
        candidate="${name}.${number}"
        ((number++))
    done

    printf '%s' "$candidate"
}

_undo_percent_encode() {
    python3 -c '
import sys
from urllib.parse import quote
print(quote(sys.argv[1], safe="/"))
' "$1"
}

_undo_log() {
    local id="$1"
    local action="$2"
    local original="$3"
    local destination="$4"

    printf '%s\t%s\t%s\t%s\n' \
        "$id" \
        "$action" \
        "$(_undo_encode "$original")" \
        "$(_undo_encode "$destination")" \
        >> "$UNDO_JOURNAL"
}

# --------------------------------------------------
# Trash integration
# --------------------------------------------------

_undo_to_trash() {
    local original="$1"
    local name
    local trash_path
    local info_path
    local temp_info
    local encoded_path
    local deletion_date
    local id

    [[ -e "$original" || -L "$original" ]] || {
        _undo_error "File does not exist: $original"
        return 1
    }

    [[ "$original" != "/" ]] || {
        _undo_error "Refusing to move the root directory to Trash."
        return 1
    }

    name="$(_undo_unique_name "$(basename "$original")")"

    trash_path="$UNDO_FILES/$name"
    info_path="$UNDO_INFO/$name.trashinfo"

    encoded_path="$(_undo_percent_encode "$original")"
    deletion_date="$(date '+%Y-%m-%dT%H:%M:%S')"

    temp_info="$(mktemp "$UNDO_INFO/.shell-undo-XXXXXX")"

    {
        printf '[Trash Info]\n'
        printf 'Path=%s\n' "$encoded_path"
        printf 'DeletionDate=%s\n' "$deletion_date"
    } > "$temp_info"

    if ! command mv -- "$original" "$trash_path"; then
        command rm -f -- "$temp_info"
        _undo_error "Could not move file to Trash: $original"
        return 1
    fi

    if ! command mv -- "$temp_info" "$info_path"; then
        command mv -- "$trash_path" "$original"
        command rm -f -- "$temp_info"
        _undo_error "Could not create Trash metadata."
        return 1
    fi

    id="$(_undo_new_id)"

    _undo_log "$id" "RM" "$original" "$trash_path"

    _undo_message "Moved to Trash: $original"
}

# --------------------------------------------------
# rm wrapper
# --------------------------------------------------

rm() {
    local recursive=false
    local force=false
    local interactive=false
    local verbose=false
    local parsing=true
    local argument
    local path
    local result=0

    local -a operands=()

    for argument in "$@"; do

        if [[ "$parsing" == true ]]; then
            case "$argument" in
                --)
                    parsing=false
                    continue
                    ;;

                -r|-R|-rf|-fr|-fR|-Rf|-rfi|-fir)
                    recursive=true
                    [[ "$argument" == *f* ]] && force=true
                    [[ "$argument" == *i* ]] && interactive=true
                    continue
                    ;;

                -f)
                    force=true
                    continue
                    ;;

                -r|-R)
                    recursive=true
                    continue
                    ;;

                -i|-I)
                    interactive=true
                    continue
                    ;;

                -v)
                    verbose=true
                    continue
                    ;;

                --recursive)
                    recursive=true
                    continue
                    ;;

                --force)
                    force=true
                    continue
                    ;;

                --interactive)
                    interactive=true
                    continue
                    ;;

                --verbose)
                    verbose=true
                    continue
                    ;;

                -d|--dir)
                    _undo_error "The -d/--dir option is not supported."
                    _undo_error "No files were deleted."
                    return 1
                    ;;

                -*)
                    _undo_error "Unsupported rm option: $argument"
                    _undo_error "No files were deleted."
                    return 1
                    ;;

                *)
                    parsing=false
                    ;;
            esac
        fi

        operands+=("$argument")
    done

    [[ ${#operands[@]} -gt 0 ]] || {
        _undo_error "No files specified."
        return 1
    }

    for path in "${operands[@]}"; do

        if [[ ! -e "$path" && ! -L "$path" ]]; then
            if [[ "$force" == true ]]; then
                continue
            fi

            _undo_error "No such file: $path"
            result=1
            continue
        fi

        if [[ -d "$path" && ! -L "$path" &&
              "$recursive" != true ]]; then
            _undo_error "Cannot remove directory without -r: $path"
            result=1
            continue
        fi

        if [[ "$interactive" == true ]]; then
            printf 'Move to Trash: %s? [y/N] ' "$path"
            read -r answer

            [[ "$answer" =~ ^[Yy]$ ]] || continue
        fi

        path="$(_undo_absolute "$path")"

        if _undo_to_trash "$path"; then
            if [[ "$verbose" == true ]]; then
                printf 'removed: %s\n' "$path"
            fi
        else
            result=1
        fi
    done

    return "$result"
}

# --------------------------------------------------
# mv wrapper
# --------------------------------------------------

mv() {
    if [[ $# -ne 2 ]]; then
        _undo_error "Undo tracking currently supports one source and one destination."
        _undo_error "For this operation, use: mv SOURCE DESTINATION"
        return 1
    fi

    local source="$1"
    local destination="$2"
    local original_destination

    [[ -e "$source" || -L "$source" ]] || {
        _undo_error "Source does not exist: $source"
        return 1
    }

    source="$(_undo_absolute "$source")"

    if [[ -d "$destination" ]]; then
        destination="$destination/$(basename "$source")"
    fi

    original_destination="$(_undo_absolute "$destination")"

    if [[ -e "$original_destination" || -L "$original_destination" ]]; then
        _undo_error "Destination already exists."
        _undo_error "Use the system mv command if you intend to overwrite it."
        return 1
    fi

    command mv -- "$source" "$original_destination" || return 1

    _undo_log "$(_undo_new_id)" "MV" \
        "$source" "$original_destination"

    _undo_message "Moved: $source -> $original_destination"
}

# --------------------------------------------------
# cp wrapper
# --------------------------------------------------

cp() {
    if [[ $# -ne 2 ]]; then
        _undo_error "Undo tracking currently supports one source and one destination."
        _undo_error "For this operation, use: cp SOURCE DESTINATION"
        return 1
    fi

    local source="$1"
    local destination="$2"

    [[ -e "$source" || -L "$source" ]] || {
        _undo_error "Source does not exist: $source"
        return 1
    }

    source="$(_undo_absolute "$source")"

    if [[ -d "$destination" ]]; then
        destination="$destination/$(basename "$source")"
    fi

    destination="$(_undo_absolute "$destination")"

    if [[ -e "$destination" || -L "$destination" ]]; then
        _undo_error "Destination already exists."
        _undo_error "Refusing to overwrite an existing file."
        return 1
    fi

    command cp -a -- "$source" "$destination" || return 1

    _undo_log "$(_undo_new_id)" "CP" \
        "$source" "$destination"

    _undo_message "Copied: $source -> $destination"
}

# --------------------------------------------------
# History
# --------------------------------------------------

_undo_list() {
    if [[ ! -s "$UNDO_JOURNAL" ]]; then
        _undo_message "History is empty."
        return 0
    fi

    printf '\n'
    printf '%-28s %-8s %-35s %s\n' \
        "ID" "ACTION" "ORIGINAL" "DESTINATION"

    printf '%s\n' \
        "--------------------------------------------------------------------------------"

    while IFS=$'\t' read -r id action original destination; do

        [[ -n "$id" ]] || continue

        original="$(_undo_decode "$original")"
        destination="$(_undo_decode "$destination")"

        printf '%-28s %-8s %-35s %s\n' \
            "$id" "$action" "$original" "$destination"

    done < "$UNDO_JOURNAL"

    printf '\n'
}

# --------------------------------------------------
# Undo operations
# --------------------------------------------------

_undo_restore_id() {
    local target_id="$1"

    local id
    local action
    local encoded_original
    local encoded_destination
    local original
    local destination
    local found=false

    local -a matching_rows=()

    while IFS= read -r line; do
        IFS=$'\t' read -r id action \
            encoded_original encoded_destination <<< "$line"

        [[ "$id" == "$target_id" ]] || continue

        matching_rows+=("$line")
        found=true

    done < "$UNDO_JOURNAL"

    [[ "$found" == true ]] || {
        _undo_error "Operation not found: $target_id"
        return 1
    }

    for line in "${matching_rows[@]}"; do

        IFS=$'\t' read -r id action \
            encoded_original encoded_destination <<< "$line"

        original="$(_undo_decode "$encoded_original")"
        destination="$(_undo_decode "$encoded_destination")"

        case "$action" in

            RM)
                if [[ -e "$original" || -L "$original" ]]; then
                    _undo_error "Original location already exists: $original"
                    return 1
                fi

                [[ -e "$destination" || -L "$destination" ]] || {
                    _undo_error "Trashed file is missing: $destination"
                    return 1
                }

                command mkdir -p -- "$(dirname "$original")"

                command mv -- "$destination" "$original" || return 1

                command rm -f -- \
                    "$UNDO_INFO/$(basename "$destination").trashinfo"

                _undo_message "Restored: $original"
                ;;

            MV)
                if [[ -e "$original" || -L "$original" ]]; then
                    _undo_error "Original location already exists: $original"
                    return 1
                fi

                [[ -e "$destination" || -L "$destination" ]] || {
                    _undo_error "Moved destination is missing: $destination"
                    return 1
                }

                command mkdir -p -- "$(dirname "$original")"

                command mv -- "$destination" "$original" || return 1

                _undo_message "Reversed move: $destination"
                ;;

            CP)
                [[ -e "$destination" || -L "$destination" ]] || {
                    _undo_error "Copied destination is missing: $destination"
                    return 1
                }

                command rm -rf -- "$destination" || return 1

                _undo_message "Removed copied file: $destination"
                ;;

            *)
                _undo_error "Unknown operation: $action"
                return 1
                ;;
        esac
    done

    # Remove the completed operation from the journal.
    local temporary_journal
    temporary_journal="$(mktemp "$UNDO_DATA/.history-XXXXXX")"

    awk -F '\t' -v target="$target_id" \
        '$1 != target' "$UNDO_JOURNAL" > "$temporary_journal"

    command mv -- "$temporary_journal" "$UNDO_JOURNAL"
}

_undo_latest_id() {
    [[ -s "$UNDO_JOURNAL" ]] || return 1

    awk -F '\t' 'NF >= 4 { id = $1 } END { if (id != "") print id }' \
        "$UNDO_JOURNAL"
}

_undo_find_path_id() {
    local requested
    local id
    local action
    local original
    local destination
    local decoded_original
    local decoded_destination
    local found=""

    requested="$(_undo_absolute "$1")"

    while IFS=$'\t' read -r id action original destination; do

        decoded_original="$(_undo_decode "$original")"
        decoded_destination="$(_undo_decode "$destination")"

        if [[ "$decoded_original" == "$requested" ||
              "$decoded_destination" == "$requested" ]]; then
            found="$id"
        fi

    done < "$UNDO_JOURNAL"

    [[ -n "$found" ]] || return 1

    printf '%s' "$found"
}

# --------------------------------------------------
# Tutorial
# --------------------------------------------------

_undo_tutorial() {
    cat <<'EOF'

Shell-Undo Tutorial
===================

1. Remove a file safely:

   rm file.txt

   The file is moved to the Linux desktop Trash.

2. Remove a directory:

   rm -r my-folder

3. Restore the latest operation:

   undo

4. Restore an operation associated with a path:

   undo /home/user/file.txt

   Relative paths are also supported:

   undo file.txt

5. Display operation history:

   undo list

6. Display help:

   undo help

Important:
- Shell-Undo works when loaded into Bash.
- It does not intercept sudo rm or /bin/rm.
- mv and cp tracking currently supports one source and one destination.
- Existing destinations are not overwritten by the tracked mv/cp wrappers.
- Undoing cp removes the copied destination.
- Avoid modifying a copied destination before undoing it.

EOF
}

# --------------------------------------------------
# Main command
# --------------------------------------------------

undo() {
    local command="${1:-}"
    local id

    case "$command" in

        "" )
            id="$(_undo_latest_id)" || {
                _undo_message "Nothing to undo."
                return 0
            }

            _undo_restore_id "$id"
            ;;

        list|history)
            _undo_list
            ;;

        help|--help|-h)
            cat <<'EOF'

Shell-Undo 3.0.1

Usage:
  undo
  undo PATH
  undo list
  undo tutorial
  undo help
  undo version

Commands:
  undo              Undo the latest operation
  undo PATH         Undo the latest operation involving PATH
  undo list         Display operation history
  undo tutorial     Display the tutorial
  undo version      Display version

EOF
            ;;

        tutorial)
            _undo_tutorial
            ;;

        version|--version|-v)
            printf 'Shell-Undo %s\n' "$UNDO_VERSION"
            ;;

        *)
            id="$(_undo_find_path_id "$command")" || {
                _undo_error "No operation found for: $command"
                return 1
            }

            _undo_restore_id "$id"
            ;;
    esac
}
