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

> **Languages:** [English](../AI-AGENTS.md) · [العربية](../ar/AI-AGENTS.md) · [Čeština](../cs/AI-AGENTS.md) · [Deutsch](../de/AI-AGENTS.md) · [Español](../es/AI-AGENTS.md) · [فارسی](../fa/AI-AGENTS.md) · [Français](../fr/AI-AGENTS.md) · [हिन्दी](../hi/AI-AGENTS.md) · [Bahasa Indonesia](../id/AI-AGENTS.md) · [Italiano](../it/AI-AGENTS.md) · [日本語](../ja/AI-AGENTS.md) · [한국어](../ko/AI-AGENTS.md) · [Nederlands](../nl/AI-AGENTS.md) · [Polski](../pl/AI-AGENTS.md) · [Português](../pt/AI-AGENTS.md) · [Русский](../ru/AI-AGENTS.md) · [Svenska](../sv/AI-AGENTS.md) · [ไทย](../th/AI-AGENTS.md) · [Türkçe](../tr/AI-AGENTS.md) · [Українська](../uk/AI-AGENTS.md) · [Tiếng Việt](../vi/AI-AGENTS.md) · 中文

---

# 通过 AI 智能体驱动 VDBackup

VDBackup 的设计让 AI 助手或智能体能够以无界面的方式管理模块的**每一项**内容和操作，方式与人
通过 WebUI 操作完全一致。WebUI 只是一个小型 JSON API 的其中一个客户端，你的智能体是另一个
客户端。请使用该 API，不要抓取 WebUI。

## 约定

一切都通过单一入口完成，在设备上以 root 运行：

```
sh /data/adb/modules/vdbackup/scripts/helper.sh <verb> <base64(JSON-args)>
```

- 参数是单个 JSON 对象，**经 base64 编码**，作为一个 argv 令牌传入。
- 命令在 stdout 上输出**一个 JSON 对象**：`{"ok":true,...}` 或
  `{"ok":false,"code":"ERR_...","message":"..."}`。请解析它，切勿抓取文本。
- 长时间操作（`backup`、`restore`、`import`，以及下表中标明返回 `{ok,opid}` 的其他所有 verb）会立即返回
  `{"ok":true,"opid":"..."}`，并以**分离**（detached）方式运行（即使调用方/WebUI 退出它们也会继续）。请轮询
  其进度，调用返回并不代表它们已完成。
- `progress` 和 `cancel` 接收的是**原始 opid 字符串的 base64**，而不是 JSON 对象。
- 一次已完成的恢复可能在 `ok:true` 之外携带一个非致命的 `warn`：`WARN_KEYSTORE_SECRETS`（应用的某些 KeyStore 密钥或账号无法带回，用户可能需要重新登录）或 `WARN_KEYSTORE_BACKEND_CHANGED`（KeyStore/KeyMint 后端自备份以来已更改，所以那些机密必定已丢失）。把它呈现出来，不要当作一次失败。`WARN_ACCESS_NOT_RESTORED` 表示应用已恢复，但 Android 拒绝恢复它的通知使用权或无障碍权限，因此用户需要重新开启。
- 每个操作都会以一个结果结束。被取消的操作以 `done:true`、`ok:false` 和 `ERR_CANCELLED` 结束，worker 已死亡的
  操作（例如被系统杀死）以 `ERR_WORKER_DIED` 结束。

供你在 shell 中使用的小助手：

```sh
b64() { printf '%s' "$1" | base64 -w0; }
H=/data/adb/modules/vdbackup/scripts/helper.sh
sh "$H" backup "$(b64 '{"package":"com.example.app","mode":"full"}')"
```

若要从工作站驱动它，请通过你惯用的设备 root 通道（以 root 运行的 adb shell，或某种
SSH-to-root 配置）来执行该命令。模块附带捆绑的二进制文件，因此一旦安装，本地备份/恢复**无需
联网**，只有云端目标（`rclone`/`restic`/ssh）才与网络通信。

## 动词（Verb）

