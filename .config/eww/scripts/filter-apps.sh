#!/usr/bin/env bash
# filter-apps.sh — print the apps array for one menu category.
# Usage: filter-apps.sh [Category]
CATEGORY="${1:-Internet}"
MENU_JSON="${XDG_CACHE_HOME:-$HOME/.cache}/eww-menu.json"

[[ -r $MENU_JSON ]] || { printf '[]\n'; exit 0; }
jq -c --arg cat "$CATEGORY" \
    '[.categories[] | select(.category == $cat) | .apps] | if length > 0 then .[0] else [] end' \
    "$MENU_JSON" 2>/dev/null || printf '[]\n'
