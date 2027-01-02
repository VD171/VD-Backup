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

> **Languages:** [English](../AI-AGENTS.md) · العربية · [Čeština](../cs/AI-AGENTS.md) · [Deutsch](../de/AI-AGENTS.md) · [Español](../es/AI-AGENTS.md) · [فارسی](../fa/AI-AGENTS.md) · [Français](../fr/AI-AGENTS.md) · [हिन्दी](../hi/AI-AGENTS.md) · [Bahasa Indonesia](../id/AI-AGENTS.md) · [Italiano](../it/AI-AGENTS.md) · [日本語](../ja/AI-AGENTS.md) · [한국어](../ko/AI-AGENTS.md) · [Nederlands](../nl/AI-AGENTS.md) · [Polski](../pl/AI-AGENTS.md) · [Português](../pt/AI-AGENTS.md) · [Русский](../ru/AI-AGENTS.md) · [Svenska](../sv/AI-AGENTS.md) · [ไทย](../th/AI-AGENTS.md) · [Türkçe](../tr/AI-AGENTS.md) · [Українська](../uk/AI-AGENTS.md) · [Tiếng Việt](../vi/AI-AGENTS.md) · [中文](../zh/AI-AGENTS.md)

---

# تشغيل VDBackup من وكيل ذكاء اصطناعي

صُمم VDBackup بحيث يستطيع مساعد أو وكيل ذكاء اصطناعي إدارة **كل** محتوى
وإجراء في الوحدة دون واجهة رسومية، تماما مثلما يفعل الإنسان عبر الـ WebUI. إن
الـ WebUI ليس إلا أحد عملاء واجهة JSON صغيرة، ووكيلك عميل آخر. استخدم الواجهة،
ولا تكشط الـ WebUI.

## العقد

كل شيء يمر عبر نقطة دخول واحدة، تُشغَّل بصلاحية الجذر على الجهاز:

```
sh /data/adb/modules/vdbackup/scripts/helper.sh <verb> <base64(JSON-args)>
```

- الوسائط كائن JSON واحد، **مُرمَّز بـ base64**، يُمرَّر كرمز argv واحد.
- يطبع الأمر **كائن JSON واحدا** على stdout: `{"ok":true,...}` أو
  `{"ok":false,"code":"ERR_...","message":"..."}`. حلّل ذلك، ولا تكشط النص أبدا.
- العمليات الطويلة (`backup` و`restore` و`import` وكل فعل آخر يُظهر الجدول أدناه أنه يُرجع
  `{ok,opid}`) تجيب بـ `{"ok":true,"opid":"..."}` فورا وتعمل **منفصلة** (تبقى حية حتى لو اختفى
  المستدعي أو الـ WebUI). استطلع تقدمها، فهي لم تنتهِ عندما يعود النداء.
- يأخذ `progress` و`cancel` قيمة **base64 لسلسلة opid الخام**، لا كائن JSON.
- قد تحمل استعادة منتهية `warn` غير قاتل إلى جانب `ok:true`: `WARN_KEYSTORE_SECRETS` (تعذّر إرجاع بعض مفاتيح KeyStore أو حسابات التطبيق، وقد يحتاج المستخدم إلى تسجيل الدخول من جديد) أو `WARN_KEYSTORE_BACKEND_CHANGED` (تغيّرت واجهة KeyStore/KeyMint الخلفية منذ النسخة الاحتياطية، فتلك الأسرار مفقودة حتماً). أظهِره، ولا تعامله كإخفاق. يعني `WARN_ACCESS_NOT_RESTORED` أن التطبيق عاد، لكن أندرويد رفض إعادة وصوله إلى الإشعارات أو إمكانية الوصول، فعلى المستخدم تفعيله من جديد.
- كل عملية تنتهي بنتيجة. العملية المُلغاة تنتهي بـ `done:true` و`ok:false` و`ERR_CANCELLED`، والتي
  مات عاملها (أنهاه النظام مثلا) تنتهي بـ `ERR_WORKER_DIED`.

مساعد صغير لصدفتك:

```sh
b64() { printf '%s' "$1" | base64 -w0; }
H=/data/adb/modules/vdbackup/scripts/helper.sh
sh "$H" backup "$(b64 '{"package":"com.example.app","mode":"full"}')"
```

لتشغيله من محطة عمل، نفّذ ذلك عبر قناة الجذر المعتادة إلى الجهاز
(adb shell بصلاحية الجذر، أو إعداد SSH إلى الجذر). تُرفق الوحدة بملفات ثنائية
مُضمَّنة، لذا لا تحتاج بعد التثبيت إلى **أي إنترنت** للنسخ الاحتياطي والاستعادة
المحليين. وحدها وجهات السحابة (`rclone`/`restic`/ssh) تتصل بالشبكة.

## الأفعال

