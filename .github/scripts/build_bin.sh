#!/usr/bin/env bash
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
#  Assemble module/bin/<abi>/ by FETCHING prebuilt binaries from the Termux
#  package REPOSITORY (packages.termux.dev/apt): the official .debs, never from a
#  Termux installed on some Android device. Validated on device (Android 16/KSU):
#  Termux's GNU tar preserves user.*/security.* xattrs + SELinux labels, and
#  the binaries run standalone once their Termux libs are shipped alongside
#  (the engine sets LD_LIBRARY_PATH=$BIN/lib; Termux uses versioned sonames,
#  so there is no clash with the Android framework's libs).
#
#  For each ABI: resolve the tool packages + their transitive Depends from the
#  Termux Packages index, download and extract the .debs into a merged prefix,
#  copy the wanted binaries, then copy ONLY the shared-library closure each
#  binary needs (resolved with readelf) into bin/<abi>/lib.
#
#  lz4 is COMPILED here from its official source archive, pinned by SHA-256, with
#  the Android NDK pinned below: the Termux zstd is built without lz4 support.
#
#  Requirements (CI/ubuntu): curl, ar (binutils), tar, xz, zstd, readelf, and the
#  Android NDK (set NDK or ANDROID_NDK_HOME to its path). Runs unprivileged.

set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT_BASE="$ROOT/module/bin"
WORK="${WORK:-$(mktemp -d)}"

NDK_REV="29.0.14206865"
NDK="${NDK:-${ANDROID_NDK_HOME:-${ANDROID_NDK_ROOT:-}}}"
[ -n "$NDK" ] || { echo "::error::set NDK or ANDROID_NDK_HOME to Android NDK $NDK_REV" >&2; exit 1; }
[ "$(sed -n 's/^Pkg.Revision *= *//p' "$NDK/source.properties")" = "$NDK_REV" ] || { echo "::error::this build is pinned to NDK $NDK_REV" >&2; exit 1; }
REPO="${TERMUX_REPO:-https://packages.termux.dev/apt/termux-main}"

# ABI -> Termux arch
termux_arch() { case "$1" in
  arm64-v8a) echo aarch64 ;; armeabi-v7a) echo arm ;; x86) echo i686 ;; x86_64) echo x86_64 ;;
esac; }

ABIS="arm64-v8a armeabi-v7a x86 x86_64"
TOOL_PKGS="tar zstd gzip jq rclone restic rsync openssh age util-linux sqlite curl openssl"
WANT_BINS="tar zstd gzip jq rclone restic rsync ssh sftp age age-keygen script sqlite3 curl openssl"
# libs always provided by Android (never bundle these)
BIONIC="libc.so libm.so libdl.so liblog.so libandroid.so libz.so libselinux.so libc++.so libc++_shared.so libstdc++.so libEGL.so libnativehelper.so libbinder.so"

# field from a Packages stanza for a given package
pkgfield() { awk -v p="$1" -v f="$2" '
    $1=="Package:" {cur=$2}
    cur==p && $1==f":" {$1=""; sub(/^ /,""); print; exit}' "$3"; }

# sha256 of a file (empty if missing); never aborts under set -e/pipefail
sha() { { sha256sum "$1" 2>/dev/null || true; } | cut -d' ' -f1; }

# Supply-chain provenance (privacy/security HARD rule): record where EVERY shipped
# binary and library came from (official upstream, version, URL, sha256) plus the
# sha256 of every file actually shipped, so the prebuilt payload can be audited and
# reproduced; nothing opaque is bundled. Writes bin/<abi>/PROVENANCE.json, which
# survives the on-device ABI prune, so the audit trail ships with the module itself.
write_provenance() {
  local abi="$1" out="$OUT_BASE/$abi" w="$WORK/$abi" prov f rel first=1
  {
    printf '{\n'
    printf '  "abi": "%s",\n' "$abi"
    printf '  "generated_utc": "%s",\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    printf '  "policy": "Every file is fetched, or compiled from source, at build time from the official upstream listed below, never from a device. Audit: re-fetch the pinned sources, extract or compile with the recorded toolchain and flags, and compare the file sha256 values.",\n'
    printf '  "sources": [\n'
    [ -s "$w/src.jsonl" ] && sed -e 's/^/    /' -e '$!s/$/,/' "$w/src.jsonl"
    printf '  ],\n'
    printf '  "files": [\n'
    for f in "$out"/* "$out"/lib/*; do
      [ -f "$f" ] || continue
      case "$f" in */.gitkeep|*/PROVENANCE.json) continue ;; esac
      rel="${f#"$out"/}"
      [ "$first" = 1 ] || printf ',\n'; first=0
      printf '    {"path": "%s", "bytes": %s, "sha256": "%s"}' "$rel" "$(stat -c%s "$f")" "$(sha "$f")"
    done
    printf '\n  ]\n}\n'
  } > "$out/PROVENANCE.json"
  prov="$out/PROVENANCE.json"
  echo "  provenance: $prov ($(grep -c '"sha256"' "$prov") files, $(grep -c '"version"' "$prov") source packages)"
}