| Verb | Args (JSON) | Returns |
|------|-------------|---------|
| `ping` | `{}` | `{ok,version,abi,crypto_ok}`（`crypto_ok` = 口令加密所需的工具齐备） |
| `overview` | `{user?}` | `{ok:true,apps,instances,path_backups,jobs,backups_size,free,total}` 计数（大小以字节为单位）：有备份的应用、备份实例总数、独立的 path 备份、计划任务、备份总大小，以及备份文件系统的剩余/总量。非 detached，立即返回，由 WebUI 主页概览使用。 |
| `config-get` | `{}` | 原始 config 对象，不带 `ok` 包装（尚未存储任何配置时为 `{}`） |
| `config-set` | config 对象，或仅要更改的键 | `{ok,saved}` 合并到已存储的 config 中，因此你省略的键会保留。列表以及按应用的映射 `app_items`、`app_tags` 和 `app_note` 会被整体替换，所以请完整发送它们：你省略的条目会被移除 |
| `keygen` | `{}` | `{ok,created,public}` 或 `{ok,exists,public}` 创建设备的 `age` 密钥对，它只封存加密备份在设备上的列表信息。备份本身用口令加密，而该密钥对会在首次需要时自动创建 |
| `list-apps` | `{user?}` | `{ok,source,apps:[{package,label,system,versionCode}]}`。当框架辅助程序不可用时（`source:"shell"`），每个条目只有 `{package,base}` |
| `installed-packages` | `{}` | `{ok,packages}` 任一 Android 用户已安装的软件包名称，一次快速调用即可返回。只要有一个列表无法读取，整个调用就会失败 |
| `icon` | `{package,user?,vc?}` | `{ok,package,icon}`（base64 PNG，按 package+`vc` 缓存） |
| `backup` | 见下文 | `{ok,opid}`（detached） |
| `restore` | 见下文 | `{ok,opid}`（detached） |
| `import` | `{from,ref,password,salt,user}` | `{ok,opid}`（detached） |
| `import-scan` | `{from,path}` | `{ok,from,backups:[...]}` |
| `progress` | base64(opid) | 实时的 `progress-<opid>.json` |
| `cancel` | base64(opid) | `{ok,cancelled}` |
| `list-ops` | `{}` | `{ok,ops:[...]}`（重新连接后再挂接） |
| `icons` | `{user?,items:[{package,vc}]}` | `{ok,icons:{<package>:<b64>}}` 批量的 `icon`，没有图标的软件包会被略去 |
| `list-backups` | `{package?,user?}` | `{ok,backups:[{ref,package,label,versionName,versionCode,created_at,mode,note,tags,pinned,encrypted,locked,items}]}`（`encrypted` = 元数据已封存，`locked` = 已加密且本设备连列表存根都无法读取，例如来自另一台设备的备份，它仍可用口令恢复）。Mirror 条目还带有 `dest`。`keystore_secrets` 和 `keystore_backend` 说明应用是否保留 KeyStore 机密，以及使用哪个后端 |
| `backup-index` | `{user?}` | `{ok,index:{<package>:<versionCode>}}` 每个软件包最新 versionCode 的快速映射，供 应用标签页的徽章和筛选使用，无需承担完整 `list-backups` 的开销，mirror（其目录名中没有 versionCode）映射为 `0`，UI 将其视为已备份，绝不视为过时版本 |
| `note-set` | `{ref,note?,tags?}` | `{ok}` 设置或清除备份的自定义名称（`note`）和自由 `tags`，存储在随备份一起移动的附属文件中，可从 `list-backups` 搜索。`ref` 必须位于内部存储库或已配置的本地目标中 |
| `pin-set` | `{ref,pinned}` | `{ok,pinned}` 固定或取消固定一个备份，使保留策略（`prune`）绝不删除它，备份目录中的一个 `.pinned` 标记会在导出/导入时随它一起移动，`ref` 规则与 `note-set` 相同 |
| `list-users` | `{}` | `{ok,users:[{id,name}]}` 设备的 Android 用户（多用户）。 |
| `list-dirs` | `{path, files?}` | `{ok,path,parent,dirs:[...],files?:[...]}` 某路径的子目录（文件/文件夹选择器），传入 `files:true` 以同时列出文件，供选择文件的输入使用。 |
| `make-dir` | `{path, name}` | `{ok,path}` 在某个存储路径中创建一个子文件夹（选择器的“新建文件夹”操作），限定于存储，拒绝含斜杠的名称。 |
| `path-list` | `{user?}` | `{ok,backups:[{ref,source,created_at,encryption,compression,encrypted,locked}]}` 独立的文件夹/文件备份。 |
| `provenance` | `{}` | 随附二进制文件的审计清单 (`PROVENANCE.json`)。 |
| `backup-info` | `{ref,password?}` | `{ok,...}` 某个备份的完整详情（版本、安装来源、状态、日期、模式、大小、项目、权限计数、设备、`keystore_secrets`、`keystore_backend`）。对于加密备份，它返回 `encrypted:true`、`unlocked:false`，且仅含存根级字段。把口令作为 `password` 传入，即可在不恢复的情况下读取已封存的详情（`unlocked:true`，口令错误时为 `ERR_CRYPTO_PASS`）。`keystore_secrets` = 应用把机密保存在一个备份无法携带的 Android KeyStore 密钥之后，`keystore_backend` = 备份时的 KeyStore/KeyMint 后端签名 |
| `keystore-info` | `{}` | `{ok,backend}` 当前活动的 KeyStore/KeyMint 后端签名（例如 `teesim:77+trickystore`，或 `stock`）。切换后端会使在旧后端下铸造的每个密钥失效，因此带有 KeyStore 支撑机密的应用（登录）会被登出，用它向用户展示这些机密依赖于什么。 |
| `backup-icon` | `{ref}` | `{ok,icon}` 来自清单的 base64 PNG（应用已卸载时仍可用） |
| `backup-icons` | `{refs:[...]}` | `{ok,icons:{<ref>:<b64 or "">}}` 批量的 `backup-icon`，`""` = 无图标，未知的 ref 会被略去 |
| `delete-backup` | `{ref,force?}` | `{ok,deleted}`（ref 必须位于 backups 目录之下）。如果有差异备份基于它，则以 `ERR_BASE_IN_USE` 拒绝，`force:true` 仍会删除。 |
| `prune` | `{package,user?,keep}` | `{ok,pruned:[...]}` 保留某软件包最新的 N 个。仅作用于内部存储库：保存在其他本地目标或远端上的备份绝不会被修剪。已固定的备份，以及差异备份仍需要的 Full，始终会保留 |
| `integrity-sweep` | `{user?}` | `{ok,opid}`（detached）重新检查内部存储库和本地目标中存储的每个 Full 和 Differential 应用备份，以及特殊、文件夹、/data/adb 和 KeyStore 保险库备份。明文备份的归档会对照写入时记录的校验和重新哈希，而没有记录校验和的 APK 会被测试是否损坏。加密备份（无口令）会检查是否有空文件，若由本设备制作，还会检查是否缺失数据归档。不涵盖 Mirror。只读，总是正常完成，统计结果落入 `sweep_result.json`，用 `sweep-result` 读取 |
| `sweep-result` | `{}` | `{ok,result}` 上一次完整性扫描的统计（`{checked,ok,failed:[{package,backup,problem}]}`），若从未运行过则为 `result:null` |
| `log-read` | `{limit?}` | `{ok,entries:[...]}` 审计日志，最新的在前 |
| `log-export` | `{user?}` | `{ok:true,path}`（写入备份目录下的 `.txt` 的绝对路径）或 `{ok:false,code:"ERR_LOG_EXPORT"}`。将构建/设备头、最近 200 条活动记录，以及最近的操作日志和进度快照写入单个用户可见的文本文件，供错误报告使用。应用名称、目标和路径会被隐去。非 detached，立即返回。 |
| `log-clear` | `{}` | `{ok,cleared}` 清空活动日志（`audit.jsonl`），保留一条记录此次清空及其时间的标记，使清空本身也可审计 |
| `special-categories` | `{user?}` | `{ok,categories:[{id,available}]}`（messages/rcs/contacts/wifi/bluetooth/calendar/wallpaper/dns/system_settings，最后一项还带有 `opt_in` 标记） |
| `special-backup` | `{categories,compression?,encrypt_data?,password?,portable?,system_settings?,dest?,user?}` | `{ok,opid}` 系统级备份（detached）。`dest` 可以是本地目标，例如 SD 卡。云端目标会以 `ERR_DEST_INCOMPAT` 被拒绝，未挂载的可移动卷会以 `ERR_DEST_AUTH` 被拒绝。`system_settings` 类别还需要 `system_settings:true`，见下文 |
| `special-restore` | `{ref,confirm:true,categories?,password?,system_settings?,user?}` | `{ok,opid}`（需要重启，由 `confirm` 把关）。恢复到制作该备份时所属的用户，仅当备份未记录用户时才使用 `user` |
| `special-list` | `{user?,dest?}` | `{ok,backups:[{ref,created_at,categories,encrypted,locked}]}` 内部存储库，或 `dest` 中指定的本地目标 |
| `special-import` | `{ref,categories?,password?,user?}` | `{ok,opid}`（detached）将某个特殊备份（内部或位于本地目标上）的 `sms`/`calls`/`calendar` 附属文件通过 `content insert` 跨设备**合并**到活动的 provider 中，这是追加式的，因此可能产生重复行。文本中含有换行符的行，或被 provider 拒绝的行，会被跳过并计数。`contacts` 只会导入通话记录，联系人条目和 `rcs` 不受支持并会如实报告，按类别的统计落入 `import_result.json`，用 `import-result` 读取 |
| `import-result` | `{}` | `{ok,result}` 上一次跨设备 special-import 的统计（`{imported:[{category,status,count,skipped}]}`，`status` 为 `imported`、`locked`、`unsupported` 或 `no_calendar`），若从未运行过则为 `result:null` |
| `path-backup` | `{path,compression?,encrypt_data?,password?,dest?,user?}` | `{ok,opid}` 将任意绝对路径备份为 `tar.zst`+`manifest.json`，存于 `.paths/` 下（detached）。当 `encrypt_data` 为 true 或发送了 `password` 时会加密 |
| `path-restore` | `{ref,confirm:true,password?}` | `{ok,opid}` 将路径备份恢复到其原始位置（`confirm` 把关，detached） |
| `adb-list` | `{path?}` | `{ok,path,entries:[{name,type,size,has_children}]}` /data/adb 树的一个惰性层级（默认 `/data/adb`），供选择器使用。 |
| `adb-du` | `{path}` | `{ok,path,size}` 一个 /data/adb 子树的递归字节大小，按需。 |
| `adb-backup` | `{paths?,exclude?,compression?,encrypt_data?,password?,dest?}` | `{ok,opid}` 备份 /data/adb 的全部（省略 `paths`）或所选子路径，具备每文件的 SELinux/属主保真度，存于 `.adb/` 下（detached） |
| `adb-restore` | `{ref,paths?,confirm:true,password?}` | `{ok,opid}` 将 /data/adb 备份（全部或所选子路径）恢复到实时树之上，保留每个文件的上下文（绝不做一刀切的 chcon），`confirm` 把关（detached） |
| `adb-backups` | `{}` | `{ok,backups:[{ref,created_at,mode,paths,encryption,encrypted,locked}]}` /data/adb 文件系统备份。 |
| `adb-index` | `{ref,password?}` | `{ok,lines:[...]}` 某个备份存储的详尽文件清单，供恢复树选择器使用。加密备份也会封存此清单，因此需要 `password`。 |
| `keystore-backup` | `{password}` | `{ok,opid}` 将设备的 KeyStore（`/data/misc/keystore`）+ 当前活动的 KeyMint 后端的加密材料作为一个整体做快照，始终用口令加密（原始密钥材料），位于 `.keystore/` 下（detached）。设备恢复材料，使绑定到 KeyStore 的应用登录能在抹除后留存。 |
| `keystore-restore` | `{ref,confirm:true,password}` | `{ok,opid}` 恢复一个保险库。如果后端已更改则以 `ERR_KS_BACKEND_MISMATCH` 拒绝（密钥将无法解密），为回滚对当前 keystore 做快照，并在下次重启时应用该替换（post-fs-data，在 keystore2 打开数据库之前）。以 `WARN_KS_REBOOT` 结束。如果屏幕锁或系统安装不同，则只在运行中放回已安装应用的密钥，并以 `WARN_KS_APPS` 结束，当保险库无法区分应用时则以 `ERR_KS_OTHER_LOCK` 结束。`confirm` 对其设关卡（detached）。 |
| `keystore-backups` | `{}` | `{ok,backend,backups:[{ref,created_at,keystore_backend,sha256}]}` 本地保险库备份 + 现在正在运行的后端。 |
| `keystore-safeguard` | `{}` | `{ok,saved\|skipped}` 为 keystore（+ 后端加密材料）制作一个主动的、本地的、仅 root 的、保留最近 N 个的已知良好快照，按 sha 去重。由 `service.sh` 在启动时运行，通过配置 `keystore_safeguard=false` 退出，深度通过 `keystore_safeguard_keep`（默认 3）。 |
| `keystore-safeguards` | `{}` | `{ok,backend,safeguards:[{ref,ts,backend,size}]}` 主动保护副本（最新的在前）。 |
| `keystore-safeguard-restore` | `{ref,confirm:true}` | `{ok,opid}` 恢复一个保护副本（与 `keystore-restore` 相同的后端关卡 + 回滚 + 重启时应用）。以 `WARN_KS_REBOOT` 结束（detached）。 |
| `keystore-app-check` | `{package,user?}` | `{ok,keystore}` 只读预检查：已安装的应用是否保留基于 KeyStore 的机密（针对其 uid 的 `shared_prefs` 标记或 `keystore2` 密钥），以便备份对话框能在备份前警告，而不只是在备份后的详情中。 |
| `sysmount-status` | `{}` | `{ok,nomount,nm,ksu,live_capable,metamodule}`（`metamodule` = 当前活动的挂载元模块，未找到时为空） |
| `sysmount-add` / `sysmount-del` / `sysmount-list` | `{package,priv?,force?}` | 把已安装的应用挂载为系统应用（systemless 子模块，通过 NoMount 实时生效，否则下次开机生效），`priv:true` 从 `/system/priv-app` 提供它，并自动写入其 privapp-permissions 允许列表。`sysmount-add` 返回 `{ok,package,location,live,reboot_needed,install_source,install_source_opid,privapp_perms,hide_hint}`，并且还会清除该应用记录的安装来源。当另一项挂载更改正在运行时返回 `ERR_SYSMOUNT_BUSY`，当软件包已挂载在共享容器中时返回 `ERR_ALREADY_MOUNTED`（带 `by` 和 `sub`），传入 `force:true` 以替换它。`sysmount-del` 移除一个挂载，如果它是最后一个，则让空的挂载容器自毁（`container_removed:true`） (`sysmount-list`: `{ok,mounts:[{package,sub}]}`) |
| `sysmount-verify` | `{package?}` | `{ok,verifies:[{package,sub,ctx_ok,mounted_system,reboot_pending,healthy}]}` 每个挂载的健康状况（全部，或某一个）：`ctx_ok` 是 PMS 需要的 SELinux `system_file` 标签，`mounted_system` 是 PMS 是否已从 `/system` 提供它，`reboot_pending` 是正在等待重启。安装来源（破绽）由 `install-source-status` 检查 |
| `sysmount-gc` | `{}` | `{ok,container_removed}` 自愈：如果没有挂载剩余，则移除挂载容器（例如用户手动删除了已挂载的应用）。在开机时运行，并可从 UI 调用 |
| `hma-status` | `{packages:[...]}` | `{ok,hma_installed,config,results:[{package,hidden}]}` 只读：给定的软件包是否配置为在 HMA-OSS 中被隐藏？如果软件包位于黑名单模板的 `appList` 中，或实时配置的任何按目标 `extraAppList` 中，则该软件包为 `hidden`。从不更改 HMA-OSS（隐藏仍是用户的工作），用于验证和催促，而非采取行动 |
| `sysmount-migrate` | `{}` | `{ok,migrated}` 一次性、幂等：把挂载从旧的按工具模块迁移到共享的舰队模块 `vdsysmount`（两个 VD 模块都挂载到这里）。NoMount 过渡实时生效，覆盖元模块在下次重启时接管（旧模块被标记为移除）。在开机时运行 |
| `sysmount-apk` | `{apk,splits?,priv?,package?,force?}` | 把一个旁加载的 APK 文件直接挂载为系统应用，而无需先安装它（`splits` 是与基础 APK 一起挂载的 split-APK 路径数组，`force:true` 替换现有挂载，否则返回带 `by` 和 `sub` 的 `ERR_ALREADY_MOUNTED`）（无 pm-install，无 /data 条目）。全新挂载不记录安装来源，所以看起来是内置的，`priv:true` 从 `/system/priv-app` 提供它，但不会自动生成 privapp-permissions 允许列表（软件包未被先安装），挂载文件夹在给定时按 `package` 命名，否则按 APK 基本名命名。返回 `{ok,folder,location,live,reboot_needed,privapp_autogen,hide_hint}`，`hide_hint` 请求 UI 建议用 HMA-OSS 隐藏新的系统应用，并用 SUSFS 隐藏其挂载路径 |
| `install-source-status` | `{package}` | `{ok,installer,initiating,originating,package_source,system,system_mounted,is_tell}` 应用的实时安装来源以及它是否为破绽（一个仍然带有商店安装器的系统应用），只读，对每个用户都相同 |
| `install-source` | `{package,mode:"clear"\|"store",installer?}` | `{ok,opid}` 设置或清除已安装应用记录的安装来源（detached）。`clear` 使其看起来像系统应用，`store` 把安装器和发起方软件包设置为 Play Store。系统软件包数据库会先备份，在重启后生效 |
| `verifier-health` | `{}` | `{ok,package_verifier_enable,user_consent,adb_installs,is_tell}` 安装期校验器设置的只读报告，当遗留的 `package_verifier_enable` 开关存在且不为 `1` 时（旧版本可能遗留的保真度破绽）`is_tell` 为真，可清理回 stock 的缺省状态 |
| `verifier-clean` | `{}` | `{ok,cleaned}` 仅由用户触发（绝不自动）：删除残留的遗留 `package_verifier_enable` 设置，使其回到 stock 的缺省状态，现代开关保持不变 |
| `companion-status` / `companion-install` | `{}` | Google Drive 配套应用状态 `{ok,installed,bundled,versionCode}` / 按需安装 `{ok,installed,hma}` |
| `telegram-check` | `{}` | `{ok,is_auth}` Telegram 会话状态，登录后还会返回账号和频道。`is_auth:true` 表示已登录，仅有 `ok:true` 并不代表已登录 |
| `telegram-send-code` / `telegram-sign-in` | `{phone}` / `{phone,code,password?}` | Telegram 登录，若账号启用 2FA 且缺少 `password`，`sign-in` 返回 `2FA_REQUIRED` |
| `telegram-logout` | `{}` | `{ok,loggedout}`，丢弃 Telegram 会话 |
| `telegram-list` | `{}` | `{ok,backups:[{message_id,name,size,date}]}`，存储在 Telegram 频道中的备份（名称为 `<pkg>__<ts>_<vc>.vdb.tar`） |
| `telegram-pull` | `{message_id,name,user?}` | `{ok,opid}` 将 Telegram 备份下载到本地存储（detached），随后通过正常的 `restore` 流程恢复 |
| `telegram-delete` | `{message_id}` | `{ok,deleted:[...]}` 按 `message_id` 从 Telegram 频道删除备份（批量：逗号分隔） |
| `rclone-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,rref,package,tsvc,kind?,name?}]}`，在某个 rclone 目标上仅存于远端的 Full 备份（`dest` 是目标 id，`rref` 是 `<pkg>/<ts_vc>`）。那里的 Mirror 会带有 `mode:"mirror"`、所属的 `user`，并以包名作为 `rref`。尚无备份的目标返回空列表，失败的目标返回 `ERR_DEST_UNREACH`、`ERR_DEST_TIMEOUT`、`ERR_DEST_AUTH`（登录被拒绝）、`ERR_DEST_DENIED` 或 `ERR_DEST_PATH`。`timeout` 以秒为单位（默认 30） |
| `rclone-pull` | `{dest,rref,user?}` | `{ok,opid}` 将仅存于远端的 rclone 备份下载到本地存储（detached），随后通过正常的 `restore` 流程恢复 |
| `rclone-delete` | `{dest,rref}` | `{ok,deleted}` 从 rclone 远端删除一个备份，`rref` 必须正好是 `<pkg>/<ts_vc>`。要删除 Mirror，请发送 `{dest,rref:"<pkg>",mode:"mirror",user?}` |
| `snapshot-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,snapshot,sid,package,tsvc,host,user,size}]}` 本工具在某个 restic 目标上制作的 restic 快照（`dest` 是目标 id，`snapshot` 是 restic 短 id，`package` 来自该快照的按软件包标签）。WebUI 会把它们与 rclone 和 Drive 列表合并 |
| `gdrive-list` | `{dest}` | `{ok,dest,backups:[{dest,rref,package,tsvc,folder}]}` 存储在某个 Google Drive 目标上的 Full 备份（通过配套应用），`rref` 是 `<pkg>/<ts_vc>`，`folder` 是 `gdrive-pull`/`gdrive-delete` 所用的 Drive 文件夹 id，或返回 `{ok:false,code:"ERR_DRIVE"}` |
| `gdrive-pull` | `{dest,rref,folder,user?}` | `{ok,opid}`（detached）将某个仅存于远端的 Drive 备份下载到本地存储（`rref` 是 `<pkg>/<ts_vc>`，`folder` 是来自 `gdrive-list` 的 Drive 文件夹 id），随后通过正常的 `restore` 流程恢复 |
| `gdrive-delete` | `{dest,folder}` | `{ok,deleted}` 按某个备份的 Drive `folder` id 从 Google Drive 目标删除它 |
| `dests-list` / `dest-add` / `dest-test` / `dest-del` | `{}` / `{id,type,...}` / `{id,timeout?}` / `{id,force?}` | 目标管理。`type` 为 `local`（`path`）、`rclone`（`remote`、`path?`）、`restic`（`repo`、`password`）、`gdrive`（`path?`）或 `telegram`（`path?` = 频道名称或 id）。`dests-list` 返回 `{ok,dests:[...]}`，`dest-add` 返回 `{ok,saved,removable}`（`removable:true` = 未加密的 SD 卡或 USB 驱动器），`dest-test` 返回 `{ok,reachable}`，而 `dest-del` 会以 `ERR_DEST_HAS_BACKUPS` 拒绝删除仍存有应用备份的本地目标，除非传入 `force:true` |
| `remote-add` / `remote-list` / `remote-del` | `{name,backend,params:{...}}` | rclone 远端管理（创建 `type:"rclone"` 目标所指向的 `rclone.conf` 条目），`backend` 可以是任意 rclone 后端，无白名单 (`{ok,name,backend}` / `{ok,remotes:[{name,type}]}` / `{ok,deleted}`) |
| `remote-authorize` | `{backend,client_id?,client_secret?}` | `{ok:true,url}`（引擎已通过 Android VIEW intent 将手机浏览器打开到该同意 URL）或 `{ok:false,code:"ERR_AUTHORIZE"}`。在本地回调服务器（`127.0.0.1:53682`）上运行 `rclone authorize <backend>` 以进行设备端 OAuth。 |
| `remote-authorize-poll` | `{}` | 等待时返回 `{ok:true,done:false,url}`，用户同意后返回 `{ok:true,done:true,token}`（传给 `remote-add` 的 `token`），或 `{ok:false,code:"ERR_AUTHORIZE"}`。 |
| `remote-authorize-cancel` | `{}` | `{ok:true,cancelled:true}`，停止一个待处理的授权。 |
| `cloud-status` | `{}` | `{ok,rclone,restic,fetchable,size}`（`rclone`/`restic` 二进制文件是否就位、此 `lite` 版本能否获取它们、下载大小（字节）） |
| `cloud-fetch` | `{}` | `{ok,opid}`（detached）在 `lite` 版本上下载+校验+安装 `rclone`/`restic` 附加包 |
| `schedule-set` / `schedule-list` / `schedule-delete` | 见下文 | 计划任务（备份或恢复，针对单个应用、一组应用，或所有应用） (`{ok,job}` / `{ok,jobs:[...]}` / `{ok,deleted}`) |
| `scheduler-tick` | `{}` | `{ok,now,checked,ran,auto}` 运行到期任务 + 应用保留策略 + 自动备份观察器（开机心跳会调用它）。首次解锁之前返回 `{ok,skipped:"ce_locked"}` |
| `update-check` | `{timeout?}` | `{ok,current_version,current_code,latest_version,latest_code,update_available,zipUrl,changelog,notes}`（非 detached，立即返回，失败时返回 `ERR_UPDATE_CHECK`，见下文） |
| `backup-batch` | `{packages:[...], ...backup args}` | `{ok,opid}` (detached) 在单个分离的操作中备份多个应用，进度包含 `n`/`of`。单个应用失败不会中止批处理。 |
| `restore-batch` | `{refs:[...],batch_password?,ssaid_pkgs?, ...restore args}` | `{ok,opid}` (detached) 在单个分离的操作中恢复多个备份，进度包含 `n`/`of`。单个应用失败不会中止批处理。`batch_password` 会用于已存储口令无效的应用，`ssaid_pkgs` 列出仅有的那些要恢复 SSAID 的应用。 |
| `list-volumes` | `{}` | `{ok,volumes:[{path,removable,id?}]}` 文件夹选择器的存储卷：内部以及可移动的 SD 卡/USB。 |
| `config-export` | `{password,dest?}` | `{ok,opid}` (detached) 将配置、任务、目标、凭据和密钥导出到单个口令加密文件，位于备份目录的 `.export/` 下，或 `dest` 中指定的本地目标中（云端目标会被拒绝）。不包含 Telegram 登录。 |
| `config-import` | `{ref,password}` | `{ok,opid}` (detached) 将导出的配置文件合并回本设备。同名条目会被导入的条目替换，其他一切都保留。本设备自己的加密密钥会保留，导入的密钥会添加到其中。 |
| `config-exports` | `{dest?}` | `{ok,exports:[{ref,name,size}]}` 列出可供导入的加密配置文件。 |
| `wipe-credentials` | `{}` | `{ok,wiped}` 删除所有已存储的登录信息：目标密码、默认口令、rclone 远端、Telegram 会话和设备加密密钥。目标、任务和备份保留。 |
| `reset-data` | `{config?,backups?}` | `{ok,reset}` 重新开始，且无法撤销（WebUI 会要求明确确认）。它只删除模块自身的状态、凭据和本地备份文件夹。它绝不会触碰云端远端中存储的内容。`backups:true` 删除本地备份文件夹。`config:true` 删除本模块的配置、目标、任务、密钥和凭据，包括保存在本设备上的 rclone 远端登录信息和 Telegram 会话。`reset` 说明清除了什么 |
| `pass-set-global` | `{password}` | `{ok,set}` 存储（或在 `password` 为空时清除）全局默认备份口令，仅 root 且只写，该值绝不返回，`set` 告知现在是否已存储口令 |
| `pass-set-app` | `{package,password}` | `{ok,set}` 存储或清除按应用的默认口令（`password` 为空则清除），当未给出显式口令时用于该软件包 |
| `pass-status` | `{package?}` | `{ok,global,app}` 是否已存储全局默认口令，以及当给出 `package` 时该应用是否有自己的口令，仅为布尔值，绝不返回口令本身 |
| `log-prune` | `{}` | `{ok,pruned}` 修剪早已完成的操作日志，限制审计记录，并清除过时图标（由启动服务调用）。 |
| `sanitize` | `{}` | `{ok,sanitized}` 在每个 Android 用户下重新确立备份文件夹的可见性 (0755)，使文件管理器能够打开那些被原始 root 副本或 v1.03.2 之前的备份遗留为仅所有者可访问的文件夹，并让这些文件夹不出现在图库中。 |
| `boot-sweep` | `{}` | `{ok,reaped}` 回收被中断或被强制终止的备份所遗留的残余（由启动服务调用），失败或被取消的备份已由其自身的 worker 清理。 |
| `sysrestore-sweep` / `keystore-vault-apply` | 无 | 启动钩子，不供智能体调用：前者应用待处理的“以系统应用恢复”的数据，后者换入由 `keystore-restore` 装配的 KeyStore 保险库 |

