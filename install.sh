#!/usr/bin/env bash
# Debian 13 ("trixie") installer for this i3wm dotfiles setup.
#
# - installs the required apt packages (no third-party repositories)
# - builds the vendored sources from ./vendor (matugen, Eww, i3lock-color)
# - installs the vendored fonts and the Tela icon theme
# - copies .config, .local, .zshrc, .Xresources, .xprofile and .xsessionrc
# - generates the Material 3 theme from a wallpaper
#
# Nothing here uses Python: theming is matugen (Rust) + jq + shell, the bar is
# Eww (Rust). See README.md for details.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP_DIR="$HOME/.dotfiles-backup/$STAMP"
BUILD_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles-build"
VENDOR_DIR="$REPO_DIR/vendor"

DO_APT=1
DO_BUILD=1
DO_SHELL=1
DO_THEME=1
DRY_RUN=0
FAILED_PKGS=()

# Packages used at runtime.
BASE_PKGS=(
  git curl rsync jq bc unzip vim
  i3 i3lock rofi picom feh dunst alacritty
  maim xclip xdotool xss-lock
  brightnessctl pamixer playerctl mpc pulseaudio-utils alsa-utils
  x11-utils x11-xserver-utils x11-xkb-utils xsettingsd
  psmisc redshift file
  imagemagick inotify-tools libnotify-bin zenity librsvg2-common pciutils
  network-manager network-manager-gnome bluez rfkill
  firefox-esr
  dolphin kio-extras ark kde-cli-tools qt5ct qt6ct
  xdg-utils xdg-desktop-portal-gtk qt6-wayland
  fastfetch lm-sensors libgtk-3-bin
  zsh starship
)

# Fonts available in Debian. The Nerd Fonts are vendored in ./fonts.
FONT_PKGS=(
  fonts-noto-core fonts-noto-cjk fonts-noto-color-emoji
  fonts-jetbrains-mono fonts-firacode fonts-dejavu fonts-liberation
  fonts-font-awesome fonts-texgyre
)

# Build dependencies for Eww, i3lock-color and the icon cache.
BUILD_PKGS=(
  build-essential pkg-config autoconf automake libtool
  rustc cargo libgtk-3-bin
  libgtk-3-dev libpango1.0-dev libgdk-pixbuf-2.0-dev libglib2.0-dev
  libcairo2-dev libdbusmenu-glib-dev libdbusmenu-gtk3-dev
  libxcb1-dev libxcb-composite0-dev libxcb-randr0-dev libxcb-xinerama0-dev
  libxcb-image0-dev libxcb-util-dev libxcb-xkb-dev libxcb-xrm-dev libxcb-dpms0-dev
  libxkbcommon-dev libxkbcommon-x11-dev
  libpam0g-dev libev-dev libjpeg62-turbo-dev libfontconfig1-dev
)

log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }
die() {
  printf '\033[1;31mxx\033[0m %s\n' "$*" >&2
  exit 1
}

run() {
  if [ "$DRY_RUN" -eq 1 ]; then
    printf '+'
    printf ' %q' "$@"
    printf '\n'
  else
    "$@"
  fi
}

usage() {
  cat <<'EOF'
Usage: ./install.sh [options]

  --skip-apt     do not touch apt (packages must be installed already)
  --skip-build   do not build matugen / Eww / i3lock-color from ./vendor
  --skip-shell   do not change the login shell to zsh
  --skip-theme   do not generate the theme at the end (useful on CI)
  --dry-run      print the commands instead of running them
  -h, --help     show this help

Run it as your normal user (not root); sudo is used where needed.
EOF
}

while (($#)); do
  case "$1" in
    --skip-apt) DO_APT=0 ;;
    --skip-build) DO_BUILD=0 ;;
    --skip-shell) DO_SHELL=0 ;;
    --skip-theme) DO_THEME=0 ;;
    --dry-run) DRY_RUN=1 ;;
    -h|--help) usage; exit 0 ;;
    *) die "unknown option: $1 (try --help)" ;;
  esac
  shift
done

