#!/usr/bin/env bash
# Automated i3wm dotfiles installer for Debian 13 (trixie).
# No Python: the color theme uses matugen (Rust) and the bar uses Eww (Rust) when requested.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP_DIR="$HOME/.dotfiles-backup/$STAMP"
BUILD_DIR="$HOME/.cache/dotfiles-build"

WITH_EWW=0
WITH_MATUGEN=0
WITH_NERDFONTS=0
DRY_RUN=0
FAILED_PKGS=()

# Base packages. Edit this list to fit your needs.
BASE_PKGS=(
  git curl unzip build-essential pkg-config rsync jq
  i3 i3status i3lock rofi picom feh dunst alacritty
  maim xclip xdotool brightnessctl x11-utils playerctl lm-sensors
  imagemagick xsettingsd network-manager-gnome pavucontrol
  dolphin kio-extras ark kde-cli-tools qt5ct qt6ct xdg-desktop-portal-gtk
  fonts-noto-core fonts-noto-cjk fonts-noto-color-emoji
  fonts-jetbrains-mono fonts-firacode fonts-dejavu fonts-liberation
  fonts-font-awesome
)

# Optional extra packages. Uncomment the ones you need.
EXTRA_PKGS=(
  # fish
  # fastfetch
  # cava
  # pamixer
  # redshift
)

# Build dependencies for Eww, installed only with --with-eww.
EWW_BUILD_PKGS=(
  libgtk-3-dev libpango1.0-dev libgdk-pixbuf-2.0-dev
  libdbusmenu-gtk3-dev libcairo2-dev libglib2.0-dev
)

log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }
die() {
  printf '\033[1;31mxx\033[0m %s\n' "$*" >&2
  exit 1
}

run() {
  if [ "$DRY_RUN" -eq 1 ]
  then
    printf '+ %s\n' "$*"
  else
    "$@"
  fi
}

usage() {
  cat <<'EOF'
Usage: ./install.sh [options]
  --with-eww        build Eww (widget bar, needs Rust, slow build)
  --with-matugen    install matugen with cargo (color theme from wallpaper)
  --with-nerdfonts  download JetBrainsMono Nerd Font
  --dry-run         print commands without running them
  -h, --help        show this help
EOF
}

while [ $# -gt 0 ]
do
  case "$1" in
    --with-eww) WITH_EWW=1 ;;
    --with-matugen) WITH_MATUGEN=1 ;;
    --with-nerdfonts) WITH_NERDFONTS=1 ;;
    --dry-run) DRY_RUN=1 ;;
    -h|--help)
      usage
      exit 0
      ;;
    *) die "Unknown option: $1" ;;
  esac
  shift
done

preflight() {
  if [ "$(id -u)" -eq 0 ]
  then
    die "Do not run as root. The script uses sudo when needed."
  fi
  command -v sudo >/dev/null 2>&1 || die "sudo is not installed."
  if [ -r /etc/os-release ]
  then
    # shellcheck disable=SC1091
    . /etc/os-release
    if [ "${ID:-}" != "debian" ] || [ "${VERSION_ID:-}" != "13" ]
    then
      warn "This script is tested on Debian 13. Your system: ${PRETTY_NAME:-unknown}"
    fi
  fi
}

install_packages() {
  local pkgs=("${BASE_PKGS[@]}" "${EXTRA_PKGS[@]}")
  local p
  if [ "$WITH_EWW" -eq 1 ]
  then
    pkgs+=("${EWW_BUILD_PKGS[@]}")
  fi
  log "Updating package index"
  run sudo apt-get update
  log "Installing ${#pkgs[@]} packages"
  if ! run sudo apt-get install -y "${pkgs[@]}"
  then
    warn "Batch install failed, retrying one by one"
    for p in "${pkgs[@]}"
    do
      if ! run sudo apt-get install -y "$p"
      then
        FAILED_PKGS+=("$p")
      fi
    done
  fi
}

install_nerdfonts() {
  local dir="$HOME/.local/share/fonts/JetBrainsMonoNF"
  if [ -d "$dir" ]
  then
    log "Nerd Font already present, skipping"
    return 0
  fi
  log "Downloading JetBrainsMono Nerd Font"
  run mkdir -p "$dir"
  run curl -fL -o /tmp/JetBrainsMono.zip \
    https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip
  run unzip -oq /tmp/JetBrainsMono.zip -d "$dir"
  run rm -f /tmp/JetBrainsMono.zip
  run fc-cache -f
}