> 系统应用挂载位于共享的舰队模块 `/data/adb/modules/vdsysmount` 中（一个中立的载荷模块，由最先挂载的任一 VD 模块按字节完全相同地播种）。每个挂载的来源保存在 `vdsysmount/.vdmeta/<sub>/<pkg>` 下（在被覆盖的 `system/` 树之外），一旦没有挂载剩余，模块就会自毁，由任一工具触发。

### `progress` 字段

轮询 `progress` 会返回该操作实时的 `progress-<opid>.json`。以下是**基本字段**（操作完成后会去掉 `item`）：

| 字段 | 类型 | 含义 |
|-------|------|---------|
| `opid` | string | 操作 id |
| `percent` | int | 0-100 的完成度 |
| `phase` | string | 当前阶段标签 |
| `item` | string | 当前正在处理的 item 类型 |
| `done` | bool | 在终端写入（finish / dry-run / restore-test）时为 true |

终端写入还会加上 `ok`（bool）、`code`（成功时为 `ERR_NONE`），有时还有 `warn`。
运行中的操作还可能携带以下**可选**（optional）的实时字段。未知时它们缺失或为空，并且在**终端写入时被省略**（已完成的批处理会保留 `n` 和 `of`）：

| 字段 | 类型 | 含义 |
|-------|------|---------|
| `rate` | string | 传输速度，例如 `"4.2 MiB/s"`（空 = 未知） |
| `eta` | string | 预计剩余时间，例如 `"1m12s"`（空 = 未知） |
| `n` | int | 当前 item 索引（0 = 未知） |
| `of` | int | item 总数（0 = 未知） |
| `cur` | string | 当前 item 名称（空 = 无） |

