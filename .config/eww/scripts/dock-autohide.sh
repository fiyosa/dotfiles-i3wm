#!/usr/bin/env bash
# dock-autohide.sh — reveal the eww dock when the cursor touches the bottom
# edge, hide it when a real window is on the focused workspace.

set -u

CONFIG_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/i3/config-dotfiles"
THRESHOLD=5
HIDE_DELAY=1
POLL=0.2
STATE_FILE="${TMPDIR:-/tmp}/eww-dock-has-window"

log() { printf '[dock-autohide] %s\n' "$*" >&2; }

screen_height() {
    local h
    h="$(xdpyinfo 2>/dev/null | awk '/dimensions:/ {split($2,a,"x"); print a[2]; exit}')"
    printf '%s' "${h:-1080}"
}

cursor_y() {
    xdotool getmouselocation --shell 2>/dev/null | awk -F= '/^Y=/{print $2; exit}'
}

dock_enabled() {
    local line val=true
    if [[ -r $CONFIG_FILE ]]; then
        while IFS= read -r line; do
            line="${line%$'\r'}"
            [[ $line == DOCK_ENABLED=* ]] && val="${line#DOCK_ENABLED=}"
        done < "$CONFIG_FILE"
    fi
    [[ ${val,,} != "false" ]]
}

workspace_has_window() {
    local ws
    ws="$(i3-msg -t get_workspaces 2>/dev/null | jq -r '.[] | select(.focused) | .name' 2>/dev/null | head -n1)"
    [[ -z $ws ]] && { echo 0; return; }
    i3-msg -t get_tree 2>/dev/null | jq --arg ws "$ws" '
        ([recurse(.nodes[]?, .floating_nodes[]?) |
          select(.type == "workspace" and .name == $ws)] | .[0]) as $w
        | [$w | recurse(.nodes[]?, .floating_nodes[]?) |
           select(.window != null) |
           ((.window_properties.class? // "") | ascii_downcase) |
           select(contains("eww") | not)] | length
    ' 2>/dev/null || echo 0
}

eww_open()  { eww open dock-window  >/dev/null 2>&1 || true; }
eww_close() { eww close dock-window >/dev/null 2>&1 || true; }

# --- i3 event watcher: refresh the shared state file on layout changes ------
mkdir -p "$(dirname -- "$STATE_FILE")"
workspace_has_window > "$STATE_FILE" 2>/dev/null || echo 0 > "$STATE_FILE"

(
    i3-msg -t subscribe -m '["window","workspace"]' 2>/dev/null |
    while IFS= read -r _; do
        workspace_has_window > "$STATE_FILE"
    done
) &
WATCHER=$!
trap 'kill "$WATCHER" 2>/dev/null' EXIT INT TERM

SCREEN_H="$(screen_height)"
dock_visible=0
last_near=0

enabled="$(if dock_enabled; then echo 1; else echo 0; fi)"
has_window="$(cat "$STATE_FILE" 2>/dev/null || echo 0)"

if (( enabled && !has_window )); then
    eww_open; dock_visible=1
fi

log "Aktif (screen_height=$SCREEN_H)."

while true; do
    has_window="$(cat "$STATE_FILE" 2>/dev/null || echo 0)"
    [[ $has_window =~ ^[0-9]+$ ]] || has_window=0

    if dock_enabled; then enabled=1; else enabled=0; fi

    if (( !enabled )); then
        if (( dock_visible )); then eww_close; dock_visible=0; fi
        last_near=0
        sleep "$POLL"
        continue
    fi

    y="$(cursor_y)"
    near=0
    if [[ -n $y ]] && (( y >= SCREEN_H - THRESHOLD )); then near=1; fi

    if (( near )); then
        if (( !dock_visible )); then eww_open; dock_visible=1; fi
        last_near=1
    elif (( last_near )); then
        sleep "$HIDE_DELAY"
        y="$(cursor_y)"
        still=0
        if [[ -n $y ]] && (( y >= SCREEN_H - THRESHOLD )); then still=1; fi
        if (( !still && has_window )); then eww_close; dock_visible=0; fi
        last_near=0
    else
        if (( has_window && dock_visible )); then
            eww_close; dock_visible=0
        elif (( !has_window && !dock_visible )); then
            eww_open; dock_visible=1
        fi
    fi

    sleep "$POLL"
done
