#!/usr/bin/env bash
# audio-devices.sh — stream audio sink/source list as JSON for eww.
# Usage: audio-devices.sh [sink|source]
# Emits one JSON line initially, then one line per relevant pactl event.

set -u

MODE="${1:-sink}"
case "$MODE" in
    sink|source) ;;
    *) MODE="sink" ;;
esac

emit() {
    local def
    def="$(pactl get-default-"$MODE" 2>/dev/null)"

    pactl -f json list "${MODE}s" 2>/dev/null |
        jq -c --arg def "$def" --arg mode "$MODE" '
            map({
                id: .name,
                index: .index,
                name: .description,
                name_short: (.description[0:25]),
                volume: (
                    [.volume[]? | .value_percent | rtrimstr("%") | tonumber]
                    | if length > 0 then ((add / length) | floor) else 0 end
                ),
                is_active: (.name == $def),
                type: $mode
            })' 2>/dev/null || printf '[]\n'
}

emit

pactl subscribe 2>/dev/null |
while IFS= read -r line; do
    case "$line" in
        *"on ${MODE} "*|*server*) emit ;;
    esac
done
