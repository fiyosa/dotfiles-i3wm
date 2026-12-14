#!/usr/bin/env bash
# autotiling.sh — dwindle ("fibonacci"-like) split direction for i3.
#
# i3 always splits the container that currently has focus, so new windows keep
# piling up in the same narrow slot at the edge of the screen. This daemon
# listens to i3 window events and sets the split direction of the focused
# container according to its shape:
#
#   wider than tall  -> split h  (next window goes to the side)
#   taller than wide -> split v  (next window goes below/above)
#
# The result is the spiral/dwindle layout people usually call "fibonacci".
# No Python and no Rust: it only needs i3-msg and jq.
#
# Usage:
#   autotiling.sh           run in the background (started by i3/autostart.sh)
#   autotiling.sh --once    apply the split once and exit (for testing)
#   AUTOTILING_DEBUG=1 autotiling.sh   log every decision to stderr
set -u

command -v i3-msg >/dev/null 2>&1 || exit 0
command -v jq >/dev/null 2>&1 || exit 0

# Only flip the split when one side is at least 10% longer; nearly square
# containers would otherwise toggle back and forth on every focus change.
RATIO_NUM=10
RATIO_DEN=11

log() {
    [[ ${AUTOTILING_DEBUG:-0} == 1 ]] && printf '[autotiling] %s\n' "$*" >&2
    return 0
}

# Print "width height" for the focused tiling window, or nothing when the
# focus is somewhere this script must not touch (floating, fullscreen, dock,
# tabbed/stacked container, scratchpad, ...).
focused_rect() {
    i3-msg -t get_tree 2>/dev/null | jq -r '
        first(.. | objects | select(.focused == true)) as $f
        | select($f != null)
        | select($f.window != null)
        | select(($f.window_type // "normal") == "normal")
        | select(($f.floating // "auto_off") != "user_on"
                 and ($f.floating // "auto_off") != "auto_on")
        | select(($f.fullscreen_mode // 0) == 0)
        | first(.. | objects
            | select(any(.nodes[]?; .id == $f.id)
                     or any(.floating_nodes[]?; .id == $f.id))
            | .layout) as $parent
        | select($parent == "splith" or $parent == "splitv")
        | "\($f.rect.width) \($f.rect.height)"
    ' 2>/dev/null || true
}

apply_split() {
    local rect w h
    rect="$(focused_rect)"
    [[ -n $rect ]] || return 0
    read -r w h <<<"$rect"
    [[ $w =~ ^[0-9]+$ && $h =~ ^[0-9]+$ ]] || return 0
    (( w > 0 && h > 0 )) || return 0

    if (( w * RATIO_NUM > h * RATIO_DEN )); then
        log "focused ${w}x${h}: split h"
        i3-msg -q split h >/dev/null 2>&1 || true
    elif (( h * RATIO_NUM > w * RATIO_DEN )); then
        log "focused ${w}x${h}: split v"
        i3-msg -q split v >/dev/null 2>&1 || true
    else
        log "focused ${w}x${h}: near square, keeping the current split"
    fi
    return 0
}

if [[ ${1:-} == --once ]]; then
    apply_split
    exit 0
fi

log "listening for i3 window events"
i3-msg -t subscribe -m '[ "window" ]' 2>/dev/null |
while IFS= read -r event; do
    change="$(printf '%s' "$event" | jq -r '.change // empty' 2>/dev/null)" || continue
    case $change in
        new|focus|move) apply_split ;;
    esac
done
