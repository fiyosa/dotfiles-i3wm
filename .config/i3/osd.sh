#!/usr/bin/env bash
# osd.sh — small on-screen display for volume and brightness.
#
# Usage: osd.sh volume | osd.sh brightness
#
# Sends a dunst notification with a progress bar (dunst -h int:value), tagged so
# repeated key presses replace the previous bubble instead of stacking up.
set -u

notify() { # tag summary body value
    local tag="$1" summary="$2" body="$3" value="$4"
    command -v notify-send >/dev/null 2>&1 || return 0
    notify-send -a osd \
        -h "string:x-dunst-stack-tag:$tag" \
        -h "int:value:$value" \
        "$summary" "$body" 2>/dev/null || true
}

case "${1:-}" in
    volume)
        human="$(pamixer --get-volume-human 2>/dev/null || echo 'n/a')"
        if [[ $human == "muted" ]]; then
            notify volume "Volume" "muted" 0
        else
            notify volume "Volume" "$human" "${human%%%*}"
        fi
        ;;
    brightness)
        cur=0
        max=0
        if command -v brightnessctl >/dev/null 2>&1; then
            # brightnessctl -m: device,class,current,percent,max
            IFS=, read -r _ _ cur _ max < <(brightnessctl -m 2>/dev/null || true)
        fi
        if [[ ${max:-0} -gt 0 ]]; then
            pct=$((cur * 100 / max))
            notify brightness "Brightness" "$pct%" "$pct"
        else
            notify brightness "Brightness" "n/a" 0
        fi
        ;;
    *)
        printf 'usage: %s volume|brightness\n' "${0##*/}" >&2
        exit 1
        ;;
esac
