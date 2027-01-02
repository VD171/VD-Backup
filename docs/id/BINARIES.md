<!--
  ======================================================================
   VD BACKUP  ::  root backup & restore, no grant prompt
   Full app/data backup & restore as root: KernelSU/APatch/Magisk WebUI.

   Copyright (C) 2026  VD171
   SPDX-License-Identifier: AGPL-3.0-or-later

   Free software under the GNU AGPL v3 or later. NETWORK COPYLEFT: run a
   modified version, even as a service, and you MUST offer its source.

   Site           : https://vd171.ru
   Site           : https://vd.priv8.ru
   Site           : https://vd171.github.io/VD-Modules/
   Source         : https://github.com/VD171/VD-Backup
   GitHub         : @VD171 https://github.com/VD171
   XDA-Developers : @VD171 https://xdaforums.com/m/vd171.4699873/
   XDA thread     : https://xdaforums.com/t/VD-Backup.4807267/
   Telegram       : @VD_Priv8 https://t.me/VD_Priv8
   Channel        : @Priv8_VD https://t.me/Priv8_VD
   Discord        : @VD.Priv8 https://discord.com/users/1296831918989639721
   E-mail         : vd.priv8@pm.me
  ======================================================================
-->

> **Languages:** [English](../BINARIES.md) · [العربية](../ar/BINARIES.md) · [Čeština](../cs/BINARIES.md) · [Deutsch](../de/BINARIES.md) · [Español](../es/BINARIES.md) · [فارسی](../fa/BINARIES.md) · [Français](../fr/BINARIES.md) · [हिन्दी](../hi/BINARIES.md) · Bahasa Indonesia · [Italiano](../it/BINARIES.md) · [日本語](../ja/BINARIES.md) · [한국어](../ko/BINARIES.md) · [Nederlands](../nl/BINARIES.md) · [Polski](../pl/BINARIES.md) · [Português](../pt/BINARIES.md) · [Русский](../ru/BINARIES.md) · [Svenska](../sv/BINARIES.md) · [ไทย](../th/BINARIES.md) · [Türkçe](../tr/BINARIES.md) · [Українська](../uk/BINARIES.md) · [Tiếng Việt](../vi/BINARIES.md) · [中文](../zh/BINARIES.md)

---

# Biner terpaket: asal-usul dan audit

Privasi dan keamanan bukan hal opsional di VDBackup. Alat pencadangan berjalan sebagai
root atas data paling pribadi Anda, jadi Anda harus bisa melihat persis apa yang dikirim
di dalamnya. Halaman ini mendokumentasikan setiap biner dan pustaka prabangun yang dibawa
modul, dari mana masing-masing berasal, dan bagaimana memverifikasi bahwa tidak ada hal
buram yang diselipkan.

## Prinsip

- **Tidak ada yang buram.** Setiap biner dan pustaka yang dikirim dapat dilacak ke sebuah
   upstream publik bernama, dengan versi dan SHA-256 persisnya tercatat. Tidak
  ada blob yang dipaketkan tanpa entri yang dapat Anda periksa.
- **Diambil dari upstream, tidak pernah dari sebuah perangkat.** Alat native berasal dari
  repositori paket Termux resmi (berkas `.deb` bertanda tangan di `packages.termux.dev/apt`),
  tidak pernah disalin dari sebuah Termux yang terpasang di suatu ponsel. Jika salah satu
  alat itu tidak ada, build berhenti.
  Program `lz4` adalah pengecualian, ia dikompilasi dari sumber resminya.
- **Dapat diverifikasi.** Setiap build mengambil paket upstream terkini dan mencatat versi, alamat, dan
   SHA-256 persis yang dipakainya. Ambil lagi sumber yang tercatat itu dan nilainya akan cocok, selama
   upstream masih menyediakan versi tersebut.
- **Jejak audit dikirim bersama modul.** Bukan hanya di situs web, ia ikut bepergian di
  dalam modul yang terpasang, di perangkat Anda, sehingga Anda bisa mengaudit secara luring.

## Apa yang dikirim, dan dari mana

