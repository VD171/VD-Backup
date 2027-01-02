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

# vdlu-pack (vendored, keyless)

Copy of the canonical [VDLiveUpdate](https://github.com/VD171/VDLiveUpdate) (VDLU) producer `vdlu-pack` (same file), vendored so the
github CI can generate per-variant `vdlu/baseline.json` (the install "from:0" seed)
**without any private key**, `vdlu-pack` only hashes + gzips, it never signs.

- Source   : `producer/vdlu-pack` in the VDLiveUpdate repository
- Commit    : c8025b2ccc0e5fd4945e1f552b952c1aca2b82b0
- sha256    : a120367bb39a4db62e624f58bdca106207ec6d65b3f3d5fff79b1cf7402ade7b
- Stdlib-only (argparse, hashlib, json, os, shutil, subprocess, sys), no local imports.

The signed FEED (for the Pages site) is still produced + signed on the release
operator's machine with the private key, only the keyless baseline runs in CI.
Resync this file (and the sha above) whenever the canonical `vdlu-pack` changes.

generated with Claude
