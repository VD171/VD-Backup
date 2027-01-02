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

> **Languages:** [English](../AI-AGENTS.md) · [العربية](../ar/AI-AGENTS.md) · [Čeština](../cs/AI-AGENTS.md) · [Deutsch](../de/AI-AGENTS.md) · [Español](../es/AI-AGENTS.md) · [فارسی](../fa/AI-AGENTS.md) · [Français](../fr/AI-AGENTS.md) · [हिन्दी](../hi/AI-AGENTS.md) · [Bahasa Indonesia](../id/AI-AGENTS.md) · [Italiano](../it/AI-AGENTS.md) · 日本語 · [한국어](../ko/AI-AGENTS.md) · [Nederlands](../nl/AI-AGENTS.md) · [Polski](../pl/AI-AGENTS.md) · [Português](../pt/AI-AGENTS.md) · [Русский](../ru/AI-AGENTS.md) · [Svenska](../sv/AI-AGENTS.md) · [ไทย](../th/AI-AGENTS.md) · [Türkçe](../tr/AI-AGENTS.md) · [Українська](../uk/AI-AGENTS.md) · [Tiếng Việt](../vi/AI-AGENTS.md) · [中文](../zh/AI-AGENTS.md)

---

# AI エージェントから VDBackup を操作する

VDBackup は、AI アシスタントやエージェントが、人が WebUI を通じて行うのと同じように、モジュールの
**すべて** のコンテンツと操作を headless で管理できるように作られています。WebUI は小さな JSON API
のクライアントの 1 つにすぎず、あなたのエージェントはもう 1 つのクライアントです。API を使ってください。
WebUI をスクレイピングしないでください。

## 契約 (contract)

すべては 1 つのエントリポイントを通り、デバイス上で root として実行されます:

```
sh /data/adb/modules/vdbackup/scripts/helper.sh <verb> <base64(JSON-args)>
```

- 引数は 1 つの JSON オブジェクトで、**base64 エンコード** され、1 つの argv トークンとして渡されます。
- コマンドは stdout に **1 つの JSON オブジェクト** を出力します: `{"ok":true,...}` または
  `{"ok":false,"code":"ERR_...","message":"..."}`。それを parse してください。決してテキストを
  スクレイピングしないでください。
- 長時間の操作（`backup`、`restore`、`import`、および下の表で `{ok,opid}` を返すとされているその他すべての
  verb）はただちに `{"ok":true,"opid":"..."}` を返し、**detached (切り離し)** で実行されます（呼び出し元/WebUI
  が消えても生き残ります）。その進捗を poll してください。呼び出しが返った時点では完了していません。
- `progress` と `cancel` は JSON オブジェクトではなく、**生の opid 文字列の base64** を受け取ります。
- 完了した restore は、`ok:true` とともに致命的でない `warn` を伴うことがあります: `WARN_KEYSTORE_SECRETS`
  (アプリの KeyStore 鍵またはアカウントの一部を戻せなかったため、ユーザーは再度サインインが
  必要かもしれません) または `WARN_KEYSTORE_BACKEND_CHANGED` (KeyStore/KeyMint バックエンドがバックアップ
  以降に変わったため、それらのシークレットは確実に失われます)。それを提示し、失敗として扱わないでください。
  `WARN_ACCESS_NOT_RESTORED` は、アプリは戻ったものの、通知へのアクセスまたはユーザー補助を Android が戻さなかったことを示します。ユーザーがもう一度有効にする必要があります。
- すべての操作は必ず結果を伴って終わります。キャンセルされた操作は `done:true`、`ok:false`、`ERR_CANCELLED`
  で終わり、ワーカーが死んだ操作（たとえばシステムに強制終了された場合）は `ERR_WORKER_DIED` で終わります。

シェル用の小さなヘルパー:

```sh
b64() { printf '%s' "$1" | base64 -w0; }
H=/data/adb/modules/vdbackup/scripts/helper.sh
sh "$H" backup "$(b64 '{"package":"com.example.app","mode":"full"}')"
```

ワークステーションから操作するには、そのコマンドを普段使っている root チャネル経由でデバイスに
対して実行してください (root としての adb shell、または SSH-to-root の構成)。モジュールには
バイナリが同梱されているため、いったんインストールすればローカルのバックアップ/復元に
**インターネットは不要** です。ネットワークと通信するのはクラウドの保存先 (`rclone`/`restic`/ssh)
だけです。

## コマンド

