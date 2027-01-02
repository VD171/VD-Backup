#!/bin/sh
# ======================================================================
#  VD BACKUP  ::  root backup & restore, no grant prompt
#  Full app/data backup & restore as root: KernelSU/APatch/Magisk WebUI.
#
#  Copyright (C) 2026  VD171
#  SPDX-License-Identifier: AGPL-3.0-or-later
#
#  Free software under the GNU AGPL v3 or later. NETWORK COPYLEFT: run a
#  modified version, even as a service, and you MUST offer its source.
#
#  Site           : https://vd171.ru
#  Site           : https://vd.priv8.ru
#  Site           : https://vd171.github.io/VD-Modules/
#  Source         : https://github.com/VD171/VD-Backup
#  GitHub         : @VD171 https://github.com/VD171
#  XDA-Developers : @VD171 https://xdaforums.com/m/vd171.4699873/
#  XDA thread     : https://xdaforums.com/t/VD-Backup.4807267/
#  Telegram       : @VD_Priv8 https://t.me/VD_Priv8
#  Channel        : @Priv8_VD https://t.me/Priv8_VD
#  Discord        : @VD.Priv8 https://discord.com/users/1296831918989639721
#  E-mail         : vd.priv8@pm.me
# ======================================================================
#
# update-manifests.sh <version-name>
# Write size, SHA-256 and address of the zips in the current folder into module/update.json, the per-variant manifests
# and update-mmrl.json. Apart from the packager, so that a run that finds its version already published can take these
# from the published zips: a rebuilt zip never has the same bytes, and its hash would make every update fail.
# Env: NOTES (optional release-notes string).
set -e

VER="${1:?usage: update-manifests.sh <version>}"
: "${NOTES:=}"
base="https://github.com/VD171/VD-Backup/releases/download/${VER}"
sed -i "s#\"zipUrl\": \".*\"#\"zipUrl\": \"${base}/VD-Backup-${VER}-universal-full.zip\"#" module/update.json

# Fill update.json size/sha256/notes from the universal-full zip.
zip="VD-Backup-${VER}-universal-full.zip"
sz=$(stat -c%s "$zip"); shx=$(sha256sum "$zip" | cut -d' ' -f1)
tmp=$(mktemp)
jq --argjson size "$sz" --arg sha "$shx" --arg notes "$NOTES" \
   '.size=$size | .sha256=$sha | .notes=$notes' module/update.json > "$tmp"
mv "$tmp" module/update.json

# Per-variant update manifests: each zip's module.prop points to its own manifest,
# so the root manager keeps the installed variant on update.
gen() {
  zip="VD-Backup-${VER}-$1.zip"
  sz=$(stat -c%s "$zip"); shx=$(sha256sum "$zip" | cut -d' ' -f1)
  jq --arg url "${base}/${zip}" --argjson size "$sz" --arg sha "$shx" \
     '.zipUrl=$url | .size=$size | .sha256=$sha' module/update.json > "module/$2"
}
gen universal-lite   update-universal-lite.json
gen arm64-v8a-full   update-arm64-v8a.json
gen armeabi-v7a-full update-armeabi-v7a.json
gen x86-full         update-x86.json
gen x86_64-full      update-x86_64.json

# MMRL serves the universal-lite directly (no 50MB cap); cloud binaries fetched on
# demand via the signed VDLU feed. The in-app update.json stays on the full zip.
zip="VD-Backup-${VER}-universal-lite.zip"
sz=$(stat -c%s "$zip"); shx=$(sha256sum "$zip" | cut -d' ' -f1)
jq --arg url "${base}/${zip}" --argjson size "$sz" --arg sha "$shx" \
   '.zipUrl=$url | .size=$size | .sha256=$sha' module/update.json > module/update-mmrl.json
cat module/update-mmrl.json
