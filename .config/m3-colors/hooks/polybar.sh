#!/usr/bin/env bash
# Reload polybar after m3wal generated a new palette (SIGUSR1 restarts it and
# re-reads ~/.config/polybar/colors.ini).
if pgrep -x polybar >/dev/null 2>&1; then
    polybar-msg cmd restart >/dev/null 2>&1 ||
        killall -USR1 polybar 2>/dev/null || true
fi
