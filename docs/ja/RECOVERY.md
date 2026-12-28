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

> **Languages:** [English](../../module/etc/RECOVERY.md) · [العربية](../ar/RECOVERY.md) · [Čeština](../cs/RECOVERY.md) · [Deutsch](../de/RECOVERY.md) · [Español](../es/RECOVERY.md) · [فارسی](../fa/RECOVERY.md) · [Français](../fr/RECOVERY.md) · [हिन्दी](../hi/RECOVERY.md) · [Bahasa Indonesia](../id/RECOVERY.md) · [Italiano](../it/RECOVERY.md) · 日本語 · [한국어](../ko/RECOVERY.md) · [Nederlands](../nl/RECOVERY.md) · [Polski](../pl/RECOVERY.md) · [Português](../pt/RECOVERY.md) · [Русский](../ru/RECOVERY.md) · [Svenska](../sv/RECOVERY.md) · [ไทย](../th/RECOVERY.md) · [Türkçe](../tr/RECOVERY.md) · [Українська](../uk/RECOVERY.md) · [Tiếng Việt](../vi/RECOVERY.md) · [中文](../zh/RECOVERY.md)

---

# VDBackup: PC でバックアップを復元する（Windows / macOS / Linux）

VDBackup のバックアップは **標準フォーマット** を使うため、このモジュールなしで
どこでも開けます。バックアップのフォルダには、`manifest.json`、APK
（`*.apk.zst`）、データアーカイブ（`<item>.tar.zst`、`.tar.gz`、`.tar.lz4`、または素の `.tar`）が含まれ、
末尾に `.age` が付いて暗号化されている場合があります。特別、フォルダ、`/data/adb` のバックアップも同じ種類の
フォルダで、アーカイブには中身に応じた名前が付きます。

**データが暗号化されている場合**、メタデータも暗号化されるため、ファイルだけを持つ人には何も漏れません。
そのときフォルダには `manifest.full.age`（完全なマニフェスト）と、2 つの小さな `stub.*.age` ファイルも
含まれます。その場合、`manifest.json` は機微でない小さなマーカーにすぎず、本当の詳細は
`manifest.full.age` にあります。ポータブルなもの（データアーカイブと `manifest.full.age`）はすべて、
あなたの **パスフレーズ** だけで復号できます。ステップ 1 を参照してください。`stub.dev.age` /
`stub.pass.age` ファイルは、モジュールのオンデバイスの一覧キャッシュにすぎません。PC では無視して
構いません。

## 必要になるかもしれないツール

- **zstd**: https://github.com/facebook/zstd/releases  (macOS: `brew install zstd`、Linux: `apt install zstd`)
- **age**（`.age` ファイルの場合のみ）: https://github.com/FiloSottile/age/releases
- `tar` は macOS、Linux、最新の Windows 10/11 に組み込まれています。
- `gzip` はどこにでも組み込まれています。`.tar.gz` には追加で何も要りません。
- **lz4**（`.tar.lz4` の場合のみ）: https://github.com/lz4/lz4/releases
- **GNU tar**（差分バックアップの場合のみ。macOS では `brew install gnu-tar` のあと `gtar` を使います）。
- **restic**（スナップショットバックアップの場合のみ）: https://github.com/restic/restic/releases

## 1. 復号（ファイルが `.age` で終わる場合のみ）

パスフレーズ（ポータブルな方法。パスフレーズだけでどの PC でも動作します）：

```
age -d -o data.tar.zst  data.tar.zst.age      # age will prompt for the passphrase
```

各 `*.age` ファイル（APK とデータアーカイブ）について同じことを行います。バックアップが暗号化されて
いる場合、完全なマニフェストを読むには、同じ方法で `manifest.full.age` を復号します：

```
age -d -o manifest.json  manifest.full.age    # the full, readable manifest
```

## 2. 伸長 + 展開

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

`.tar`（圧縮オフ）：

```
tar -xf data.tar
```

APK は単に zstd で圧縮された APK（ZIP）ファイルです：

```
zstd -d base.apk.zst            # -> base.apk  (a normal installable APK)
```

## 3. 差分バックアップ

差分バックアップ（Differential）には、その元になった Full バックアップ以降に変更されたものだけが入っています。
まず Full を展開し、その上に差分を、同じフォルダで GNU tar を使って展開します。下のオプションを付けると、
tar は削除も反映します：

```
tar --listed-incremental=/dev/null -xf full/data.tar
tar --listed-incremental=/dev/null -xf differential/data.tar
```

## 4. フォルダではないバックアップ

- **Telegram：** 各バックアップは 1 つの `.vdb.tar` ファイルです。`tar -xf` で展開すると、上で説明した
  フォルダが得られます。
- **スナップショット（restic）：** リポジトリの内容を一覧し、id を指定して 1 つを復元します：

```
restic -r <repository> snapshots --tag vdbackup
restic -r <repository> restore <id> --target restored
```

- **ミラー：** 素のファイルがそのままコピーされています。圧縮されているのは APK だけです（`*.apk.zst`）。
- **設定のエクスポート：** `vdbackup-config-<date>.tar.zst.age` で、ステップ 1 と 2 で開けます。保存済みの
  認証情報が入っているので、パスワードと同じように扱ってください。
## 注記

- 展開されたファイルは相対パスを保ちます。SELinux コンテキスト、uid/gid、モードは
  tar の中にあります（そして、Android でリストアしたときにのみ適切に再適用されます）。
- `manifest.json` は、各ファイルが正確に何であるか、アプリのバージョン、元の
  所有者/コンテキストを記述します。これが真実の源です。暗号化されたバックアップでは、完全な
  マニフェストは `manifest.full.age` です（ステップ 1 のように復号します）。平文の `manifest.json`
  は小さなマーカーにすぎず、機微なデータは含みません。
- ここにあるものはどれも特定のデバイスに結び付けられていません。同じパスフレーズがどのマシンでも
  機能します。

<!-- doc-footer -->

---

> _このドキュメントは Claude (Anthropic) で生成され、VD171 によって保守されています。修正や改善を歓迎します。[CONTRIBUTING.md](CONTRIBUTING.md) を参照してください。_
