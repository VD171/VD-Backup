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

> **Languages:** [English](../AI-AGENTS.md) · [العربية](../ar/AI-AGENTS.md) · [Čeština](../cs/AI-AGENTS.md) · [Deutsch](../de/AI-AGENTS.md) · [Español](../es/AI-AGENTS.md) · [فارسی](../fa/AI-AGENTS.md) · [Français](../fr/AI-AGENTS.md) · [हिन्दी](../hi/AI-AGENTS.md) · Bahasa Indonesia · [Italiano](../it/AI-AGENTS.md) · [日本語](../ja/AI-AGENTS.md) · [한국어](../ko/AI-AGENTS.md) · [Nederlands](../nl/AI-AGENTS.md) · [Polski](../pl/AI-AGENTS.md) · [Português](../pt/AI-AGENTS.md) · [Русский](../ru/AI-AGENTS.md) · [Svenska](../sv/AI-AGENTS.md) · [ไทย](../th/AI-AGENTS.md) · [Türkçe](../tr/AI-AGENTS.md) · [Українська](../uk/AI-AGENTS.md) · [Tiếng Việt](../vi/AI-AGENTS.md) · [中文](../zh/AI-AGENTS.md)

---

# Mengendalikan VDBackup dari agen AI

VDBackup dibangun agar asisten atau agen AI dapat mengelola **setiap** konten dan
tindakan modul secara headless, dengan cara yang sama seperti orang melakukannya melalui WebUI.
WebUI hanyalah salah satu klien dari sebuah JSON API kecil, agen Anda adalah klien lainnya. Gunakan API,
jangan scrape WebUI.

## Kontrak

Semuanya melewati satu titik masuk, dijalankan sebagai root di perangkat:

```
sh /data/adb/modules/vdbackup/scripts/helper.sh <verb> <base64(JSON-args)>
```

- Argumen berupa satu objek JSON, **base64-encoded**, diteruskan sebagai satu token argv.
- Perintah mencetak **satu objek JSON** di stdout: `{"ok":true,...}` atau
  `{"ok":false,"code":"ERR_...","message":"..."}`. Parse itu, jangan pernah scrape teks.
- Operasi panjang (`backup`, `restore`, `import` dan setiap verba lain yang menurut tabel di bawah mengembalikan
  `{ok,opid}`) menjawab `{"ok":true,"opid":"..."}` seketika dan berjalan **terlepas** (tetap bertahan meski
  pemanggil/WebUI menghilang). Poll kemajuannya, mereka belum selesai saat panggilan kembali.
- `progress` dan `cancel` menerima **base64 dari string opid mentah**, bukan objek JSON.
- Sebuah restore yang selesai dapat membawa `warn` non-fatal bersama `ok:true`: `WARN_KEYSTORE_SECRETS`
  (ada kunci KeyStore atau akun aplikasi yang tidak dapat dikembalikan, pengguna
  mungkin perlu masuk lagi) atau `WARN_KEYSTORE_BACKEND_CHANGED` (backend KeyStore/KeyMint berubah sejak
  backup, sehingga rahasia tersebut pasti hilang). Tampilkan itu, jangan perlakukan sebagai kegagalan.
  `WARN_ACCESS_NOT_RESTORED` berarti aplikasi sudah kembali, tetapi Android menolak mengembalikan akses notifikasi atau aksesibilitasnya, jadi pengguna harus mengaktifkannya lagi.
- Setiap operasi berakhir dengan sebuah hasil. Operasi yang dibatalkan selesai dengan `done:true`, `ok:false` dan
  `ERR_CANCELLED`, dan yang worker-nya mati (misalnya dimatikan oleh sistem) selesai dengan `ERR_WORKER_DIED`.

Sebuah helper kecil untuk shell Anda:

```sh
b64() { printf '%s' "$1" | base64 -w0; }
H=/data/adb/modules/vdbackup/scripts/helper.sh
sh "$H" backup "$(b64 '{"package":"com.example.app","mode":"full"}')"
```

Untuk mengendalikannya dari workstation, jalankan itu melalui saluran root biasa Anda ke perangkat
(adb shell sebagai root, atau setup SSH-ke-root). Modul ini menyertakan biner yang dibundel, jadi
setelah terpasang ia **tidak butuh internet** untuk backup/restore lokal, hanya tujuan
cloud (`rclone`/`restic`/ssh) yang berkomunikasi dengan jaringan.

## Verb

