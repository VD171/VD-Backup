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

## lz4

VDBackup ships the `lz4` program to create and open `lz4` archives. It is compiled
from the official source with the Android NDK in the release workflow, one executable
per ABI with its own library linked in statically. The source URL and the SHA-256 of
the source archive are recorded in `PROVENANCE.json`.

- **Project:** lz4
- **Author:** Yann Collet
- **License:** GPL-2.0-or-later (the `lz4` program), BSD-2-Clause (the `liblz4` library)
- **Source:** https://github.com/lz4/lz4 (release 1.12.0)

License of the library, as distributed with it:

```text
LZ4 Library
Copyright (c) 2011-2020, Yann Collet
All rights reserved.

Redistribution and use in source and binary forms, with or without modification,
are permitted provided that the following conditions are met:

* Redistributions of source code must retain the above copyright notice, this
  list of conditions and the following disclaimer.

* Redistributions in binary form must reproduce the above copyright notice, this
  list of conditions and the following disclaimer in the documentation and/or
  other materials provided with the distribution.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR
ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
(INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON
ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```

## Other bundled binaries

VDBackup also bundles standard command-line tools (such as `tar`, `zstd`, `gzip`,
`rclone`, `restic`, `rsync`, OpenSSH, `age`, `jq`, `sqlite3`, `curl` and OpenSSL), taken
from the official Termux package repository, and the `abx2xml` / `xml2abx` converters from
https://github.com/rhythmcache/android-xml-converter. Each is under its own upstream license. They
are listed, with versions and provenance, in [docs/BINARIES.md](docs/BINARIES.md).
