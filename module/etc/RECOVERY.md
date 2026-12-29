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

> **Languages:** English · [العربية](../../docs/ar/RECOVERY.md) · [Čeština](../../docs/cs/RECOVERY.md) · [Deutsch](../../docs/de/RECOVERY.md) · [Español](../../docs/es/RECOVERY.md) · [فارسی](../../docs/fa/RECOVERY.md) · [Français](../../docs/fr/RECOVERY.md) · [हिन्दी](../../docs/hi/RECOVERY.md) · [Bahasa Indonesia](../../docs/id/RECOVERY.md) · [Italiano](../../docs/it/RECOVERY.md) · [日本語](../../docs/ja/RECOVERY.md) · [한국어](../../docs/ko/RECOVERY.md) · [Nederlands](../../docs/nl/RECOVERY.md) · [Polski](../../docs/pl/RECOVERY.md) · [Português](../../docs/pt/RECOVERY.md) · [Русский](../../docs/ru/RECOVERY.md) · [Svenska](../../docs/sv/RECOVERY.md) · [ไทย](../../docs/th/RECOVERY.md) · [Türkçe](../../docs/tr/RECOVERY.md) · [Українська](../../docs/uk/RECOVERY.md) · [Tiếng Việt](../../docs/vi/RECOVERY.md) · [中文](../../docs/zh/RECOVERY.md)

---

# VDBackup: recover a backup on a PC (Windows / macOS / Linux)

Your VDBackup backups use **standard formats**, so you can open them anywhere,
without this module. A backup folder contains a `manifest.json`, the APKs
(`*.apk.zst`) and the data archives (`<item>.tar.zst`, `.tar.gz`, `.tar.lz4` or plain
`.tar`), optionally encrypted with a trailing `.age`. Special, folder and `/data/adb`
backups are the same kind of folder, with archives named after what they hold.

**If the data is encrypted**, the metadata is encrypted too, so none of it leaks to
anyone who only has the files. The folder then also holds `manifest.full.age` (the full
manifest) and two small `stub.*.age` files. `manifest.json` is only a tiny non-sensitive
marker in that case, and the real details are in `manifest.full.age`. Everything portable
(the data archives and `manifest.full.age`) decrypts with just your **passphrase**, see
step 1. The `stub.dev.age` / `stub.pass.age` files are only the module's on-device listing
cache. You can ignore them on a PC.

## Tools you may need

- **zstd**: https://github.com/facebook/zstd/releases  (macOS: `brew install zstd`, Linux: `apt install zstd`)
- **age** (only for `.age` files): https://github.com/FiloSottile/age/releases
- `tar` is built into macOS, Linux and modern Windows 10/11.
- `gzip` is built in everywhere, for `.tar.gz` you need nothing extra.
- **lz4** (only for `.tar.lz4`): https://github.com/lz4/lz4/releases
- **GNU tar** (only for a Differential backup, macOS: `brew install gnu-tar`, then use `gtar`).
- **restic** (only for a Snapshot backup): https://github.com/restic/restic/releases

## 1. Decrypt (only if the file ends with `.age`)

Passphrase (the portable way, works on any PC with just your passphrase):

```
age -d -o data.tar.zst  data.tar.zst.age      # age will prompt for the passphrase
```

Do the same for each `*.age` file (APKs and data archives). If the backup is encrypted,
decrypt `manifest.full.age` the same way to read the full manifest:

```
age -d -o manifest.json  manifest.full.age    # the full, readable manifest
```

## 2. Decompress + extract

`.tar.zst`:

```
zstd -d data.tar.zst            # -> data.tar
tar  -xf data.tar               # extracts the files
```

`.tar.gz`:

```
tar -xzf data.tar.gz
```

`.tar.lz4`:

```
lz4 -d data.tar.lz4 data.tar
tar -xf data.tar
```

`.tar` (compression off):

```
tar -xf data.tar
```

APKs are just zstd-compressed APK (ZIP) files:

```
zstd -d base.apk.zst            # -> base.apk  (a normal installable APK)
```

## 3. Differential backups

A Differential holds only what changed since the Full backup it was made from. Extract the
Full first, then the Differential over it, in the same folder and with GNU tar. The option
below makes tar apply the deletions too:

```
tar --listed-incremental=/dev/null -xf full/data.tar
tar --listed-incremental=/dev/null -xf differential/data.tar
```

## 4. Backups that are not a folder

- **Telegram:** each backup is one `.vdb.tar` file. Extract it with `tar -xf` and you get the
  folder described above.
- **Snapshot (restic):** list what the repository holds, then restore one by its id:

```
restic -r <repository> snapshots --tag vdbackup
restic -r <repository> restore <id> --target restored
```

- **Mirror:** plain files, copied as they are. Only the APKs are compressed (`*.apk.zst`).
- **Settings export:** `vdbackup-config-<date>.tar.zst.age`, opened with steps 1 and 2. It
  holds your saved credentials, so treat it like a password.

## Notes

- Extracted files keep their relative paths, the SELinux context, uid/gid and modes
  are inside the tar (and are reapplied properly only when you restore on Android).
- `manifest.json` describes exactly what each file is, the app version and the
  original owner/context. It is the source of truth. For an encrypted backup the full
  manifest is `manifest.full.age` (decrypt it as in step 1), and the plaintext `manifest.json`
  is only a small marker and carries no sensitive data.
- Ordinary passphrase-encrypted backups can be opened on any machine with that passphrase.

## Local emergency rollback on the original device

Before restoring ADB files or staging a KeyStore restore, VDBackup saves the
affected live files under `/data/misc_ce/0/vdbackup/rollback/` with root-only
access. These `*.tar.zst.age` archives use the separate device identity
`identity.txt` in that directory. Unlock Android user 0 first. With root access,
use `age -d -i identity.txt -o recovery.tar.zst ARCHIVE.tar.zst.age` in a
private workspace. Inspect the archive before recovery. Protect the identity
separately from any exported archives. A wipe that loses the identity also
loses access to these archives. The boot-time KeyStore swap uses its own
same-filesystem previous directory and needs no access to the identity.

Keep a verified independent copy before deleting any rollback files. VDBackup
retains verified rollback archives until manual removal. It retries migration
of older shared rollback archives during backup-folder maintenance. An audit
entry with `ERR_ROLLBACK_MIGRATION` means the old directory needs attention.
Check user 0 is unlocked and there is free space. Preserve the source until
a private, readable copy has been verified.

<!-- doc-footer -->

---

> _This documentation was generated with Claude (Anthropic) and is maintained by VD171. Corrections and improvements are welcome, see [CONTRIBUTING.md](../../CONTRIBUTING.md)._