| Verb | Args (JSON) | Returns |
|------|-------------|---------|
| `ping` | `{}` | `{ok,version,abi,crypto_ok}` (`crypto_ok` = alat yang dibutuhkan enkripsi frasa-sandi tersedia) |
| `overview` | `{user?}` | `{ok:true,apps,instances,path_backups,jobs,backups_size,free,total}` jumlah (ukuran dalam byte): aplikasi yang punya backup, total instansi backup, backup path mandiri, pekerjaan terjadwal, total ukuran backup, dan ruang bebas/total dari sistem berkas backup. Tidak terlepas, langsung kembali, dipakai oleh ringkasan beranda WebUI. |
| `config-get` | `{}` | objek config mentah, tanpa pembungkus `ok` (`{}` jika belum ada yang tersimpan) |
| `config-set` | objek config, atau hanya kunci yang akan diubah | `{ok,saved}` digabungkan ke config tersimpan, jadi kunci yang tidak Anda sertakan tetap dipertahankan. Daftar serta peta per-aplikasi `app_items`, `app_tags` dan `app_note` diganti secara utuh, jadi kirimkan lengkap: entri yang Anda lewatkan akan dihapus |
| `keygen` | `{}` | `{ok,created,public}` atau `{ok,exists,public}` membuat keypair `age` perangkat, yang hanya menyegel daftar di perangkat untuk backup terenkripsi. Backup itu sendiri dienkripsi dengan frasa-sandi, dan keypair ini dibuat sendiri saat pertama kali dibutuhkan |
| `list-apps` | `{user?}` | `{ok,source,apps:[{package,label,system,versionCode}]}`. Saat pembantu framework tidak tersedia (`source:"shell"`) setiap entri hanya berisi `{package,base}` |
| `installed-packages` | `{}` | `{ok,packages}` nama paket yang terpasang untuk pengguna Android mana pun, dalam satu panggilan cepat. Jika ada daftar yang tidak dapat dibaca, seluruh panggilan gagal |
| `icon` | `{package,user?,vc?}` | `{ok,package,icon}` (PNG base64, di-cache per package+`vc`) |
| `backup` | lihat di bawah | `{ok,opid}` (terlepas) |
| `restore` | lihat di bawah | `{ok,opid}` (terlepas) |
| `import` | `{from,ref,password,salt,user}` | `{ok,opid}` (terlepas) |
| `import-scan` | `{from,path}` | `{ok,from,backups:[...]}` |
| `progress` | base64(opid) | `progress-<opid>.json` yang live |
| `cancel` | base64(opid) | `{ok,cancelled}` |
| `list-ops` | `{}` | `{ok,ops:[...]}` (reattach setelah tersambung kembali) |
| `icons` | `{user?,items:[{package,vc}]}` | `{ok,icons:{<package>:<b64>}}` versi batch dari `icon`, paket tanpa ikon tidak disertakan |
| `list-backups` | `{package?,user?}` | `{ok,backups:[{ref,package,label,versionName,versionCode,created_at,mode,note,tags,pinned,encrypted,locked,items}]}` (`encrypted` = metadata tersegel, `locked` = terenkripsi dan perangkat ini tidak bisa membaca bahkan stub daftarnya, mis. sebuah backup dari perangkat lain, ia tetap dipulihkan dengan frasa-sandi). Entri Mirror juga membawa `dest`. `keystore_secrets` dan `keystore_backend` menunjukkan apakah aplikasi menyimpan rahasia KeyStore dan pada backend yang mana |
| `backup-index` | `{user?}` | `{ok,index:{<package>:<versionCode>}}` peta versionCode-terbaru-per-paket yang cepat untuk badge dan filter tab Aplikasi, tanpa biaya `list-backups` penuh, sebuah mirror (tanpa versionCode di nama dirnya) dipetakan ke `0`, yang diperlakukan UI sebagai sudah dibackup, tidak pernah sebagai versi usang |
| `note-set` | `{ref,note?,tags?}` | `{ok}` menetapkan atau menghapus nama khusus cadangan (`note`) dan `tags` bebas, disimpan dalam berkas pendamping yang ikut bersama cadangan, dapat dicari dari `list-backups`. `ref` harus berada di store internal atau tujuan lokal yang dikonfigurasi |
| `pin-set` | `{ref,pinned}` | `{ok,pinned}` menyematkan atau melepas sematan sebuah cadangan agar retensi (`prune`) tidak pernah menghapusnya, sebuah penanda `.pinned` di dir cadangan yang ikut bersamanya saat ekspor/impor, aturan `ref` yang sama seperti `note-set` |
| `list-users` | `{}` | `{ok,users:[{id,name}]}` pengguna Android perangkat (multi-pengguna). |
| `list-dirs` | `{path, files?}` | `{ok,path,parent,dirs:[...],files?:[...]}` subdirektori dari sebuah path (pemilih berkas/folder), berikan `files:true` untuk juga mencantumkan berkas, untuk input yang memilih sebuah berkas. |
| `make-dir` | `{path, name}` | `{ok,path}` membuat subfolder dalam sebuah path penyimpanan (aksi Folder baru dari pemilih), dibatasi pada penyimpanan, menolak nama yang mengandung garis miring. |
| `path-list` | `{user?}` | `{ok,backups:[{ref,source,created_at,encryption,compression,encrypted,locked}]}` cadangan folder/berkas mandiri. |
| `provenance` | `{}` | manifes audit biner bawaan (`PROVENANCE.json`). |
| `backup-info` | `{ref,password?}` | `{ok,...}` detail lengkap satu backup (versi, sumber pemasangan, keadaan, tanggal, mode, ukuran, item, jumlah izin, perangkat, `keystore_secrets`, `keystore_backend`). Untuk backup terenkripsi ia mengembalikan `encrypted:true`, `unlocked:false` dan field tingkat-stub saja. Berikan frasa-sandi sebagai `password` untuk membaca detail tersegel tanpa merestore (`unlocked:true`, atau `ERR_CRYPTO_PASS` jika salah). `keystore_secrets` = aplikasi menyimpan rahasia di balik kunci Android KeyStore yang tidak dapat dibawa oleh backup mana pun, `keystore_backend` = tanda tangan backend KeyStore/KeyMint pada saat backup |
| `keystore-info` | `{}` | `{ok,backend}` tanda tangan backend KeyStore/KeyMint yang aktif (mis. `teesim:77+trickystore`, atau `stock`). Mengganti backend membatalkan setiap kunci yang dibuat di bawah backend lama, sehingga aplikasi dengan rahasia berbasis KeyStore (login) ter-logout, gunakan ini untuk menunjukkan kepada pengguna apa yang bergantung pada rahasia tersebut. |
| `backup-icon` | `{ref}` | `{ok,icon}` PNG base64 dari manifest (berfungsi saat aplikasi sudah dicopot) |
| `backup-icons` | `{refs:[...]}` | `{ok,icons:{<ref>:<b64 or "">}}` `backup-icon` yang di-batch, `""` = tanpa ikon, ref tak dikenal ditinggalkan |
| `delete-backup` | `{ref,force?}` | `{ok,deleted}` (ref harus berada di bawah direktori backups). Menolak dengan `ERR_BASE_IN_USE` jika ada cadangan diferensial yang dibangun di atasnya, `force:true` tetap menghapusnya. |
| `prune` | `{package,user?,keep}` | `{ok,pruned:[...]}` simpan N terbaru dari sebuah paket. Hanya bekerja pada store internal: backup yang disimpan di tujuan lokal lain atau di remote tidak pernah dipangkas. Backup yang disematkan, dan Full yang masih dibutuhkan sebuah Diferensial, selalu disimpan |
| `integrity-sweep` | `{user?}` | `{ok,opid}` (terlepas) memeriksa ulang setiap backup aplikasi Full dan Diferensial yang tersimpan, serta backup khusus, folder, /data/adb, dan brankas KeyStore, di store internal dan di tujuan lokal. Arsip backup teks biasa di-hash ulang terhadap checksum yang dicatat saat penulisan, dan APK-nya, yang tidak punya checksum tercatat, diuji terhadap kerusakan. Yang terenkripsi (tanpa passphrase) diperiksa apakah ada file kosong, dan apakah ada arsip data yang hilang jika perangkat ini yang membuatnya. Mirror tidak dicakup. Hanya-baca, selalu selesai ok, hitungannya mendarat di `sweep_result.json`, baca dengan `sweep-result` |
| `sweep-result` | `{}` | `{ok,result}` hitungan sweep integritas terakhir (`{checked,ok,failed:[{package,backup,problem}]}`), atau `result:null` jika belum ada yang berjalan |
| `log-read` | `{limit?}` | `{ok,entries:[...]}` log audit, terbaru lebih dahulu |
| `log-export` | `{user?}` | `{ok:true,path}` (path absolut dari `.txt` yang ditulis di bawah direktori backup) atau `{ok:false,code:"ERR_LOG_EXPORT"}`. Menulis header build/perangkat, 200 entri aktivitas terakhir, serta log operasi dan snapshot progres terbaru ke satu berkas teks yang terlihat pengguna untuk laporan bug. Nama aplikasi, tujuan, dan path disamarkan. Tidak terlepas, langsung kembali. |
| `log-clear` | `{}` | `{ok,cleared}` menghapus log aktivitas (`audit.jsonl`), menyimpan satu stempel yang mencatat penghapusan dan kapan, sehingga penghapusan itu sendiri dapat diaudit |
| `special-categories` | `{user?}` | `{ok,categories:[{id,available}]}` (messages/rcs/contacts/wifi/bluetooth/calendar/wallpaper/dns/system_settings, yang terakhir juga ditandai `opt_in`) |
| `special-backup` | `{categories,compression?,encrypt_data?,password?,portable?,system_settings?,dest?,user?}` | `{ok,opid}` backup sistem-wide (terlepas). `dest` boleh berupa tujuan lokal seperti kartu SD, tujuan cloud ditolak dengan `ERR_DEST_INCOMPAT` dan volume lepasan yang tidak ter-mount ditolak dengan `ERR_DEST_AUTH`. Kategori `system_settings` juga membutuhkan `system_settings:true`, lihat di bawah |
| `special-restore` | `{ref,confirm:true,categories?,password?,system_settings?,user?}` | `{ok,opid}` (butuh-reboot, `confirm` membatasinya). Merestore ke pengguna yang menjadi asal backup itu, `user` hanya dipakai saat backup tidak mencatat penggunanya |
| `special-list` | `{user?,dest?}` | `{ok,backups:[{ref,created_at,categories,encrypted,locked}]}` dari store internal, atau dari tujuan lokal yang disebut di `dest` |
| `special-import` | `{ref,categories?,password?,user?}` | `{ok,opid}` (terlepas) MERGE lintas-perangkat dari sidecar `sms`/`calls`/`calendar` sebuah backup khusus (internal atau di tujuan lokal) ke dalam provider live melalui `content insert`, aditif sehingga bisa menduplikasi baris. Baris yang teksnya membawa pergantian baris, atau yang ditolak provider, dilewati dan dihitung. `contacts` hanya memasukkan log panggilan, entri kontak dan `rcs` tidak didukung dan dilaporkan demikian, hitungan per-kategori mendarat di `import_result.json`, baca dengan `import-result` |
| `import-result` | `{}` | `{ok,result}` hitungan special-import lintas-perangkat terakhir (`{imported:[{category,status,count,skipped}]}`, `status` adalah `imported`, `locked`, `unsupported` atau `no_calendar`), atau `result:null` jika belum ada yang berjalan |
| `path-backup` | `{path,compression?,encrypt_data?,password?,dest?,user?}` | `{ok,opid}` membackup sembarang path absolut sebagai `tar.zst`+`manifest.json` di bawah `.paths/` (terlepas). Dienkripsi saat `encrypt_data` bernilai true atau saat `password` dikirim |
| `path-restore` | `{ref,confirm:true,password?}` | `{ok,opid}` merestore sebuah backup path ke lokasi aslinya (`confirm` membatasinya, terlepas) |
| `adb-list` | `{path?}` | `{ok,path,entries:[{name,type,size,has_children}]}` satu level lazy dari pohon /data/adb (default `/data/adb`), untuk pemilih. |
| `adb-du` | `{path}` | `{ok,path,size}` ukuran byte rekursif satu subpohon /data/adb, sesuai permintaan. |
| `adb-backup` | `{paths?,exclude?,compression?,encrypt_data?,password?,dest?}` | `{ok,opid}` membackup /data/adb, total (hilangkan `paths`) atau sub-path yang dipilih, dengan fidelitas SELinux/pemilik per-file, di bawah `.adb/` (terlepas) |
| `adb-restore` | `{ref,paths?,confirm:true,password?}` | `{ok,opid}` merestore sebuah backup /data/adb DI ATAS pohon hidup, total atau sub-path yang dipilih, mempertahankan konteks tiap file (tidak pernah chcon menyeluruh), `confirm` membatasinya (terlepas) |
| `adb-backups` | `{}` | `{ok,backups:[{ref,created_at,mode,paths,encryption,encrypted,locked}]}` backup sistem file /data/adb. |
| `adb-index` | `{ref,password?}` | `{ok,lines:[...]}` daftar file verbose tersimpan sebuah backup, untuk pemilih pohon restore. Backup terenkripsi juga menyegel daftar ini, jadi ia membutuhkan `password`. |
| `keystore-backup` | `{password}` | `{ok,opid}` mengambil snapshot KeyStore perangkat (`/data/misc/keystore`) + kripto backend KeyMint aktif sebagai satu kesatuan, SELALU dienkripsi dengan frasa-sandi (materi kunci mentah), di bawah `.keystore/` (terlepas). Materi pemulihan perangkat agar login aplikasi yang terikat ke KeyStore dapat bertahan dari wipe. |
| `keystore-restore` | `{ref,confirm:true,password}` | `{ok,opid}` merestore sebuah brankas. Menolak dengan `ERR_KS_BACKEND_MISMATCH` jika backend berubah (kunci tidak akan terdekripsi), mengambil snapshot keystore saat ini untuk rollback, dan menerapkan pertukaran pada reboot BERIKUTNYA (post-fs-data, sebelum keystore2 membuka db). Selesai dengan `WARN_KS_REBOOT`. Jika kunci layar atau instalasinya berbeda, hanya kunci aplikasi yang terpasang yang dikembalikan, langsung saat sistem berjalan, dan operasi selesai dengan `WARN_KS_APPS`, atau `ERR_KS_OTHER_LOCK` bila brankas tidak mencatat aplikasinya. `confirm` membatasinya (terlepas). |
| `keystore-backups` | `{}` | `{ok,backend,backups:[{ref,created_at,keystore_backend,sha256}]}` backup brankas lokal + backend yang berjalan sekarang. |
| `keystore-safeguard` | `{}` | `{ok,saved\|skipped}` membuat snapshot keystore (+ kripto backend) yang proaktif, lokal, hanya-root, keep-last-N dan diketahui-baik, dideduplikasi berdasarkan sha. Dijalankan saat boot oleh `service.sh`, dapat dinonaktifkan via config `keystore_safeguard=false`, kedalaman via `keystore_safeguard_keep` (default 3). |
| `keystore-safeguards` | `{}` | `{ok,backend,safeguards:[{ref,ts,backend,size}]}` pengaman proaktif (terbaru dulu). |
| `keystore-safeguard-restore` | `{ref,confirm:true}` | `{ok,opid}` merestore sebuah pengaman (gerbang backend + rollback + penerapan-saat-reboot yang sama dengan `keystore-restore`). Selesai dengan `WARN_KS_REBOOT` (terlepas). |
| `keystore-app-check` | `{package,user?}` | `{ok,keystore}` pra-pemeriksaan hanya-baca: apakah aplikasi yang terpasang menyimpan rahasia berbasis KeyStore (penanda `shared_prefs` atau kunci `keystore2` untuk uid-nya), sehingga dialog backup dapat memperingatkan sebelum backup, bukan hanya di detail backup setelahnya. |
| `sysmount-status` | `{}` | `{ok,nomount,nm,ksu,live_capable,metamodule}` (`metamodule` = metamodul mount yang aktif, kosong jika tidak ditemukan) |
| `sysmount-add` / `sysmount-del` / `sysmount-list` | `{package,priv?,force?}` | me-mount aplikasi terpasang sebagai aplikasi sistem (sub-modul systemless, live via NoMount jika tidak maka boot berikutnya), `priv:true` menyajikannya dari `/system/priv-app` dan menulis daftar izin privapp-permissions-nya secara otomatis. `sysmount-add` mengembalikan `{ok,package,location,live,reboot_needed,install_source,install_source_opid,privapp_perms,hide_hint}` dan juga membersihkan sumber pemasangan tercatat aplikasi itu. Mengembalikan `ERR_SYSMOUNT_BUSY` selama perubahan kaitan lain sedang berjalan, dan `ERR_ALREADY_MOUNTED` (dengan `by` dan `sub`) ketika paket sudah di-mount di kontainer bersama, berikan `force:true` untuk menggantinya. `sysmount-del` melepas satu kaitan dan, jika itu yang terakhir, menghancurkan sendiri kontainer mount yang kosong (`container_removed:true`) (`sysmount-list`: `{ok,mounts:[{package,sub}]}`) |
| `sysmount-verify` | `{package?}` | `{ok,verifies:[{package,sub,ctx_ok,mounted_system,reboot_pending,healthy}]}` kesehatan setiap mount (semua, atau satu): `ctx_ok` adalah label SELinux `system_file` yang dibutuhkan PMS, `mounted_system` adalah apakah PMS sudah menyajikannya dari `/system`, `reboot_pending` adalah menunggu reboot. Sumber pemasangan (petunjuk) diperiksa oleh `install-source-status` |
| `sysmount-gc` | `{}` | `{ok,container_removed}` penyembuhan-diri: menghapus kontainer mount jika tidak ada mount tersisa (mis. pengguna menghapus sendiri aplikasi yang di-mount). Berjalan saat boot dan dapat dipanggil dari UI |
| `hma-status` | `{packages:[...]}` | `{ok,hma_installed,config,results:[{package,hidden}]}` hanya-baca: apakah paket yang diberikan dikonfigurasi untuk disembunyikan di HMA-OSS? Sebuah paket `hidden` jika ada di `appList` dari template blacklist atau di `extraAppList` per-target mana pun dari konfigurasi live. Tidak pernah mengubah HMA-OSS (menyembunyikan tetap tugas pengguna), dipakai untuk memverifikasi dan mengingatkan, bukan untuk bertindak |
| `sysmount-migrate` | `{}` | `{ok,migrated}` sekali-saja, idempoten: memindahkan mount dari modul per-alat lama ke modul armada bersama `vdsysmount` (kedua modul VD me-mount aplikasi di sini). Transisi NoMount berlangsung live, sebuah metamodul overlay mengambil alih pada reboot berikutnya (modul lama ditandai untuk dihapus). Berjalan saat boot |
| `sysmount-apk` | `{apk,splits?,priv?,package?,force?}` | me-mount file APK sideload langsung sebagai aplikasi sistem tanpa memasangnya terlebih dahulu (`splits` adalah array jalur split-APK yang di-mount bersama base, `force:true` menggantikan mount yang sudah ada, jika tidak mengembalikan `ERR_ALREADY_MOUNTED` dengan `by` dan `sub`) (tanpa pm-install, tanpa entri /data), mount yang baru tidak mencatat sumber pemasangan, jadi tampak bawaan, `priv:true` menyajikannya dari `/system/priv-app` tetapi TIDAK membuat daftar izin privapp-permissions secara otomatis (paket tidak dipasang terlebih dahulu), folder mount dinamai menurut `package` jika diberikan, jika tidak menurut basename APK. Mengembalikan `{ok,folder,location,live,reboot_needed,privapp_autogen,hide_hint}`, `hide_hint` meminta UI menyarankan menyembunyikan aplikasi sistem baru dengan HMA-OSS dan jalur mount-nya dengan SUSFS |
| `install-source-status` | `{package}` | `{ok,installer,initiating,originating,package_source,system,system_mounted,is_tell}` sumber pemasangan live sebuah aplikasi dan apakah itu sebuah petunjuk yang membongkar (aplikasi sistem yang masih membawa installer toko), hanya-baca, sama untuk setiap pengguna |
| `install-source` | `{package,mode:"clear"\|"store",installer?}` | `{ok,opid}` menyetel atau membersihkan sumber pemasangan tercatat dari aplikasi terpasang (terlepas). `clear` membuatnya tampak seperti aplikasi sistem, `store` menyetel installer dan paket penginisiasi ke Play Store. Basis data paket dibackup terlebih dahulu, berlaku setelah reboot |
| `verifier-health` | `{}` | `{ok,package_verifier_enable,user_consent,adb_installs,is_tell}` laporan hanya-baca dari pengaturan verifier saat-pemasangan, `is_tell` bernilai true saat knob lama `package_verifier_enable` hadir dan bukan `1` (sebuah petunjuk fidelitas yang mungkin ditinggalkan build lama), dapat dibersihkan ke keadaan stock-absent |
| `verifier-clean` | `{}` | `{ok,cleaned}` hanya-dipicu-pengguna (tidak pernah otomatis): menghapus pengaturan lama sisa `package_verifier_enable` agar kembali ke stock-absent, knob modern dibiarkan tak tersentuh |
| `companion-status` / `companion-install` | `{}` | status pendamping Google Drive `{ok,installed,bundled,versionCode}` / pemasangan sesuai permintaan `{ok,installed,hma}` |
| `telegram-check` | `{}` | `{ok,is_auth}` status sesi Telegram, ditambah akun dan kanal setelah masuk. `is_auth:true` berarti sudah masuk, `ok:true` saja belum |
| `telegram-send-code` / `telegram-sign-in` | `{phone}` / `{phone,code,password?}` | login Telegram, `sign-in` mengembalikan `2FA_REQUIRED` jika akun punya 2FA dan `password` tidak ada |
| `telegram-logout` | `{}` | `{ok,loggedout}`, menghapus sesi Telegram |
| `telegram-list` | `{}` | `{ok,backups:[{message_id,name,size,date}]}`, cadangan yang tersimpan di kanal Telegram (namanya berbentuk `<pkg>__<ts>_<vc>.vdb.tar`) |
| `telegram-pull` | `{message_id,name,user?}` | `{ok,opid}` mengunduh cadangan dari Telegram ke penyimpanan lokal (detached), lalu dipulihkan lewat alur `restore` normal |
| `telegram-delete` | `{message_id}` | `{ok,deleted:[...]}` menghapus cadangan dari kanal Telegram berdasarkan `message_id` (batch: dipisah koma) |
| `rclone-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,rref,package,tsvc,kind?,name?}]}`, cadangan Full yang disimpan hanya-remote pada tujuan rclone (`dest` adalah id tujuan, `rref` adalah `<pkg>/<ts_vc>`). Mirror di sana disertai `mode:"mirror"`, `user`-nya, dan nama paket sebagai `rref`. Tujuan yang belum punya cadangan mengembalikan daftar kosong, yang gagal mengembalikan `ERR_DEST_UNREACH`, `ERR_DEST_TIMEOUT`, `ERR_DEST_AUTH` (login ditolak), `ERR_DEST_DENIED`, atau `ERR_DEST_PATH`. `timeout` dalam detik (default 30) |
| `rclone-pull` | `{dest,rref,user?}` | `{ok,opid}` mengunduh cadangan rclone yang disimpan hanya-remote ke penyimpanan lokal (detached), lalu dipulihkan lewat alur `restore` normal |
| `rclone-delete` | `{dest,rref}` | `{ok,deleted}` menghapus satu cadangan dari remote rclone, `rref` harus tepat `<pkg>/<ts_vc>`. Untuk menghapus Mirror, kirim `{dest,rref:"<pkg>",mode:"mirror",user?}` |
| `snapshot-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,snapshot,sid,package,tsvc,host,user,size}]}` snapshot restic yang dibuat alat ini pada sebuah tujuan restic (`dest` adalah id tujuan, `snapshot` adalah id pendek restic, `package` berasal dari tag per-paket snapshot). WebUI menggabungkannya dengan daftar rclone dan Drive |
| `gdrive-list` | `{dest}` | `{ok,dest,backups:[{dest,rref,package,tsvc,folder}]}` cadangan Full yang disimpan pada sebuah tujuan Google Drive (via aplikasi pendamping), `rref` adalah `<pkg>/<ts_vc>` dan `folder` adalah id folder Drive yang diambil `gdrive-pull`/`gdrive-delete`, atau `{ok:false,code:"ERR_DRIVE"}` |
| `gdrive-pull` | `{dest,rref,folder,user?}` | `{ok,opid}` (terlepas) mengunduh sebuah cadangan Drive yang hanya-remote ke penyimpanan lokal (`rref` adalah `<pkg>/<ts_vc>`, `folder` adalah id folder Drive dari `gdrive-list`), lalu dipulihkan lewat alur `restore` normal |
| `gdrive-delete` | `{dest,folder}` | `{ok,deleted}` menghapus satu cadangan dari sebuah tujuan Google Drive berdasarkan id `folder` Drive-nya |
| `dests-list` / `dest-add` / `dest-test` / `dest-del` | `{}` / `{id,type,...}` / `{id,timeout?}` / `{id,force?}` | pengelolaan tujuan. `type` adalah `local` (`path`), `rclone` (`remote`, `path?`), `restic` (`repo`, `password`), `gdrive` (`path?`) atau `telegram` (`path?` = nama atau id kanal). `dests-list` mengembalikan `{ok,dests:[...]}`, `dest-add` mengembalikan `{ok,saved,removable}` (`removable:true` = kartu SD atau drive USB yang tidak terenkripsi), `dest-test` mengembalikan `{ok,reachable}`, dan `dest-del` menolak tujuan lokal yang masih menyimpan backup aplikasi dengan `ERR_DEST_HAS_BACKUPS` kecuali dengan `force:true` |
| `remote-add` / `remote-list` / `remote-del` | `{name,backend,params:{...}}` | pengelolaan remote rclone (membuat entri `rclone.conf` yang ditunjuk oleh dest `type:"rclone"`), `backend` bisa berupa backend rclone apa pun, tanpa daftar putih (`{ok,name,backend}` / `{ok,remotes:[{name,type}]}` / `{ok,deleted}`) |
| `remote-authorize` | `{backend,client_id?,client_secret?}` | `{ok:true,url}` (mesin sudah membuka browser ponsel ke URL persetujuan itu lewat Android VIEW intent) atau `{ok:false,code:"ERR_AUTHORIZE"}`. Menjalankan `rclone authorize <backend>` pada server callback lokal (`127.0.0.1:53682`) untuk OAuth di perangkat. |
| `remote-authorize-poll` | `{}` | `{ok:true,done:false,url}` selama menunggu, `{ok:true,done:true,token}` setelah pengguna menyetujui (`token` yang diteruskan ke `remote-add`), atau `{ok:false,code:"ERR_AUTHORIZE"}`. |
| `remote-authorize-cancel` | `{}` | `{ok:true,cancelled:true}`, menghentikan otorisasi yang tertunda. |
| `cloud-status` | `{}` | `{ok,rclone,restic,fetchable,size}` (apakah biner `rclone`/`restic` tersedia, apakah edisi `lite` ini bisa mengambilnya, ukuran unduhan dalam byte) |
| `cloud-fetch` | `{}` | `{ok,opid}` (terlepas) mengunduh+memverifikasi+memasang addon `rclone`/`restic` pada edisi `lite` |
| `schedule-set` / `schedule-list` / `schedule-delete` | lihat di bawah | pekerjaan terjadwal (sebuah backup atau sebuah restore, menargetkan satu aplikasi, sekumpulan, atau semua aplikasi) (`{ok,job}` / `{ok,jobs:[...]}` / `{ok,deleted}`) |
| `scheduler-tick` | `{}` | `{ok,now,checked,ran,auto}` menjalankan pekerjaan yang jatuh tempo + menerapkan retensi + observer pencadangan otomatis (heartbeat boot memanggil ini). Mengembalikan `{ok,skipped:"ce_locked"}` sebelum pembukaan kunci pertama |
| `update-check` | `{timeout?}` | `{ok,current_version,current_code,latest_version,latest_code,update_available,zipUrl,changelog,notes}` (tidak terlepas, langsung kembali, `ERR_UPDATE_CHECK` saat gagal, lihat di bawah) |
| `backup-batch` | `{packages:[...], ...backup args}` | `{ok,opid}` (detached) mencadangkan banyak aplikasi dalam satu op terpisah, progres membawa `n`/`of`. Kegagalan per aplikasi tidak menghentikan batch. |
| `restore-batch` | `{refs:[...],batch_password?,ssaid_pkgs?, ...restore args}` | `{ok,opid}` (detached) memulihkan banyak cadangan dalam satu op terpisah, progres membawa `n`/`of`. Kegagalan per aplikasi tidak menghentikan batch. `batch_password` dicoba pada aplikasi yang frasa sandi tersimpannya tidak berfungsi, `ssaid_pkgs` mencantumkan satu-satunya aplikasi yang SSAID-nya dipulihkan. |
| `list-volumes` | `{}` | `{ok,volumes:[{path,removable,id?}]}` volume penyimpanan untuk pemilih folder: internal plus SD/USB lepasan. |
| `config-export` | `{password,dest?}` | `{ok,opid}` (detached) mengekspor konfig, tugas, tujuan, kredensial, dan kunci ke satu berkas terenkripsi frasa sandi di bawah `.export/` di folder cadangan, atau di tujuan lokal yang disebut di `dest` (tujuan cloud ditolak). Info masuk Telegram tidak disertakan. |
| `config-import` | `{ref,password}` | `{ok,opid}` (detached) menggabungkan berkas konfig yang diekspor kembali ke perangkat ini. Entri dengan nama yang sama diganti oleh yang diimpor, yang lainnya dipertahankan. Kunci enkripsi milik perangkat ini tetap ada, dan kunci yang diimpor ditambahkan ke dalamnya. |
| `config-exports` | `{dest?}` | `{ok,exports:[{ref,name,size}]}` mencantumkan berkas konfig terenkripsi yang tersedia untuk diimpor. |
| `wipe-credentials` | `{}` | `{ok,wiped}` menghapus setiap info masuk tersimpan: kata sandi tujuan, frasa sandi bawaan, remote rclone, sesi Telegram, dan kunci enkripsi perangkat. Tujuan, tugas, dan cadangan tetap ada. |
| `reset-data` | `{config?,backups?}` | `{ok,reset}` memulai dari awal, dan tidak dapat dibatalkan (WebUI meminta konfirmasi eksplisit). Ia hanya menghapus state, kredensial, dan folder cadangan lokal milik modul ini sendiri. Ia tidak pernah menyentuh apa yang tersimpan di remote cloud. `backups:true` menghapus folder cadangan lokal. `config:true` menghapus konfig, tujuan, tugas, kunci, dan kredensial modul ini, termasuk info masuk rclone dan sesi Telegram yang tersimpan di perangkat ini. `reset` menyebut apa yang dibersihkan |
| `pass-set-global` | `{password}` | `{ok,set}` menyimpan (atau, dengan `password` kosong, menghapus) passphrase cadangan default global, hanya-root dan hanya-tulis, nilainya tidak pernah dikembalikan, `set` memberi tahu apakah satu kini tersimpan |
| `pass-set-app` | `{package,password}` | `{ok,set}` menyimpan atau menghapus passphrase default per-aplikasi (`password` kosong menghapus), dipakai untuk paket itu saat tidak ada passphrase eksplisit yang diberikan |
| `pass-status` | `{package?}` | `{ok,global,app}` apakah passphrase default global tersimpan dan, saat `package` diberikan, apakah aplikasi itu punya sendiri, hanya boolean, tidak pernah passphrase itu sendiri |
| `log-prune` | `{}` | `{ok,pruned}` memangkas log op yang sudah lama selesai, membatasi jejak audit, dan membuang ikon usang (layanan boot memanggilnya). |
| `sanitize` | `{}` | `{ok,sanitized}` menegaskan kembali visibilitas (0755) folder backup di setiap pengguna Android, sehingga pengelola berkas dapat membuka folder yang ditinggalkan hanya-pemilik oleh salinan root mentah atau backup sebelum v1.03.2, dan menjaga folder itu tidak muncul di galeri. |
| `boot-sweep` | `{}` | `{ok,reaped}` membersihkan sisa-sisa dari backup yang terputus atau dihentikan paksa (layanan boot memanggilnya), backup yang gagal atau dibatalkan sudah dibersihkan oleh worker-nya sendiri. |
| `sysrestore-sweep` / `keystore-vault-apply` | tidak ada | hook boot, tidak untuk dipanggil agen: yang pertama menerapkan data dari pemulihan sebagai aplikasi sistem yang tertunda, yang kedua menukar masuk brankas KeyStore yang disiapkan oleh `keystore-restore` |