| Verb | Args (JSON) | Returns |
|------|-------------|---------|
| `ping` | `{}` | `{ok,version,abi,crypto_ok}`（`crypto_ok` = パスフレーズ暗号化に必要なツールが揃っている） |
| `overview` | `{user?}` | `{ok:true,apps,instances,path_backups,jobs,backups_size,free,total}` 件数 (サイズはバイト単位): バックアップを持つアプリ、バックアップインスタンスの総数、スタンドアロンのパスバックアップ、スケジュール済みジョブ、バックアップの総サイズ、およびバックアップファイルシステムの空き/合計。非 detached で、即座に返り、WebUI のホーム概要が使用する。 |
| `config-get` | `{}` | 生の config オブジェクト。`ok` のラッパーは付きません（まだ何も保存されていなければ `{}`） |
| `config-set` | config オブジェクト、または変更するキーだけ | `{ok,saved}` 保存済みの config に統合するため、省いたキーはそのまま残ります。リストと、アプリごとのマップ `app_items`、`app_tags`、`app_note` は丸ごと置き換えられるので、完全な形で送ってください。省いたエントリは削除されます |
| `keygen` | `{}` | `{ok,created,public}` または `{ok,exists,public}` デバイスの `age` 鍵ペアを作成します。この鍵ペアが封印するのは、暗号化されたバックアップの端末上の一覧情報だけです。バックアップ自体はパスフレーズで暗号化され、鍵ペアは最初に必要になったときに自動で作成されます |
| `list-apps` | `{user?}` | `{ok,source,apps:[{package,label,system,versionCode}]}`。フレームワークヘルパーが使えないとき（`source:"shell"`）、各エントリは `{package,base}` だけになります |
| `installed-packages` | `{}` | `{ok,packages}` いずれかの Android ユーザーにインストールされているパッケージ名を、1 回の高速な呼び出しで返します。読み取れない一覧が 1 つでもあると、呼び出し全体が失敗します |
| `icon` | `{package,user?,vc?}` | `{ok,package,icon}` （base64 PNG、package+`vc` 単位でキャッシュ） |
| `backup` | 下記参照 | `{ok,opid}` (detached) |
| `restore` | 下記参照 | `{ok,opid}` (detached) |
| `import` | `{from,ref,password,salt,user}` | `{ok,opid}` (detached) |
| `import-scan` | `{from,path}` | `{ok,from,backups:[...]}` |
| `progress` | base64(opid) | ライブの `progress-<opid>.json` |
| `cancel` | base64(opid) | `{ok,cancelled}` |
| `list-ops` | `{}` | `{ok,ops:[...]}` (再接続後に再アタッチ) |
| `icons` | `{user?,items:[{package,vc}]}` | `{ok,icons:{<package>:<b64>}}` `icon` のバッチ版。アイコンのないパッケージは除外されます |
| `list-backups` | `{package?,user?}` | `{ok,backups:[{ref,package,label,versionName,versionCode,created_at,mode,note,tags,pinned,encrypted,locked,items}]}`（`encrypted` = メタデータが封印されている、`locked` = 暗号化されていて、このデバイスでは一覧用スタブすら読めない。たとえば別のデバイスのバックアップで、それでもパスフレーズがあれば復元できます）。Mirror のエントリには `dest` も付きます。`keystore_secrets` と `keystore_backend` は、アプリが KeyStore のシークレットを保持しているか、どのバックエンド上にあるかを示します |
| `backup-index` | `{user?}` | `{ok,index:{<package>:<versionCode>}}` パッケージごとの最新 versionCode の高速なマップ。アプリタブのバッジとフィルター用で、完全な `list-backups` のコストがかかりません。mirror（ディレクトリ名に versionCode がない）は `0` にマップされ、UI はこれをバックアップ済みとして扱い、古いバージョンとは決して見なしません |
| `note-set` | `{ref,note?,tags?}` | `{ok}` バックアップのカスタム名（`note`）と自由な `tags` を設定またはクリアします。バックアップと一緒に移動するサイドカーに保存され、`list-backups` から検索できます。`ref` は内部ストア、または設定済みのローカルの保存先にあるものでなければなりません |
| `pin-set` | `{ref,pinned}` | `{ok,pinned}` バックアップをピン留めまたは解除し、リテンション（`prune`）が決して削除しないようにします。バックアップディレクトリ内の `.pinned` マーカーで、エクスポート/インポート時に一緒に移動します。`ref` の規則は `note-set` と同じです |
| `list-users` | `{}` | `{ok,users:[{id,name}]}` デバイスの Android ユーザー（マルチユーザー）。 |
| `list-dirs` | `{path, files?}` | `{ok,path,parent,dirs:[...],files?:[...]}` パスのサブディレクトリ（ファイル/フォルダ選択）。`files:true` を渡すと、ファイルを選択する入力向けにファイルも一覧します。 |
| `make-dir` | `{path, name}` | `{ok,path}` ストレージ内のパスにサブフォルダを作成します（選択ツールの「新しいフォルダ」操作）。ストレージに限定され、スラッシュを含む名前は拒否します。 |
| `path-list` | `{user?}` | `{ok,backups:[{ref,source,created_at,encryption,compression,encrypted,locked}]}` 単体のフォルダ/ファイルのバックアップ。 |
| `provenance` | `{}` | 同梱バイナリの監査マニフェスト（`PROVENANCE.json`）。 |
| `backup-info` | `{ref,password?}` | `{ok,...}` 1 つのバックアップの全詳細（バージョン、インストール元、状態、日付、モード、サイズ、項目、権限数、デバイス、`keystore_secrets`、`keystore_backend`）。暗号化されたバックアップでは `encrypted:true`、`unlocked:false` とスタブレベルのフィールドだけを返します。パスフレーズを `password` として渡すと、復元せずに封印された詳細を読めます（`unlocked:true`、間違っていれば `ERR_CRYPTO_PASS`）。`keystore_secrets` = アプリが、どのバックアップも持ち運べない Android KeyStore 鍵の背後にシークレットを保持している、`keystore_backend` = バックアップ時点での KeyStore/KeyMint バックエンドの署名 |
| `keystore-info` | `{}` | `{ok,backend}` 現在アクティブな KeyStore/KeyMint バックエンドの署名 (例: `teesim:77+trickystore`、または `stock`)。バックエンドを切り替えると、古いバックエンドの下で作られたすべての鍵が無効になるため、KeyStore ベースのシークレット (ログイン) を持つアプリはログアウトされます。これを使って、それらのシークレットが何に依存しているかをユーザーに示してください。 |
| `backup-icon` | `{ref}` | `{ok,icon}` manifest からの base64 PNG (アプリがアンインストールされていても動作) |
| `backup-icons` | `{refs:[...]}` | `{ok,icons:{<ref>:<b64 or "">}}` バッチ版 `backup-icon`、`""` = アイコンなし、不明な ref は除外されます |
| `delete-backup` | `{ref,force?}` | `{ok,deleted}` (ref はバックアップディレクトリ配下でなければならない)。差分バックアップの基になっている場合は `ERR_BASE_IN_USE` で拒否します。`force:true` を付けると削除します。 |
| `prune` | `{package,user?,keep}` | `{ok,pruned:[...]}` パッケージの最新 N 個を保持します。対象は内部ストアだけです。別のローカルの保存先やリモートにあるバックアップは決して整理されません。ピン留めされたバックアップと、Differential がまだ必要とする Full は常に保持されます |
| `integrity-sweep` | `{user?}` | `{ok,opid}` (detached) 内部ストアとローカルの保存先に保存されているアプリの Full と Differential バックアップすべて、および特別、フォルダ、/data/adb、KeyStore 保管庫のバックアップを再チェックします。平文のバックアップは、アーカイブを書き込み時に記録したチェックサムと照合して再ハッシュし、チェックサムの記録がない APK は損傷の有無をテストします。暗号化されたもの（パスフレーズなし）は、空のファイルがないか、さらにこのデバイスで作成されたものならデータアーカイブの欠落がないかを確認します。Mirror は対象外です。読み取り専用で、常に正常に終了します。集計は `sweep_result.json` に書き出され、`sweep-result` で読めます |
| `sweep-result` | `{}` | `{ok,result}` 直近の整合性スイープの集計（`{checked,ok,failed:[{package,backup,problem}]}`）。一度も実行されていなければ `result:null` |
| `log-read` | `{limit?}` | `{ok,entries:[...]}` 監査ログ、新しい順 |
| `log-export` | `{user?}` | `{ok:true,path}`（バックアップディレクトリ下に書き出した `.txt` の絶対パス）または `{ok:false,code:"ERR_LOG_EXPORT"}`。ビルド/デバイスのヘッダー、直近 200 件のアクティビティ、最新の操作ログと進捗スナップショットを、バグレポート用にユーザーが見える 1 つのテキストファイルへ書き出します。アプリ名、保存先、パスは伏せられます。非 detached で、即座に返ります。 |
| `log-clear` | `{}` | `{ok,cleared}` アクティビティログ（`audit.jsonl`）を消去します。クリアとその時刻を記録する 1 つのスタンプを残すため、クリア自体も監査可能です |
| `special-categories` | `{user?}` | `{ok,categories:[{id,available}]}`（messages/rcs/contacts/wifi/bluetooth/calendar/wallpaper/dns/system_settings、最後のものには `opt_in` も付きます） |
| `special-backup` | `{categories,compression?,encrypt_data?,password?,portable?,system_settings?,dest?,user?}` | `{ok,opid}` システム全体のバックアップ (detached)。`dest` には SD カードなどのローカルの保存先を指定できます。クラウドの保存先は `ERR_DEST_INCOMPAT` で、マウントされていないリムーバブルボリュームは `ERR_DEST_AUTH` で拒否されます。`system_settings` カテゴリには `system_settings:true` も必要です（下記参照） |
| `special-restore` | `{ref,confirm:true,categories?,password?,system_settings?,user?}` | `{ok,opid}`（リブート必須、`confirm` がゲートする）。バックアップの対象だったユーザーに復元します。`user` が使われるのは、バックアップにユーザーの記録がない場合だけです |
| `special-list` | `{user?,dest?}` | `{ok,backups:[{ref,created_at,categories,encrypted,locked}]}` 内部ストア、または `dest` で指定したローカルの保存先 |
| `special-import` | `{ref,categories?,password?,user?}` | `{ok,opid}` (detached) 特別バックアップ（内部ストアまたはローカルの保存先にあるもの）の `sms`/`calls`/`calendar` サイドカーを、`content insert` 経由でライブのプロバイダーにクロスデバイスで MERGE します。追加方式のため行が重複する可能性があります。テキストに改行を含む行と、プロバイダーが拒否した行は、スキップしてカウントされます。`contacts` が取り込むのは通話履歴だけです。連絡先のエントリと `rcs` は非対応で、その旨が報告されます。カテゴリごとの集計は `import_result.json` に書き出され、`import-result` で読めます |
| `import-result` | `{}` | `{ok,result}` 直近のクロスデバイス special-import の集計（`{imported:[{category,status,count,skipped}]}`、`status` は `imported`、`locked`、`unsupported`、`no_calendar` のいずれか）。一度も実行されていなければ `result:null` |
| `path-backup` | `{path,compression?,encrypt_data?,password?,dest?,user?}` | `{ok,opid}` 任意の絶対パスを `tar.zst`+`manifest.json` として `.paths/` 配下にバックアップします (detached)。`encrypt_data` が true のとき、または `password` を送ったときに暗号化されます |
| `path-restore` | `{ref,confirm:true,password?}` | `{ok,opid}` パスバックアップを元の場所に復元する (`confirm` がゲートする、detached) |
| `adb-list` | `{path?}` | `{ok,path,entries:[{name,type,size,has_children}]}` /data/adb ツリーの 1 つの遅延レベル (デフォルト `/data/adb`)、picker 用。 |
| `adb-du` | `{path}` | `{ok,path,size}` /data/adb の 1 つのサブツリーの再帰的なバイトサイズ、オンデマンド。 |
| `adb-backup` | `{paths?,exclude?,compression?,encrypt_data?,password?,dest?}` | `{ok,opid}` /data/adb の全体（`paths` を省略）または選択したサブパスを、ファイルごとの SELinux/所有者の忠実性を保って `.adb/` 配下にバックアップします (detached) |
| `adb-restore` | `{ref,paths?,confirm:true,password?}` | `{ok,opid}` /data/adb のバックアップ（全体または選択したサブパス）を、各ファイルのコンテキストを保ちながら稼働中のツリーの上に復元します（一括 chcon は決してしません）。`confirm` がゲートします (detached) |
| `adb-backups` | `{}` | `{ok,backups:[{ref,created_at,mode,paths,encryption,encrypted,locked}]}` /data/adb ファイルシステムのバックアップ。 |
| `adb-index` | `{ref,password?}` | `{ok,lines:[...]}` 保存されているバックアップの詳細なファイル一覧。復元ツリーの picker 用です。暗号化されたバックアップではこの一覧も封印されるため、`password` が必要です。 |
| `keystore-backup` | `{password}` | `{ok,opid}` デバイスの KeyStore (`/data/misc/keystore`) とアクティブな KeyMint バックエンドの暗号情報を一つのまとまりとしてスナップショットし、`.keystore/` の下に置きます (detached)。生の鍵マテリアルなので、常にパスフレーズで暗号化されます。KeyStore に紐づくアプリのログインがワイプを越えて生き残れるようにするための、デバイス復旧用のマテリアルです。 |
| `keystore-restore` | `{ref,confirm:true,password}` | `{ok,opid}` 保管庫を復元します。バックエンドが変わっていると鍵を復号できないため `ERR_KS_BACKEND_MISMATCH` で拒否します。ロールバック用に現在の keystore をスナップショットし、入れ替えは次回のリブートで適用します（post-fs-data、keystore2 が db を開く前）。`WARN_KS_REBOOT` で終了します。画面ロックまたはインストールが異なる場合は、インストール済みのアプリの鍵だけを稼働中に戻して `WARN_KS_APPS` で終了します。保管庫からアプリを判別できないときは `ERR_KS_OTHER_LOCK` になります。`confirm` がゲートします (detached)。 |
| `keystore-backups` | `{}` | `{ok,backend,backups:[{ref,created_at,keystore_backend,sha256}]}` ローカルの保管庫バックアップ + 今動いているバックエンド。 |
| `keystore-safeguard` | `{}` | `{ok,saved\|skipped}` keystore（とバックエンドの暗号情報）の既知の正常スナップショットを、先回りして作成します。ローカル、root 専用、keep-last-N で、sha で重複排除されます。`service.sh` が起動時に実行します。config の `keystore_safeguard=false` でオプトアウトでき、保持数は `keystore_safeguard_keep`（デフォルト 3）で決まります。 |
| `keystore-safeguards` | `{}` | `{ok,backend,safeguards:[{ref,ts,backend,size}]}` 先回りのセーフガード (新しい順)。 |
| `keystore-safeguard-restore` | `{ref,confirm:true}` | `{ok,opid}` セーフガードを復元する (`keystore-restore` と同じバックエンドのゲート + ロールバック + reboot 時適用)。`WARN_KS_REBOOT` で終了 (detached)。 |
| `keystore-app-check` | `{package,user?}` | `{ok,keystore}` 読み取り専用の事前チェック: インストール済みのアプリが KeyStore ベースのシークレットを保持しているか (その uid 用の `shared_prefs` マーカーまたは `keystore2` キー) を調べ、バックアップダイアログがバックアップ後の詳細だけでなく、バックアップ前に警告できるようにします。 |
| `sysmount-status` | `{}` | `{ok,nomount,nm,ksu,live_capable,metamodule}`（`metamodule` = アクティブなマウント用メタモジュール。見つからなければ空） |
| `sysmount-add` / `sysmount-del` / `sysmount-list` | `{package,priv?,force?}` | インストール済みアプリをシステムアプリとしてマウントします（systemless サブモジュール、NoMount があればライブ、なければ次回ブート）。`priv:true` は `/system/priv-app` から提供し、privapp-permissions の許可リストを自動的に書き込みます。`sysmount-add` は `{ok,package,location,live,reboot_needed,install_source,install_source_opid,privapp_perms,hide_hint}` を返し、アプリに記録されたインストール元もクリアします。別のマウント変更が実行中のときは `ERR_SYSMOUNT_BUSY` を、パッケージが共有コンテナーにすでにマウントされているときは `ERR_ALREADY_MOUNTED`（`by` と `sub` 付き）を返します。置き換えるには `force:true` を渡してください。`sysmount-del` はマウントを 1 つ取り除き、それが最後の 1 つだった場合は空になったマウントコンテナーを自己破壊させます（`container_removed:true`） (`sysmount-list`: `{ok,mounts:[{package,sub}]}`) |
| `sysmount-verify` | `{package?}` | `{ok,verifies:[{package,sub,ctx_ok,mounted_system,reboot_pending,healthy}]}` 各マウントの健全性（すべて、または1つ）: `ctx_ok` は PMS が必要とする SELinux の `system_file` ラベル、`mounted_system` は PMS が既に `/system` から提供しているか、`reboot_pending` はリブート待ちかどうか。インストール元（手がかり）は `install-source-status` が確認する |
| `sysmount-gc` | `{}` | `{ok,container_removed}` 自己修復: マウントが残っていなければマウントコンテナを削除する（例: ユーザーが手動でマウント済みアプリを削除した場合）。ブート時に実行され、UI からも呼び出せる |
| `hma-status` | `{packages:[...]}` | `{ok,hma_installed,config,results:[{package,hidden}]}` 読み取り専用: 指定したパッケージは HMA-OSS で隠すよう設定されているか? パッケージは、ライブ設定のブラックリストテンプレートの `appList`、またはターゲットごとの `extraAppList` のいずれかに含まれていれば `hidden` になります。HMA-OSS を変更することは決してなく（隠す作業はユーザーの役目のまま）、操作するためではなく、確認して促すために使います |
| `sysmount-migrate` | `{}` | `{ok,migrated}` 一度きり、冪等: 従来のツールごとのモジュールから共有フリートモジュール `vdsysmount` へマウントを移動します（両方の VD モジュールがここにマウントします）。NoMount の遷移はライブで行われ、オーバーレイのメタモジュールは次回のリブートで切り替わります（古いモジュールは削除対象としてタグ付けされます）。ブート時に実行されます |
| `sysmount-apk` | `{apk,splits?,priv?,package?,force?}` | サイドロードした APK ファイルを、先にインストールせずに直接システムアプリとしてマウントします（pm-install なし、/data エントリなし）。`splits` は base と並べてマウントする split-APK パスの配列です。`force:true` は既存のマウントを置き換え、指定しなければ `by` と `sub` を付けて `ERR_ALREADY_MOUNTED` を返します。新しいマウントはインストール元を記録しないため、プリインストール済みのように見えます。`priv:true` は `/system/priv-app` から提供しますが、privapp-permissions の許可リストは自動生成しません（パッケージが先にインストールされていないため）。マウントフォルダは `package` が指定されていればそれで、なければ APK の basename で命名されます。`{ok,folder,location,live,reboot_needed,privapp_autogen,hide_hint}` を返します。`hide_hint` は、新しいシステムアプリを HMA-OSS で、そのマウントパスを SUSFS で隠すことを提案するよう UI に求めます |
| `install-source-status` | `{package}` | `{ok,installer,initiating,originating,package_source,system,system_mounted,is_tell}` アプリのライブなインストール元と、それが手がかり (tell) かどうか（ストアの installer をまだ保持しているシステムアプリ）。読み取り専用で、すべてのユーザーで同じです |
| `install-source` | `{package,mode:"clear"\|"store",installer?}` | `{ok,opid}` インストール済みアプリの記録されたインストール元を設定またはクリアする (detached)。`clear` はシステムアプリのように見せ、`store` は installer と呼び出し元パッケージを Play ストアに設定します。先にパッケージデータベースがバックアップされ、リブート後に適用されます |
| `verifier-health` | `{}` | `{ok,package_verifier_enable,user_consent,adb_installs,is_tell}` インストール時のベリファイア設定の読み取り専用レポート。`is_tell` は、旧来の `package_verifier_enable` ノブが存在し、かつ `1` でないとき true になります（古いビルドが残しうる忠実性の手がかり）。stock で存在しない状態に戻せます |
| `verifier-clean` | `{}` | `{ok,cleaned}` ユーザー操作のみ（自動では決して行いません）。残存する旧来の `package_verifier_enable` 設定を削除して stock の非存在状態に戻します。最新のノブはそのまま残します |
| `companion-status` / `companion-install` | `{}` | Google Drive コンパニオンの状態 `{ok,installed,bundled,versionCode}` / オンデマンドのインストール `{ok,installed,hma}` |
| `telegram-check` | `{}` | `{ok,is_auth}` Telegram セッションの状態。ログイン後はアカウントとチャンネルも返します。`is_auth:true` はログイン済みを意味しますが、`ok:true` だけではログイン済みとは限りません |
| `telegram-send-code` / `telegram-sign-in` | `{phone}` / `{phone,code,password?}` | Telegram ログイン。アカウントに 2FA があり `password` がない場合、`sign-in` は `2FA_REQUIRED` を返す |
| `telegram-logout` | `{}` | `{ok,loggedout}`、Telegram セッションを破棄します |
| `telegram-list` | `{}` | `{ok,backups:[{message_id,name,size,date}]}`、Telegram チャンネルに保存されているバックアップ（名前は `<pkg>__<ts>_<vc>.vdb.tar`） |
| `telegram-pull` | `{message_id,name,user?}` | `{ok,opid}` Telegram のバックアップをローカルストレージにダウンロード（detached）。その後は通常の `restore` フローで復元 |
| `telegram-delete` | `{message_id}` | `{ok,deleted:[...]}` `message_id` で Telegram チャンネルからバックアップを削除（一括: カンマ区切り） |
| `rclone-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,rref,package,tsvc,kind?,name?}]}`、rclone の保存先にリモートのみで保存された Full バックアップ（`dest` は保存先 id、`rref` は `<pkg>/<ts_vc>`）。そこにある Mirror には `mode:"mirror"` とその `user` が付き、`rref` はパッケージ名になります。まだバックアップのない保存先は空のリストを返し、失敗した保存先は `ERR_DEST_UNREACH`、`ERR_DEST_TIMEOUT`、`ERR_DEST_AUTH`（ログイン拒否）、`ERR_DEST_DENIED`、`ERR_DEST_PATH` のいずれかを返します。`timeout` は秒単位です（デフォルト 30） |
| `rclone-pull` | `{dest,rref,user?}` | `{ok,opid}` remote のみで保存された rclone バックアップをローカルストレージにダウンロード（detached）。その後は通常の `restore` フローで復元 |
| `rclone-delete` | `{dest,rref}` | `{ok,deleted}` rclone remote からバックアップを1つ削除。`rref` は厳密に `<pkg>/<ts_vc>` でなければならない。Mirror を削除するには `{dest,rref:"<pkg>",mode:"mirror",user?}` を送る |
| `snapshot-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,snapshot,sid,package,tsvc,host,user,size}]}` このツールが restic 保存先に作成した restic スナップショット（`dest` は保存先 id、`snapshot` は restic の短い id、`package` はスナップショットのパッケージ別タグから）。WebUI はこれらを rclone と Drive の一覧とマージします |
| `gdrive-list` | `{dest}` | `{ok,dest,backups:[{dest,rref,package,tsvc,folder}]}` Google Drive 保存先に（コンパニオンアプリ経由で）保存された Full バックアップ。`rref` は `<pkg>/<ts_vc>`、`folder` は `gdrive-pull`/`gdrive-delete` が取る Drive のフォルダ id。または `{ok:false,code:"ERR_DRIVE"}` |
| `gdrive-pull` | `{dest,rref,folder,user?}` | `{ok,opid}` (detached) Drive に remote のみで保存されたバックアップをローカルストレージにダウンロードします（`rref` は `<pkg>/<ts_vc>`、`folder` は `gdrive-list` が返す Drive のフォルダ id）。その後は通常の `restore` フローで復元します |
| `gdrive-delete` | `{dest,folder}` | `{ok,deleted}` Google Drive 保存先からバックアップを 1 つ、その Drive の `folder` id で削除します |
| `dests-list` / `dest-add` / `dest-test` / `dest-del` | `{}` / `{id,type,...}` / `{id,timeout?}` / `{id,force?}` | 保存先の管理。`type` は `local`（`path`）、`rclone`（`remote`、`path?`）、`restic`（`repo`、`password`）、`gdrive`（`path?`）、`telegram`（`path?` = チャンネル名または id）のいずれかです。`dests-list` は `{ok,dests:[...]}` を、`dest-add` は `{ok,saved,removable}`（`removable:true` = 暗号化されていない SD カードまたは USB ドライブ）を、`dest-test` は `{ok,reachable}` を返します。`dest-del` は、アプリのバックアップがまだ残っているローカルの保存先を `ERR_DEST_HAS_BACKUPS` で拒否します（`force:true` を付けた場合を除く） |
| `remote-add` / `remote-list` / `remote-del` | `{name,backend,params:{...}}` | rclone remote の管理 (`type:"rclone"` の保存先が指す `rclone.conf` エントリを作成する)。`backend` は任意の rclone backend でよく、ホワイトリストはない (`{ok,name,backend}` / `{ok,remotes:[{name,type}]}` / `{ok,deleted}`) |
| `remote-authorize` | `{backend,client_id?,client_secret?}` | `{ok:true,url}` (エンジンは Android の VIEW intent 経由で、その同意 URL を電話のブラウザですでに開いている) または `{ok:false,code:"ERR_AUTHORIZE"}`。端末上の OAuth のため、ローカルのコールバックサーバー (`127.0.0.1:53682`) で `rclone authorize <backend>` を実行する。 |
| `remote-authorize-poll` | `{}` | 待機中は `{ok:true,done:false,url}`、ユーザーが同意したら `{ok:true,done:true,token}` (`remote-add` に渡す `token`)、または `{ok:false,code:"ERR_AUTHORIZE"}`。 |
| `remote-authorize-cancel` | `{}` | `{ok:true,cancelled:true}`、保留中の認可を停止する。 |
| `cloud-status` | `{}` | `{ok,rclone,restic,fetchable,size}` (`rclone`/`restic` バイナリが存在するか、この `lite` エディションがそれらを取得できるか、ダウンロードサイズ(バイト)) |
| `cloud-fetch` | `{}` | `{ok,opid}` (detached) `lite` エディションで `rclone`/`restic` アドオンをダウンロード+検証+インストールする |
| `schedule-set` / `schedule-list` / `schedule-delete` | 下記参照 | スケジュールされたジョブ (バックアップまたは復元。単一のアプリ、集合、またはすべてのアプリを対象) (`{ok,job}` / `{ok,jobs:[...]}` / `{ok,deleted}`) |
| `scheduler-tick` | `{}` | `{ok,now,checked,ran,auto}` 期限が来たジョブを実行 + リテンションを適用 + 自動バックアップのオブザーバー（ブート時の heartbeat がこれを呼びます）。最初のロック解除の前は `{ok,skipped:"ce_locked"}` を返します |
| `update-check` | `{timeout?}` | `{ok,current_version,current_code,latest_version,latest_code,update_available,zipUrl,changelog,notes}`（detached ではなく、すぐに返ります。失敗時は `ERR_UPDATE_CHECK`、下記参照） |
| `backup-batch` | `{packages:[...], ...backup args}` | `{ok,opid}` (detached) 多数のアプリを 1 つの切り離されたオペレーションでバックアップします。進捗に `n`/`of` を含みます。アプリ単位の失敗でバッチは止まりません。 |
| `restore-batch` | `{refs:[...],batch_password?,ssaid_pkgs?, ...restore args}` | `{ok,opid}` (detached) 多数のバックアップを 1 つの切り離されたオペレーションで復元します。進捗に `n`/`of` を含みます。アプリ単位の失敗でバッチは止まりません。`batch_password` は、保存済みのパスフレーズでは開けないアプリに試されます。`ssaid_pkgs` には SSAID を復元するアプリだけを列挙します。 |
| `list-volumes` | `{}` | `{ok,volumes:[{path,removable,id?}]}` フォルダ選択用のストレージボリューム（内部＋リムーバブル SD カード/USB）。 |
| `config-export` | `{password,dest?}` | `{ok,opid}` (detached) 設定、ジョブ、保存先、認証情報、鍵を、パスフレーズで暗号化した 1 つのファイルとしてエクスポートします。書き出し先はバックアップディレクトリの `.export/`、または `dest` で指定したローカルの保存先です（クラウドの保存先は拒否されます）。Telegram のログインは含まれません。 |
| `config-import` | `{ref,password}` | `{ok,opid}` (detached) エクスポートした設定ファイルをこのデバイスに統合します。同じ名前のエントリはインポートしたもので置き換えられ、それ以外はすべて保持されます。このデバイス自身の暗号化キーは残り、インポートしたキーがそこに追加されます。 |
| `config-exports` | `{dest?}` | `{ok,exports:[{ref,name,size}]}` インポート可能な暗号化設定ファイルを一覧します。 |
| `wipe-credentials` | `{}` | `{ok,wiped}` 保存されているログイン情報をすべて削除します: 保存先のパスワード、デフォルトのパスフレーズ、rclone の remote、Telegram セッション、デバイスの暗号化キー。保存先、ジョブ、バックアップは残ります。 |
| `reset-data` | `{config?,backups?}` | `{ok,reset}` 最初からやり直します。元に戻すことはできません（WebUI は明示的な確認を求めます）。削除するのは、モジュール自身の状態、認証情報、ローカルのバックアップフォルダだけです。クラウドのリモートに保存されているものには決して触れません。`backups:true` はローカルのバックアップフォルダを削除します。`config:true` は、このモジュールの設定、保存先、ジョブ、鍵、認証情報を、このデバイスに保存された rclone remote のログイン情報と Telegram セッションも含めて削除します。`reset` は何がクリアされたかを示します |
| `pass-set-global` | `{password}` | `{ok,set}` グローバルのデフォルトのバックアップ用パスフレーズを保存します（`password` が空ならクリア）。root 専用かつ書き込み専用で、値が返されることはありません。`set` は現在保存されているかどうかを示します |
| `pass-set-app` | `{package,password}` | `{ok,set}` アプリごとのデフォルトパスフレーズを保存またはクリアします（`password` が空ならクリア）。明示的なパスフレーズが与えられないとき、そのパッケージに使われます |
| `pass-status` | `{package?}` | `{ok,global,app}` グローバルのデフォルトパスフレーズが保存されているか、そして `package` が与えられたときはそのアプリ独自のものがあるかどうか。真偽値のみで、パスフレーズそのものは決して返しません |
| `log-prune` | `{}` | `{ok,pruned}` 完了して久しいオペレーションログを整理し、監査証跡を上限で切り、古いアイコンを削除します（起動サービスが呼び出します）。 |
| `sanitize` | `{}` | `{ok,sanitized}` すべての Android ユーザーでバックアップフォルダの可視性 (0755) を再設定し、生の root コピーや v1.03.2 より前のバックアップが所有者のみに制限したフォルダをファイルマネージャーで開けるようにします。また、フォルダがギャラリーに表示されないようにします。 |
| `boot-sweep` | `{}` | `{ok,reaped}` 中断された、または強制終了されたバックアップの残骸を回収します（起動サービスが呼び出します）。失敗またはキャンセルされたバックアップは、そのワーカー自身によってすでにクリーンアップされています。 |
| `sysrestore-sweep` / `keystore-vault-apply` | なし | ブートフックであり、エージェントが呼び出すためのものではありません。前者は保留中の restore-as-system のデータを適用し、後者は `keystore-restore` が仕込んだ KeyStore 保管庫に入れ替えます |

