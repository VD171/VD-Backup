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

> **Languages:** [English](../FILE-STRUCTURE.md) · [العربية](../ar/FILE-STRUCTURE.md) · [Čeština](../cs/FILE-STRUCTURE.md) · [Deutsch](../de/FILE-STRUCTURE.md) · [Español](../es/FILE-STRUCTURE.md) · [فارسی](../fa/FILE-STRUCTURE.md) · [Français](../fr/FILE-STRUCTURE.md) · [हिन्दी](../hi/FILE-STRUCTURE.md) · [Bahasa Indonesia](../id/FILE-STRUCTURE.md) · [Italiano](../it/FILE-STRUCTURE.md) · [日本語](../ja/FILE-STRUCTURE.md) · [한국어](../ko/FILE-STRUCTURE.md) · [Nederlands](../nl/FILE-STRUCTURE.md) · [Polski](../pl/FILE-STRUCTURE.md) · [Português](../pt/FILE-STRUCTURE.md) · [Русский](../ru/FILE-STRUCTURE.md) · [Svenska](../sv/FILE-STRUCTURE.md) · [ไทย](../th/FILE-STRUCTURE.md) · [Türkçe](../tr/FILE-STRUCTURE.md) · [Українська](../uk/FILE-STRUCTURE.md) · [Tiếng Việt](../vi/FILE-STRUCTURE.md) · 中文

---

# 文件结构

一份带注释的仓库地图，让你知道从哪里开始。

```
VD-Backup/
├── module/                         # 可刷入的模块（这就是 zip 根目录）
│   ├── module.prop                 # id、名称、版本（v1.29, v1.29.1...）、versionCode、作者
│   ├── customize.sh                # 安装：守卫检查、初始化配置、设置权限
│   ├── service.sh                  # 启动钩子：等待启动，然后启动调度器
│   ├── post-fs-data.sh             # 早期启动钩子：应用已暂存的 KeyStore 保险库恢复 (+ SSAID)
│   ├── uninstall.sh                # 保留用户数据，仅移除临时状态
│   ├── sepolicy.rule               # SELinux 规则（目前尚不需要）
│   ├── update.json                 # 应用内更新器清单
│   ├── update-*.json               # 同样的清单，每个版本一份
│   ├── vdlu/                       # VDLiveUpdate 引擎、其默认配置和签名验证器
│   ├── .vd/sha256-gate.sh          # 刷入时对随附文件进行完整性检查
│   ├── scripts/                    # shell 后端（分发器 + 分离的引擎）
│   │   ├── common.sh               # 共享后端 SSOT，由 helper + worker 引入
│   │   ├── helper.sh               # WebUI 命令分发器（verb -> JSON）
│   │   ├── login.sh                # 应用的 KeyStore 密钥和账户，保险库的屏幕锁检查
│   │   └── worker.sh               # 分离的备份/恢复引擎（关闭 UI 后仍继续运行）
│   ├── META-INF/.../update-binary  # 标准安装器桩（Magisk/KernelSU/APatch）
│   ├── bin/<abi>/                  # 按 ABI 分的静态二进制文件（tar, zstd, rclone, ...）
│   │   ├── arm64-v8a/  armeabi-v7a/  x86/  x86_64/
│   ├── etc/                        # notify.sh, curl-ca.sh, authorize-landing.html (OAuth), RECOVERY.md, vdbackup_helper.dex, companion.apk
│   └── webroot/                    # WebUI
│       ├── index.html              # 布局（标签页：应用、备份、目标、设置、计划、更新、关于）
│       ├── ns.js                   # WebUI namespace prime（最先加载）
│       ├── boot.js                 # <head> 中的 anti-FOUC 主题/缩放 prime
│       ├── shell.js                # 共享 shell：主题、界面缩放、强调色、语言标签
│       ├── scripts.js              # 应用逻辑 + root 桥接（execCommand/helper）
│       ├── i18n.js                 # 翻译引擎（I18N.t / apply / init / set）
│       ├── cs-dropdown.js          # 带主题的自定义下拉框（共享组件）
│       ├── cs-dropdown.css         # 带主题的自定义下拉框，样式
│       ├── vdlu.js                 # VDLiveUpdate 的 WebUI 面板（增量自我更新）
│       ├── vdlu.css                # VDLiveUpdate 面板样式
│       ├── vdlu-i18n/              # VDLiveUpdate 面板的翻译，按语言
│       ├── theme.css               # 共享主题 tokens + 3 种状态（浅色 / 深色 / auto）+ 缩放
│       ├── fonts.css               # 自托管的 Poppins + Roboto Mono @font-face
│       ├── styles.css              # VDBackup 专属样式（调色板 + 来自 theme.css 的 body 基础）
│       ├── config.json             # WebUI 清单（标题、图标、严格的 CSP）
│       ├── assets/                 # logo-icon.svg, logo-wordmark.svg, logo-wordmark.png
│       ├── fonts/                  # Poppins + Roboto Mono woff2
│       └── lang/                   # en.js (fallback) + en.json + 另外 21 个 <code>.json
├── companion/                      # 可选的 Google Drive 配套应用（Gradle/Kotlin）
├── dex/                            # 框架辅助程序源代码（Java）+ 构建脚本
├── README.md + README.<code>.md    # 英语 + 21 种标准语言
├── CHANGELOG.md                    # 仅英语
├── CONTRIBUTING.md                 # 如何贡献
├── CODE_OF_CONDUCT.md              # 贡献者行为准则
├── SECURITY.md                     # 安全策略 + 如何报告
├── LICENSE                         # GNU AGPL-3.0-or-later
├── NOTICE.md                       # 第三方声明
├── module.yaml                     # 模块目录元数据
├── docs/                           # 所有公开文档（在下方展开）
├── tools/screenshots/              # 开发用 harness：渲染 WebUI -> docs/screenshots（不随包发布）
└── .github/
    ├── workflows/ci.yml            # 每次 push 和 PR 时执行 build/完整性检查
    ├── workflows/VD-Backup.yml     # 手动发布（workflow_dispatch）
    ├── workflows/bin-refresh.yml   # 每周检查：捆绑的工具有变化时发布补丁版本
    ├── workflows/wiki-sync.yml     # 将 docs/ 镜像到 wiki
    ├── workflows/refresh-release-notes.yml  # 重新发布某个发布的说明（bot，不重新构建）
    ├── bin-versions.lock           # 上次构建所捆绑工具的版本
    ├── scripts/version.sh          # 版本号提升（v1.29 -> v1.30 ...）+ update.json
    ├── scripts/build_bin.sh        # 构建按 ABI 分的静态二进制文件
    ├── scripts/package-variants.sh # 打包六个发布 zip
    ├── scripts/gen_wiki.sh         # 从 docs/ 生成 wiki 页面
    ├── scripts/provenance-check.sh # 发布前检查二进制文件清单
    ├── scripts/*-lint.sh           # 由 CI 运行的守卫检查（无障碍、工作流、暂存）
    ├── scripts/release-notes-body.sh  # 发布正文：changelog + @Priv8_VD 横幅
    ├── ISSUE_TEMPLATE/             # bug / 功能 模板
    └── PULL_REQUEST_TEMPLATE.md
```