# ------------------------------------------------------------------ preflight
preflight() {
  [ "$(id -u)" -ne 0 ] || die "do not run as root; the script uses sudo itself"
  command -v sudo >/dev/null 2>&1 || die "sudo is not installed"
  command -v apt-get >/dev/null 2>&1 || die "this script targets Debian (apt-get missing)"
  [ -d "$REPO_DIR/.config" ] || die "run the script from the repository root"

  if [ -r /etc/os-release ]; then
    # shellcheck disable=SC1091
    . /etc/os-release
    if [ "${ID:-}" != "debian" ]; then
      warn "this script is written for Debian, you are on: ${PRETTY_NAME:-unknown}"
    elif [ "${VERSION_ID:-}" != "13" ]; then
      warn "tested on Debian 13 (trixie), you are on: ${PRETTY_NAME:-unknown}"
    fi
  fi

  if [ "$DO_BUILD" -eq 1 ]; then
    local archive
    for archive in matugen-4.2.0-x86_64.tar.gz eww-0.6.0.tar.gz \
                   i3lock-color-2.13.c.5.tar.gz; do
      [ -r "$VENDOR_DIR/$archive" ] || die "missing vendored source: vendor/$archive"
    done
    [ -r "$VENDOR_DIR/tela-icon-theme.tar.gz" ] ||
      warn "vendor/tela-icon-theme.tar.gz missing, the icon theme will not be installed"
  fi
}

# --------------------------------------------------------------------- apt
apt_install() {
  [ "$DO_APT" -eq 1 ] || {
    warn "skipping apt (--skip-apt)"
    return 0
  }
  local pkgs=("$@") p
  log "updating the package index"
  run sudo apt-get update
  log "installing ${#pkgs[@]} packages"
  if ! run sudo apt-get install -y "${pkgs[@]}"; then
    warn "batch install failed, retrying one package at a time"
    for p in "${pkgs[@]}"; do
      if ! run sudo apt-get install -y "$p"; then
        FAILED_PKGS+=("$p")
      fi
    done
  fi
}

install_packages() {
  local pkgs=("${BASE_PKGS[@]}" "${FONT_PKGS[@]}")
  if [ "$DO_BUILD" -eq 1 ]; then
    pkgs+=("${BUILD_PKGS[@]}")
  fi
  apt_install "${pkgs[@]}"
}

# ------------------------------------------------------------- vendored builds
# extract <archive> <name> [keep]
# keep=1 reuses a tree extracted from the same archive (same sha256), so a
# rerun resumes an interrupted cargo build instead of recompiling everything.
extract() {
  local archive="$1" name="$2" keep="${3:-0}"
  local dir="$BUILD_DIR/$name" marker="$BUILD_DIR/$name/.source-sha256" sha
  sha="$(sha256sum "$archive" | awk '{print $1}')"

  mkdir -p "$BUILD_DIR"
  if [ "$keep" -eq 1 ] && [ -d "$dir" ] && [ -r "$marker" ] &&
     [ "$(cat "$marker")" = "$sha" ]; then
    log "reusing the existing $name build tree (cargo resumes where it stopped)"
    return 0
  fi

  rm -rf "$dir"
  run mkdir -p "$dir"
  run tar -xzf "$archive" -C "$dir"
  if [ "$DRY_RUN" -eq 0 ]; then
    printf '%s\n' "$sha" >"$marker"
  fi
}

install_matugen() {
  log "installing matugen 4.2.0 (vendored binary)"
  extract "$VENDOR_DIR/matugen-4.2.0-x86_64.tar.gz" matugen
  run mkdir -p "$HOME/.local/bin"
  run install -m 755 "$BUILD_DIR/matugen/matugen" "$HOME/.local/bin/matugen"
  if [ "$DRY_RUN" -eq 0 ]; then
    "$HOME/.local/bin/matugen" --version | sed 's/^/    /'
  fi
}

