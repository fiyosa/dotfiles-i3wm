#!/usr/bin/env bash
# media-monitor.sh — stream MPRIS media state as JSON for eww (media-monitor.py port).
# Polls playerctl once per second and emits when the track/state changes.

set -u

CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/eww"
DEFAULT_COVER="$CONFIG_DIR/assets/default-cover.jpg"
MANUAL_FILE="${TMPDIR:-/tmp}/eww_active_player_manual"
ACTIVE_FILE="${TMPDIR:-/tmp}/eww_active_player"
TS_FILE="${TMPDIR:-/tmp}/eww_position_ts"
BASE_FILE="${TMPDIR:-/tmp}/eww_position_base"

POLL=1
REANCHOR=10

log() { printf '[media-monitor] %s\n' "$*" >&2; }

now_us() { date +%s%6N; }

emit_no_media() {
    jq -cn '{title:"No Media", artist:"Offline", status:"Stopped", player:"",
             cover:"", position:0, length:0, players:[]}'
}

resolve_cover() { # art_url file_url
    local art="$1" file="$2" p dir
    if [[ -n $art && $art == file://* ]]; then
        p="${art#file://}"
        p="${p//%20/ }"
        [[ -f $p ]] && { printf '%s' "$p"; return; }
    fi
    if [[ -n $file && $file == file://* ]]; then
        p="${file#file://}"
        p="${p//%20/ }"
        dir="$(dirname -- "$p")"
        for p in "$dir/cover.jpg" "$dir/folder.jpg"; do
            [[ -f $p ]] && { printf '%s' "$p"; return; }
        done
        for p in "$dir"/*.png; do
            [[ -f $p ]] && { printf '%s' "$p"; return; }
        done
    fi
    printf '%s' "$DEFAULT_COVER"
}

PREV_SIG=""
LAST_EMIT=0

log "start"

while true; do
    mapfile -t plist < <(playerctl -l 2>/dev/null)

    if (( ${#plist[@]} == 0 )); then
        if [[ $PREV_SIG != "NONE" ]]; then
            emit_no_media
            PREV_SIG="NONE"
        fi
        rm -f "$ACTIVE_FILE" "$TS_FILE" "$BASE_FILE" 2>/dev/null || true
        sleep "$POLL"
        continue
    fi

    manual=""
    [[ -r $MANUAL_FILE ]] && manual="$(cat "$MANUAL_FILE" 2>/dev/null)"

    declare -A P_STATUS=() P_TITLE=() P_ARTIST=() P_ART=() P_URL=() P_LEN=() P_POS=()
    local_first=""
    playing_first=""

    for p in "${plist[@]}"; do
        [[ -z $local_first ]] && local_first="$p"
        line="$(playerctl -p "$p" metadata --format \
            '{{status}}	{{title}}	{{artist}}	{{mpris:artUrl}}	{{xesam:url}}	{{mpris:length}}	{{position}}' 2>/dev/null)"
        IFS=$'\t' read -r st ti ar au xu ln po <<< "$line"
        P_STATUS[$p]="${st:-Stopped}"
        P_TITLE[$p]="${ti:-No Title}"
        P_ARTIST[$p]="${ar:-Unknown}"
        P_ART[$p]="${au:-}"
        P_URL[$p]="${xu:-}"
        [[ $ln =~ ^[0-9]+$ ]] || ln=0
        [[ $po =~ ^[0-9]+$ ]] || po=0
        P_LEN[$p]="$ln"
        P_POS[$p]="$po"
        if [[ ${P_STATUS[$p]} == "Playing" && -z $playing_first ]]; then
            playing_first="$p"
        fi
    done

    active=""
    if [[ -n $manual && -n ${P_STATUS[$manual]+x} ]]; then
        active="$manual"
    elif [[ -n $playing_first ]]; then
        active="$playing_first"
    else
        active="$local_first"
    fi

    cover="$(resolve_cover "${P_ART[$active]}" "${P_URL[$active]}")"
    pos_us="${P_POS[$active]}"
    ts_us="$(now_us)"

    players_json='[]'
    for p in "${plist[@]}"; do
        players_json="$(jq -c --arg p "$p" --arg s "${P_STATUS[$p]}" \
            '. + [{player:$p,status:$s}]' <<< "$players_json")"
    done

    data="$(jq -cn \
        --arg player "$active" \
        --arg status "${P_STATUS[$active]}" \
        --arg title "${P_TITLE[$active]}" \
        --arg artist "${P_ARTIST[$active]}" \
        --arg cover "$cover" \
        --argjson position "$pos_us" \
        --argjson length "${P_LEN[$active]}" \
        --argjson position_ts "$ts_us" \
        --argjson players "$players_json" \
        '{player:$player, status:$status, title:$title, artist:$artist,
          cover:$cover, position:$position, length:$length,
          position_ts:$position_ts, players:$players}')"

    sig="$(jq -c 'del(.position, .position_ts)' <<< "$data")"
    now_s="$(date +%s)"
    if [[ $sig != "$PREV_SIG" ]] || (( now_s - LAST_EMIT >= REANCHOR )); then
        printf '%s\n' "$data"
        PREV_SIG="$sig"
        LAST_EMIT="$now_s"
    fi

    # Keep the interpolation anchors fresh for media_position in eww.
    printf '%s' "$pos_us" > "$BASE_FILE" 2>/dev/null || true
    printf '%s' "$ts_us" > "$TS_FILE" 2>/dev/null || true
    printf '%s' "$active" > "$ACTIVE_FILE" 2>/dev/null || true

    unset P_STATUS P_TITLE P_ARTIST P_ART P_URL P_LEN P_POS
    sleep "$POLL"
done
