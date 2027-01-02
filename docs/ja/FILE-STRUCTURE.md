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

> **Languages:** [English](../FILE-STRUCTURE.md) · [العربية](../ar/FILE-STRUCTURE.md) · [Čeština](../cs/FILE-STRUCTURE.md) · [Deutsch](../de/FILE-STRUCTURE.md) · [Español](../es/FILE-STRUCTURE.md) · [فارسی](../fa/FILE-STRUCTURE.md) · [Français](../fr/FILE-STRUCTURE.md) · [हिन्दी](../hi/FILE-STRUCTURE.md) · [Bahasa Indonesia](../id/FILE-STRUCTURE.md) · [Italiano](../it/FILE-STRUCTURE.md) · 日本語 · [한국어](../ko/FILE-STRUCTURE.md) · [Nederlands](../nl/FILE-STRUCTURE.md) · [Polski](../pl/FILE-STRUCTURE.md) · [Português](../pt/FILE-STRUCTURE.md) · [Русский](../ru/FILE-STRUCTURE.md) · [Svenska](../sv/FILE-STRUCTURE.md) · [ไทย](../th/FILE-STRUCTURE.md) · [Türkçe](../tr/FILE-STRUCTURE.md) · [Українська](../uk/FILE-STRUCTURE.md) · [Tiếng Việt](../vi/FILE-STRUCTURE.md) · [中文](../zh/FILE-STRUCTURE.md)

---

# ファイル構造

どこから始めればよいか分かるように、リポジトリにコメントを付けたマップです。

```
VD-Backup/
├── module/                         # フラッシュ可能なモジュール (これがzipのルート)
│   ├── module.prop                 # id、名前、バージョン (v1.29, v1.29.1...)、versionCode、作者
│   ├── customize.sh                # インストール: ガード、設定の初期化、権限の設定
│   ├── service.sh                  # ブートフック: 起動を待ち、スケジューラを開始する
│   ├── post-fs-data.sh             # 早期ブートフック: 準備済みの KeyStore 保管庫の復元を適用する (+ SSAID)
│   ├── uninstall.sh                # ユーザーデータを保持し、一時的な状態のみ削除する
│   ├── sepolicy.rule               # SELinux ルール (まだ不要)
│   ├── update.json                 # アプリ内アップデーターのマニフェスト
│   ├── update-*.json               # 同じマニフェスト、エディションごとに 1 つ
│   ├── vdlu/                       # VDLiveUpdate エンジン、その既定の設定と署名検証ツール
│   ├── .vd/sha256-gate.sh          # フラッシュ時に同梱ファイルの整合性を確認する
│   ├── scripts/                    # shell バックエンド (ディスパッチャ + 分離エンジン)
│   │   ├── common.sh               # 共有バックエンドの SSOT、helper + worker から読み込まれる
│   │   ├── helper.sh               # WebUI コマンドディスパッチャ (verb -> JSON)
│   │   ├── login.sh                # アプリの KeyStore 鍵とアカウント、保管庫の画面ロック確認
│   │   └── worker.sh               # 分離されたバックアップ/復元エンジン (UI を閉じても動き続ける)
│   ├── META-INF/.../update-binary  # 標準インストーラースタブ (Magisk/KernelSU/APatch)
│   ├── bin/<abi>/                  # ABI ごとの静的バイナリ (tar, zstd, rclone, ...)
│   │   ├── arm64-v8a/  armeabi-v7a/  x86/  x86_64/
│   ├── etc/                        # notify.sh, curl-ca.sh, authorize-landing.html (OAuth), RECOVERY.md, vdbackup_helper.dex, companion.apk
│   └── webroot/                    # WebUI
│       ├── index.html              # レイアウト (タブ: アプリ、バックアップ、保存先、設定、スケジュール、アップデート、情報)
│       ├── ns.js                   # WebUI namespace の prime (最初に読み込まれる)
│       ├── boot.js                 # <head> 内の anti-FOUC テーマ/スケール prime
│       ├── shell.js                # 共有 shell: テーマ、インターフェイスの拡大率、アクセント、言語ラベル
│       ├── scripts.js              # アプリロジック + root ブリッジ (execCommand/helper)
│       ├── i18n.js                 # 翻訳エンジン (I18N.t / apply / init / set)
│       ├── cs-dropdown.js          # テーマ対応のカスタムドロップダウン (共有コンポーネント)
│       ├── cs-dropdown.css         # テーマ対応のカスタムドロップダウン、スタイル
│       ├── vdlu.js                 # VDLiveUpdate の WebUI パネル (増分セルフアップデート)
│       ├── vdlu.css                # VDLiveUpdate パネルのスタイル
│       ├── vdlu-i18n/              # VDLiveUpdate パネルの翻訳、言語ごと
│       ├── theme.css               # 共有テーマ tokens + 3状態 (ライト / ダーク / auto) + スケール
│       ├── fonts.css               # セルフホストの Poppins + Roboto Mono @font-face
│       ├── styles.css              # VDBackup 固有のスタイル (パレット + theme.css からの body ベース)
│       ├── config.json             # WebUI マニフェスト (タイトル、アイコン、厳格な CSP)
│       ├── assets/                 # logo-icon.svg, logo-wordmark.svg, logo-wordmark.png
│       ├── fonts/                  # Poppins + Roboto Mono woff2
│       └── lang/                   # en.js (fallback) + en.json + さらに 21 個の <code>.json
├── companion/                      # 任意の Google Drive コンパニオンアプリ (Gradle/Kotlin)
├── dex/                            # フレームワークヘルパーのソース (Java) + ビルドスクリプト
├── README.md + README.<code>.md    # 英語 + 標準の 21 言語
├── CHANGELOG.md                    # 英語のみ
├── CONTRIBUTING.md                 # 貢献方法
├── CODE_OF_CONDUCT.md              # 貢献者行動規範
├── SECURITY.md                     # セキュリティポリシー + 報告方法
├── LICENSE                         # GNU AGPL-3.0-or-later
├── NOTICE.md                       # サードパーティに関する告知
├── module.yaml                     # モジュールカタログのメタデータ
├── docs/                           # すべての公開ドキュメント (下に展開)
├── tools/screenshots/              # 開発用 harness: WebUI をレンダリングする -> docs/screenshots (パッケージには含まれない)
└── .github/
    ├── workflows/ci.yml            # push と PR のたびにビルド/サニティチェック
    ├── workflows/VD-Backup.yml     # 手動リリース (workflow_dispatch)
    ├── workflows/bin-refresh.yml   # 週次チェック: 同梱ツールが変わったらパッチリリースを出す
    ├── workflows/wiki-sync.yml     # docs/ を wiki にミラーする
    ├── workflows/refresh-release-notes.yml  # リリースノートの再公開 (bot、再ビルドなし)
    ├── bin-versions.lock           # 直近のビルドで同梱したツールのバージョン
    ├── scripts/version.sh          # バージョンの更新 (v1.29 -> v1.30 ...) + update.json
    ├── scripts/build_bin.sh        # ABI ごとの静的バイナリをビルドする
    ├── scripts/package-variants.sh # 6 つのリリース zip をパッケージ化する
    ├── scripts/gen_wiki.sh         # docs/ から wiki ページを生成する
    ├── scripts/provenance-check.sh # リリース前にバイナリのマニフェストを確認する
    ├── scripts/*-lint.sh           # CI が実行するガード (アクセシビリティ、ワークフロー、ステージング)
    ├── scripts/release-notes-body.sh  # リリース本文: changelog + @Priv8_VD バナー
    ├── ISSUE_TEMPLATE/             # バグ / 機能のテンプレート
    └── PULL_REQUEST_TEMPLATE.md
```