## 从哪里开始

- **WebUI/UX 或翻译：** `module/webroot/`（以及 `lang/`）。
- **备份/恢复逻辑：** `module/scripts/helper.sh` 和 `module/scripts/worker.sh`。
- **打包/CI：** `.github/`。

## 文档 (docs/)

```
docs/                               # 所有公开文档
├── USER-GUIDE.md                   # 最终用户指南
├── ARCHITECTURE.md                 # VDBackup 的内部工作原理
├── FILE-STRUCTURE.md               # 本文件
├── BINARIES.md                     # 捆绑的二进制文件：来源、版本、sha256
├── AI-AGENTS.md                    # 给在该 repo 上工作的 AI 代理的说明
├── <code>/                         # 21 种翻译（ar cs de es fa fr hi id it ja ko nl pl pt ru sv th tr uk vi zh）
│   ├── USER-GUIDE.md  ARCHITECTURE.md  FILE-STRUCTURE.md  BINARIES.md  AI-AGENTS.md
│   ├── SECURITY.md  CODE_OF_CONDUCT.md  CONTRIBUTING.md
│   └── RECOVERY.md  bug_report.md  feature_request.md  PULL_REQUEST_TEMPLATE.md
├── _tree-comments/                 # 此目录树注释的翻译，按语言
└── screenshots/<code>/             # 生成的 WebUI 截图，按语言
```

<!-- doc-footer -->

---

> _本文档由 Claude (Anthropic) 生成，并由 VD171 维护。欢迎修正和改进，请参阅 [CONTRIBUTING.md](CONTRIBUTING.md)。_
