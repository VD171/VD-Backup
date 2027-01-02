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

> **Languages:** English · [العربية](ar/USER-GUIDE.md) · [Čeština](cs/USER-GUIDE.md) · [Deutsch](de/USER-GUIDE.md) · [Español](es/USER-GUIDE.md) · [فارسی](fa/USER-GUIDE.md) · [Français](fr/USER-GUIDE.md) · [हिन्दी](hi/USER-GUIDE.md) · [Bahasa Indonesia](id/USER-GUIDE.md) · [Italiano](it/USER-GUIDE.md) · [日本語](ja/USER-GUIDE.md) · [한국어](ko/USER-GUIDE.md) · [Nederlands](nl/USER-GUIDE.md) · [Polski](pl/USER-GUIDE.md) · [Português](pt/USER-GUIDE.md) · [Русский](ru/USER-GUIDE.md) · [Svenska](sv/USER-GUIDE.md) · [ไทย](th/USER-GUIDE.md) · [Türkçe](tr/USER-GUIDE.md) · [Українська](uk/USER-GUIDE.md) · [Tiếng Việt](vi/USER-GUIDE.md) · [中文](zh/USER-GUIDE.md)

---

# VDBackup user guide

A complete, friendly walkthrough of VDBackup, from installing the module to making
your first backup, restoring it, sending it to the cloud, scheduling it, and opening
it on a PC years later. If you have used Swift Backup, Neo-Backup or
Android-DataBackup before, this will feel familiar, only everything happens in one
place, with nothing to "allow".

## Table of contents

