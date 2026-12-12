#!/usr/bin/env bash
# Copy configuration from this machine into the repo (config/ and bin/ folders).
# Run it before git commit. install.sh later replaces the real folders with links to the repo.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Folder names under ~/.config to copy. Edit as needed.
CONFIG_NAMES=(i3 i3status rofi dunst picom alacritty eww polybar qt5ct qt6ct)

# Script names under ~/.local/bin to copy.
BIN_NAMES=()

EXCLUDES=(--exclude='*.log' --exclude='cache/' --exclude='.git/' --exclude='*.tmp')

log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }

mkdir -p "$REPO_DIR/config" "$REPO_DIR/bin"

for name in "${CONFIG_NAMES[@]}"
do
  src="$HOME/.config/$name"
  dst="$REPO_DIR/config/$name"
  [ -e "$src" ] || continue
  if [ -L "$src" ] && [ "$(readlink -f "$src")" = "$(readlink -f "$dst")" ]
  then
    log "$name is already a link to the repo, skipping"
    continue
  fi
  if [ -d "$src" ]
  then
    mkdir -p "$dst"
    if command -v rsync >/dev/null 2>&1
    then
      rsync -a "${EXCLUDES[@]}" "$src"/ "$dst"/
    else
      warn "rsync is not installed, using cp (log and cache files are not excluded)"
      cp -a "$src"/. "$dst"/
    fi
  else
    cp -a "$src" "$dst"
  fi
  log "Copied: $name"
done

for name in "${BIN_NAMES[@]}"
do
  src="$HOME/.local/bin/$name"
  [ -f "$src" ] || continue
  cp -a "$src" "$REPO_DIR/bin/$name"
  log "Copied: bin/$name"
done

if grep -rIlEi 'api[_-]?key|token|secret|password' "$REPO_DIR/config" "$REPO_DIR/bin" 2>/dev/null
then
  warn "The files above contain sensitive words. Review them before git push."
fi

if [ -d "$REPO_DIR/.git" ]
then
  git -C "$REPO_DIR" status --short
fi
