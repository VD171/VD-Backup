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

> **Languages:** [English](../USER-GUIDE.md) · [العربية](../ar/USER-GUIDE.md) · [Čeština](../cs/USER-GUIDE.md) · [Deutsch](../de/USER-GUIDE.md) · [Español](../es/USER-GUIDE.md) · [فارسی](../fa/USER-GUIDE.md) · [Français](../fr/USER-GUIDE.md) · [हिन्दी](../hi/USER-GUIDE.md) · Bahasa Indonesia · [Italiano](../it/USER-GUIDE.md) · [日本語](../ja/USER-GUIDE.md) · [한국어](../ko/USER-GUIDE.md) · [Nederlands](../nl/USER-GUIDE.md) · [Polski](../pl/USER-GUIDE.md) · [Português](../pt/USER-GUIDE.md) · [Русский](../ru/USER-GUIDE.md) · [Svenska](../sv/USER-GUIDE.md) · [ไทย](../th/USER-GUIDE.md) · [Türkçe](../tr/USER-GUIDE.md) · [Українська](../uk/USER-GUIDE.md) · [Tiếng Việt](../vi/USER-GUIDE.md) · [中文](../zh/USER-GUIDE.md)

---

# Panduan pengguna VDBackup

Panduan lengkap dan ramah tentang VDBackup, dari memasang modul hingga membuat
backup pertama Anda, merestorenya, mengirimnya ke cloud, menjadwalkannya, dan membukanya
di PC bertahun-tahun kemudian. Jika Anda pernah memakai Swift Backup, Neo-Backup atau
Android-DataBackup sebelumnya, ini akan terasa familier, hanya saja semuanya terjadi di satu
tempat, tanpa ada yang perlu "diizinkan".

## Daftar isi