> Mount aplikasi sistem berada di modul armada bersama `/data/adb/modules/vdsysmount` (sebuah modul payload netral yang di-seed byte-identik oleh modul VD mana pun yang me-mount lebih dulu). Asal-usul setiap mount disimpan di bawah `vdsysmount/.vdmeta/<sub>/<pkg>` (di luar pohon `system/` yang di-overlay), dan modul menghancurkan dirinya sendiri begitu tidak ada mount tersisa, dari alat mana pun.

### Field `progress`

Mem-poll `progress` mengembalikan `progress-<opid>.json` live untuk operasi tersebut. Ini adalah
**field dasar** (`item` dihilangkan setelah operasi selesai):

| Field | Tipe | Arti |
|-------|------|---------|
| `opid` | string | id operasi |
| `percent` | int | penyelesaian 0-100 |
| `phase` | string | label fase saat ini |
| `item` | string | tipe item yang sedang diproses saat ini |
| `done` | bool | true pada penulisan terminal (finish / dry-run / restore-test) |

Penulisan terminal menambahkan `ok` (bool), `code` (`ERR_NONE` saat berhasil) dan terkadang `warn`.

Sebuah operasi yang sedang berjalan juga dapat membawa field live **opsional** ini. Field tersebut
absen atau kosong saat tidak diketahui, dan **dihilangkan pada penulisan terminal** (batch yang selesai
tetap menyimpan `n` dan `of`):

