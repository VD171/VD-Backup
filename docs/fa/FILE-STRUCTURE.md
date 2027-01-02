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

> **Languages:** [English](../FILE-STRUCTURE.md) · [العربية](../ar/FILE-STRUCTURE.md) · [Čeština](../cs/FILE-STRUCTURE.md) · [Deutsch](../de/FILE-STRUCTURE.md) · [Español](../es/FILE-STRUCTURE.md) · فارسی · [Français](../fr/FILE-STRUCTURE.md) · [हिन्दी](../hi/FILE-STRUCTURE.md) · [Bahasa Indonesia](../id/FILE-STRUCTURE.md) · [Italiano](../it/FILE-STRUCTURE.md) · [日本語](../ja/FILE-STRUCTURE.md) · [한국어](../ko/FILE-STRUCTURE.md) · [Nederlands](../nl/FILE-STRUCTURE.md) · [Polski](../pl/FILE-STRUCTURE.md) · [Português](../pt/FILE-STRUCTURE.md) · [Русский](../ru/FILE-STRUCTURE.md) · [Svenska](../sv/FILE-STRUCTURE.md) · [ไทย](../th/FILE-STRUCTURE.md) · [Türkçe](../tr/FILE-STRUCTURE.md) · [Українська](../uk/FILE-STRUCTURE.md) · [Tiếng Việt](../vi/FILE-STRUCTURE.md) · [中文](../zh/FILE-STRUCTURE.md)

---

# ساختار فایل

یک نقشه حاشیه‌نویسی‌شده از مخزن، تا بدانید از کجا شروع کنید.

```
VD-Backup/
├── module/                         # ماژول قابل فلش (همین ریشهٔ zip است)
│   ├── module.prop                 # id، نام، نسخه (v1.29، v1.29.1...)، versionCode، نویسنده
│   ├── customize.sh                # نصب: محافظ‌ها، مقداردهی اولیهٔ پیکربندی، تنظیم مجوزها
│   ├── service.sh                  # قلاب بوت: منتظر بوت می‌ماند، زمان‌بند را آغاز می‌کند
│   ├── post-fs-data.sh             # قلاب آغاز بوت: بازیابی آماده‌شدهٔ گاوصندوق KeyStore را اعمال می‌کند (+ SSAID)
│   ├── uninstall.sh                # داده‌های کاربر را نگه می‌دارد، فقط وضعیت گذرا را حذف می‌کند
│   ├── sepolicy.rule               # قواعد SELinux (هنوز هیچ‌کدام لازم نیست)
│   ├── update.json                 # مانیفست به‌روزرسان درون‌برنامه‌ای
│   ├── update-*.json               # همان مانیفست، یکی برای هر ویرایش بسته
│   ├── vdlu/                       # موتور VDLiveUpdate، پیکربندی پیش‌فرض و بررسی‌کنندهٔ امضای آن
│   ├── .vd/sha256-gate.sh          # بررسی یکپارچگی فایل‌های ارسال‌شده هنگام فلش
│   ├── scripts/                    # بک‌اند shell (توزیع‌کننده + موتور جداشده)
│   │   ├── common.sh               # SSOT بک‌اند مشترک، توسط helper + worker سورس می‌شود
│   │   ├── helper.sh               # توزیع‌کنندهٔ فرمان‌های WebUI (فعل -> JSON)
│   │   ├── login.sh                # کلیدهای KeyStore و حساب‌های برنامه، بررسی قفل صفحه برای گاوصندوق
│   │   └── worker.sh               # موتور پشتیبان‌گیری/بازیابی جداشده (پس از بستن UI باقی می‌ماند)
│   ├── META-INF/.../update-binary  # استاب نصب‌کنندهٔ استاندارد (Magisk/KernelSU/APatch)
│   ├── bin/<abi>/                  # باینری‌های ایستا برای هر ABI (tar, zstd, rclone, ...)
│   │   ├── arm64-v8a/  armeabi-v7a/  x86/  x86_64/
│   ├── etc/                        # notify.sh, curl-ca.sh, authorize-landing.html (OAuth), RECOVERY.md, vdbackup_helper.dex, companion.apk
│   └── webroot/                    # همان WebUI
│       ├── index.html              # چیدمان (زبانه‌ها: برنامه‌ها، پشتیبان‌ها، مقصدها، تنظیمات، زمان‌بندی، به‌روزرسانی‌ها، درباره)
│       ├── ns.js                   # prime مربوط به namespace در WebUI (اول بارگذاری می‌شود)
│       ├── boot.js                 # prime پوسته/مقیاس ضدِ FOUC در <head>
│       ├── shell.js                # shell مشترک: پوسته، مقیاس رابط، رنگ تأکید، برچسب زبان
│       ├── scripts.js              # منطق برنامه + پل root (execCommand/helper)
│       ├── i18n.js                 # موتور ترجمه (I18N.t / apply / init / set)
│       ├── cs-dropdown.js          # منوهای کشویی سفارشی هماهنگ با پوسته (مؤلفهٔ مشترک)
│       ├── cs-dropdown.css         # منوهای کشویی سفارشی هماهنگ با پوسته، سبک‌ها
│       ├── vdlu.js                 # پنل WebUI مربوط به VDLiveUpdate (به‌روزرسانی خودکار تدریجی)
│       ├── vdlu.css                # سبک‌های پنل VDLiveUpdate
│       ├── vdlu-i18n/              # ترجمه‌های پنل VDLiveUpdate، برای هر زبان
│       ├── theme.css               # tokenهای پوستهٔ مشترک + ۳ حالت (روشن / تیره / auto) + مقیاس
│       ├── fonts.css               # Poppins + Roboto Mono میزبانی‌شده به‌صورت محلی @font-face
│       ├── styles.css              # سبک‌های مخصوص VDBackup (پالت + پایهٔ body از theme.css)
│       ├── config.json             # مانیفست WebUI (عنوان، آیکون، CSP سخت‌گیرانه)
│       ├── assets/                 # logo-icon.svg, logo-wordmark.svg, logo-wordmark.png
│       ├── fonts/                  # Poppins + Roboto Mono woff2
│       └── lang/                   # en.js (fallback) + en.json + ۲۱ فایل <code>.json دیگر
├── companion/                      # برنامهٔ همراه اختیاری Google Drive (Gradle/Kotlin)
├── dex/                            # کد منبع کمک‌کنندهٔ فریم‌ورک (Java) + اسکریپت ساخت
├── README.md + README.<code>.md    # انگلیسی + ۲۱ زبان استاندارد
├── CHANGELOG.md                    # فقط انگلیسی
├── CONTRIBUTING.md                 # نحوهٔ مشارکت
├── CODE_OF_CONDUCT.md              # آیین‌نامهٔ رفتار مشارکت‌کنندگان
├── SECURITY.md                     # سیاست امنیتی + نحوهٔ گزارش
├── LICENSE                         # GNU AGPL-3.0-or-later
├── NOTICE.md                       # اعلان‌های شخص ثالث
├── module.yaml                     # فرادادهٔ فهرست ماژول‌ها
├── docs/                           # همهٔ مستندات عمومی (در ادامه گسترش یافته)
├── tools/screenshots/              # harness توسعه: WebUI را رندر می‌کند -> docs/screenshots (در بسته قرار نمی‌گیرد)
└── .github/
    ├── workflows/ci.yml            # ساخت/بررسی سلامت در هر push و PR
    ├── workflows/VD-Backup.yml     # انتشار دستی (workflow_dispatch)
    ├── workflows/bin-refresh.yml   # بررسی هفتگی: انتشار اصلاحی وقتی ابزاری همراه تغییر کرده باشد
    ├── workflows/wiki-sync.yml     # docs/ را در ویکی بازتاب می‌دهد
    ├── workflows/refresh-release-notes.yml  # انتشار دوبارهٔ یادداشت‌های یک انتشار (bot، بدون ساخت مجدد)
    ├── bin-versions.lock           # نسخه‌های ابزارهای همراه در آخرین ساخت
    ├── scripts/version.sh          # افزایش نسخه (v1.29 -> v1.30 ...) + update.json
    ├── scripts/build_bin.sh        # ساخت باینری‌های ایستا برای هر ABI
    ├── scripts/package-variants.sh # شش فایل zip انتشار را بسته‌بندی می‌کند
    ├── scripts/gen_wiki.sh         # صفحه‌های ویکی را از docs/ می‌سازد
    ├── scripts/provenance-check.sh # مانیفست باینری‌ها را پیش از انتشار بررسی می‌کند
    ├── scripts/*-lint.sh           # بررسی‌هایی که CI اجرا می‌کند (دسترس‌پذیری، گردش‌کارها، آماده‌سازی)
    ├── scripts/release-notes-body.sh  # متن انتشار: changelog + بنر @Priv8_VD
    ├── ISSUE_TEMPLATE/             # قالب‌های باگ / ویژگی
    └── PULL_REQUEST_TEMPLATE.md
```