| الفعل | الوسائط (JSON) | المُرجَع |
|------|-------------|---------|
| `ping` | `{}` | `{ok,version,abi,crypto_ok}` (`crypto_ok` = الأدوات التي يحتاجها التشفير بعبارة المرور موجودة) |
| `overview` | `{user?}` | `{ok:true,apps,instances,path_backups,jobs,backups_size,free,total}` أعداد (الأحجام بالبايت): التطبيقات التي لها نسخ احتياطية، وإجمالي نسخ النسخ الاحتياطية، ونسخ المسارات المستقلة، والمهام المجدولة، وإجمالي حجم النسخ الاحتياطية، والمتاح/الإجمالي لنظام ملفات النسخ الاحتياطية. غير منفصلة، تعود فورا، تستخدمها النظرة العامة للصفحة الرئيسية في الـ WebUI. |
| `config-get` | `{}` | كائن الإعداد الخام، دون غلاف `ok` (`{}` عندما لا يكون أي إعداد مخزّنا بعد) |
| `config-set` | كائن الإعداد، أو المفاتيح المراد تغييرها فقط | `{ok,saved}` يدمج في الإعداد المخزّن، فتبقى المفاتيح التي تحذفها من الطلب. أما القوائم والخرائط الخاصة بكل تطبيق `app_items` و`app_tags` و`app_note` فتُستبدل كاملة، لذا أرسلها تامة: أي إدخال تُسقطه يُزال |
| `keygen` | `{}` | `{ok,created,public}` أو `{ok,exists,public}` ينشئ زوج مفاتيح `age` الخاص بالجهاز، وهو لا يختم إلا السرد المحفوظ على الجهاز للنسخ المشفّرة. النسخ الاحتياطية نفسها تُشفَّر بعبارة مرور، ويُنشأ الزوج تلقائيا عند أول حاجة إليه |
| `list-apps` | `{user?}` | `{ok,source,apps:[{package,label,system,versionCode}]}`. عندما لا يتوفر مساعد إطار العمل (`source:"shell"`) يكون كل إدخال `{package,base}` فقط |
| `installed-packages` | `{}` | `{ok,packages}` أسماء الحزم المثبّتة لدى أي مستخدم في أندرويد، في استدعاء واحد سريع. إذا تعذّرت قراءة أي قائمة يفشل الاستدعاء كله |
| `icon` | `{package,user?,vc?}` | `{ok,package,icon}` (base64 PNG، مُخزَّن مؤقتا لكل package+`vc`) |
| `backup` | انظر أدناه | `{ok,opid}` (منفصل) |
| `restore` | انظر أدناه | `{ok,opid}` (منفصل) |
| `import` | `{from,ref,password,salt,user}` | `{ok,opid}` (منفصل) |
| `import-scan` | `{from,path}` | `{ok,from,backups:[...]}` |
| `progress` | base64(opid) | ملف `progress-<opid>.json` الحي |
| `cancel` | base64(opid) | `{ok,cancelled}` |
| `list-ops` | `{}` | `{ok,ops:[...]}` (إعادة الارتباط بعد إعادة الاتصال) |
| `icons` | `{user?,items:[{package,vc}]}` | `{ok,icons:{<package>:<b64>}}` نسخة الدفعات من `icon`، وتُحذف الحزم التي لا أيقونة لها |
| `list-backups` | `{package?,user?}` | `{ok,backups:[{ref,package,label,versionName,versionCode,created_at,mode,note,tags,pinned,encrypted,locked,items}]}` (`encrypted` = البيانات الوصفية محكمة الإغلاق، `locked` = مشفّرة وهذا الجهاز لا يستطيع قراءة حتى ملخص السرد، مثل نسخة احتياطية من جهاز آخر، وتظل قابلة للاستعادة بعبارة المرور). ويحمل إدخال Mirror أيضا `dest`. ويبيّن `keystore_secrets` و`keystore_backend` هل يحتفظ التطبيق بأسرار KeyStore وعلى أي واجهة خلفية |
| `backup-index` | `{user?}` | `{ok,index:{<package>:<versionCode>}}` خريطة سريعة لأحدث versionCode لكل حزمة، لشارة علامة تبويب التطبيقات ومرشّحها، دون تكلفة `list-backups` كاملة، المرآة (لا versionCode في اسم مجلدها) تُربَط بـ `0`، الذي تعامله الواجهة كمنسوخ احتياطيا، لا كإصدار قديم أبدا |
| `note-set` | `{ref,note?,tags?}` | `{ok}` يضبط أو يمسح الاسم المخصّص لنسخة احتياطية (`note`) و`tags` الحرة، مُخزَّنة في ملف جانبي يرافق النسخة الاحتياطية، وقابلة للبحث من `list-backups`. يجب أن يقع `ref` في المخزن الداخلي أو في وجهة محلية مُهيّأة |
| `pin-set` | `{ref,pinned}` | `{ok,pinned}` تثبيت أو إلغاء تثبيت نسخة احتياطية كي لا يحذفها الاستبقاء (`prune`) أبدا، علامة `.pinned` في مجلد النسخة ترافقها عند التصدير/الاستيراد، بنفس قواعد `ref` الخاصة بـ `note-set` |
| `list-users` | `{}` | `{ok,users:[{id,name}]}` مستخدمو أندرويد في الجهاز (متعدد المستخدمين). |
| `list-dirs` | `{path, files?}` | `{ok,path,parent,dirs:[...],files?:[...]}` المجلدات الفرعية لمسار (منتقي الملفات/المجلدات)، مرّر `files:true` لإدراج الملفات أيضا، للمدخلات التي تختار ملفا. |
| `make-dir` | `{path, name}` | `{ok,path}` ينشئ مجلدا فرعيا في مسار تخزين (إجراء "مجلد جديد" في المنتقي)، محصور في التخزين، ويرفض اسما يحتوي على شرطة مائلة. |
| `path-list` | `{user?}` | `{ok,backups:[{ref,source,created_at,encryption,compression,encrypted,locked}]}` نسخ احتياطية مستقلة لمجلد/ملف. |
| `provenance` | `{}` | بيان تدقيق الثنائيات المضمَّنة (`PROVENANCE.json`). |
| `backup-info` | `{ref,password?}` | `{ok,...}` تفاصيل نسخة احتياطية واحدة كاملة (الإصدار، مصدر التثبيت، الحالة، التاريخ، الوضع، الحجم، العناصر، أعداد الأذونات، الجهاز، `keystore_secrets`، `keystore_backend`). وبالنسبة لنسخة احتياطية مشفّرة تُرجع `encrypted:true` و`unlocked:false` وحقول مستوى الملخص فقط. مرّر عبارة المرور في `password` لقراءة التفاصيل المحكمة الإغلاق دون استعادة (`unlocked:true`، أو `ERR_CRYPTO_PASS` عندما تكون خاطئة). `keystore_secrets` = يحتفظ التطبيق بأسرار خلف مفتاح Android KeyStore لا تستطيع أي نسخة احتياطية حمله، `keystore_backend` = توقيع واجهة KeyStore/KeyMint الخلفية وقت النسخ الاحتياطي |
| `keystore-info` | `{}` | `{ok,backend}` توقيع واجهة KeyStore/KeyMint الخلفية الفعّالة (مثل `teesim:77+trickystore`، أو `stock`). تبديل الواجهة الخلفية يُبطل كل مفتاح سُكّ تحت القديمة، فتُسجَّل التطبيقات ذات الأسرار المستندة إلى KeyStore (تسجيلات الدخول) خروجها، استخدم هذا لتُظهر للمستخدم ما تعتمد عليه تلك الأسرار. |
| `backup-icon` | `{ref}` | `{ok,icon}` base64 PNG من البيان (يعمل عندما يكون التطبيق غير مثبّت) |
| `backup-icons` | `{refs:[...]}` | `{ok,icons:{<ref>:<b64 or "">}}` `backup-icon` بالدفعة، `""` = لا أيقونة، تُترك مراجع ref المجهولة |
| `delete-backup` | `{ref,force?}` | `{ok,deleted}` (يجب أن يكون ref ضمن دليل النسخ الاحتياطية). يرفض بالرمز `ERR_BASE_IN_USE` إذا كانت نسخ تفاضلية مبنية عليها، ومع `force:true` تُحذف على أي حال. |
| `prune` | `{package,user?,keep}` | `{ok,pruned:[...]}` الاحتفاظ بأحدث N من حزمة. يعمل على المخزن الداخلي فقط: النسخ المحفوظة في وجهة محلية أخرى أو في وجهة بعيدة لا تُقلَّم أبدا. وتُحفظ دائما النسخ المثبَّتة، وأي نسخة Full ما زالت نسخة Differential تحتاجها |
| `integrity-sweep` | `{user?}` | `{ok,opid}` (منفصل) يعيد فحص كل نسخة تطبيق Full وDifferential مخزّنة، والنسخ الخاصة ونسخ المجلدات ونسخ /data/adb ونسخ خزنة KeyStore، في المخزن الداخلي وفي الوجهات المحلية. تُعاد تجزئة أرشيفات النسخة غير المشفّرة ومطابقتها مع المجاميع الاختبارية المسجّلة وقت الكتابة، وتُختبر ملفات APK فيها، التي لا مجموع اختباري مسجّلا لها، بحثا عن التلف. أما النسخة المشفّرة (بلا عبارة مرور) فتُفحص بحثا عن ملفات فارغة، وعن أرشيفات بيانات مفقودة إذا كان هذا الجهاز هو من أنشأها. لا يشمل ذلك نسخ Mirror. للقراءة فقط، ينتهي دائما بنجاح، تهبط الحصيلة في `sweep_result.json`، اقرأها بـ `sweep-result` |
| `sweep-result` | `{}` | `{ok,result}` حصيلة آخر مسح سلامة (`{checked,ok,failed:[{package,backup,problem}]}`)، أو `result:null` إذا لم يُشغَّل أي مسح |
| `log-read` | `{limit?}` | `{ok,entries:[...]}` سجل التدقيق، الأحدث أولا |
| `log-export` | `{user?}` | `{ok:true,path}` (المسار المطلق لملف `.txt` مكتوب داخل دليل النسخ الاحتياطية) أو `{ok:false,code:"ERR_LOG_EXPORT"}`. يكتب ترويسة للبناء/الجهاز وآخر 200 إدخال من سجل النشاط وأحدث سجلات العمليات ولقطات التقدم في ملف نصي واحد مرئي للمستخدم من أجل تقرير خطأ. تُحجب أسماء التطبيقات والوجهات والمسارات. غير منفصل، يعود فورا. |
| `log-clear` | `{}` | `{ok,cleared}` يمسح سجل النشاط (`audit.jsonl`)، مع الإبقاء على ختم واحد يسجّل المسح ووقته، كي يكون المسح نفسه قابلا للتدقيق |
| `special-categories` | `{user?}` | `{ok,categories:[{id,available}]}` (messages/rcs/contacts/wifi/bluetooth/calendar/wallpaper/dns/system_settings، والأخيرة تحمل أيضا العلامة `opt_in`) |
| `special-backup` | `{categories,compression?,encrypt_data?,password?,portable?,system_settings?,dest?,user?}` | `{ok,opid}` نسخ احتياطي على مستوى النظام (منفصل). يمكن أن يكون `dest` وجهة محلية مثل بطاقة SD، أما الوجهة السحابية فتُرفض بـ `ERR_DEST_INCOMPAT`، ووحدة التخزين القابلة للإزالة غير الموصولة بـ `ERR_DEST_AUTH`. وتحتاج الفئة `system_settings` أيضا إلى `system_settings:true`، انظر أدناه |
| `special-restore` | `{ref,confirm:true,categories?,password?,system_settings?,user?}` | `{ok,opid}` (يتطلب إعادة تشغيل، `confirm` يفعّله). يستعيد إلى المستخدم الذي أُنشئت النسخة له، ولا يُستخدم `user` إلا عندما لا تسجّل النسخة مستخدما |
| `special-list` | `{user?,dest?}` | `{ok,backups:[{ref,created_at,categories,encrypted,locked}]}` المخزن الداخلي، أو الوجهة المحلية المذكورة في `dest` |
| `special-import` | `{ref,categories?,password?,user?}` | `{ok,opid}` (منفصل) دمج عبر الأجهزة للملفات الجانبية `sms`/`calls`/`calendar` لنسخة خاصة (داخلية أو في وجهة محلية) في موفّري الجهاز الحاليين عبر `content insert`، وهو إضافي فيمكنه تكرار الصفوف. الصف الذي يحمل نصّه فاصل أسطر، أو الذي يرفضه الموفّر، يُتخطّى ويُحسب. لا تجلب `contacts` إلا سجل المكالمات، أما إدخالات جهات الاتصال و`rcs` فغير مدعومة ويُبلَّغ عنها كذلك، تهبط حصيلة كل فئة في `import_result.json`، اقرأها بـ `import-result` |
| `import-result` | `{}` | `{ok,result}` حصيلة آخر استيراد خاص عبر الأجهزة (`{imported:[{category,status,count,skipped}]}`، و`status` هو `imported` أو `locked` أو `unsupported` أو `no_calendar`)، أو `result:null` إذا لم يُشغَّل أي استيراد |
| `path-backup` | `{path,compression?,encrypt_data?,password?,dest?,user?}` | `{ok,opid}` نسخ احتياطي لأي مسار مطلق بصيغة `tar.zst`+`manifest.json` تحت `.paths/` (منفصل). يُشفَّر عندما تكون `encrypt_data` صحيحة أو عند إرسال `password` |
| `path-restore` | `{ref,confirm:true,password?}` | `{ok,opid}` استعادة نسخة مسار إلى موقعها الأصلي (`confirm` يفعّلها، منفصل) |
| `adb-list` | `{path?}` | `{ok,path,entries:[{name,type,size,has_children}]}` مستوى كسول واحد من شجرة /data/adb (الافتراضي `/data/adb`)، للمنتقي. |
| `adb-du` | `{path}` | `{ok,path,size}` حجم بالبايت تعاوديا لشجرة فرعية واحدة من /data/adb، عند الطلب. |
| `adb-backup` | `{paths?,exclude?,compression?,encrypt_data?,password?,dest?}` | `{ok,opid}` نسخ احتياطي لـ /data/adb، كليا (احذف `paths`) أو المسارات الفرعية المختارة، بأمانة SELinux/المالك لكل ملف، تحت `.adb/` (منفصل) |
| `adb-restore` | `{ref,paths?,confirm:true,password?}` | `{ok,opid}` استعادة نسخة /data/adb فوق الشجرة الحية، كليا أو المسارات الفرعية المختارة، مع الحفاظ على سياق كل ملف (ليس chcon شاملا أبدا)، `confirm` يفعّلها (منفصل) |
| `adb-backups` | `{}` | `{ok,backups:[{ref,created_at,mode,paths,encryption,encrypted,locked}]}` نسخ نظام ملفات /data/adb الاحتياطية. |
| `adb-index` | `{ref,password?}` | `{ok,lines:[...]}` قائمة الملفات المسهبة المخزّنة لنسخة، لمنتقي شجرة الاستعادة. النسخة المشفّرة تحكم إغلاق هذه القائمة أيضا، فتحتاج إلى `password`. |
| `keystore-backup` | `{password}` | `{ok,opid}` يأخذ لقطة من KeyStore الجهاز (`/data/misc/keystore`) + تشفير الواجهة الخلفية KeyMint النشطة كوحدة واحدة، مُشفّرة دائما بعبارة مرور (مادة مفاتيح خام)، تحت `.keystore/` (منفصل). مادة استرداد للجهاز كي تنجو تسجيلات دخول التطبيقات المرتبطة بـ KeyStore من المسح. |
| `keystore-restore` | `{ref,confirm:true,password}` | `{ok,opid}` يستعيد خزنة. يرفض بـ `ERR_KS_BACKEND_MISMATCH` إذا تغيّرت الواجهة الخلفية (لن تُفكّ المفاتيح)، يأخذ لقطة من مخزن المفاتيح الحالي للتراجع، ويطبّق التبديل عند إعادة التشغيل التالية (post-fs-data، قبل أن يفتح keystore2 قاعدة البيانات db). ينتهي بـ `WARN_KS_REBOOT`. مع قفل شاشة مختلف أو تثبيت مختلف، تعود مفاتيح التطبيقات المثبّتة فقط، مباشرة أثناء التشغيل، وينتهي بـ `WARN_KS_APPS`، أو بـ `ERR_KS_OTHER_LOCK` عندما لا تستطيع الخزنة تمييز التطبيقات. `confirm` يفعّله (منفصل). |
| `keystore-backups` | `{}` | `{ok,backend,backups:[{ref,created_at,keystore_backend,sha256}]}` نسخ الخزنة المحلية + الواجهة الخلفية العاملة الآن. |
| `keystore-safeguard` | `{}` | `{ok,saved\|skipped}` يصنع لقطة استباقية محلية بصلاحية الجذر فقط keep-last-N بحالة جيدة معروفة لمخزن المفاتيح (+ تشفير الواجهة الخلفية)، مُزال التكرار بـ sha. يُشغّل عند الإقلاع بواسطة `service.sh`، إلغاء الاشتراك عبر الإعداد `keystore_safeguard=false`، والعمق عبر `keystore_safeguard_keep` (الافتراضي 3). |
| `keystore-safeguards` | `{}` | `{ok,backend,safeguards:[{ref,ts,backend,size}]}` اللقطات الاستباقية (الأحدث أولا). |
| `keystore-safeguard-restore` | `{ref,confirm:true}` | `{ok,opid}` يستعيد لقطة استباقية (نفس حاجز الواجهة الخلفية + التراجع + التطبيق عند الإقلاع مثل `keystore-restore`). ينتهي بـ `WARN_KS_REBOOT` (منفصل). |
| `keystore-app-check` | `{package,user?}` | `{ok,keystore}` فحص مسبق للقراءة فقط: ما إذا كان تطبيق مثبّت يحتفظ بأسرار مستندة إلى KeyStore (علامة `shared_prefs` أو مفتاح `keystore2` لـ uid الخاص به)، حتى يتمكّن حوار النسخ الاحتياطي من التحذير قبل النسخ، لا في تفاصيل النسخة بعده فقط. |
| `sysmount-status` | `{}` | `{ok,nomount,nm,ksu,live_capable,metamodule}` (`metamodule` = الوحدة الفوقية النشطة للضمّ، فارغة إن لم يُعثر على أي منها) |
| `sysmount-add` / `sysmount-del` / `sysmount-list` | `{package,priv?,force?}` | ضمّ تطبيق مثبّت كتطبيق نظام (وحدة فرعية systemless، حي عبر NoMount وإلا في الإقلاع التالي)، `priv:true` يخدمه من `/system/priv-app` ويكتب تلقائيا قائمة سماح privapp-permissions الخاصة به. يُرجع `sysmount-add` الكائن `{ok,package,location,live,reboot_needed,install_source,install_source_opid,privapp_perms,hide_hint}` ويمسح أيضا مصدر التثبيت المسجّل للتطبيق. ويُرجع `ERR_SYSMOUNT_BUSY` أثناء تنفيذ تغيير ضمّ آخر، و`ERR_ALREADY_MOUNTED` (مع `by` و`sub`) حين تكون الحزمة مضمومة بالفعل في الحاوية المشتركة، مرّر `force:true` لاستبدالها. يزيل `sysmount-del` ضمًّا واحدا، وإن كان الأخير دمّرت حاوية الضمّ الفارغة نفسها (`container_removed:true`) (`sysmount-list`: `{ok,mounts:[{package,sub}]}`) |
| `sysmount-verify` | `{package?}` | `{ok,verifies:[{package,sub,ctx_ok,mounted_system,reboot_pending,healthy}]}` صحة كل ضمّ (الكل أو واحد): `ctx_ok` هو تسمية SELinux `system_file` التي يحتاجها PMS، و`mounted_system` هو ما إذا كان PMS يخدمه بالفعل من `/system`، و`reboot_pending` هو انتظار إعادة الإقلاع. مصدر التثبيت (العلامة الكاشفة) يُفحَص عبر `install-source-status` |
| `sysmount-gc` | `{}` | `{ok,container_removed}` إصلاح ذاتي: إزالة حاوية الضمّ إذا لم يبقَ أي تطبيق مضموم (مثلا إذا حذف المستخدم التطبيقات المضمومة يدويا). يعمل عند الإقلاع وقابل للاستدعاء من الواجهة |
| `hma-status` | `{packages:[...]}` | `{ok,hma_installed,config,results:[{package,hidden}]}` للقراءة فقط: هل الحزم المعطاة مُهيّأة لتُخفى في HMA-OSS؟ تكون الحزمة `hidden` إذا كانت في `appList` لقالب قائمة سوداء أو في أي `extraAppList` خاص بهدف ضمن الإعداد الحي. لا يغيّر HMA-OSS أبدا (الإخفاء يبقى مهمة المستخدم)، يُستخدم للتحقق والتنبيه لا للتصرّف |
| `sysmount-migrate` | `{}` | `{ok,migrated}` مرة واحدة وغير متكرّر الأثر: نقل عمليات الضمّ من الوحدة القديمة الخاصة بكل أداة إلى وحدة الأسطول المشتركة `vdsysmount` (كلتا وحدتَي VD تضمّان هنا). تحوّلات NoMount حية، وحدة التراكب الوصفية تأخذ إعادة الإقلاع التالية (الوحدة القديمة موسومة للإزالة). يعمل عند الإقلاع |
| `sysmount-apk` | `{apk,splits?,priv?,package?,force?}` | ضمّ ملف APK من خارج المتجر مباشرة كتطبيق نظام دون تثبيته أولا (`splits` مصفوفة مسارات APK المقسَّمة تُضَمّ بجانب الأساس، `force:true` يستبدل ضمًّا موجودا وإلا يُرجِع `ERR_ALREADY_MOUNTED` مع `by` و`sub`) (بلا pm-install، بلا إدخال في /data)، والضمّ الجديد لا يسجّل أي مصدر تثبيت فيبدو مدمجا، `priv:true` يخدمه من `/system/priv-app` لكنه لا يُولّد تلقائيا قائمة سماح privapp-permissions (الحزمة غير مثبَّتة أولا)، يُسمّى مجلد الضمّ باسم `package` حين يُعطى وإلا باسم ملف APK الأساسي. يُرجِع `{ok,folder,location,live,reboot_needed,privapp_autogen,hide_hint}`، `hide_hint` يطلب من الواجهة اقتراح إخفاء تطبيق النظام الجديد عبر HMA-OSS ومسار ضمّه عبر SUSFS |
| `install-source-status` | `{package}` | `{ok,installer,initiating,originating,package_source,system,system_mounted,is_tell}` مصدر التثبيت الحي لتطبيق وما إذا كان علامة كاشفة (تطبيق نظام لا يزال يحمل مثبِّت متجر)، للقراءة فقط، واحد لكل المستخدمين |
| `install-source` | `{package,mode:"clear"\|"store",installer?}` | `{ok,opid}` تعيين أو مسح مصدر التثبيت المسجَّل لتطبيق مثبَّت (منفصل). `clear` يجعله يبدو كتطبيق نظام، و`store` يضبط المثبِّت والحزمة المُبادِرة على متجر Play. تُنسَخ قاعدة بيانات الحزم احتياطيا أولا، يسري بعد إعادة التشغيل |
| `verifier-health` | `{}` | `{ok,package_verifier_enable,user_consent,adb_installs,is_tell}` تقرير للقراءة فقط عن إعدادات مُدقّق وقت التثبيت، تكون `is_tell` صحيحة حين يكون المقبض القديم `package_verifier_enable` موجودا وليس `1` (علامة أمانة قد يتركها بناء أقدم)، قابل للتنظيف إلى حالة الغياب القياسية |
| `verifier-clean` | `{}` | `{ok,cleaned}` بتشغيل المستخدم فقط (لا تلقائيا أبدا): يحذف إعداد `package_verifier_enable` القديم المتبقّي كي يعود إلى الغياب القياسي، وتُترك المقابض الحديثة دون مساس |
| `companion-status` / `companion-install` | `{}` | حالة مرافق Google Drive `{ok,installed,bundled,versionCode}` / التثبيت عند الطلب `{ok,installed,hma}` |
| `telegram-check` | `{}` | `{ok,is_auth}` حالة جلسة تيليجرام، مع الحساب والقناة بعد تسجيل الدخول. `is_auth:true` يعني أن الدخول مسجَّل، أما `ok:true` وحدها فلا تعني ذلك |
| `telegram-send-code` / `telegram-sign-in` | `{phone}` / `{phone,code,password?}` | تسجيل الدخول إلى تيليجرام، يُرجِع `sign-in` قيمة `2FA_REQUIRED` إذا كان الحساب يستخدم المصادقة الثنائية ولم يُمرَّر `password` |
| `telegram-logout` | `{}` | `{ok,loggedout}`، إنهاء جلسة تيليجرام |
| `telegram-list` | `{}` | `{ok,backups:[{message_id,name,size,date}]}`، النسخ المخزّنة في قناة تيليجرام (الأسماء `<pkg>__<ts>_<vc>.vdb.tar`) |
| `telegram-pull` | `{message_id,name,user?}` | `{ok,opid}` يُنزّل نسخة من تيليجرام إلى التخزين المحلي (detached)، ثم تُستعاد عبر مسار `restore` المعتاد |
| `telegram-delete` | `{message_id}` | `{ok,deleted:[...]}` يحذف نسخة من قناة تيليجرام عبر `message_id` (دُفعة: مفصولة بفواصل) |
| `rclone-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,rref,package,tsvc,kind?,name?}]}`، نسخ Full المخزَّنة عن بُعد فقط على وجهة rclone (‏`dest` هو معرّف الوجهة، و`rref` هو `<pkg>/<ts_vc>`). وتأتي المرآة الموجودة هناك مع `mode:"mirror"` و`user` الخاص بها، واسم الحزمة في `rref`. الوجهة التي لا نسخ فيها بعد تُرجع قائمة فارغة، والتي تفشل تُرجع `ERR_DEST_UNREACH` أو `ERR_DEST_TIMEOUT` أو `ERR_DEST_AUTH` (رُفض تسجيل الدخول) أو `ERR_DEST_DENIED` أو `ERR_DEST_PATH`. و`timeout` بالثواني (الافتراضي 30) |
| `rclone-pull` | `{dest,rref,user?}` | `{ok,opid}` يُنزّل نسخة rclone مخزَّنة عن بُعد فقط إلى التخزين المحلي (detached)، ثم تُستعاد عبر مسار `restore` المعتاد |
| `rclone-delete` | `{dest,rref}` | `{ok,deleted}` يحذف نسخة واحدة من جهاز rclone بعيد، يجب أن يكون `rref` بالضبط `<pkg>/<ts_vc>`. ولحذف مرآة، أرسل `{dest,rref:"<pkg>",mode:"mirror",user?}` |
| `snapshot-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,snapshot,sid,package,tsvc,host,user,size}]}` لقطات restic التي صنعتها هذه الأداة على وجهة restic (‏`dest` هو معرّف الوجهة، و`snapshot` هو المعرّف القصير لـ restic، و`package` يأتي من وسم اللقطة لكل حزمة). تدمج الـ WebUI هذه مع قوائم rclone وDrive |
| `gdrive-list` | `{dest}` | `{ok,dest,backups:[{dest,rref,package,tsvc,folder}]}` نسخ Full المخزَّنة على وجهة Google Drive (عبر تطبيق المرافق)، `rref` هو `<pkg>/<ts_vc>` و`folder` هو معرّف مجلد Drive الذي يأخذه `gdrive-pull`/`gdrive-delete`، أو `{ok:false,code:"ERR_DRIVE"}` |
| `gdrive-pull` | `{dest,rref,folder,user?}` | `{ok,opid}` (منفصل) يُنزّل نسخة Drive مخزَّنة عن بُعد فقط إلى التخزين المحلي (‏`rref` هو `<pkg>/<ts_vc>`، و`folder` هو معرّف مجلد Drive من `gdrive-list`)، ثم تُستعاد عبر مسار `restore` المعتاد |
| `gdrive-delete` | `{dest,folder}` | `{ok,deleted}` يحذف نسخة واحدة من وجهة Google Drive عبر معرّف مجلد Drive `folder` الخاص بها |
| `dests-list` / `dest-add` / `dest-test` / `dest-del` | `{}` / `{id,type,...}` / `{id,timeout?}` / `{id,force?}` | إدارة الوجهات. `type` هو `local` (`path`) أو `rclone` (`remote`، `path?`) أو `restic` (`repo`، `password`) أو `gdrive` (`path?`) أو `telegram` (`path?` = اسم القناة أو معرّفها). يُرجع `dests-list` الكائن `{ok,dests:[...]}`، ويُرجع `dest-add` الكائن `{ok,saved,removable}` (`removable:true` = بطاقة SD أو محرك USB غير مشفّر)، ويُرجع `dest-test` الكائن `{ok,reachable}`، ويرفض `dest-del` حذف وجهة محلية ما زالت تحوي نسخ تطبيقات بـ `ERR_DEST_HAS_BACKUPS` ما لم تُمرَّر `force:true` |
| `remote-add` / `remote-list` / `remote-del` | `{name,backend,params:{...}}` | إدارة أجهزة rclone البعيدة (تنشئ إدخال `rclone.conf` الذي تشير إليه وجهة من نوع `type:"rclone"`)، قد يكون `backend` أي backend من rclone، بلا قائمة سماح (`{ok,name,backend}` / `{ok,remotes:[{name,type}]}` / `{ok,deleted}`) |
| `remote-authorize` | `{backend,client_id?,client_secret?}` | `{ok:true,url}` (فتح المحرك بالفعل متصفح الهاتف على عنوان الموافقة ذاك عبر نية Android VIEW) أو `{ok:false,code:"ERR_AUTHORIZE"}`. يشغّل `rclone authorize <backend>` على خادم رد نداء محلي (`127.0.0.1:53682`) من أجل OAuth على الجهاز. |
| `remote-authorize-poll` | `{}` | `{ok:true,done:false,url}` أثناء الانتظار، و`{ok:true,done:true,token}` بمجرد موافقة المستخدم (الـ `token` الذي يُمرَّر إلى `remote-add`)، أو `{ok:false,code:"ERR_AUTHORIZE"}`. |
| `remote-authorize-cancel` | `{}` | `{ok:true,cancelled:true}`، يوقف عملية تفويض معلّقة. |
| `cloud-status` | `{}` | `{ok,rclone,restic,fetchable,size}` (هل الملفان الثنائيان `rclone`/`restic` موجودان، هل تستطيع هذه النسخة `lite` جلبهما، وحجم التنزيل بالبايت) |
| `cloud-fetch` | `{}` | `{ok,opid}` (منفصل) تنزيل+تحقق+تثبيت إضافة `rclone`/`restic` على نسخة `lite` |
| `schedule-set` / `schedule-list` / `schedule-delete` | انظر أدناه | مهام مجدولة (نسخ احتياطي أو استعادة، تستهدف تطبيقا واحدا أو مجموعة أو كل التطبيقات) (`{ok,job}` / `{ok,jobs:[...]}` / `{ok,deleted}`) |
| `scheduler-tick` | `{}` | `{ok,now,checked,ran,auto}` يشغّل المهام المستحقة + يطبّق الاستبقاء + مراقب النسخ التلقائي (نبضة الإقلاع تستدعي هذا). يُرجع `{ok,skipped:"ce_locked"}` قبل أول فتح للقفل |
| `update-check` | `{timeout?}` | `{ok,current_version,current_code,latest_version,latest_code,update_available,zipUrl,changelog,notes}` (غير منفصل، يعود فورًا، `ERR_UPDATE_CHECK` عند الفشل، انظر أدناه) |
| `backup-batch` | `{packages:[...], ...backup args}` | `{ok,opid}` (detached) ينسخ احتياطيًا تطبيقات كثيرة في عملية منفصلة واحدة، يحمل التقدم `n`/`of`. فشل تطبيق واحد لا يوقف الدفعة. |
| `restore-batch` | `{refs:[...],batch_password?,ssaid_pkgs?, ...restore args}` | `{ok,opid}` (منفصل) يستعيد نسخًا كثيرة في عملية منفصلة واحدة، يحمل التقدم `n`/`of`. فشل تطبيق واحد لا يوقف الدفعة. تُجرَّب `batch_password` على التطبيقات التي لا تعمل عبارة مرورها المخزّنة، وتسرد `ssaid_pkgs` التطبيقات الوحيدة التي يُستعاد SSAID الخاص بها. |
| `list-volumes` | `{}` | `{ok,volumes:[{path,removable,id?}]}` وحدات التخزين لمنتقي المجلدات: الداخلي بالإضافة إلى بطاقة SD / USB القابلة للإزالة. |
| `config-export` | `{password,dest?}` | `{ok,opid}` (منفصل) يصدّر الإعدادات والمهام والوجهات وبيانات الاعتماد والمفاتيح إلى ملف واحد مشفَّر بعبارة مرور تحت `.export/` في مجلد النسخ، أو في الوجهة المحلية المذكورة في `dest` (تُرفض الوجهة السحابية). لا يُضمَّن تسجيل الدخول إلى تيليجرام. |
| `config-import` | `{ref,password}` | `{ok,opid}` (منفصل) يدمج ملف إعدادات مُصدَّرًا في هذا الجهاز. تُستبدل الإدخالات التي تحمل الاسم نفسه بالمستوردة، ويبقى كل ما عداها. ويبقى مفتاح التشفير الخاص بهذا الجهاز، ويُضاف إليه المفتاح المستورد. |
| `config-exports` | `{dest?}` | `{ok,exports:[{ref,name,size}]}` يسرد ملفات الإعدادات المشفَّرة المتاحة للاستيراد. |
| `wipe-credentials` | `{}` | `{ok,wiped}` يزيل كل بيانات الدخول المخزّنة: كلمات مرور الوجهات وعبارات المرور الافتراضية ووجهات rclone البعيدة وجلسة تيليجرام ومفتاح تشفير الجهاز. تبقى الوجهات والمهام والنسخ. |
| `reset-data` | `{config?,backups?}` | `{ok,reset}` يبدأ من جديد، ولا يمكن التراجع عنه (تطلب الـ WebUI تأكيدا صريحا). لا يحذف إلا حالة الوحدة نفسها وبيانات اعتمادها ومجلدات نسخها الاحتياطية المحلية. ولا يمسّ أبدا ما هو مخزَّن في وجهة سحابية بعيدة. `backups:true` يحذف مجلدات النسخ الاحتياطية المحلية. و`config:true` يحذف إعداد هذه الوحدة ووجهاتها ومهامها ومفاتيحها وبيانات اعتمادها، بما فيها بيانات الدخول إلى rclone وجلسة تيليجرام المخزّنة على هذا الجهاز. و`reset` يسمّي ما مُسح |
| `pass-set-global` | `{password}` | `{ok,set}` يخزّن (أو، بـ `password` فارغة، يمسح) عبارة المرور الافتراضية العامة للنسخ الاحتياطي، بصلاحية الجذر فقط وللكتابة فقط، لا تُرجَع القيمة أبدا، و`set` يخبر ما إذا كانت واحدة مخزَّنة الآن |
| `pass-set-app` | `{package,password}` | `{ok,set}` يخزّن أو يمسح عبارة مرور افتراضية لكل تطبيق (‏`password` فارغة تمسح)، تُستخدم لتلك الحزمة حين لا تُعطى عبارة مرور صريحة |
| `pass-status` | `{package?}` | `{ok,global,app}` ما إذا كانت عبارة مرور افتراضية عامة مخزَّنة، وحين تُعطى `package`، ما إذا كان لذلك التطبيق عبارته الخاصة، قيم منطقية فقط، لا عبارة المرور نفسها أبدا |
| `log-prune` | `{}` | `{ok,pruned}` يقلّم سجلات العمليات المنتهية منذ زمن، ويحدّ من سجل التدقيق، ويزيل الأيقونات القديمة (تستدعيه خدمة الإقلاع). |
| `sanitize` | `{}` | `{ok,sanitized}` يعيد تأكيد ظهور مجلدات النسخ الاحتياطي (0755) عبر كل مستخدم أندرويد، حتى يتمكن مدير الملفات من فتح مجلدات تركتها نسخة جذر خام أو نسخة احتياطية سابقة لـ v1.03.2 متاحة للمالك فقط، ويُبقي المجلدات خارج معارض الصور. |
| `boot-sweep` | `{}` | `{ok,reaped}` يجمع البقايا من نسخة احتياطية قوطعت أو أُنهيت بالقوة (تستدعيه خدمة الإقلاع)، أما النسخة الاحتياطية التي تفشل أو تُلغى فيتولى عاملها الخاص تنظيفها بالفعل. |
| `sysrestore-sweep` / `keystore-vault-apply` | لا شيء | خطافا إقلاع، لا يُقصد أن يستدعيهما وكيل: الأول يطبّق بيانات استعادة-كتطبيق-نظام معلّقة، والثاني يبدّل إلى خزنة KeyStore جهّزها `keystore-restore` |