build_abi() {
  local abi="$1" arch; arch="$(termux_arch "$abi")"
  local out="$OUT_BASE/$abi"; local w="$WORK/$abi"; local prefix="$w/prefix"
  mkdir -p "$out/lib" "$w/deb" "$prefix"
  echo "== $abi ($arch) =="

  local idx="$w/Packages"
  curl -fsSL "$REPO/dists/stable/main/binary-$arch/Packages" -o "$idx"

  # BFS transitive Depends from the tool packages
  local seen="" queue="$TOOL_PKGS" pkg dep deps
  while [ -n "$queue" ]; do
    pkg="${queue%% *}"; queue="${queue#"$pkg"}"; queue="${queue# }"
    case " $seen " in *" $pkg "*) continue ;; esac; seen="$seen $pkg"
    deps="$(pkgfield "$pkg" Depends "$idx" | tr ',' ' ' | sed 's/([^)]*)//g')"
    for dep in $deps; do queue="$queue $dep"; done
  done

  # download + extract every resolved package (recording provenance for each .deb)
  : > "$w/src.jsonl"
  for pkg in $seen; do
    local fn ver want; fn="$(pkgfield "$pkg" Filename "$idx")"; [ -n "$fn" ] || continue
    curl -fsSL --retry 3 "$REPO/$fn" -o "$w/deb/$pkg.deb"
    # what arrived must be what the index names: cut short or changed on the way, it stops the build
    want="$(pkgfield "$pkg" SHA256 "$idx")"
    [ -n "$want" ] && [ "$(sha "$w/deb/$pkg.deb")" = "$want" ] || { echo "::error::$abi: $pkg.deb does not match the repository index" >&2; exit 1; }
    ver="$(pkgfield "$pkg" Version "$idx")"
    printf '{"type": "termux-deb", "package": "%s", "version": "%s", "url": "%s", "deb_sha256": "%s"}\n' \
      "$pkg" "$ver" "$REPO/$fn" "$(sha "$w/deb/$pkg.deb")" >> "$w/src.jsonl"
    local member; member="$(ar t "$w/deb/$pkg.deb" | grep '^data\.tar' | head -1)"
    ar p "$w/deb/$pkg.deb" "$member" > "$w/deb/$member"
    tar -xf "$w/deb/$member" -C "$prefix" || { echo "::error::$abi: could not unpack $pkg.deb ($member)" >&2; exit 1; }
    rm -f "$w/deb/$member"
  done
  local U="$prefix/data/data/com.termux/files/usr"

  # copy wanted binaries (follow symlinks). A missing core tool is FATAL: shipping a module that
  # silently lacks rclone/restic/tar/zstd (e.g. after an upstream rename) with only a log warning
  # is worse than failing the build. Every name in WANT_BINS is required in every ABI.
  local missing=""
  for b in $WANT_BINS; do
    if [ -e "$U/bin/$b" ]; then cp -Lf "$U/bin/$b" "$out/$b"
    else missing="$missing $b"; fi
  done
  [ -z "$missing" ] || { echo "::error::build_abi $abi: required upstream binaries not found:$missing" >&2; exit 1; }

  # shared-library closure (skip Go static tools with no NEEDED; skip bionic libs)
  local lqueue="" seenlib=""
  for b in $WANT_BINS; do [ -f "$out/$b" ] && lqueue="$lqueue $out/$b"; done
  while [ -n "$lqueue" ]; do
    f="${lqueue%% *}"; lqueue="${lqueue#"$f"}"; lqueue="${lqueue# }"
    for n in $(readelf -d "$f" 2>/dev/null | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p'); do
      case " $BIONIC " in *" $n "*) continue ;; esac
      case " $seenlib " in *" $n "*) continue ;; esac
      [ -f "$U/lib/$n" ] || { echo "::error::$abi: ${f##*/} needs $n, which no package brought" >&2; exit 1; }
      seenlib="$seenlib $n"; cp "$U/lib/$n" "$out/lib/$n"; lqueue="$lqueue $out/lib/$n"
    done
  done

  : > "$out/.gitkeep"
  echo "  bins: $(ls "$out" | grep -v '^\.' | grep -v '^lib$' | tr '\n' ' ')"
  echo "  libs: $(ls "$out/lib" | wc -l) ($(du -sh "$out/lib" | cut -f1))"
}

