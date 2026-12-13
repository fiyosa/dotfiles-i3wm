#!/usr/bin/env bash
# dock-gen.sh — generate ~/.cache/eww-dock.json from apps.json.
# Usage: dock-gen.sh [--once]     (default: daemon)
# Pure bash + desktop-lib.sh. No Python.

set -u

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
. "$SCRIPT_DIR/desktop-lib.sh"

CACHE_DIR="${EWW_CACHE_DIR:-$HOME/.cache}"
OUTPUT_FILE="$CACHE_DIR/eww-dock.json"
APPS_JSON="${EWW_CONFIG_DIR:-$HOME/.config/eww}/apps.json"
DEBOUNCE=1

log() { printf '[dock-gen] %s\n' "$*" >&2; }

build_dock() {
    local theme app_id entry_name entry_exec entry_icon entry_cats
    local name exec_cmd category icon id

    theme="$(dotfiles_get ICON_THEME hicolor)"
    log "Icon theme: $theme"

    if [[ ! -f $APPS_JSON ]]; then
        log "apps.json tidak ditemukan: $APPS_JSON"
        printf '[]\n'
        return 0
    fi

    if ! jq -e 'type == "array"' "$APPS_JSON" >/dev/null 2>&1; then
        log "apps.json invalid JSON"
        printf '[]\n'
        return 0
    fi

    build_icon_index "$theme"

    local items='[]'
    while IFS= read -r id; do
        [[ -z $id ]] && continue
        if find_desktop_entry "$id"; then
            id="$id"
            entry_name="$DE_NAME"
            entry_exec="$DE_EXEC"
            entry_icon="$DE_ICON"
            entry_cats="$DE_CATS"
            category="$(classify_category "$entry_cats")"
            icon="$(resolve_icon_with_category "$entry_icon" "$category")"
            name="$entry_name"
            exec_cmd="$entry_exec"
        else
            log ".desktop tidak ditemukan untuk: $id"
            name="$id"
            exec_cmd="$id"
            icon="$(resolve_icon_with_category "$id" Other)"
        fi
        items="$(jq -c --arg id "$id" --arg name "$name" \
                         --arg exec "$exec_cmd" --arg icon "$icon" \
                         '. + [{id:$id,name:$name,exec:$exec,icon:$icon}]' <<< "$items")"
    done < <(jq -r '.[] | (.name // "") | tostring' "$APPS_JSON")

    printf '%s' "$items"
}

write_output() {
    local dock="$1" tmp
    mkdir -p "$CACHE_DIR"
    tmp="$OUTPUT_FILE.tmp"
    if printf '%s\n' "$dock" | jq . > "$tmp" 2>/dev/null; then
        mv -f "$tmp" "$OUTPUT_FILE"
    else
        rm -f "$tmp"
    fi
    log "Regenerated -> $OUTPUT_FILE"
    # Single line JSON on stdout, consumed by eww deflisten.
    printf '%s\n' "$dock"
}

generate_once() { write_output "$(build_dock)"; }

run_daemon() {
    local apps_dir cf_dir
    apps_dir="$(dirname -- "$APPS_JSON")"
    cf_dir="$(dirname -- "$DOTFILES_CONFIG")"

    generate_once
    log "Daemon aktif. Menunggu event..."

    local -a watch=()
    [[ -d $apps_dir ]] && watch+=("$apps_dir")
    [[ -d $cf_dir ]] && watch+=("$cf_dir")
    if (( ${#watch[@]} == 0 )); then
        log "Tidak ada direktori untuk di-watch; keluar."
        return 1
    fi

    inotifywait -m -q -e close_write -e moved_to --format '%f' "${watch[@]}" 2>/dev/null |
    while IFS= read -r fname; do
        case "$fname" in
            "$(basename -- "$APPS_JSON")"|"$(basename -- "$DOTFILES_CONFIG")")
                sleep "$DEBOUNCE"
                generate_once >/dev/null
                ;;
        esac
    done
}

if [[ ${1:-} == "--once" ]]; then
    generate_once
else
    run_daemon
fi
