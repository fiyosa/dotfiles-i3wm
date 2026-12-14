#!/bin/bash
# Load warna dari script colors.sh
COLORS_SH="$HOME/.cache/m3-colors/colors.sh"
if [[ ! -r $COLORS_SH ]]; then
    # Belum pernah menjalankan m3wal (atau --skip-theme): jangan timpa dunstrc
    # dengan warna kosong.
    echo "generate-dunstrc.sh: $COLORS_SH not found, keeping the previous dunstrc" >&2
    exit 0
fi
# shellcheck source=/dev/null
source "$COLORS_SH"

# Pastikan direktori config ada
mkdir -p ~/.config/dunst

cat > ~/.config/dunst/dunstrc << EOF
[global]
    # --- DISPLAY & GEOMETRY ---
    monitor = 0
    follow = mouse
    # Format: (min_width, max_width), (min_height, max_height)
    width = (290, 310)
    height = (30, 60)
    
    origin = top-right
    offset = (15, 52)
    
    # Scale & Progress Bar
    notification_limit = 5
    progress_bar = true
    progress_bar_height = 4
    progress_bar_frame_width = 0
    progress_bar_min_width = 150
    progress_bar_max_width = 300

    # --- LOOK & FEEL (Material 3 Style) ---
    font = Noto Sans 10
    
    markup = full
    format = "<b>%s</b>\n<span font_desc='JetBrains Mono Nerd Font 9'>%b</span>"
    
    # Spacing
    padding = 10
    horizontal_padding = 10
    text_icon_padding = 10
    gap_size = 8
    
    # Borders & Radius
    frame_width = 2
    frame_color = "$outline"
    separator_color = "frame"
    corner_radius = 10

    # Icons
    icon_position = left
    min_icon_size = 48
    max_icon_size = 48
    enable_recursive_icon_lookup = true
    icon_theme = Tela

    # --- TEXT HANDLING ---
    ellipsize = end
    ignore_newline = no
    stack_duplicates = true
    show_indicators = yes

    # --- MOUSE INTERACTION ---
    mouse_left_click = close_current
    mouse_middle_click = do_action, close_current
    mouse_right_click = close_all

[urgency_low]
    # Surface Dim untuk low urgency
    background = "$surface"
    foreground = "$on_surface_variant"
    frame_color = "$outline_variant"
    timeout = 4

[urgency_normal]
    # Surface Container High (Warna standar M3 untuk dialog/popup)
    background = "$surface"
    foreground = "$on_surface"
    frame_color = "$primary_container"
    timeout = 8

[urgency_critical]
    # Error Container (Merah M3) untuk critical
    background = "$error_container"
    foreground = "$on_error_container"
    frame_color = "$error"
    timeout = 0
EOF

# Terapkan warna baru. "dunstctl reload" tidak mematikan daemon, jadi tidak
# balapan dengan m3wal-post.sh yang mungkin baru saja menyalakan dunst.
if command -v dunstctl >/dev/null 2>&1 && dunstctl reload >/dev/null 2>&1; then
    :
elif pgrep -x dunst >/dev/null; then
    killall dunst 2>/dev/null || true
    sleep 0.2
    setsid dunst >/dev/null 2>&1 &
fi