# Fallback ABX converter (static, no app_process): used only where the device lacks
# /system/bin/abx2xml (pre-A12). From rhythmcache/android-xml-converter releases.
ABX_RELEASE="${ABX_RELEASE:-build-11}"
abx_arch() { case "$1" in
  arm64-v8a) echo aarch64 ;; armeabi-v7a) echo armv7a ;; x86) echo i686 ;; x86_64) echo x86_64 ;;
esac; }
fetch_abx() {
  local abi="$1" aarch out tgz url
  aarch="$(abx_arch "$abi")"; out="$OUT_BASE/$abi"
  tgz="$WORK/$abi/abx.tgz"
  url="https://github.com/rhythmcache/android-xml-converter/releases/download/$ABX_RELEASE/abx-tools-android-$aarch.tar.gz"
  curl -fsSL --retry 3 "$url" -o "$tgz" || { echo "::error::$abi: could not download $url" >&2; exit 1; }
    printf '{"type": "abx-tool", "project": "rhythmcache/android-xml-converter", "release": "%s", "url": "%s", "archive_sha256": "%s"}\n' \
      "$ABX_RELEASE" "$url" "$(sha "$tgz")" >> "$WORK/$abi/src.jsonl"
    tar -xzf "$tgz" -C "$WORK/$abi"
    for b in abx2xml xml2abx; do [ -f "$WORK/$abi/$b" ] && { cp "$WORK/$abi/$b" "$out/$b"; chmod 0755 "$out/$b"; }; done
    echo "  abx fallback: $(ls "$out"/abx2xml "$out"/xml2abx 2>/dev/null | wc -l)/2"
}

# mtproto-store: static Go binary (Telegram as a backup destination via MTProto), fetched from its GitHub
# release. Tracks the LATEST release automatically, the same model as the Termux bins: build_bin resolves the
# newest tag, the provenance records package/version so the lock catches a change, and bin-refresh does a
# .patch bump on its own. No manual pin bump when mtproto-store ships a new version. With the GitHub API out of
# reach (it limits shared runners) the releases page answers the same question; failing that, the newer of
# MTPROTO_FALLBACK and the last version shipped is used, so a build never goes back to an older one.
MTPROTO_FALLBACK="v1.5.1"
mtproto_latest() {
  local url="https://api.github.com/repos/VictorGabriel7Dev/mtproto-store/releases/latest"
  if [ -n "${GITHUB_TOKEN:-}" ]; then
    curl -fsSL -H "Authorization: Bearer $GITHUB_TOKEN" "$url" 2>/dev/null
  else
    curl -fsSL "$url" 2>/dev/null
  fi | sed -n 's/.*"tag_name"[: ]*"\([^"]*\)".*/\1/p' | head -1
}
MTPROTO_RELEASE="$(mtproto_latest || true)"
[ -n "$MTPROTO_RELEASE" ] || MTPROTO_RELEASE="$(curl -fsSIL -o /dev/null -w '%{url_effective}' https://github.com/VictorGabriel7Dev/mtproto-store/releases/latest 2>/dev/null | sed -n 's#.*/releases/tag/##p' || true)"
[ -n "$MTPROTO_RELEASE" ] || MTPROTO_RELEASE="$( { echo "$MTPROTO_FALLBACK"; sed -n 's/^mtproto-store=//p' "$ROOT/.github/bin-versions.lock" 2>/dev/null; } | sort -V | tail -1)"
mtproto_asset() { case "$1" in arm64-v8a) echo linux-arm64 ;; armeabi-v7a) echo linux-armv7 ;; x86) echo linux-386 ;; x86_64) echo linux-amd64 ;; esac; }
fetch_mtproto() {
  local abi="$1" asset out bin url
  asset="$(mtproto_asset "$abi")"; [ -n "$asset" ] || return 0
  out="$OUT_BASE/$abi"; bin="$WORK/$abi/mtproto-store"
  url="https://github.com/VictorGabriel7Dev/mtproto-store/releases/download/$MTPROTO_RELEASE/mtproto-store-$asset"
  curl -fsSL --retry 3 "$url" -o "$bin" || { echo "::error::$abi: could not download $url" >&2; exit 1; }
    printf '{"type": "mtproto-store", "package": "mtproto-store", "version": "%s", "project": "VictorGabriel7Dev/mtproto-store", "release": "%s", "url": "%s", "archive_sha256": "%s"}\n' \
      "$MTPROTO_RELEASE" "$MTPROTO_RELEASE" "$url" "$(sha "$bin")" >> "$WORK/$abi/src.jsonl"
    cp "$bin" "$out/mtproto-store"; chmod 0755 "$out/mtproto-store"
    echo "  mtproto-store: fetched ($asset)"
}