rclone 传输会填充 `rate`/`eta`（percent 来自 rclone），本地 Full 备份会填充 `n`/`of`/`cur`，批处理则用自己的估算值填充 `eta`。阶段标签包括校验和封印阶段 **`verified`**，以及对于云端传输的 **`transfer`** 和 **`mirror <item>`**。

### `backup` 参数

```json
{
  "package": "com.example.app",
  "user": 0,
  "mode": "full",                 // full | snapshot | mirror | differential
  "compression": "zstd:10",       // none | lz4 | zstd[:N] | gzip
  "items": ["apk","data","data_de","obb","external","media"],
  "encrypt_data": false,
  "encrypt_apk": false,
  "password": "...",              // encrypt_data 或 encrypt_apk 为 true 时需要，
                                  // 除非已存储默认口令
  "dest": "local",                // local | <目标 id>
  "verify": true,                 // 重新哈希每个归档并与 manifest 比对（Full 默认开启）
  "dry_run": false,               // true = 只报告大小估算，不写入任何内容
  "ssaid": false,                 // 选用，见下文
  "netpolicy": false,             // 选用，按应用的网络策略
  "manual": false                 // true = 单次交互式备份，保留这些确切的项目。
                                  // 省略/false 时，在批量、自动和计划运行中由
                                  // config.app_items（按应用的项目映射）覆盖此集合
}
```