build_eww() {
  log "building Eww 0.6.0 from vendor/eww-0.6.0.tar.gz"
  command -v cargo >/dev/null 2>&1 ||
    { warn "cargo missing, skipping Eww"; return 0; }

  extract "$VENDOR_DIR/eww-0.6.0.tar.gz" eww 1
  # eww 0.6.0 pins time 0.3.34, which does not compile with rustc >= 1.80
  # (E0282 in time's format_description parser). The lock file also holds
  # time 0.1.45 (via chrono), so the exact version must be part of -p.
  local time_pin=(cargo update -p time@0.3.34 --precise 0.3.36)
  if [ "$DRY_RUN" -eq 1 ]; then
    printf '+ (cd %s && %s && cargo build --locked --release -p eww --no-default-features --features x11)\n' \
      "$BUILD_DIR/eww/eww-0.6.0" "${time_pin[*]}"
    printf '+ install -m 755 %s/target/release/eww %s/.local/bin/eww\n' \
      "$BUILD_DIR/eww/eww-0.6.0" "$HOME"
    return 0
  fi

  local build_log="$BUILD_DIR/eww/build.log"
  (
    set -o pipefail
    cd "$BUILD_DIR/eww/eww-0.6.0"
    "${time_pin[@]}" ||
      warn "could not pin time to 0.3.36; the build may fail on rustc >= 1.80"
    cargo build --locked --release -p eww --no-default-features --features x11 2>&1 |
      tee "$build_log"
  ) || {
    warn "the Eww build failed; the bar will be skipped"
    if grep -qi 'dbusmenu' "$build_log" 2>/dev/null; then
      warn "pkg-config cannot find dbusmenu: install libdbusmenu-glib-dev and libdbusmenu-gtk3-dev"
    else
      tail -n 10 "$build_log" 2>/dev/null | sed 's/^/    /' >&2 || true
    fi
    warn "full build log: $build_log"
    warn "retry with: cd $BUILD_DIR/eww/eww-0.6.0 && ${time_pin[*]} && cargo build --locked --release -p eww --no-default-features --features x11"
    return 0
  }
  mkdir -p "$HOME/.local/bin"
  install -m 755 "$BUILD_DIR/eww/eww-0.6.0/target/release/eww" "$HOME/.local/bin/eww"
  "$HOME/.local/bin/eww" --version | sed 's/^/    /'
}

install_yazi() {
  local archive="$VENDOR_DIR/yazi-26.9.1-x86_64-unknown-linux-musl.zip"
  local dir="$BUILD_DIR/yazi"
  local src="$dir/yazi-x86_64-unknown-linux-musl"

  if [ ! -f "$archive" ]; then
    warn "vendored yazi archive not found: $archive"
    return 0
  fi
  log "installing yazi 26.9.1 (vendored musl binary)"

  run rm -rf "$dir"
  run mkdir -p "$dir" "$HOME/.local/bin"
  run unzip -q -o "$archive" -d "$dir"
  run install -m 755 "$src/ya" "$src/yazi" "$HOME/.local/bin"

  if [ "$DRY_RUN" -eq 0 ]; then
    "$HOME/.local/bin/yazi" --version | sed 's/^/    /'
  fi
}

build_i3lock_color() {
  local src="$BUILD_DIR/i3lock-color/i3lock-color-2.13.c.5"
  log "building i3lock-color 2.13.c.5 from vendor/i3lock-color-2.13.c.5.tar.gz"

  extract "$VENDOR_DIR/i3lock-color-2.13.c.5.tar.gz" i3lock-color
  if [ "$DRY_RUN" -eq 1 ]; then
    printf '+ sed -i /^AX_ENABLE_BUILDDIR$/d %s/configure.ac\n' "$src"
    printf '+ (cd %s && autoreconf -fiv && ./configure --prefix=/usr/local --sysconfdir=/etc && make -j%s)\n' \
      "$src" "$(nproc)"
    printf '+ sudo make -C %s install\n' "$src"
    return 0
  fi

  # i3lock-color calls AX_ENABLE_BUILDDIR, which makes configure move the build
  # into an <host>/ subdir and write a stub Makefile in the source tree. With
  # automake >= 1.16 that stub has a broken all-configured target, so make dies
  # with "No rule to make target 'all-configured'". Dropping the macro gives a
  # plain in-tree build; AX_EXTEND_SRCDIR still works on its own.
  sed -i '/^AX_ENABLE_BUILDDIR$/d' "$src/configure.ac"

  (
    cd "$src"
    autoreconf -fiv
    ./configure --prefix=/usr/local --sysconfdir=/etc
    make -j"$(nproc)"
    sudo make install
  ) || {
    warn "the i3lock-color build failed; keeping the stock i3lock package"
    warn "retry with: cd $src && sed -i '/^AX_ENABLE_BUILDDIR\$/d' configure.ac && autoreconf -fiv && ./configure --prefix=/usr/local --sysconfdir=/etc && make && sudo make install"
    return 0
  }
  hash -r

  # Only remove the stock package once i3lock-color is in place, so a failed
  # build can never leave the system without a screen locker.
  if [ "$DO_APT" -eq 1 ] && dpkg -s i3lock >/dev/null 2>&1; then
    log "removing the stock i3lock package (i3lock-color takes its place)"
    run sudo apt-get remove -y i3lock ||
      warn "could not remove the stock i3lock package; /usr/local/bin still wins"
  fi

  [ "$(command -v i3lock)" = "/usr/local/bin/i3lock" ] ||
    warn "another i3lock shadows /usr/local/bin/i3lock (check \$PATH)"
}

