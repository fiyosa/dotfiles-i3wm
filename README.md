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
