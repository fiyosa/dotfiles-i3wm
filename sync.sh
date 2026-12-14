#!/usr/bin/env bash
# Copy the live configuration from this machine back into the repository.
# Run this before committing changes you made in ~/.config or ~/.local.
#
# install.sh deploys in the other direction; both scripts use the same
# directory layout, so a sync followed by a deploy is a no-op.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Directories under ~/.config that belong to this setup.
CONFIG_NAMES=(
  alacritty
  dunst
  yazi
  polybar
  fastfetch
  i3
  kdeglobals
  m3-colors
  picom
  rofi
  Scripts
  xsettingsd
  qt5ct
  qt6ct
  starship.toml
)

# Files under ~/.local/bin that belong to this setup.
BIN_NAMES=(lock m3wal m3-palette.awk)

# Excluded from every copy: caches, logs, generated wallpapers and the
# theme palettes that m3wal writes at runtime.
EXCLUDES=(
  --exclude='*.log'
  --exclude='*.tmp'
  --exclude='cache/'
  --exclude='.git/'
  --exclude='current_wallpaper'
  --exclude='current-rofi.jpg'
  --exclude='last-session'
  --exclude='style-colors.conf'
  --exclude='colors.ini'
)

log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }

copy_tree() {
  local src="$1" dst="$2" rel="${3:-$1}"
  if [ -L "$src" ] && [ "$(readlink -f "$src")" = "$(readlink -f "$dst")" ]
  then
    log "$rel already points at the repo, skipping"
    return 0
  fi
  [ -e "$src" ] || return 0
  mkdir -p "$dst"
  if command -v rsync >/dev/null 2>&1
  then
    rsync -a "${EXCLUDES[@]}" "$src"/ "$dst"/
  else
    warn "rsync is missing, using cp (excludes do not apply)"
    cp -a "$src"/. "$dst"/
  fi
  log "synced $rel"
}

for name in "${CONFIG_NAMES[@]}"
do
  src="$HOME/.config/$name"
  dst="$REPO_DIR/.config/$name"
  [ -e "$src" ] || continue
  if [ -f "$src" ]; then
    cp -a "$src" "$dst"
    log "synced ~/.config/$name"
    continue
  fi
  copy_tree "$src" "$dst" "~/.config/$name"
done

for name in "${BIN_NAMES[@]}"
do
  [ -f "$HOME/.local/bin/$name" ] || continue
  cp -a "$HOME/.local/bin/$name" "$REPO_DIR/.local/bin/$name"
  log "synced ~/.local/bin/$name"
done

# GTK theme assets are small (CSS + SVG), so keep them in the repo.
copy_tree "$HOME/.local/share/themes/FlatColor" \
          "$REPO_DIR/.local/share/themes/FlatColor" \
          "~/.local/share/themes/FlatColor"

# Top-level shell configuration.
for name in .zshrc .Xresources .xprofile .xsessionrc
do
  [ -f "$HOME/$name" ] || continue
  cp -a "$HOME/$name" "$REPO_DIR/$name"
  log "synced ~/$name"
done

# Do not publish anything that looks like a credential.
if grep -rIlEi 'api[_-]?key|token|secret|password' \
     "$REPO_DIR/.config" "$REPO_DIR/.local" 2>/dev/null
then
  warn "the files above contain sensitive words, review them before pushing"
fi

if [ -d "$REPO_DIR/.git" ]
then
  git -C "$REPO_DIR" status --short
fi