在没有口令且未存储默认口令的情况下请求加密，会以 `ERR_CRYPTO_PASS` 失败。不会以明文写入任何内容：无法加密的模式会以
`ERR_MIRROR_ENC` 或 `ERR_DIFF_ENC` 拒绝该任务。

`restore`/`import` 接收 `{ref}`（备份目录 / 扫描 ref）。`restore` 还接受：`"items"`（要恢复的
备份项目类型的子集，省略则全部恢复，空列表会以 `ERR_RESTORE` 被拒绝）、`"test": true`（提取到临时目录
并验证，而不触碰正在运行的应用）、用于加密备份的 `"password"`、`"ssaid"` 和 `"netpolicy"`（均为选用），以及
安装来源选项 `"spoof_installer"`（默认取自配置，在安装时把安装器设置为 Play Store）和
`"deep_spoof": true`（高级选用项，还会通过编辑软件包数据库来伪造发起方软件包和软件包来源，重启后
生效）、`"as_system": true`（将备份的 APK 挂载为系统应用，而不是安装它们。应用会在下次重启时成为
系统应用，届时一个 boot hook 会把备份的数据作为仅数据（data-only）恢复来应用。加密数据不会被延后，
而是在重启后手动恢复）和 `"data_only": true`（仅把数据恢复到一个已存在的应用，由该 boot hook 使用）。
`sysrestore-sweep` 就是那个 boot hook 本身（开机时从 service.sh 运行，一旦应用拥有 uid，就应用每个
待处理的“以系统应用恢复”）。`import` 接收 `"from": "neo" | "databackup"`，对于加密的 Neo 备份还接收 `"password"`。