ensure_rust() {
  if command -v cargo >/dev/null 2>&1
  then
    return 0
  fi
  if [ -x "$HOME/.cargo/bin/cargo" ]
  then
    export PATH="$HOME/.cargo/bin:$PATH"
    return 0
  fi
  log "Installing Rust with rustup"
  if [ "$DRY_RUN" -eq 1 ]
  then
    echo "+ curl https://sh.rustup.rs | sh -s -- -y --profile minimal"
    return 0
  fi
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal
  export PATH="$HOME/.cargo/bin:$PATH"
}

build_eww() {
  ensure_rust
  log "Building Eww (slow on a two-core CPU)"
  run mkdir -p "$BUILD_DIR" "$HOME/.local/bin"
  if [ -d "$BUILD_DIR/eww/.git" ]
  then
    run git -C "$BUILD_DIR/eww" pull --ff-only
  else
    run git clone --depth 1 https://github.com/elkowar/eww.git "$BUILD_DIR/eww"
  fi
  if [ "$DRY_RUN" -eq 1 ]
  then
    echo "+ cargo build --release --no-default-features --features x11"
    return 0
  fi
  (cd "$BUILD_DIR/eww" && cargo build --release --no-default-features --features x11)
  install -m 755 "$BUILD_DIR/eww/target/release/eww" "$HOME/.local/bin/eww"
}

install_matugen() {
  ensure_rust
  log "Installing matugen"
  run cargo install --locked matugen
}

# Link a repo path to its destination. Existing content moves to the backup folder.
link() {
  local src="$1"
  local dst="$2"
  local rel
  if [ -L "$dst" ] && [ "$(readlink -f "$dst")" = "$(readlink -f "$src")" ]
  then
    return 0
  fi
  if [ -e "$dst" ] || [ -L "$dst" ]
  then
    rel="${dst#"$HOME"/}"
    run mkdir -p "$(dirname "$BACKUP_DIR/$rel")"
    run mv "$dst" "$BACKUP_DIR/$rel"
    log "Backed up: $dst"
  fi
  run mkdir -p "$(dirname "$dst")"
  run ln -s "$src" "$dst"
  log "Linked: $dst -> $src"
}

deploy_configs() {
  local item
  if [ -d "$REPO_DIR/config" ]
  then
    for item in "$REPO_DIR"/config/*
    do
      [ -e "$item" ] || continue
      link "$item" "$HOME/.config/$(basename "$item")"
    done
  else
    warn "config/ folder not found in the repo, skipping config linking"
  fi
  if [ -d "$REPO_DIR/bin" ]
  then
    for item in "$REPO_DIR"/bin/*
    do
      [ -f "$item" ] || continue
      run chmod +x "$item"
      link "$item" "$HOME/.local/bin/$(basename "$item")"
    done
  fi
}

set_defaults() {
  local line='export QT_QPA_PLATFORMTHEME=qt6ct'
  log "Making Dolphin the default folder opener"
  run xdg-mime default org.kde.dolphin.desktop inode/directory
  if [ "$DRY_RUN" -eq 1 ]
  then
    echo "+ add '$line' to ~/.xprofile"
    return 0
  fi
  touch "$HOME/.xprofile"
  if ! grep -qxF "$line" "$HOME/.xprofile"
  then
    echo "$line" >> "$HOME/.xprofile"
  fi
}

summary() {
  log "Done"
  if [ "${#FAILED_PKGS[@]}" -gt 0 ]
  then
    warn "Packages that failed to install: ${FAILED_PKGS[*]}"
  fi
  echo "Backup of old configuration: $BACKUP_DIR"
  echo "Dunst and xfce4-notifyd can conflict. Use only one notification daemon."
  echo "Log out, then choose the i3 session on the login screen."
}

main() {
  preflight
  install_packages
  if [ "$WITH_NERDFONTS" -eq 1 ]
  then
    install_nerdfonts
  fi
  if [ "$WITH_EWW" -eq 1 ]
  then
    build_eww
  fi
  if [ "$WITH_MATUGEN" -eq 1 ]
  then
    install_matugen
  fi
  deploy_configs
  set_defaults
  summary
}

main
