dotfiles-i3wm

Dotfiles i3wm untuk Debian 13 (XFCE sebagai sesi cadangan), dengan pemasangan otomatis dan tanpa Python.

Struktur repo

```
dotfiles-i3wm/
  install.sh   pemasangan paket dan penautan konfigurasi
  sync.sh      salin konfigurasi dari mesin ini ke repo
  config/      isi dari ~/.config (i3, rofi, dunst, picom, alacritty, ...)
  bin/         skrip yang ditautkan ke ~/.local/bin
```

Membuat isi repo dari mesin yang sudah berjalan

```
./sync.sh
git add -A
git commit -m "konfigurasi awal"
git push
```

Persiapan sebelum menjalankan install.sh

Debian 13 hasil instalasi baru hanya butuh empat paket agar skrip bisa dijalankan: sudo, git, curl, dan ca-certificates. Vim ikut dipasang untuk mengedit konfigurasi.

Jika sudo belum ada (terjadi bila kata sandi root diisi saat instalasi Debian), pasang lewat akun root:

```
su -
apt install sudo
usermod -aG sudo NAMA_PENGGUNA
exit
```

Logout lalu login lagi agar grup sudo aktif. Setelah itu, sebagai pengguna biasa:

```
sudo apt update
sudo apt install -y git curl ca-certificates vim
```

Syarat lain:
1. Koneksi internet aktif.
2. Jalankan sebagai pengguna biasa, bukan root. Skrip menolak berjalan sebagai root.
3. Jika WiFi butuh firmware non-free, pastikan repositori apt memuat main dan non-free-firmware.
4. Biarkan sesi XFCE terpasang sebagai cadangan bila i3 bermasalah.

Paket yang dipasang install.sh

| Kelompok | Paket |
|---|---|
| Alat dasar | git, curl, unzip, build-essential, pkg-config, rsync, jq |
| Desktop i3 | i3, i3status, i3lock, rofi, picom, feh, dunst, alacritty |
| Utilitas | maim, xclip, xdotool, brightnessctl, x11-utils, playerctl, lm-sensors, imagemagick, xsettingsd, network-manager-gnome, pavucontrol |
| File manager dan tema Qt | dolphin, kio-extras, ark, kde-cli-tools, qt5ct, qt6ct, xdg-desktop-portal-gtk |
| Font | fonts-noto-core, fonts-noto-cjk, fonts-noto-color-emoji, fonts-jetbrains-mono, fonts-firacode, fonts-dejavu, fonts-liberation, fonts-font-awesome |
| Hanya dengan --with-eww | libgtk-3-dev, libpango1.0-dev, libgdk-pixbuf-2.0-dev, libdbusmenu-gtk3-dev, libcairo2-dev, libglib2.0-dev |

Opsi --with-eww dan --with-matugen juga memasang Rust lewat rustup bila cargo belum ada. Ubah daftar paket di BASE_PKGS dan EXTRA_PKGS pada install.sh sesuai kebutuhan.

Memasang di mesin baru

```
git clone https://github.com/fiyosa/dotfiles-i3wm.git ~/dotfiles-i3wm
cd ~/dotfiles-i3wm
./install.sh --dry-run
./install.sh --with-nerdfonts --with-matugen
```

Opsi

```
--with-eww        kompilasi Eww (bar widget, prosesnya lama)
--with-matugen    pasang matugen (tema warna dari wallpaper)
--with-nerdfonts  unduh JetBrainsMono Nerd Font
--dry-run         tampilkan perintah tanpa menjalankannya
```

Cara kerja

1. install.sh memasang paket apt. Jika pemasangan sekaligus gagal, paket dipasang satu per satu dan yang gagal dilaporkan.
2. Isi config/ ditautkan ke ~/.config. Konfigurasi lama dipindah ke ~/.dotfiles-backup/waktu.
3. Dolphin dijadikan pembuka folder bawaan dan tema Qt diatur lewat ~/.xprofile.
4. Skrip aman dijalankan ulang. Tautan yang sudah benar dilewati.