| Field | Tipe | Arti |
|-------|------|---------|
| `rate` | string | kecepatan transfer, mis. `"4.2 MiB/s"` (kosong = tidak diketahui) |
| `eta` | string | perkiraan waktu tersisa, mis. `"1m12s"` (kosong = tidak diketahui) |
| `n` | int | indeks item saat ini (0 = tidak diketahui) |
| `of` | int | jumlah total item (0 = tidak diketahui) |
| `cur` | string | nama item saat ini (kosong = tidak ada) |

Transfer rclone mengisi `rate`/`eta` (percent berasal dari rclone), backup Full lokal mengisi
`n`/`of`/`cur`, dan sebuah batch mengisi `eta` dengan perkiraannya sendiri. Label fase mencakup fase segel
checksum **`verified`** dan, untuk transfer cloud, **`transfer`** serta **`mirror <item>`**.

### Args `backup`

```json
{
  "package": "com.example.app",
  "user": 0,
  "mode": "full",                 // full | snapshot | mirror | differential
  "compression": "zstd:10",       // none | lz4 | zstd[:N] | gzip
  "items": ["apk","data","data_de","obb","external","media"],
  "encrypt_data": false,
  "encrypt_apk": false,
  "password": "...",              // dibutuhkan saat encrypt_data atau encrypt_apk bernilai true,
                                  // kecuali frasa-sandi default sudah tersimpan
  "dest": "local",                // local | <destination id>
  "verify": true,                 // hash ulang setiap arsip terhadap manifest (default aktif untuk Full)
  "dry_run": false,               // true = laporkan rencana ukuran, tidak menulis apa pun
  "ssaid": false,                 // OPT-IN, lihat di bawah
  "netpolicy": false,             // OPT-IN, kebijakan jaringan khusus aplikasi itu
  "manual": false                 // true = satu backup interaktif, memakai persis item-item ini,
                                  // dihilangkan/false membiarkan config.app_items (peta item per-aplikasi) menggantikan
                                  // set ini pada jalannya backup massal, otomatis, dan terjadwal
}
```