> システムアプリのマウントは共有フリートモジュール `/data/adb/modules/vdsysmount` に存在します（最初にマウントする VD モジュールによってバイト単位で同一にシードされる中立なペイロードモジュール）。各マウントの出所は `vdsysmount/.vdmeta/<sub>/<pkg>`（オーバーレイされた `system/` ツリーの外）に保持され、どちらのツールからでも、マウントが 1 つも残らなくなるとモジュールは自己破壊します。

### `progress` のフィールド

`progress` をポーリングすると、その操作のライブの `progress-<opid>.json` が返されます。次のものが
**基本フィールド** です（`item` は操作が完了すると取り除かれます）:

| フィールド | 型 | 意味 |
|-------|------|---------|
| `opid` | string | 操作 id |
| `percent` | int | 0-100 の進捗 |
| `phase` | string | 現在のフェーズラベル |
| `item` | string | 現在処理中の item タイプ |
| `done` | bool | 終端の書き込み (finish / dry-run / restore-test) で true |

終端の書き込みでは `ok` (bool)、`code`（成功時は `ERR_NONE`）、場合によっては `warn` が加わります。
実行中の操作は、さらに次の **任意 (optional)** のライブフィールドを持つことがあります。不明なときは
存在しないか空で、**終端の書き込みでは省略** されます（完了したバッチは `n` と `of` を保持します）:

