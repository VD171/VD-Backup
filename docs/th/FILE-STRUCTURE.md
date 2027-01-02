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

> **Languages:** [English](../FILE-STRUCTURE.md) · [العربية](../ar/FILE-STRUCTURE.md) · [Čeština](../cs/FILE-STRUCTURE.md) · [Deutsch](../de/FILE-STRUCTURE.md) · [Español](../es/FILE-STRUCTURE.md) · [فارسی](../fa/FILE-STRUCTURE.md) · [Français](../fr/FILE-STRUCTURE.md) · [हिन्दी](../hi/FILE-STRUCTURE.md) · [Bahasa Indonesia](../id/FILE-STRUCTURE.md) · [Italiano](../it/FILE-STRUCTURE.md) · [日本語](../ja/FILE-STRUCTURE.md) · [한국어](../ko/FILE-STRUCTURE.md) · [Nederlands](../nl/FILE-STRUCTURE.md) · [Polski](../pl/FILE-STRUCTURE.md) · [Português](../pt/FILE-STRUCTURE.md) · [Русский](../ru/FILE-STRUCTURE.md) · [Svenska](../sv/FILE-STRUCTURE.md) · ไทย · [Türkçe](../tr/FILE-STRUCTURE.md) · [Українська](../uk/FILE-STRUCTURE.md) · [Tiếng Việt](../vi/FILE-STRUCTURE.md) · [中文](../zh/FILE-STRUCTURE.md)

---

# โครงสร้างไฟล์

แผนผังพร้อมคำอธิบายของ repository เพื่อให้คุณรู้ว่าจะเริ่มต้นที่ไหน

```
VD-Backup/
├── module/                         # โมดูลที่แฟลชได้ (นี่คือ root ของ zip)
│   ├── module.prop                 # id, ชื่อ, เวอร์ชัน (v1.29, v1.29.1...), versionCode, ผู้เขียน
│   ├── customize.sh                # ติดตั้ง: การ์ด, สร้างคอนฟิกเริ่มต้น, ตั้งค่าสิทธิ์
│   ├── service.sh                  # บูตฮุก: รอการบูต แล้วเริ่มตัวจัดกำหนดการ
│   ├── post-fs-data.sh             # ฮุกช่วงต้นของการบูต: ใช้การกู้คืนวอลต์ KeyStore ที่เตรียมไว้ (+ SSAID)
│   ├── uninstall.sh                # เก็บข้อมูลผู้ใช้ไว้ ลบเฉพาะสถานะชั่วคราว
│   ├── sepolicy.rule               # กฎ SELinux (ยังไม่จำเป็นต้องมี)
│   ├── update.json                 # มานิเฟสต์ตัวอัปเดตในแอป
│   ├── update-*.json               # มานิเฟสต์เดียวกัน หนึ่งไฟล์ต่อรุ่นย่อย
│   ├── vdlu/                       # เอนจิน VDLiveUpdate คอนฟิกเริ่มต้น และตัวตรวจสอบลายเซ็น
│   ├── .vd/sha256-gate.sh          # ตรวจความสมบูรณ์ของไฟล์ที่มาพร้อมตอนแฟลช
│   ├── scripts/                    # แบ็กเอนด์ shell (ตัวจัดส่ง + เอนจินที่แยกออก)
│   │   ├── common.sh               # SSOT ของแบ็กเอนด์ที่ใช้ร่วมกัน, source โดย helper + worker
│   │   ├── helper.sh               # ตัวจัดส่งคำสั่ง WebUI (verb -> JSON)
│   │   ├── login.sh                # คีย์ KeyStore และบัญชีของแอป การตรวจสอบล็อกหน้าจอของวอลต์
│   │   └── worker.sh               # เอนจินสำรอง/กู้คืนที่แยกออก (ทำงานต่อแม้ปิด UI)
│   ├── META-INF/.../update-binary  # สตับตัวติดตั้งมาตรฐาน (Magisk/KernelSU/APatch)
│   ├── bin/<abi>/                  # ไบนารีสแตติกต่อ ABI (tar, zstd, rclone, ...)
│   │   ├── arm64-v8a/  armeabi-v7a/  x86/  x86_64/
│   ├── etc/                        # notify.sh, curl-ca.sh, authorize-landing.html (OAuth), RECOVERY.md, vdbackup_helper.dex, companion.apk
│   └── webroot/                    # WebUI
│       ├── index.html              # layout (แท็บ: Apps, Backups, Destinations, Settings, Schedule, Updates, About)
│       ├── ns.js                   # prime ของ namespace ใน WebUI (โหลดก่อน)
│       ├── boot.js                 # prime ธีม/สเกล แบบ anti-FOUC ใน <head>
│       ├── shell.js                # shell ที่ใช้ร่วมกัน: ธีม, สเกลอินเทอร์เฟซ, สีเน้น, ป้ายกำกับภาษา
│       ├── scripts.js              # ลอจิกของแอป + บริดจ์ root (execCommand/helper)
│       ├── i18n.js                 # เอนจินการแปล (I18N.t / apply / init / set)
│       ├── cs-dropdown.js          # ดรอปดาวน์แบบกำหนดเองตามธีม (คอมโพเนนต์ที่ใช้ร่วมกัน)
│       ├── cs-dropdown.css         # ดรอปดาวน์แบบกำหนดเองตามธีม, สไตล์
│       ├── vdlu.js                 # แผง WebUI ของ VDLiveUpdate (อัปเดตตัวเองแบบเพิ่มทีละส่วน)
│       ├── vdlu.css                # สไตล์ของแผง VDLiveUpdate
│       ├── vdlu-i18n/              # คำแปลของแผง VDLiveUpdate, ต่อภาษา
│       ├── theme.css               # theme tokens ที่ใช้ร่วมกัน + 3 สถานะ (สว่าง / มืด / auto) + สเกล
│       ├── fonts.css               # Poppins + Roboto Mono แบบโฮสต์เอง @font-face
│       ├── styles.css              # สไตล์เฉพาะของ VDBackup (พาเลตต์ + body เบสจาก theme.css)
│       ├── config.json             # มานิเฟสต์ WebUI (ชื่อ, ไอคอน, CSP แบบเข้มงวด)
│       ├── assets/                 # logo-icon.svg, logo-wordmark.svg, logo-wordmark.png
│       ├── fonts/                  # Poppins + Roboto Mono woff2
│       └── lang/                   # en.js (fallback) + en.json + <code>.json อีก 21 ไฟล์
├── companion/                      # แอปคู่หู Google Drive แบบเลือกใช้ (Gradle/Kotlin)
├── dex/                            # ซอร์สของตัวช่วย framework (Java) + สคริปต์ build
├── README.md + README.<code>.md    # อังกฤษ + 21 ภาษามาตรฐาน
├── CHANGELOG.md                    # อังกฤษเท่านั้น
├── CONTRIBUTING.md                 # วิธีมีส่วนร่วม
├── CODE_OF_CONDUCT.md              # จรรยาบรรณของผู้มีส่วนร่วม
├── SECURITY.md                     # นโยบายความปลอดภัย + วิธีรายงาน
├── LICENSE                         # GNU AGPL-3.0-or-later
├── NOTICE.md                       # ประกาศเกี่ยวกับซอฟต์แวร์ของบุคคลที่สาม
├── module.yaml                     # เมทาดาทาของโมดูลสำหรับแค็ตตาล็อก
├── docs/                           # เอกสารสาธารณะทั้งหมด (ขยายด้านล่าง)
├── tools/screenshots/              # harness สำหรับนักพัฒนา: เรนเดอร์ WebUI -> docs/screenshots (ไม่รวมในแพ็กเกจ)
└── .github/
    ├── workflows/ci.yml            # build/ตรวจความถูกต้อง ในทุก push และ PR
    ├── workflows/VD-Backup.yml     # รีลีสแบบแมนนวล (workflow_dispatch)
    ├── workflows/bin-refresh.yml   # ตรวจรายสัปดาห์: ออกรีลีสแพตช์เมื่อเครื่องมือที่รวมมามีการเปลี่ยนแปลง
    ├── workflows/wiki-sync.yml     # คัดลอก docs/ ไปยัง wiki
    ├── workflows/refresh-release-notes.yml  # เผยแพร่บันทึกของรีลีสอีกครั้ง (bot, ไม่มีการ rebuild)
    ├── bin-versions.lock           # เวอร์ชันของเครื่องมือที่รวมมาใน build ล่าสุด
    ├── scripts/version.sh          # เพิ่มเวอร์ชัน (v1.29 -> v1.30 ...) + update.json
    ├── scripts/build_bin.sh        # สร้างไบนารีสแตติกต่อ ABI
    ├── scripts/package-variants.sh # แพ็ก zip ทั้งหกไฟล์ของรีลีส
    ├── scripts/gen_wiki.sh         # สร้างหน้า wiki จาก docs/
    ├── scripts/provenance-check.sh # ตรวจมานิเฟสต์ของไบนารีก่อนออกรีลีส
    ├── scripts/*-lint.sh           # ตัวตรวจที่ CI รัน (การเข้าถึง, workflows, staging)
    ├── scripts/release-notes-body.sh  # เนื้อหารีลีส: changelog + แบนเนอร์ @Priv8_VD
    ├── ISSUE_TEMPLATE/             # เทมเพลตบั๊ก / ฟีเจอร์
    └── PULL_REQUEST_TEMPLATE.md
```

