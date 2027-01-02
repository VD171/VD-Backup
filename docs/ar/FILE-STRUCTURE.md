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

> **Languages:** [English](../FILE-STRUCTURE.md) · العربية · [Čeština](../cs/FILE-STRUCTURE.md) · [Deutsch](../de/FILE-STRUCTURE.md) · [Español](../es/FILE-STRUCTURE.md) · [فارسی](../fa/FILE-STRUCTURE.md) · [Français](../fr/FILE-STRUCTURE.md) · [हिन्दी](../hi/FILE-STRUCTURE.md) · [Bahasa Indonesia](../id/FILE-STRUCTURE.md) · [Italiano](../it/FILE-STRUCTURE.md) · [日本語](../ja/FILE-STRUCTURE.md) · [한국어](../ko/FILE-STRUCTURE.md) · [Nederlands](../nl/FILE-STRUCTURE.md) · [Polski](../pl/FILE-STRUCTURE.md) · [Português](../pt/FILE-STRUCTURE.md) · [Русский](../ru/FILE-STRUCTURE.md) · [Svenska](../sv/FILE-STRUCTURE.md) · [ไทย](../th/FILE-STRUCTURE.md) · [Türkçe](../tr/FILE-STRUCTURE.md) · [Українська](../uk/FILE-STRUCTURE.md) · [Tiếng Việt](../vi/FILE-STRUCTURE.md) · [中文](../zh/FILE-STRUCTURE.md)

---

# بنية الملفات

خريطة معلّقة للمستودع، كي تعرف من أين تبدأ.

```
VD-Backup/
├── module/                         # الوحدة القابلة للتفليش (هذا هو جذر الـ zip بالذات)
│   ├── module.prop                 # id، الاسم، الإصدار (v1.29، v1.29.1...)، versionCode، المؤلف
│   ├── customize.sh                # التثبيت: الحُرّاس، بذر الإعدادات، ضبط الأذونات
│   ├── service.sh                  # خطاف الإقلاع: ينتظر الإقلاع، يبدأ المجدول
│   ├── post-fs-data.sh             # خطاف الإقلاع المبكر: يطبّق استعادة مُحضَّرة لخزنة KeyStore (+ SSAID)
│   ├── uninstall.sh                # يحتفظ ببيانات المستخدم، ويزيل الحالة المؤقتة فقط
│   ├── sepolicy.rule               # قواعد SELinux (لا حاجة لأي منها بعد)
│   ├── update.json                 # بيان المُحدِّث داخل التطبيق
│   ├── update-*.json               # البيان نفسه، واحد لكل إصدار من الحزمة
│   ├── vdlu/                       # محرك VDLiveUpdate وإعداده الافتراضي وأداة التحقق من التوقيع
│   ├── .vd/sha256-gate.sh          # فحص سلامة الملفات المشحونة عند الفلاش
│   ├── scripts/                    # خلفية shell (الموزِّع + المحرك المنفصل)
│   │   ├── common.sh               # SSOT للخلفية المشتركة، يُستدعى من helper + worker
│   │   ├── helper.sh               # موزِّع أوامر WebUI (الفعل -> JSON)
│   │   ├── login.sh                # مفاتيح KeyStore وحسابات التطبيق، وفحص قفل الشاشة للخزنة
│   │   └── worker.sh               # محرك النسخ الاحتياطي/الاستعادة المنفصل (يصمد بعد إغلاق UI)
│   ├── META-INF/.../update-binary  # مُثبِّت أوّلي قياسي (Magisk/KernelSU/APatch)
│   ├── bin/<abi>/                  # ثنائيات ساكنة لكل ABI (tar, zstd, rclone, ...)
│   │   ├── arm64-v8a/  armeabi-v7a/  x86/  x86_64/
│   ├── etc/                        # notify.sh, curl-ca.sh, authorize-landing.html (OAuth), RECOVERY.md, vdbackup_helper.dex, companion.apk
│   └── webroot/                    # الـ WebUI
│       ├── index.html              # التخطيط (التبويبات: التطبيقات، النسخ الاحتياطية، الوجهات، الإعدادات، الجدولة، التحديثات، حول)
│       ├── ns.js                   # prime لـ namespace الخاص بـ WebUI (يُحمَّل أولاً)
│       ├── boot.js                 # prime للسِمة/المقياس مضاد لـ FOUC في <head>
│       ├── shell.js                # shell مشترك: السِمة، مقياس الواجهة، لون التمييز، تسمية اللغة
│       ├── scripts.js              # منطق التطبيق + جسر root (execCommand/helper)
│       ├── i18n.js                 # محرك الترجمة (I18N.t / apply / init / set)
│       ├── cs-dropdown.js          # قوائم منسدلة مخصصة ومنسَّقة بالسِمة (مكوِّن مشترك)
│       ├── cs-dropdown.css         # قوائم منسدلة مخصصة ومنسَّقة بالسِمة، الأنماط
│       ├── vdlu.js                 # لوحة WebUI الخاصة بـ VDLiveUpdate (تحديث ذاتي تدريجي)
│       ├── vdlu.css                # أنماط لوحة VDLiveUpdate
│       ├── vdlu-i18n/              # ترجمات لوحة VDLiveUpdate، لكل لغة
│       ├── theme.css               # tokens سِمة مشتركة + 3 حالات (فاتح / داكن / auto) + مقياس
│       ├── fonts.css               # Poppins + Roboto Mono مُستضافة ذاتيًا @font-face
│       ├── styles.css              # أنماط خاصة بـ VDBackup (لوحة الألوان + أساس body من theme.css)
│       ├── config.json             # بيان WebUI (العنوان، الأيقونة، CSP صارمة)
│       ├── assets/                 # logo-icon.svg, logo-wordmark.svg, logo-wordmark.png
│       ├── fonts/                  # Poppins + Roboto Mono woff2
│       └── lang/                   # en.js (fallback) + en.json + 21 ملف <code>.json إضافيًا
├── companion/                      # تطبيق مرافق اختياري لـ Google Drive (Gradle/Kotlin)
├── dex/                            # مصدر مساعد إطار العمل (Java) + سكربت البناء
├── README.md + README.<code>.md    # الإنجليزية + اللغات القياسية الـ 21
├── CHANGELOG.md                    # الإنجليزية فقط
├── CONTRIBUTING.md                 # كيفية المساهمة
├── CODE_OF_CONDUCT.md              # مدونة سلوك المساهمين
├── SECURITY.md                     # سياسة الأمان + كيفية الإبلاغ
├── LICENSE                         # GNU AGPL-3.0-or-later
├── NOTICE.md                       # إشعارات الأطراف الثالثة
├── module.yaml                     # بيانات وصفية لفهرس الوحدات
├── docs/                           # جميع الوثائق العامة (مفصَّلة أدناه)
├── tools/screenshots/              # harness التطوير: يصيّر WebUI -> docs/screenshots (غير مُضمَّن في الحزمة)
└── .github/
    ├── workflows/ci.yml            # البناء/الفحص عند كل push و PR
    ├── workflows/VD-Backup.yml     # إصدار يدوي (workflow_dispatch)
    ├── workflows/bin-refresh.yml   # فحص أسبوعي: إصدار تصحيحي عند تغيّر أداة مضمَّنة
    ├── workflows/wiki-sync.yml     # ينسخ docs/ إلى الويكي
    ├── workflows/refresh-release-notes.yml  # إعادة نشر ملاحظات إصدار (bot، بلا إعادة بناء)
    ├── bin-versions.lock           # إصدارات الأدوات المضمَّنة في آخر بناء
    ├── scripts/version.sh          # رفع الإصدار (v1.29 -> v1.30 ...) + update.json
    ├── scripts/build_bin.sh        # بناء الثنائيات الساكنة لكل ABI
    ├── scripts/package-variants.sh # يحزم ملفات zip الستة للإصدار
    ├── scripts/gen_wiki.sh         # يبني صفحات الويكي من docs/
    ├── scripts/provenance-check.sh # يفحص بيان الثنائيات قبل الإصدار
    ├── scripts/*-lint.sh           # فحوص يشغّلها CI (إمكانية الوصول، مسارات العمل، التجهيز المؤقت)
    ├── scripts/release-notes-body.sh  # متن الإصدار: changelog + شعار @Priv8_VD
    ├── ISSUE_TEMPLATE/             # قوالب الأخطاء / الميزات
    └── PULL_REQUEST_TEMPLATE.md
```