| フィールド | 型 | 意味 |
|-------|------|---------|
| `rate` | string | 転送速度、例: `"4.2 MiB/s"` (空 = 不明) |
| `eta` | string | 推定残り時間、例: `"1m12s"` (空 = 不明) |
| `n` | int | 現在の item インデックス (0 = 不明) |
| `of` | int | item の総数 (0 = 不明) |
| `cur` | string | 現在の item 名 (空 = なし) |

rclone の転送は `rate`/`eta` を埋めます (percent は rclone から)。ローカルの Full バックアップは
`n`/`of`/`cur` を埋め、バッチは独自の見積もりで `eta` を埋めます。フェーズラベルには、チェックサム封印の
フェーズ **`verified`** と、クラウド転送では **`transfer`** および **`mirror <item>`** が含まれます。

### `backup` の引数

```json
{
  "package": "com.example.app",
  "user": 0,
  "mode": "full",                 // full | snapshot | mirror | differential
  "compression": "zstd:10",       // none | lz4 | zstd[:N] | gzip
  "items": ["apk","data","data_de","obb","external","media"],
  "encrypt_data": false,
  "encrypt_apk": false,
  "password": "...",              // encrypt_data または encrypt_apk が true のときに必要。
                                  // デフォルトのパスフレーズが保存されていれば不要
  "dest": "local",                // local | <保存先 id>
  "verify": true,                 // 各アーカイブを再ハッシュして manifest と照合 (Full ではデフォルトでオン)
  "dry_run": false,               // true = サイズの見積もりだけを報告し、何も書き込まない
  "ssaid": false,                 // オプトイン、下記参照
  "netpolicy": false,             // オプトイン、アプリごとのネットワークポリシー
  "manual": false                 // true = 対話的な単体バックアップで、この項目をそのまま使う。
                                  // 省略/false では、一括、自動、スケジュール実行のときに config.app_items
                                  // (アプリごとの項目マップ) がこの項目セットを上書きする
}
```

