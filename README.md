# i3wm dotfiles for Debian 13

An i3wm desktop for Debian 13 ("trixie") that borrows the look of
[MDiaznf23/simple-autoricing-i3wm-dotfiles](https://github.com/MDiaznf23/simple-autoricing-i3wm-dotfiles),
adapted for Debian and rewritten so that **no part of the setup uses Python**.

The XFCE session from the Debian XFCE live ISO stays installed: i3 is added as a
second session, so you can always fall back to XFCE if something breaks.

```
.
├── .config/          ~/.config contents (i3, eww, rofi, dunst, picom, yazi, ...)
├── .local/           ~/.local/bin (m3wal, lock) and the FlatColor GTK theme
├── .Xresources       base Xft/font resources
├── .xprofile         PATH + Qt platform theme (display-manager sessions)
├── .xsessionrc       same variables for Debian's /etc/X11/Xsession
├── .zshrc            zsh configuration (prompt from starship)
├── fonts/            vendored Nerd Fonts and UI fonts
├── Wallpapers/       wallpapers copied to ~/Pictures/Wallpapers
├── vendor/           source tarballs and binaries used for offline installs
├── install.sh        install everything on a fresh Debian 13
└── sync.sh           copy the live configuration back into this repository
```

## Stack

| Piece | What it is |
| --- | --- |
| Window manager | i3 |
| Bar, dock, panels | Eww (Rust, built from `vendor/`) |
| Launcher / menus | rofi |
| Compositor | picom |
| Notifications | dunst (colors generated from the wallpaper) |
| Terminal | alacritty |
| File manager (TUI) | yazi (`ya` + `yazi`, vendored musl build) |
| Wallpaper | feh |
| Color engine | matugen 4.2.0 (Rust) driven by `m3wal` (bash + jq + awk) |
| GTK | FlatColor theme, recolored per wallpaper |
| Icons | Tela (standard, light, dark) |
| Qt | qt5ct / qt6ct with generated `style-colors.conf` palettes |
| Shell | zsh |
| Prompt | starship (`~/.config/starship.toml`) |
| Lock screen | i3lock-color (built from `vendor/`, installed to `/usr/local/bin`) |
| Browser | Debian `firefox-esr` (no third-party repository) |

**No Python:** there is no `python*` package in the install list, no pip/pipx,
no `m3wal` from PyPI, and no `.py` file in `.config` or `.local`. The original
Python helpers were replaced by bash/jq/awk (`m3wal`) and by reading `/proc`,
`pactl -f json`, `nmcli`, `playerctl`, `inotifywait` and ImageMagick directly.
XDG autostart entries are launched by `.config/Scripts/xdg-autostart.sh`
instead of `dex`. Debian itself still ships `python3` for system tools; this
repository never calls it.

## Requirements

- Debian 13 with the XFCE live ISO installation (lightdm + XFCE).
- An internet connection (apt packages and the Rust crates for Eww).
- `sudo` and a regular user account — do not run `install.sh` as root.
- XFCE kept installed as a fallback session.

If `sudo` is missing (this happens when the installer asked for a root
password), add it once from the root account:

```sh
su -
apt install sudo
usermod -aG sudo YOUR_USERNAME
exit
```

Log out and back in so the new group applies.

## Before you install

The XFCE live ISO does not include everything needed to *fetch* the
repository, so do this once, in a terminal inside the XFCE session:

1. Make sure `sudo` works (`sudo -v`). If it is missing, follow the short
   `su -` recipe above.
2. Install the tools for the clone and the downloads:

   ```sh
   sudo apt update
   sudo apt install -y git curl ca-certificates
   sudo apt full-upgrade -y     # optional, recommended on a fresh install
   ```

3. Check the machine can handle the build:

   ```sh
   df -h ~        # at least 3 GiB free (apt + cargo target/)
   free -h        # at least 2 GiB RAM+swap for the Eww build
   curl -sI https://deb.debian.org | head -n1
   curl -sI https://static.crates.io | head -n1
   ls /usr/share/xsessions/     # xfce.desktop keeps the fallback session
   ```

Run the install from the graphical session, not a TTY: the final wallpaper
step uses `feh` and needs `$DISPLAY`.

## Install

```sh
git clone https://github.com/fiyosa/dotfiles-i3wm.git ~/dotfiles-i3wm
cd ~/dotfiles-i3wm

./install.sh --dry-run     # optional: print every command
./install.sh
```

Without git, download the ZIP from GitHub and extract it to
`~/dotfiles-i3wm`; `install.sh` works the same, only `./sync.sh` needs `.git`.

What `install.sh` does:

1. Installs the apt packages (browser, i3, Eww build dependencies, Qt tools,
   fonts, ImageMagick, ...). If a batch install fails, it retries package by
   package and reports the failures at the end.
2. Installs the vendored matugen binary into `~/.local/bin`.
3. Installs yazi 26.9.1 (`ya` and `yazi`, the vendored musl build from
   `vendor/`) into `~/.local/bin`. Yazi is not in the Debian archive.
4. Builds and installs Eww (from the vendored 0.6.0 release tarball; upstream
   never bumped the crate version, so `eww --version` prints 0.5.0) and
   i3lock-color 2.13.c.5. The stock `i3lock` package is installed as a fallback
   and removed only after the i3lock-color build succeeds, because
   `/usr/local/bin/i3lock` takes over. Failed builds never stop the install:
   it warns and carries on.
5. Installs the Tela icon theme and the fonts from `fonts/`.
6. Deploys `.config`, `.local`, `.zshrc`, `.Xresources`, `.xprofile` and
   `.xsessionrc`. Replaced files are backed up to `~/.dotfiles-backup/<time>/`.
7. Copies `Wallpapers/` to `~/Pictures/Wallpapers`, sets Dolphin and Firefox as
   defaults, and changes the login shell to zsh.
8. Generates the first Material 3 theme from a wallpaper with `m3wal`.

Then log out and pick the **i3** session on the lightdm screen. The XFCE
session is still there.

### Options

```
--skip-apt     do not install apt packages
--skip-build   do not build matugen / Eww / i3lock-color
--skip-shell   do not run chsh
--skip-theme   do not generate the initial theme
--dry-run      print commands instead of running them
-h, --help     show the help
```

## Wallpaper theming

Change the wallpaper and recolor the whole desktop:

```sh
m3wal ~/Pictures/Wallpapers/forest.jpg
```

`m3wal` is a bash script in `~/.local/bin`. It

1. uses dark mode by default (`mode = dark`); set `mode = auto` in the config
   to pick dark/light from the image brightness,
2. asks matugen for a Material 3 palette,
3. builds the 49 color roles plus terminal colors, `rgb`/`hypr` variants and a
   few compatibility keys (`m3background`, `m3onBackground`, `source_color`,
   `wallpaper_path`, `mode`),
4. renders every `*.template` in `~/.config/m3-colors/templates` into
   `~/.cache/m3-colors`,
5. copies the results to their destinations from `~/.config/m3-colors/deploy.json`,
6. runs the hooks and `m3wal-post.sh` (eww, alacritty, GTK theme, icons,
   xsettingsd, dunst, rofi background, Dolphin restart).

Configuration lives in `~/.config/m3-colors/m3-colors.conf`:

| Key | Meaning |
| --- | --- |
| `mode` | `dark` (default), `auto` or `light` |
| `variant` | matugen scheme: `fidelity`, `content`, `vibrant`, `expressive`, `neutral`, `monochrome`, `rainbow`, `tonal-spot`, `fruit-salad`, `smart`, or `auto` |
| `brightness_threshold` | 0–255; images at or below it use dark mode |
| `templates_dir` | template directory (relative to `~/.config/m3-colors`) |
| `cache_dir` | rendered output directory |
| `set_wallpaper` | run `feh --bg-fill` |
| `apply_xresources` | merge the generated Xresources |
| `create_symlink` | update `current_wallpaper` |
| `run_post_script` | run `m3wal-post.sh` |
| `Hook.Scripts.scripts` | comma-separated hooks |

Useful flags: `--mode dark|light`, `--variant NAME`, `--config FILE`.
The wallpaper selector in the bar (or `$mod+Shift+b`) runs the same command.

### Qt applications

Debian installs Qt 6 applications (Dolphin, Ark, ...), so `.xprofile` and
`.xsessionrc` export:

```sh
QT_QPA_PLATFORMTHEME=qt6ct
```

Qt 6.8 accepts only one platform-theme name, so if you mostly use Qt 5
applications, change that line to `qt5ct` (both `qt5ct` and `qt6ct` are
installed and both palettes are generated). The base configurations are
`.config/qt5ct/qt5ct.conf` and `.config/qt6ct/qt6ct.conf`; the palettes are
written to `style-colors.conf` next to them by `m3wal`.

## Key bindings

`$mod` is the Super/Windows key. Press `$mod+Shift+h` for a generated list.

| Binding | Action |
| --- | --- |
| `$mod+Return` | alacritty |
| `$mod+d` | rofi launcher |
| `$mod+b` | firefox-esr |
| `$mod+Shift+f` | Dolphin |
| `$mod+Shift+e` | power menu |
| `$mod+Shift+b` | wallpaper selector |
| `$mod+l` | lock screen |
| `$mod+Shift+h` | keybinding help |
| `Print` | screenshot (full) |
| `$mod+Shift+s` | screenshot (area) |
| `$mod+Shift+p` | screenshot (area to clipboard) |
| `$mod+1..0` | switch workspace |
| `$mod+Shift+1..0` | move window to workspace |
| `Ctrl+$mod+Left/Right` | previous/next workspace, looping |
| `$mod+r` | resize mode (`Escape` leaves it) |
| `$mod+Shift+c` | reload i3 |
| `$mod+Shift+r` | restart i3 |
| `$mod+f` | fullscreen |

Workspace names and dock behavior are configured in
`~/.config/i3/config-dotfiles` (`MAX_WORKSPACES`, `ICON_THEME`, `DOCK_ENABLED`,
`MAX_DOCK_APPS`). Dock entries are desktop-file IDs in
`~/.config/eww/apps.json` (Alacritty, Dolphin, Firefox ESR by default).

### Shell helpers

`y` opens [yazi](https://yazi-rs.github.io/) and, after you quit it, changes
the shell's directory to the one you were browsing:

```sh
y                 # start in the current directory
y ~/Pictures      # start somewhere else
y --help          # everything else
```

The wrapper lives in `~/.zshrc` and uses yazi's `--cwd-file`. Yazi's own
settings are in `~/.config/yazi/yazi.toml`; `show_hidden` is enabled there.

`$EDITOR` and `$VISUAL` default to vim (the Debian `vim` package is installed,
so `vi` is full vim too). `i3rc` and `m3rc` open the i3 and theme configs in it.
Set `EDITOR` in `~/.zshrc` (or an earlier profile) to override it.

## Syncing changes back

Edit files in `~/.config` as usual, then copy them into the repository:

```sh
cd ~/dotfiles-i3wm
./sync.sh
git add -A
git commit -m "describe the change"
```

`sync.sh` skips generated files (`current_wallpaper`, `current-rofi.jpg`,
`last-session`, `style-colors.conf`, `colors.scss`) and warns if a file looks
like it contains a credential.

## Troubleshooting

**The i3 session does not appear on the login screen.**
Check that `i3` is installed (`dpkg -l i3`) and that
`/usr/share/xsessions/i3.desktop` exists. Log out completely; lightdm only
re-reads sessions at startup.

**The bar/dock is missing.**
Eww is built from source. Check the build:

```sh
~/.local/bin/eww --version
eww daemon && eww open bar
eww logs
```

If `eww` is missing, rerun `./install.sh --skip-apt` (it needs `cargo`;
Debian's `rustc` 1.85 is enough).

**The Eww build fails with `error[E0282]` and `time 0.3.34`.**
Eww 0.6.0 locks `time 0.3.34`, which no longer compiles on `rustc >= 1.80`.
The installer already bumps it, but you can do it by hand:

```sh
cd ~/.cache/dotfiles-build/eww/eww-0.6.0
cargo update -p time@0.3.34 --precise 0.3.36
cargo build --locked --release -p eww --no-default-features --features x11
install -m 755 target/release/eww ~/.local/bin/eww
```

The exact version in `-p time@0.3.34` matters: the lock file also contains
`time 0.1.45` (pulled in by `chrono`), so plain `-p time` is ambiguous. The
build log is kept at `~/.cache/dotfiles-build/eww/build.log`.

**Colors look wrong or files are missing.**
Run `m3wal ~/Pictures/Wallpapers/<image>` in a terminal and read the warnings.
`matugen`, `jq` and ImageMagick (`magick`) must be in `$PATH`. The generated
files are in `~/.cache/m3-colors`.

**Qt applications are unthemed.**
Make sure `QT_QPA_PLATFORMTHEME` is set in a graphical session
(`echo $QT_QPA_PLATFORMTHEME`), then log out and back in. Qt 6.8 supports only
one value; use `qt6ct` for Dolphin or `qt5ct` for Qt 5 applications.

**Icons are missing after changing the theme.**
Install Tela (rerun `./install.sh --skip-apt --skip-theme`) or refresh the
cache with `gtk-update-icon-cache -f -t ~/.local/share/icons/Tela`.

**Two notification daemons.**
XFCE starts `xfce4-notifyd`; i3 starts `dunst`. They are separate sessions, so
only one runs at a time. If you see duplicates, check `pgrep -a notifyd` and
`pgrep -a dunst`.

**The lock screen fails or shows a blank screen.**
Use `/usr/local/bin/i3lock` (i3lock-color). `install.sh` installs the Debian
`i3lock` package as a fallback and replaces it only after the i3lock-color
build succeeds; `~/.local/bin/lock` passes the blur/clock flags.
The PAM file is installed as `/etc/pam.d/i3lock`.

**The wallpaper is missing.**
`m3wal` only calls `feh` when `$DISPLAY` is set, so run it from a terminal
inside the session, not from a TTY:

```sh
m3wal ~/Pictures/Wallpapers/celestia.jpg
```

On every i3 start `~/.config/i3/autostart.sh` replays `~/.fehbg`; when that
file does not exist yet it applies the first image in `~/Pictures/Wallpapers`
instead. A black screen after ~10 minutes idle is the `xset s 600 600` screen
blank (paired with `xss-lock`), not a missing wallpaper.

**Brightness keys do nothing.**
`brightnessctl` needs a local seat (logind). Test it directly:
`brightnessctl max`, `brightnessctl set 50%`.

**Weather shows the wrong city.**
Edit `CITY_NAME`, `LATITUDE` and `LONGITUDE` in
`~/.config/eww/scripts/weather.sh` (Open-Meteo, no API key).

**I want to go back to XFCE.**
Pick the XFCE session on the lightdm screen. Nothing in this setup removes it.

## Credits

The visual design, Eww widgets, rofi menus and wallpapers come from
[MDiaznf23/simple-autoricing-i3wm-dotfiles](https://github.com/MDiaznf23/simple-autoricing-i3wm-dotfiles).
This repository ports the setup to Debian 13, vendors the required assets,
replaces the CachyOS branding with neutral Debian artwork, and rewrites the
Python theming pipeline with matugen + `m3wal`.
