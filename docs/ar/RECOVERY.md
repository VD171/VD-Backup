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

> **Languages:** [English](../../module/etc/RECOVERY.md) · العربية · [Čeština](../cs/RECOVERY.md) · [Deutsch](../de/RECOVERY.md) · [Español](../es/RECOVERY.md) · [فارسی](../fa/RECOVERY.md) · [Français](../fr/RECOVERY.md) · [हिन्दी](../hi/RECOVERY.md) · [Bahasa Indonesia](../id/RECOVERY.md) · [Italiano](../it/RECOVERY.md) · [日本語](../ja/RECOVERY.md) · [한국어](../ko/RECOVERY.md) · [Nederlands](../nl/RECOVERY.md) · [Polski](../pl/RECOVERY.md) · [Português](../pt/RECOVERY.md) · [Русский](../ru/RECOVERY.md) · [Svenska](../sv/RECOVERY.md) · [ไทย](../th/RECOVERY.md) · [Türkçe](../tr/RECOVERY.md) · [Українська](../uk/RECOVERY.md) · [Tiếng Việt](../vi/RECOVERY.md) · [中文](../zh/RECOVERY.md)

---

# VDBackup، استرداد نسخة احتياطية على حاسوب شخصي (Windows / macOS / Linux)

تستخدم نسخك الاحتياطية من VDBackup **صيغا قياسية**، فيمكنك فتحها في أي مكان، دون هذه الوحدة.
يحتوي مجلد النسخة الاحتياطية على `manifest.json`، وملفات APK (`*.apk.zst`) وأرشيفات البيانات
(`<item>.tar.zst` أو `.tar.gz` أو `.tar.lz4` أو `.tar` العادي)، مشفرة اختياريا بـ `.age` لاحقة.
والنسخ الاحتياطية الخاصة ونسخ المجلدات ونسخ `/data/adb` هي النوع نفسه من المجلدات، بأرشيفات
تُسمّى على اسم ما تحتويه.

**إن كانت البيانات مشفرة**، فإن البيانات الوصفية مشفرة أيضا، فلا يتسرب منها شيء إلى
من يملك الملفات فقط. عندئذ يحتوي المجلد أيضا على `manifest.full.age` (البيان الكامل)
وملفين صغيرين `stub.*.age`. في تلك الحالة لا يكون `manifest.json` سوى علامة صغيرة غير
حساسة، أما التفاصيل الحقيقية فتوجد في `manifest.full.age`. كل ما هو قابل للنقل (أرشيفات
البيانات و`manifest.full.age`) يُفك تشفيره بـ**عبارة المرور** وحدها، راجع الخطوة 1. أما
ملفا `stub.dev.age` / `stub.pass.age` فليسا سوى ذاكرة التخزين المؤقتة للقوائم على الجهاز
الخاصة بالوحدة. ويمكنك تجاهلهما على الحاسوب.

## أدوات قد تحتاجها

- **zstd**: https://github.com/facebook/zstd/releases  (macOS: `brew install zstd`، Linux: `apt install zstd`)
- **age** (فقط لملفات `.age`): https://github.com/FiloSottile/age/releases
- `tar` مدمج في macOS وLinux وWindows 10/11 الحديثة.
- `gzip` مدمج في كل مكان. لـ `.tar.gz` لا تحتاج شيئا إضافيا.
- **lz4** (فقط لـ `.tar.lz4`): https://github.com/lz4/lz4/releases
- **GNU tar** (فقط للنسخة التفاضلية، على macOS: `brew install gnu-tar`، ثم استخدم `gtar`).
- **restic** (فقط لنسخة اللقطة): https://github.com/restic/restic/releases

## 1. فك التشفير (فقط إن انتهى الملف بـ `.age`)

عبارة المرور (الطريقة القابلة للنقل، تعمل على أي حاسوب بعبارة المرور وحدها):

```
age -d -o data.tar.zst  data.tar.zst.age      # age will prompt for the passphrase
```

افعل الشيء ذاته لكل ملف `*.age` (ملفات APK وأرشيفات البيانات). إن كانت النسخة الاحتياطية
مشفرة، ففك تشفير `manifest.full.age` بالطريقة ذاتها لقراءة البيان الكامل:

```
age -d -o manifest.json  manifest.full.age    # the full, readable manifest
```

## 2. فك الضغط + الاستخراج

`.tar.zst`:

```
zstd -d data.tar.zst            # -> data.tar
tar  -xf data.tar               # extracts the files
```

`.tar.gz`:

```
tar -xzf data.tar.gz
```

`.tar.lz4`:

```
lz4 -d data.tar.lz4 data.tar
tar -xf data.tar
```

‏`.tar` (دون ضغط):

```
tar -xf data.tar
```

ملفات APK مجرد ملفات APK (ZIP) مضغوطة بـ zstd:

```
zstd -d base.apk.zst            # -> base.apk  (a normal installable APK)
```

## 3. النسخ الاحتياطية التفاضلية

لا تحتوي النسخة التفاضلية إلا على ما تغيّر منذ النسخة الكاملة التي أُنشئت منها. استخرج النسخة
الكاملة أولا، ثم التفاضلية فوقها، في المجلد نفسه وبأداة GNU tar. الخيار أدناه يجعل tar يطبّق عمليات
الحذف أيضا:

```
tar --listed-incremental=/dev/null -xf full/data.tar
tar --listed-incremental=/dev/null -xf differential/data.tar
```

## 4. نسخ احتياطية ليست مجلدا

- **تيليجرام:** كل نسخة احتياطية ملف `.vdb.tar` واحد. استخرجه بـ `tar -xf` فتحصل على المجلد
  الموصوف أعلاه.
- **اللقطة (restic):** اسرد ما يحتويه المستودع، ثم استعد لقطة بمعرّفها:

```
restic -r <repository> snapshots --tag vdbackup
restic -r <repository> restore <id> --target restored
```

- **المرآة:** ملفات عادية، منسوخة كما هي. وحدها ملفات APK مضغوطة (`*.apk.zst`).
- **تصدير الإعدادات:** `vdbackup-config-<date>.tar.zst.age`، يُفتح بالخطوتين 1 و2. وهو يحمل
  بيانات اعتمادك المحفوظة، فعامله كما تعامل كلمة المرور.

## ملاحظات

- تحتفظ الملفات المستخرجة بمساراتها النسبية، سياق SELinux وuid/gid والأوضاع
  موجودة داخل tar (وتُعاد تطبيقها بشكل صحيح فقط عند استعادتك على أندرويد).
- يصف `manifest.json` بدقة ما هو كل ملف وإصدار التطبيق و
  المالك/السياق الأصلي. إنه مصدر الحقيقة. في النسخة الاحتياطية المشفرة يكون البيان
  الكامل هو `manifest.full.age` (فك تشفيره كما في الخطوة 1)، أما `manifest.json` بنصه
  الصريح فليس سوى علامة صغيرة ولا يحمل أي بيانات حساسة.
- لا شيء هنا مرتبط بجهاز محدد: عبارة المرور ذاتها تعمل على أي آلة.

<!-- doc-footer -->

---

> _تم إنشاء هذا التوثيق باستخدام Claude (Anthropic) ويتولى صيانته VD171. التصحيحات والتحسينات مرحّب بها، راجع [CONTRIBUTING.md](CONTRIBUTING.md)._