Meminta enkripsi tanpa frasa-sandi, dan tanpa frasa-sandi default tersimpan, gagal dengan
`ERR_CRYPTO_PASS`. Tidak ada yang ditulis tanpa enkripsi: mode yang tidak bisa dienkripsi menolak
pekerjaan itu dengan `ERR_MIRROR_ENC` atau `ERR_DIFF_ENC`.

`restore`/`import` menerima `{ref}` (direktori backup / ref scan). `restore` juga menerima:
`"items"` (subset dari tipe item backup yang akan direstore, hilangkan untuk semua, daftar kosong ditolak dengan `ERR_RESTORE`), `"test": true`
(ekstrak ke direktori temp dan verifikasi, tanpa menyentuh aplikasi yang live), `"password"` untuk
backup terenkripsi, `"ssaid"` dan `"netpolicy"` (keduanya opt-in), dan opsi sumber-pemasangan
`"spoof_installer"` (default dari config, menyetel installer ke Play Store saat pemasangan) serta
`"deep_spoof": true` (opt-in tingkat lanjut, juga memalsukan paket penginisiasi dan sumber paket dengan
mengedit basis data paket, berlaku setelah reboot), `"as_system": true` (me-mount APK yang dibackup sebagai aplikasi sistem alih-alih memasangnya, sehingga aplikasi menjadi aplikasi sistem pada reboot berikutnya, ketika sebuah hook boot menerapkan data yang dibackup sebagai restore data-saja, dengan data terenkripsi yang tidak ditangguhkan melainkan dipulihkan secara manual setelah reboot), dan `"data_only": true` (memulihkan hanya data ke aplikasi yang sudah ada, dipakai oleh hook boot itu). `sysrestore-sweep` adalah hook boot itu sendiri (dijalankan dari service.sh saat boot, menerapkan setiap restore-sebagai-sistem yang tertunda begitu aplikasi punya uid). `import` menerima `"from": "neo" | "databackup"` dan,
untuk backup Neo terenkripsi, `"password"`.

Snapshot atau mirror direstore berdasarkan tujuan dan paket, tanpa `ref`: kirim
`{"mode":"snapshot","dest":"<id>","package":"com.example.app","snapshot":"<id>"}` (hilangkan
`snapshot` untuk yang terbaru dari paket itu) atau
`{"mode":"mirror","dest":"<id>","package":"com.example.app"}`, ditambah `"user"` jika bukan
pemiliknya. Mirror juga mematuhi `"items"`.
Pada tujuan bersama, setiap pengguna Android memiliki Mirror aplikasi yang terpisah.
`"test": true` hanya untuk backup dengan `ref`, snapshot atau mirror menolaknya dengan `ERR_INVALID_ARGS`.
Restore memeriksa semuanya sebelum perubahan pertamanya: jika ruang tidak cukup, ia gagal dengan
`ERR_RESTORE_SPACE`, dan jika tidak satu pun `items` yang diminta ada di backup, dengan `ERR_NO_ITEMS`.
Dalam kedua kasus itu aplikasi tidak disentuh.

### Args `schedule-set`

Sebuah pekerjaan terjadwal memilih **satu** target dan sebuah **action**:

```json
{
  "id": "nightly-games",
  "action": "backup",             // "backup" (default) | "restore"
  "package": "com.example.app",   // satu aplikasi   (ATAU)
  "packages": ["com.a","com.b"],  // sekumpulan aplikasi   (ATAU)
  "all": true,                    // semua aplikasi yang diinstal pengguna, dikurangi daftar aplikasi-yang-dikecualikan
  "user": 0,                      // satu pengguna Android untuk dibackup (default 0, pemiliknya)
  "users": "all",                 // ATAU beberapa pengguna: "all" (setiap pengguna saat dijalankan) | [0, 10]
  "cron": "daily",                // hourly | daily | weekly
  "at": "02:30",                  // HH:MM
  "mode": "full",
  "dest": "local",
  "keep": 5,
  "items": ["apk","data"],
  "require_wifi": false,          // gerbang: jalankan hanya di Wi-Fi
  "require_charging": false,      // gerbang: jalankan hanya saat mengisi daya
  "min_battery": 0,               // gerbang: jalankan hanya pada level baterai ini atau lebih % (0-100)
  "days": [1,2,3,4,5]             // gerbang: jalankan hanya pada hari-hari ini (0=Minggu)
}
```

