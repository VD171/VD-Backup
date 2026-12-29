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

# Third-Party Notices

VDBackup is distributed under the GNU AGPL-3.0-or-later. It also bundles and
distributes third-party software, acknowledged below with its author, license,
and source. Each component remains under its own license.

## mtproto-store

VDBackup's Telegram backup backend ships the `mtproto-store` binary (bundled in
the release asset) so backups can be stored on Telegram.

- **Project:** mtproto-store
- **Authors:** VictorGabriel7Dev, derived from work by Ash (@ash-iir)
- **License:** GNU AGPL-3.0-or-later
- **Source:** https://github.com/VictorGabriel7Dev/mtproto-store

mtproto-store is free software under the GNU AGPL v3 or later. Under this network
copyleft license, anyone running a modified version (even as a network service)
must offer its corresponding source. The complete, corresponding source for the
version distributed here is available at the URL above.

## Forge

The WebUI loads Digital Bazaar's Forge locally when native credential encryption
is unavailable. `module/webroot/vendor/forge.min.js` is the unmodified
`dist/forge.min.js` from [node-forge 1.4.5](https://www.npmjs.com/package/node-forge/v/1.4.5).
Its SHA-256 is `18d1bb0d35da9b8a9272abe2f04643adf97981c685ad1ab44a290f8e5103a321`.
The [BSD 3-Clause license and notices](module/webroot/vendor/forge.LICENSE.txt)
ship alongside it. The [source](https://github.com/digitalbazaar/forge) is maintained by Digital Bazaar.

## Other bundled binaries

VDBackup also bundles standard command-line tools (such as `tar`, `zstd`, `gzip`,
`rclone`, `restic`, `rsync`, OpenSSH, `age`, `jq`, `sqlite3`, `curl` and OpenSSL), taken
from the official Termux package repository, and the `abx2xml` / `xml2abx` converters from
https://github.com/rhythmcache/android-xml-converter. Each is under its own upstream license. They
are listed, with versions and provenance, in [docs/BINARIES.md](docs/BINARIES.md).
