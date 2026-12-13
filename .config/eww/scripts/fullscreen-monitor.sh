#!/usr/bin/env bash
# fullscreen-monitor.sh — hide the eww bar while any window is fullscreen.
# Event-driven via i3 window events. No polling.

set -u

log() { printf '[fullscreen-monitor] %s\n' "$*" >&2; }

count_fullscreen() {
    i3-msg -t get_tree 2>/dev/null |
        jq '[recurse(.nodes[]?, .floating_nodes[]?) |
             select(.window != null and .fullscreen_mode == 1)] | length' 2>/dev/null ||
        echo 0
}

apply_state() { # current prev
    local current="$1" prev="$2"
    [[ $current == "$prev" ]] && return
    if [[ $current -gt 0 ]]; then
        log "Fullscreen terdeteksi -> tutup bar"
        eww close bar >/dev/null 2>&1 || true
    else
        log "Kembali normal -> buka bar"
        eww open bar >/dev/null 2>&1 || true
    fi
}

PREV="$(count_fullscreen)"

log "Aktif, menunggu window events..."
i3-msg -t subscribe -m '["window"]' 2>/dev/null |
while IFS= read -r line; do
    change="$(jq -r '.change // empty' <<< "$line" 2>/dev/null)"
    case "$change" in
        fullscreen_mode|focus|close|new)
            cur="$(count_fullscreen)"
            apply_state "$cur" "$PREV"
            PREV="$cur"
            ;;
    esac
done