# --------------------------------------------------------------- icons/fonts
install_tela() {
  local tarball="$VENDOR_DIR/tela-icon-theme.tar.gz"
  [ -r "$tarball" ] || {
    warn "Tela icon theme tarball missing, skipping"
    return 0
  }
  log "installing the Tela icon theme (standard, light and dark variants)"
  extract "$tarball" tela
  if [ "$DRY_RUN" -eq 1 ]; then
    printf '+ (cd %s && ./install.sh)\n' "$BUILD_DIR/tela/Tela-icon-theme-master"
    return 0
  fi
  (
    cd "$BUILD_DIR/tela/Tela-icon-theme-master"
    ./install.sh
  )
}

install_vendored_fonts() {
  local src="$REPO_DIR/fonts"
  [ -d "$src" ] || return 0
  log "installing the vendored fonts"
  run mkdir -p "$HOME/.local/share/fonts"
  run rsync -a "$src"/ "$HOME/.local/share/fonts"/
  run fc-cache -f
}

# ------------------------------------------------------------------ dotfiles
deploy_tree() {
  local src="$1" dst="$2" rel
  [ -d "$src" ] || return 0
  rel="${dst#"$HOME"/}"
  log "deploying $rel"
  run mkdir -p "$dst"
  run rsync -a --backup --backup-dir="$BACKUP_DIR/$rel" \
    --exclude '*.log' --exclude '*.tmp' --exclude '__pycache__' \
    --exclude 'current-rofi.jpg' --exclude 'current_wallpaper' \
    --exclude 'last-session' \
    "$src"/ "$dst"/
}

deploy_file() {
  local src="$1" dst="$2"
  [ -e "$src" ] || return 0
  if [ -e "$dst" ] && ! cmp -s "$src" "$dst"; then
    run mkdir -p "$BACKUP_DIR"
    run cp -a "$dst" "$BACKUP_DIR/$(basename "$dst")"
  fi
  run install -m 644 "$src" "$dst"
}

