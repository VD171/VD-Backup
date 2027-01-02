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
# package-variants.sh <version-name>
# Build the full release variant set from the staged module/ tree, so a release
# and a binary-refresh patch publish the SAME assets the KernelSU catalog and MMRL
# expect. Produces the on-demand cloud addons, the six flashable zips
# (universal-full/lite + four per-ABI) with per-variant baselines, update manifests
# and .sha256 companions, and update.json + update-mmrl.json.
# Preconditions (set by the caller): module/ staged with built bin/<abi>/, a
# module/update.json from version.sh, README.md and LICENSE in the repo root.
# Env: VER (version name, or $1), NOTES (optional release-notes string).
set -e

VER="${1:-$VER}"
: "${NOTES:=}"
[ -n "$VER" ] || { echo "package-variants: need a version name (\$VER or \$1)" >&2; exit 2; }
WS="${GITHUB_WORKSPACE:-$(pwd)}"
base="https://github.com/VD171/VD-Backup/releases/download/${VER}"
RAW="https://raw.githubusercontent.com/VD171/VD-Backup/main/module"

# update.json -> the universal-full asset (superset; every ABI + every binary).
url="${base}/VD-Backup-${VER}-universal-full.zip"
sed -i "s#\"zipUrl\": \".*\"#\"zipUrl\": \"${url}\"#" module/update.json

# On-demand cloud addons: one per-ABI archive (rclone + restic + lib closure) the
# lite edition fetches at first use and verifies against the sha256 baked here.
mkdir -p module/etc
printf '{\n' > module/etc/cloud_addons.json
first=1
for abi in arm64-v8a armeabi-v7a x86 x86_64; do
  [ -d "module/bin/$abi" ] || continue
  out="assets-${VER}-$abi.tar.zst"
  ( cd "module/bin/$abi" && tar -c rclone restic $([ -d lib ] && echo lib) | zstd -19 -T0 -q -o "$WS/$out" -f )
  sha=$(sha256sum "$out" | cut -d' ' -f1); size=$(stat -c%s "$out")
  [ $first = 1 ] || printf ',\n' >> module/etc/cloud_addons.json
  first=0
  printf '  "%s": {"url":"%s/%s","sha256":"%s","size":%s,"tools":["rclone","restic"]}' "$abi" "$base" "$out" "$sha" "$size" >> module/etc/cloud_addons.json
done
printf '\n}\n' >> module/etc/cloud_addons.json
cat module/etc/cloud_addons.json

# Stage README + LICENSE into the module so every zip ships them.
cp README.md LICENSE module/

# Six flashable zips from throwaway pruned copies of the staged module.
VCODE="$(sed -n 's/^versionCode=//p' module/module.prop)"
set_updatejson() { sed -i "s#^updateJson=.*#updateJson=${RAW}/$2#" "$1/module.prop"; }
# Seed each variant with a KEYLESS vdlu/baseline.json (content-addressed manifest of
# exactly what THAT zip ships) so a fresh install is "born current". vdlu-pack only
# hashes + gzips (no private key), safe in CI; the SIGNED feed is produced off-CI.
# Pruning must happen BEFORE the seed so the baseline matches the installed tree.
# What this edition leaves out on purpose, for the updater: the feed carries the full tree, and without this list an
# update would bring the missing files in and swap the edition's own update address for the full one.
omit() { _o="$1"; shift; { echo '# left out of this edition on purpose'; [ $# = 0 ] || printf '%s\n' "$@"; } > "$_o/vdlu/omit"; }
# The .sha256 companions go in first: when a corrupt byte stops the extraction, what is missing is then a file whose
# companion is already there, and the check at install time sees it.
mkzip() {   # <tree> <zip>
  _mz="$PWD/$2"; rm -f "$_mz"
  ( cd "$1" && { printf '%s\n' customize.sh .vd/sha256-gate.sh; find . -name '*.sha256' | LC_ALL=C sort; } | zip -q9 -X "$_mz" -@ && zip -qr9 -X "$_mz" . )
}
seed_baseline() {
  rm -f "$1"/bin/*/.gitkeep
  rm -f "$1"/vdlu/RELEASE.md
  if python3 .github/scripts/vdlu-pack "$1" "/tmp/bl-$(basename "$1")" vdbackup "$VCODE" \
       --version-name "$VER" --channel stable >/dev/null 2>&1 \
     && [ -s "/tmp/bl-$(basename "$1")/manifest.json" ]; then
    cp "/tmp/bl-$(basename "$1")/manifest.json" "$1/vdlu/baseline.json"
  else
    echo "::error::vdlu baseline seed failed for $1" >&2; exit 1
  fi
}
# 1. universal-full: all ABIs, every binary
rm -rf _m_*   # left by an interrupted run, "cp" would nest the new tree inside it
cp -a module _m_unifull
seed_baseline _m_unifull
sh .github/scripts/gen-sha256.sh _m_unifull
mkzip _m_unifull "VD-Backup-${VER}-universal-full.zip"
# 2. universal-lite: all ABIs, without the two largest binaries (rclone, restic)
cp -a module _m_unilite
rm -f _m_unilite/bin/*/rclone _m_unilite/bin/*/restic
omit _m_unilite 'bin/*/rclone' 'bin/*/restic'
set_updatejson _m_unilite update-universal-lite.json
seed_baseline _m_unilite
sh .github/scripts/gen-sha256.sh _m_unilite
mkzip _m_unilite "VD-Backup-${VER}-universal-lite.zip"
# 3-6. per-ABI full: one ABI dir only, every binary for that architecture
for abi in arm64-v8a armeabi-v7a x86 x86_64; do
  cp -a module "_m_$abi"
  for d in "_m_$abi"/bin/*/; do [ "$(basename "$d")" = "$abi" ] || rm -rf "$d"; done
  omit "_m_$abi"
  set_updatejson "_m_$abi" "update-$abi.json"
  seed_baseline "_m_$abi"
  sh .github/scripts/gen-sha256.sh "_m_$abi"
  mkzip "_m_$abi" "VD-Backup-${VER}-$abi-full.zip"
done

# Orphan .sha256 guard on the FINAL zips (a dropped target would abort the flash).
command -v unzip >/dev/null 2>&1 || sudo apt-get install -y unzip
sh .github/scripts/zip-orphan-check.sh VD-Backup-${VER}-*.zip

# update.json, one manifest per variant and update-mmrl.json, from the zips just built.
NOTES="$NOTES" sh .github/scripts/update-manifests.sh "$VER"

# A published release cannot be corrected: each zip is checked against its own baseline, manifest and changelog now.
for v in universal-full: universal-lite:-universal-lite arm64-v8a-full:-arm64-v8a armeabi-v7a-full:-armeabi-v7a x86-full:-x86 x86_64-full:-x86_64; do
  python3 .github/scripts/release-check.py "VD-Backup-${VER}-${v%%:*}.zip" --update "module/update${v#*:}.json" --changelog CHANGELOG.md
done