> عمليات ضمّ تطبيقات النظام تعيش في وحدة الأسطول المشتركة `/data/adb/modules/vdsysmount` (وحدة حمولة محايدة تُزرَع متطابقة بايتا ببايت من قِبل أي وحدة VD تضمّ أولا). يُحفَظ مصدر كل ضمّ تحت `vdsysmount/.vdmeta/<sub>/<pkg>` (خارج شجرة `system/` المتراكبة)، وتدمّر الوحدة نفسها بمجرد ألا يبقى أي تطبيق مضموم، من أي من الأداتين.

### حقول `progress`

استطلاع `progress` يُرجع ملف `progress-<opid>.json` الحي للعملية. هذه هي **الحقول الأساسية** (يُحذف `item` بمجرد انتهاء العملية):

| الحقل | النوع | المعنى |
|-------|------|---------|
| `opid` | string | معرّف العملية |
| `percent` | int | نسبة الإنجاز 0-100 |
| `phase` | string | تسمية الطور الحالي |
| `item` | string | نوع العنصر الجاري معالجته |
| `done` | bool | يصير true عند كتابة نهائية (finish / dry-run / restore-test) |

تضيف الكتابة النهائية `ok` (bool) و`code` (`ERR_NONE` عند النجاح) وأحيانا `warn`.

