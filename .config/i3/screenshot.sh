#!/usr/bin/env bash
# screenshot.sh — screenshot helper for i3 binds (maim-based).
# Usage: screenshot.sh [full|area|clipboard]
set -u

MODE="${1:-full}"
DIR="${XDG_PICTURES_DIR:-$HOME/Pictures}/Screenshots"
mkdir -p "$DIR"
STAMP="$(date +%Y%m%d_%H%M%S)"
OUT="$DIR/screenshot_$STAMP.png"
TMP="${TMPDIR:-/tmp}/screenshot_$STAMP.png"

case "$MODE" in
    area)
        maim -s "$OUT"
        ;;
    clipboard)
        maim -s "$TMP" && xclip -selection clipboard -t image/png -i "$TMP" && rm -f "$TMP"
        ;;
    *)
        maim "$OUT"
        ;;
esac
