#!/usr/bin/env bash
# Salin konfigurasi dari mesin ini ke repo (folder config/ dan bin/).
# Jalankan sebelum git commit. Setelah itu install.sh mengganti folder asli dengan tautan ke repo.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Nama folder di ~/.config yang ikut disalin. Ubah sesuai kebutuhan.
CONFIG_NAMES=(i3 i3status rofi dunst picom alacritty eww polybar qt5ct qt6ct)

# Nama skrip di ~/.local/bin yang ikut disalin.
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
    log "$name sudah berupa tautan ke repo, dilewati"
    continue
  fi
  if [ -d "$src" ]
  then
    mkdir -p "$dst"
    if command -v rsync >/dev/null 2>&1
    then
      rsync -a "${EXCLUDES[@]}" "$src"/ "$dst"/
    else
      warn "rsync belum terpasang, memakai cp (tanpa pengecualian file log dan cache)"
      cp -a "$src"/. "$dst"/
    fi
  else
    cp -a "$src" "$dst"
  fi
  log "Disalin: $name"
done

for name in "${BIN_NAMES[@]}"
do
  src="$HOME/.local/bin/$name"
  [ -f "$src" ] || continue
  cp -a "$src" "$REPO_DIR/bin/$name"
  log "Disalin: bin/$name"
done

if grep -rIlEi 'api[_-]?key|token|secret|password' "$REPO_DIR/config" "$REPO_DIR/bin" 2>/dev/null
then
  warn "File di atas memuat kata sensitif. Periksa sebelum git push."
fi

if [ -d "$REPO_DIR/.git" ]
then
  git -C "$REPO_DIR" status --short
fi