قد تحمل العملية الجارية أيضا هذه الحقول الحية **الاختيارية**. تكون غائبة أو فارغة عند عدم
المعرفة، و**تُحذَف في الكتابات النهائية** (تحتفظ الدُفعة
المنتهية بـ `n` و`of`):

| الحقل | النوع | المعنى |
|-------|------|---------|
| `rate` | string | سرعة النقل، مثل `"4.2 MiB/s"` (فارغ = غير معروف) |
| `eta` | string | الوقت المتبقي المقدَّر، مثل `"1m12s"` (فارغ = غير معروف) |
| `n` | int | فهرس العنصر الحالي (0 = غير معروف) |
| `of` | int | إجمالي عدد العناصر (0 = غير معروف) |
| `cur` | string | اسم العنصر الحالي (فارغ = لا شيء) |

تملأ عمليات نقل rclone الحقلين `rate`/`eta` (تأتي النسبة من rclone)، وتملأ نسخ Full المحلية
`n`/`of`/`cur`، وتملأ الدُفعة `eta` بتقديرها الخاص. وتشمل تسميات الأطوار طور ختم المجموع
الاختباري **`verified`**، ولعمليات النقل السحابي الطورين **`transfer`** و **`mirror <item>`**.

### وسائط `backup`

```json
{
  "package": "com.example.app",
  "user": 0,
  "mode": "full",                 // full | snapshot | mirror | differential
  "compression": "zstd:10",       // none | lz4 | zstd[:N] | gzip
  "items": ["apk","data","data_de","obb","external","media"],
  "encrypt_data": false,
  "encrypt_apk": false,
  "password": "...",              // مطلوبة عندما تكون encrypt_data أو encrypt_apk بقيمة true،
                                  // ما لم تكن عبارة مرور افتراضية مخزّنة
  "dest": "local",                // local | <destination id>
  "verify": true,                 // إعادة حساب تجزئة كل أرشيف مقابل البيان (مفعّل افتراضيا لـ Full)
  "dry_run": false,               // true = الإبلاغ عن خطة الأحجام، دون كتابة أي شيء
  "ssaid": false,                 // باختيار صريح، انظر أدناه
  "netpolicy": false,             // باختيار صريح، سياسة الشبكة الخاصة بالتطبيق
  "manual": false                 // true = نسخة تفاعلية واحدة، تُبقي هذه العناصر بالضبط
                                  // عند الحذف أو false تتجاوز config.app_items (خريطة عناصر لكل تطبيق)
                                  // هذه المجموعة في التشغيل الجماعي والتلقائي والمجدول
}
```