Berikan tepat **satu** dari `package`, `packages` atau `all` untuk target. Sebuah pekerjaan `backup`
mempertahankan `mode`/`dest`/`keep`/`items` seperti biasa (hilangkan `items` untuk semuanya). Aplikasi yang punya
set sendiri di peta config `app_items` memakai set itu. `keep` hanya memangkas store internal, jadi salinan yang
hanya ada di tujuan lokal lain atau di remote tidak dipangkas. Sebuah pekerjaan `restore` (`action: "restore"`)
merestore backup **terbaru** dari setiap aplikasi target (atau sebuah `ref` eksplisit) dan
**menimpa data aplikasi saat ini pada setiap jalannya**: ini disengaja dan opt-in, jadi setel hanya atas
permintaan langsung pengguna.

"Terbaru" dicari di store internal dan di tujuan lokal yang sudah diatur, dan hanya di antara backup dari
pengguna yang menjadi sasaran pekerjaan itu. Saat enkripsi aktif, pekerjaan `mirror` ditolak dengan
`ERR_MIRROR_ENC` kecuali membawa `encrypt_data: false` dan `encrypt_apk: false`, karena Mirror adalah file
tanpa enkripsi. `schedule-list` menandai pekerjaan tersimpan yang akan ditolak dengan `blocked`.

Targetkan pengguna dengan `user` (satu id pengguna Android, default 0, pemiliknya) atau `users`:
sebuah array id, atau string `"all"` untuk mencakup setiap pengguna yang ada saat dijalankan, sehingga
profil kerja yang ditambahkan kemudian tetap dibackup. Pekerjaan itu menjalankan satu backup per
pengguna. Jangan beri satu pun dari keduanya dan ia memakai pemiliknya (pengguna 0).

### Penggerbangan penjadwal

Sebuah pekerjaan terjadwal dapat membawa **kondisi gerbang opsional**. Ketika gerbang sebuah
pekerjaan yang jatuh tempo tidak terpenuhi, pekerjaan itu **dilewati dan dicoba lagi pada tick
berikutnya, tanpa memajukan jadwalnya** (`last_run`-nya tidak dicap, sehingga pekerjaan itu jalan
begitu kondisinya terpenuhi):

| Field | Tipe | Gerbang |
|-------|------|------|
| `require_wifi` | bool | jalankan hanya saat terhubung Wi-Fi |
| `require_charging` | bool | jalankan hanya saat mengisi daya |
| `min_battery` | int (0-100) | jalankan hanya pada level baterai ini atau lebih |
| `days` | array of int (0-6, 0=Minggu) | jalankan hanya pada hari-hari ini |

Di atas semua itu, sebuah pemeriksaan **keamanan termal** minimal selalu diterapkan: sebuah operasi
terjadwal dilewati selama perangkat panas secara kritis. Setiap pelewatan gerbang ditulis ke audit
trail sebagai `op:"scheduler-gated"` dengan `reason` berupa `wifi` / `charging` / `battery` / `days`
/ `thermal`.

### Keandalan batch

Sebuah batch (`backup-batch` dengan `packages`, `restore-batch` dengan `refs`) menjalankan setiap aplikasi di subshell-nya sendiri, sehingga satu aplikasi tidak dapat merusak yang lain:

- **`batch_app_timeout`** (konfigurasi, detik, bawaan `1800`, `0` menonaktifkan): jika sebuah aplikasi memakan waktu lebih lama, pohon prosesnya dihentikan, dicatat sebagai `ERR_TIMEOUT`, dan batch berlanjut, sehingga satu aplikasi yang macet tidak pernah membekukan seluruh proses.
- **Hasil sebagian**: penulisan akhir membawa `ok`, `n` dari `of`, hitungan `fails` `{code:count}` (mis. `{"ERR_NO_SPACE":24}`), `failed` (`[{pkg,code}]`, aplikasi mana yang gagal dan mengapa), `skipped` (berapa yang sengaja dilewati, seperti pengelola root), dan `free` (byte tersisa di sistem berkas cadangan). Batch sebagian adalah `ERR_BATCH_PARTIAL`, tidak pernah kesalahan buta.
- **Satu kali coba ulang**: aplikasi yang gagal karena alasan sesaat (penulisan yang tidak lengkap, transfer yang terputus) dicoba sekali lagi sebelum dihitung gagal.
- **Pengaturan laju termal** (konfigurasi `thermal_throttle`, bawaan aktif): di antara aplikasi, worker berhenti sejenak untuk mendingin saat perangkat panas, memancarkan fase kemajuan `cooling`, sehingga proses yang panjang tidak membuat perangkat terlalu panas.
- **Perkiraan ruang pra-jalan** (konfigurasi `space_preflight`, bawaan aktif): sebelum batch ke tujuan lokal, data aplikasi tak terkompresi dari aplikasi terpilih dijumlahkan, jika sudah melebihi ruang kosong tujuan, batch berhenti di awal dengan `ERR_NO_SPACE` (plus bidang `need`) alih-alih mengisi disk setengah jalan. Dilewati untuk tujuan jarak jauh streaming.

### Folder, cloud, dan mengedit

```
path-backup      {"paths":["/sdcard/DCIM","/sdcard/Documents"],"dest":"<dest>","keep":5}
schedule-set     {"id":"photos","kind":"files","paths":["/sdcard/DCIM"],"cron":"daily","at":"02:30","dest":"<dest>","keep":5}
schedule-set     {"id":"root","kind":"adb","cron":"weekly","dest":"<dest>"}
restore-batch    {"cloud":[{"type":"rclone","dest":"<dest>","rref":"<rref>","package":"<pkg>"},
                           {"type":"gdrive","dest":"<dest>","rref":"<rref>","folder":"<folder>","package":"<pkg>"},
                           {"type":"telegram","message_id":"<id>","name":"<name>","package":"<pkg>"},
                           {"type":"mirror","dest":"<dest>","package":"<pkg>"},
                           {"type":"restic","dest":"<dest>","snapshot":"<snapshot>","package":"<pkg>"}]}
snapshot-delete  {"dest":"<dest>","snapshots":["<sid>"]}
remote-info      {"name":"<remote>"}
remote-add       {"name":"<remote>","backend":"sftp","params":{"host":"nas"},"edit":true}
```

`path-backup` dengan `paths` membuat satu cadangan per folder, dan `keep` memangkas yang lebih
lama dari masing-masing. Jadwal dengan `kind` `files` atau `adb` tidak menerima aplikasi, dan
`files` menolak `/data/adb` dengan `ERR_JOB_PATH`. `restore-batch` dengan `cloud` mengunduh
setiap item, memulihkannya, dan menghapus salinan yang diunduh. Daftar cloud menampilkan
cadangan folder dan `/data/adb` dengan `kind` `path` atau `adb` dan `package` kosong.
`snapshot-delete` menerima `sid` lengkap dari `snapshot-list`, dan memperingatkan dengan
`WARN_SNAPSHOT_SPACE` bila ruangnya tidak dapat dibebaskan. `remote-info` tidak pernah
mengembalikan kata sandi, dan `edit` hanya mengubah parameter yang Anda kirim.

Dengan kunci config `cloud_keep=true`, `keep` juga menghapus salinan lama di cloud atau
repositori Snapshot. Yang dihitung hanya kiriman perangkat ini, dan operasi selesai dengan
`WARN_CLOUD_KEEP` bila ada yang tidak dapat dihapus.

### Args `remote-add`

Tujuan cloud adalah dest `type:"rclone"` yang menamai sebuah remote `rclone`, buat
remote itu terlebih dahulu dengan `remote-add`. `backend` bisa berupa **backend rclone apa pun**,
tidak ada daftar putih. `remote-add` menerima nama backend apa pun (`dropbox`, `onedrive`, `box`,
`pcloud`, `mega`, `b2`, `s3`, `sftp`, `smb`, `webdav`, `ftp`, `drive` dan ~70 lainnya yang didukung
rclone), dan `params` diteruskan langsung ke konfigurasi `rclone` sebagai pasangan `key=value`. Field
kata sandi disimpan dalam keadaan tersamar, tidak pernah polos. Backend umum dan `params`-nya:

```
sftp   : host, port, user, pass           smb  : host, port, user, pass
ftp    : host, port, user, pass           webdav: url, vendor, user, pass
s3     : provider, access_key_id, secret_access_key, endpoint, region
drive  : token, scope                     (token = output of `rclone authorize "drive"`)
```