| Artefak | Sumber | Bagaimana ia dibangun |
|---|---|---|
| `bin/<abi>/` alat native (`tar`, `zstd`, `gzip`, `jq`, `rclone`, `restic`, `rsync`, `ssh`/`sftp`, `age`, `age-keygen`, `script`, `sqlite3`, `curl`, `openssl`) + penutupan `lib/` miliknya | Repo apt **Termux** resmi (`packages.termux.dev/apt`), paket `.deb` resmi | `.github/scripts/build_bin.sh` mengunduh berkas `.deb` + dependensi transitifnya, mengekstraknya, dan menyalin biner beserta hanya pustaka bersama yang dibutuhkan masing-masing |
| `bin/<abi>/abx2xml`, `bin/<abi>/xml2abx` (fallback konverter ABX) | Rilis GitHub **rhythmcache/android-xml-converter** (`ABX_RELEASE`, ELF statis) | diunduh dari rilis yang disematkan oleh `build_bin.sh` |
| `bin/<abi>/mtproto-store` (CLI object-store Telegram) | Rilis GitHub **VictorGabriel7Dev/mtproto-store** (biner Go statis, aset per-ABI) | diunduh dari rilis terbaru (fallback yang disematkan `MTPROTO_FALLBACK` saat API tak terjangkau) oleh `build_bin.sh`, dengan entri `PROVENANCE.json` miliknya sendiri |
| `bin/<abi>/lz4` (alat kompresi lz4) | Arsip sumber resmi **lz4/lz4** (<https://github.com/lz4/lz4>), rilis 1.12.0, disematkan dengan SHA-256. Programnya berlisensi GPL-2.0-or-later, pustakanya BSD-2-Clause | dikompilasi dari sumber resmi dengan Android NDK dalam alur kerja rilis, satu berkas yang dapat dieksekusi per ABI dengan pustakanya sendiri ditautkan secara statis, dengan URL sumber dan SHA-256 arsip tercatat di `PROVENANCE.json` |
| `companion.apk` (pendamping Google Drive opsional) | **Repositori ini**, `companion/` (Gradle/Kotlin) | dibangun dari sumber oleh CI dan ditandatangani dengan kunci proyek, bukan blob prabangun |
| `vdbackup_helper.dex` (helper framework) | **Repositori ini**, `dex/src/` (Java) | dikompilasi dari sumber oleh CI dengan `javac` + `d8` |

Tiga baris pertama merupakan biner pihak ketiga prabangun, dua terakhir dibangun
dari sumber yang berada di repositori ini dan dapat dibaca serta dibangun ulang.
Baris `lz4` adalah kode pihak ketiga yang dikompilasi dari sumber resminya, bukan biner prabangun.

> **Edisi Full vs lite.** Edisi lite hanya menghilangkan `rclone` dan `restic` (dua biner terbesar) agar tetap kecil dan mengambilnya sesuai permintaan (diverifikasi dengan SHA-256) saat pertama kali Anda memakai tujuan cloud atau mode snapshot, `rsync` dan `ssh`/`sftp` tetap disertakan, dan setiap biner lain yang tercantum di atas juga hadir. Edisi Full menyertakan `rclone` (penyedia cloud) dan `restic` (snapshot) secara tertanam, sehingga tidak pernah ada yang diunduh.

## Manifes di perangkat: `PROVENANCE.json`

`build_bin.sh` menulis satu `bin/<abi>/PROVENANCE.json` per ABI. Saat pemasangan, modul
hanya menyimpan ABI perangkat Anda, jadi berkas itu tetap ada di perangkat pada
`/data/adb/modules/vdbackup/bin/<abi>/PROVENANCE.json`. Ia mencatat:

- `sources`: setiap `.deb` upstream (paket, versi, URL lengkap, SHA-256 dari `.deb`) dan
   rilis ABX (URL, SHA-256 dari arsip).
   Arsip sumber `lz4` juga dicatat (URL, SHA-256 dari arsip).
- `files`: setiap berkas yang benar-benar dikirim di bawah `bin/<abi>/` (jalur, ukuran,
  SHA-256).

Anda dapat membacanya di WebUI (tab **Tentang** menautkannya) atau melalui API agen:

```sh
sh /data/adb/modules/vdbackup/scripts/helper.sh provenance
```

## Cara memverifikasi (langkah demi langkah)

1. **Periksa berkas yang dikirim.** Hash setiap berkas di bawah `bin/<abi>/` pada perangkat
   Anda dan bandingkan dengan `files[].sha256` di `PROVENANCE.json`:
   ```sh
   cd /data/adb/modules/vdbackup/bin/<abi>
   sha256sum tar zstd jq rclone ... lib/*
   ```
2. **Periksa berkas terhadap upstream.** Untuk setiap entri `sources[]`, unduh `.deb` yang tercatat dari URL-nya, pastikan SHA-256-nya cocok dengan `deb_sha256`, ekstrak, dan
   pastikan biner/pustaka yang dikandungnya menghasilkan hash dengan nilai yang sama dengan
   yang dikirim. Berkas `.deb` di repo Termux sendiri disajikan dari repositori apt Termux
   yang bertanda tangan.
   Untuk `lz4`, entrinya menunjuk ke arsip sumber, jadi periksa SHA-256 arsip itu dan kompilasi seperti pada langkah 3.
3. **Bangun ulang dari awal.** Jalankan sendiri `.github/scripts/build_bin.sh` (hanya butuh
   `curl`, `ar`, `tar`, `xz`, `zstd`, `readelf`, ditambah Android NDK untuk mengompilasi `lz4`) dan bandingkan keluarannya dengan yang
   dikirim. Berkas yang upstream-nya sudah beralih ke versi lebih baru sejak rilis itu akan berbeda.
4. **Pendamping dan dex.** Bangun ulang `companion/` dan `dex/` dari sumber, tanda tangan
   pendamping adalah kunci proyek (SHA-256
   `F3:F8:2B:B9:2F:2C:69:A1:75:90:1D:40:BD:65:DD:A6:8F:2B:B5:88:69:77:F5:EA:8B:BA:AA:51:40:E5:25:2B`).

## Pelaporan

Jika ada berkas yang dikirim tidak cocok dengan sumber tercatatnya, perlakukan sebagai
masalah keamanan dan laporkan (lihat [SECURITY.md](SECURITY.md)). Ini persis jenis
ketidaksesuaian yang karenanya manifes ini ada untuk membuatnya terlihat.

<!-- doc-footer -->

---

> _Dokumentasi ini dibuat dengan Claude (Anthropic) dan dikelola oleh VD171. Koreksi dan perbaikan dipersilakan, lihat [CONTRIBUTING.md](CONTRIBUTING.md)._
