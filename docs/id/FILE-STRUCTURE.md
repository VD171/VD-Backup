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

> **Languages:** [English](../FILE-STRUCTURE.md) · [العربية](../ar/FILE-STRUCTURE.md) · [Čeština](../cs/FILE-STRUCTURE.md) · [Deutsch](../de/FILE-STRUCTURE.md) · [Español](../es/FILE-STRUCTURE.md) · [فارسی](../fa/FILE-STRUCTURE.md) · [Français](../fr/FILE-STRUCTURE.md) · [हिन्दी](../hi/FILE-STRUCTURE.md) · Bahasa Indonesia · [Italiano](../it/FILE-STRUCTURE.md) · [日本語](../ja/FILE-STRUCTURE.md) · [한국어](../ko/FILE-STRUCTURE.md) · [Nederlands](../nl/FILE-STRUCTURE.md) · [Polski](../pl/FILE-STRUCTURE.md) · [Português](../pt/FILE-STRUCTURE.md) · [Русский](../ru/FILE-STRUCTURE.md) · [Svenska](../sv/FILE-STRUCTURE.md) · [ไทย](../th/FILE-STRUCTURE.md) · [Türkçe](../tr/FILE-STRUCTURE.md) · [Українська](../uk/FILE-STRUCTURE.md) · [Tiếng Việt](../vi/FILE-STRUCTURE.md) · [中文](../zh/FILE-STRUCTURE.md)

---

# Struktur berkas

Peta repositori yang diberi komentar, agar Anda tahu dari mana harus mulai.

```
VD-Backup/
├── module/                         # modul yang bisa di-flash (ini ADALAH root zip)
│   ├── module.prop                 # id, nama, versi (v1.29, v1.29.1...), versionCode, penulis
│   ├── customize.sh                # instalasi: penjaga, seed config, atur izin
│   ├── service.sh                  # hook boot: menunggu boot, memulai penjadwal
│   ├── post-fs-data.sh             # hook boot awal: menerapkan pemulihan brankas KeyStore yang sudah disiapkan (+ SSAID)
│   ├── uninstall.sh                # menyimpan data pengguna, menghapus hanya status sementara
│   ├── sepolicy.rule               # aturan SELinux (belum ada yang diperlukan)
│   ├── update.json                 # manifest pembaru dalam aplikasi
│   ├── update-*.json               # manifest yang sama, satu per edisi
│   ├── vdlu/                       # mesin VDLiveUpdate, config bawaan, dan verifikator tanda tangannya
│   ├── .vd/sha256-gate.sh          # pemeriksaan integritas berkas yang dikirim saat flash
│   ├── scripts/                    # backend shell (dispatcher + engine terlepas)
│   │   ├── common.sh               # SSOT backend bersama, di-source oleh helper + worker
│   │   ├── helper.sh               # dispatcher perintah WebUI (verb -> JSON)
│   │   ├── login.sh                # kunci KeyStore dan akun aplikasi, pemeriksaan kunci layar untuk brankas
│   │   └── worker.sh               # engine pencadangan/pemulihan terlepas (bertahan saat UI ditutup)
│   ├── META-INF/.../update-binary  # stub pemasang standar (Magisk/KernelSU/APatch)
│   ├── bin/<abi>/                  # biner statis per ABI (tar, zstd, rclone, ...)
│   │   ├── arm64-v8a/  armeabi-v7a/  x86/  x86_64/
│   ├── etc/                        # notify.sh, curl-ca.sh, authorize-landing.html (OAuth), RECOVERY.md, vdbackup_helper.dex, companion.apk
│   └── webroot/                    # WebUI
│       ├── index.html              # tata letak (tab: Apps, Backups, Destinations, Settings, Schedule, Updates, About)
│       ├── ns.js                   # prime namespace WebUI (dimuat pertama)
│       ├── boot.js                 # prime tema/skala anti-FOUC di <head>
│       ├── shell.js                # shell bersama: tema, skala antarmuka, aksen, label bahasa
│       ├── scripts.js              # logika aplikasi + jembatan root (execCommand/helper)
│       ├── i18n.js                 # engine terjemahan (I18N.t / apply / init / set)
│       ├── cs-dropdown.js          # dropdown kustom bertema (komponen bersama)
│       ├── cs-dropdown.css         # dropdown kustom bertema, gaya
│       ├── vdlu.js                 # panel WebUI VDLiveUpdate (pembaruan mandiri inkremental)
│       ├── vdlu.css                # gaya panel VDLiveUpdate
│       ├── vdlu-i18n/              # terjemahan panel VDLiveUpdate, per bahasa
│       ├── theme.css               # token tema bersama + 3 keadaan (terang / gelap / otomatis) + skala
│       ├── fonts.css               # Poppins + Roboto Mono @font-face yang di-host sendiri
│       ├── styles.css              # gaya khusus VDBackup (palet + basis body dari theme.css)
│       ├── config.json             # manifest WebUI (judul, ikon, CSP ketat)
│       ├── assets/                 # logo-icon.svg, logo-wordmark.svg, logo-wordmark.png
│       ├── fonts/                  # Poppins + Roboto Mono woff2
│       └── lang/                   # en.js (fallback) + en.json + 21 <code>.json lagi
├── companion/                      # aplikasi pendamping Google Drive opsional (Gradle/Kotlin)
├── dex/                            # sumber pembantu framework (Java) + skrip build
├── README.md + README.<code>.md    # Inggris + 21 bahasa standar
├── CHANGELOG.md                    # hanya Inggris
├── CONTRIBUTING.md                 # cara berkontribusi
├── CODE_OF_CONDUCT.md              # kode etik kontributor
├── SECURITY.md                     # kebijakan keamanan + cara melaporkan
├── LICENSE                         # GNU AGPL-3.0-or-later
├── NOTICE.md                       # pemberitahuan pihak ketiga
├── module.yaml                     # metadata katalog modul
├── docs/                           # semua dokumen publik (diperluas di bawah)
├── tools/screenshots/              # harness dev: merender WebUI -> docs/screenshots (tidak disertakan)
└── .github/
    ├── workflows/ci.yml            # build/sanity pada setiap push dan PR
    ├── workflows/VD-Backup.yml     # rilis manual (workflow_dispatch)
    ├── workflows/bin-refresh.yml   # pemeriksaan mingguan: rilis patch saat alat yang dibundel berubah
    ├── workflows/wiki-sync.yml     # menyalin docs/ ke wiki
    ├── workflows/refresh-release-notes.yml  # menerbitkan ulang catatan sebuah rilis (bot, tanpa build ulang)
    ├── bin-versions.lock           # versi alat yang dibundel pada build terakhir
    ├── scripts/version.sh          # menaikkan versi (v1.29 -> v1.30 ...) + update.json
    ├── scripts/build_bin.sh        # build biner statis per ABI
    ├── scripts/package-variants.sh # mengemas enam zip rilis
    ├── scripts/gen_wiki.sh         # membuat halaman wiki dari docs/
    ├── scripts/provenance-check.sh # memeriksa manifest biner sebelum rilis
    ├── scripts/*-lint.sh           # penjaga yang dijalankan CI (aksesibilitas, workflow, staging)
    ├── scripts/release-notes-body.sh  # isi rilis: changelog + banner @Priv8_VD
    ├── ISSUE_TEMPLATE/             # templat bug / feature
    └── PULL_REQUEST_TEMPLATE.md
```