## من أين تبدأ

- **واجهة WebUI/تجربة المستخدم أو الترجمات:** `module/webroot/` (و`lang/`).
- **منطق النسخ الاحتياطي/الاستعادة:** `module/scripts/helper.sh` و`module/scripts/worker.sh`.
- **التحزيم/CI:** `.github/`.

## التوثيق (docs/)

```
docs/                               # جميع الوثائق العامة
├── USER-GUIDE.md                   # دليل المستخدم النهائي
├── ARCHITECTURE.md                 # كيف يعمل VDBackup داخليًا
├── FILE-STRUCTURE.md               # هذا الملف
├── BINARIES.md                     # الثنائيات المُضمَّنة: المصدر، الإصدار، sha256
├── AI-AGENTS.md                    # ملاحظات لوكلاء الذكاء الاصطناعي العاملين على الـ repo
├── <code>/                         # 21 ترجمة (ar cs de es fa fr hi id it ja ko nl pl pt ru sv th tr uk vi zh)
│   ├── USER-GUIDE.md  ARCHITECTURE.md  FILE-STRUCTURE.md  BINARIES.md  AI-AGENTS.md
│   ├── SECURITY.md  CODE_OF_CONDUCT.md  CONTRIBUTING.md
│   └── RECOVERY.md  bug_report.md  feature_request.md  PULL_REQUEST_TEMPLATE.md
├── _tree-comments/                 # تعليقات هذه الشجرة مترجمة، لكل لغة
└── screenshots/<code>/             # لقطات شاشة WebUI مُولَّدة، لكل لغة
```

<!-- doc-footer -->

---

> _تم إنشاء هذا التوثيق باستخدام Claude (Anthropic) ويتولى صيانته VD171. التصحيحات والتحسينات مرحّب بها، راجع [CONTRIBUTING.md](CONTRIBUTING.md)._