パスフレーズなしで暗号化を要求し、デフォルトのパスフレーズも保存されていない場合は `ERR_CRYPTO_PASS` で
失敗します。平文では何も書き込まれません。暗号化できないモードでは、`ERR_MIRROR_ENC` または
`ERR_DIFF_ENC` でジョブが拒否されます。

`restore`/`import` は `{ref}` (バックアップディレクトリ / scan ref) を受け取ります。`restore` は
さらに次を受け付けます: `"items"` (復元するバックアップの項目タイプの一部。省略するとすべて、空のリストは
`ERR_RESTORE` で拒否)、`"test": true` (一時ディレクトリに展開して検証し、稼働中のアプリには触れません)、
暗号化されたバックアップ用の `"password"`、`"ssaid"` と `"netpolicy"` (どちらも opt-in)、そしてインストール元の
オプション `"spoof_installer"` (デフォルトは config から。インストール時に installer を Play ストア
に設定します) と `"deep_spoof": true` (高度なオプトイン。パッケージデータベースを編集して呼び出し元
パッケージとパッケージソースも偽装し、リブート後に適用されます)、`"as_system": true` (バックアップした APK
をインストールする代わりにシステムアプリとしてマウントします。アプリは次回のリブートでシステムアプリになり、
そのときブートフックがバックアップしたデータを data-only の復元として適用します。暗号化されたデータは延期
されず、リブート後に手動で復元します)、そして `"data_only": true` (既に存在するアプリにデータのみを復元します。
そのブートフックが使用します)。`sysrestore-sweep` はそのブートフック自体です (ブート時に service.sh から実行
され、アプリが uid を得たら保留中の restore-as-system を順に適用します)。`import` は
`"from": "neo" | "databackup"` を受け取り、暗号化された Neo バックアップの場合は `"password"` も
受け取ります。

スナップショットとミラーは、`ref` なしで保存先とパッケージを指定して復元します。
`{"mode":"snapshot","dest":"<id>","package":"com.example.app","snapshot":"<id>"}`（そのパッケージの最新の
ものでよければ `snapshot` を省略）または
`{"mode":"mirror","dest":"<id>","package":"com.example.app"}` を送り、所有者以外が対象のときは `"user"` も
加えます。ミラーでは `"items"` も有効です。共有の保存先では、Android ユーザーごとに別々の Mirror を持ちます。
`"test": true` は `ref` のあるバックアップ用で、スナップショットやミラーでは `ERR_INVALID_ARGS` で拒否されます。
復元は最初の変更を加える前にすべてを確認します。空き容量が足りなければ `ERR_RESTORE_SPACE`、要求した
`items` がバックアップに 1 つもなければ `ERR_NO_ITEMS` で失敗し、どちらの場合もアプリには触れません。

### `schedule-set` の引数

スケジュールされたジョブは **1 つ** の対象と **action** を選びます:

