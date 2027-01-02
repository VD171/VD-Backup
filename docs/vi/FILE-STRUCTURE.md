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

> **Languages:** [English](../FILE-STRUCTURE.md) · [العربية](../ar/FILE-STRUCTURE.md) · [Čeština](../cs/FILE-STRUCTURE.md) · [Deutsch](../de/FILE-STRUCTURE.md) · [Español](../es/FILE-STRUCTURE.md) · [فارسی](../fa/FILE-STRUCTURE.md) · [Français](../fr/FILE-STRUCTURE.md) · [हिन्दी](../hi/FILE-STRUCTURE.md) · [Bahasa Indonesia](../id/FILE-STRUCTURE.md) · [Italiano](../it/FILE-STRUCTURE.md) · [日本語](../ja/FILE-STRUCTURE.md) · [한국어](../ko/FILE-STRUCTURE.md) · [Nederlands](../nl/FILE-STRUCTURE.md) · [Polski](../pl/FILE-STRUCTURE.md) · [Português](../pt/FILE-STRUCTURE.md) · [Русский](../ru/FILE-STRUCTURE.md) · [Svenska](../sv/FILE-STRUCTURE.md) · [ไทย](../th/FILE-STRUCTURE.md) · [Türkçe](../tr/FILE-STRUCTURE.md) · [Українська](../uk/FILE-STRUCTURE.md) · Tiếng Việt · [中文](../zh/FILE-STRUCTURE.md)

---

# Cấu trúc tập tin

Một bản đồ có chú thích của repository, để bạn biết nên bắt đầu từ đâu.

```
VD-Backup/
├── module/                         # mô-đun có thể flash (đây CHÍNH LÀ gốc zip)
│   ├── module.prop                 # id, tên, phiên bản (v1.29, v1.29.1...), versionCode, tác giả
│   ├── customize.sh                # cài đặt: bảo vệ, khởi tạo config, đặt quyền
│   ├── service.sh                  # hook khởi động: chờ khởi động, chạy bộ lập lịch
│   ├── post-fs-data.sh             # hook khởi động sớm: áp dụng một lần khôi phục kho KeyStore đã chuẩn bị (+ SSAID)
│   ├── uninstall.sh                # giữ dữ liệu người dùng, chỉ xóa trạng thái tạm thời
│   ├── sepolicy.rule               # quy tắc SELinux (chưa cần)
│   ├── update.json                 # manifest trình cập nhật trong ứng dụng
│   ├── update-*.json               # cùng manifest đó, mỗi phiên bản một tệp
│   ├── vdlu/                       # engine VDLiveUpdate, cấu hình mặc định và trình xác minh chữ ký của nó
│   ├── .vd/sha256-gate.sh          # kiểm tra toàn vẹn các tệp đi kèm lúc flash
│   ├── scripts/                    # backend shell (bộ điều phối + engine tách rời)
│   │   ├── common.sh               # SSOT backend dùng chung, được nạp bởi helper + worker
│   │   ├── helper.sh               # bộ điều phối lệnh WebUI (verb -> JSON)
│   │   ├── login.sh                # khóa KeyStore và tài khoản của ứng dụng, kiểm tra khóa màn hình cho kho
│   │   └── worker.sh               # engine sao lưu/khôi phục tách rời (vẫn chạy khi đóng UI)
│   ├── META-INF/.../update-binary  # stub trình cài đặt chuẩn (Magisk/KernelSU/APatch)
│   ├── bin/<abi>/                  # tệp nhị phân tĩnh theo ABI (tar, zstd, rclone, ...)
│   │   ├── arm64-v8a/  armeabi-v7a/  x86/  x86_64/
│   ├── etc/                        # notify.sh, curl-ca.sh, authorize-landing.html (OAuth), RECOVERY.md, vdbackup_helper.dex, companion.apk
│   └── webroot/                    # WebUI
│       ├── index.html              # bố cục (tab: Apps, Backups, Destinations, Settings, Schedule, Updates, About)
│       ├── ns.js                   # khởi tạo không gian tên WebUI (nạp đầu tiên)
│       ├── boot.js                 # khởi tạo theme/tỷ lệ chống FOUC trong <head>
│       ├── shell.js                # shell dùng chung: theme, tỷ lệ giao diện, màu nhấn, nhãn ngôn ngữ
│       ├── scripts.js              # logic ứng dụng + cầu nối root (execCommand/helper)
│       ├── i18n.js                 # engine dịch (I18N.t / apply / init / set)
│       ├── cs-dropdown.js          # danh sách thả xuống tùy chỉnh theo theme (thành phần dùng chung)
│       ├── cs-dropdown.css         # danh sách thả xuống tùy chỉnh theo theme, kiểu dáng
│       ├── vdlu.js                 # bảng WebUI VDLiveUpdate (tự cập nhật tăng dần)
│       ├── vdlu.css                # kiểu dáng bảng VDLiveUpdate
│       ├── vdlu-i18n/              # bản dịch bảng VDLiveUpdate, theo từng ngôn ngữ
│       ├── theme.css               # token theme dùng chung + 3 trạng thái (sáng / tối / tự động) + tỷ lệ
│       ├── fonts.css               # Poppins + Roboto Mono tự lưu trữ @font-face
│       ├── styles.css              # kiểu dáng riêng cho VDBackup (bảng màu + nền body từ theme.css)
│       ├── config.json             # manifest WebUI (tiêu đề, biểu tượng, CSP nghiêm ngặt)
│       ├── assets/                 # logo-icon.svg, logo-wordmark.svg, logo-wordmark.png
│       ├── fonts/                  # Poppins + Roboto Mono woff2
│       └── lang/                   # en.js (dự phòng) + en.json + 21 tệp <code>.json nữa
├── companion/                      # ứng dụng đồng hành Google Drive tùy chọn (Gradle/Kotlin)
├── dex/                            # mã nguồn trình trợ giúp framework (Java) + script dựng
├── README.md + README.<code>.md    # tiếng Anh + 21 ngôn ngữ chuẩn
├── CHANGELOG.md                    # chỉ tiếng Anh
├── CONTRIBUTING.md                 # cách đóng góp
├── CODE_OF_CONDUCT.md              # quy tắc ứng xử của người đóng góp
├── SECURITY.md                     # chính sách bảo mật + cách báo cáo
├── LICENSE                         # GNU AGPL-3.0-or-later
├── NOTICE.md                       # thông báo về phần mềm bên thứ ba
├── module.yaml                     # siêu dữ liệu của mô-đun cho danh mục
├── docs/                           # toàn bộ tài liệu công khai (mở rộng bên dưới)
├── tools/screenshots/              # bộ công cụ dev: render WebUI -> docs/screenshots (không kèm theo bản phát hành)
└── .github/
    ├── workflows/ci.yml            # build/kiểm tra toàn vẹn mỗi push và PR
    ├── workflows/VD-Backup.yml     # phát hành thủ công (workflow_dispatch)
    ├── workflows/bin-refresh.yml   # kiểm tra hằng tuần: phát hành bản vá khi một công cụ đi kèm thay đổi
    ├── workflows/wiki-sync.yml     # sao chép docs/ sang wiki
    ├── workflows/refresh-release-notes.yml  # đăng lại ghi chú của một bản phát hành (bot, không build lại)
    ├── bin-versions.lock           # phiên bản các công cụ đi kèm của lần dựng gần nhất
    ├── scripts/version.sh          # tăng phiên bản (v1.29 -> v1.30 ...) + update.json
    ├── scripts/build_bin.sh        # build các tệp nhị phân tĩnh theo ABI
    ├── scripts/package-variants.sh # đóng gói sáu tệp zip của bản phát hành
    ├── scripts/gen_wiki.sh         # tạo các trang wiki từ docs/
    ├── scripts/provenance-check.sh # kiểm tra manifest tệp nhị phân trước khi phát hành
    ├── scripts/*-lint.sh           # các bộ kiểm tra do CI chạy (khả năng tiếp cận, workflow, staging)
    ├── scripts/release-notes-body.sh  # nội dung bản phát hành: changelog + banner @Priv8_VD
    ├── ISSUE_TEMPLATE/             # mẫu bug / feature
    └── PULL_REQUEST_TEMPLATE.md
```