طلب التشفير دون عبارة مرور، ودون عبارة افتراضية مخزّنة، يفشل بـ `ERR_CRYPTO_PASS`. ولا يُكتب شيء
دون تشفير: الوضع الذي لا يمكن تشفيره يرفض المهمة بـ `ERR_MIRROR_ENC` أو `ERR_DIFF_ENC`.

يأخذ `restore`/`import` قيمة `{ref}` (دليل نسخة احتياطية / مرجع مسح). كما يقبل
`restore`: `"items"` (مجموعة فرعية من أنواع عناصر النسخة الاحتياطية المراد استعادتها،
احذفه للكل، وتُرفض القائمة الفارغة بـ `ERR_RESTORE`)، و`"test": true` (يستخرج إلى دليل مؤقت ويتحقق، دون المساس بالتطبيق الحي)،
و`"password"` لنسخة احتياطية مشفرة،
و`"ssaid"` و`"netpolicy"` (كلاهما باختيار صريح)، وخياري مصدر التثبيت `"spoof_installer"` (افتراضيه من الإعداد،
يضبط المثبّت على متجر Play وقت التثبيت) و`"deep_spoof": true` (متقدم باختيار صريح، يزيّف
أيضا الحزمة المُبادِرة ومصدر الحزمة بتحرير قاعدة بيانات الحزم، ويُطبَّق بعد إعادة التشغيل)، و`"as_system": true` (ضمّ ملف/ملفات APK المنسوخة احتياطيا كتطبيق نظام بدلا من تثبيتها، فيصير التطبيق تطبيق نظام عند إعادة التشغيل التالية، حين يطبّق خطاف إقلاع البيانات المنسوخة احتياطيا بوصفها استعادة بيانات-فقط، أما البيانات المشفرة فلا تؤجَّل وتُستعاد يدويا بعد إعادة التشغيل)، و`"data_only": true` (استعادة البيانات فقط إلى تطبيق موجود بالفعل، يستخدمها خطاف الإقلاع ذاك). و`sysrestore-sweep` هو خطاف الإقلاع نفسه (يُشغَّل من service.sh عند الإقلاع، مطبّقا كل استعادة-كنظام معلّقة بمجرد أن يحصل التطبيق على uid).
ويأخذ `import` القيمة `"from": "neo" | "databackup"`، ومن أجل نسخة Neo مشفرة، القيمة
`"password"`.

تُستعاد اللقطة أو المرآة بالوجهة والحزمة، دون `ref`: أرسل
`{"mode":"snapshot","dest":"<id>","package":"com.example.app","snapshot":"<id>"}` (احذف
`snapshot` لأخذ أحدث لقطة لتلك الحزمة) أو
`{"mode":"mirror","dest":"<id>","package":"com.example.app"}`، مع `"user"` عندما لا يكون المستخدم
هو المالك. وتراعي المرآة أيضا `"items"`. في وجهة مشتركة يكون لكل مستخدم Android نسخة Mirror منفصلة من التطبيق.
`"test": true` مخصص لنسخة احتياطية لها `ref`، وترفضه اللقطة أو المرآة بـ `ERR_INVALID_ARGS`.
تتحقق الاستعادة من كل شيء قبل أول تغيير: يفشل نقص المساحة بـ `ERR_RESTORE_SPACE`، ويفشل خلوّ النسخة من كل
`items` المطلوبة بـ `ERR_NO_ITEMS`، وفي الحالتين يبقى التطبيق دون مساس.

### وسائط `schedule-set`

تختار المهمة المجدولة **هدفا واحدا** و**إجراء** واحدا:

