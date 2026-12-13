#!/usr/bin/env bash
# get-dotfiles-config.sh — emit the workspace number list (1..MAX_WORKSPACES
# plus any extra workspaces that i3 currently reports above that limit).

CONFIG_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/i3/config-dotfiles"

MAX_WORKSPACES=5
if [[ -r $CONFIG_FILE ]]; then
    # shellcheck source=/dev/null
    . "$CONFIG_FILE"
fi
MAX_WORKSPACES="${MAX_WORKSPACES:-5}"

run() {
    local existing
    existing="$(i3-msg -t get_workspaces 2>/dev/null | jq -c '[.[].num]' 2>/dev/null)"
    [[ -z $existing ]] && existing='[]'
    jq -c --argjson max "$MAX_WORKSPACES" --argjson cur "$existing" \
        '([range(1; $max + 1)] + ([$cur[] | select(. > $max)] | sort))' \
        <<< 'null'
}

trap 'kill 0' EXIT

run

( i3-msg -t subscribe -m '["workspace"]' 2>/dev/null | while read -r _; do run; done ) &
( inotifywait -m -e moved_to -e close_write "$(dirname -- "$CONFIG_FILE")" 2>/dev/null |
  while read -r _dir _event file; do
      [[ $file == "$(basename -- "$CONFIG_FILE")" ]] && run
  done ) &

wait
