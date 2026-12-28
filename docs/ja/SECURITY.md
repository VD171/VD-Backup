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

> **Languages:** [English](../../SECURITY.md) · [العربية](../ar/SECURITY.md) · [Čeština](../cs/SECURITY.md) · [Deutsch](../de/SECURITY.md) · [Español](../es/SECURITY.md) · [فارسی](../fa/SECURITY.md) · [Français](../fr/SECURITY.md) · [हिन्दी](../hi/SECURITY.md) · [Bahasa Indonesia](../id/SECURITY.md) · [Italiano](../it/SECURITY.md) · 日本語 · [한국어](../ko/SECURITY.md) · [Nederlands](../nl/SECURITY.md) · [Polski](../pl/SECURITY.md) · [Português](../pt/SECURITY.md) · [Русский](../ru/SECURITY.md) · [Svenska](../sv/SECURITY.md) · [ไทย](../th/SECURITY.md) · [Türkçe](../tr/SECURITY.md) · [Українська](../uk/SECURITY.md) · [Tiếng Việt](../vi/SECURITY.md) · [中文](../zh/SECURITY.md)

---

# セキュリティポリシー

VDBackup はルートとして動作し、あなたのデータ、そして（任意で）認証情報と
暗号化パスフレーズを扱います。私たちはセキュリティを真剣に受け止めています。

## 脆弱性の報告

- **Site:** https://vd171.ru
- **Site:** https://vd.priv8.ru
- **Issues:** https://github.com/VD171/VD-Backup/issues
- **GitHub:** [@VD171](https://github.com/VD171)
- **XDA-Developers:** [@VD171](https://xdaforums.com/m/vd171.4699873/)
- **XDA thread:** https://xdaforums.com/t/VD-Backup.4807267/
- **Telegram:** [@VD_Priv8](https://t.me/VD_Priv8)
- **Channel:** [@Priv8_VD](https://t.me/Priv8_VD)
- **Discord:** [@VD.Priv8](https://discord.com/users/1296831918989639721)
- **E-mail:** vd.priv8@pm.me

明確な説明と、可能であれば再現手順を含めてください。できる限り速やかに対応し、
ご希望であればあなたのクレジットを記載します。

## スコープに関する注記

- 保存された認証情報とパスフレーズは、Android が暗号化するストレージ上の root 専用ファイルです。
  バックアップがデバイス固有のハードウェアキーに結び付けられることはありません（そのため可搬性が
  保たれます）。つまり、暗号化されたバックアップを保護するのはパスフレーズです。強いものを選んでください。
- これらの認証情報は資格情報暗号化ストレージ（`/data/misc_ce`）にあり、再起動後の最初のロック解除まで施錠されるため、`/data/adb` と違ってそれ以前は決して読めません。モジュールの更新は古いコピーを恒久的にそこへ移し（元を消す前に各ファイルを検証）、再インストールをまたいで残ります。例外が 1 つあります。restic リポジトリのアドレス内に入力したログイン情報は、その保存先とともに `/data/adb` の下に保存されるため、ログインが必要なリポジトリはそれを踏まえて保護してください。
- ローカルのバックアップ先はそれ自体が保存時に暗号化されたままである必要があります。内部とリムーバブルのユーザーストレージのみが許可され、`/data/adb`・`/data/system` や最初のロック解除前に読めるパス、`..` のトラバーサルは不可です。リムーバブル SD/USB は保存時に暗号化されないため、バックアップの暗号化を有効にするよう警告されます（ブロックはしません）。
- 任意の Google Drive コンパニオンアプリは、ルートやアンロックされたブートローダーを
  露呈しないよう、常に [HMA-OSS](https://github.com/frknkrc44/HMA-OSS) で隠すべきです。
- 復元は root として実行されるため、各アーカイブは展開される前、そして置き換えられるデータが消去される前に
  検査されます。内容が対象の外を指すもの（絶対パスや `..` コンポーネント）は拒否されます。
- ビルド済みのバイナリとライブラリはいずれも公開アップストリームまでたどることができ、正確なバージョン、
  アドレス、SHA-256 が記録されています。マニフェストは端末上に同梱されるため、同梱されたペイロードを監査できます。
  [BINARIES.md](BINARIES.md) を参照してください。

<!-- doc-footer -->

---

> _このドキュメントは Claude (Anthropic) で生成され、VD171 によって保守されています。修正や改善を歓迎します。[CONTRIBUTING.md](CONTRIBUTING.md) を参照してください。_
