#!/usr/bin/env bash
# system-monitor.sh — stream system status JSON for eww (system-monitor.py port).
# Emits one JSON line whenever the aggregated state changes.

set -u

POLL=2
BT_EVERY=5          # refresh bluetooth every N ticks

WIFI_ICONS=("󰤯 " "󰤟 " "󰤢 " "󰤥 " "󰤨 ")
BAT_CHARGING=("󰢟" "󰢜" "󰂆" "󰂇" "󰂈" "󰢝" "󰂉" "󰢞" "󰂊" "󰂅")
BAT_DISCHARGING=("󰂎" "󰁺" "󰁻" "󰁼" "󰁽" "󰁾" "󰁿" "󰂀" "󰂁" "󰂂")

log() { printf '[system-monitor] %s\n' "$*" >&2; }

wifi_iface() {
    local d
    for d in /sys/class/net/*/wireless; do
        [[ -d $d ]] && { basename -- "$(dirname -- "$d")"; return 0; }
    done
    return 1
}

i_wifi_icon() { # signal
    local s="$1"
    if   (( s <= 20 )); then printf '%s' "${WIFI_ICONS[0]}"
    elif (( s <= 40 )); then printf '%s' "${WIFI_ICONS[1]}"
    elif (( s <= 60 )); then printf '%s' "${WIFI_ICONS[2]}"
    elif (( s <= 80 )); then printf '%s' "${WIFI_ICONS[3]}"
    else                     printf '%s' "${WIFI_ICONS[4]}"
    fi
}

bat_icon() { # pct charging
    local idx=$(( $1 / 10 ))
    (( idx > 9 )) && idx=9
    if [[ $2 == true ]]; then printf '%s' "${BAT_CHARGING[$idx]}"; else printf '%s' "${BAT_DISCHARGING[$idx]}"; fi
}

bright_icon() {
    local p="$1"
    if   (( p <= 25 )); then printf '󰃞'
    elif (( p <= 50 )); then printf '󰃝'
    elif (( p <= 75 )); then printf '󰃟'
    else                     printf '󰃠'
    fi
}

vol_icon() { # pct muted
    if [[ $2 == true ]]; then printf '󰖁'; return; fi
    if   (( $1 <= 30 )); then printf '\uf026'
    elif (( $1 <= 70 )); then printf '\uf027'
    else                      printf '\uf028 '
    fi
}

fmt_speed() {
    awk -v b="$1" 'BEGIN {
        if (b < 1024) printf "%dB/s", b;
        else if (b < 1048576) printf "%.1fK/s", b/1024;
        else printf "%.1fM/s", b/1048576;
    }'
}

# --- wifi ------------------------------------------------------------------
WIFI_IFACE="$(wifi_iface || true)"
LAST_RX=0
LAST_TX=0
LAST_TS=0
RX_RATE=0
TX_RATE=0

read_net() {
    local rx tx
    [[ -z $WIFI_IFACE ]] && { printf '0 0\n'; return; }
    rx="$(cat "/sys/class/net/$WIFI_IFACE/statistics/rx_bytes" 2>/dev/null || echo 0)"
    tx="$(cat "/sys/class/net/$WIFI_IFACE/statistics/tx_bytes" 2>/dev/null || echo 0)"
    printf '%s %s\n' "${rx:-0}" "${tx:-0}"
}

read_wifi() {
    local line rest
    WIFI_POWERED=false
    WIFI_CONNECTED=false
    WIFI_SSID=""
    WIFI_SIGNAL=0
    WIFI_SECURITY=""

    command -v nmcli >/dev/null 2>&1 || return 0
    [[ "$(nmcli radio wifi 2>/dev/null)" == "enabled" ]] && WIFI_POWERED=true

    line="$(nmcli -t -g IN-USE,SSID,SIGNAL,SECURITY device wifi list --rescan no 2>/dev/null |
            grep -m1 '^\*:')"
    [[ -z $line ]] && return 0

    rest="${line#\*:}"
    WIFI_SECURITY="${rest##*:}"
    rest="${rest%:*}"
    WIFI_SIGNAL="${rest##*:}"
    WIFI_SSID="${rest%:*}"
    WIFI_SSID="${WIFI_SSID//\\:/:}"
    WIFI_SSID="${WIFI_SSID//\\\\/\\}"

    [[ $WIFI_SIGNAL =~ ^[0-9]+$ ]] || WIFI_SIGNAL=0
    [[ -n $WIFI_SSID ]] && WIFI_CONNECTED=true

    case "$WIFI_SECURITY" in
        *WPA3*) WIFI_SECURITY="WPA3" ;;
        *WPA2*) WIFI_SECURITY="WPA2" ;;
        *WPA*)  WIFI_SECURITY="WPA" ;;
        *WEP*)  WIFI_SECURITY="WEP" ;;
        *)      WIFI_SECURITY="Open" ;;
    esac
}

update_speed() {
    local now rx tx elapsed
    now="$(date +%s%N 2>/dev/null || echo 0)"
    read -r rx tx < <(read_net)
    if (( LAST_TS > 0 && now > LAST_TS )); then
        elapsed=$(( (now - LAST_TS) / 1000000 ))   # ms
        if (( elapsed > 0 )); then
            RX_RATE=$(( (rx - LAST_RX) * 1000 / elapsed ))
            TX_RATE=$(( (tx - LAST_TX) * 1000 / elapsed ))
            (( RX_RATE < 0 )) && RX_RATE=0
            (( TX_RATE < 0 )) && TX_RATE=0
        fi
    fi
    LAST_RX=$rx; LAST_TX=$tx; LAST_TS=$now
}

# --- battery ---------------------------------------------------------------
read_battery() {
    local bat cap status model
    BAT_CAPACITY=0
    BAT_CHARGING=false
    BAT_MODEL="Unknown"

    for bat in /sys/class/power_supply/BAT*; do
        [[ -r $bat/capacity ]] || continue
        cap="$(cat "$bat/capacity" 2>/dev/null || echo 0)"
        status="$(cat "$bat/status" 2>/dev/null || echo Unknown)"
        model="$(cat "$bat/model_name" 2>/dev/null || true)"
        [[ -z $model ]] && model="$(cat "$bat/manufacturer" 2>/dev/null || true)"
        BAT_CAPACITY="${cap:-0}"
        [[ $BAT_CAPACITY =~ ^[0-9]+$ ]] || BAT_CAPACITY=0
        [[ $status == "Charging" || $status == "Full" ]] && BAT_CHARGING=true
        BAT_MODEL="${model:-Unknown}"
        return 0
    done
}

# --- brightness ------------------------------------------------------------
read_brightness() {
    local b cur max
    BRIGHT_PCT=0
    for b in /sys/class/backlight/*; do
        [[ -r $b/brightness && -r $b/max_brightness ]] || continue
        cur="$(cat "$b/brightness" 2>/dev/null || echo 0)"
        max="$(cat "$b/max_brightness" 2>/dev/null || echo 0)"
        if [[ $cur =~ ^[0-9]+$ && $max =~ ^[0-9]+$ ]] && (( max > 0 )); then
            BRIGHT_PCT=$(( cur * 100 / max ))
        else
            BRIGHT_PCT=0
        fi
        return 0
    done
}

# --- volume ----------------------------------------------------------------
read_volume() {
    local line
    VOL_PCT=0
    VOL_MUTED=false
    command -v pactl >/dev/null 2>&1 && {
        line="$(pactl get-sink-volume @DEFAULT_SINK@ 2>/dev/null | grep -oE '[0-9]+%' | head -n1)"
        [[ -n $line ]] && VOL_PCT="${line%\%}"
        [[ "$(pactl get-sink-mute @DEFAULT_SINK@ 2>/dev/null)" == *yes* ]] && VOL_MUTED=true
    }
    [[ $VOL_PCT =~ ^[0-9]+$ ]] || VOL_PCT=0
}

# --- bluetooth -------------------------------------------------------------
read_bluetooth() {
    local out
    BT_POWERED=false
    BT_DEVICES_JSON='[]'
    command -v bluetoothctl >/dev/null 2>&1 || return 0
    out="$(bluetoothctl show 2>/dev/null)"
    [[ $out == *"Powered: yes"* ]] && BT_POWERED=true
    BT_DEVICES_JSON="$(bluetoothctl devices Connected 2>/dev/null |
        awk 'BEGIN{first=1; printf "["}
             /^Device / {name=$0; sub(/^Device [0-9A-Fa-f:]+ /,"",name);
                         if (!first) printf ",";
                         gsub(/\\/,"\\\\",name); gsub(/"/,"\\\"",name);
                         printf "{\"name\":\"%s\"}", name; first=0}
             END{printf "]"}' )"
    [[ -z $BT_DEVICES_JSON ]] && BT_DEVICES_JSON='[]'
}

emit() {
    local wifi_icon wifi_desc bat_i bright_i vol_i
    if [[ $WIFI_CONNECTED == true ]]; then
        wifi_icon="$(i_wifi_icon "$WIFI_SIGNAL")"
        wifi_desc="↓$(fmt_speed "$RX_RATE") ↑$(fmt_speed "$TX_RATE")"
    else
        wifi_icon="󰤮 "
        wifi_desc="Disconnected"
    fi
    bat_i="$(bat_icon "$BAT_CAPACITY" "$BAT_CHARGING")"
    bright_i="$(bright_icon "$BRIGHT_PCT")"
    vol_i="$(vol_icon "$VOL_PCT" "$VOL_MUTED")"

    jq -cn \
        --arg wifi_icon "$wifi_icon" \
        --arg wifi_desc "$wifi_desc" \
        --argjson wifi_connected "$WIFI_CONNECTED" \
        --arg wifi_ssid "$WIFI_SSID" \
        --argjson wifi_signal "$WIFI_SIGNAL" \
        --arg wifi_security "$WIFI_SECURITY" \
        --argjson wifi_powered "$WIFI_POWERED" \
        --arg bat_model "$BAT_MODEL" \
        --arg bat_icon "$bat_i" \
        --arg bat_desc "${BAT_CAPACITY}%" \
        --argjson bat_capacity "$BAT_CAPACITY" \
        --argjson bat_charging "$BAT_CHARGING" \
        --arg bright_icon "$bright_i" \
        --arg bright_desc "${BRIGHT_PCT}%" \
        --argjson bright_pct "$BRIGHT_PCT" \
        --arg vol_icon "$vol_i" \
        --arg vol_desc "${VOL_PCT}%" \
        --argjson vol_pct "$VOL_PCT" \
        --argjson vol_muted "$VOL_MUTED" \
        --argjson bt_devices "$BT_DEVICES_JSON" \
        --argjson bt_powered "$BT_POWERED" \
        '{wifi_icon:$wifi_icon, wifi_desc:$wifi_desc, wifi_connected:$wifi_connected,
          wifi_ssid:$wifi_ssid, wifi_signal:$wifi_signal, wifi_security:$wifi_security,
          wifi_powered:$wifi_powered, bat_model:$bat_model, bat_icon:$bat_icon,
          bat_desc:$bat_desc, bat_capacity:$bat_capacity, bat_charging:$bat_charging,
          bright_icon:$bright_icon, bright_desc:$bright_desc, bright_pct:$bright_pct,
          vol_icon:$vol_icon, vol_desc:$vol_desc, vol_pct:$vol_pct, vol_muted:$vol_muted,
          bt_devices:$bt_devices, bt_connected:(($bt_devices | length) > 0),
          bt_powered:$bt_powered}'
}

log "start (iface=${WIFI_IFACE:-none})"
PREV=""
tick=0
while true; do
    read_wifi
    update_speed
    read_battery
    read_brightness
    read_volume
    if (( tick % BT_EVERY == 0 )); then read_bluetooth; fi
    tick=$(( tick + 1 ))

    cur="$(emit)"
    if [[ $cur != "$PREV" ]]; then
        printf '%s\n' "$cur"
        PREV="$cur"
    fi
    sleep "$POLL"
done