- [1. What VDBackup is](#1-what-vdbackup-is)
- [2. Requirements](#2-requirements)
- [3. Install and first run](#3-install-and-first-run)
- [4. The WebUI tour](#4-the-webui-tour)
- [5. Making a backup](#5-making-a-backup)
  - [5.1 Choosing what to back up](#51-choosing-what-to-back-up)
  - [5.2 Backup modes: Full, Snapshot, Mirror, Differential](#52-backup-modes-full-snapshot-mirror-differential)
  - [5.3 Compression](#53-compression)
  - [5.4 Encryption](#54-encryption)
  - [5.5 Verify and dry-run](#55-verify-and-dry-run)
  - [5.6 Special backups (messages, call log, Wi-Fi, Bluetooth, calendar, wallpaper, DNS, system settings)](#56-special-backups-messages-call-log-wi-fi-bluetooth-calendar-wallpaper-dns-system-settings)
  - [5.7 Standalone folder and file backups](#57-standalone-folder-and-file-backups)
  - [5.8 System files (/data/adb)](#58-system-files-dataadb)
  - [5.9 App secrets tied to the device (KeyStore)](#59-app-secrets-tied-to-the-device-keystore)
  - [5.10 KeyStore vault (advanced)](#510-keystore-vault-advanced)
  - [5.11 Checking stored backups for corruption (integrity sweep)](#511-checking-stored-backups-for-corruption-integrity-sweep)
  - [5.12 Importing special data onto another device](#512-importing-special-data-onto-another-device)
- [6. Restoring a backup](#6-restoring-a-backup)
- [7. Destinations: local and remote](#7-destinations-local-and-remote)
  - [7.1 Backing up your settings](#71-backing-up-your-settings)
- [8. Scheduling and retention](#8-scheduling-and-retention)
- [9. Migrating in: importing Neo-Backup and Android-DataBackup](#9-migrating-in-importing-neo-backup-and-android-databackup)
- [10. SSAID (device ANDROID_ID)](#10-ssaid-device-android_id)
- [11. Portability: opening backups on a PC](#11-portability-opening-backups-on-a-pc)
- [12. Driving VDBackup from an AI assistant](#12-driving-vdbackup-from-an-ai-assistant)
- [13. Troubleshooting and FAQ](#13-troubleshooting-and-faq)
- [14. Uninstalling](#14-uninstalling)

---

## 1. What VDBackup is

VDBackup is a root module with a built-in WebUI that backs up and restores your apps
and their data. It is designed as the open, root-native successor to Swift Backup,
Neo-Backup and Android-DataBackup: it aims to do the union of what those tools do, in
a single place, and it can even import your existing Neo-Backup and
Android-DataBackup backups so you can move over without losing anything.

The key difference from an ordinary backup app: VDBackup runs **entirely from your
root manager's WebUI**, and the module is already root. There is no companion app to
install for the core features, no "grant su" prompt to approve, and nothing to toggle
on. You open the WebUI, pick what to back up, and run it.

Everything VDBackup produces uses **standard formats** (tar, gzip, zstd, lz4, age,
restic), so your backups are never locked into the module and are never tied to your
specific device. See [section 11](#11-portability-opening-backups-on-a-pc).

## Screenshots

| Home | Apps | Schedule |
|:---:|:---:|:---:|
| ![Home](screenshots/en/home-dark.png) | ![Apps](screenshots/en/apps-dark.png) | ![Schedule](screenshots/en/schedule-dark.png) |
| **Destinations** | **Settings** | **Activity log** |
| ![Destinations](screenshots/en/destinations-dark.png) | ![Settings](screenshots/en/settings-dark.png) | ![Activity log](screenshots/en/activitylog-dark.png) |

## 2. Requirements

- **A rooted Android device** managed by **KernelSU**, **APatch** or **Magisk**.
  VDBackup is installed as a module from that manager.
- **Android 8.0 or newer.**
- Enough free storage for your backups (local backups live in `/sdcard/VDBackup`, see
  [section 3](#3-install-and-first-run)).
- Nothing else. The module bundles the binaries it needs (tar, zstd, age, rclone, rsync,
  ssh, restic and a few more, the **lite** edition fetches rclone and restic on first use),
  so **local backup and restore work fully offline**.

Some fine-grained extras (AppOps, SSAID, a few privileged system bits) rely on the
Android framework, the module handles these internally, with a plain-shell fallback,
and they degrade gracefully when they are not available on your device.

## 3. Install and first run

1. Download the latest release zip (`VD-Backup-<ver>-<edition>.zip`, see below which one).
2. In your KernelSU / APatch / Magisk manager, flash the module zip like any other
   module.
3. It is usable immediately, **no reboot needed**. (Only some restores ask for one,
   such as SSAID, special data and the KeyStore vault, and each section says so.)
4. Open the module's **WebUI** from the manager. That is the entire interface.

**Which edition to download.** Each release ships as several flashable zip editions, so
you download only what you need. Pick one:

- **`VD-Backup-<ver>-universal-full.zip`**: every CPU architecture and every binary
  embedded, including `rclone` (cloud providers: Google Drive, S3 and 70+ other rclone
  backends) and `restic` (deduplicated snapshots). Fully offline, nothing is ever
  downloaded. Works on any device. Largest download.
- **`VD-Backup-<ver>-universal-lite.zip`**: every architecture, but **without** the two
  largest binaries (`rclone` and `restic`). The smallest zip that works on any device, still does local backups and
  a local **Mirror** with no download, with portable `age` encryption. The first time you
  use a cloud destination (`rclone`) or snapshot mode (`restic`), the WebUI offers to
  download that small per-architecture addon once (verified by SHA-256) and caches it.
  Afterwards those features work too.
- **`VD-Backup-<ver>-<abi>-full.zip`** (one of `arm64-v8a`, `armeabi-v7a`, `x86`,
  `x86_64`), a single architecture with every binary embedded (same features as
  `universal-full` but only your device's architecture, so much smaller). On an ARM phone it is
  the smallest download of all.

Pick the matching **`<abi>-full`** if you know your device's architecture and want
everything embedded (most phones are **`arm64-v8a`**). Pick **`universal-lite`** if you
want one zip that works on any device and do not mind a one-time, SHA-256-verified download the first
time you use cloud providers (`rclone`) or snapshots (`restic`). Pick a **full** edition if
you want everything embedded with zero downloads (offline / recovery) and are not sure of
the architecture. On install the module keeps only your device's architecture regardless of
the edition you flash.

On first run the module seeds a default configuration (only if none exists yet), so
your settings are preserved across module updates.

**Where state lives.** VDBackup's working data (your configuration, scheduled jobs, saved
destinations, logs and audit trail, and staging area) lives under:

```
/data/adb/vdbackup/
```

Passwords, passphrases, cloud logins and the device key are kept apart, in
`/data/misc_ce/0/vdbackup`, which stays locked until you unlock the device for the first time
after a reboot.

**Where backups live.** The backups themselves are written to user-visible,
credential-encrypted storage (so they are only readable after you unlock the device, and they
survive uninstalling the module), one folder per Android user:

```
/sdcard/VDBackup/            (= /data/media/<user>/VDBackup)
```

Keep this in mind for two reasons: backups take up space under `/sdcard/VDBackup`, and
`/data/adb/vdbackup/logs/` is where you look if something goes wrong.

## 4. The WebUI tour

The WebUI is organized into a few tabs:

- **Apps**: opens with an overview of your backups (apps, backups, folders and scheduled
  jobs) and a storage bar for how much space they use versus free. Below it is the list of
  installed apps (user and system), each shown with its real
  name, its package name, and its icon (icons load lazily and are cached, so the list
  stays responsive). The button on a row backs the app up, tapping the row opens that
  app's backup history, where you can restore any previous backup. You can filter the list
  by **backup state**, not backed up, backed up, or updated since its last backup, and
  each row carries a small badge for its state, so the apps that still need a backup, or a
  fresh one after an update, are easy to find.
  **Select** backs up several apps at once.
- **Backups**: the backups you already have, each showing the app name on one line and
  the package on the next. Tap a backup to see its full details (version, date, size,
  included items, permission counts, and the device it came from). This is also where
  you restore, run a restore-test, delete a backup, or import backups from Neo-Backup or
  Android-DataBackup. You can also give a backup a name and tags and search by them, and
  **Pin** one so that keep-N retention never removes it.
- **Destinations**: manage where backups go: local storage plus any remote
  destinations you add (see [section 7](#7-destinations-local-and-remote)). You can
  test a destination here before relying on it.
- **Settings**: a theme selector (System, Dark or Light), an accent-colour picker (presets, a custom
  colour, or reset), a language selector (the interface renders right-to-left for Arabic
  and Persian), an interface scale slider you drag to rescale the whole interface
  (header, content and bottom navigation together) from 85% to 120% (100% is the
  default), for screens of different pixel densities, defaults for new jobs (default compression,
  verify on/off, default encryption), the network policy for cloud transfers (see
  [section 7](#7-destinations-local-and-remote)), auto-backup and the excluded-apps list,
  the install-source option, a default passphrase, presets, the backup check for corruption,
  the settings export and a reset. On/off settings use Android-style toggle switches.
- **Schedule**: your scheduled jobs, the form to add one, and the activity log (see
  [section 8](#8-scheduling-and-retention)).
- **Updates**: the module's own updater and its options, plus **Check for updates**, which
  reports whether a newer version has been published. The updater downloads only the files
  that changed and applies them without flashing. It runs by itself at boot and when the
  WebUI opens, and you can switch both off here. Flashing a newer zip in your root manager
  works too.
- **About**: version, links, the related VD modules (See also) and the bundled-binary audit
  manifest.

The app also checks for a newer version on its own each time you open it (at most once an hour) and shows the update banner on the **Updates** tab only when one exists, it stays silent when you are up to date or offline.

Confirmations and messages use in-app dialogs (not the old system pop-ups), and a
restore or import asks you to acknowledge that it overwrites the current app data before
it proceeds.

Backups and restores run **detached** as a background root process. You can close the
WebUI, or even close the root manager, and the operation keeps going. When you come
back, the WebUI reattaches and shows live progress with a localized phase label. For a
running job the progress card also shows the live transfer speed and the estimated time
remaining, plus an item counter (for example "12 of 40") with the name of the current
item. On
ROMs that surface shell notifications you also get an Android notification when a job
starts and finishes, either way the in-app progress card is the reliable indicator.

## 5. Making a backup

The basic flow: open **Apps**, choose an app, select what to include, pick a mode,
set compression and (optionally) encryption, then run. Progress appears live and a
notification tells you when it is done.

While a backup or restore is running, its progress card has a **Cancel** button. Cancelling a backup stops it and removes any partial copy it had started, so nothing half-written is left behind. Cancelling a restore also stops it, but the app may be left partially restored, so VDBackup warns you first, run the restore again to finish. Either way the operation is then reported as cancelled, never left hanging.

In the backup dialog you can also choose the **destination** for this backup, local storage or any cloud/remote destination you have added, without changing the default destination in Settings first.

VDBackup runs two automatic safeguards during a backup, both on by default in Settings. **"Pause to cool down when the device gets hot"** lets a long job breathe, and waits for the device to cool if it is truly hot, so a big backup never overheats the phone, only the pace changes, never the fidelity. **"Check free space before a batch backup"** estimates what a multi-app backup will need and stops at the start, instead of part-way, if the storage would not hold it.

A few more switches in Settings tune how backups run. **"Include app caches in backups"** is off by default, because caches are rebuilt by the app and only make the backup bigger. **"Per-app time limit in a batch (seconds)"** skips an app that takes too long so the rest of the batch keeps going (1800 by default, 0 turns it off). **"Reopen apps after a backup"** starts the app again after a single backup if it was running before.

### 5.1 Choosing what to back up

For each app you can include any combination of these items:

| Item | What it is |
|------|-----------|
| **APK** | The installed app itself (base APK + any split APKs). |
| **data** | The app's private data (`/data/data`). This is the usual "app data". |
| **device-protected data** | Direct-boot / device-protected storage (`/data/user_de`). Some apps keep settings here. |
| **external** | The app's external data under `Android/data`. |
| **OBB** | The app's OBB expansion files (`Android/obb`), used by some games. |
| **media** | The app's media under `Android/media`. |

A good default for "back up this app completely" is to include all of them. If you
only want the data (for example to move a game save), you can deselect the APK and the
large OBB/media items.

VDBackup also preserves the things that make a restore faithful: SELinux contexts,
uid/gid ownership, file modes, extended attributes (xattr) and capabilities.

Some ROMs let you block the network for a single app. **Include per-app network policy** in
Settings backs that choice up and applies it again on restore. It is optional and off by
default, like SSAID.

### 5.2 Backup modes: Full, Snapshot, Mirror, Differential

VDBackup offers four modes. The WebUI pre-selects **Full**, which is the right choice
for most people.

- **Full**: a complete, self-contained, portable backup written as `tar.zst` (or
  your chosen compression). Each run produces a standalone backup you can copy
  anywhere and open on a PC. Best for: a clean, portable snapshot of an app you can
  archive and move around. This is the default and the most portable option.
- **Snapshot**: incremental and versioned, backed by `restic`. Each run adds a new
  point-in-time snapshot to a repository, storing only what changed and
  de-duplicating across snapshots. Best for: keeping a running history of an app
  without paying full size on every run.
- **Mirror**: a 1:1 sync of the live data to the destination, backed by
  `rclone`/`rsync`. It keeps the destination identical to what is on the device right
  now (changed files are copied, removed files are deleted on the destination). Best
  for: a fast, always-current copy, for example to a cloud remote. Note that the APK
  is still stored compressed even in a mirror, never raw. A Mirror is **not encrypted**, its files
  stay readable at the destination, so with encryption on it is refused instead of written.
- **Differential**: only what changed since the last **Full** local backup, written
  as a standard incremental `tar`, compressed like a Full, that opens on a PC without restic. A restore lays down the base
  Full first, then applies the differential on top. Best for: a quick, small top-up
  between Full backups. Available for local, unencrypted backups (it needs the base
  Full and its change-index present).

### 5.3 Compression

You can pick the compression for a Full backup:

- **none**: no compression (fastest, largest).
- **lz4**: very fast, light compression.
- **zstd**: the default, a strong balance of speed and ratio. You can also pick a
  level (for example a higher level for a smaller file).
- **gzip**: the **"compatibility mode"**. gzip opens with built-in tools on
  practically any computer and in most file managers, with nothing extra to install.
  Choose this when you care most about being able to open the archive anywhere.

If you do not choose, VDBackup uses its configured default (zstd at a sensible level).

### 5.4 Encryption

Encryption is **optional** and portable. VDBackup encrypts with **age** using a
passphrase (scrypt), which was chosen specifically for portability: any standard
`age` tool on any operating system can decrypt your backup with just the passphrase.
Encryption is **never** tied to your device's hardware keys, so an encrypted backup
restores on another device and opens on a PC.

When a backup is encrypted, its **metadata is sealed too**, the permissions, the app
label, the file sizes and the file list are all encrypted, so anyone who only gets hold
of the files (a cloud copy, a removed SD card) learns nothing from them. The WebUI still
lists your encrypted backups instantly, because a small listing stub is kept encrypted to
a device-only key, and a backup moved to another device stays listable there once you enter
its passphrase. Only the app's package name stays visible in the folder name, so the
backups stay portable and easy to manage.

To use encryption, turn on **Encrypt data** in Settings and enter a passphrase when you
back up. If you would rather not type it every time, store a **Default passphrase** in
Settings, and an app can have its own passphrase instead (**Per-app items and tags**). If
encryption is on and no passphrase is available, or the mode cannot be encrypted (Mirror and
Differential), the backup stops with an error. It is never written unencrypted. The passphrase is what protects the backup, so choose a strong
one, there is no hardware key and no recovery backdoor.
You type it twice when creating a backup, so a typo cannot lock you out.

**The APK rule (important):**

- The **APK is always stored compressed**, never raw, to save space.
- The **APK is not encrypted by default**, because an app's APK is public content.
- APK encryption and data encryption are **independent toggles**. Turning on data
  encryption does **not** encrypt the APK. If you specifically want the APK encrypted
  too, enable the APK-encryption toggle explicitly.

### 5.5 Verify and dry-run

Two safety options help you trust a backup before you rely on it:

- **Verify**: after writing, VDBackup re-hashes each data archive and checks it against
  the manifest. This is **on by default for Full** backups. If a file does not match,
  the job fails with a clear error rather than leaving you with a silently corrupt
  backup.
- **Dry-run**: plans the job and reports the sizes it would produce **without writing
  anything**. Use it to estimate space or to check your item selection before running
  the real thing.

When a Full backup goes to an **rclone** remote, VDBackup adds two more safeguards. It runs a
final **checksum-verified** step that re-checks the uploaded copy against the original on the
remote, and fails the job (rather than leaving a corrupt copy in the cloud) if they do not
match. And before a Full upload it checks the remote's **free space** and stops early with a
clear **"not enough space"** error if the backup would not fit, instead of filling the remote
and failing partway. (A check is skipped when the remote does not report its
free space or shares no checksum type. The backup itself still runs.)

### 5.6 Special backups (messages, call log, Wi-Fi, Bluetooth, calendar, wallpaper, DNS, system settings)

Below the app lists on the **Backups** tab, **Special backups** cover system-wide data
that is not tied to a single app. Pick the categories and back them up, they are archived
with the same SELinux/xattr preservation and optional encryption as app backups. The
**Destination** selector there picks where they are written and which ones the list shows:
internal storage, or a local folder you added in Destinations, such as one on an SD card. The
card has to be inserted, and cloud destinations are not available for special backups. The
categories are:

| Category | What it is |
|----------|-----------|
| **Messages (SMS/MMS)** | Your text messages. |
| **RCS chat (Google Messages)** | Your RCS chats from Google Messages, as a raw copy (restores on the same device) plus a readable export. |
| **Contacts and call log** | Your contacts and call history. |
| **Wi-Fi networks** | Your saved Wi-Fi networks. |
| **Bluetooth** | Your Bluetooth pairings. |
| **Calendar** | The calendar provider (app and data). A **portable `calendar.json`** is also written, so your events are readable on a PC without the module. |
| **Wallpaper** | Your home and lock-screen wallpaper plus `wallpaper_info.xml`, stored as the raw image. |
| **DNS** | Your private DNS mode and server. |
| **System settings** | A full dump of the device system, global and secure settings. |

For messages, call log, contacts and calendar, a **portable copy** (openable JSON) is written too,
so you have a cross-device copy you can read on a PC without the module.

**System settings is opt-in and overwrites your device settings on restore.** Just like
SSAID (see [section 10](#10-ssaid-device-android_id)), the **System settings** category
is the most sensitive one: restoring it overwrites your device-wide settings, so it is
off unless you deliberately select it, asks you to acknowledge first, and is written to
the activity log.
What belongs to the device itself is never written: its IDs, USB debugging, the app verifier and the setup state.

Restoring a special backup overwrites live system data and needs a reboot, so it is gated
behind a prominent acknowledgment and is reliable on the same device and ROM. Restores are
**idempotent**: the raw categories (messages, contacts, Wi-Fi, Bluetooth, calendar) are
restored by **replacing** the data rather than merging it, so restoring the same backup
twice never creates duplicates, and DNS and system settings are simply re-applied.

### 5.7 Standalone folder and file backups

Sometimes you want to back up a plain folder or file that is not an app, a camera
folder, a documents directory, a single database. VDBackup can back up **any absolute
path** on shared storage, on an SD card or USB drive, or under `/data`, with the same portable format as an app
backup: a `tar.zst` archive plus a `manifest.json`, SHA-256 sealed, with a RECOVERY note
when you encrypt it. These path backups are kept separately, under a `.paths` folder in
your backups directory.

- **Pick a path and back it up.** The source must be an absolute path under one of the
  allowed locations (`/storage/emulated`, `/data/media`, `/sdcard`, `/data`, or a mounted SD
  card or USB drive). Paths that
  try to climb out with `..` are refused. So is a path that could not be restored later: a whole
  storage root, or anything under `/data/adb` (use [System files](#58-system-files-dataadb) for that).
- **Restoring writes back to the original location**, so, like any restore, it is
  destructive and asks you to **confirm** before it overwrites anything.
- Like app backups, path backups and restores run **detached** with live progress, use
  your chosen compression, and can be encrypted with a passphrase.

### 5.8 System files (`/data/adb`)

`/data/adb` is where your root manager keeps installed modules, their data and their
configuration, the root environment itself. VDBackup can back this up, whole or in part,
so you can carry your root setup across a wipe or a ROM change.

- **Total or selective.** Back up all of `/data/adb`, or open the file tree and pick exactly
  the folders and files you want, a half-checked folder includes only the children you ticked.
- **Everything stays in your hands.** The tree is neutral, nothing is pre-selected or hidden,
  except VDBackup's own working files, which would otherwise just back up itself. Compression
  and encryption are the same portable options as any other backup.
- **Restore keeps root working.** Each file is written back with its original owner, group,
  mode and SELinux context, one file at a time, over the live tree (never a blanket wipe), so
  the differing contexts under `/data/adb` are preserved and your root manager still boots.
- **Advanced.** This touches the root environment directly. Restoring is destructive and asks
  you to confirm, a selective restore writes back only the paths you chose. Before it overwrites
  anything, VDBackup takes a rollback snapshot of exactly the paths it will touch, kept outside
  `/data/adb`, so the restore can be undone, and if that snapshot cannot be taken the restore stops
  rather than overwrite unrecoverably.
  When the backup is encrypted, the rollback snapshot is encrypted with the same passphrase.

### 5.9 App secrets tied to the device (KeyStore)

Some apps keep their most sensitive data, logins, tokens, session keys, behind an **Android
KeyStore** key, and some keep an **account** in Android's own list. Both live **outside the app's
data folder**. An **encrypted backup** and a **Snapshot** carry them too, and a restore puts them back
with no reboot. Each key is then tried once, as the app itself would use it, so the result you
see is proven, not assumed.

What a restore cannot bring back:

- **Keys on another device.** A key made by the device's secure hardware only works on the device
  that made it. VDBackup removes the ones that do not work, so the app makes new ones, and tells you
  that **you may need to sign in again**.
- **Keys tied to the screen lock**, after the device was formatted.
- **Backups without encryption, and Mirrors.** Keys and account passwords are never written in the clear.
  Turn on encryption to include them.
- **Google's own services.** Their keys and accounts belong to the registration of the device.

VDBackup marks an app that keeps secrets in the KeyStore with a **KeyStore secrets** badge in the
backup's details. To leave keys and accounts out of every backup and restore, turn off **Save app logins
(keys and accounts)** in Settings.

On a rooted device the KeyStore backend can be a module like TEESimulator, TrickyStore or
OhMyKeymint. **Switching between them invalidates every key made under the previous one**, which logs
out every app with KeyStore-backed secrets, not just the one you restored. If that happened since the
backup, the restore says so plainly. To keep these logins across a wipe or ROM change, **pin one
backend and don't switch it**.

### 5.10 KeyStore vault (advanced)

The keys of each app already go with its encrypted backup, as section 5.9 explains. The **KeyStore
vault** saves the whole device keystore at once. It is meant for a **software** KeyMint backend (a root
module such as TEESimulator, OhMyKeymint or TrickyStore), where the key material is on disk. It is
under the advanced section with /data/adb.

- **Back up the vault.** It snapshots the device keystore (`/data/misc/keystore`) together with the
  active backend's own crypto. Because this is raw key material, the vault is **always encrypted** with
  a passphrase you choose. The panel shows the **active backend** so you know what the vault depends on.
- **Restore the vault.** It only works onto the **same backend** the vault was made under. If the
  backend changed, VDBackup refuses and tells you, because the keys would no longer decrypt. The restore
  **applies on the next reboot** (it is swapped in before the system opens the keystore, so the live
  database is never overwritten underneath it), and the current keystore is **snapshotted first** so the
  restore can be undone. The backend's key material goes back with it. Its settings and your keybox stay
  as they are now.
- **A different screen lock.** The device keystore also holds the key behind your screen lock. If you
  changed the PIN, pattern or password since, or formatted the device, replacing everything could
  **lock you out**. VDBackup checks this twice, when you ask and again at boot. In that case it puts back
  only the keys of the installed apps, right away and with no reboot. A vault made before v1.31 does
  not say which app each key belongs to, so it is refused instead.
- **Automatic safeguards.** So you are covered even without a manual vault backup, VDBackup keeps a
  small ring of **known-good snapshots** of the keystore, taken automatically at boot (a new one only
  when it changed). If a mistake outside VDBackup, such as switching the KeyMint backend, logs your apps
  out, restore the safeguard from **before** the mistake, by date. It is light (deduplicated,
  keep-last-N). To turn it off, set `keystore_safeguard` to `false` in
  `/data/adb/vdbackup/config.json`.

This is the same safety doctrine VDBackup already applies to the other sensitive system files it edits:
a byte-exact backup copy of `settings_ssaid.xml` and of `packages.xml` is written **before** any change,
and kept, so those edits are reversible too.

### 5.11 Checking stored backups for corruption (integrity sweep)

A backup only helps if it is still intact when you need it. **Check backups for corruption**
in Settings re-checks your stored backups against the checksums VDBackup recorded when each
one was written, so silent corruption, bit rot or a disk that filled up mid-copy, is caught
now rather than at the moment you try to restore. It covers app, special, folder,
/data/adb and KeyStore vault backups, in internal storage and in your local destinations.
Mirrors are not part of it.

A plaintext backup has every data archive **re-hashed** and every APK tested for damage. An
encrypted backup cannot be hashed without its passphrase, so it is checked for empty files,
and for missing data archives if it was made on this device. The sweep runs in the background and always finishes, it
reports how many backups were checked, how many passed, and lists any that failed with the
file that did not match, so you can delete and re-make a bad one.

### 5.12 Importing special data onto another device

A special backup (section 5.6) writes portable `sms`, `calls` and `calendar` sidecars that
you can carry to another phone, on an SD card for example. **Import (merge)** adds those sidecars to the new device's live
messages, call log and calendar through the Android providers, so you move your texts, call
history and events across devices. The import is **additive**: it adds rows rather than
replacing them, so running it against data you already have can create duplicates, the WebUI
says so before you start. A row whose text contains a line break cannot be imported this way,
nor can one that Android refuses. Both are skipped and counted, never dropped silently, and the result tells you how many of each
category came in and how many were skipped. **Contacts and RCS are not supported** by the
cross-device import (contacts need linked raw-contact and data rows, RCS has no import API),
and are reported as unsupported.

## 6. Restoring a backup

Open the **Backups** tab, pick the backup you want, and start the restore. Because
restore is a destructive action, VDBackup asks you to **confirm** first, and it
records the action in a local audit log.

A restore is **faithful**: VDBackup wipes the app's current state and extracts the
backup, so the app is reverted to the **exact state** captured in that backup
(including ownership, modes, SELinux contexts and xattr). It is not a merge, it is a
true restore to the backup's point in time. Because a restore runs as root, VDBackup
also checks every archive before it extracts anything and refuses a tampered one that
tries to write outside its target, so a modified backup can never overwrite the rest of
your system.

Useful restore options:

- **Restore-test**: extracts the backup to a temporary staging area and verifies it
  **without touching the live app**. This is the safe way to confirm a backup is
  intact and restorable before you overwrite anything. If the test fails you get a
  clear error and your installed app is left untouched.
- **Partial restore**: restore only some of the items that were backed up. For
  example, restore just the app data without reinstalling the APK, or restore the
  save files without the large OBB/media. Pick the items you want on the restore
  screen, at least one has to be ticked. This works for a **Mirror** too.
- For **Snapshot** and **Mirror** backups, the restore pulls from the versioned
  repository or the mirrored copy respectively.
- **Install source**: by default a restored app reports the **Play Store** as its
  install source (instead of looking sideloaded), which is what most apps and app checks
  expect. You can turn this off globally in Settings or per restore, and when off the
  original install source is kept. An advanced, opt-in **"forge the initiating source"**
  toggle goes further and also makes the app's initiating package and package source look
  Play-installed, it edits the system package database (backed up first) and takes effect
  after a reboot.
- **Restore as a system app**: for an app that was a system app, tick **Restore as a
  system app** on the restore screen. Instead of installing it to `/data`, VDBackup mounts
  the backed-up APK (and its splits) under `/system`, so the system recognizes it as a real
  system app at the **next reboot**, and its data is applied then. One reboot is needed, and an
  encrypted backup's data is restored by hand after that reboot. As with any app mounted as
  system, consider hiding it with **HMA-OSS** and its mount path with **SUSFS**.

**Batch restore.** The **Backups** tab has a **Select** mode, the same way the Apps tab
has it for batch backup. Turn **Select** on, tick the backups you want with their
checkboxes, and restore them all at once. **Uninstalled** ticks the backups of apps that are
no longer on the device. One options dialog covers the whole selection: the overwrite
acknowledgment, the restore-test and the install-source choice apply to every backup you
picked, and they are restored one after another. If some fail, the result names them.
Each app is restored once, from its newest selected backup.

**Deleting a backup.** Open a backup's details (or an app's history) and use **Delete**.
You are asked to confirm, and the deletion is written to the activity log. You can also
cap how many backups to keep per app (retention) so old ones in internal storage are pruned
automatically.

**Mount an installed app as a system app.** From an app's backup history, **Mount as
system** stages the app's APK into a VDBackup overlay sub-module so the root manager
serves it from `/system/app` (or `/system/priv-app`), the real `/system` partition is
never touched. A privileged app also gets its privapp-permissions allowlist written
automatically, so its privileged permissions are granted on ROMs that enforce them. With
**NoMount** on KernelSU it applies live, otherwise it applies after a reboot. This never
depends on NoMount being installed. The **Mounted system apps** list on the Backups tab
shows every app mounted this way, lets you **unmount** one, and checks whether each is
actually hidden in HMA-OSS. After a mount, VDBackup suggests hiding the app with **HMA-OSS**
and its mount path with **SUSFS**, so a system app you added does not reveal root.

**Set or clear an installed app's install source.** From an app's backup history,
**Install source** opens a dialog that shows what the system currently records as having
installed the app, and warns you if the app is a tell: a system app that still carries a
store installer, which no real system app has. You can **clear** the source (so it looks
like a real system app) or **set it to the Play Store** (so it looks store-installed). The
package database is backed up first and the change takes effect after a reboot. Clearing
the source is the natural follow-up to mounting an app as a system app.

## 7. Destinations: local and remote

By default, backups are written to **local** storage, in `/sdcard/VDBackup`. You can also add remote destinations in the **Destinations** tab. For a local
destination, **Browse** opens a folder picker so you can pick a sub-folder instead of
typing the path. The picker shows a shortcut to each storage volume, so you can back up to
internal storage or to a removable **SD card or USB drive**. The card is not encrypted, so
VDBackup reminds you to turn on backup encryption for it. System paths such as `/data/adb`,
which are readable before the first unlock, are refused. For a **remote**
destination (a cloud or rclone remote), the optional **path** field is a sub-folder on the
remote to keep backups in, for example `Backups/Phone`, instead of its root. Leave it empty
to use the root. Each app still gets its own folder inside.

Remote transport is handled by the bundled tools:

- **rclone**: the hub for a huge range of remotes: **SFTP, SMB, WebDAV, FTP, S3,
  Google Drive** and 70+ more services.
- **rsync**: keeps a **Mirror** in sync on local storage.
- **restic**: encrypted, de-duplicated **Snapshot** repositories (local or remote).
- **Telegram**: your own Telegram account as unlimited offsite storage. Pick the
  **Telegram** destination, log in once (phone number -> code -> two-factor password if
  you have one), and backups are uploaded to a private channel. **Restore from Telegram**
  on the Backups tab pulls a backup back to this device, where it restores like any local
  one. Restoring on the **same device** is the reliable case (the login session stays on
  that device).

**Creating a cloud remote (no SSH needed).** In the Destinations tab, pick the
**rclone** destination type and use **Add cloud remote**. You can connect **any rclone
backend**: the dropdown offers the popular ones (**Google Drive, Dropbox, OneDrive, Box,
pCloud, Mega, Backblaze B2, S3, SFTP, WebDAV, FTP, SMB**) plus a **Custom (advanced)**
option where you type any other backend type and its `key=value` parameters. Fill in the
fields (host/user/password, or the S3 keys, for example) and save. For providers that sign
you in with a browser (Google Drive, Dropbox, OneDrive, Box, pCloud) use the **Authorize in
browser** button: it signs you in through the phone's own browser and captures the token
automatically, so **no PC is needed** (pasting a token by hand still works as a fallback).
The remote then appears in the destination's remote list. Passwords are stored obscured,
never in clear text. You can list and delete your remotes from the same place.

Two rules keep remote use safe:

- **Credentials stay on encrypted storage.** They are kept in root-only files under
  `/data/misc_ce/0/vdbackup`, which Android keeps locked until the first unlock after a
  reboot. A login typed inside a restic repository address is the exception: it is saved with
  the destination under `/data/adb/vdbackup`.
- **Validate before you use.** Use the destination test in the Destinations tab to
  confirm a destination works before you point a real backup at it.

**Network policy (Wi-Fi vs mobile data).** In Settings, "Cloud transfers over" lets you
restrict which connection cloud transfers may use: **Wi-Fi and mobile data** (the
default), **Wi-Fi only**, **Mobile data only**, or **Off (no network)**, which stops all
cloud transfers. When you restrict it, every cloud
transfer, manual or scheduled, upload or restore, checks the active connection first
and refuses to run on the wrong one, so a Wi-Fi-only policy never spends mobile data.
Local backups are never affected.

**Keep a local copy, or go remote-only.** When a backup goes to a remote that VDBackup
can list and pull back on its own (Telegram or an rclone remote), it is **remote-only by
default**: the backup is uploaded and nothing is kept on this device, which saves space
and leaves no local trace. A backup sent to another local folder, such as an SD card, is
likewise kept only there. Google Drive through the companion always keeps a local copy too. Turn on **"Keep a local copy when a backup goes to a
destination"** in Settings to also keep the copy on-device for an instant local restore.
Either way you can get a remote backup back with **Restore from cloud remote** on the
Backups tab, which lists your remote backups and pulls the one you choose.

**Several at once, and editing.** In **Restore from cloud remote** and **Restore from
Telegram** you can tick several backups and restore or delete them together. Folder and
`/data/adb` backups are listed there too: pull one, then restore it from its own section.
Snapshots show their size and can be deleted, which also frees their space in the repository.
Destinations, cloud remotes and schedules have an **Edit** button. A password left empty stays
as it is.

**Google Drive.** You have two ways to reach Google Drive:

1. **Via rclone**: add Drive as an rclone remote like any other destination, with no
   extra app. rclone is retiring the Google access that all its users share, so create your
   own **client ID** (free, [steps here](https://rclone.org/drive/#making-your-own-client-id)) and enter it with its secret in the remote's
   form. Then tap **Authorize in browser**, or run `rclone authorize "drive" ID SECRET` on a computer and paste the token
   it prints. Without a client ID the shared access is used, for as long as it still works.
2. **Via the optional companion**: a tiny, opt-in companion app that handles the
   Google sign-in and Drive upload. It is installed **only when you explicitly choose
   the Google Drive companion destination**, never by default, and you can uninstall it
   like any other app once you no longer use it. The one-time Google consent screen is the only step that happens
   outside the WebUI. When the companion is installed, VDBackup reminds you to
   **always hide it with [HMA-OSS](https://github.com/frknkrc44/HMA-OSS)** so that having it present does not reveal root or
   an unlocked bootloader, and it offers to add it to the [HMA-OSS](https://github.com/frknkrc44/HMA-OSS) list for you. VDBackup also reminds you, when you have local backups, to hide the backup folder (/sdcard/VDBackup) with SUSFS for the same reason.

### 7.1 Backing up your settings

Your VDBackup setup itself, the destinations, schedules, presets and stored credentials,
can be saved to a single file and carried to another device or restored after a clean
install. In **Settings**, under **Settings backup**:

- **Export settings** writes an encrypted file to `VDBackup/.export`, or to the local destination
  you pick there, such as an SD card. It always asks for a
  passphrase, because the file carries your remote passwords.
- **Import settings** reads such a file back and merges it into this device. Entries with the
  same name are replaced by the imported ones, everything else stays: your other cloud remotes,
  presets and excluded apps, and the key that opens the backups made on this device.
- **Wipe stored credentials** removes every saved login in one step: remote passwords, default
  passphrases, the cloud remotes, the Telegram session and the device encryption key. Your
  destinations, schedules and backups stay in place.

The Telegram login is not part of the file, so sign in again on the new device.

**Reset / start fresh**, also in Settings, wipes this module's own settings, its local
backups, or both, whichever you tick. It cannot be undone. Resetting the settings also removes the cloud
logins saved on this device. What is stored in the cloud is never touched.

## 8. Scheduling and retention

VDBackup can run backups, and restores, automatically on a schedule. In the scheduler
you define a job with:

- a **target**: a single app, a set of apps, or **all apps** you installed (system apps are
  not included, and excluded apps are skipped), and the items/mode to use,
- the **users to back up**: on a device with more than one user, pick specific users or
  **All users** (which also covers a user added later, such as a work profile), and the job
  then runs one backup per user,
- an **action**: **Back up** (the default) or **Restore latest**, which restores each
  target app's most recent backup in internal storage,
- a destination,
- a **cron-like schedule**: hourly, daily or weekly, at a time you choose (HH:MM),
- a **retention** setting: **keep N** most recent backups of each app, older ones are
  pruned automatically (internal storage only, see below),
- optional **run conditions**: only on **Wi-Fi**, only while **charging**, only at or above
  a **minimum battery level**, and only on chosen **days of the week**.

Scheduled jobs are triggered by a boot-time heartbeat in the module: when a job is
due it runs, records its last-run time so it does not fire twice, and applies
retention to prune old backups. Because everything runs as root in the background,
scheduled backups do not need the WebUI to be open.

**What retention covers.** Keep-N works on the backups in `/sdcard/VDBackup`. Backups that
live only on an SD card, a cloud remote or Telegram are not pruned, so delete old ones there
yourself from the WebUI, or turn on **Apply "keep last N" to clouds and Snapshots too** in Settings.
It then deletes the older ones there as well, counting only what this device sent from v1.31 on. Pinned backups are always kept, and so is a Full backup that a
Differential still needs. Backups you start by hand are pruned only if you turn on **Apply
"keep last N" to manual backups too**.

**Folders and `/data/adb`.** A job can back up one or more folders, or `/data/adb`, instead of
apps. Keep-N then counts the copies of each folder, or of `/data/adb`. A folder backup you
start by hand can also take several folders at once.

**Run conditions (gates).** A scheduled job can carry conditions that must hold for it to
run: Wi-Fi only, charging only, a minimum battery level, and specific days of the week. When
a job is due but a condition is not met, it is **skipped and tried again at the next check**.
Its schedule does not advance, so it runs as soon as the condition is satisfied. A built-in
thermal safety check also skips a scheduled job while the device is too hot. Every such skip
is recorded in the activity log.

**Scheduled restore overwrites on every run.** A **Restore latest** job re-restores each
target app's most recent backup every time it fires, and restore is destructive: on every
run it **overwrites the app's current data** with the latest backup. This is deliberate and
opt-in, choose it only when you want the targets held at their most recent backup.

**Auto-backup on install/update.** In Settings you can turn on **automatic backup**: the
same background heartbeat notices apps that were newly installed or updated and backs them
up for you (with keep-N retention). The first run only records what is installed, so
enabling it never backs up your whole device at once.

**Excluded apps (blocklist).** Also in Settings, you can exclude apps you never want
backed up automatically or on a schedule, you can add several at once (multi-select), and
excluded apps are skipped by both.

**Backup presets.** Also in Settings, you can save named presets, sets of items to include, like APK only or APK + OBB, and pick one in the backup dialog to fill the item choices at once.

**Per-app backup items.** Also in Settings, you can choose exactly which items each app backs up in bulk, automatic and scheduled backups, for example APK only, or APK + OBB. A single manual backup still lets you pick at the time, starting from the app's set. Apps you do not set here back up everything.

**App tags.** Tap an app in Settings (Per-app items and tags) to give it free labels, for example games or work. Your labels then appear as tap-to-toggle chips above the app list: tap one or more to show the apps carrying any of them, and back up the whole group at once. You can also reach the labels from the Apps tab: tap an app, then Items and tags. The same place holds a free-text **Note** for the app.

**Activity log.** The Schedule tab has a **View activity log** button that opens a full
screen (instantly) showing the local audit trail, backups, restores, deletions, scheduled
and automatic runs, and prunes, newest first. An **Export logs** action saves a log file
(under the backups folder) you can attach to a feedback or bug report.

## 9. Migrating in: importing Neo-Backup and Android-DataBackup

If you are coming from Neo-Backup or Android-DataBackup, you do not have to start
over. From the **Backups** tab you can **import** your existing backups:

1. Point VDBackup at your existing Neo-Backup or Android-DataBackup backup location
   (import-scan lists what it finds there).
2. Choose which backups to import.
3. Start the import. Like other long operations it runs detached with live progress.

**Password-encrypted Neo-Backup backups are supported.** Neo-Backup's AES-256
encrypted backups can be imported, you are **prompted for the password** when it is
needed, and the password is used only to decrypt, never stored in the command line.

## 10. SSAID (device ANDROID_ID)

SSAID is the per-app `ANDROID_ID`, a device-level identifier that some apps read.
VDBackup can back it up and restore it, but this is the most sensitive thing it
touches, so it is handled with extra care:

- **It is OPTIONAL and OFF by default.** VDBackup will **never** capture or restore
  SSAID unless you turn it on explicitly for that job. The WebUI shows a clearly
  marked, highlighted "Optional" notice wherever SSAID appears (backup and restore),
  and it stays off until you opt in.
- **It applies only after a reboot on restore.** The Android settings provider caches
  these values, so a restored SSAID takes effect only after you reboot the device.
  Reboot before you open the restored app: opened earlier, it registers with a new ID.
- **The previous value is always backed up first.** Before overwriting any SSAID,
  VDBackup copies the live `settings_ssaid.xml` byte-for-byte to a timestamped backup
  (which is never auto-deleted). If that safety copy cannot be made, the overwrite
  does not happen. To roll back, restore that saved file and reboot.

**Recommendation:** leave SSAID off unless you specifically know you need it (for
example, a particular app that keys itself to the device ID and that you are migrating
deliberately). For ordinary app and data backups you do not need it.

## 11. Portability: opening backups on a PC

Your backups are **not locked into this module** and are **never hardware-bound**.
Everything uses standard formats, so you can open a backup on Windows, macOS or Linux
without VDBackup installed.

A Full backup folder contains a `manifest.json` (the source of truth describing each
file, the app version and the original owner/context), the APKs as `*.apk.zst`, and
the data archives as `<item>.tar.zst` (or `.tar.gz`, `.tar.lz4`, or plain `.tar` with no
compression), optionally with a trailing `.age` when encrypted.

To open one on a PC, in short:

- **Decrypt** (only if the file ends in `.age`) with the standard `age` tool and your
  passphrase.
- **Decompress and extract**: `.tar.zst` with `zstd` then `tar`, `.tar.gz` with `tar`
  directly, `.tar.lz4` with the `lz4` tool (`lz4 -d`) then `tar`. An APK is just a zstd-compressed APK,
  so decompressing `base.apk.zst` gives you a normal installable `base.apk`.
- **Differential** backups need the Full they were made from, named in `base` inside
  `manifest.json`. Extract the Full first and the differential over it, both with GNU tar and
  `--listed-incremental=/dev/null`. Without that option, files deleted since the Full come
  back.
- **Telegram** backups download as one `<package>__<date>_<version>.vdb.tar`. Extract it with
  `tar` and you have the normal backup folder.
- **Snapshot** repositories open with the standard `restic` tool and the repository password.

Every encrypted backup ships with a **RECOVERY** note containing the exact
copy-paste commands for Windows, macOS and Linux. See
[`../module/etc/RECOVERY.md`](../module/etc/RECOVERY.md) for the full, step-by-step kit.

Note that SELinux contexts, uid/gid and modes are stored inside the tar and are only
reapplied properly when you restore on Android, on a PC you still get all your files,
just without the Android-specific ownership being enforced.

## 12. Driving VDBackup from an AI assistant

VDBackup is built to be friendly to AI assistants and agents, not just people. The
WebUI is only one client of a small JSON API, an agent can administer **every** action
of the module headlessly through that same API (every command returns a single JSON
object, long operations run detached and you poll their progress, and the same safety
rails apply, SSAID stays opt-in, mutating actions stay confirmed and audited).

If you want an assistant to run your backups and restores for you, point it at
[`AI-AGENTS.md`](AI-AGENTS.md), which documents the full control surface: the command
contract, every verb with its arguments and return value, and the safety rules an
agent must respect.

## 13. Troubleshooting and FAQ

**Where are the logs?** Under the module state directory,
`/data/adb/vdbackup/logs/`. Live progress for a running operation is in
`progress-<opid>.json`, and the **audit trail** of mutating actions (restore, delete,
import, SSAID changes) is in `audit.jsonl`.

**A backup/restore seems stuck or I closed the WebUI.** Operations run detached, so
closing the WebUI does not stop them. Reopen the WebUI and it reattaches to any
running operation and shows current progress.

**I got an `ERR_...` message.** Errors are reported with a clear code. A few common
ones:
- `ERR_VERIFY`, a written archive did not match its manifest hash (verification
  caught a bad backup). Re-run the backup.
- `ERR_RESTORE_TEST`, a restore-test failed, the backup did not extract/verify
  cleanly and your live app was left untouched.
- `ERR_UNSAFE_ARCHIVE`, an archive was refused because it tried to write outside its
  target directory (absolute or `..` paths). This protects you from a tampered backup.
  Nothing was written.
- `ERR_QUOTA`, a cloud remote did not have enough free space for a Full upload, the backup
  was stopped before uploading anything.
- `ERR_CRYPTO_PASS`, encryption is on but no passphrase was given or stored, or the one given
  is wrong.
- `ERR_DEST_AUTH`, the destination refused the login. For an SD card or USB drive, check that it
  is inserted.
- `ERR_DEST_UNREACH` or `ERR_DEST_TIMEOUT`, the destination could not be reached, or took too long
  to answer. Check the network and the address.
- `ERR_DEST_DENIED` or `ERR_DEST_PATH`, the login works, but that folder cannot be used: no
  permission, or it does not exist.
- `ERR_RESTORE_SPACE`, there is not enough free space to restore. It is checked first, so nothing
  was changed.
- `ERR_NO_ITEMS`, the backup has none of the items you selected.
- `ERR_MIRROR_ENC`, a Mirror cannot be encrypted. Use Full or Snapshot for an encrypted backup.
- `ERR_DEST_EXISTS` or `ERR_REMOTE_EXISTS`, the name is already in use by another destination or
  remote.
- `WARN_SNAPSHOT_PARTIAL`, the snapshot was saved without some files that could not be read.
- `ERR_CANCELLED`, you cancelled the operation.
- `ERR_WORKER_DIED`, the operation stopped before it could finish, often because the device ran
  low on memory. Run it again.

**My remote destination fails.** Use the destination **test** in the Destinations tab
to validate credentials and connectivity. Remember that only cloud destinations need
the network, local backup/restore is fully offline.

**Does any of this phone home or download at runtime?** It reports nothing about you or your
backups to anyone. Apart from the cloud destinations you set up, it uses the network for two
things. It checks for module updates and installs them, and the automatic install can be
switched off in the **Updates** tab. On the **lite** edition only, it downloads `rclone` and
`restic` once, after you agree.

**Will my backup restore on a different phone?** Yes, backups are portable and not
tied to device hardware. (SSAID is the one device-specific exception, and it is opt-in
and reboot-applied, see [section 10](#10-ssaid-device-android_id).)

**My encrypted backup will not open, I lost the passphrase.** There is no recovery
backdoor by design, the passphrase is what protects the backup. Keep it safe.

## 14. Uninstalling

Uninstall VDBackup like any other module from your KernelSU / APatch / Magisk manager. Uninstalling **preserves your setup** and removes only transient state, so reinstalling later picks up your configuration, destinations and schedules. It keeps your backups under `/sdcard/VDBackup` (standard formats, openable on a PC without the module), your configuration under `/data/adb/vdbackup`, and your saved credentials, the rclone config and the age key under credential-encrypted `/data/misc_ce/0/vdbackup` (locked until the first unlock). To remove any of these too, delete that directory manually after uninstalling.

<!-- doc-footer -->

---

> _This documentation was generated with Claude (Anthropic) and is maintained by VD171. Corrections and improvements are welcome, see [CONTRIBUTING.md](../CONTRIBUTING.md)._