- [1. Apa itu VDBackup](#1-apa-itu-vdbackup)
- [2. Persyaratan](#2-persyaratan)
- [3. Pasang dan jalankan pertama kali](#3-pasang-dan-jalankan-pertama-kali)
- [4. Tur WebUI](#4-tur-webui)
- [5. Membuat backup](#5-membuat-backup)
  - [5.1 Memilih apa yang dibackup](#51-memilih-apa-yang-dibackup)
  - [5.2 Mode backup: Penuh, Snapshot, Cermin, Diferensial](#52-mode-backup-penuh-snapshot-cermin-diferensial)
  - [5.3 Kompresi](#53-kompresi)
  - [5.4 Enkripsi](#54-enkripsi)
  - [5.5 Verifikasi setelah pencadangan dan uji coba](#55-verifikasi-setelah-pencadangan-dan-uji-coba)
  - [5.6 Backup khusus (pesan, log panggilan, Wi-Fi, Bluetooth, kalender, wallpaper, DNS, pengaturan sistem)](#56-backup-khusus-pesan-log-panggilan-wi-fi-bluetooth-kalender-wallpaper-dns-pengaturan-sistem)
  - [5.7 Backup folder dan file mandiri](#57-backup-folder-dan-file-mandiri)
  - [5.8 File sistem (/data/adb)](#58-file-sistem-dataadb)
  - [5.9 Rahasia aplikasi yang terikat ke perangkat (KeyStore)](#59-rahasia-aplikasi-yang-terikat-ke-perangkat-keystore)
  - [5.10 Brankas KeyStore (lanjutan)](#510-brankas-keystore-lanjutan)
  - [5.11 Memeriksa backup tersimpan dari kerusakan (integrity sweep)](#511-memeriksa-backup-tersimpan-dari-kerusakan-integrity-sweep)
  - [5.12 Mengimpor data khusus ke perangkat lain](#512-mengimpor-data-khusus-ke-perangkat-lain)
- [6. Merestore backup](#6-merestore-backup)
- [7. Tujuan: lokal dan remote](#7-tujuan-lokal-dan-remote)
  - [7.1 Mencadangkan pengaturan Anda](#71-mencadangkan-pengaturan-anda)
- [8. Penjadwalan dan retensi](#8-penjadwalan-dan-retensi)
- [9. Migrasi masuk: mengimpor Neo-Backup dan Android-DataBackup](#9-migrasi-masuk-mengimpor-neo-backup-dan-android-databackup)
- [10. SSAID (ANDROID_ID perangkat)](#10-ssaid-android_id-perangkat)
- [11. Portabilitas: membuka backup di PC](#11-portabilitas-membuka-backup-di-pc)
- [12. Mengendalikan VDBackup dari asisten AI](#12-mengendalikan-vdbackup-dari-asisten-ai)
- [13. Pemecahan masalah dan FAQ](#13-pemecahan-masalah-dan-faq)
- [14. Menghapus instalasi](#14-menghapus-instalasi)

---

## 1. Apa itu VDBackup

VDBackup adalah modul root dengan WebUI bawaan yang membackup dan merestore aplikasi
dan datanya. Ia dirancang sebagai penerus terbuka dan root-native dari Swift Backup,
Neo-Backup dan Android-DataBackup: ia bertujuan melakukan gabungan dari apa yang alat-alat itu lakukan, dalam
satu tempat, dan ia bahkan bisa mengimpor backup Neo-Backup dan
Android-DataBackup yang sudah ada sehingga Anda bisa pindah tanpa kehilangan apa pun.

Perbedaan utama dari aplikasi backup biasa: VDBackup berjalan **sepenuhnya dari WebUI
manajer root Anda**, dan modulnya sudah root. Tidak ada aplikasi pendamping untuk
dipasang bagi fitur inti, tidak ada prompt "grant su" untuk disetujui, dan tidak ada yang perlu dialihkan
ke aktif. Anda membuka WebUI, memilih apa yang dibackup, dan menjalankannya.

Semua yang dihasilkan VDBackup memakai **format standar** (tar, gzip, zstd, lz4, age,
restic), jadi backup Anda tidak pernah terkunci pada modul dan tidak pernah terikat pada
perangkat spesifik Anda. Lihat [bagian 11](#11-portabilitas-membuka-backup-di-pc).

## Tangkapan layar

| Beranda | Aplikasi | Jadwal |
|:---:|:---:|:---:|
| ![Beranda](../screenshots/id/home-dark.png) | ![Aplikasi](../screenshots/id/apps-dark.png) | ![Jadwal](../screenshots/id/schedule-dark.png) |
| **Tujuan** | **Pengaturan** | **Log aktivitas** |
| ![Tujuan](../screenshots/id/destinations-dark.png) | ![Pengaturan](../screenshots/id/settings-dark.png) | ![Log aktivitas](../screenshots/id/activitylog-dark.png) |

## 2. Persyaratan

- **Perangkat Android yang di-root** yang dikelola oleh **KernelSU**, **APatch** atau **Magisk**.
  VDBackup dipasang sebagai modul dari manajer tersebut.
- **Android 8.0 atau lebih baru.**
- Penyimpanan kosong yang cukup untuk backup Anda (backup lokal berada di `/sdcard/VDBackup`,
  lihat [bagian 3](#3-pasang-dan-jalankan-pertama-kali)).
- Tidak ada yang lain. Modul membundel biner yang dibutuhkannya (tar, zstd, age, rclone, rsync,
  ssh, restic, dan beberapa lagi, edisi **lite** mengambil rclone dan restic saat pertama kali dipakai), jadi
  **backup dan restore lokal bekerja sepenuhnya offline**.

Beberapa ekstra yang halus (AppOps, SSAID, beberapa bit sistem berhak istimewa) bergantung pada
framework Android, modul menangani ini secara internal, dengan fallback plain-shell,
dan mereka merosot dengan mulus saat tidak tersedia di perangkat Anda.

## 3. Pasang dan jalankan pertama kali

1. Unduh zip rilis terbaru (`VD-Backup-<ver>-<edition>.zip`, lihat di bawah yang mana).
2. Di manajer KernelSU / APatch / Magisk Anda, flash zip modul seperti modul
   lainnya.
3. Ia langsung bisa dipakai, **tidak perlu reboot**. (Hanya sebagian restore yang memintanya,
   seperti SSAID, data khusus, dan brankas KeyStore, dan tiap bagian menyebutkannya.)
4. Buka **WebUI** modul dari manajer. Itulah seluruh antarmukanya.

**Edisi mana yang diunduh.** Setiap rilis hadir sebagai beberapa edisi zip yang bisa di-flash, jadi Anda hanya mengunduh yang Anda butuhkan. Pilih salah satu:

- **`VD-Backup-<ver>-universal-full.zip`**: setiap arsitektur CPU dan setiap biner tertanam, termasuk `rclone` (penyedia cloud: Google Drive, S3 dan 70+ backend rclone lainnya) dan `restic` (snapshot terdeduplikasi). Sepenuhnya offline, tidak pernah ada yang diunduh. Berfungsi di perangkat mana pun. Unduhan terbesar.
- **`VD-Backup-<ver>-universal-lite.zip`**: setiap arsitektur, tetapi **tanpa** dua biner terbesar (`rclone` dan `restic`). Zip terkecil yang berfungsi di perangkat apa pun, tetap bisa backup lokal dan **Cermin** lokal tanpa unduhan, dengan enkripsi portabel `age`. Pertama kali Anda memakai tujuan cloud (`rclone`) atau mode snapshot (`restic`), WebUI menawarkan untuk mengunduh addon kecil per-arsitektur itu sekali (diverifikasi dengan SHA-256) lalu menyimpannya di cache. Setelah itu fitur-fitur tersebut pun berfungsi.
- **`VD-Backup-<ver>-<abi>-full.zip`** (salah satu dari `arm64-v8a`, `armeabi-v7a`, `x86`, `x86_64`), satu arsitektur dengan setiap biner tertanam (fitur yang sama dengan `universal-full` tetapi hanya untuk arsitektur perangkat Anda, jadi jauh lebih kecil). Di ponsel ARM, inilah unduhan terkecil dari semuanya.

Jika Anda tahu arsitektur perangkat Anda dan ingin semuanya tertanam, pilih **`<abi>-full`** yang cocok (kebanyakan ponsel adalah **`arm64-v8a`**). Jika Anda ingin satu zip yang berfungsi di perangkat apa pun dan tidak keberatan dengan satu kali unduhan terverifikasi SHA-256 saat pertama kali memakai penyedia cloud (`rclone`) atau snapshot (`restic`), pilih **`universal-lite`**. Jika Anda ingin semuanya tertanam tanpa unduhan apa pun (offline / pemulihan) dan tidak yakin dengan arsitekturnya, pilih edisi **full**. Saat dipasang, modul hanya menyimpan arsitektur perangkat Anda terlepas dari edisi yang Anda flash.

Pada jalankan pertama modul menanamkan konfigurasi default (hanya jika belum ada), jadi
pengaturan Anda terjaga melintasi pembaruan modul.

**Di mana state berada.** Data kerja VDBackup (konfigurasi Anda, pekerjaan terjadwal, tujuan tersimpan,
log dan jejak audit, serta area staging) berada di bawah:

```
/data/adb/vdbackup/
```

Kata sandi, frasa sandi, info masuk cloud, dan kunci perangkat disimpan terpisah, di
`/data/misc_ce/0/vdbackup`, yang tetap terkunci sampai Anda membuka kunci perangkat untuk pertama kali
setelah reboot.

**Di mana backup berada.** Backup itu sendiri ditulis ke penyimpanan yang terlihat pengguna dan
terenkripsi-kredensial (sehingga hanya dapat dibaca setelah Anda membuka kunci perangkat, dan mereka
bertahan meski modul dihapus), satu folder per pengguna Android:

```
/sdcard/VDBackup/            (= /data/media/<user>/VDBackup)
```

Ingat ini karena dua alasan: backup memakan ruang di bawah `/sdcard/VDBackup`, dan
`/data/adb/vdbackup/logs/` adalah tempat Anda melihat jika ada yang salah.

## 4. Tur WebUI

WebUI diatur dalam beberapa tab:

- **Aplikasi**: dibuka dengan ringkasan backup Anda (aplikasi, backup, folder, dan pekerjaan terjadwal) dan bilah
  penyimpanan yang menunjukkan berapa ruang yang dipakainya dibanding ruang bebas. Di bawahnya ada daftar aplikasi
  terpasang (pengguna dan sistem), masing-masing ditampilkan dengan nama
  aslinya, nama package-nya, dan ikonnya (ikon dimuat secara malas dan di-cache, jadi daftar
  tetap responsif). Tombol pada baris membackup aplikasi, menekan baris membuka riwayat
  backup aplikasi itu, tempat Anda bisa merestore backup sebelumnya mana pun. Anda bisa memfilter
  daftar menurut **status backup**, belum dibackup, sudah dibackup, atau diperbarui sejak backup
  terakhirnya, dan setiap baris membawa sebuah badge kecil untuk statusnya, sehingga aplikasi yang
  masih butuh backup, atau yang baru setelah pembaruan, mudah ditemukan.
  **Pilih** membackup beberapa aplikasi sekaligus.
- **Cadangan**: backup yang sudah Anda miliki, masing-masing menampilkan nama aplikasi di satu baris dan
  package di baris berikutnya. Ketuk sebuah backup untuk melihat detail lengkapnya (versi, tanggal, ukuran,
  item yang disertakan, jumlah izin, dan perangkat asalnya). Di sinilah juga Anda
  merestore, menjalankan restore-test, menghapus backup, atau mengimpor backup dari Neo-Backup atau
  Android-DataBackup. Anda juga bisa memberi backup nama dan tag lalu mencari dengannya, dan **Sematkan** salah satunya
  agar retensi keep-N tidak pernah menghapusnya.
- **Tujuan**: kelola ke mana backup pergi: penyimpanan lokal plus tujuan remote mana pun
  yang Anda tambahkan (lihat [bagian 7](#7-tujuan-lokal-dan-remote)). Anda bisa
  menguji sebuah tujuan di sini sebelum mengandalkannya.
- **Pengaturan**: pemilih tema (Sistem, Gelap, atau Terang), pemilih warna aksen (preset, warna kustom,
  atau reset), dan pemilih bahasa (antarmuka ditampilkan dari kanan ke kiri untuk bahasa Arab dan Persia), penggeser skala antarmuka yang Anda seret untuk mengubah skala
  seluruh antarmuka (header, konten, dan navigasi bawah bersama-sama) dari 85% hingga 120% (100% adalah default), untuk layar dengan kepadatan piksel berbeda,
  default untuk pekerjaan
  baru (kompresi default, verify aktif/mati, enkripsi default), kebijakan jaringan untuk
  transfer cloud (lihat [bagian 7](#7-tujuan-lokal-dan-remote)), pencadangan otomatis dan daftar aplikasi
  yang dikecualikan, opsi sumber pemasangan, frasa sandi bawaan, praset, pemeriksaan kerusakan pada cadangan, ekspor pengaturan, dan setel ulang. Pengaturan aktif/mati memakai sakelar bergaya Android.
- **Jadwal**: pekerjaan terjadwal Anda, formulir untuk menambahkannya, dan log aktivitas (lihat
  [bagian 8](#8-penjadwalan-dan-retensi)).
- **Pembaruan**: pembaru milik modul beserta opsinya, ditambah **Periksa pembaruan**, yang melaporkan apakah versi yang
  lebih baru telah dirilis. Pembaru hanya mengunduh file yang berubah dan menerapkannya tanpa flash. Ia berjalan sendiri
  saat boot dan saat WebUI dibuka, dan Anda bisa mematikan keduanya di sini. Mem-flash zip yang lebih baru di manajer
  root Anda juga bisa.
- **Tentang**: versi, tautan, modul VD terkait (See also), dan manifest audit biner yang dibundel.

Aplikasi juga memeriksa sendiri versi yang lebih baru setiap kali Anda membukanya (paling banyak sekali per jam) dan menampilkan banner pembaruan di tab **Pembaruan** hanya ketika ada, tetap diam jika sudah terbaru atau luring.

Konfirmasi dan pesan memakai dialog dalam-aplikasi (bukan pop-up sistem lama), dan sebuah
restore atau impor meminta Anda mengakui bahwa ia menimpa data aplikasi saat ini sebelum
melanjutkan.

Backup dan restore berjalan **terlepas** sebagai proses root latar belakang. Anda bisa menutup
WebUI, atau bahkan menutup manajer root, dan operasi tetap berjalan. Saat Anda kembali,
WebUI reattach dan menampilkan kemajuan live dengan label fase terlokalisasi. Untuk sebuah
pekerjaan yang sedang berjalan, kartu kemajuan juga menampilkan kecepatan transfer live dan
perkiraan waktu tersisa, plus penghitung item (misalnya "12 dari 40") dengan nama item saat ini. Pada
ROM yang menampilkan notifikasi shell, Anda juga mendapat notifikasi Android saat sebuah pekerjaan
mulai dan selesai, bagaimanapun kartu kemajuan dalam-aplikasi adalah indikator yang andal.

## 5. Membuat backup

Alur dasar: buka **Aplikasi**, pilih sebuah aplikasi, pilih apa yang disertakan, pilih mode,
setel kompresi dan (opsional) enkripsi, lalu jalankan. Kemajuan muncul live dan sebuah
notifikasi memberi tahu Anda saat selesai.

Saat pencadangan atau pemulihan sedang berjalan, kartu kemajuannya punya tombol **Batal**. Membatalkan pencadangan akan menghentikannya dan menghapus salinan sebagian apa pun yang sudah dimulainya, jadi tidak ada yang tertulis separuh yang tertinggal. Membatalkan pemulihan juga menghentikannya, tetapi aplikasi mungkin tertinggal dalam keadaan dipulihkan sebagian, jadi VDBackup memperingatkan Anda terlebih dahulu, jalankan pemulihan lagi untuk menyelesaikannya. Bagaimanapun, operasi itu kemudian dilaporkan sebagai dibatalkan, tidak pernah dibiarkan menggantung.

Pada dialog pencadangan Anda juga bisa memilih **tujuan** cadangan ini, penyimpanan lokal atau tujuan cloud/jarak jauh mana pun yang Anda tambahkan, tanpa mengubah tujuan default di Pengaturan terlebih dahulu.

VDBackup menjalankan dua pengaman otomatis selama pencadangan, keduanya aktif secara default di Pengaturan. **"Jeda untuk mendingin saat perangkat panas"** memberi napas pada tugas yang panjang, dan menunggu perangkat mendingin jika benar-benar panas, jadi pencadangan besar tidak pernah membuat ponsel kepanasan, hanya temponya yang berubah, bukan fidelitasnya. **"Periksa ruang kosong sebelum pencadangan batch"** memperkirakan kebutuhan pencadangan banyak aplikasi dan berhenti di awal, bukan di tengah jalan, jika penyimpanan tidak akan muat.

Beberapa sakelar lagi di Pengaturan mengatur cara pencadangan berjalan. **"Sertakan cache aplikasi dalam cadangan"** mati secara default, karena cache dibuat ulang oleh aplikasi dan hanya memperbesar cadangan. **"Batas waktu per aplikasi dalam satu batch (detik)"** melewati aplikasi yang terlalu lama agar sisa batch tetap berjalan (default 1800, 0 mematikannya). **"Buka kembali aplikasi setelah pencadangan"** menjalankan aplikasi lagi setelah pencadangan tunggal jika sebelumnya sedang berjalan.

### 5.1 Memilih apa yang dibackup

Untuk setiap aplikasi Anda bisa menyertakan kombinasi mana pun dari item berikut:

| Item | Apa itu |
|------|-----------|
| **APK** | Aplikasi terpasang itu sendiri (APK base + APK split mana pun). |
| **data** | Data pribadi aplikasi (`/data/data`). Ini adalah "data aplikasi" yang biasa. |
| **device-protected data** | Penyimpanan direct-boot / device-protected (`/data/user_de`). Beberapa aplikasi menyimpan pengaturan di sini. |
| **external** | Data eksternal aplikasi di bawah `Android/data`. |
| **OBB** | File ekspansi OBB aplikasi (`Android/obb`), dipakai oleh beberapa gim. |
| **media** | Media aplikasi di bawah `Android/media`. |

Default yang baik untuk "backup aplikasi ini sepenuhnya" adalah menyertakan semuanya. Jika Anda
hanya ingin datanya (misalnya untuk memindahkan save gim), Anda bisa membatalkan pilihan APK dan
item OBB/media yang besar.

VDBackup juga melestarikan hal-hal yang membuat restore menjadi setia: konteks SELinux,
kepemilikan uid/gid, mode file, atribut diperluas (xattr) dan kapabilitas.

Beberapa ROM memungkinkan Anda memblokir jaringan untuk satu aplikasi. **Sertakan kebijakan jaringan per aplikasi** di
Pengaturan membackup pilihan itu dan menerapkannya lagi saat restore. Ini opsional dan mati secara default, seperti
SSAID.

### 5.2 Mode backup: Penuh, Snapshot, Cermin, Diferensial

VDBackup menawarkan empat mode. WebUI memilih **Penuh** terlebih dahulu, yang merupakan pilihan tepat
untuk kebanyakan orang.

- **Penuh**: backup yang lengkap, mandiri, dan portabel yang ditulis sebagai `tar.zst` (atau
  kompresi pilihan Anda). Setiap jalankan menghasilkan backup berdiri sendiri yang bisa Anda salin
  ke mana saja dan buka di PC. Terbaik untuk: snapshot aplikasi yang bersih dan portabel yang bisa Anda
  arsipkan dan pindahkan. Ini adalah default dan opsi paling portabel.
- **Snapshot**: inkremental dan berversi, didukung oleh `restic`. Setiap jalankan menambah
  snapshot titik-waktu baru ke sebuah repositori, menyimpan hanya apa yang berubah dan
  men-dedup melintasi snapshot. Terbaik untuk: menyimpan riwayat berjalan sebuah aplikasi
  tanpa membayar ukuran penuh pada setiap jalankan.
- **Cermin**: sinkronisasi 1:1 dari data live ke tujuan, didukung oleh
  `rclone`/`rsync`. Ia menjaga tujuan identik dengan apa yang ada di perangkat saat
  ini (file yang berubah disalin, file yang dihapus dihapus di tujuan). Terbaik
  untuk: salinan cepat yang selalu-terkini, misalnya ke remote cloud. Perhatikan bahwa APK
  tetap disimpan terkompresi bahkan dalam mirror, tidak pernah mentah. Cermin **tidak dienkripsi**, berkasnya tetap dapat
  dibaca di tujuan, jadi saat enkripsi aktif, mode ini ditolak dan tidak ditulis.
- **Diferensial**: hanya yang berubah sejak backup **Penuh** lokal terakhir, ditulis
  sebagai `tar` inkremental standar, dikompresi seperti Penuh, yang terbuka di PC tanpa restic. Sebuah restore meletakkan Penuh basis
  terlebih dahulu, lalu menerapkan diferensial di atasnya. Terbaik untuk: top-up yang cepat dan
  kecil di antara backup Penuh. Tersedia untuk backup lokal yang tidak terenkripsi (ia
  membutuhkan Penuh basis dan indeks perubahannya hadir).

### 5.3 Kompresi

Anda bisa memilih kompresi untuk backup Penuh:

- **tidak ada**: tanpa kompresi (tercepat, terbesar).
- **lz4**: sangat cepat, kompresi ringan.
- **zstd**: default, keseimbangan kuat antara kecepatan dan rasio. Anda juga bisa memilih
  level (misalnya level lebih tinggi untuk file lebih kecil).
- **gzip**: **"mode kompatibilitas"**. gzip terbuka dengan alat bawaan di
  praktis komputer mana pun dan di sebagian besar pengelola file, tanpa tambahan untuk dipasang.
  Pilih ini saat Anda paling peduli tentang kemampuan membuka arsip di mana saja.

Jika Anda tidak memilih, VDBackup memakai default yang dikonfigurasi (zstd pada level yang wajar).

### 5.4 Enkripsi

Enkripsi bersifat **opsional** dan portabel. VDBackup mengenkripsi dengan **age** memakai
passphrase (scrypt), yang dipilih khusus demi portabilitas: alat
`age` standar mana pun di sistem operasi mana pun bisa mendekripsi backup Anda cukup dengan passphrase.
Enkripsi **tidak pernah** terikat pada kunci perangkat keras perangkat Anda, jadi backup terenkripsi
direstore di perangkat lain dan terbuka di PC.

Ketika sebuah backup terenkripsi, **metadata-nya juga tersegel**, izin, label aplikasi,
ukuran file dan daftar file semuanya terenkripsi, jadi siapa pun yang hanya memperoleh
filenya (salinan cloud, kartu SD yang dicabut) tidak belajar apa pun darinya. WebUI tetap
mendaftar backup terenkripsi Anda seketika, karena sebuah stub daftar kecil disimpan
terenkripsi ke kunci khusus-perangkat, dan sebuah backup yang dipindahkan ke perangkat lain
tetap bisa didaftar di sana begitu Anda memasukkan passphrase-nya. Hanya nama package
aplikasi yang tetap terlihat di nama folder, jadi backup tetap portabel dan mudah dikelola.

Untuk memakai enkripsi, aktifkan **Enkripsi data** di Pengaturan dan masukkan passphrase saat Anda membackup. Jika tidak
ingin mengetiknya setiap kali, simpan **Frasa sandi bawaan** di Pengaturan, dan sebuah aplikasi bisa punya passphrase
sendiri sebagai gantinya (**Item dan tag per aplikasi**). Jika enkripsi aktif dan tidak ada passphrase yang tersedia,
atau modenya tidak bisa dienkripsi (Cermin dan Diferensial), backup berhenti dengan error. Ia tidak pernah ditulis tanpa enkripsi. Passphrase itulah yang melindungi
backup, jadi pilih yang kuat, tidak ada kunci perangkat keras dan tidak ada backdoor pemulihan.
Saat membuat cadangan, frasa ini diketik dua kali agar salah ketik tidak membuat Anda terkunci.

**Aturan APK (penting):**

- **APK selalu disimpan terkompresi**, tidak pernah mentah, untuk menghemat ruang.
- **APK tidak dienkripsi secara default**, karena APK aplikasi adalah konten publik.
- Enkripsi APK dan enkripsi data adalah **sakelar independen**. Mengaktifkan enkripsi data
  **tidak** mengenkripsi APK. Jika Anda secara khusus ingin APK juga dienkripsi,
  aktifkan sakelar enkripsi-APK secara eksplisit.

### 5.5 Verifikasi setelah pencadangan dan uji coba

Dua opsi keamanan membantu Anda memercayai sebuah backup sebelum mengandalkannya:

- **Verifikasi setelah pencadangan**: setelah menulis, VDBackup me-rehash setiap arsip data dan memeriksanya terhadap
  manifest. Ini **aktif secara default untuk backup Penuh**. Jika sebuah file tidak cocok,
  pekerjaan gagal dengan error yang jelas alih-alih meninggalkan Anda dengan backup yang
  rusak secara diam-diam.
- **Uji coba (hanya perkiraan)**: merencanakan pekerjaan dan melaporkan ukuran yang akan dihasilkannya **tanpa menulis
  apa pun**. Gunakan untuk memperkirakan ruang atau memeriksa pilihan item Anda sebelum menjalankan
  yang sebenarnya.

Ketika sebuah backup Penuh menuju remote **rclone**, VDBackup menambahkan dua pengaman lagi. Ia menjalankan
langkah **terverifikasi-checksum** terakhir yang memeriksa ulang salinan yang diunggah terhadap aslinya
di remote, dan menggagalkan pekerjaan (alih-alih meninggalkan salinan rusak di cloud) jika keduanya tidak
cocok. Dan sebelum unggahan Penuh, ia memeriksa **ruang bebas** remote dan berhenti lebih awal dengan error
**"ruang tidak cukup"** yang jelas jika backup tidak akan muat, alih-alih memenuhi remote dan gagal di
tengah jalan. (Sebuah pemeriksaan dilewati bila remote tidak melaporkan ruang bebasnya atau tidak punya
jenis checksum yang sama. Pencadangannya sendiri tetap berjalan.)

### 5.6 Backup khusus (pesan, log panggilan, Wi-Fi, Bluetooth, kalender, wallpaper, DNS, pengaturan sistem)

Di bawah daftar aplikasi pada tab **Cadangan**, **Cadangan khusus** mencakup data sistem-wide
yang tidak terikat pada satu aplikasi. Pilih kategorinya dan backup, mereka diarsipkan
dengan pelestarian SELinux/xattr yang sama dan enkripsi opsional seperti backup aplikasi. Pemilih **Tujuan**
di sana menentukan ke mana backup ditulis dan mana yang ditampilkan daftar: penyimpanan internal, atau folder lokal yang
Anda tambahkan di tab Tujuan, seperti yang ada di kartu SD. Kartunya harus terpasang, dan tujuan cloud tidak tersedia
untuk cadangan khusus. Kategorinya adalah:

| Kategori | Apa itu |
|----------|-----------|
| **Pesan (SMS/MMS)** | Pesan teks Anda. |
| **Obrolan RCS (Google Messages)** | Obrolan RCS Anda dari Google Messages, sebagai salinan mentah (dipulihkan di perangkat yang sama) plus ekspor yang bisa dibaca. |
| **Kontak dan log panggilan** | Kontak dan riwayat panggilan Anda. |
| **Jaringan Wi-Fi** | Jaringan Wi-Fi tersimpan Anda. |
| **Bluetooth** | Pemasangan Bluetooth Anda. |
| **Kalender** | Provider kalender (app dan data). Sebuah **`calendar.json` portabel** juga ditulis, sehingga acara Anda dapat dibaca di PC tanpa modul. |
| **Wallpaper** | Wallpaper beranda dan layar-kunci Anda plus `wallpaper_info.xml`, disimpan sebagai gambar mentah. |
| **DNS** | Mode DNS privat dan server Anda. |
| **Pengaturan sistem** | Dump lengkap pengaturan system, global, dan secure perangkat. |

Untuk pesan, log panggilan, kontak, dan kalender, sebuah **salinan portabel** (JSON yang dapat dibuka) juga
ditulis, sehingga Anda punya salinan lintas-perangkat yang bisa dibaca di PC tanpa modul.

**Pengaturan sistem bersifat opt-in dan menimpa pengaturan perangkat Anda saat restore.** Sama seperti
SSAID (lihat [bagian 10](#10-ssaid-android_id-perangkat)), kategori **Pengaturan sistem** adalah yang paling sensitif:
merestorenya menimpa pengaturan di seluruh perangkat Anda, jadi ia mati kecuali Anda sengaja memilihnya,
meminta Anda mengakui terlebih dahulu, dan ditulis ke log aktivitas.
Yang menjadi milik perangkat itu sendiri tidak pernah ditulis: ID-nya, debugging USB, pemverifikasi aplikasi, dan status penyiapan awal.

Merestore backup khusus menimpa data sistem yang live dan butuh reboot, jadi ia dibatasi di balik
pemberitahuan yang menonjol dan andal pada perangkat dan ROM yang sama. Restore bersifat **idempoten**:
kategori mentah (pesan, kontak, Wi-Fi, Bluetooth, kalender) direstore dengan **mengganti** data alih-alih
menggabungkannya, jadi merestore backup yang sama dua kali tidak pernah membuat duplikat, dan DNS serta
pengaturan sistem cukup diterapkan ulang.

### 5.7 Backup folder dan file mandiri

Kadang Anda ingin membackup folder atau file biasa yang bukan aplikasi, sebuah folder kamera,
sebuah direktori dokumen, satu basis data. VDBackup dapat membackup **sembarang path absolut** di penyimpanan bersama, di kartu SD atau drive USB, atau di bawah `/data`, dengan format portabel yang sama seperti backup aplikasi:
sebuah arsip `tar.zst` plus sebuah `manifest.json`, disegel SHA-256, dengan catatan RECOVERY saat Anda
mengenkripsinya. Backup path ini disimpan terpisah, di bawah folder `.paths` di direktori backups Anda.

- **Pilih sebuah path dan backup.** Sumbernya harus sebuah path absolut di bawah salah satu lokasi
  yang diizinkan (`/storage/emulated`, `/data/media`, `/sdcard`, `/data`, atau kartu SD atau drive USB yang ter-mount). Path yang mencoba keluar
  dengan `..` ditolak. Begitu juga path yang nantinya tidak bisa direstore: seluruh root penyimpanan, atau
  apa pun di bawah `/data/adb` (untuk itu, gunakan [File sistem](#58-file-sistem-dataadb)).
- **Merestore menulis kembali ke lokasi asli**, jadi, seperti restore mana pun, ia merusak dan meminta
  Anda **mengonfirmasi** sebelum menimpa apa pun.
- Seperti backup aplikasi, backup dan restore path berjalan **terlepas** dengan kemajuan live, memakai
  kompresi pilihan Anda, dan dapat dienkripsi dengan passphrase.

### 5.8 File sistem (`/data/adb`)

`/data/adb` adalah tempat manajer root Anda menyimpan modul yang terpasang, data dan
konfigurasinya, lingkungan root itu sendiri. VDBackup dapat membackupnya, seluruhnya atau
sebagian, sehingga Anda dapat membawa setup root Anda melintasi wipe atau penggantian ROM.

- **Total atau selektif.** Backup seluruh `/data/adb`, atau buka pohon file dan pilih persis
  folder dan file yang Anda inginkan, folder yang tercentang separuh hanya menyertakan anak yang
  Anda centang.
- **Semuanya tetap di tangan Anda.** Pohon ini netral, tidak ada yang dipilih sebelumnya atau
  disembunyikan, kecuali file kerja milik VDBackup sendiri, yang jika tidak hanya akan membackup
  dirinya sendiri. Kompresi dan enkripsi adalah opsi portabel yang sama seperti backup lainnya.
- **Restore menjaga root tetap bekerja.** Setiap file ditulis kembali dengan pemilik, grup, mode,
  dan konteks SELinux aslinya, satu file pada satu waktu, di atas pohon yang hidup (tidak pernah
  wipe menyeluruh), sehingga konteks yang berbeda-beda di bawah `/data/adb` dipertahankan dan
  manajer root Anda tetap boot.
- **Lanjutan.** Ini menyentuh lingkungan root secara langsung. Merestore bersifat merusak dan
  meminta Anda mengonfirmasi, restore selektif hanya menulis kembali path yang Anda pilih. Sebelum
  menimpa apa pun, VDBackup mengambil snapshot rollback persis dari path yang akan disentuhnya,
  disimpan di luar `/data/adb`, sehingga restore dapat dibatalkan, dan jika snapshot itu tidak dapat
  diambil restore berhenti alih-alih menimpa secara tak terpulihkan.
  Jika cadangan dienkripsi, snapshot rollback dienkripsi dengan frasa sandi yang sama.

### 5.9 Rahasia aplikasi yang terikat ke perangkat (KeyStore)

Beberapa aplikasi menyimpan data mereka yang paling sensitif, login, token, kunci sesi, di balik sebuah
kunci **Android KeyStore**, dan beberapa menyimpan **akun** di daftar milik Android sendiri. Keduanya berada
**di luar folder data aplikasi**. **Backup terenkripsi** dan **Snapshot** juga membawanya, dan restore
mengembalikannya tanpa reboot. Setiap kunci lalu dicoba satu kali, seperti cara aplikasi itu sendiri
memakainya, jadi hasil yang Anda lihat sudah terbukti, bukan dugaan.

Yang tidak dapat dikembalikan oleh restore:

- **Kunci di perangkat lain.** Kunci yang dibuat oleh perangkat keras aman hanya berfungsi di perangkat yang
  membuatnya. VDBackup menghapus kunci yang tidak berfungsi agar aplikasi membuat yang baru, dan memberi
  tahu bahwa **Anda mungkin perlu masuk lagi**.
- **Kunci yang terikat ke kunci layar**, setelah perangkat diformat.
- **Backup tanpa enkripsi, dan Cermin.** Kunci dan kata sandi akun tidak pernah ditulis sebagai teks biasa.
  Aktifkan enkripsi untuk menyertakannya.
- **Layanan milik Google sendiri.** Kunci dan akunnya terkait dengan pendaftaran perangkat.

VDBackup menandai aplikasi yang menyimpan rahasia di KeyStore dengan lencana **Rahasia KeyStore** di detail
backup. Agar kunci dan akun tidak disertakan dalam setiap backup dan restore, matikan **Simpan info masuk
aplikasi (kunci dan akun)** di Pengaturan.

Pada perangkat yang di-root, backend KeyStore bisa berupa modul seperti TEESimulator, TrickyStore, atau
OhMyKeymint. **Beralih di antaranya membatalkan setiap kunci yang dibuat di bawah backend sebelumnya**, yang
me-logout setiap aplikasi dengan rahasia berbasis KeyStore, bukan hanya yang Anda restore. Jika itu terjadi
sejak backup, restore akan mengatakannya dengan jelas. Untuk mempertahankan login-login ini melintasi wipe
atau penggantian ROM, **patok satu backend dan jangan menggantinya**.

### 5.10 Brankas KeyStore (lanjutan)

Kunci setiap aplikasi sudah ikut dalam backup terenkripsinya, seperti dijelaskan bagian 5.9. **Brankas
KeyStore** menyimpan seluruh keystore perangkat sekaligus. Ia ditujukan untuk backend KeyMint **perangkat
lunak** (modul root seperti TEESimulator, OhMyKeymint atau TrickyStore), yang materi kuncinya ada di disk.
Letaknya di bawah bagian lanjutan bersama /data/adb.

- **Backup brankas.** Ia mengambil snapshot keystore perangkat (`/data/misc/keystore`) bersama kripto milik
  backend aktif. Karena ini materi kunci mentah, brankas **selalu dienkripsi** dengan frasa-sandi yang Anda
  pilih. Panel menampilkan **backend aktif** agar Anda tahu brankas bergantung pada apa.
- **Restore brankas.** Hanya bekerja pada **backend yang sama** tempat brankas dibuat. Jika backend berubah,
  VDBackup menolak dan memberi tahu Anda, karena kunci tidak akan terdekripsi lagi. Restore **diterapkan
  pada reboot berikutnya** (ia ditukar masuk sebelum sistem membuka keystore, jadi basis data hidup tidak
  pernah ditimpa di bawahnya), dan keystore saat ini **di-snapshot lebih dulu** agar restore dapat
  dibatalkan. Materi kunci backend ikut dikembalikan bersamanya. Setelan backend dan keybox Anda tetap
  seperti sekarang.
- **Kunci layar yang berbeda.** Keystore perangkat juga menyimpan kunci enkripsi di balik kunci layar Anda. Jika
  sejak itu Anda mengganti PIN, pola atau kata sandi, atau memformat perangkat, mengganti semuanya dapat
  membuat Anda **terkunci dari perangkat**. VDBackup memeriksanya dua kali, saat Anda memintanya dan sekali
  lagi saat boot. Dalam kasus itu ia hanya mengembalikan kunci aplikasi yang terpasang, saat itu juga dan
  tanpa reboot. Brankas yang dibuat sebelum v1.31 tidak mencatat setiap kunci milik aplikasi mana, jadi
  brankas itu ditolak.
- **Pengaman otomatis.** Agar Anda tetap terlindungi bahkan tanpa backup brankas manual, VDBackup menjaga
  cincin kecil berisi **snapshot yang diketahui-baik** dari keystore, diambil otomatis saat boot (yang baru
  hanya ketika ia berubah). Jika kesalahan di luar VDBackup, seperti mengganti backend KeyMint, membuat
  aplikasi Anda ter-logout, restore pengaman dari **sebelum** kesalahan itu, berdasarkan tanggal. Ia ringan
  (dideduplikasi, keep-last-N). Untuk mematikannya, setel `keystore_safeguard` ke `false` di
  `/data/adb/vdbackup/config.json`.

Ini adalah prinsip keamanan yang sama yang sudah VDBackup terapkan pada berkas sistem sensitif lain yang
disuntingnya: salinan backup `settings_ssaid.xml` dan `packages.xml` yang sama persis byte-nya ditulis
**sebelum** perubahan apa pun, dan disimpan, sehingga penyuntingan itu juga dapat dibalik.

### 5.11 Memeriksa backup tersimpan dari kerusakan (integrity sweep)

Sebuah backup hanya berguna jika ia masih utuh saat Anda membutuhkannya. **Periksa kerusakan pada cadangan** di
Pengaturan memeriksa ulang backup tersimpan Anda terhadap checksum yang VDBackup catat saat masing-masing ditulis,
sehingga kerusakan diam-diam, entah data yang memburuk sendiri di media penyimpanan atau disk yang penuh di tengah
penyalinan, tertangkap sekarang alih-alih pada saat Anda mencoba merestore. Ini mencakup backup aplikasi, khusus,
folder, /data/adb, dan brankas KeyStore, di penyimpanan internal dan di tujuan lokal Anda. Cermin tidak termasuk.

Pada backup teks biasa, setiap arsip data di-**hash ulang** dan setiap APK diuji terhadap kerusakan. Backup terenkripsi
tidak bisa di-hash tanpa passphrase-nya, jadi ia diperiksa apakah ada file kosong, dan apakah ada arsip data yang hilang
jika dibuat di perangkat ini. Pemeriksaan berjalan di latar belakang dan selalu selesai,
ia melaporkan berapa banyak backup yang diperiksa, berapa yang lolos, dan mendaftar yang gagal
beserta file yang tidak cocok, sehingga Anda bisa menghapus dan membuat ulang yang rusak.

### 5.12 Mengimpor data khusus ke perangkat lain

Sebuah backup khusus (bagian 5.6) menulis sidecar `sms`, `calls` dan `calendar` portabel yang bisa
Anda bawa ke ponsel lain, misalnya di kartu SD. **Impor (gabungkan)** menambahkan sidecar itu ke pesan, log panggilan dan
kalender aktif perangkat baru melalui provider Android, sehingga Anda memindahkan teks, riwayat
panggilan dan acara Anda antar-perangkat. Import bersifat **aditif**: ia menambah baris alih-alih
menggantinya, jadi menjalankannya terhadap data yang sudah Anda miliki bisa membuat duplikat, WebUI
memberi tahu Anda sebelum Anda mulai. Baris yang teksnya mengandung pergantian baris tidak bisa
diimpor dengan cara ini, begitu juga baris yang ditolak Android. Keduanya dilewati dan dihitung, tidak pernah dibuang
diam-diam, dan hasilnya memberi tahu Anda berapa banyak dari setiap kategori yang masuk dan berapa yang dilewati. **Kontak
dan RCS tidak didukung** oleh import lintas-perangkat (kontak membutuhkan baris raw-contact dan data
yang tertaut, RCS tidak memiliki API import), dan dilaporkan sebagai tidak didukung.

## 6. Merestore backup

Buka tab **Cadangan**, pilih backup yang Anda inginkan, dan mulai restore. Karena
restore adalah tindakan merusak, VDBackup meminta Anda **mengonfirmasi** terlebih dahulu, dan ia
mencatat tindakan tersebut dalam log audit lokal.

Sebuah restore bersifat **setia**: VDBackup menghapus keadaan aplikasi saat ini dan mengekstrak
backup, sehingga aplikasi dikembalikan ke **keadaan persis** yang ditangkap dalam backup itu
(termasuk kepemilikan, mode, konteks SELinux dan xattr). Ia bukan merge, ia adalah
restore sejati ke titik waktu backup. Karena restore berjalan sebagai root, VDBackup juga memeriksa
setiap arsip sebelum mengekstrak apa pun dan menolak arsip yang dirusak yang mencoba menulis di luar
targetnya, sehingga backup yang dimodifikasi tidak akan pernah bisa menimpa sisa sistem Anda.

Opsi restore yang berguna:

- **Restore-test**: mengekstrak backup ke area staging sementara dan memverifikasinya
  **tanpa menyentuh aplikasi yang live**. Ini adalah cara aman untuk memastikan sebuah backup
  utuh dan dapat direstore sebelum Anda menimpa apa pun. Jika tes gagal Anda mendapat
  error yang jelas dan aplikasi terpasang Anda dibiarkan tak tersentuh.
- **Partial restore**: merestore hanya sebagian item yang dibackup. Sebagai
  contoh, restore hanya data aplikasi tanpa memasang ulang APK, atau restore file
  save tanpa OBB/media yang besar. Pilih item yang Anda inginkan di layar restore, minimal
  satu harus dicentang. Ini juga berlaku untuk **Cermin**.
- Untuk backup **Snapshot** dan **Cermin**, restore menarik dari repositori berversi
  atau salinan termirror secara berturut-turut.
- **Sumber pemasangan**: secara default aplikasi yang dipulihkan melaporkan **Play Store** sebagai
  sumber pemasangannya (alih-alih tampak sideload), yang diharapkan sebagian besar aplikasi dan
  pemeriksaan aplikasi. Anda bisa mematikannya secara global di Pengaturan atau per restore, dan saat
  mati sumber pemasangan aslinya dipertahankan. Sebuah sakelar opt-in tingkat lanjut **"Palsukan juga sumber
  pemrakarsa"** melangkah lebih jauh dan juga membuat paket penginisiasi dan sumber paket aplikasi
  tampak terpasang-dari-Play, ia mengedit basis data paket sistem (dibackup terlebih dahulu) dan berlaku
  setelah reboot.
- **Pulihkan sebagai aplikasi sistem**: untuk aplikasi yang dulunya aplikasi sistem, centang **Pulihkan
  sebagai aplikasi sistem** di layar restore. Alih-alih menginstalnya ke `/data`, VDBackup me-mount APK yang
  dicadangkan (dan split-nya) di bawah `/system`, sehingga sistem mengenalinya sebagai aplikasi sistem asli
  pada **reboot berikutnya**, dan datanya diterapkan saat itu. Satu reboot diperlukan, dan data backup yang
  terenkripsi dipulihkan secara manual setelah reboot itu. Seperti aplikasi apa pun yang di-mount sebagai
  sistem, pertimbangkan menyembunyikannya dengan **HMA-OSS** dan jalur mount-nya dengan **SUSFS**.

**Restore massal.** Tab **Cadangan** punya mode **Pilih**, sama seperti yang dimiliki tab **Aplikasi** untuk backup
massal. Aktifkan **Pilih**, centang backup yang Anda inginkan dengan kotak centangnya, dan restore semuanya
sekaligus. **Dicopot** mencentang backup dari aplikasi yang sudah tidak ada di perangkat. Satu dialog opsi mencakup
seluruh pilihan: pengakuan penimpaan, restore-test dan pilihan sumber-instal berlaku untuk setiap backup yang Anda
pilih, dan mereka direstore satu demi satu. Jika ada yang gagal, hasilnya menyebutkan namanya.
Setiap aplikasi dipulihkan satu kali, dari cadangan terpilih yang paling baru.

**Menghapus backup.** Buka detail sebuah backup (atau riwayat sebuah aplikasi) dan gunakan **Hapus**.
Anda diminta mengonfirmasi, dan penghapusan dicatat ke log aktivitas. Anda juga bisa membatasi
berapa banyak backup yang disimpan per aplikasi (retensi) sehingga yang lama di penyimpanan internal dipangkas
secara otomatis.

**Me-mount aplikasi terpasang sebagai aplikasi sistem.** Dari riwayat backup sebuah aplikasi, **Mount sebagai
sistem** menempatkan APK aplikasi ke dalam sub-modul overlay VDBackup sehingga manajer root
menyajikannya dari `/system/app` (atau `/system/priv-app`), partisi `/system` yang asli tidak pernah
disentuh. Aplikasi berhak istimewa juga mendapatkan daftar izin privapp-permissions-nya ditulis secara otomatis, sehingga izin istimewanya diberikan pada ROM yang menegakkannya. Dengan **NoMount** pada KernelSU ia berlaku live, jika tidak, ia berlaku setelah reboot.
Ini tidak pernah bergantung pada NoMount terpasang. Daftar **Aplikasi sistem yang di-mount** pada tab **Cadangan**
menampilkan setiap aplikasi yang di-mount dengan cara ini, memungkinkan Anda memakai **Lepas mount** pada salah satunya, dan
memeriksa apakah masing-masing benar-benar disembunyikan di HMA-OSS. Setelah mount, VDBackup menyarankan
menyembunyikan aplikasi dengan **HMA-OSS** dan jalur mount-nya dengan **SUSFS**, sehingga aplikasi sistem
yang Anda tambahkan tidak mengungkap root.

**Menyetel atau membersihkan sumber pemasangan aplikasi terpasang.** Dari riwayat backup sebuah
aplikasi, **Sumber pemasangan** membuka dialog yang menampilkan apa yang saat ini dicatat sistem
sebagai yang memasang aplikasi itu, dan memperingatkan Anda jika aplikasi itu adalah sebuah
petunjuk yang membongkar: aplikasi sistem yang masih membawa installer toko, yang tidak dimiliki
aplikasi sistem sungguhan mana pun. Anda bisa **membersihkan** sumbernya (sehingga tampak seperti
aplikasi sistem sungguhan) atau **menyetelnya ke Play Store** (sehingga tampak terpasang dari
toko). Basis data paket dibackup terlebih dahulu dan perubahannya berlaku setelah reboot.
Membersihkan sumbernya adalah tindak lanjut alami dari me-mount aplikasi sebagai aplikasi sistem.

## 7. Tujuan: lokal dan remote

Secara default, backup ditulis ke penyimpanan **lokal**, di `/sdcard/VDBackup`. Anda juga bisa menambahkan tujuan remote di tab **Tujuan**. Untuk tujuan
lokal, **Telusuri** membuka pemilih folder sehingga Anda bisa memilih sub-folder alih-alih mengetik
path-nya. Pemilih menampilkan pintasan ke setiap volume penyimpanan, jadi Anda bisa membuat backup
ke penyimpanan internal atau ke **kartu SD atau drive USB** yang dapat dilepas. Kartunya tidak terenkripsi,
jadi VDBackup mengingatkan Anda untuk mengaktifkan enkripsi backup untuknya. Path sistem seperti `/data/adb`, yang bisa
dibaca sebelum pembukaan kunci pertama, ditolak. Untuk tujuan **remote** (sebuah cloud
atau remote rclone), kolom **jalur / subfolder** opsional adalah sub-folder pada remote untuk menyimpan backup,
misalnya `Backups/Phone`, alih-alih root-nya. Biarkan kosong untuk memakai root. Setiap aplikasi tetap
mendapat foldernya sendiri di dalamnya.

Transport remote ditangani oleh alat yang dibundel:

- **rclone**: hub untuk rentang luas remote: **SFTP, SMB, WebDAV, FTP, S3,
  Google Drive** dan 70+ layanan lainnya.
- **rsync**: menjaga **Cermin** tetap sinkron di penyimpanan lokal.
- **restic**: repositori **Snapshot** terenkripsi dan ter-dedup (lokal atau remote).
- **Telegram**: akun Telegram Anda sendiri sebagai penyimpanan luar tak terbatas. Pilih tujuan **Telegram**, masuk sekali (telepon -> kode -> kata sandi dua faktor jika ada), dan cadangan diunggah ke kanal privat. **Pulihkan dari Telegram** di tab Cadangan menarik sebuah cadangan kembali ke perangkat ini, lalu dipulihkan seperti cadangan lokal mana pun. Memulihkan di **perangkat yang sama** adalah kasus yang andal (sesi tetap di perangkat itu).

**Membuat remote cloud (tanpa butuh SSH).** Di tab Tujuan, pilih tipe tujuan
**rclone** dan gunakan **Tambah remote cloud**. Anda bisa menghubungkan **backend rclone apa pun**:
menu dropdown menawarkan yang populer (**Google Drive, Dropbox, OneDrive, Box, pCloud, Mega,
Backblaze B2, S3, SFTP, WebDAV, FTP, SMB**) ditambah opsi **Khusus (lanjutan)** tempat Anda
mengetik tipe backend lain apa pun beserta parameter `key=value`-nya. Isi field
(host/user/password, atau kunci S3, misalnya) dan simpan. Untuk penyedia yang membuat Anda masuk
lewat peramban (Google Drive, Dropbox, OneDrive, Box, pCloud), gunakan tombol **Otorisasi di
browser**: ia membuat Anda masuk lewat peramban ponsel sendiri dan menangkap token secara
otomatis, jadi **tidak butuh PC** (menempel token secara manual tetap berfungsi sebagai cadangan).
Remote lalu muncul di daftar remote tujuan. Kata sandi disimpan dalam keadaan tersamar, tidak
pernah dalam teks polos. Anda bisa mendaftar dan menghapus remote Anda dari tempat yang sama.

Dua aturan menjaga penggunaan remote tetap aman:

- **Kredensial tetap berada di penyimpanan terenkripsi.** Kredensial disimpan dalam berkas yang hanya bisa diakses root di
  bawah `/data/misc_ce/0/vdbackup`, yang dijaga terkunci oleh Android hingga pembukaan kunci pertama setelah reboot. Info
  masuk yang diketik di dalam alamat repositori restic adalah pengecualian: ia disimpan bersama tujuannya di bawah
  `/data/adb/vdbackup`.
- **Validasi sebelum Anda memakai.** Gunakan tes tujuan di tab Tujuan untuk
  memastikan sebuah tujuan bekerja sebelum Anda mengarahkan backup sungguhan ke sana.

**Kebijakan jaringan (Wi-Fi vs data seluler).** Di Pengaturan, "Transfer cloud melalui" membiarkan Anda
membatasi koneksi mana yang boleh dipakai transfer cloud: **Wi-Fi dan data seluler** (default),
**Hanya Wi-Fi**, **Hanya data seluler**, atau **Nonaktif (tanpa jaringan)**, yang menghentikan semua transfer cloud.
Saat Anda membatasinya, setiap transfer
cloud, manual atau terjadwal, unggah atau restore, memeriksa koneksi aktif terlebih dahulu
dan menolak berjalan di koneksi yang salah, jadi kebijakan hanya-Wi-Fi tidak pernah menghabiskan data seluler.
Backup lokal tidak pernah terpengaruh.

**Simpan satu salinan lokal, atau sepenuhnya jarak jauh.** Ketika sebuah cadangan menuju remote yang bisa didaftar dan ditarik kembali sendiri oleh VDBackup (Telegram atau remote rclone), secara default cadangan itu **hanya jarak jauh**: cadangan diunggah dan tidak ada yang disimpan di perangkat ini, yang menghemat ruang dan tidak meninggalkan jejak lokal. Cadangan yang dikirim ke folder lokal lain, seperti kartu SD, juga hanya disimpan di sana. Google Drive melalui pendamping selalu menyimpan salinan lokal juga. Aktifkan **"Simpan salinan lokal saat cadangan menuju suatu tujuan"** di Pengaturan untuk juga menyimpan salinannya di perangkat demi restore lokal seketika. Bagaimanapun, Anda bisa mengambil kembali cadangan jarak jauh dengan **Pulihkan dari remote cloud** di tab Cadangan, yang mendaftar cadangan jarak jauh Anda dan menarik yang Anda pilih.

**Beberapa sekaligus, dan mengedit.** Di **Pulihkan dari remote cloud** dan **Pulihkan dari
Telegram** Anda dapat mencentang beberapa cadangan lalu memulihkan atau menghapusnya
bersama-sama. Cadangan folder dan `/data/adb` juga tercantum di sana: unduh satu, lalu pulihkan
dari bagiannya sendiri. Snapshot menampilkan ukurannya dan dapat dihapus, yang juga membebaskan
ruangnya di repositori. Tujuan, remote cloud, dan jadwal memiliki tombol **Edit**. Kata sandi
yang dibiarkan kosong tidak berubah.

**Google Drive.** Anda punya dua cara untuk menjangkau Google Drive:

1. **Via rclone**: tambahkan Drive sebagai remote rclone seperti tujuan lainnya, tanpa aplikasi
   tambahan. rclone menghentikan akses Google yang dipakai bersama oleh semua penggunanya, jadi buat
   **ID klien** Anda sendiri (gratis, [langkahnya di sini](https://rclone.org/drive/#making-your-own-client-id)) lalu isikan bersama rahasianya di
   formulir remote. Setelah itu ketuk **Otorisasi di browser**, atau jalankan `rclone authorize "drive" ID SECRET` di komputer dan
   tempel token yang dicetaknya. Tanpa ID klien, akses bersama yang dipakai selama masih berfungsi.
2. **Via pendamping opsional**: aplikasi pendamping kecil yang opt-in yang menangani
   sign-in Google dan unggah Drive. Ia dipasang **hanya saat Anda secara eksplisit memilih
   tujuan pendamping Google Drive**, tidak pernah secara default, dan Anda bisa mencopotnya
   seperti aplikasi lain mana pun jika sudah tidak dipakai. Layar persetujuan Google satu kali adalah satu-satunya langkah yang terjadi
   di luar WebUI. Saat pendamping terpasang, VDBackup mengingatkan Anda untuk
   **selalu menyembunyikannya dengan [HMA-OSS](https://github.com/frknkrc44/HMA-OSS)** agar keberadaannya tidak mengungkap root atau
   bootloader yang tidak terkunci, dan ia menawarkan untuk menambahkannya ke daftar [HMA-OSS](https://github.com/frknkrc44/HMA-OSS) untuk Anda. VDBackup juga mengingatkan Anda, saat punya cadangan lokal, untuk menyembunyikan folder cadangan (/sdcard/VDBackup) dengan SUSFS karena alasan yang sama.

### 7.1 Mencadangkan pengaturan Anda

Penyiapan VDBackup itu sendiri, yaitu tujuan, jadwal, prasetel, dan kredensial tersimpan, dapat ditulis ke satu berkas dan dibawa ke perangkat lain atau dipulihkan setelah pemasangan bersih. Di **Pengaturan**, pada **Cadangan pengaturan**:

- **Ekspor pengaturan** menulis berkas terenkripsi ke `VDBackup/.export`, atau ke tujuan lokal yang Anda pilih di sana, seperti kartu SD. Ia selalu meminta frasa sandi, karena berkas berisi kata sandi remote Anda.
- **Impor pengaturan** membaca kembali berkas semacam itu dan menggabungkannya ke perangkat ini. Entri dengan nama yang sama diganti oleh yang diimpor, yang lainnya tetap ada: remote cloud Anda yang lain, prasetel dan aplikasi yang dikecualikan, serta kunci yang membuka backup yang dibuat di perangkat ini.
- **Hapus kredensial tersimpan** menghapus setiap info masuk tersimpan dalam satu langkah: kata sandi remote, frasa sandi bawaan, remote cloud, sesi Telegram, dan kunci enkripsi perangkat. Tujuan, jadwal, dan cadangan Anda tetap di tempatnya.

Info masuk Telegram bukan bagian dari berkas ini, jadi masuklah lagi di perangkat baru.

**Setel ulang / mulai dari awal**, juga di Pengaturan, menghapus pengaturan modul ini sendiri, cadangan lokalnya,
atau keduanya, sesuai yang Anda centang. Ini tidak dapat dibatalkan. Menyetel ulang pengaturan juga menghapus info masuk cloud yang tersimpan di perangkat ini. Apa yang tersimpan di cloud tidak pernah disentuh.

## 8. Penjadwalan dan retensi

VDBackup bisa menjalankan backup, dan restore, secara otomatis sesuai jadwal. Di penjadwal Anda menetapkan
sebuah pekerjaan dengan:

- sebuah **target**: satu aplikasi, sekumpulan aplikasi, atau **semua aplikasi** yang Anda instal
  (aplikasi sistem tidak termasuk, dan aplikasi yang dikecualikan dilewati), dan item/mode yang dipakai,
- **pengguna yang akan dibackup**: pada perangkat dengan lebih dari satu pengguna, pilih pengguna
  tertentu atau **Semua pengguna** (yang juga mencakup pengguna yang ditambahkan kemudian, seperti
  profil kerja), dan pekerjaan itu lalu menjalankan satu backup per pengguna,
- sebuah **tindakan**: **Cadangkan** (default) atau **Pulihkan yang terbaru**, yang merestore backup terbaru dari setiap
  aplikasi target di penyimpanan internal,
- sebuah tujuan,
- **jadwal mirip-cron**: per jam, harian atau mingguan, pada waktu yang Anda pilih (HH:MM),
- pengaturan **retensi**: **simpan N** backup terbaru dari setiap aplikasi, yang lebih lama
  dipangkas secara otomatis (hanya penyimpanan internal, lihat di bawah),
- **kondisi jalan** opsional: hanya di **Wi-Fi**, hanya saat **mengisi daya**, hanya pada atau di atas
  **level baterai minimum**, dan hanya pada **hari-hari dalam seminggu** yang dipilih.

Pekerjaan terjadwal dipicu oleh heartbeat saat-boot di modul: saat sebuah pekerjaan
jatuh tempo ia berjalan, mencatat waktu jalankan-terakhirnya agar tidak memicu dua kali, dan menerapkan
retensi untuk memangkas backup lama. Karena semuanya berjalan sebagai root di latar belakang,
backup terjadwal tidak butuh WebUI terbuka.

**Apa yang dicakup retensi.** Keep-N bekerja pada backup di `/sdcard/VDBackup`. Backup yang hanya ada di kartu SD,
remote cloud, atau Telegram tidak dipangkas, jadi hapus sendiri yang lama di sana dari WebUI, atau aktifkan **Terapkan
"Simpan N terakhir" juga ke cloud dan Snapshot** di Pengaturan. Yang lama di sana lalu ikut dihapus, dan yang dihitung
hanya kiriman perangkat ini sejak v1.31. Backup yang disematkan selalu disimpan, begitu juga backup Penuh yang masih
dibutuhkan sebuah Diferensial. Backup yang Anda mulai secara manual hanya dipangkas jika Anda mengaktifkan **Terapkan
"Simpan N terakhir" juga ke pencadangan manual**.

**Folder dan `/data/adb`.** Sebuah tugas dapat mencadangkan satu atau beberapa folder, atau
`/data/adb`, sebagai ganti aplikasi. Keep-N lalu menghitung salinan setiap folder, atau salinan
`/data/adb`. Cadangan folder yang Anda mulai sendiri juga menerima beberapa folder sekaligus.

**Kondisi jalan (gerbang).** Sebuah pekerjaan terjadwal dapat membawa kondisi yang harus terpenuhi agar
ia berjalan: hanya Wi-Fi, hanya mengisi daya, level baterai minimum, dan hari-hari tertentu dalam
seminggu. Ketika sebuah pekerjaan jatuh tempo tetapi sebuah kondisi tidak terpenuhi, ia **dilewati dan
dicoba lagi pada pemeriksaan berikutnya**. Jadwalnya tidak maju, sehingga ia berjalan begitu kondisinya
terpenuhi. Sebuah pemeriksaan keamanan termal bawaan juga melewati pekerjaan terjadwal selama perangkat
terlalu panas. Setiap pelewatan seperti itu dicatat di log aktivitas.

**Restore terjadwal menimpa pada setiap jalannya.** Sebuah pekerjaan **Pulihkan yang terbaru** me-restore ulang backup
terbaru dari setiap aplikasi target setiap kali ia terpicu, dan restore bersifat merusak: pada setiap jalannya ia
**menimpa data aplikasi saat ini** dengan backup terbaru. Ini disengaja dan opt-in, pilih hanya bila Anda ingin
target dipertahankan pada backup terbarunya.

**Pencadangan otomatis saat pemasangan/pembaruan.** Di Pengaturan Anda bisa mengaktifkan **pencadangan
otomatis**: heartbeat latar belakang yang sama memperhatikan aplikasi yang baru dipasang atau diperbarui
dan membackup-nya untuk Anda (dengan retensi keep-N). Jalankan pertama hanya mencatat apa yang terpasang,
sehingga mengaktifkannya tidak pernah membackup seluruh perangkat Anda sekaligus.

**Aplikasi yang dikecualikan (blocklist).** Juga di Pengaturan, Anda bisa mengecualikan aplikasi yang
tidak pernah ingin dibackup secara otomatis atau sesuai jadwal, Anda bisa menambahkan beberapa sekaligus (pilih-banyak), dan aplikasi yang dikecualikan dilewati oleh keduanya.

**Praset cadangan.** Juga di Pengaturan, Anda bisa menyimpan praset bernama, kumpulan item yang disertakan, seperti hanya APK atau APK + OBB, dan memilih satu di dialog cadangan untuk mengisi pilihan item sekaligus.

**Item cadangan per aplikasi.** Juga di Pengaturan, Anda bisa memilih persis item mana yang dicadangkan setiap aplikasi dalam cadangan massal, otomatis, dan terjadwal, misalnya hanya APK, atau APK + OBB. Cadangan manual tunggal tetap membiarkan Anda memilih saat itu, dimulai dari set aplikasi. Aplikasi yang tidak Anda atur di sini mencadangkan semuanya.

**Tag aplikasi.** Ketuk aplikasi di Pengaturan (Item dan tag per aplikasi) untuk memberinya label bebas, misalnya games atau work. Label Anda lalu muncul sebagai chip ketuk-untuk-aktifkan di atas daftar aplikasi: ketuk satu atau beberapa untuk menampilkan aplikasi yang memiliki salah satunya, dan cadangkan seluruh grup sekaligus. Anda juga bisa membukanya dari tab Aplikasi: ketuk aplikasi, lalu Item dan tag. Tempat yang sama juga memuat **Catatan** teks bebas untuk aplikasi itu.

**Log aktivitas.** Tab Jadwal punya tombol **Lihat log aktivitas** yang membuka layar penuh (seketika) menampilkan jejak audit lokal: backup, restore, penghapusan, jalankan terjadwal dan otomatis, serta pemangkasan, terbaru lebih dahulu. Aksi **Ekspor log** menyimpan berkas log (di dalam folder backup) yang bisa Anda lampirkan ke laporan umpan balik atau bug.

## 9. Migrasi masuk: mengimpor Neo-Backup dan Android-DataBackup

Jika Anda datang dari Neo-Backup atau Android-DataBackup, Anda tidak harus memulai
dari awal. Dari tab **Cadangan** Anda bisa **mengimpor** backup yang sudah ada:

1. Arahkan VDBackup ke lokasi backup Neo-Backup atau Android-DataBackup Anda yang sudah ada
   (import-scan mendaftar apa yang ia temukan di sana).
2. Pilih backup mana yang akan diimpor.
3. Mulai impor. Seperti operasi panjang lainnya ia berjalan terlepas dengan kemajuan live.

**Backup Neo-Backup terenkripsi-kata sandi didukung.** Backup Neo-Backup yang terenkripsi
AES-256 bisa diimpor, Anda **diminta kata sandi** saat
dibutuhkan, dan kata sandi dipakai hanya untuk mendekripsi, tidak pernah disimpan di baris perintah.

## 10. SSAID (ANDROID_ID perangkat)

SSAID adalah `ANDROID_ID` per-aplikasi, sebuah pengenal tingkat-perangkat yang dibaca beberapa aplikasi.
VDBackup bisa membackup dan merestorenya, tetapi ini adalah hal paling sensitif yang
disentuhnya, jadi ia ditangani dengan kehati-hatian ekstra:

- **Ia OPSIONAL dan MATI secara default.** VDBackup **tidak pernah** akan menangkap atau merestore
  SSAID kecuali Anda mengaktifkannya secara eksplisit untuk pekerjaan itu. WebUI menampilkan pemberitahuan
  "Opsional" yang ditandai jelas dan disorot di mana pun SSAID muncul (backup dan
  restore), dan ia tetap mati hingga Anda ikut serta.
- **Ia berlaku hanya setelah reboot saat restore.** Penyedia pengaturan Android men-cache
  nilai-nilai ini, jadi SSAID yang direstore berlaku hanya setelah Anda reboot perangkat.
  Mulai ulang sebelum membuka aplikasi yang dipulihkan: jika dibuka lebih dulu, aplikasi mendaftar dengan ID baru.
- **Nilai sebelumnya selalu dibackup terlebih dahulu.** Sebelum menimpa SSAID mana pun,
  VDBackup menyalin `settings_ssaid.xml` yang live byte-demi-byte ke backup bertanda-waktu
  (yang tidak pernah dihapus-otomatis). Jika salinan pengaman itu tidak bisa dibuat, penimpaan
  tidak terjadi. Untuk rollback, restore file tersimpan itu dan reboot.

**Rekomendasi:** biarkan SSAID mati kecuali Anda secara khusus tahu Anda membutuhkannya (misalnya,
sebuah aplikasi tertentu yang mengikatkan dirinya ke ID perangkat dan yang Anda migrasikan
secara sengaja). Untuk backup aplikasi dan data biasa Anda tidak membutuhkannya.

## 11. Portabilitas: membuka backup di PC

Backup Anda **tidak terkunci pada modul ini** dan **tidak pernah terikat-perangkat-keras**.
Semuanya memakai format standar, jadi Anda bisa membuka backup di Windows, macOS atau Linux
tanpa VDBackup terpasang.

Folder backup Penuh berisi `manifest.json` (sumber kebenaran yang menjelaskan setiap
file, versi aplikasi dan pemilik/konteks asli), APK sebagai `*.apk.zst`, dan
arsip data sebagai `<item>.tar.zst` (atau `.tar.gz`, `.tar.lz4`, atau `.tar` biasa tanpa kompresi), secara opsional dengan
akhiran `.age` saat terenkripsi.

Untuk membuka satu di PC, singkatnya:

- **Dekripsi** (hanya jika file berakhir `.age`) dengan alat `age` standar dan
  passphrase Anda.
- **Dekompresi dan ekstrak**: `.tar.zst` dengan `zstd` lalu `tar`, `.tar.gz` dengan `tar`
  langsung, `.tar.lz4` dengan alat `lz4` (`lz4 -d`) lalu `tar`. Sebuah APK hanyalah APK terkompresi-zstd,
  jadi mendekompresi `base.apk.zst` memberi Anda `base.apk` normal yang bisa dipasang.
- Backup **Diferensial** membutuhkan Penuh yang menjadi dasarnya, disebut di `base` di dalam `manifest.json`.
  Ekstrak Penuh terlebih dahulu dan diferensialnya di atasnya, keduanya dengan GNU tar dan
  `--listed-incremental=/dev/null`. Tanpa opsi itu, file yang dihapus sejak Penuh akan muncul kembali.
- Backup **Telegram** diunduh sebagai satu `<package>__<date>_<version>.vdb.tar`. Ekstrak dengan
  `tar` dan Anda mendapatkan folder backup normal.
- Repositori **Snapshot** dibuka dengan alat `restic` standar dan kata sandi repositorinya.

Setiap backup terenkripsi disertai catatan **RECOVERY** berisi perintah salin-tempel
yang persis untuk Windows, macOS dan Linux. Lihat
[`../module/etc/RECOVERY.md`](RECOVERY.md) untuk kit langkah-demi-langkah yang lengkap.

Perhatikan bahwa konteks SELinux, uid/gid dan mode disimpan di dalam tar dan hanya
diterapkan ulang dengan benar saat Anda merestore di Android, di PC Anda tetap mendapat semua file Anda,
hanya tanpa kepemilikan spesifik-Android ditegakkan.

## 12. Mengendalikan VDBackup dari asisten AI

VDBackup dibangun agar ramah terhadap asisten dan agen AI, bukan hanya orang. WebUI
hanyalah salah satu klien dari sebuah JSON API kecil, sebuah agen bisa mengelola **setiap** tindakan
modul secara headless melalui API yang sama itu (setiap perintah mengembalikan satu objek JSON
tunggal, operasi panjang berjalan terlepas dan Anda poll kemajuannya, dan pengaman yang sama
berlaku, SSAID tetap opt-in, tindakan yang mengubah tetap dikonfirmasi dan diaudit).

Jika Anda ingin asisten menjalankan backup dan restore untuk Anda, arahkan ke
[`AI-AGENTS.md`](AI-AGENTS.md), yang mendokumentasikan seluruh permukaan kendali: kontrak
perintah, setiap verb dengan argumen dan nilai kembaliannya, dan aturan keamanan yang harus
dipatuhi agen.

## 13. Pemecahan masalah dan FAQ

**Di mana log-nya?** Di bawah direktori state modul,
`/data/adb/vdbackup/logs/`. Kemajuan live untuk operasi yang berjalan ada di
`progress-<opid>.json`, dan **jejak audit** dari tindakan yang mengubah (restore, delete,
import, perubahan SSAID) ada di `audit.jsonl`.

**Sebuah backup/restore tampak macet atau saya menutup WebUI.** Operasi berjalan terlepas, jadi
menutup WebUI tidak menghentikannya. Buka kembali WebUI dan ia reattach ke operasi mana pun yang
berjalan dan menampilkan kemajuan saat ini.

**Saya mendapat pesan `ERR_...`.** Error dilaporkan dengan kode yang jelas. Beberapa yang
umum:
- `ERR_VERIFY`, sebuah arsip yang ditulis tidak cocok dengan hash manifestnya (verifikasi
  menangkap backup buruk). Jalankan ulang backup.
- `ERR_RESTORE_TEST`, sebuah restore-test gagal, backup tidak diekstrak/diverifikasi
  dengan bersih dan aplikasi live Anda dibiarkan tak tersentuh.
- `ERR_UNSAFE_ARCHIVE`, sebuah arsip ditolak karena mencoba menulis di luar direktori targetnya
  (path absolut atau `..`). Ini melindungi Anda dari backup yang dirusak, tidak ada yang ditulis.
- `ERR_QUOTA`, sebuah remote cloud tidak punya cukup ruang bebas untuk unggahan Penuh, backup
  dihentikan sebelum mengunggah apa pun.
- `ERR_CRYPTO_PASS`, enkripsi aktif tetapi tidak ada passphrase yang diberikan atau tersimpan, atau yang
  diberikan salah.
- `ERR_DEST_AUTH`, tujuan menolak login. Untuk kartu SD atau drive USB, periksa apakah sudah terpasang.
- `ERR_DEST_UNREACH` atau `ERR_DEST_TIMEOUT`, tujuan tidak dapat dijangkau, atau terlalu lama merespons.
  Periksa jaringan dan alamatnya.
- `ERR_DEST_DENIED` atau `ERR_DEST_PATH`, login berhasil, tetapi folder itu tidak dapat dipakai: tidak ada
  izin, atau foldernya tidak ada.
- `ERR_RESTORE_SPACE`, ruang kosong tidak cukup untuk merestore. Ini diperiksa lebih dulu, jadi tidak ada
  yang berubah.
- `ERR_NO_ITEMS`, backup tidak memiliki satu pun item yang Anda pilih.
- `ERR_MIRROR_ENC`, Cermin tidak dapat dienkripsi. Gunakan Penuh atau Snapshot untuk backup terenkripsi.
- `ERR_DEST_EXISTS` atau `ERR_REMOTE_EXISTS`, nama itu sudah dipakai oleh tujuan atau remote lain.
- `WARN_SNAPSHOT_PARTIAL`, snapshot disimpan tanpa beberapa file yang tidak dapat dibaca.
- `ERR_CANCELLED`, Anda membatalkan operasi itu.
- `ERR_WORKER_DIED`, operasi berhenti sebelum sempat selesai, sering kali karena perangkat kehabisan memori.
  Jalankan lagi.

**Tujuan remote saya gagal.** Gunakan **tes** tujuan di tab Tujuan
untuk memvalidasi kredensial dan konektivitas. Ingat bahwa hanya tujuan cloud yang butuh
jaringan, backup/restore lokal sepenuhnya offline.

**Apakah ada yang menghubungi-pulang atau mengunduh saat runtime?** Ia tidak melaporkan apa pun tentang Anda atau backup
Anda kepada siapa pun. Selain tujuan cloud yang Anda siapkan, ia memakai jaringan untuk dua hal. Ia memeriksa pembaruan
modul dan memasangnya, dan pemasangan otomatis itu bisa dimatikan di tab **Pembaruan**. Hanya pada edisi **lite**, ia
mengunduh `rclone` dan `restic` sekali, setelah Anda menyetujuinya.

**Apakah backup saya akan direstore di ponsel lain?** Ya, backup portabel dan tidak
terikat pada perangkat keras perangkat. (SSAID adalah satu pengecualian spesifik-perangkat, dan ia opt-in
dan berlaku-reboot, lihat [bagian 10](#10-ssaid-android_id-perangkat).)

**Backup terenkripsi saya tidak mau terbuka, saya kehilangan passphrase.** Tidak ada backdoor
pemulihan berdasarkan desain, passphrase itulah yang melindungi backup. Jaga agar tetap aman.

## 14. Menghapus instalasi

Copot VDBackup seperti modul lain dari pengelola KernelSU / APatch / Magisk Anda. Pencopotan **mempertahankan penyiapan Anda** dan hanya menghapus status sementara, jadi memasang ulang nanti mengambil kembali konfigurasi, tujuan, dan jadwal Anda. Ia menyimpan cadangan Anda di `/sdcard/VDBackup` (format standar, dapat dibuka di PC tanpa modul), konfigurasi Anda di `/data/adb/vdbackup`, dan kredensial tersimpan Anda, rclone.conf, serta kunci age di `/data/misc_ce/0/vdbackup` yang terenkripsi-kredensial (terkunci hingga pembukaan kunci pertama). Untuk menghapus salah satunya juga, hapus direktori itu secara manual setelah mencopot.

<!-- doc-footer -->

---

> _Dokumentasi ini dibuat dengan Claude (Anthropic) dan dikelola oleh VD171. Koreksi dan perbaikan dipersilakan, lihat [CONTRIBUTING.md](CONTRIBUTING.md)._