```json
{
  "id": "nightly-games",
  "action": "backup",             // "backup" (デフォルト) | "restore"
  "package": "com.example.app",   // 単一のアプリ   (または)
  "packages": ["com.a","com.b"],  // アプリの集合   (または)
  "all": true,                    // ユーザーがインストールしたすべてのアプリ、除外アプリのリストを除く
  "user": 0,                      // バックアップする Android ユーザー 1 人 (デフォルト 0、所有者)
  "users": "all",                 // または複数のユーザー: "all" (実行時に存在する全ユーザー) | [0, 10]
  "cron": "daily",                // hourly | daily | weekly
  "at": "02:30",                  // HH:MM
  "mode": "full",
  "dest": "local",
  "keep": 5,
  "items": ["apk","data"],
  "require_wifi": false,          // ゲート: Wi-Fi のときだけ実行
  "require_charging": false,      // ゲート: 充電中のときだけ実行
  "min_battery": 0,               // ゲート: このバッテリー % 以上のときだけ実行 (0-100)
  "days": [1,2,3,4,5]             // ゲート: これらの曜日だけ実行 (0=日曜)
}
```

対象には `package`、`packages`、`all` のうち **1 つ** だけを指定してください。`backup` ジョブは通常の
`mode`/`dest`/`keep`/`items` を受け付けます（`items` を省略するとすべて）。config のマップ `app_items` に独自の
セットを持つアプリでは、そのセットが代わりに使われます。`keep` が整理するのは内部ストアだけなので、別のローカルの
保存先やリモートにしかないコピーは整理されません。`restore` ジョブ (`action: "restore"`) は、各対象アプリの
**最新** のバックアップ (または明示的な `ref`) を復元し、**実行ごとにアプリの現在のデータを
上書き** します。これは意図的でオプトインなので、ユーザーの直接の要求があるときにだけ設定してください。

「最新」は、内部ストアと設定済みのローカルの保存先の中で、そのジョブの対象ユーザーから作られたバックアップだけを
対象に探します。暗号化が有効なとき、`mirror` ジョブは `encrypt_data: false` と `encrypt_apk: false` を含まない限り
`ERR_MIRROR_ENC` で拒否されます。Mirror は暗号化されないファイルだからです。拒否されることになる保存済みのジョブには、
`schedule-list` が `blocked` を付けます。

ユーザーは `user` (単一の Android ユーザー id、デフォルト 0、所有者) か `users` (id の配列、または実行時に存在する
全ユーザーを対象とする文字列 `"all"`) で指定します。これにより、あとで追加された仕事用プロファイルも引き続き
バックアップされます。ジョブはユーザーごとに 1 回ずつバックアップを実行します。どちらのフィールドも与えなければ所有者
(ユーザー 0) を使います。

### スケジューラのゲーティング

スケジュールされたジョブは **任意のゲート条件 (gate conditions)** を持つことができます。期限が来た
ジョブのゲートが満たされないと、そのジョブは **スキップされ、スケジュールを進めないまま次の tick で
再試行** されます (その `last_run` はスタンプされないので、条件が満たされ次第すぐに発火します):

| フィールド | 型 | ゲート |
|-------|------|------|
| `require_wifi` | bool | Wi-Fi のときだけ実行 |
| `require_charging` | bool | 充電中のときだけ実行 |
| `min_battery` | int (0-100) | このバッテリー残量以上のときだけ実行 |
| `days` | array of int (0-6, 0=日曜) | これらの曜日だけ実行 |

これらに加えて、最小限の **サーマル安全 (thermal safety)** チェックが常に適用されます: デバイスが
危険なほど高温のあいだ、スケジュールされた操作はスキップされます。すべてのゲートによるスキップは、
`wifi` / `charging` / `battery` / `days` / `thermal` のいずれかの `reason` を付けて
`op:"scheduler-gated"` として audit trail に書き込まれます。

### バッチの信頼性

バッチ（`packages` を指定した `backup-batch`、`refs` を指定した `restore-batch`）は各アプリを独自のサブシェルで実行するため、1つのアプリが他を壊すことはありません。

- **`batch_app_timeout`**（設定、秒、既定 `1800`、`0` で無効）: アプリがこれより長くかかると、そのプロセスツリーが終了され、`ERR_TIMEOUT` として記録され、バッチは続行されます。これにより、1つの動かなくなったアプリが実行全体を止めることは決してありません。
- **部分的な結果**: 終了時の書き込みには `ok`、`of` 中の `n`、失敗理由を示す `fails` 集計 `{code:count}`（例: `{"ERR_NO_SPACE":24}`）、`failed`（`[{pkg,code}]`、どのアプリがなぜ失敗したか）、`skipped`（root マネージャーなど、意図的に除外した数）、`free`（バックアップ用ファイルシステムの残りバイト数）が含まれます。部分的なバッチは `ERR_BATCH_PARTIAL` であり、原因不明のエラーではありません。
- **1 回の再試行**: 一時的な理由（不完全な書き込み、途切れた転送）で失敗したアプリは、失敗として数える前にもう一度だけ試されます。
- **サーマルペーシング**（設定 `thermal_throttle`、既定オン）: アプリの合間に、端末が熱いとワーカーは冷却のため一時停止し、`cooling` の進捗フェーズを出力します。これにより、長い実行で端末が過熱しません。
- **実行前の容量見積もり**（設定 `space_preflight`、既定オン）: ローカルの保存先へのバッチの前に、選択したアプリの非圧縮のアプリデータが合計されます。それが保存先の空き容量をすでに超える場合、バッチはディスクを途中まで埋める代わりに `ERR_NO_SPACE`（および `need` フィールド）で事前に停止します。ストリーミングのリモート保存先ではスキップされます。

### フォルダー、クラウド、編集

```
path-backup      {"paths":["/sdcard/DCIM","/sdcard/Documents"],"dest":"<dest>","keep":5}
schedule-set     {"id":"photos","kind":"files","paths":["/sdcard/DCIM"],"cron":"daily","at":"02:30","dest":"<dest>","keep":5}
schedule-set     {"id":"root","kind":"adb","cron":"weekly","dest":"<dest>"}
restore-batch    {"cloud":[{"type":"rclone","dest":"<dest>","rref":"<rref>","package":"<pkg>"},
                           {"type":"gdrive","dest":"<dest>","rref":"<rref>","folder":"<folder>","package":"<pkg>"},
                           {"type":"telegram","message_id":"<id>","name":"<name>","package":"<pkg>"},
                           {"type":"mirror","dest":"<dest>","package":"<pkg>"},
                           {"type":"restic","dest":"<dest>","snapshot":"<snapshot>","package":"<pkg>"}]}
snapshot-delete  {"dest":"<dest>","snapshots":["<sid>"]}
remote-info      {"name":"<remote>"}
remote-add       {"name":"<remote>","backend":"sftp","params":{"host":"nas"},"edit":true}
```

`paths` を指定した `path-backup` はフォルダーごとに 1 つのバックアップを作り、`keep` はそれぞれの古いものを整理します。`kind` が `files` または `adb` のスケジュールはアプリを取らず、`files` は `/data/adb` を `ERR_JOB_PATH` で拒否します。`cloud` を指定した `restore-batch` は、各項目をダウンロードして復元し、ダウンロードしたコピーを削除します。クラウドの一覧では、フォルダーと `/data/adb` のバックアップは `kind` が `path` または `adb`、`package` が空で表示されます。`snapshot-delete` は `snapshot-list` の完全な `sid` を受け取り、容量を解放できなかったときは `WARN_SNAPSHOT_SPACE` で警告します。`remote-info` はパスワードを返さず、`edit` は送ったパラメーターだけを変更します。

config キー `cloud_keep=true` を設定すると、`keep` はクラウドまたはスナップショットのリポジトリにある古いコピーも削除します。数えるのはこのデバイスが送ったものだけで、削除できないものがあったときは `WARN_CLOUD_KEEP` で終了します。

### `remote-add` の引数

クラウドの保存先は `rclone` remote を指定する `type:"rclone"` の保存先です。まず `remote-add` で
その remote を作成してください。`backend` は **任意の rclone backend** でよく、ホワイトリストは
ありません。`remote-add` は任意の backend 名 (`dropbox`、`onedrive`、`box`、`pcloud`、`mega`、
`b2`、`s3`、`sftp`、`smb`、`webdav`、`ftp`、`drive`、および rclone がサポートするその他約 70 種) を
受け付け、`params` は `key=value` のペアとして `rclone` の設定にそのまま渡されます。パスワードの
フィールドは平文ではなく、常に obscured で保存されます。一般的な backend とその `params`:

```
sftp   : host, port, user, pass           smb  : host, port, user, pass
ftp    : host, port, user, pass           webdav: url, vendor, user, pass
s3     : provider, access_key_id, secret_access_key, endpoint, region
drive  : token, scope                     (token = output of `rclone authorize "drive"`)
```

