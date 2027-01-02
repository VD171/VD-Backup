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

> **Languages:** [English](../BINARIES.md) · [العربية](../ar/BINARIES.md) · [Čeština](../cs/BINARIES.md) · [Deutsch](../de/BINARIES.md) · [Español](../es/BINARIES.md) · [فارسی](../fa/BINARIES.md) · [Français](../fr/BINARIES.md) · [हिन्दी](../hi/BINARIES.md) · [Bahasa Indonesia](../id/BINARIES.md) · [Italiano](../it/BINARIES.md) · [日本語](../ja/BINARIES.md) · [한국어](../ko/BINARIES.md) · [Nederlands](../nl/BINARIES.md) · [Polski](../pl/BINARIES.md) · [Português](../pt/BINARIES.md) · [Русский](../ru/BINARIES.md) · [Svenska](../sv/BINARIES.md) · [ไทย](../th/BINARIES.md) · [Türkçe](../tr/BINARIES.md) · [Українська](../uk/BINARIES.md) · [Tiếng Việt](../vi/BINARIES.md) · 中文

---

# 捆绑的二进制文件：来历与审计

在 VDBackup 中，隐私和安全并非可选项。备份工具以 root 身份处理你最私密的数据，因此你必须能够
确切地看到其中捆绑了什么。本页记录了模块携带的每个预构建二进制文件和库、各自的来源，以及如何
验证没有任何不透明的东西被偷偷塞进来。

## 原则

- **没有不透明的东西。** 每个随附的二进制文件和库都可追溯到一个指定的、公开的上游，并记录了确切的
   版本和 SHA-256。没有任何二进制块在没有可供你核查的条目的情况下被捆绑。
- **从上游获取，绝不从设备获取。** 原生工具来自官方 Termux 软件包仓库（`packages.termux.dev/apt`
  上经过签名的 `.deb` 文件），绝不从某部手机上安装的 Termux 复制而来。如果缺少其中任何一个工具，构建就会
  停止。
  `lz4` 程序是例外，它由官方源代码编译而成。
- **可验证。** 每次构建都取用当前的上游软件包，并记录所使用的确切版本、地址和 SHA-256。只要上游仍提供
   该版本，重新获取这些记录的源，数值就会匹配。
- **审计记录随模块一同发布。** 它不仅存在于网站上，还随安装的模块一起，位于你的设备上，因此你
  可以离线审计。

## 捆绑了什么，来自何处

| 产物 | 来源 | 如何构建 |
|---|---|---|
| `bin/<abi>/` 原生工具（`tar`、`zstd`、`gzip`、`jq`、`rclone`、`restic`、`rsync`、`ssh`/`sftp`、`age`、`age-keygen`、`script`、`sqlite3`、`curl`、`openssl`）及其 `lib/` 依赖闭包 | 官方 **Termux** apt 仓库（`packages.termux.dev/apt`），官方 `.deb` 软件包 | `.github/scripts/build_bin.sh` 下载 `.deb` 文件及其传递依赖，解包，并只复制二进制文件以及每个文件所需的共享库 |
| `bin/<abi>/abx2xml`、`bin/<abi>/xml2abx`（ABX 转换器回退） | **rhythmcache/android-xml-converter** GitHub 发行版（`ABX_RELEASE`，静态 ELF） | 由 `build_bin.sh` 从固定的发行版下载 |
| `bin/<abi>/mtproto-store`（Telegram 对象存储 CLI） | **VictorGabriel7Dev/mtproto-store** GitHub 发行版（静态 Go 二进制文件，按 ABI 的资产） | 由 `build_bin.sh` 从最新发行版下载（当 API 不可达时使用固定的回退 `MTPROTO_FALLBACK`），并带有自己的 `PROVENANCE.json` 条目 |
| `bin/<abi>/lz4`（lz4 压缩工具） | **lz4/lz4** 官方源代码归档（<https://github.com/lz4/lz4>），1.12.0 版本，以 SHA-256 固定。程序采用 GPL-2.0-or-later 许可，其库采用 BSD-2-Clause 许可 | 在发布工作流中使用 Android NDK 从官方源代码编译，每个 ABI 一个可执行文件，并静态链接其自身的库，源代码 URL 和归档的 SHA-256 记录在 `PROVENANCE.json` 中 |
| `companion.apk`（可选的 Google Drive 配套应用） | **本仓库**，`companion/`（Gradle/Kotlin） | 由 CI 从源代码构建并用项目密钥签名，不是预构建的二进制块 |
| `vdbackup_helper.dex`（框架辅助程序） | **本仓库**，`dex/src/`（Java） | 由 CI 使用 `javac` + `d8` 从源代码编译 |