## จะเริ่มตรงไหน

- **WebUI/UX หรือการแปล:** `module/webroot/` (และ `lang/`)
- **ตรรกะ backup/restore:** `module/scripts/helper.sh` และ `module/scripts/worker.sh`
- **การแพ็กเกจ/CI:** `.github/`

## เอกสาร (docs/)

```
docs/                               # เอกสารสาธารณะทั้งหมด
├── USER-GUIDE.md                   # คู่มือผู้ใช้ปลายทาง
├── ARCHITECTURE.md                 # VDBackup ทำงานภายในอย่างไร
├── FILE-STRUCTURE.md               # ไฟล์นี้
├── BINARIES.md                     # ไบนารีที่รวมมา: ที่มา, เวอร์ชัน, sha256
├── AI-AGENTS.md                    # บันทึกสำหรับ AI agent ที่ทำงานกับ repo
├── <code>/                         # 21 คำแปล (ar cs de es fa fr hi id it ja ko nl pl pt ru sv th tr uk vi zh)
│   ├── USER-GUIDE.md  ARCHITECTURE.md  FILE-STRUCTURE.md  BINARIES.md  AI-AGENTS.md
│   ├── SECURITY.md  CODE_OF_CONDUCT.md  CONTRIBUTING.md
│   └── RECOVERY.md  bug_report.md  feature_request.md  PULL_REQUEST_TEMPLATE.md
├── _tree-comments/                 # คำแปลคอมเมนต์ของแผนผังนี้ ต่อภาษา
└── screenshots/<code>/             # สกรีนช็อต WebUI ที่สร้างขึ้น, ต่อภาษา
```

<!-- doc-footer -->

---

> _เอกสารนี้สร้างขึ้นด้วย Claude (Anthropic) และดูแลโดย VD171 ยินดีรับการแก้ไขและการปรับปรุง ดู [CONTRIBUTING.md](CONTRIBUTING.md)_
