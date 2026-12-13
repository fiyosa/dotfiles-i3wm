#!/usr/bin/env bash
# menu-gen.sh — event-driven start menu JSON generator.
# Usage: menu-gen.sh [--once]     (default: daemon)
# Writes ~/.cache/eww-menu.json and prints one JSON line for eww deflisten.

set -u

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
. "$SCRIPT_DIR/desktop-lib.sh"

CACHE_DIR="${EWW_CACHE_DIR:-$HOME/.cache}"
OUTPUT_FILE="$CACHE_DIR/eww-menu.json"
DEBOUNCE=2
FALLBACK_ICON="/usr/share/icons/Adwaita/scalable/mimetypes/application-x-executable.svg"

CATEGORY_ORDER=(Internet Multimedia Office Graphics Development Games System Settings Education Utilities Other)

log() { printf '[menu-gen] %s\n' "$*" >&2; }

menu_category_icon() {
    case "$1" in
        Internet)    echo applications-internet ;;
        Multimedia)  echo applications-multimedia ;;
        Office)      echo applications-office ;;
        Graphics)    echo applications-graphics ;;
        Development) echo applications-development ;;
        Games)       echo applications-games ;;
        System)      echo applications-system ;;
        Settings)    echo preferences-system ;;
        Education)   echo applications-science ;;
        Utilities)   echo applications-utilities ;;
        *)           echo application-x-executable ;;
    esac
}

resolve_icon_menu() { # icon category
    local icon="$1" cat="$2" out
    out="$(resolve_icon "$icon")" && { printf '%s' "$out"; return 0; }
    out="$(resolve_icon "$(menu_category_icon "$cat")")" && { printf '%s' "$out"; return 0; }
    printf '%s' "$FALLBACK_ICON"
}

desktop_id_for() { # file app_dir
    local f="${1%.desktop}" rel
    rel="${f#"$2"/}"
    printf '%s' "${rel//\//-}"
}

build_menu() {
    local theme app_dir f cat icon id desc key
    theme="$(dotfiles_get ICON_THEME hicolor)"
    build_icon_index "$theme"
    log "Icon theme: $theme"

    declare -A seen=()
    declare -A bucket=()
    local c
    for c in "${CATEGORY_ORDER[@]}"; do bucket[$c]='[]'; done

    while IFS= read -r app_dir; do
        [[ -d $app_dir ]] || continue
        for f in "$app_dir"/*.desktop; do
            [[ -f $f ]] || continue
            desktop_parse "$f"
            desktop_is_application || continue
            [[ -n $DE_NAME ]] || continue
            key="$DE_NAME|$DE_EXEC"
            [[ -n ${seen[$key]+x} ]] && continue
            seen[$key]=1

            cat="$(classify_category "$DE_CATS")"
            icon="$(resolve_icon_menu "$DE_ICON" "$cat")"
            id="$(desktop_id_for "$f" "$app_dir")"
            desc="$(desktop_comment "$f")"

            bucket[$cat]="$(jq -c \
                --arg id "$id" --arg name "$DE_NAME" --arg exec "$DE_EXEC" \
                --arg icon "$icon" --arg desc "$desc" \
                '. + [{id:$id,name:$name,exec:$exec,icon:$icon,desc:$desc}]' \
                <<< "${bucket[$cat]}")"
        done
    done < <(app_dirs)

    local cats='[]' apps total
    for c in "${CATEGORY_ORDER[@]}"; do
        apps="$(jq -c 'sort_by(.name | ascii_downcase)' <<< "${bucket[$c]}")"
        total="$(jq 'length' <<< "$apps")"
        (( total == 0 )) && continue
        cats="$(jq -c --arg category "$c" --arg icon "$(menu_category_icon "$c")" \
                     --argjson apps "$apps" \
                     '. + [{category:$category,icon:$icon,apps:$apps}]' <<< "$cats")"
    done
    jq -c '{categories: .}' <<< "$cats"
}

desktop_comment() { # desktop-file
    local line in_sec=0
    while IFS= read -r line || [[ -n $line ]]; do
        line="${line%$'\r'}"
        if [[ $line == \[*\] ]]; then
            [[ $line == "[Desktop Entry]" ]] && in_sec=1 || in_sec=0
            continue
        fi
        (( in_sec )) || continue
        if [[ $line == Comment=* ]]; then
            line="${line#Comment=}"
            printf '%s' "${line#"${line%%[![:space:]]*}"}"
            return 0
        fi
    done < "$1"
    printf ''
}

write_output() {
    local menu="$1" tmp
    mkdir -p "$CACHE_DIR"
    tmp="$OUTPUT_FILE.tmp"
    if printf '%s\n' "$menu" | jq . > "$tmp" 2>/dev/null; then
        mv -f "$tmp" "$OUTPUT_FILE"
    else
        rm -f "$tmp"
    fi
    log "Regenerated -> $OUTPUT_FILE"
    printf '%s\n' "$menu"
}

generate_once() { write_output "$(build_menu)"; }

run_daemon() {
    local -a watch=()
    local d
    while IFS= read -r d; do
        [[ -d $d ]] && watch+=("$d")
    done < <(app_dirs)
    local cf_dir
    cf_dir="$(dirname -- "$DOTFILES_CONFIG")"
    [[ -d $cf_dir ]] && watch+=("$cf_dir")

    if (( ${#watch[@]} == 0 )); then
        log "Tidak ada direktori app ditemukan; keluar."
        return 1
    fi

    generate_once
    log "Daemon aktif. Menunggu event..."

    inotifywait -m -q -e close_write -e moved_to -e create -e delete \
        --format '%f' "${watch[@]}" 2>/dev/null |
    while IFS= read -r fname; do
        case "$fname" in
            *.desktop|"$(basename -- "$DOTFILES_CONFIG")")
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
