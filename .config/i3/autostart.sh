#!/usr/bin/env bash
# Autostart script for i3 (Debian port).

set -u

# 0. Base X resources (font rendering); theme colors are merged by m3wal
if [[ -r $HOME/.Xresources ]] && command -v xrdb >/dev/null 2>&1; then
    xrdb -merge "$HOME/.Xresources"
fi

# 1. Keyboard layout (edit the list/option to match your keyboards)
if command -v setxkbmap >/dev/null 2>&1; then
    setxkbmap -layout "us" &
fi

# 2. Notification daemon
pgrep -x dunst >/dev/null || dunst &
sleep 0.3

# 3. Wallpaper (feh --bg-fill written by m3wal; fall back to the first file
#    so a fresh install without ~/.fehbg still gets a wallpaper)
if [[ -x ~/.fehbg ]]; then
    ~/.fehbg &
elif command -v feh >/dev/null 2>&1; then
    wallpaper="$(find "$HOME/Pictures/Wallpapers" -maxdepth 1 -type f \
        \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \) 2>/dev/null |
        sort | head -n 1)"
    if [[ -n $wallpaper ]]; then
        feh --bg-fill "$wallpaper" &
    fi
fi

# 4. Compositor
killall -q picom compton xcompmgr 2>/dev/null
while pgrep -x picom >/dev/null || pgrep -x compton >/dev/null || pgrep -x xcompmgr >/dev/null; do
    sleep 0.1
done
if command -v picom >/dev/null 2>&1; then
    picom &
elif command -v compton >/dev/null 2>&1; then
    compton &
fi

# 5. XSETTINGS daemon (reads the mode-specific config written by m3wal)
if [[ -r $HOME/.config/xsettingsd/xsettingsd.conf ]]; then
    pgrep -x xsettingsd >/dev/null ||
        xsettingsd -c "$HOME/.config/xsettingsd/xsettingsd.conf" &
else
    pgrep -x xsettingsd >/dev/null || xsettingsd &
fi

# 6. Widgets (eww)
if command -v eww >/dev/null 2>&1; then
    pkill -x eww 2>/dev/null
    eww daemon
    for _ in {1..50}; do
        eww ping >/dev/null 2>&1 && break
        sleep 0.1
    done
    eww open bar || true
else
    echo "eww is not installed, skipping the bar" >&2
fi

# 7. Monitor scripts
pkill -f 'fullscreen-monitor\.sh' 2>/dev/null
~/.config/eww/scripts/fullscreen-monitor.sh &

pkill -f 'dock-autohide\.sh' 2>/dev/null
~/.config/eww/scripts/dock-autohide.sh &
