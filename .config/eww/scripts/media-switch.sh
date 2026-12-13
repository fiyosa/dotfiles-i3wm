#!/usr/bin/env bash
# media-switch.sh — pin the media widget to a specific MPRIS player.
# Usage: media-switch.sh <player_name>
MANUAL_FILE="${TMPDIR:-/tmp}/eww_active_player_manual"

if [[ -z ${1:-} ]]; then
    rm -f "$MANUAL_FILE"
    exit 0
fi

printf '%s' "$1" > "$MANUAL_FILE"