**端末上の OAuth (PC 不要)。** ブラウザでのサインインが必要な backend (Google Drive、Dropbox、
OneDrive、Box、pCloud) は、デスクトップも手動で貼り付ける token も必要ありません。`remote-authorize`
を `{backend}` で呼び出すと、エンジンはローカルのコールバックサーバー (`127.0.0.1:53682`) に対して
`rclone authorize <backend>` を実行し、Android の VIEW intent 経由でプロバイダーの同意ページを電話
自身のブラウザで開き、`{ok:true,url}` (または `{ok:false,code:"ERR_AUTHORIZE"}`) を返します。
`remote-authorize-poll` (`{}`) をポーリングすると、待機中は `{ok:true,done:false,url}` を、ユーザーが
承認したら `{ok:true,done:true,token}` を返します。その `token` を `remote-add` に渡してください。
`remote-authorize-cancel` (`{}`) は保留中の認可を停止します (`{ok:true,cancelled:true}`)。どの
コンピュータからでも `rclone authorize "<backend>"` の出力を手動で貼り付ける方法も、フォールバックと
して引き続きサポートされています。

Google Drive には 2 つの経路があります: この `drive` remote か、オプトインのコンパニオンアプリです。rclone は共有の
OAuth クライアントを廃止しつつあるため、ユーザー自身のものを使います。`client_id` と `client_secret` を
`remote-authorize` に渡し、同じ 2 つを token と一緒に `remote-add` の `params` にも渡してください。token は、それを要求した
クライアントでしか使えません。どちらも通常の保存先として扱われます。

### ネットワークポリシー

config フィールドの `network_policy` は、クラウド転送が使える接続を制御します:
`any` (デフォルト)、`wifi`、`mobile`、`off` (クラウド転送を一切行わない) のいずれか。`config-set` で
設定します。`wifi` または `mobile` のとき、すべてのクラウド転送 (Full の `rclone`/Drive アップロード、
Mirror の sync、リモートの `restic` スナップショットのバックアップ/復元、Mirror の restore) は、まず有効な
トランスポートを確認し、一致しなければ `ERR_NET_POLICY` で中止します。これは手動ジョブにもスケジュール
ジョブにも当てはまります。`off` のときは、すべてがそのコードで中止します。
ローカルの保存先は決して制限されません。

### クラウドの整合性とクォータ

- **チェックサム封印 (rclone、Full モード)。** `rclone` remote へのコピーが成功したあと、`verify` がオンなら、
  エンジンはリモートのチェックサムチェック (`rclone check`) を実行します。不一致はその操作を `ERR_VERIFY` で
  失敗させます。ローカル側と共通のハッシュを持たないバックエンドはスキップされます (失敗ではありません)。
- **クォータチェック (クラウド、Full モード)。** `rclone` remote への Full モードのアップロードの前に、
  エンジンはリモートの空き容量を問い合わせ (`rclone about --json`)、バックアップが収まらない場合は
  `ERR_QUOTA` で拒否します。クォータ情報を報告しない remote はスキップされます。Mirror モードは
  差分同期なので対象外です。

### クラウドバイナリ (`lite` エディション)

`full` エディションはすべてのバイナリを同梱し、ネットワークを一切必要としません。`lite` エディ
ションは最大の 2 つ、`rclone` と `restic` を省き、クラウドまたは snapshot のアクションを初めて
実行したときにオンデマンドで取得します。`cloud-status` は、それらがすでに存在するか、このエディ
ションが取得できるか、そしてダウンロードサイズ(バイト)を報告します。`cloud-fetch` は **detached**
で実行されます(その `opid` で `progress` をポーリングしてください)。アーキテクチャ別の
`rclone`+`restic` アドオンをダウンロードし、モジュールに焼き込まれた SHA-256 と照合して検証し、
ランタイムキャッシュにインストールします。進行フェーズは `downloading`、`verifying`、
`installing` です。最終コードは成功時が `ERR_NONE`、失敗時は `ERR_FETCH`(ダウンロード失敗)/
`ERR_FETCH_VERIFY`(チェックサム不一致、破棄)です。`full` エディションでは不要です。`lite`
エディションでバイナリが存在する前にクラウドまたは snapshot の保存先へ `backup`/`restore` を行うと
`ERR_CLOUD_FETCHABLE` で失敗します。クライアントは `cloud-fetch` の実行を提案し、その後に再試行
すべきです。

### 特別バックアップのカテゴリ

`special-categories` はデバイスが持つシステム全体のカテゴリを報告します。`special-backup` は
`categories` で渡したものをキャプチャし、`special-restore` はそれらを再適用します。カテゴリは次の
とおりです:

| カテゴリ | それが何か | 復元のセマンティクス |
|----------|-----------|-------------------|
| `messages` | SMS/MMS | provider の置き換え (消去 + 展開) |
| `rcs` | RCS チャット (Google Messages、`bugle_db`)。`rcs.json` にもポータブルにエクスポート | アプリデータ置換（消去 + 展開）、同一端末 |
| `contacts` | 連絡先と通話履歴 | provider の置き換え (消去 + 展開) |
| `wifi` | 保存された Wi-Fi ネットワーク | provider の置き換え (消去 + 展開) |
| `bluetooth` | Bluetooth のペアリング | provider の置き換え (消去 + 展開) |
| `calendar` | カレンダー provider (`com.android.providers.calendar`、app + データ)。`calendar.json` へポータブルにもエクスポート | provider の置き換え (消去 + 展開) |
| `wallpaper` | ホームとロックの壁紙と `wallpaper_info.xml`、raw (バイナリ) で保存 | ファイルを置き換え |
| `dns` | settings から読む private DNS モードと指定子 | idempotent な `settings put` |
| `system_settings` | system/global/secure settings の完全な dump | **opt-in**、idempotent な `settings put`、デバイスの settings を上書き |

**`system_settings` は厳密に opt-in で、復元時に破壊的です。** `ssaid` と同様、復元されるとデバイス
全体の settings を上書きするため、ユーザーの明示的な同意の背後にゲートされ、audit trail に書き込ま
れます。カテゴリを列挙するだけでは足りません。バックアップでも復元でも、呼び出しに
`"system_settings": true` も含める必要があり、含めなければスキップされます。決してデフォルトで選ばず、
ユーザーの直接的で意図的な要求があるときだけにしてください。デバイス固有のものは決して書き込まれません。ID、USB デバッグ、アプリの検証、初期設定の状態がこれに当たります。

### スタンドアロンのパスバックアップ

`path-backup` / `path-restore` は、per-app モデルの外で、共有ストレージ上または `/data` 配下の
**任意の絶対パス**（フォルダまたは単一のファイル）をバックアップ / 復元します。アーカイブは VDBackup
独自のフォーマットで `tar.zst` と `manifest.json` として (SHA-256 で封印され、暗号化時は RECOVERY
kit 付きで)、バックアップディレクトリ内の `.paths/` 配下に書き込まれます。

```json
// path-backup
{ "path": "/sdcard/DCIM/Camera", "compression": "zstd:10",
  "encrypt_data": true, "password": "..." }
// path-restore
{ "ref": "<.paths ref>", "confirm": true, "password": "..." }
```

- ソースパスは **絶対** で、許可されたルートのいずれかの配下でなければなりません:
  `/storage/emulated`、`/data/media`、`/sdcard`、`/data`、またはマウント済みの SD カードか USB ドライブ
  (`/storage/<id>`、`/mnt/media_rw/<id>`)。存在しないパスは `ERR_NO_PATH` で失敗し、
  許可されたルートの外のパス、または `..` を含むパスは `ERR_BAD_PATH` で失敗します。
- `path-restore` は元の場所へ書き戻すため破壊的で、`"confirm": true` を必要とします。`special-restore`
  と同じく、高い摩擦のゲートです。有効なパスバックアップでない `ref` は `ERR_BAD_REF` で失敗します。
- **暗号化** は、呼び出しまたは config で `encrypt_data` が true のとき、あるいは呼び出しが `password` だけを
  送ったときにオンになります。パスフレーズは `password`、または保存済みのデフォルトです。どちらもなければ
  バックアップは `ERR_CRYPTO_PASS` で失敗し、平文で書き込まれることは決してありません。
- どちらも **detached** で実行されます。返された `opid` で `progress` をポーリングしてください。

### /data/adb ファイルシステムバックアップ

`adb-backup` / `adb-restore` は、/data/adb 配下の root 環境 (モジュール、そのデータと設定) を
バックアップ / 復元します。遅延ツリー picker で操作します (`adb-list` は一度に 1 レベル、`adb-du` は
フォルダのサイズをオンデマンドで)。

