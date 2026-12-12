dotfiles-i3wm

i3wm dotfiles for Debian 13 (XFCE kept as a fallback session), with automated setup and no Python.

Repository layout

```
dotfiles-i3wm/
  install.sh   installs packages and links the configuration
  sync.sh      copies configuration from this machine into the repo
  config/      contents of ~/.config (i3, rofi, dunst, picom, alacritty, ...)
  bin/         scripts linked into ~/.local/bin
```

Creating the repo content from a running machine

```
./sync.sh
git add -A
git commit -m "initial configuration"
git push
```

Preparation before running install.sh

A fresh Debian 13 install needs only four packages for the script to run: sudo, git, curl, and ca-certificates. Vim is installed too, for editing the configuration.

If sudo is missing (this happens when a root password was set during the Debian install), install it from the root account:

```
su -
apt install sudo
usermod -aG sudo YOUR_USERNAME
exit
```

Log out and back in so the sudo group takes effect. Then, as a regular user:

```
sudo apt update
sudo apt install -y git curl ca-certificates vim
```

Other requirements:
1. An active internet connection.
2. Run as a regular user, not root. The script refuses to run as root.
3. If your WiFi needs non-free firmware, make sure the apt repositories include main and non-free-firmware.
4. Keep the XFCE session installed as a fallback in case i3 breaks.

Packages installed by install.sh

| Group | Packages |
|---|---|
| Base tools | git, curl, unzip, build-essential, pkg-config, rsync, jq |
| i3 desktop | i3, i3status, i3lock, rofi, picom, feh, dunst, alacritty |
| Utilities | maim, xclip, xdotool, brightnessctl, x11-utils, playerctl, lm-sensors, imagemagick, xsettingsd, network-manager-gnome, pavucontrol |
| File manager and Qt theming | dolphin, kio-extras, ark, kde-cli-tools, qt5ct, qt6ct, xdg-desktop-portal-gtk |
| Fonts | fonts-noto-core, fonts-noto-cjk, fonts-noto-color-emoji, fonts-jetbrains-mono, fonts-firacode, fonts-dejavu, fonts-liberation, fonts-font-awesome |
| Only with --with-eww | libgtk-3-dev, libpango1.0-dev, libgdk-pixbuf-2.0-dev, libdbusmenu-gtk3-dev, libcairo2-dev, libglib2.0-dev |

The --with-eww and --with-matugen options also install Rust with rustup when cargo is missing. Edit BASE_PKGS and EXTRA_PKGS in install.sh to change the package list.

Installing on a new machine

```
git clone https://github.com/fiyosa/dotfiles-i3wm.git ~/dotfiles-i3wm
cd ~/dotfiles-i3wm
./install.sh --dry-run
./install.sh --with-nerdfonts --with-matugen
```

Options

```
--with-eww        build Eww (widget bar, slow build)
--with-matugen    install matugen (color theme from wallpaper)
--with-nerdfonts  download JetBrainsMono Nerd Font
--dry-run         print commands without running them
```

How it works

1. install.sh installs the apt packages. If the batch install fails, packages are installed one by one and the failures are reported.
2. The contents of config/ are linked into ~/.config. Old configuration moves to ~/.dotfiles-backup/timestamp.
3. Dolphin becomes the default folder opener and the Qt theme is set through ~/.xprofile.
4. The script is safe to run again. Links that are already correct are skipped.
