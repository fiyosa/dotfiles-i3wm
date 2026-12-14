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

# 6. Status bar (polybar; colours come from ~/.config/polybar/colors.ini,
#    which m3wal regenerates from the wallpaper)
if command -v polybar >/dev/null 2>&1; then
    pgrep -x polybar >/dev/null && killall -USR1 polybar 2>/dev/null
    pgrep -x polybar >/dev/null || polybar main >/dev/null 2>&1 &
else
    echo "polybar is not installed, skipping the bar" >&2
fi

# 7. Automatic split direction (dwindle / "fibonacci" tiling). i3 always splits
#    the focused container, which piles new windows up in the same narrow slot;
#    this daemon splits along the longer side instead. Purely bash + i3-msg + jq.
#    Restart it deterministically: after "restart i3" the old daemon can still be
#    shutting down, and a plain pgrep guard would then skip starting the new one.
if command -v i3-msg >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
    pkill -f '\.config/Scripts/autotiling\.sh' 2>/dev/null
    sleep 0.2
    ~/.config/Scripts/autotiling.sh >/dev/null 2>&1 &
fi
