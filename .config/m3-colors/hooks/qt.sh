#!/bin/bash
# Keep qt5ct/qt6ct in sync with the palette m3wal just deployed.
#
# Two things are rewritten:
#   * color_scheme_path is stored as an absolute path — Qt settings do not
#     expand "~", and a missing palette silently makes Qt fall back to the
#     default (light) palette.
#   * icon_theme follows the generated mode (Tela-dark / Tela-light), the same
#     value kdeglobals gets from its template.

mode="${M3_MODE:-dark}"

for conf in "$HOME/.config/qt5ct/qt5ct.conf" "$HOME/.config/qt6ct/qt6ct.conf"; do
    [ -f "$conf" ] || continue
    dir="$(dirname "$conf")"
    palette="$dir/style-colors.conf"
    sed -i \
        -e "s|^color_scheme_path=.*|color_scheme_path=$palette|" \
        -e "s|^icon_theme=.*|icon_theme=Tela-$mode|" \
        "$conf"
done

# Dolphin and the other KDE applications ignore the qt6ct palette: they ask
# KColorScheme for the scheme named in their own config and fall back to
# Breeze Light when that key is missing. Dolphin rewrites ~/.config/dolphinrc
# on exit, so re-assert the name after every wallpaper change.
if command -v kwriteconfig6 >/dev/null 2>&1; then
    kwriteconfig6 --file dolphinrc --group UiSettings --key ColorScheme \
        Material3Custom 2>/dev/null || true
fi