```json
{
  "id": "nightly-games",
  "action": "backup",             // "backup" (الافتراضي) | "restore"
  "package": "com.example.app",   // تطبيق واحد   (أو)
  "packages": ["com.a","com.b"],  // مجموعة تطبيقات   (أو)
  "all": true,                    // كل التطبيقات التي ثبّتها المستخدم، ما عدا قائمة التطبيقات المستبعَدة
  "user": 0,                      // مستخدم Android واحد للنسخ الاحتياطي (الافتراضي 0، المالك)
  "users": "all",                 // أو عدة مستخدمين: "all" (كل مستخدم وقت التشغيل) | [0, 10]
  "cron": "daily",                // hourly | daily | weekly
  "at": "02:30",                  // HH:MM
  "mode": "full",
  "dest": "local",
  "keep": 5,
  "items": ["apk","data"],
  "require_wifi": false,          // بوابة: التشغيل فقط على Wi-Fi
  "require_charging": false,      // بوابة: التشغيل فقط أثناء الشحن
  "min_battery": 0,               // بوابة: التشغيل فقط عند هذا المستوى من البطارية أو أعلى % (0-100)
  "days": [1,2,3,4,5]             // بوابة: التشغيل فقط في أيام الأسبوع هذه (0=الأحد)
}
```

مرّر واحدا **فقط** من `package` أو `packages` أو `all` للهدف. مهمة `backup` تُبقي المعتاد
`mode`/`dest`/`keep`/`items` (احذف `items` لكل شيء). والتطبيق الذي له مجموعته الخاصة في خريطة
الإعداد `app_items` يستخدم تلك المجموعة بدلا منها. ولا يقلّم `keep` إلا المخزن الداخلي، فالنسخ
الموجودة فقط في وجهة محلية أخرى أو في وجهة بعيدة لا تُقلَّم. أما مهمة `restore`
(‏`action: "restore"`) فتستعيد **أحدث** نسخة احتياطية لكل تطبيق هدف (أو `ref`
صريحا) و**تكتب فوق البيانات الحالية للتطبيق في كل تشغيل**: وهي متعمَّدة وباختيار صريح، فاضبطها
فقط بناء على طلب مباشر من المستخدم.

يُبحث عن «الأحدث» في المخزن الداخلي وفي الوجهات المحلية المضبوطة، وبين النسخ المأخوذة من المستخدم الذي
تخصه المهمة فقط. وعند تفعيل التشفير تُرفض مهمة `mirror` بالرمز `ERR_MIRROR_ENC` ما لم تحمل
`encrypt_data: false` و`encrypt_apk: false`، لأن المرآة ملفات غير مشفّرة. ويضع `schedule-list` الحقل
`blocked` على المهمة المحفوظة التي ستُرفض.

حدِّد المستخدمين إما عبر `user` (معرِّف مستخدم Android واحد، الافتراضي 0، المالك) أو `users`: مصفوفة
من المعرِّفات، أو السلسلة `"all"` لتغطية كل مستخدم موجود وقت التشغيل، حتى يبقى ملف العمل المضاف لاحقا
مشمولا بالنسخ الاحتياطي. تُشغّل المهمة نسخة احتياطية واحدة لكل مستخدم. وإن لم تُعطِ أيا من الحقلين
استُخدم المالك (المستخدم 0).

### تقييد المجدول

قد تحمل المهمة المجدولة **شروط بوابة اختيارية**. وعندما لا تتحقق بوابة مهمة مستحقة، تُتخطّى
**ويُعاد محاولتها في النبضة التالية، دون تقديم جدولها** (لا يُختَم `last_run` الخاص بها، فتنطلق
حالما يتحقق الشرط):

| الحقل | النوع | البوابة |
|-------|------|------|
| `require_wifi` | bool | التشغيل فقط أثناء الاتصال بـ Wi-Fi |
| `require_charging` | bool | التشغيل فقط أثناء الشحن |
| `min_battery` | int (0-100) | التشغيل فقط عند هذا المستوى من البطارية أو أعلى |
| `days` | array of int (0-6، 0=الأحد) | التشغيل فقط في أيام الأسبوع هذه |

يُطبَّق فوق ذلك فحص **سلامة حرارية** أدنى دائما: تُتخطّى العملية المجدولة بينما يكون الجهاز
ساخنا بشكل حرج. ويُكتَب كل تخطٍّ للبوابة في سجل التدقيق بوصفه `op:"scheduler-gated"` مع
`reason` من `wifi` / `charging` / `battery` / `days` / `thermal`.

### موثوقية الدُفعة

تُشغّل الدُفعة (`backup-batch` مع `packages`، و`restore-batch` مع `refs`) كل تطبيق في الصدفة الفرعية الخاصة به، بحيث لا يستطيع تطبيق واحد إفساد البقية:

- **‏`batch_app_timeout`** (إعداد، ثوانٍ، الافتراضي `1800`، و`0` يعطّله): إذا استغرق تطبيق وقتًا أطول، تُنهى شجرة عملياته، ويُسجَّل بوصفه `ERR_TIMEOUT`، وتستمر الدُفعة، بحيث لا يُجمّد تطبيق عالق قطّ التشغيل بأكمله.
- **نتيجة جزئية**: تحمل الكتابة النهائية `ok`، و`n` من `of`، وإحصاء `fails` بصيغة `{code:count}` (مثل `{"ERR_NO_SPACE":24}`)، و`failed` (`[{pkg,code}]`، أي التطبيقات فشلت ولماذا)، و`skipped` (عدد ما استُبعد عمدا، مثل مدير الجذر)، و`free` (البايتات المتبقية في نظام ملفات النسخ الاحتياطية). الدُفعة الجزئية هي `ERR_BATCH_PARTIAL`، وليست خطأً أعمى أبدًا.
- **إعادة محاولة واحدة**: التطبيق الذي يفشل لسبب عابر (كتابة غير مكتملة، نقل انقطع) يُجرَّب مرة أخرى قبل أن يُحسب فاشلا.
- **التنظيم الحراري** (إعداد `thermal_throttle`، مُفعّل افتراضيًا): بين التطبيقات يتوقف العامل مؤقتًا للتبريد عندما يكون الجهاز ساخنًا، باعثًا مرحلة تقدّم `cooling`، بحيث لا يُفرِط تشغيل طويل في تسخين الجهاز.
- **تقدير المساحة قبل التشغيل** (إعداد `space_preflight`، مُفعّل افتراضيًا): قبل دفعة إلى وجهة محلية، يُجمع حجم بيانات التطبيقات المحدّدة غير المضغوطة، وإن كان يتجاوز بالفعل المساحة الحرة في الوجهة، تتوقّف الدفعة مسبقًا بـ `ERR_NO_SPACE` (مع حقل `need`) بدلاً من ملء القرص في منتصف الطريق. يُتخطّى للوجهات البعيدة المتدفّقة.

### المجلدات والسحابة والتعديل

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

ينشئ `path-backup` مع `paths` نسخة احتياطية لكل مجلد، ويقلّم `keep` الأقدم من كل منها. الجدول
الذي قيمة `kind` فيه `files` أو `adb` لا يأخذ تطبيقًا، ويرفض `files` المسار `/data/adb` بالرمز
`ERR_JOB_PATH`. ينزّل `restore-batch` مع `cloud` كل عنصر ويستعيده ثم يزيل النسخة المنزّلة. تعرض
قوائم السحابة نسخ المجلدات و`/data/adb` بقيمة `kind` هي `path` أو `adb` و`package` فارغ. يأخذ
`snapshot-delete` قيمة `sid` الكاملة من `snapshot-list`، وينبّه بالرمز `WARN_SNAPSHOT_SPACE`
عندما يتعذّر تحرير المساحة. لا يعيد `remote-info` كلمات المرور أبدًا، ولا يغيّر `edit` إلا
المعاملات التي ترسلها.

مع مفتاح الإعداد `cloud_keep=true`، يحذف `keep` أيضًا النسخ الأقدم في السحابة أو في مستودع اللقطات.
ولا يحسب إلا ما أرسله هذا الجهاز، وينتهي بالرمز `WARN_CLOUD_KEEP` عندما يتعذّر حذف شيء منها.

### وسائط `remote-add`

وجهة السحابة هي وجهة من نوع `type:"rclone"` تسمّي جهاز `rclone` بعيدا، أنشئ ذلك
الجهاز البعيد أولا بـ `remote-add`. يمكن أن يكون `backend` **أي backend من rclone**: لا
توجد قائمة سماح. يقبل `remote-add` أي اسم backend (`dropbox`، `onedrive`، `box`،
`pcloud`، `mega`، `b2`، `s3`، `sftp`، `smb`، `webdav`، `ftp`، `drive` وحوالي 70 آخرين
يدعمهم rclone)، وتُمرَّر `params` مباشرة إلى إعداد `rclone` بصيغة أزواج `key=value`.
تُخزَّن حقول كلمات المرور مُعتَّمة، لا بنص صريح أبدا. الواجهات الخلفية الشائعة
ومعاملاتها `params`:

```
sftp   : host, port, user, pass           smb  : host, port, user, pass
ftp    : host, port, user, pass           webdav: url, vendor, user, pass
s3     : provider, access_key_id, secret_access_key, endpoint, region
drive  : token, scope                     (token = output of `rclone authorize "drive"`)
```

**‏OAuth على الجهاز (بلا حاسوب).** الواجهات الخلفية التي تحتاج تسجيل دخول عبر المتصفح
(Google Drive، Dropbox، OneDrive، Box، pCloud) لا تحتاج حاسوبا مكتبيا ولا رمزا يُلصق
يدويا. استدعِ `remote-authorize` مع `{backend}`: يشغّل المحرك `rclone authorize <backend>`
مقابل خادم رد نداء محلي (`127.0.0.1:53682`) ويفتح متصفح الهاتف نفسه على صفحة موافقة
المزوّد عبر نية Android VIEW، ويعيد `{ok:true,url}` (أو `{ok:false,code:"ERR_AUTHORIZE"}`).
استطلع `remote-authorize-poll` (`{}`): يعيد `{ok:true,done:false,url}` أثناء الانتظار
و`{ok:true,done:true,token}` بمجرد موافقة المستخدم، فمرّر ذلك الـ `token` إلى `remote-add`.
يوقف `remote-authorize-cancel` (`{}`) عملية تفويض معلّقة (`{ok:true,cancelled:true}`).
ولا يزال لصق مخرجات `rclone authorize "<backend>"` يدويا من أي حاسوب مدعوما كحل بديل.