**OAuth di perangkat (tanpa PC).** Backend yang perlu masuk lewat browser (Google Drive, Dropbox,
OneDrive, Box, pCloud) tidak memerlukan desktop maupun token yang ditempel manual. Panggil
`remote-authorize` dengan `{backend}`: mesin menjalankan `rclone authorize <backend>` terhadap server
callback lokal (`127.0.0.1:53682`) dan membuka browser ponsel sendiri di halaman persetujuan penyedia
lewat Android VIEW intent, mengembalikan `{ok:true,url}` (atau `{ok:false,code:"ERR_AUTHORIZE"}`).
Poll `remote-authorize-poll` (`{}`): ia mengembalikan `{ok:true,done:false,url}` selama menunggu dan
`{ok:true,done:true,token}` setelah pengguna menyetujui, teruskan `token` itu ke `remote-add`.
`remote-authorize-cancel` (`{}`) menghentikan otorisasi yang tertunda (`{ok:true,cancelled:true}`).
Menempel keluaran `rclone authorize "<backend>"` secara manual dari komputer mana pun tetap didukung
sebagai cadangan.

Google Drive memiliki dua jalur: remote `drive` ini atau aplikasi pendamping opsional. rclone menghentikan klien
OAuth bersamanya, jadi pakai milik pengguna sendiri: berikan `client_id` dan `client_secret` ke
`remote-authorize`, dan keduanya juga di `params` milik `remote-add` bersama token. Token hanya berfungsi
dengan klien yang memintanya. Keduanya berakhir sebagai tujuan biasa.

### Kebijakan jaringan

Field config `network_policy` mengontrol koneksi mana yang boleh dipakai transfer cloud:
`any` (default), `wifi`, `mobile`, atau `off` (tanpa transfer cloud sama sekali). Setel dengan
`config-set`. Ketika bernilai `wifi` atau `mobile`, setiap transfer cloud (unggah `rclone`/Drive Full,
sinkronisasi Mirror, backup/restore snapshot `restic` remote, restore Mirror) memeriksa transport aktif
terlebih dahulu dan berhenti dengan `ERR_NET_POLICY` jika tidak cocok, baik untuk pekerjaan manual maupun
terjadwal. Dengan `off` semuanya berhenti dengan kode itu. Tujuan lokal tidak pernah dibatasi.

### Integritas dan kuota cloud

- **Segel checksum (rclone, mode Full).** Setelah penyalinan ke remote `rclone` berhasil, dengan `verify`
  aktif, engine menjalankan pemeriksaan checksum remote (`rclone check`), ketidakcocokan menggagalkan operasi
  dengan `ERR_VERIFY`. Backend yang tidak berbagi hash umum dengan sisi lokal dilewati (bukan kegagalan).
- **Pemeriksaan kuota (cloud, mode Full).** Sebelum unggahan mode Full ke remote `rclone`, engine
  menanyakan ruang bebas remote (`rclone about --json`) dan menolak dengan `ERR_QUOTA` jika backup
  tidak akan muat. Remote yang tidak melaporkan informasi kuota dilewati. Mode Mirror adalah sinkronisasi
  delta dan dikecualikan.

### Biner cloud (edisi `lite`)

Edisi `full` membundel semua biner dan tidak pernah membutuhkan jaringan. Edisi `lite`
menghilangkan dua yang terbesar, `rclone` dan `restic`, dan mengambilnya sesuai permintaan saat
pertama kali Anda menjalankan aksi cloud atau snapshot. `cloud-status` melaporkan apakah keduanya
sudah tersedia, apakah edisi ini bisa mengambilnya, dan ukuran unduhan dalam byte. `cloud-fetch`
berjalan **terlepas** (poll `progress` dengan `opid`-nya): ia mengunduh addon `rclone`+`restic`
per-arsitektur, memverifikasinya terhadap SHA-256 yang dipanggang ke dalam modul, dan memasangnya
ke cache runtime. Fase progresnya adalah `downloading`, `verifying`, dan `installing`, kode
akhirnya adalah `ERR_NONE` jika berhasil, atau `ERR_FETCH` (unduhan gagal) / `ERR_FETCH_VERIFY`
(checksum tidak cocok, dibuang) jika gagal. Pada edisi `full` ia tidak diperlukan. Sebuah
`backup`/`restore` ke tujuan cloud atau snapshot pada edisi `lite`, sebelum biner tersedia, gagal
dengan `ERR_CLOUD_FETCHABLE`, klien sebaiknya menawarkan untuk menjalankan `cloud-fetch`, lalu
mencoba lagi.

### Kategori backup khusus

`special-categories` melaporkan kategori sistem-wide mana yang dimiliki sebuah perangkat,
`special-backup` menangkap kategori yang Anda berikan di `categories` dan `special-restore`
menerapkannya kembali. Kategorinya adalah:

| Kategori | Apa itu | Semantik restore |
|----------|-----------|-------------------|
| `messages` | SMS/MMS | penggantian provider (hapus + ekstrak) |
| `rcs` | obrolan RCS (Google Messages, `bugle_db`), juga diekspor secara portabel ke `rcs.json` | ganti data aplikasi (hapus + ekstrak), perangkat yang sama |
| `contacts` | kontak dan log panggilan | penggantian provider (hapus + ekstrak) |
| `wifi` | jaringan Wi-Fi tersimpan | penggantian provider (hapus + ekstrak) |
| `bluetooth` | pemasangan Bluetooth | penggantian provider (hapus + ekstrak) |
| `calendar` | provider kalender (`com.android.providers.calendar`, app + data), juga diekspor secara portabel ke `calendar.json` | penggantian provider (hapus + ekstrak) |
| `wallpaper` | wallpaper beranda dan kunci plus `wallpaper_info.xml`, disimpan mentah (biner) | file diganti |
| `dns` | mode DNS privat dan penentunya, dibaca dari settings | `settings put` idempoten |
| `system_settings` | dump lengkap settings system/global/secure | **opt-in**, `settings put` idempoten, menimpa settings perangkat |

**`system_settings` ketat bersifat opt-in dan merusak saat restore.** Seperti `ssaid`, ia
menimpa settings di seluruh perangkat saat direstore, jadi ia dibatasi di balik persetujuan
eksplisit pengguna dan ditulis ke jejak audit. Mencantumkan kategori ini saja tidak cukup: panggilannya juga
harus membawa `"system_settings": true`, saat backup dan saat restore, jika tidak ia dilewati. Jangan pernah
memilihnya secara default, hanya atas permintaan pengguna yang langsung dan disengaja.
Yang menjadi milik perangkat itu sendiri tidak pernah ditulis: ID-nya, debugging USB, pemverifikasi aplikasi, dan status penyiapan awal.

### Backup path mandiri

`path-backup` / `path-restore` membackup dan merestore **sembarang path absolut**: sebuah folder
atau satu file, di penyimpanan bersama atau di bawah `/data`, di luar model per-app. Arsip ditulis
sebagai `tar.zst` plus sebuah `manifest.json` dalam format milik VDBackup sendiri (disegel SHA-256,
dengan kit RECOVERY saat terenkripsi) di bawah `.paths/` di direktori backups.

```json
// path-backup
{ "path": "/sdcard/DCIM/Camera", "compression": "zstd:10",
  "encrypt_data": true, "password": "..." }
// path-restore
{ "ref": "<.paths ref>", "confirm": true, "password": "..." }
```

- Path sumber harus **absolut** dan di bawah salah satu root yang diizinkan:
  `/storage/emulated`, `/data/media`, `/sdcard`, `/data`, atau kartu SD atau drive USB yang ter-mount
  (`/storage/<id>`, `/mnt/media_rw/<id>`). Path yang tidak ada gagal dengan
  `ERR_NO_PATH`, path di luar root yang diizinkan, atau yang mengandung `..`, gagal dengan
  `ERR_BAD_PATH`.
- `path-restore` menulis kembali ke lokasi asli, jadi ia merusak dan membutuhkan
  `"confirm": true`, sebuah gate berfriksi tinggi, seperti `special-restore`. Sebuah `ref` yang
  bukan backup path yang valid gagal dengan `ERR_BAD_REF`.
- **Enkripsi** aktif saat `encrypt_data` bernilai true, di panggilan atau di config, atau saat panggilan hanya
  mengirim `password`. Frasa-sandinya adalah `password`, atau yang default tersimpan. Jika keduanya tidak ada,
  backup gagal dengan `ERR_CRYPTO_PASS`, ia tidak pernah ditulis tanpa enkripsi.
- Keduanya berjalan **terlepas**, poll `progress` dengan `opid` yang dikembalikan.

### Backup sistem file /data/adb

`adb-backup` / `adb-restore` membackup dan merestore lingkungan root di bawah /data/adb (modul,
data dan konfigurasinya), digerakkan oleh pemilih pohon lazy (`adb-list` satu level per kali,
`adb-du` untuk ukuran sebuah folder sesuai permintaan).

- Total atau selektif di kedua ujung: hilangkan `paths` untuk semuanya, atau berikan sub-path yang
  dipilih (relatif terhadap /data/adb), restore mengambil `paths` yang sama.
- **Fidelitas per-file:** arsip menyimpan konteks SELinux, pemilik dan xattrs tiap file, dan restore
  bergantung pada itu, ia TIDAK PERNAH menerapkan `chcon` menyeluruh, yang akan meratakan konteks
  heterogen /data/adb dan merusak root. `adb-restore` mengekstrak DI ATAS pohon hidup, ia tidak pernah
  menghapusnya.