快照或镜像按目标和软件包恢复，不需要 `ref`：发送
`{"mode":"snapshot","dest":"<id>","package":"com.example.app","snapshot":"<id>"}`（省略 `snapshot`
则使用该软件包的最新快照）或 `{"mode":"mirror","dest":"<id>","package":"com.example.app"}`，如果不是
所有者，再加上 `"user"`。镜像同样遵循 `"items"`。在共享目标上，每个 Android 用户都有各自独立的应用 Mirror。
`"test": true` 仅用于带 `ref` 的备份，快照或镜像会以 `ERR_INVALID_ARGS` 拒绝它。
恢复会在做出第一处更改之前检查一切：空间不足时以 `ERR_RESTORE_SPACE` 失败，备份中没有任何所请求的
`items` 时以 `ERR_NO_ITEMS` 失败，这两种情况下应用都不会被触碰。

### `schedule-set` 参数

一个计划任务选择**一个**目标和一个**操作**：

```json
{
  "id": "nightly-games",
  "action": "backup",             // "backup"（默认） | "restore"
  "package": "com.example.app",   // 单个应用   (或)
  "packages": ["com.a","com.b"],  // 一组应用   (或)
  "all": true,                    // 用户安装的所有应用，减去排除应用列表
  "user": 0,                      // 要备份的一个 Android 用户（默认 0，即所有者）
  "users": "all",                 // 或多个用户："all"（运行时存在的每个用户） | [0, 10]
  "cron": "daily",                // hourly | daily | weekly
  "at": "02:30",                  // HH:MM
  "mode": "full",
  "dest": "local",
  "keep": 5,
  "items": ["apk","data"],
  "require_wifi": false,          // 门控：仅在 Wi-Fi 下运行
  "require_charging": false,      // 门控：仅在充电时运行
  "min_battery": 0,               // 门控：仅在此电量 % 及以上时运行 (0-100)
  "days": [1,2,3,4,5]             // 门控：仅在这些星期几运行 (0=周日)
}
```

为目标恰好提供 `package`、`packages` 或 `all` 三者**之一**。一个 `backup` 任务保留通常的 `mode`/`dest`/`keep`/`items`（省略 `items` 表示全部）。在配置映射 `app_items` 中有自己集合的应用会改用该集合。`keep` 只修剪内部存储库，因此只存在于其他本地目标或远端上的副本不会被修剪。一个 `restore` 任务（`action: "restore"`）会恢复每个目标应用的**最近**备份（或一个明确的 `ref`），并在**每次运行时覆盖应用的当前数据**。这是有意为之且需主动选择的，所以只在用户直接请求时才进行设置。

“最近”的备份会在内部存储库和已配置的本地目标中查找，并且只在该任务所针对用户的备份中查找。启用加密时，`mirror` 任务会以 `ERR_MIRROR_ENC` 被拒绝，除非它带有 `encrypt_data: false` 和 `encrypt_apk: false`，因为 Mirror 是未加密的文件。`schedule-list` 会用 `blocked` 标记将被拒绝的已保存任务。

用 `user`（单个 Android 用户 id，默认 0，即所有者）或 `users` 来指定用户目标：一个 id 数组，或字符串 `"all"` 以覆盖运行时存在的每个用户，这样之后添加的工作资料仍会被备份。该任务为每个用户运行一次备份。两个字段都不提供时，它使用所有者（用户 0）。

### 调度器门控

一个计划任务可以携带**可选的门控条件**（gate conditions）。当一个到期任务的门控未被满足时，该任务会**被跳过，并在下一个 tick 重试，而不推进其调度**（其 `last_run` 不会被打上时间戳，因此一旦条件满足它就会立即触发）：

| 字段 | 类型 | 门控 |
|-------|------|------|
| `require_wifi` | bool | 仅在 Wi-Fi 下运行 |
| `require_charging` | bool | 仅在充电时运行 |
| `min_battery` | int (0-100) | 仅在此电量水平及以上时运行 |
| `days` | array of int (0-6, 0=周日) | 仅在这些星期几运行 |

在这些之上，还会始终应用一项最小的**热安全**（thermal safety）检查：当设备温度危险过高时，计划的操作会被跳过。每一次门控跳过都会以 `wifi` / `charging` / `battery` / `days` / `thermal` 之一的 `reason`，作为 `op:"scheduler-gated"` 写入 audit trail。

### 批处理可靠性

批处理（带 `packages` 的 `backup-batch`、带 `refs` 的 `restore-batch`）在各自的子 shell 中运行每个应用，因此一个应用无法破坏其余应用：

- **`batch_app_timeout`**（配置，秒，默认 `1800`，`0` 表示禁用）：如果某个应用耗时超过此值，其进程树会被终止，记录为 `ERR_TIMEOUT`，然后批处理继续，这样一个卡住的应用永远不会冻结整个运行。
- **部分结果**：结束写入包含 `ok`、`of` 中的 `n`、说明失败原因的 `fails` 统计 `{code:count}`（例如 `{"ERR_NO_SPACE":24}`）、`failed`（`[{pkg,code}]`，哪些应用失败以及原因）、`skipped`（有意略过的数量，例如 root 管理器），以及 `free`（备份文件系统的剩余字节）。部分批处理为 `ERR_BATCH_PARTIAL`，绝不是无缘由的错误。
- **一次重试**：因暂时性原因（写入不完整、传输中断）而失败的应用，会再尝试一次，之后才计为失败。
- **热调度**（配置 `thermal_throttle`，默认开启）：在应用之间，当设备发热时 worker 会暂停以降温，并发出 `cooling` 进度阶段，这样长时间运行不会使设备过热。
- **运行前空间估算**（配置 `space_preflight`，默认开启）：在批量操作发送到本地目标之前，会汇总所选应用的未压缩应用数据大小，如果它已经超过目标的可用空间，批量操作会预先以 `ERR_NO_SPACE`（以及一个 `need` 字段）停止，而不是把磁盘填到一半。对于流式远程目标则跳过。

### 文件夹、云端和编辑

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

带 `paths` 的 `path-backup` 为每个文件夹创建一个备份，`keep` 会清理每个文件夹较旧的备份。`kind` 为 `files` 或 `adb` 的计划不接受应用，`files` 会以 `ERR_JOB_PATH` 拒绝 `/data/adb`。带 `cloud` 的 `restore-batch` 会下载每一项、恢复它并移除下载的副本。云端列表以 `kind` `path` 或 `adb` 以及空的 `package` 显示文件夹和 `/data/adb` 的备份。`snapshot-delete` 接受 `snapshot-list` 给出的完整 `sid`，空间无法释放时以 `WARN_SNAPSHOT_SPACE` 警告。`remote-info` 从不返回密码，`edit` 只更改你发送的参数。

设置配置键 `cloud_keep=true` 后，`keep` 还会删除云端或快照仓库中较旧的副本。它只统计本设备发送的副本，当有内容无法删除时以 `WARN_CLOUD_KEEP` 结束。

### `remote-add` 参数

云端目标是一个指定某个 `rclone` 远端的 `type:"rclone"` 目标，请先用 `remote-add` 创建该远端。
`backend` 可以是**任意 rclone 后端**：没有白名单。`remote-add` 接受任意后端名称（`dropbox`、
`onedrive`、`box`、`pcloud`、`mega`、`b2`、`s3`、`sftp`、`smb`、`webdav`、`ftp`、`drive` 以及
rclone 支持的另外约 70 个），而 `params` 会作为 `key=value` 对直接传递给 `rclone` 配置。
密码字段以混淆形式存储，绝不以明文保存。常见后端及其 `params`：

```
sftp   : host, port, user, pass           smb  : host, port, user, pass
ftp    : host, port, user, pass           webdav: url, vendor, user, pass
s3     : provider, access_key_id, secret_access_key, endpoint, region
drive  : token, scope                     (token = output of `rclone authorize "drive"`)
```