deploy_dotfiles() {
  log "backing up changed files to $BACKUP_DIR"
  deploy_tree "$REPO_DIR/.config" "$HOME/.config"
  deploy_tree "$REPO_DIR/.local/share" "$HOME/.local/share"
  deploy_tree "$REPO_DIR/.local/bin" "$HOME/.local/bin"

  deploy_file "$REPO_DIR/.zshrc" "$HOME/.zshrc"
  deploy_file "$REPO_DIR/.Xresources" "$HOME/.Xresources"
  deploy_file "$REPO_DIR/.xprofile" "$HOME/.xprofile"
  deploy_file "$REPO_DIR/.xsessionrc" "$HOME/.xsessionrc"

  if [ "$DRY_RUN" -eq 0 ]; then
    mkdir -p "$HOME/.local/bin" "$HOME/Pictures"
    chmod 755 "$HOME/.local/bin"/* 2>/dev/null || true
    find "$HOME/.config/i3" "$HOME/.config/Scripts" \
         "$HOME/.config/eww/scripts" "$HOME/.config/m3-colors" \
         -type f -name '*.sh' -exec chmod 755 {} + 2>/dev/null || true
    chmod 755 "$HOME/.config/m3-colors/m3wal-post.sh" 2>/dev/null || true
  fi
}

deploy_wallpapers() {
  [ -d "$REPO_DIR/Wallpapers" ] || return 0
  log "copying wallpapers to ~/Pictures/Wallpapers"
  run mkdir -p "$HOME/Pictures/Wallpapers"
  run rsync -a --exclude '*.tmp' "$REPO_DIR/Wallpapers"/ "$HOME/Pictures/Wallpapers"/
}

# ------------------------------------------------------------------- defaults
set_defaults() {
  log "setting Dolphin as the default file manager"
  run xdg-mime default org.kde.dolphin.desktop inode/directory ||
    warn "could not register Dolphin as the default file manager"

  if command -v xdg-settings >/dev/null 2>&1; then
    run xdg-settings set default-web-browser firefox-esr.desktop || true
  fi
  if command -v xdg-mime >/dev/null 2>&1; then
    run xdg-mime default firefox-esr.desktop x-scheme-handler/http || true
    run xdg-mime default firefox-esr.desktop x-scheme-handler/https || true
  fi
}

set_shell() {
  [ "$DO_SHELL" -eq 1 ] || return 0
  command -v zsh >/dev/null 2>&1 || {
    warn "zsh is not installed, keeping the current shell"
    return 0
  }
  local zsh_path current
  zsh_path="$(command -v zsh)"
  current="$(getent passwd "$(id -un)" | cut -d: -f7)"
  if [ "$current" = "$zsh_path" ]; then
    log "login shell is already zsh"
    return 0
  fi
  log "changing the login shell to $zsh_path"
  run sudo chsh -s "$zsh_path" "$(id -un)"
}

# ---------------------------------------------------------------------- theme
init_theme() {
  [ "$DO_THEME" -eq 1 ] || return 0
  local m3wal="$HOME/.local/bin/m3wal" wallpaper
  local -a wallpapers=()
  [ -x "$m3wal" ] || {
    warn "m3wal not found, skipping the initial theme"
    return 0
  }
  mapfile -t wallpapers < <(
    find "$HOME/Pictures/Wallpapers" -maxdepth 1 -type f \
      \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \) 2>/dev/null |
      sort || true
  )
  wallpaper="${wallpapers[0]:-}"
  if [ -z "$wallpaper" ]; then
    warn "no wallpaper found, run: m3wal ~/Pictures/Wallpapers/<file>"
    return 0
  fi
  log "generating the Material 3 theme from $(basename "$wallpaper")"
  # The rest of the installation is already done, so a theming failure must not
  # abort the installer or hide the summary.
  if ! run "$m3wal" "$wallpaper"; then
    warn "the theme could not be generated; run it manually: m3wal \"$wallpaper\""
  fi
}

# -------------------------------------------------------------------- summary
summary() {
  log "done"
  if ((${#FAILED_PKGS[@]})); then
    warn "packages that failed to install: ${FAILED_PKGS[*]}"
  fi
  cat <<EOF

Backup of replaced files : $BACKUP_DIR
Theme configuration      : ~/.config/m3-colors/m3-colors.conf
Change wallpaper         : m3wal ~/Pictures/Wallpapers/<image>

Log out and pick the "i3" session on the lightdm screen. The XFCE session
stays installed and keeps working, in case you want to go back.
EOF
  if ! pgrep -x dunst >/dev/null 2>&1; then
    echo "Note: dunst and xfce4-notifyd both provide notifications. When you log"
    echo "into XFCE, xfce4-notifyd may win; i3 autostarts dunst for its session."
  fi
}

main() {
  preflight
  install_packages
  if [ "$DO_BUILD" -eq 1 ]; then
    install_matugen
    build_i3lock_color
    build_eww
  fi
  install_yazi
  install_tela
  install_vendored_fonts
  deploy_dotfiles
  deploy_wallpapers
  set_defaults
  set_shell
  init_theme
  summary
}

main
