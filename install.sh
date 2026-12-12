#!/usr/bin/env bash
# Pemasangan otomatis dotfiles i3wm untuk Debian 13 (trixie).
# Tanpa Python: tema warna memakai matugen (Rust), bar memakai Eww (Rust) bila diminta.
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

# Paket dasar. Ubah daftar ini sesuai kebutuhan Anda.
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

# Paket tambahan opsional. Hapus tanda komentar pada yang Anda perlukan.
EXTRA_PKGS=(
  # fish
  # fastfetch
  # cava
  # pamixer
  # redshift
)

# Dependensi kompilasi Eww, dipasang hanya dengan --with-eww.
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
Pemakaian: ./install.sh [opsi]
  --with-eww        kompilasi Eww (bar widget, butuh Rust, prosesnya lama)
  --with-matugen    pasang matugen lewat cargo (tema warna dari wallpaper)
  --with-nerdfonts  unduh JetBrainsMono Nerd Font
  --dry-run         tampilkan perintah tanpa menjalankannya
  -h, --help        tampilkan bantuan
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
    *) die "Opsi tidak dikenal: $1" ;;
  esac
  shift
done

preflight() {
  if [ "$(id -u)" -eq 0 ]
  then
    die "Jangan jalankan sebagai root. Skrip memakai sudo bila perlu."
  fi
  command -v sudo >/dev/null 2>&1 || die "sudo belum terpasang."
  if [ -r /etc/os-release ]
  then
    # shellcheck disable=SC1091
    . /etc/os-release
    if [ "${ID:-}" != "debian" ] || [ "${VERSION_ID:-}" != "13" ]
    then
      warn "Skrip diuji untuk Debian 13. Sistem Anda: ${PRETTY_NAME:-tidak diketahui}"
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
  log "Memperbarui indeks paket"
  run sudo apt-get update
  log "Memasang ${#pkgs[@]} paket"
  if ! run sudo apt-get install -y "${pkgs[@]}"
  then
    warn "Pemasangan sekaligus gagal, mencoba satu per satu"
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
    log "Nerd Font sudah ada, dilewati"
    return 0
  fi
  log "Mengunduh JetBrainsMono Nerd Font"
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
  log "Memasang Rust lewat rustup"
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
  log "Mengompilasi Eww (lama di CPU dua core)"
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
  log "Memasang matugen"
  run cargo install --locked matugen
}

# Tautkan sumber di repo ke tujuan. Isi lama dipindah ke folder cadangan.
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
    log "Cadangan: $dst"
  fi
  run mkdir -p "$(dirname "$dst")"
  run ln -s "$src" "$dst"
  log "Tautan: $dst -> $src"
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
    warn "Folder config/ tidak ada di repo, penautan konfigurasi dilewati"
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
  log "Menjadikan Dolphin pembuka folder bawaan"
  run xdg-mime default org.kde.dolphin.desktop inode/directory
  if [ "$DRY_RUN" -eq 1 ]
  then
    echo "+ tambahkan '$line' ke ~/.xprofile"
    return 0
  fi
  touch "$HOME/.xprofile"
  if ! grep -qxF "$line" "$HOME/.xprofile"
  then
    echo "$line" >> "$HOME/.xprofile"
  fi
}

summary() {
  log "Selesai"
  if [ "${#FAILED_PKGS[@]}" -gt 0 ]
  then
    warn "Paket gagal terpasang: ${FAILED_PKGS[*]}"
  fi
  echo "Cadangan konfigurasi lama: $BACKUP_DIR"
  echo "Dunst dan xfce4-notifyd bisa bentrok. Pakai satu daemon notifikasi saja."
  echo "Logout, lalu pilih sesi i3 di layar login."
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