- 両端で全体または選択的: すべてには `paths` を省略し、または選択したサブパスを渡します
  (/data/adb からの相対)。復元は同じ `paths` を取ります。
- **ファイルごとの忠実性:** アーカイブは各ファイルの SELinux コンテキスト、所有者、xattrs を保持し、
  復元はそれに依存します。一括 `chcon` は決して適用しません。それは /data/adb の不均一なコンテキストを
  平坦化し、root を壊してしまいます。`adb-restore` は稼働中のツリーの上に展開します。決して消去しません。
- **可逆的:** 何かを上書きする前に、`adb-restore` は上書きする対象のパスだけ (同じファイルごとの
  忠実性で) を /data/adb の外の `.adb_rollback/` にロールバックのスナップショットとして取得し、これは
  自動削除されないため、復元を取り消せます。そのスナップショットが取得できない場合は、復旧不能な
  上書きをするのではなく中止します。バックアップが暗号化されている場合、ロールバック用スナップショットも同じパスフレーズで暗号化されます。
- 自己参照: バックアップ自身の出力とモジュールの staging は除外されるため、バックアップが自分自身を含むことは
  決してありません。
- `adb-index` はバックアップの保存されたファイル一覧を返し、復元がそのツリーを表示できるようにします。UI の
  選択は完全に `paths` で表現されます (完全にチェックされたフォルダは 1 つのパス、部分的にチェックされた
  ものはチェックされた子へ降りるため、exclude リストは不要です)。
- `adb-restore` は `"confirm": true` を必要とします (高い摩擦のゲート)。どちらも detached で実行され、`progress` をポーリングします。

### `keystore-*` (KeyStore 保管庫)

アプリは、アプリのデータディレクトリの外にある Android KeyStore 鍵の背後にシークレット（ログイン、トークン）を
保持します。暗号化されたフルバックアップとスナップショットは、アプリの鍵とアカウントを含み (項目の種類は
`login`、config キー `app_logins=false` でオフ)、復元はそれらを元に戻して鍵を 1 つずつ試します。保管庫は
デバイス全体のためのものです。ソフトウェアバックエンド (TEESimulator、OhMyKeymint、TrickyStore) では、
`keystore-backup` が `/data/misc/keystore` + アクティブなバックエンドのクリプトを一つのまとまりとして
スナップショットし、`keystore-restore` がそれらを **同じ** バックエンドに戻します。

- **常に暗号化:** 保管庫は生の鍵マテリアルなので、`keystore-backup` はパスフレーズなしでは拒否し、age で
  暗号化します。
- **バックエンドのゲート:** `keystore-restore` は、現在のバックエンド (`keystore-info` を参照) がバックアップ
  時点で記録されたものと異なるとき `ERR_KS_BACKEND_MISMATCH` で拒否します。異なる KeyMint のルートの下では鍵が
  復号できないためです。
- **画面ロック:** keystore には、画面ロックの背後にある鍵も入っています。全体の入れ替えが行われるのは、その鍵が
  保管庫とデバイスで同じ場合だけで、呼び出し時と起動時にあらためて確認します。
- **可逆 + 起動時に適用:** 何かが変わる前に、現在の keystore を `.keystore_rollback/` にスナップショットし
  (自動削除は決してされません)、準備した db が開くことを検証し (`PRAGMA integrity_check`)、`post-fs-data.sh`
  が次回の起動時、keystore2 が db を開く **前** に適用する入れ替えを仕込みます (稼働中に上書きすると壊れます)。
  操作は `WARN_KS_REBOOT` で終了します。適用するには再起動してください。バックアップが暗号化されている場合、ロールバック用スナップショットも同じパスフレーズで暗号化されます。
- **先回りのセーフガード:** `keystore-safeguard` (`service.sh` が起動時に実行、config `keystore_safeguard=false`
  でオプトアウト) は、sha で重複排除した、ローカルな、root 専用の、keep-last-N の既知の正常スナップショットを
  保ちます。そのため VDBackup の **外** で犯したミス (バックエンドの切り替え) を、手動の保管庫バックアップを
  先に作っていなくても `keystore-safeguard-restore` で元に戻せます。`xml_edit` がすべてのシステム XML 編集の前に
  すでに書き込む `ssaid`/`packages.xml` の `.bak` 安全コピーと同じ方針です。

### `update-check`

`update-check` はモジュールのより新しいバージョンが公開されたかどうかを報告し、エージェント
(または WebUI) がそれを提示できるようにします。これは **すぐに返る読み取り verb** で、
**detached ではない** ため、ポーリングする `opid` はありません。WebUI は **更新を確認** からこれを呼び出す
ほか、開いたときにも自動で呼び出します（最大で 1 時間に 1 回）。モジュールの公開済み更新マニフェスト
(`module.prop` の `updateJson` URL) を、同梱の `curl`、それが失敗したときは `rclone` で、root 側の HTTP
リクエストを通じて取得します。これは WebView の外で走るため、WebUI の CSP の対象になりません。そして、公開
された `versionCode` をインストール済みのものと比較します。引数は、任意の `timeout`（秒単位、デフォルト 20）
だけです。

成功時は次を返します:

| フィールド | 型 | 意味 |
|------------|----|------|
| `ok` | bool | `true` |
| `current_version` | string | インストール済みの versionName |
| `current_code` | int | インストール済みの versionCode |
| `latest_version` | string | 公開された versionName |
| `latest_code` | int | 公開された versionCode |
| `update_available` | bool | `latest_code` が `current_code` より大きいとき `true` |
| `zipUrl` | string | 公開された zip の URL |
| `changelog` | string | 公開された changelog の URL |
| `notes` | string | リリースノート |

`updateJson` URL がない、ネットワークリクエストが失敗する、またはマニフェストをパースできない場合は
`{"ok":false,"code":"ERR_UPDATE_CHECK"}` を返します。

`update-check` は可用性とリリースノートを **報告するだけ** です。更新そのものは、モジュール独自のアップデーター
（**アップデート** タブ）、またはあなたの root マネージャー (KernelSU / APatch / Magisk) がモジュールの
`updateJson` を通じて行い、この verb が行うことは決してありません。

## あなたのエージェントが守らなければならない安全柵

- **`ssaid` は厳密に opt-in です (デフォルトはオフ)。** これはシステムファイルを書き換えることで
  デバイスの ANDROID_ID をバックアップ/復元します。restore はリブート後にのみ適用され、
  以前のファイルはロールバックのために常に先に保存されます。`"ssaid": true` を送るのは、ユーザーの
  直接的で意図的な要求があるときだけにしてください。デフォルトでは決して送らないでください。
- **変更を伴う操作 (restore, delete, import) は破壊的** であり、ローカルの audit trail
  (`logs/audit.jsonl`) に記録されます。restore は忠実 (消去してから展開) なので、アプリをバックアップ
  の正確な状態に戻します。呼び出す前に意図を確認してください。
- **`system_settings` は `ssaid` とまったく同じく opt-in で破壊的です。** これを復元するとデバイス
  全体の settings を上書きするので、ユーザーの直接の要求があるときだけ送ってください。明示的な同意に
  よってゲートされ、audit trail に記録されます。
- **復元は idempotent です。** 生の provider 復元 (messages/contacts/wifi/bluetooth/calendar) は
  マージではなく **置き換え** です。provider データが消去され、その上にアーカイブが展開されるので、同じ
  バックアップを再度復元しても行が重複することはありません。`dns` と `system_settings` は
  idempotent な `settings put` で再適用されます。
- **アーカイブの展開はパストラバーサルから保護されています。** restore は root として実行されるため、
  各アーカイブ (restore、import、special-restore、path-restore) は、展開される前、そして置き換えられるデータが
  消去される前に検査されます。メンバーが絶対パスを使う、または `..` を含むアーカイブは
  `ERR_UNSAFE_ARCHIVE` で拒否されます。改ざんされたアーカイブが対象ディレクトリの外に出ることは決してありません。
- 保全 (SELinux/uid/gid/modes/xattr) や APK のルール (APK は常に圧縮され、`encrypt_apk` が設定
  されていない限り決して暗号化されない) を **決して弱めない** でください。
- JSON の出力を真実の源として扱ってください。`ok`/`code` を確認し、`progress` を poll し、
  推測するのではなく `ERR_*` コードを表に出してください。

内部については [ARCHITECTURE.md](ARCHITECTURE.md) と
[FILE-STRUCTURE.md](FILE-STRUCTURE.md) を参照してください。

<!-- doc-footer -->

---

> _このドキュメントは Claude (Anthropic) で生成され、VD171 によって保守されています。修正や改善を歓迎します。[CONTRIBUTING.md](CONTRIBUTING.md) を参照してください。_