前三行是预构建的第三方二进制文件，后两者是从本仓库内的源代码构建的，可供阅读和重新构建。
`lz4` 一行是从官方源代码编译的第三方代码，不是预构建的二进制文件。

> **Full 版与 lite 版。** lite 版为保持小巧，仅省略 `rclone` 和 `restic`（两个最大的二进制文件），
> 并在你首次使用云端目标或快照模式时按需获取它们（通过 SHA-256 校验），`rsync` 和 `ssh`/`sftp`
> 仍然包含在内，上面列出的其他所有二进制文件也都存在。Full 版内置 `rclone`（云服务提供商）和 `restic`（快照），因此永不下载任何内容。

## 设备上的清单：`PROVENANCE.json`

`build_bin.sh` 为每个 ABI 写出一个 `bin/<abi>/PROVENANCE.json`。安装时模块只保留你设备的 ABI，
因此该文件会留在设备上的 `/data/adb/modules/vdbackup/bin/<abi>/PROVENANCE.json`。它记录：

- `sources`：每个上游 `.deb`（软件包、版本、完整 URL、`.deb` 的 SHA-256）以及 ABX 发行版
   （URL、归档的 SHA-256）。
   `lz4` 的源代码归档也会被记录（URL、归档的 SHA-256）。
- `files`：`bin/<abi>/` 下实际随附的每个文件（路径、大小、SHA-256）。

你可以在 WebUI（**关于** 标签页链接到它）中或通过代理 API 读取它：

```sh
sh /data/adb/modules/vdbackup/scripts/helper.sh provenance
```

## 如何验证（逐步）

1. **检查随附的文件。** 对设备上 `bin/<abi>/` 下的每个文件进行哈希，并与 `PROVENANCE.json` 中的
   `files[].sha256` 比较：
   ```sh
   cd /data/adb/modules/vdbackup/bin/<abi>
   sha256sum tar zstd jq rclone ... lib/*
   ```
2. **将文件与上游核对。** 对每个 `sources[]` 条目，从其 URL 下载所记录的 `.deb`，确认其 SHA-256 与
   `deb_sha256` 匹配，解包，并确认其中包含的二进制文件/库哈希为与随附相同的值。Termux 仓库中的
   `.deb` 文件本身由 Termux 经过签名的 apt 仓库提供。
   对于 `lz4`，条目指向源代码归档，因此请核对该归档的 SHA-256，并按第 3 步进行编译。
3. **从零重新构建。** 自己运行 `.github/scripts/build_bin.sh`（只需 `curl`、`ar`、`tar`、`xz`、
   `zstd`、`readelf`，以及用于编译 `lz4` 的 Android NDK），并将输出与随附的内容比较。自该发行版以来上游已升级到更新版本的文件会有所不同。
4. **配套应用与 dex。** 从源代码重新构建 `companion/` 和 `dex/`，配套应用的签名是项目密钥
   （SHA-256
   `F3:F8:2B:B9:2F:2C:69:A1:75:90:1D:40:BD:65:DD:A6:8F:2B:B5:88:69:77:F5:EA:8B:BA:AA:51:40:E5:25:2B`）。

## 报告

如果任何随附的文件与其记录的来源不匹配，请将其视为安全问题并报告（见 [SECURITY.md](SECURITY.md)）。
这正是此清单存在的目的所要暴露的那类差异。

<!-- doc-footer -->

---

> _本文档由 Claude (Anthropic) 生成，并由 VD171 维护。欢迎修正和改进，请参阅 [CONTRIBUTING.md](CONTRIBUTING.md)。_