## どこから始めるか

- **WebUI/UX または翻訳：** `module/webroot/`（および `lang/`）。
- **バックアップ/リストアのロジック：** `module/scripts/helper.sh` と `module/scripts/worker.sh`。
- **パッケージング/CI：** `.github/`。

## ドキュメント (docs/)

```
docs/                               # すべての公開ドキュメント
├── USER-GUIDE.md                   # エンドユーザーガイド
├── ARCHITECTURE.md                 # VDBackup の内部動作
├── FILE-STRUCTURE.md               # このファイル
├── BINARIES.md                     # 同梱バイナリ: 出所、バージョン、sha256
├── AI-AGENTS.md                    # repo で作業する AI エージェント向けのメモ
├── <code>/                         # 21 の翻訳 (ar cs de es fa fr hi id it ja ko nl pl pt ru sv th tr uk vi zh)
│   ├── USER-GUIDE.md  ARCHITECTURE.md  FILE-STRUCTURE.md  BINARIES.md  AI-AGENTS.md
│   ├── SECURITY.md  CODE_OF_CONDUCT.md  CONTRIBUTING.md
│   └── RECOVERY.md  bug_report.md  feature_request.md  PULL_REQUEST_TEMPLATE.md
├── _tree-comments/                 # このツリーのコメントの翻訳、言語ごと
└── screenshots/<code>/             # 生成された WebUI のスクリーンショット、言語ごと
```

<!-- doc-footer -->

---

> _このドキュメントは Claude (Anthropic) で生成され、VD171 によって保守されています。修正や改善を歓迎します。[CONTRIBUTING.md](CONTRIBUTING.md) を参照してください。_