**设备端 OAuth（无需 PC）。** 需要通过浏览器登录的后端（Google Drive、Dropbox、OneDrive、Box、
pCloud）无需桌面电脑，也无需手动粘贴 token。用 `{backend}` 调用 `remote-authorize`：引擎会针对
一个本地回调服务器（`127.0.0.1:53682`）运行 `rclone authorize <backend>`，并通过 Android VIEW
intent 将手机自己的浏览器打开到提供商的同意页面，返回 `{ok:true,url}`（或
`{ok:false,code:"ERR_AUTHORIZE"}`）。轮询 `remote-authorize-poll`（`{}`）：等待时返回
`{ok:true,done:false,url}`，用户批准后返回 `{ok:true,done:true,token}`，请将该 `token` 传给
`remote-add`。`remote-authorize-cancel`（`{}`）会停止一个待处理的授权（`{ok:true,cancelled:true}`）。
从任意电脑手动粘贴 `rclone authorize "<backend>"` 的输出仍作为后备方式受支持。

Google Drive 有两条路径：这个 `drive` 远端，或者选用的配套应用。rclone 正在停用其共用的 OAuth 客户端，因此请使用用户自己的客户端：把 `client_id` 和 `client_secret` 传给 `remote-authorize`，并在 `remote-add` 的 `params` 中连同 token 一起传入这两个值。token 只能与申请它的客户端一起使用。两者最终都成为普通的目标。

### 网络策略

config 字段 `network_policy` 控制云端传输可使用哪种连接：`any`（默认）、`wifi`、`mobile` 或 `off`（完全不进行
云端传输）。用 `config-set` 设置。当其值为 `wifi` 或 `mobile` 时，每一次云端传输（Full 的 `rclone`/Drive
上传、Mirror 同步、远端 `restic` 快照备份/恢复、Mirror 恢复）都会先检查当前使用的传输方式，
若不匹配则以 `ERR_NET_POLICY` 中止，对手动和计划任务均适用。值为 `off` 时，它们全部以该代码中止。
本地目标从不受此限制。

### 云端完整性与配额

- **校验和封印（rclone，Full 模式）。** 成功复制到 `rclone` 远端之后，在 `verify` 开启时，引擎会运行一次远端校验和检查（`rclone check`），不匹配会使该操作以 `ERR_VERIFY` 失败。与本地侧没有共同哈希的后端会被跳过（不算失败）。
- **配额检查（云端，Full 模式）。** 在向 `rclone` 远端进行 Full 模式上传之前，引擎会查询远端的可用空间（`rclone about --json`），若备份放不下则以 `ERR_QUOTA` 拒绝。不报告配额信息的远端会被跳过。Mirror 模式是增量同步，因此豁免。

### 云端二进制文件（`lite` 版本）

`full` 版本捆绑了全部二进制文件，从不需要联网。`lite` 版本省略了两个最大的 `rclone` 和 `restic`，
并在你第一次执行云端或快照操作时按需获取它们。`cloud-status` 报告它们是否已就位、此版本能否获取
它们，以及下载大小（字节）。`cloud-fetch` 以**分离**（detached）方式运行（用它的 `opid` 轮询
`progress`）：它下载按架构划分的 `rclone`+`restic` 附加包，对照烧录在模块中的 SHA-256 进行校验，
并将其安装到运行时缓存。其进度阶段为 `downloading`、`verifying` 和 `installing`，最终代码在成功
时为 `ERR_NONE`，失败时为 `ERR_FETCH`（下载失败）/ `ERR_FETCH_VERIFY`（校验和不匹配，已丢弃）。
在 `full` 版本上它是多余的。在 `lite` 版本上，当二进制文件尚未就位时，对云端或快照目标的
`backup`/`restore` 会以 `ERR_CLOUD_FETCHABLE` 失败，客户端应提示运行 `cloud-fetch`，然后重试。

### 特殊备份类别

`special-categories` 报告某设备拥有哪些系统级类别，`special-backup` 捕获你在 `categories` 中传入的
类别，`special-restore` 则重新应用它们。类别如下：

| 类别 | 它是什么 | 恢复语义 |
|------|----------|----------|
| `messages` | SMS/MMS | 通过 provider 替换（清除 + 提取） |
| `rcs` | RCS 聊天 (Google Messages，`bugle_db`)，也可移植导出为 `rcs.json` | 替换应用数据（清除 + 解压），同一设备 |
| `contacts` | 联系人和通话记录 | 通过 provider 替换（清除 + 提取） |
| `wifi` | 已保存的 Wi-Fi 网络 | 通过 provider 替换（清除 + 提取） |
| `bluetooth` | 蓝牙配对 | 通过 provider 替换（清除 + 提取） |
| `calendar` | 日历 provider（`com.android.providers.calendar`，应用 + 数据），还会可移植地导出到 `calendar.json` | 通过 provider 替换（清除 + 提取） |
| `wallpaper` | 主屏和锁屏壁纸以及 `wallpaper_info.xml`，以原始（二进制）形式存储 | 文件被替换 |
| `dns` | 从设置读取的私有 DNS 模式和指定符 | 幂等的 `settings put` |
| `system_settings` | system/global/secure 设置的完整转储 | **选用**，幂等的 `settings put`，覆盖设备设置 |

**`system_settings` 严格为选用，且在恢复时具有破坏性。** 与 `ssaid` 一样，它在恢复时会覆盖设备全局
设置，因此被置于用户明确同意之后，并写入审计轨迹。仅列出该类别还不够：备份和恢复时，调用都必须同时带上 `"system_settings": true`，否则会跳过它。绝不要默认选择它，仅在用户直接、审慎地提出请求时
才选择。属于设备本身的内容绝不会被写入：设备标识、USB 调试、应用验证程序和初始设置状态。

### 独立路径备份

`path-backup` / `path-restore` 在按应用模型之外，备份和恢复共享存储上或 `/data` 下的**任意绝对路径**
（一个文件夹或单个文件）。归档以 VDBackup 自有格式写为 `tar.zst` 加一个 `manifest.json`（经 SHA-256
密封，加密时附带 RECOVERY 套件），存于 backups 目录下的 `.paths/` 中。

```json
// path-backup
{ "path": "/sdcard/DCIM/Camera", "compression": "zstd:10",
  "encrypt_data": true, "password": "..." }
// path-restore
{ "ref": "<.paths ref>", "confirm": true, "password": "..." }
```

- 源路径必须是**绝对的**，且位于允许的根之一下：`/storage/emulated`、`/data/media`、`/sdcard`、
  `/data`，或已挂载的 SD 卡或 USB 驱动器（`/storage/<id>`、`/mnt/media_rw/<id>`）。不存在的路径会以
  `ERR_NO_PATH` 失败，位于允许的根之外、或包含 `..` 的路径会以 `ERR_BAD_PATH` 失败。
- `path-restore` 写回原始位置，因此具有破坏性并要求 `"confirm": true`，这是一道高摩擦的关卡，就像
  `special-restore`。不是有效路径备份的 `ref` 会以 `ERR_BAD_REF` 失败。
- 当调用或配置中的 `encrypt_data` 为 true，或调用只发送了 `password` 时，**加密**处于开启状态。口令为
  `password`，或已存储的默认口令。两者都没有时，备份以 `ERR_CRYPTO_PASS` 失败，绝不会以明文写入。
- 两者都以 **detached** 方式运行，用返回的 `opid` 轮询 `progress`。

### /data/adb 文件系统备份

`adb-backup` / `adb-restore` 备份并恢复 /data/adb 下的 root 环境（模块及其数据和配置），由惰性树
选择器驱动（`adb-list` 一次一层，`adb-du` 按需给出某个文件夹的大小）。

