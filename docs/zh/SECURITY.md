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

> **Languages:** [English](../../SECURITY.md) · [العربية](../ar/SECURITY.md) · [Čeština](../cs/SECURITY.md) · [Deutsch](../de/SECURITY.md) · [Español](../es/SECURITY.md) · [فارسی](../fa/SECURITY.md) · [Français](../fr/SECURITY.md) · [हिन्दी](../hi/SECURITY.md) · [Bahasa Indonesia](../id/SECURITY.md) · [Italiano](../it/SECURITY.md) · [日本語](../ja/SECURITY.md) · [한국어](../ko/SECURITY.md) · [Nederlands](../nl/SECURITY.md) · [Polski](../pl/SECURITY.md) · [Português](../pt/SECURITY.md) · [Русский](../ru/SECURITY.md) · [Svenska](../sv/SECURITY.md) · [ไทย](../th/SECURITY.md) · [Türkçe](../tr/SECURITY.md) · [Українська](../uk/SECURITY.md) · [Tiếng Việt](../vi/SECURITY.md) · 中文

---

# 安全策略

VDBackup 以 root 身份运行，并处理你的数据，以及（可选的）你的凭据和
加密口令。我们认真对待安全。

## 报告漏洞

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

请包含清晰的描述，并尽可能附上复现步骤。我们会尽快回复，
并在你愿意的情况下署名致谢。

## 范围说明

- 已存储的凭据和口令是仅 root 可访问的文件，位于由 Android 加密的存储上。备份绝不
  与设备绑定的硬件密钥关联（因此它们保持可移植），这也意味着保护加密备份的正是
  口令。请选择一个强口令。
- 这些凭据存放在凭据加密存储（`/data/misc_ce`）中，重启后在首次解锁前保持锁定，因此与 `/data/adb` 不同，在该解锁之前绝不可读。模块更新会将旧副本永久移动到那里（在删除原件前逐一校验），并在重装之间保留。有一个例外：在 restic 仓库地址中输入的登录信息会随该目标一起保存在 `/data/adb` 下，因此对需要登录信息的仓库请相应加以保护。
- 本地备份目标本身必须在静态下保持加密：仅允许内部和可移动的用户存储，绝不允许 `/data/adb`、`/data/system` 或其他首次解锁前可读的路径，也不允许 `..` 穿越。可移动 SD/USB 在静态下完全不加密，因此会警告你（而非阻止）为其开启备份加密。
- 可选的 Google Drive 配套应用应始终用 [HMA-OSS](https://github.com/frknkrc44/HMA-OSS) 隐藏，以免它
  暴露 root 或已解锁的 bootloader。
- 恢复以 root 身份运行，因此每个归档都会在解压之前、并在它所替换的数据被清除之前接受检查：内容指向其
  目标之外的归档（绝对路径或 `..` 组件）会被拒绝。
- 每个预编译的二进制文件和库都可追溯到一个公共上游，并记录了其确切版本、地址和 SHA-256，且清单随设备
  一同提供，因此捆绑的有效负载可以被审计。参见 [BINARIES.md](BINARIES.md)。

<!-- doc-footer -->

---

> _本文档由 Claude (Anthropic) 生成，并由 VD171 维护。欢迎修正和改进，请参阅 [CONTRIBUTING.md](CONTRIBUTING.md)。_
