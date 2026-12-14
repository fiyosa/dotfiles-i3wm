#!/usr/bin/env bash
# Minimal XDG autostart runner — a bash replacement for `dex`.
#
# Reads $XDG_CONFIG_HOME/autostart/*.desktop plus the same directories from
# $XDG_CONFIG_DIRS and launches the entries that belong to the current desktop.
# Supported keys: Type, Hidden, TryExec, OnlyShowIn, NotShowIn, Exec and
# X-GNOME-Autostart-Delay (seconds, applied without blocking the other entries).
# Files are de-duplicated by basename (the first directory wins), which is the
# overrides behaviour the XDG spec asks for.

set -u

: "${XDG_CONFIG_HOME:=$HOME/.config}"
: "${XDG_CONFIG_DIRS:=/etc/xdg}"
: "${XDG_CURRENT_DESKTOP:=i3}"

CURRENT_DESKTOPS=()
IFS=':;' read -ra CURRENT_DESKTOPS <<< "$XDG_CURRENT_DESKTOP"

# desktop_in_list "A;B;" — does the list contain one of the current desktops?
desktop_in_list() {
    local entry
    local -a entries=()
    IFS=';' read -ra entries <<< "$1"
    for entry in "${entries[@]}"; do
        entry="${entry//[[:space:]]/}"
        [[ -n $entry ]] || continue
        local current
        for current in "${CURRENT_DESKTOPS[@]}"; do
            [[ ${entry,,} == "${current,,}" ]] && return 0
        done
    done
    return 1
}

# Strip the Exec field codes (%f, %U, %i, ...) and unescape %%.
sanitize_exec() {
    local cmd="$1"
    cmd="${cmd//%%/$'\x01'}"
    cmd="${cmd//%[fFuUdDnNickvm]/}"
    printf '%s' "${cmd//$'\x01'/%}"
}

launch_desktop_file() {
    local file="$1" line key value section="" exec_line="" try_exec=""
    local hidden="" only_show="" not_show="" type="Application" delay=""

    while IFS= read -r line || [[ -n $line ]]; do
        line="${line%$'\r'}"
        [[ $line =~ ^[[:space:]]*(#.*)?$ ]] && continue
        if [[ $line =~ ^[[:space:]]*\[(.+)\][[:space:]]*$ ]]; then
            section="${BASH_REMATCH[1]}"
            continue
        fi
        [[ $section == "Desktop Entry" ]] || continue
        [[ $line == *=* ]] || continue
        key="${line%%=*}"
        value="${line#*=}"
        key="${key//[[:space:]]/}"
        case "$key" in
            Type) type="$value" ;;
            Hidden) hidden="$value" ;;
            TryExec) try_exec="$value" ;;
            OnlyShowIn) only_show="$value" ;;
            NotShowIn) not_show="$value" ;;
            X-GNOME-Autostart-Delay) delay="$value" ;;
            Exec) exec_line="$value" ;;
        esac
    done < "$file"

    [[ ${hidden,,} == "true" ]] && return 0
    [[ ${type,,} == "application" ]] || return 0
    [[ -n $exec_line ]] || return 0

    if [[ -n $only_show ]] && ! desktop_in_list "$only_show"; then
        return 0
    fi
    if [[ -n $not_show ]] && desktop_in_list "$not_show"; then
        return 0
    fi

    if [[ -n $try_exec ]]; then
        local exe="${try_exec%% *}"
        if [[ $exe == /* ]]; then
            [[ -x $exe ]] || return 0
        else
            command -v "$exe" >/dev/null 2>&1 || return 0
        fi
    fi

    local cmd
    cmd="$(sanitize_exec "$exec_line")"
    [[ -n $cmd ]] || return 0

    # X-GNOME-Autostart-Delay: sleep in the background so one slow entry does
    # not hold up the rest.
    if [[ $delay =~ ^[0-9]+$ ]] && (( delay > 0 )); then
        if command -v setsid >/dev/null 2>&1; then
            setsid sh -c "sleep $delay; $cmd" >/dev/null 2>&1 &
        else
            sh -c "sleep $delay; $cmd" >/dev/null 2>&1 &
        fi
        return 0
    fi

    if command -v setsid >/dev/null 2>&1; then
        setsid sh -c "$cmd" >/dev/null 2>&1 &
    else
        sh -c "$cmd" >/dev/null 2>&1 &
    fi
}

main() {
    local dir file name
    local -A seen=()
    local -a dirs=("$XDG_CONFIG_HOME/autostart")

    local IFS=':'
    local d
    for d in $XDG_CONFIG_DIRS; do
        [[ -n $d ]] && dirs+=("$d/autostart")
    done

    for dir in "${dirs[@]}"; do
        [[ -d $dir ]] || continue
        for file in "$dir"/*.desktop; do
            [[ -f $file ]] || continue
            name="$(basename "$file")"
            [[ -n ${seen[$name]:-} ]] && continue
            seen["$name"]=1
            launch_desktop_file "$file"
        done
    done
}

main "$@"