لـ Google Drive مساران: جهاز `drive` البعيد هذا أو التطبيق المرافق الاختياري. يوقف rclone عميل OAuth المشترك،
لذا استخدم عميل المستخدم نفسه: مرّر `client_id` و`client_secret` إلى `remote-authorize`، ومرّرهما أيضًا في
`params` الخاصة بـ `remote-add` مع الرمز. ولا يعمل الرمز إلا مع العميل الذي طلبه. كلاهما ينتهي بوصفه وجهات عادية.

### سياسة الشبكة

يتحكم حقل الإعداد `network_policy` في نوع الاتصال الذي يجوز لعمليات نقل السحابة استخدامه: `any`
(الافتراضي)، أو `wifi`، أو `mobile`، أو `off` (لا نقل سحابي إطلاقا). اضبطه بـ `config-set`.
وعندما يكون `wifi` أو `mobile`، يفحص كل نقل سحابي (رفع Full عبر `rclone`/Drive، مزامنة Mirror،
نسخ/استعادة لقطة `restic` البعيدة، استعادة Mirror) وسيلة النقل النشطة أولا ويُجهَض بـ
`ERR_NET_POLICY` إن لم تتطابق، وذلك للمهام اليدوية والمجدولة معا. ومع `off` تُجهَض كلها بذلك
الرمز. الوجهات المحلية لا تخضع لهذا القيد أبدا.

### سلامة السحابة والحصة

- **ختم المجموع الاختباري (rclone، وضع Full).** بعد نسخ ناجح إلى وجهة `rclone` بعيدة، ومع تفعيل
  `verify`، يشغّل المحرك فحص مجموع اختباري بعيد (`rclone check`)، وعدم التطابق يُفشِل العملية بـ
  `ERR_VERIFY`. وتُتخطّى الخلفيات التي لا تشترك في أي تجزئة مشتركة مع الجانب المحلي (ليس فشلا).
- **فحص الحصة (السحابة، وضع Full).** قبل رفع بوضع Full إلى جهاز `rclone` بعيد يستعلم المحرك
  عن المساحة الحرة للجهاز البعيد (`rclone about --json`) ويرفض بـ `ERR_QUOTA` إن لم تتّسع
  النسخة الاحتياطية. وتُتخطّى الأجهزة البعيدة التي لا تبلّغ عن معلومات الحصة. ووضع Mirror
  مزامنة فرقية ومستثنى.

### ثنائيات السحابة (نسخة `lite`)

تحتوي النسخة `full` على كل الملفات الثنائية مُضمَّنة ولا تحتاج الشبكة أبدا. أما النسخة `lite`
فتحذف الأكبر حجما، `rclone` و`restic`، وتجلبهما عند الطلب في أول مرة تُشغِّل فيها إجراء سحابة أو
لقطة. يبلّغ `cloud-status` عما إذا كانا موجودين بالفعل، وعما إذا كانت هذه النسخة تستطيع جلبهما،
وحجم التنزيل بالبايت. يعمل `cloud-fetch` **منفصلا** (استطلع `progress` بـ `opid` الخاص به): يُنزّل
إضافة `rclone`+`restic` لكل معمارية، ويتحقق منها مقابل الـ SHA-256 المحفور في الوحدة، ويثبّتها في
ذاكرة التخزين المؤقت للتشغيل. أطوار تقدمه هي `downloading` و`verifying` و`installing`، والرمز
النهائي هو `ERR_NONE` عند النجاح، أو `ERR_FETCH` (فشل التنزيل) / `ERR_FETCH_VERIFY` (عدم تطابق
المجموع الاختباري، يُتجاهَل) عند الفشل. وعلى النسخة `full` فهو غير ضروري. وأي `backup`/`restore`
إلى وجهة سحابة أو لقطة على النسخة `lite`، قبل وجود الملفين الثنائيين، يفشل بـ
`ERR_CLOUD_FETCHABLE`، وينبغي للعميل أن يعرض تشغيل `cloud-fetch`، ثم يعيد المحاولة.

### فئات النسخ الاحتياطية الخاصة

يبلّغ `special-categories` عن الفئات على مستوى النظام التي يمتلكها الجهاز، ويلتقط
`special-backup` ما تمرّره في `categories` ويعيد `special-restore` تطبيقها. الفئات هي:

| الفئة | ما هي | دلالة الاستعادة |
|----------|-----------|-------------------|
| `messages` | SMS/MMS | استبدال المزوّد (مسح + استخراج) |
| `rcs` | محادثة RCS (Google Messages، `bugle_db`)، ويُصدّر أيضًا بشكل محمول إلى `rcs.json` | استبدال بيانات التطبيق (مسح + استخراج)، الجهاز نفسه |
| `contacts` | جهات الاتصال وسجل المكالمات | استبدال المزوّد (مسح + استخراج) |
| `wifi` | شبكات Wi-Fi المحفوظة | استبدال المزوّد (مسح + استخراج) |
| `bluetooth` | اقترانات Bluetooth | استبدال المزوّد (مسح + استخراج) |
| `calendar` | مزوّد التقويم (`com.android.providers.calendar`، التطبيق + البيانات)، ويُصدَّر أيضا بشكل محمول إلى `calendar.json` | استبدال المزوّد (مسح + استخراج) |
| `wallpaper` | خلفية الشاشة الرئيسية وشاشة القفل بالإضافة إلى `wallpaper_info.xml`، مخزَّنة خاما (ثنائية) | استبدال الملفات |
| `dns` | وضع DNS الخاص ومحدِّده، مقروءين من الإعدادات | `settings put` عديم التأثير المتكرر |
| `system_settings` | التفريغ الكامل لإعدادات system/global/secure | **اختياري**، `settings put` عديم التأثير المتكرر، يكتب فوق إعدادات الجهاز |

**‏`system_settings` اختياري بصرامة ومدمّر عند الاستعادة.** مثل `ssaid`، يكتب فوق إعدادات الجهاز
بأكملها حين يُستعاد، فيُحجَب خلف موافقة صريحة من المستخدم ويُكتَب في سجل التدقيق. ولا يكفي إدراج
الفئة: يجب أن يحمل النداء أيضا `"system_settings": true`، عند النسخ وعند الاستعادة، وإلا
تُخطّيت. لا تختره افتراضيا أبدا، فقط بناء على طلب مباشر ومتعمَّد من المستخدم.
ما يخص الجهاز نفسه لا يُكتب أبدًا: معرّفاته وتصحيح أخطاء USB ومدقّق التطبيقات وحالة الإعداد الأولي.

### نسخ احتياطي مستقل لمسار

ينسخ `path-backup` / `path-restore` احتياطيا ويستعيد **أي مسار مطلق**: مجلدا أو ملفا واحدا،
على التخزين المشترك أو تحت `/data`، خارج نموذج كل-تطبيق. يُكتَب الأرشيف بصيغة `tar.zst` بالإضافة
إلى `manifest.json` بتنسيق VDBackup الخاص (مختوم بـ SHA-256، مع عدة RECOVERY عند التشفير) تحت
`.paths/` في دليل النسخ الاحتياطية.

```json
// path-backup
{ "path": "/sdcard/DCIM/Camera", "compression": "zstd:10",
  "encrypt_data": true, "password": "..." }
// path-restore
{ "ref": "<.paths ref>", "confirm": true, "password": "..." }
```

- يجب أن يكون مسار المصدر **مطلقا** وتحت أحد الجذور المسموح بها: `/storage/emulated`
  و`/data/media` و`/sdcard` و`/data`، أو بطاقة SD أو محرك USB موصول (`/storage/<id>`،
  `/mnt/media_rw/<id>`). المسار غير الموجود يفشل بـ `ERR_NO_PATH`، والمسار خارج الجذور المسموح
  بها، أو الذي يحتوي على `..`، يفشل بـ `ERR_BAD_PATH`.
- يكتب `path-restore` عائدا إلى الموقع الأصلي، فهو مدمّر ويتطلب `"confirm": true`، وهو حاجز احتكاك
  عالٍ، مثل `special-restore`. و`ref` الذي ليس نسخة مسار صالحة يفشل بـ `ERR_BAD_REF`.
- يعمل **التشفير** عندما تكون `encrypt_data` صحيحة، في النداء أو في الإعداد، أو عندما يرسل النداء
  `password` فقط. وعبارة المرور هي `password`، أو العبارة الافتراضية المخزّنة. وإن لم تتوفر أي منهما
  يفشل النسخ بـ `ERR_CRYPTO_PASS`، ولا يُكتب أبدا دون تشفير.
- كلاهما يعمل **منفصلا**، استطلع `progress` بـ `opid` المُرجَع.

### نسخ نظام ملفات /data/adb الاحتياطي

ينسخ `adb-backup` / `adb-restore` احتياطيا ويستعيد بيئة الجذر تحت /data/adb (الوحدات
وبياناتها وإعداداتها)، مدفوعا بمنتقي شجرة كسول (`adb-list` مستوى واحدا في كل مرة، و`adb-du`
لحجم مجلد عند الطلب).

- كلي أو انتقائي في الطرفين: احذف `paths` لكل شيء، أو مرر المسارات الفرعية المختارة
  (نسبة إلى /data/adb). الاستعادة تأخذ نفس `paths`.
- **أمانة لكل ملف:** يحفظ الأرشيف سياق SELinux والمالك وxattrs لكل ملف، وتعتمد الاستعادة
  على ذلك، فهي لا تطبق أبدا `chcon` شاملا، الذي سيفلطح سياقات /data/adb غير المتجانسة
  ويعطّل الجذر. يستخرج `adb-restore` فوق الشجرة الحية، ولا يمحوها أبدا.