- **Dapat dibalik:** sebelum menimpa apa pun, `adb-restore` mengambil snapshot rollback persis dari
  path yang akan ditimpa (dengan fidelitas per-file yang sama) ke `.adb_rollback/` di luar /data/adb,
  tidak pernah dihapus otomatis, sehingga restore dapat dibatalkan, dan jika snapshot itu tidak dapat
  diambil ia membatalkan alih-alih menimpa secara tak terpulihkan.
  Jika cadangan dienkripsi, snapshot rollback dienkripsi dengan frasa sandi yang sama.
- Referensi-diri: keluaran backup itu sendiri dan staging modul dikecualikan, sehingga sebuah backup
  tidak pernah memuat dirinya sendiri.
- `adb-index` mengembalikan daftar file tersimpan sebuah backup agar restore dapat menampilkan pohonnya,
  pilihan UI diekspresikan sepenuhnya melalui `paths` (folder yang tercentang penuh adalah satu path,
  yang tercentang sebagian turun ke anak-anaknya yang tercentang, jadi tidak perlu daftar exclude).
- `adb-restore` membutuhkan `"confirm": true` (gate berfriksi tinggi), keduanya berjalan terlepas, poll `progress`.

### `keystore-*` (brankas KeyStore)

Aplikasi menyimpan rahasia (login, token) di balik kunci Android KeyStore yang berada di luar direktori data
aplikasi. Backup Penuh terenkripsi dan Snapshot membawa kunci dan akun aplikasi (jenis item `login`,
dimatikan dengan kunci config `app_logins=false`), dan restore mengembalikannya lalu mencoba setiap kunci.
Brankas ditujukan untuk seluruh perangkat: pada backend perangkat lunak (TEESimulator, OhMyKeymint,
TrickyStore) `keystore-backup` mengambil snapshot `/data/misc/keystore` + kripto backend aktif sebagai satu
kesatuan dan `keystore-restore` mengembalikannya ke backend yang SAMA.

- **Selalu dienkripsi:** brankas adalah materi kunci mentah, jadi `keystore-backup` menolak tanpa frasa-sandi
  dan mengenkripsi dengan age.
- **Gerbang backend:** `keystore-restore` menolak dengan `ERR_KS_BACKEND_MISMATCH` ketika backend saat ini
  (lihat `keystore-info`) berbeda dari yang dicatat saat backup, karena kunci tidak akan terdekripsi di bawah
  akar KeyMint yang berbeda.
- **Kunci layar:** keystore juga menyimpan kunci enkripsi di balik kunci layar. Pertukaran penuh hanya terjadi bila
  kunci itu sama di brankas dan di perangkat, diperiksa saat pemanggilan dan sekali lagi saat boot.
- **Dapat dibalik + diterapkan saat boot:** sebelum apa pun berubah, ia mengambil snapshot keystore saat ini ke
  `.keystore_rollback/` (tidak pernah dihapus otomatis), memverifikasi bahwa db yang disiapkan terbuka
  (`PRAGMA integrity_check`), dan mempersiapkan pertukaran yang diterapkan oleh `post-fs-data.sh` pada boot
  berikutnya SEBELUM keystore2 membuka db (menimpanya secara langsung akan merusaknya). Operasi selesai dengan
  `WARN_KS_REBOOT`. Reboot untuk menerapkan.
  Jika cadangan dienkripsi, snapshot rollback dienkripsi dengan frasa sandi yang sama.
- **Pengaman proaktif:** `keystore-safeguard` (dijalankan saat boot oleh `service.sh`, dapat dinonaktifkan via
  config `keystore_safeguard=false`) menjaga snapshot lokal, hanya-root, keep-last-N dan diketahui-baik,
  dideduplikasi berdasarkan sha, sehingga kesalahan yang dibuat DI LUAR VDBackup (pergantian backend) dapat
  dibatalkan via `keystore-safeguard-restore` tanpa harus membuat backup brankas manual terlebih dahulu.
  Prinsip yang sama dengan salinan pengaman `.bak` `ssaid`/`packages.xml`, yang sudah ditulis `xml_edit`
  sebelum setiap penyuntingan XML sistem.

### `update-check`

`update-check` melaporkan apakah versi modul yang lebih baru telah dirilis, agar agen (atau WebUI)
dapat menampilkannya. Ini adalah **verba baca yang langsung kembali**: **tidak** terlepas,
sehingga tidak ada `opid` untuk di-poll. WebUI memanggilnya dari **Periksa pembaruan** dan dengan sendirinya saat
dibuka, paling banyak sekali per jam. Ia mengambil manifest pembaruan modul yang dirilis (URL `updateJson` dari
`module.prop`) dengan `curl` yang dibundel, atau `rclone` jika itu gagal, melalui permintaan HTTP di sisi root,
ini berjalan di luar WebView, jadi tidak tunduk pada CSP WebUI, dan membandingkan `versionCode` yang dirilis
dengan yang terpasang. Satu-satunya argumen adalah `timeout` opsional dalam detik (default 20).

Saat berhasil ia mengembalikan:

| Field | Tipe | Arti |
|-------|------|------|
| `ok` | bool | `true` |
| `current_version` | string | versionName yang terpasang |
| `current_code` | int | versionCode yang terpasang |
| `latest_version` | string | versionName yang dirilis |
| `latest_code` | int | versionCode yang dirilis |
| `update_available` | bool | `true` ketika `latest_code` lebih besar dari `current_code` |
| `zipUrl` | string | URL zip yang dirilis |
| `changelog` | string | URL changelog yang dirilis |
| `notes` | string | catatan rilis |

Jika tidak ada URL `updateJson`, permintaan jaringan gagal, atau manifest tidak dapat diparse, ia
mengembalikan `{"ok":false,"code":"ERR_UPDATE_CHECK"}`.

`update-check` hanya **melaporkan** ketersediaan dan catatan rilis. Pembaruan itu sendiri dilakukan
oleh pembaru milik modul (tab **Pembaruan**) atau oleh manajer root Anda (KernelSU / APatch / Magisk)
melalui `updateJson` modul, tidak pernah oleh verba ini.

## Pengaman yang harus dipatuhi agen Anda

- **`ssaid` ketat bersifat opt-in (default mati).** Ia membackup / merestore ANDROID_ID
  perangkat dengan menulis ulang file sistem, sebuah restore berlaku hanya setelah reboot, dan
  file sebelumnya selalu disimpan lebih dulu untuk rollback. Kirim `"ssaid": true`
  hanya atas permintaan pengguna yang langsung dan disengaja, jangan pernah secara default.
- **Tindakan yang mengubah (restore, delete, import) bersifat merusak** dan dicatat ke
  jejak audit lokal (`logs/audit.jsonl`). Restore bersifat setia (wipe-lalu-ekstrak), jadi
  ia mengembalikan aplikasi ke keadaan persis dari backup. Konfirmasi niat sebelum memanggilnya.
- **`system_settings` bersifat opt-in dan merusak, persis seperti `ssaid`.** Merestorenya
  menimpa settings di seluruh perangkat, jadi kirim hanya atas permintaan langsung pengguna, ia
  dibatasi oleh persetujuan eksplisit dan dicatat di jejak audit.
- **Restore bersifat idempoten.** Restore provider mentah (messages/contacts/wifi/bluetooth/
  calendar) **mengganti** alih-alih menggabungkan, data provider dihapus dan arsip diekstrak di
  atasnya, jadi merestore ulang backup yang sama tidak bisa menduplikasi baris. `dns` dan
  `system_settings` diterapkan ulang dengan `settings put` yang idempoten.
- **Ekstraksi arsip dijaga terhadap path traversal.** Restore berjalan sebagai root, jadi setiap
  arsip (restore, import, special-restore, path-restore) diperiksa sebelum diekstrak dan sebelum data yang
  digantikannya dihapus: arsip yang anggotanya memakai path absolut atau mengandung `..` ditolak dengan
  `ERR_UNSAFE_ARCHIVE`. Arsip yang dirusak tidak akan pernah bisa lolos dari direktori targetnya.
- **Jangan pernah melemahkan** pelestarian (SELinux/uid/gid/mode/xattr) atau aturan APK (APK
  selalu dikompresi, tidak pernah dienkripsi kecuali `encrypt_apk` disetel).
- Perlakukan output JSON sebagai sumber kebenaran, periksa `ok`/`code`, poll `progress`,
  dan tampilkan kode `ERR_*` alih-alih menebak.

Lihat [ARCHITECTURE.md](ARCHITECTURE.md) dan
[FILE-STRUCTURE.md](FILE-STRUCTURE.md) untuk internalnya.

<!-- doc-footer -->

---

> _Dokumentasi ini dibuat dengan Claude (Anthropic) dan dikelola oleh VD171. Koreksi dan perbaikan dipersilakan, lihat [CONTRIBUTING.md](CONTRIBUTING.md)._
