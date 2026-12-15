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
