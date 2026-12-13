#!/usr/bin/env bash
# ws_cycle.sh — switch to the next/previous workspace within MAX_WORKSPACES.
# Usage: ws_cycle.sh [next|prev]
set -u

CONFIG_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/i3/config-dotfiles"

MAX_WORKSPACES=5
if [[ -r $CONFIG_FILE ]]; then
    while IFS= read -r line; do
        line="${line%$'\r'}"
        [[ $line == MAX_WORKSPACES=* ]] && MAX_WORKSPACES="${line#MAX_WORKSPACES=}"
    done < "$CONFIG_FILE"
fi
[[ $MAX_WORKSPACES =~ ^[0-9]+$ ]] || MAX_WORKSPACES=5

current="$(i3-msg -t get_workspaces 2>/dev/null | jq -r '.[] | select(.focused) | .num' 2>/dev/null | head -n1)"
[[ $current =~ ^-?[0-9]+$ ]] || current=1

direction="${1:-next}"
if [[ $direction == "prev" ]]; then
    if (( current > MAX_WORKSPACES || current <= 1 )); then
        next_ws=$MAX_WORKSPACES
    else
        next_ws=$(( current - 1 ))
    fi
else
    if (( current >= MAX_WORKSPACES )); then
        next_ws=1
    else
        next_ws=$(( current + 1 ))
    fi
fi

i3-msg "workspace number $next_ws" >/dev/null