# lz4: compiled from the official source archive. One executable with its own library inside, linked only
# against the Android C library. Built from inside the source directory with relative names, so no build
# path leaks into it and the same source, flags and NDK give the same bytes. API = the module's minimum:
# above it the NDK packs relocations in a format (RELR) that the Android 8 linker cannot apply.
LZ4_VERSION="1.12.0"
LZ4_URL="https://github.com/lz4/lz4/releases/download/v$LZ4_VERSION/lz4-$LZ4_VERSION.tar.gz"
LZ4_SHA256="90da509d3f0e5d4c6457ab1046a32c986a8e0785ab899086df1cffbcc2220954"
LZ4_API=26
LZ4_CFLAGS="-O3 -ffunction-sections -fdata-sections -Wl,--gc-sections -Ilib -Iprograms -DXXH_NAMESPACE=LZ4_ -DLZ4IO_MULTITHREAD -DLZ4F_MULTITHREAD=1"
ndk_triple() { case "$1" in
  arm64-v8a) echo aarch64-linux-android ;; armeabi-v7a) echo armv7a-linux-androideabi ;;
  x86) echo i686-linux-android ;; x86_64) echo x86_64-linux-android ;;
esac; }
fetch_lz4_source() {
  curl -fsSL "$LZ4_URL" -o "$WORK/lz4.tar.gz"
  [ "$(sha "$WORK/lz4.tar.gz")" = "$LZ4_SHA256" ] || { echo "::error::lz4 source sha256 mismatch: $(sha "$WORK/lz4.tar.gz")" >&2; exit 1; }
  tar -xzf "$WORK/lz4.tar.gz" -C "$WORK"
}
build_lz4() {
  local abi="$1" out="$OUT_BASE/$1" tc="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin"
  # shellcheck disable=SC2086
  ( cd "$WORK/lz4-$LZ4_VERSION" && "$tc/$(ndk_triple "$abi")$LZ4_API-clang" $LZ4_CFLAGS -o "$out/lz4" lib/*.c programs/*.c )
  "$tc/llvm-strip" "$out/lz4"; chmod 0755 "$out/lz4"
  if "$tc/llvm-readelf" -d "$out/lz4" | grep -q RELR; then echo "::error::lz4 $abi: RELR relocations need a newer Android than API $LZ4_API" >&2; exit 1; fi
  printf '{"type": "source-build", "package": "lz4", "version": "%s", "url": "%s", "archive_sha256": "%s", "toolchain": "Android NDK %s clang, api %s", "cflags": "%s", "command": "clang $cflags -o lz4 lib/*.c programs/*.c; llvm-strip lz4"}\n' \
    "$LZ4_VERSION" "$LZ4_URL" "$LZ4_SHA256" "$NDK_REV" "$LZ4_API" "$LZ4_CFLAGS" >> "$WORK/$abi/src.jsonl"
  echo "  lz4: compiled ($(stat -c%s "$out/lz4") bytes)"
}

# Every tool the module calls, in every ABI: one missing here would only be noticed on a user's device.
require_all() {
  local b miss=""
  for b in $WANT_BINS lz4 abx2xml xml2abx mtproto-store; do [ -s "$OUT_BASE/$1/$b" ] || miss="$miss $b"; done
  [ -z "$miss" ] || { echo "::error::$1: missing after the build:$miss" >&2; exit 1; }
}

fetch_lz4_source
for abi in $ABIS; do build_abi "$abi"; build_lz4 "$abi"; fetch_abx "$abi"; fetch_mtproto "$abi"; require_all "$abi"; write_provenance "$abi"; done
echo "done. binaries + libs under $OUT_BASE/<abi>/ (engine sets LD_LIBRARY_PATH=bin/<abi>/lib)"
echo "each bin/<abi>/ carries PROVENANCE.json (source + sha256 of every shipped file)"