## Dari mana harus mulai

- **WebUI/UX atau terjemahan:** `module/webroot/` (dan `lang/`).
- **Logika backup/restore:** `module/scripts/helper.sh` dan `module/scripts/worker.sh`.
- **Pemaketan/CI:** `.github/`.

## Dokumentasi (docs/)

```
docs/                               # semua dokumentasi publik
├── USER-GUIDE.md                   # panduan pengguna akhir
├── ARCHITECTURE.md                 # cara kerja VDBackup secara internal
├── FILE-STRUCTURE.md               # berkas ini
├── BINARIES.md                     # biner yang disertakan: asal, versi, sha256
├── AI-AGENTS.md                    # catatan untuk agen AI yang bekerja pada repo
├── <code>/                         # 21 terjemahan (ar cs de es fa fr hi id it ja ko nl pl pt ru sv th tr uk vi zh)
│   ├── USER-GUIDE.md  ARCHITECTURE.md  FILE-STRUCTURE.md  BINARIES.md  AI-AGENTS.md
│   ├── SECURITY.md  CODE_OF_CONDUCT.md  CONTRIBUTING.md
│   └── RECOVERY.md  bug_report.md  feature_request.md  PULL_REQUEST_TEMPLATE.md
├── _tree-comments/                 # komentar terjemahan untuk pohon ini, per bahasa
└── screenshots/<code>/             # tangkapan layar WebUI yang dihasilkan, per bahasa
```

<!-- doc-footer -->

---

> _Dokumentasi ini dibuat dengan Claude (Anthropic) dan dikelola oleh VD171. Koreksi dan perbaikan dipersilakan, lihat [CONTRIBUTING.md](CONTRIBUTING.md)._