## از کجا شروع کنید

- **‏WebUI/تجربه کاربری یا ترجمه‌ها:** `module/webroot/` (و `lang/`).
- **منطق بکاپ/بازیابی:** `module/scripts/helper.sh` و `module/scripts/worker.sh`.
- **بسته‌بندی/CI:** `.github/`.

## مستندات (docs/)

```
docs/                               # همهٔ مستندات عمومی
├── USER-GUIDE.md                   # راهنمای کاربر نهایی
├── ARCHITECTURE.md                 # نحوهٔ کارکرد داخلی VDBackup
├── FILE-STRUCTURE.md               # همین فایل
├── BINARIES.md                     # باینری‌های همراه: منبع، نسخه، sha256
├── AI-AGENTS.md                    # یادداشت‌هایی برای عامل‌های هوش مصنوعی که روی repo کار می‌کنند
├── <code>/                         # ۲۱ ترجمه (ar cs de es fa fr hi id it ja ko nl pl pt ru sv th tr uk vi zh)
│   ├── USER-GUIDE.md  ARCHITECTURE.md  FILE-STRUCTURE.md  BINARIES.md  AI-AGENTS.md
│   ├── SECURITY.md  CODE_OF_CONDUCT.md  CONTRIBUTING.md
│   └── RECOVERY.md  bug_report.md  feature_request.md  PULL_REQUEST_TEMPLATE.md
├── _tree-comments/                 # توضیح‌های ترجمه‌شدهٔ همین درخت، برای هر زبان
└── screenshots/<code>/             # اسکرین‌شات‌های تولیدشدهٔ WebUI، برای هر زبان
```

<!-- doc-footer -->

---

> _این مستندات با Claude (Anthropic) تولید شده و توسط VD171 نگهداری می‌شود. اصلاحات و بهبودها خوش‌آمد است، به [CONTRIBUTING.md](CONTRIBUTING.md) مراجعه کنید._