## Bắt đầu từ đâu

- **WebUI/UX hoặc bản dịch:** `module/webroot/` (và `lang/`).
- **Logic backup/restore:** `module/scripts/helper.sh` và `module/scripts/worker.sh`.
- **Đóng gói/CI:** `.github/`.

## Tài liệu (docs/)

```
docs/                               # toàn bộ tài liệu công khai
├── USER-GUIDE.md                   # hướng dẫn cho người dùng cuối
├── ARCHITECTURE.md                 # cách VDBackup hoạt động bên trong
├── FILE-STRUCTURE.md               # tệp này
├── BINARIES.md                     # tệp nhị phân đi kèm: nguồn gốc, phiên bản, sha256
├── AI-AGENTS.md                    # ghi chú cho các tác nhân AI làm việc trên repo
├── <code>/                         # 21 bản dịch (ar cs de es fa fr hi id it ja ko nl pl pt ru sv th tr uk vi zh)
│   ├── USER-GUIDE.md  ARCHITECTURE.md  FILE-STRUCTURE.md  BINARIES.md  AI-AGENTS.md
│   ├── SECURITY.md  CODE_OF_CONDUCT.md  CONTRIBUTING.md
│   └── RECOVERY.md  bug_report.md  feature_request.md  PULL_REQUEST_TEMPLATE.md
├── _tree-comments/                 # chú thích đã dịch của cây này, theo từng ngôn ngữ
└── screenshots/<code>/             # ảnh chụp màn hình WebUI được tạo ra, theo từng ngôn ngữ
```

<!-- doc-footer -->

---

> _Tài liệu này được tạo bằng Claude (Anthropic) và được duy trì bởi VD171. Chúng tôi hoan nghênh các chỉnh sửa và cải tiến, xem [CONTRIBUTING.md](CONTRIBUTING.md)._
