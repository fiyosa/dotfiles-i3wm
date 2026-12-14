#!/bin/bash
# Runs after m3wal renders a new palette.
# Keep every step optional so a missing tool never breaks theming.

# Restart xsettingsd so GTK/xsettings pick up the new theme
pkill -x xsettingsd 2>/dev/null || true
sleep 0.8

CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/m3-colors"

# Rofi background image (generated from the current wallpaper)
if command -v magick >/dev/null 2>&1; then
    magick "$CONFIG_DIR/current_wallpaper" -resize 800x -quality 100 \
        "$CONFIG_DIR/current-rofi.jpg" 2>/dev/null &
elif command -v convert >/dev/null 2>&1; then
    convert "$CONFIG_DIR/current_wallpaper" -resize 800x -quality 100 \
        "$CONFIG_DIR/current-rofi.jpg" 2>/dev/null &
fi

# Dunst colors
if [[ -x "$HOME/.config/dunst/generate-dunstrc.sh" || -r "$HOME/.config/dunst/generate-dunstrc.sh" ]]; then
    bash "$HOME/.config/dunst/generate-dunstrc.sh" &
fi

# Wait briefly so the color files are written before restarting daemons
sleep 0.3

pgrep -x xsettingsd >/dev/null ||
    xsettingsd -c "$HOME/.config/xsettingsd/xsettingsd.conf" >/dev/null 2>&1 &
pgrep -x dunst >/dev/null || dunst >/dev/null 2>&1 &

# The bar itself is reloaded by the polybar.sh hook (see Hook.Scripts in
# m3-colors.conf) right after the new colors.ini has been deployed.

# Optional Neovim theme compile
if command -v nvim >/dev/null 2>&1; then
    nvim --headless -c "lua require('base46').compile()" -c "qa" >/dev/null 2>&1 || true
fi

# Dolphin reads colors at startup: restart it so new colors apply
if pgrep -x dolphin >/dev/null; then
    pkill -x dolphin 2>/dev/null || true
    command -v notify-send >/dev/null 2>&1 &&
        notify-send "[kde] Dolphin restarted — new colors applied" 2>/dev/null || true
fi

# Reload i3 (border colors, etc.)
command -v i3-msg >/dev/null 2>&1 && i3-msg reload >/dev/null 2>&1 || true

exit 0