- 两端均可全部或选择性：省略 `paths` 表示全部，或传入所选子路径（相对于 /data/adb），恢复取相同的
  `paths`。
- **每文件保真：** 归档保留每个文件的 SELinux 上下文、属主和 xattrs，恢复依赖于此，它绝不施加一刀切
  的 `chcon`，那会抹平 /data/adb 异构的上下文并破坏 root。`adb-restore` 在实时树之上解压，它绝不清空它。
- **可逆：** 在覆盖任何东西之前，`adb-restore` 会把它将要覆盖的那些路径（以同样的每文件保真）精确地创建一份
  回滚快照到 /data/adb 之外的 `.adb_rollback/`，并且绝不自动删除，因此这次恢复可以撤销，而如果无法创建
  该快照，它会中止，而不是不可恢复地覆盖。如果备份已加密，回滚快照也会用相同的口令加密。
- 自引用：备份自身的输出和模块的 staging 被排除，因此备份绝不包含自身。
- `adb-index` 返回某个备份存储的文件清单，以便恢复能展示其树，UI 选择完全通过 `paths` 表达（完全勾选
  的文件夹是一个路径，部分勾选的则下降到其已勾选的子项，因此无需 exclude 列表）。
- `adb-restore` 需要 `"confirm": true`（高摩擦关卡），两者均以 detached 方式运行，轮询 `progress`。

### `keystore-*`（KeyStore 保险库）

应用把机密（登录、令牌）放在 Android KeyStore 密钥之后，而这些密钥位于应用的数据目录之外。加密的完整备份和快照会携带应用的密钥和账号（项目类型 `login`，用配置键 `app_logins=false` 关闭），恢复会把它们放回并逐个试用每个密钥。保险库面向整个设备：在软件后端（TEESimulator、OhMyKeymint、TrickyStore）上，`keystore-backup` 将 `/data/misc/keystore` + 当前活动后端的加密材料作为一个整体做快照，而 `keystore-restore` 把它们放回**同一个**后端。

- **始终加密：** 保险库是原始密钥材料，因此 `keystore-backup` 在没有口令时会拒绝，并用 age 加密。
- **后端关卡：** 当当前后端（见 `keystore-info`）与备份时记录的后端不同时，`keystore-restore` 以 `ERR_KS_BACKEND_MISMATCH` 拒绝，因为密钥在不同的 KeyMint 根下将无法解密。
- **屏幕锁：** keystore 还保存着屏幕锁背后的密钥。只有当该密钥在保险库和设备上相同时，才会进行整体替换，调用时检查一次，启动时再检查一次。
- **可逆 + 启动时应用：** 在任何更改之前，它把当前 keystore 快照到 `.keystore_rollback/`（绝不自动删除），验证已暂存的数据库能打开（`PRAGMA integrity_check`），并装配一个由 `post-fs-data.sh` 在下次启动时、在 keystore2 打开数据库之前应用的替换（在运行中覆盖它会损坏它）。该操作以 `WARN_KS_REBOOT` 结束。重启以应用。如果备份已加密，回滚快照也会用相同的口令加密。
- **主动保护副本：** `keystore-safeguard`（由 `service.sh` 在启动时运行，通过配置 `keystore_safeguard=false` 退出）保留一个本地的、仅 root 的、保留最近 N 个的已知良好快照，按 sha 去重，这样在 VDBackup 之外犯的错误（切换后端）可以通过 `keystore-safeguard-restore` 撤销，而无需事先做过手动的保险库备份。与 `ssaid`/`packages.xml` 的 `.bak` 安全副本相同的原则，`xml_edit` 已在每次系统 XML 编辑之前写入它们。

### `update-check`

`update-check` 报告是否已发布模块的更新版本，以便智能体（或 WebUI）可以展示它。它是一个
**立即返回的读取 verb**：它**不是** detached 的，因此没有 `opid` 可供轮询。WebUI 会从 **检查更新** 调用它，
也会在打开时自行调用，每小时最多一次。它用捆绑的 `curl`（失败时改用 `rclone`）通过 root 侧的 HTTP 请求
获取模块已发布的更新清单（`module.prop` 中的 `updateJson` URL），这在 WebView 之外运行，因此不受 WebUI 的
CSP 约束，并将已发布的 `versionCode` 与已安装的进行比较。唯一的参数是可选的 `timeout`，以秒为单位（默认 20）。

成功时返回：

| 字段 | 类型 | 含义 |
|------|------|------|
| `ok` | bool | `true` |
| `current_version` | string | 已安装的 versionName |
| `current_code` | int | 已安装的 versionCode |
| `latest_version` | string | 已发布的 versionName |
| `latest_code` | int | 已发布的 versionCode |
| `update_available` | bool | 当 `latest_code` 大于 `current_code` 时为 `true` |
| `zipUrl` | string | 已发布 zip 的 URL |
| `changelog` | string | 已发布 changelog 的 URL |
| `notes` | string | 发布说明 |

如果没有 `updateJson` URL、网络请求失败，或清单无法解析，它会返回
`{"ok":false,"code":"ERR_UPDATE_CHECK"}`。

`update-check` 只**报告**可用性和发布说明。更新本身由模块自带的更新器（**更新** 标签页）执行，或由你的
root 管理器（KernelSU / APatch / Magisk）通过模块的 `updateJson` 执行，绝不由此 verb 执行。

## 你的智能体必须遵守的安全护栏

- **`ssaid` 严格为选用（默认关闭）。** 它通过改写一个系统文件来备份/恢复设备
  ANDROID_ID，恢复仅在重启后生效，并且为便于回滚，总会先保存原文件。只有在用户直接、
  审慎地提出请求时才发送 `"ssaid": true`，绝不要默认发送。
- **变更性操作（restore、delete、import）具有破坏性**，并会记录到本地审计轨迹
  （`logs/audit.jsonl`）。恢复是忠实的（wipe-then-extract），会把应用恢复到备份所捕获的确切
  状态。调用它们之前请先确认意图。
- **`system_settings` 是选用的且具有破坏性，与 `ssaid` 完全一样。** 恢复它会覆盖设备全局设置，因此
  仅在用户直接请求时才发送它，它由明确同意把关，并记录到审计轨迹中。
- **恢复是幂等的。** 原始 provider 恢复（messages/contacts/wifi/bluetooth/calendar）是**替换**而非
  合并，provider 数据被清除，归档在其上提取，因此重新恢复同一个备份不会产生重复行。`dns` 和
  `system_settings` 以幂等的 `settings put` 重新应用。
- **归档提取受到防路径遍历保护。** 恢复以 root 运行，因此每个归档（restore、import、special-restore、
  path-restore）都会在提取之前、并在它所替换的数据被清除之前接受检查：其成员使用绝对路径或包含 `..` 的归档
  会以 `ERR_UNSAFE_ARCHIVE` 被拒绝。被篡改的归档永远无法逃出其目标目录。
- **绝不要削弱**保留项（SELinux/uid/gid/modes/xattr）或 APK 规则（APK 始终压缩，除非设置了
  `encrypt_apk`，否则绝不加密）。
- 把 JSON 输出当作真实来源，检查 `ok`/`code`，轮询 `progress`，并把 `ERR_*` 代码呈现出来，
  而不是靠猜测。

内部实现请参见 [ARCHITECTURE.md](ARCHITECTURE.md) 和
[FILE-STRUCTURE.md](FILE-STRUCTURE.md)。

<!-- doc-footer -->

---

> _本文档由 Claude (Anthropic) 生成，并由 VD171 维护。欢迎修正和改进，请参阅 [CONTRIBUTING.md](CONTRIBUTING.md)。_