- **قابل للتراجع:** قبل أن يكتب فوق أي شيء، يأخذ `adb-restore` لقطة تراجع للمسارات التي سيكتب فوقها
  بالضبط (بنفس الأمانة لكل ملف) إلى `.adb_rollback/` خارج /data/adb، لا تُزال تلقائيا أبدا، فيمكن
  التراجع عن الاستعادة، وإن تعذّر أخذ تلك اللقطة فإنه يُجهِض بدلا من أن يكتب فوقها دون إمكان استرجاع.
  إذا كانت النسخة الاحتياطية مشفّرة، تُشفَّر لقطة التراجع بعبارة المرور نفسها.
- المرجع الذاتي: يُستثنى خرج النسخة نفسه وساحة تجهيز الوحدة، فلا تحتوي نسخة على نفسها أبدا.
- يعيد `adb-index` قائمة ملفات مخزنة لنسخة كي تستطيع الاستعادة عرض شجرتها. يُعبَّر عن اختيار
  الواجهة بالكامل عبر `paths` (المجلد المحدد بالكامل مسار واحد، والمحدد جزئيا ينزل إلى أبنائه
  المحددين، فلا حاجة لقائمة استثناء).
- يتطلب `adb-restore` القيمة `"confirm": true` (حاجز احتكاك عالٍ). كلاهما يعمل منفصلا، استطلع `progress`.

### `keystore-*` (خزنة KeyStore)

تحتفظ التطبيقات بالأسرار (تسجيلات الدخول والرموز) خلف مفاتيح Android KeyStore تعيش خارج مجلد بيانات التطبيق. تحمل النسخة الكاملة المشفّرة واللقطة مفاتيح التطبيق وحساباته (نوع العنصر `login`، ويُوقَف بمفتاح الإعداد `app_logins=false`)، وتعيدها الاستعادة وتجرّب كل مفتاح. أما الخزنة فهي للجهاز كله: على واجهة خلفية برمجية (TEESimulator أو OhMyKeymint أو TrickyStore) يأخذ `keystore-backup` لقطة من `/data/misc/keystore` + تشفير الواجهة الخلفية النشطة كوحدة واحدة، ويعيدها `keystore-restore` إلى الواجهة الخلفية **نفسها**.

- **مُشفّرة دائما:** الخزنة مادة مفاتيح خام، لذا يرفض `keystore-backup` دون عبارة مرور ويُشفّر بـ age.
- **حاجز الواجهة الخلفية:** يرفض `keystore-restore` بـ `ERR_KS_BACKEND_MISMATCH` عندما تختلف الواجهة الخلفية الحالية (انظر `keystore-info`) عن المسجّلة وقت النسخ، لأن المفاتيح لن تُفكّ تحت جذر KeyMint مختلف.
- **قفل الشاشة:** يحتوي مخزن المفاتيح أيضا على المفتاح الذي يقف خلف قفل الشاشة. لا يحدث التبديل الكامل إلا عندما يكون ذلك المفتاح نفسه في الخزنة وعلى الجهاز، ويُتحقَّق من ذلك عند الاستدعاء ثم مرة أخرى عند الإقلاع.
- **قابل للتراجع + يُطبّق عند الإقلاع:** قبل أن يتغيّر أي شيء يأخذ لقطة من مخزن المفاتيح الحالي إلى `.keystore_rollback/` (لا يُحذف تلقائيا أبدا)، ويتحقّق من أن قاعدة البيانات db المُجهّزة تفتح (`PRAGMA integrity_check`)، ويُسلّح تبديلا يطبّقه `post-fs-data.sh` عند الإقلاع التالي قبل أن يفتح keystore2 قاعدة البيانات db (الكتابة فوقها حيّة ستفسدها). تنتهي العملية بـ `WARN_KS_REBOOT`. أعد التشغيل للتطبيق.
  إذا كانت النسخة الاحتياطية مشفّرة، تُشفَّر لقطة التراجع بعبارة المرور نفسها.
- **لقطات استباقية:** يحتفظ `keystore-safeguard` (يُشغّل عند الإقلاع بواسطة `service.sh`، إلغاء الاشتراك بالإعداد `keystore_safeguard=false`) بلقطة محلية بصلاحية الجذر فقط keep-last-N بحالة جيدة معروفة، مُزال التكرار بـ sha، كي يكون خطأ ارتُكب خارج VDBackup (تبديل الواجهة الخلفية) قابلا للتراجع عبر `keystore-safeguard-restore` دون أن تكون قد صنعت نسخة خزنة يدوية أولا. نفس مبدأ النسخ الأمينة `.bak` لـ `ssaid`/`packages.xml`، التي يكتبها `xml_edit` بالفعل قبل كل تعديل على XML النظام.

### `update-check`

يُبلّغ `update-check` عمّا إذا كان قد نُشر إصدار أحدث من الوحدة، كي يتمكّن وكيل (أو WebUI) من
عرضه. إنه **فعل قراءة يعود فورًا**: وهو **ليس** منفصلًا، لذا لا يوجد `opid` لاستطلاعه. تستدعيه
الـ WebUI من **التحقق من التحديثات** وتلقائيا عند فتحها، مرة كل ساعة على الأكثر. يجلب بيان
التحديث المنشور للوحدة (رابط `updateJson` من `module.prop`) باستخدام `curl` المرفق، أو `rclone`
عندما يفشل ذلك، عبر طلب HTTP من جهة الجذر، ويعمل هذا خارج الـ WebView، فلا يخضع لسياسة CSP
الخاصة بالـ WebUI، ثم يقارن `versionCode` المنشور بالمثبَّت. الوسيط الوحيد هو `timeout` اختياري
بالثواني (الافتراضي 20).

عند النجاح يُعيد:

| الحقل | النوع | المعنى |
|-------|-------|--------|
| `ok` | bool | `true` |
| `current_version` | string | الـ versionName المثبَّت |
| `current_code` | int | الـ versionCode المثبَّت |
| `latest_version` | string | الـ versionName المنشور |
| `latest_code` | int | الـ versionCode المنشور |
| `update_available` | bool | `true` عندما يكون `latest_code` أكبر من `current_code` |
| `zipUrl` | string | رابط ملف الـ zip المنشور |
| `changelog` | string | رابط الـ changelog المنشور |
| `notes` | string | ملاحظات الإصدار |

إذا لم يكن هناك رابط `updateJson`، أو فشل طلب الشبكة، أو تعذّر تحليل البيان، فإنه يُعيد
`{"ok":false,"code":"ERR_UPDATE_CHECK"}`.

يكتفي `update-check` بـ **الإبلاغ** عن التوفّر وملاحظات الإصدار. أما التحديث نفسه فيقوم به
مُحدِّث الوحدة الخاص (علامة تبويب **التحديثات**) أو مدير الجذر لديك (KernelSU / APatch / Magisk)
عبر `updateJson` الخاص بالوحدة، ولا يقوم به هذا الفعل أبدًا.

## حواجز الأمان التي يجب أن يحترمها وكيلك

- **‏`ssaid` اختياري بصرامة (مُعطَّل افتراضيا).** يأخذ نسخة احتياطية من / يستعيد
  مُعرّف ANDROID_ID للجهاز بإعادة كتابة ملف نظام، ولا تُطبَّق الاستعادة إلا بعد
  إعادة التشغيل، والملف السابق يُحفظ دائما أولا من أجل التراجع. أرسل
  `"ssaid": true` فقط بناء على طلب مباشر ومتعمَّد من المستخدم، لا تلقائيا أبدا.
- **الإجراءات المُغيِّرة (الاستعادة، الحذف، الاستيراد) مدمّرة** وتُسجَّل في سجل
  تدقيق محلي (`logs/audit.jsonl`). الاستعادة أمينة (مسح ثم استخراج)، فتعيد التطبيق
  إلى حالته المطابقة تماما في النسخة الاحتياطية. تأكد من النية قبل استدعائها.
- **`system_settings` اختياري ومدمّر، تماما مثل `ssaid`.** استعادته تكتب فوق إعدادات الجهاز
  بأكملها، فأرسله فقط بناء على طلب مباشر من المستخدم، وهو محجوب بموافقة صريحة ومُسجَّل في سجل
  التدقيق.
- **الاستعادة عديمة التأثير المتكرر.** استعادات المزوّد الخام (messages/contacts/wifi/bluetooth/
  calendar) **تستبدل** بدلا من الدمج: تُمسَح بيانات المزوّد ويُستخرَج الأرشيف فوقها، فإعادة استعادة
  النسخة نفسها لا يمكن أن تكرّر الصفوف. ويُعاد تطبيق `dns` و`system_settings` بـ `settings put` عديم
  التأثير المتكرر.
- **استخراج الأرشيف محمي من اجتياز المسار.** تعمل الاستعادة بصلاحية الجذر، فيُفحَص كل أرشيف
  (restore وimport وspecial-restore وpath-restore) قبل استخراجه وقبل مسح البيانات التي يحل
  محلها: أي أرشيف يستخدم أعضاؤه مسارات مطلقة أو يحتوي على `..` يُرفَض بـ `ERR_UNSAFE_ARCHIVE`.
  ولا يمكن لأرشيف مُلاعَب أن يفلت من دليله الهدف أبدا.
- **لا تُضعِف أبدا** الحفظ (SELinux/uid/gid/الأنماط/xattr) ولا قاعدة ملف APK (تُضغط
  ملفات APK دائما، ولا تُشفَّر أبدا ما لم يُضبَط `encrypt_apk`).
- عامِل مخرجات JSON بوصفها مصدر الحقيقة، افحص `ok`/`code`، واستطلع `progress`،
  واعرض رموز `ERR_*` بدلا من التخمين.

انظر [ARCHITECTURE.md](ARCHITECTURE.md) و
[FILE-STRUCTURE.md](FILE-STRUCTURE.md) للاطلاع على التفاصيل الداخلية.

<!-- doc-footer -->

---

> _تم إنشاء هذا التوثيق باستخدام Claude (Anthropic) ويتولى صيانته VD171. التصحيحات والتحسينات مرحّب بها، راجع [CONTRIBUTING.md](CONTRIBUTING.md)._
