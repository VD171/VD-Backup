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

> **Languages:** [English](../AI-AGENTS.md) · [العربية](../ar/AI-AGENTS.md) · [Čeština](../cs/AI-AGENTS.md) · [Deutsch](../de/AI-AGENTS.md) · [Español](../es/AI-AGENTS.md) · فارسی · [Français](../fr/AI-AGENTS.md) · [हिन्दी](../hi/AI-AGENTS.md) · [Bahasa Indonesia](../id/AI-AGENTS.md) · [Italiano](../it/AI-AGENTS.md) · [日本語](../ja/AI-AGENTS.md) · [한국어](../ko/AI-AGENTS.md) · [Nederlands](../nl/AI-AGENTS.md) · [Polski](../pl/AI-AGENTS.md) · [Português](../pt/AI-AGENTS.md) · [Русский](../ru/AI-AGENTS.md) · [Svenska](../sv/AI-AGENTS.md) · [ไทย](../th/AI-AGENTS.md) · [Türkçe](../tr/AI-AGENTS.md) · [Українська](../uk/AI-AGENTS.md) · [Tiếng Việt](../vi/AI-AGENTS.md) · [中文](../zh/AI-AGENTS.md)

---

# راندن VDBackup از یک عامل هوش مصنوعی

‏VDBackup چنان ساخته شده که یک دستیار یا عامل هوش مصنوعی بتواند **همه** محتوا و
کنش ماژول را بدون رابط گرافیکی مدیریت کند، درست همان‌گونه که یک انسان از طریق
WebUI انجام می‌دهد. ‏WebUI تنها یکی از کلاینت‌های یک API کوچک JSON است، عامل شما
کلاینتی دیگر است. از API استفاده کنید، WebUI را خراش ندهید.

## قرارداد

همه چیز از یک نقطه ورود واحد می‌گذرد که با دسترسی root روی دستگاه اجرا می‌شود:

```
sh /data/adb/modules/vdbackup/scripts/helper.sh <verb> <base64(JSON-args)>
```

- آرگومان‌ها یک شیء JSON واحد هستند که **با base64 رمزگذاری شده** و به‌صورت یک
  توکن argv پاس داده می‌شوند.
- فرمان **یک شیء JSON واحد** روی stdout چاپ می‌کند: `{"ok":true,...}` یا
  `{"ok":false,"code":"ERR_...","message":"..."}`. آن را تجزیه کنید، هرگز متن را
  خراش ندهید.
- عملیات طولانی (`backup` و `restore` و `import` و هر فعل دیگری که جدول زیر نشان می‌دهد
  `{ok,opid}` برمی‌گرداند) بی‌درنگ با `{"ok":true,"opid":"..."}` پاسخ می‌دهند و **جدا** اجرا
  می‌شوند (حتی اگر فراخواننده یا WebUI از میان برود، زنده می‌مانند). پیشرفت آن‌ها را پرس‌وجو
  کنید، وقتی فراخوان بازمی‌گردد هنوز تمام نشده‌اند.
- ‏`progress` و `cancel` مقدار **base64 رشته خام opid** را می‌گیرند، نه یک شیء
  JSON.
- یک بازیابی پایان‌یافته ممکن است در کنار `ok:true` یک `warn` غیرکُشنده بیاورد: `WARN_KEYSTORE_SECRETS` (برخی از کلیدهای KeyStore یا حساب‌های برنامه را نشد بازگرداند، شاید کاربر لازم باشد دوباره وارد شود) یا `WARN_KEYSTORE_BACKEND_CHANGED` (backend مربوط به KeyStore/KeyMint از زمان پشتیبان تغییر کرده، پس آن رازها قطعاً از دست رفته‌اند). آن را نشان بده، و آن را یک شکست به شمار نیاور. `WARN_ACCESS_NOT_RESTORED` یعنی برنامه برگشته است، اما اندروید از بازگرداندن دسترسی آن به اعلان‌ها یا دسترس‌پذیری خودداری کرده و کاربر باید دوباره آن را روشن کند.
- هر عملیات با یک نتیجه پایان می‌یابد. عملیات لغوشده با `done:true`، `ok:false` و `ERR_CANCELLED`
  پایان می‌یابد، و عملیاتی که کارگرش مرده باشد (مثلاً سیستم آن را کشته باشد) با `ERR_WORKER_DIED`.

یک کمک‌کننده کوچک برای پوسته شما:

```sh
b64() { printf '%s' "$1" | base64 -w0; }
H=/data/adb/modules/vdbackup/scripts/helper.sh
sh "$H" backup "$(b64 '{"package":"com.example.app","mode":"full"}')"
```

برای راندن آن از یک ایستگاه کاری، آن را از طریق کانال root معمول خود به دستگاه
اجرا کنید (adb shell با دسترسی root، یا یک پیکربندی SSH به root). ماژول با
فایل‌های اجرایی بسته‌بندی‌شده عرضه می‌شود، پس پس از نصب برای پشتیبان‌گیری و
بازیابی محلی به **هیچ اینترنتی** نیاز ندارد، تنها مقصدهای ابری
(`rclone`/`restic`/ssh) با شبکه گفت‌وگو می‌کنند.

## فعل‌ها

| فعل | آرگومان‌ها (JSON) | بازگشتی |
|------|-------------|---------|
| `ping` | `{}` | `{ok,version,abi,crypto_ok}` (`crypto_ok` = ابزارهایی که رمزگذاری با عبارت عبور لازم دارد حاضرند) |
| `overview` | `{user?}` | `{ok:true,apps,instances,path_backups,jobs,backups_size,free,total}` شمارها (اندازه‌ها به بایت): برنامه‌های دارای پشتیبان، کل نمونه‌های پشتیبان، پشتیبان‌های مسیر مستقل، کارهای زمان‌بندی‌شده، اندازهٔ کل پشتیبان‌ها، و آزاد/کل سیستم‌فایل پشتیبان‌ها. غیرمنفصل، فورا بازمی‌گردد، توسط نمای کلی خانهٔ WebUI استفاده می‌شود. |
| `config-get` | `{}` | شیء خام پیکربندی، بدون پوشش `ok` (اگر هنوز چیزی ذخیره نشده باشد `{}`) |
| `config-set` | شیء پیکربندی، یا تنها کلیدهایی که باید تغییر کنند | `{ok,saved}` در پیکربندی ذخیره‌شده ادغام می‌کند، پس کلیدهایی که نمی‌فرستید نگه داشته می‌شوند. فهرست‌ها و نگاشت‌های هر-برنامهٔ `app_items`، `app_tags` و `app_note` یک‌جا جایگزین می‌شوند، پس آن‌ها را کامل بفرستید: هر مدخلی که جا بیندازید حذف می‌شود |
| `keygen` | `{}` | `{ok,created,public}` یا `{ok,exists,public}` جفت‌کلید `age` دستگاه را می‌سازد، که تنها فهرستِ روی‌دستگاهِ پشتیبان‌های رمزگذاری‌شده را مهر می‌کند. خود پشتیبان‌ها با عبارت عبور رمزگذاری می‌شوند، و این جفت‌کلید در نخستین نیاز خودبه‌خود ساخته می‌شود |
| `list-apps` | `{user?}` | `{ok,source,apps:[{package,label,system,versionCode}]}`. وقتی کمک‌کنندهٔ فریم‌ورک در دسترس نباشد (`source:"shell"`) هر مدخل تنها `{package,base}` است |
| `installed-packages` | `{}` | `{ok,packages}` نام بسته‌هایی که برای هر یک از کاربران اندروید نصب شده‌اند، در یک فراخوانی سریع. اگر هر یک از فهرست‌ها خوانده نشود، کل فراخوانی ناموفق می‌شود |
| `icon` | `{package,user?,vc?}` | `{ok,package,icon}` (base64 PNG، برای هر package+`vc` کَش می‌شود) |
| `backup` | پایین را ببینید | `{ok,opid}` (جدا) |
| `restore` | پایین را ببینید | `{ok,opid}` (جدا) |
| `import` | `{from,ref,password,salt,user}` | `{ok,opid}` (جدا) |
| `import-scan` | `{from,path}` | `{ok,from,backups:[...]}` |
| `progress` | base64(opid) | فایل زنده `progress-<opid>.json` |
| `cancel` | base64(opid) | `{ok,cancelled}` |
| `list-ops` | `{}` | `{ok,ops:[...]}` (پیوند دوباره پس از اتصال مجدد) |
| `icons` | `{user?,items:[{package,vc}]}` | `{ok,icons:{<package>:<b64>}}` نسخهٔ دسته‌ای `icon`، بسته‌های بدون آیکون کنار گذاشته می‌شوند |
| `list-backups` | `{package?,user?}` | `{ok,backups:[{ref,package,label,versionName,versionCode,created_at,mode,note,tags,pinned,encrypted,locked,items}]}` (`encrypted` = فراداده مهروموم است، `locked` = رمزگذاری‌شده و این دستگاه حتی stub فهرست‌سازی را هم نمی‌تواند بخواند، مثلاً پشتیبانی از دستگاهی دیگر، که با عبارت‌عبور هنوز بازیابی می‌شود). یک مدخل Mirror مقدار `dest` را هم دارد. ‏`keystore_secrets` و `keystore_backend` نشان می‌دهند که آیا برنامه رازهای KeyStore نگه می‌دارد و روی کدام backend |
| `backup-index` | `{user?}` | `{ok,index:{<package>:<versionCode>}}` یک نقشهٔ سریعِ جدیدترین-versionCode-به‌ازای-هر-بسته برای نشان و پالایهٔ زبانهٔ Apps، بدون هزینهٔ یک `list-backups` کامل، یک آینه (بدون versionCode در نام دایرکتوری‌اش) به `0` نگاشته می‌شود، که UI آن را پشتیبان‌گرفته می‌انگارد، نه هرگز یک نسخهٔ کهنه |
| `note-set` | `{ref,note?,tags?}` | `{ok}` نام سفارشی یک پشتیبان (`note`) و `tags` آزاد را تنظیم یا پاک می‌کند، در یک فایل جانبی که همراه پشتیبان حرکت می‌کند ذخیره می‌شود و از `list-backups` قابل جست‌وجو است. `ref` باید در انبارهٔ داخلی یا یک مقصد محلی پیکربندی‌شده باشد |
| `pin-set` | `{ref,pinned}` | `{ok,pinned}` یک پشتیبان را پین یا آنپین می‌کند تا نگه‌داشت (`prune`) هرگز آن را حذف نکند، یک نشانگر `.pinned` در دایرکتوری پشتیبان که هنگام برون‌بری/درون‌ریزی همراهش حرکت می‌کند، با همان قواعد `ref` مانند `note-set` |
| `list-users` | `{}` | `{ok,users:[{id,name}]}` کاربران اندروید دستگاه (چندکاربره). |
| `list-dirs` | `{path, files?}` | `{ok,path,parent,dirs:[...],files?:[...]}` زیرشاخه‌های یک مسیر (انتخابگر فایل/پوشه)، `files:true` را پاس دهید تا فایل‌ها نیز فهرست شوند، برای ورودی‌هایی که یک فایل را برمی‌گزینند. |
| `make-dir` | `{path, name}` | `{ok,path}` یک زیرپوشه در یک مسیر ذخیره‌سازی می‌سازد (کنش «پوشه جدید» در انتخابگر)، محدود به ذخیره‌سازی است و نامی که شامل یک اسلش باشد را رد می‌کند. |
| `path-list` | `{user?}` | `{ok,backups:[{ref,source,created_at,encryption,compression,encrypted,locked}]}` پشتیبان‌های مستقل پوشه/فایل. |
| `provenance` | `{}` | مانیفست حسابرسی باینری‌های همراه (`PROVENANCE.json`). |
| `backup-info` | `{ref,password?}` | `{ok,...}` جزئیات کامل یک پشتیبان (نسخه، منبع نصب، وضعیت، تاریخ، حالت، اندازه، اقلام، شمار مجوزها، دستگاه، `keystore_secrets`، `keystore_backend`). برای یک پشتیبان رمزگذاری‌شده `encrypted:true`، `unlocked:false` و فقط فیلدهای سطحِ stub را بازمی‌گرداند. عبارت‌عبور را در `password` بدهید تا جزئیات مهروموم را بدون بازیابی بخوانید (`unlocked:true`، یا `ERR_CRYPTO_PASS` وقتی نادرست باشد). `keystore_secrets` = برنامه رازهایی را پشت یک کلید Android KeyStore نگه می‌دارد که هیچ پشتیبانی نمی‌تواند حملش کند، `keystore_backend` = امضای backend مربوط به KeyStore/KeyMint در زمان پشتیبان‌گیری |
| `keystore-info` | `{}` | `{ok,backend}` امضای backend فعال KeyStore/KeyMint (مثلاً `teesim:77+trickystore`، یا `stock`). تعویض backend هر کلیدی را که زیر backend قدیمی ساخته شده باطل می‌کند، پس برنامه‌هایی که رازهایشان بر پایه KeyStore است (ورودها) از حساب خارج می‌شوند، از این برای نشان‌دادن به کاربر که آن رازها به چه وابسته‌اند استفاده کنید. |
| `backup-icon` | `{ref}` | `{ok,icon}` ‏base64 PNG از مانیفست (حتی وقتی برنامه حذف نصب شده کار می‌کند) |
| `backup-icons` | `{refs:[...]}` | `{ok,icons:{<ref>:<b64 or "">}}` نسخهٔ دسته‌ایِ `backup-icon`، `""` = بدون آیکون، refهای ناشناخته کنار گذاشته می‌شوند |
| `delete-backup` | `{ref,force?}` | `{ok,deleted}` (ref باید زیر دایرکتوری پشتیبان‌ها باشد). اگر پشتیبان‌های تفاضلی بر پایهٔ آن باشند با `ERR_BASE_IN_USE` رد می‌کند، `force:true` در هر حال آن را حذف می‌کند. |
| `prune` | `{package,user?,keep}` | `{ok,pruned:[...]}` ‏N تای جدیدترینِ یک بسته را نگه می‌دارد. فقط روی انبارهٔ داخلی کار می‌کند: پشتیبان‌هایی که در مقصد محلی دیگر یا یک ریموت نگه داشته می‌شوند هرگز هرس نمی‌شوند. پشتیبان‌های سنجاق‌شده، و یک Full که هنوز یک Differential به آن نیاز دارد، همیشه نگه داشته می‌شوند |
| `integrity-sweep` | `{user?}` | `{ok,opid}` (جدا) هر پشتیبان Full و Differential ذخیره‌شدهٔ برنامه‌ها، و پشتیبان‌های ویژه، پوشه، /data/adb و گاوصندوق KeyStore را، در انبارهٔ داخلی و در مقصدهای محلی دوباره بررسی می‌کند. بایگانی‌های یک پشتیبان متنِ ساده در برابر جمع‌های کنترلیِ ثبت‌شده در زمان نوشتن دوباره درهم‌سازی می‌شوند، و APKهای آن، که جمع کنترلی ثبت‌شده‌ای ندارند، از نظر آسیب آزموده می‌شوند. یک پشتیبان رمزگذاری‌شده (بدون عبارت‌عبور) از نظر فایل‌های خالی، و اگر همین دستگاه آن را ساخته باشد از نظر بایگانی‌های دادهٔ گم‌شده، بررسی می‌شود. Mirrorها را پوشش نمی‌دهد. فقط-خواندنی، همیشه ok به پایان می‌رسد، شمارش در `sweep_result.json` می‌نشیند، آن را با `sweep-result` بخوانید |
| `sweep-result` | `{}` | `{ok,result}` شمارشِ آخرین بازبینی یکپارچگی (`{checked,ok,failed:[{package,backup,problem}]}`)، یا `result:null` اگر هیچ‌کدام اجرا نشده باشد |
| `log-read` | `{limit?}` | `{ok,entries:[...]}` گزارش ممیزی، جدیدترین نخست |
| `log-export` | `{user?}` | `{ok:true,path}` (مسیر مطلق یک فایل `.txt` نوشته‌شده در فهرست پشتیبان‌ها) یا `{ok:false,code:"ERR_LOG_EXPORT"}`. یک سرایند ساخت/دستگاه، ۲۰۰ مدخل آخر فعالیت و تازه‌ترین گزارش‌های عملیات و عکس‌های پیشرفت را در یک فایل متنی قابل‌مشاهده برای کاربر می‌نویسد، برای گزارش اشکال. نام برنامه‌ها، مقصدها و مسیرها پوشانده می‌شوند. جدا نیست، فورا بازمی‌گردد. |
| `log-clear` | `{}` | `{ok,cleared}` گزارش فعالیت (`audit.jsonl`) را پاک می‌کند، و تنها یک مُهر نگه می‌دارد که خودِ پاک‌سازی و زمانش را ثبت می‌کند، تا پاک‌سازی خودش قابل‌ممیزی باشد |
| `special-categories` | `{user?}` | `{ok,categories:[{id,available}]}` (messages/rcs/contacts/wifi/bluetooth/calendar/wallpaper/dns/system_settings، آخرین مورد نشان `opt_in` را هم دارد) |
| `special-backup` | `{categories,compression?,encrypt_data?,password?,portable?,system_settings?,dest?,user?}` | `{ok,opid}` پشتیبان سیستم‌گستر (جدا). `dest` می‌تواند یک مقصد محلی مانند کارت SD باشد، مقصد ابری با `ERR_DEST_INCOMPAT` و حافظهٔ جداشدنی‌ای که سوار نیست با `ERR_DEST_AUTH` رد می‌شود. دستهٔ `system_settings` به `system_settings:true` هم نیاز دارد، پایین را ببینید |
| `special-restore` | `{ref,confirm:true,categories?,password?,system_settings?,user?}` | `{ok,opid}` (نیازمند راه‌اندازی مجدد، `confirm` آن را مهار می‌کند). به همان کاربری بازیابی می‌کند که پشتیبان برایش ساخته شده، `user` تنها وقتی به کار می‌رود که پشتیبان کاربری ثبت نکرده باشد |
| `special-list` | `{user?,dest?}` | `{ok,backups:[{ref,created_at,categories,encrypted,locked}]}` انبارهٔ داخلی، یا مقصد محلی نام‌برده در `dest` |
| `special-import` | `{ref,categories?,password?,user?}` | `{ok,opid}` (جدا) ادغامِ میان‌دستگاهیِ کناره‌فایل‌های `sms`/`calls`/`calendar` یک پشتیبان ویژه (داخلی یا در یک مقصد محلی) در ارائه‌دهندگان کنونی دستگاه از راه `content insert`، افزایشی پس می‌تواند ردیف تکراری بسازد. ردیفی که متنش شکست خط دارد، یا ارائه‌دهنده آن را نمی‌پذیرد، رد و شمرده می‌شود. `contacts` تنها گزارش تماس را می‌آورد، مدخل‌های مخاطبین و `rcs` پشتیبانی‌نشده‌اند و همین‌طور گزارش می‌شوند، شمارش به‌ازای هر دسته در `import_result.json` می‌نشیند، آن را با `import-result` بخوانید |
| `import-result` | `{}` | `{ok,result}` شمارشِ آخرین درون‌ریزیِ میان‌دستگاهیِ ویژه (`{imported:[{category,status,count,skipped}]}`، که `status` یکی از `imported`، `locked`، `unsupported` یا `no_calendar` است)، یا `result:null` اگر هیچ‌کدام اجرا نشده باشد |
| `path-backup` | `{path,compression?,encrypt_data?,password?,dest?,user?}` | `{ok,opid}` پشتیبان‌گیری از هر مسیر مطلق به‌صورت `tar.zst`+`manifest.json` زیر `.paths/` (جدا). وقتی `encrypt_data` درست باشد یا یک `password` فرستاده شود رمزگذاری می‌شود |
| `path-restore` | `{ref,confirm:true,password?}` | `{ok,opid}` بازگرداندن یک پشتیبان مسیر به مکان اصلی‌اش (`confirm` آن را مهار می‌کند، جدا) |
| `adb-list` | `{path?}` | `{ok,path,entries:[{name,type,size,has_children}]}` یک سطح تنبل از درخت /data/adb (پیش‌فرض `/data/adb`)، برای انتخابگر. |
| `adb-du` | `{path}` | `{ok,path,size}` اندازه بازگشتی بر حسب بایت یک زیردرخت /data/adb، به‌هنگام درخواست. |
| `adb-backup` | `{paths?,exclude?,compression?,encrypt_data?,password?,dest?}` | `{ok,opid}` پشتیبان‌گیری از /data/adb، کامل (`paths` را حذف کنید) یا زیرمسیرهای انتخاب‌شده، با وفاداری SELinux/مالک برای هر فایل، زیر `.adb/` (جدا) |
| `adb-restore` | `{ref,paths?,confirm:true,password?}` | `{ok,opid}` بازگرداندن یک پشتیبان /data/adb روی درخت زنده، کامل یا زیرمسیرهای انتخاب‌شده، با حفظ زمینه هر فایل (هرگز یک chcon فراگیر)، `confirm` آن را مهار می‌کند (جدا) |
| `adb-backups` | `{}` | `{ok,backups:[{ref,created_at,mode,paths,encryption,encrypted,locked}]}` پشتیبان‌های سیستم‌فایل /data/adb. |
| `adb-index` | `{ref,password?}` | `{ok,lines:[...]}` فهرست فایل‌های مفصل ذخیره‌شده یک پشتیبان، برای انتخابگر درخت بازگردانی. پشتیبان رمزگذاری‌شده این فهرست را هم مهر می‌کند، پس به `password` نیاز دارد. |
| `keystore-backup` | `{password}` | `{ok,opid}` از KeyStore دستگاه (`/data/misc/keystore`) + رمزنگاری backend فعال KeyMint به‌عنوان یک واحد snapshot می‌گیرد، همیشه با عبارت عبور رمزگذاری‌شده (مادهٔ کلید خام)، زیر `.keystore/` (جدا). مادهٔ بازیابی دستگاه تا ورودهای برنامه‌های گره‌خورده به KeyStore از یک wipe جان به‌در برند. |
| `keystore-restore` | `{ref,confirm:true,password}` | `{ok,opid}` یک گاوصندوق را بازیابی می‌کند. اگر backend تغییر کرده باشد (کلیدها رمزگشایی نمی‌شوند) با `ERR_KS_BACKEND_MISMATCH` رد می‌کند، از keystore کنونی برای بازگشت snapshot می‌گیرد، و جابه‌جایی را در راه‌اندازی بعدی اعمال می‌کند (post-fs-data، پیش از آنکه keystore2 پایگاه‌داده db را باز کند). با `WARN_KS_REBOOT` پایان می‌یابد. با قفل صفحه یا نصبی دیگر، تنها کلیدهای برنامه‌های نصب‌شده برمی‌گردند، به‌صورت زنده، و با `WARN_KS_APPS` پایان می‌یابد، یا با `ERR_KS_OTHER_LOCK` وقتی گاوصندوق نتواند برنامه‌ها را از هم بازشناسد. `confirm` آن را مهار می‌کند (جدا). |
| `keystore-backups` | `{}` | `{ok,backend,backups:[{ref,created_at,keystore_backend,sha256}]}` پشتیبان‌های گاوصندوق محلی + backend در حال اجرا اکنون. |
| `keystore-safeguard` | `{}` | `{ok,saved\|skipped}` یک snapshot پیش‌دستانه، محلی، فقط-root، keep-last-N با وضعیت خوب شناخته‌شده از keystore (+ رمزنگاری backend) می‌سازد، با sha حذف تکراری‌شده. در بوت توسط `service.sh` اجرا می‌شود، انصراف از طریق پیکربندی `keystore_safeguard=false`، ژرفا از طریق `keystore_safeguard_keep` (پیش‌فرض 3). |
| `keystore-safeguards` | `{}` | `{ok,backend,safeguards:[{ref,ts,backend,size}]}` محافظ‌های پیش‌دستانه (تازه‌ترین نخست). |
| `keystore-safeguard-restore` | `{ref,confirm:true}` | `{ok,opid}` یک محافظ را بازیابی می‌کند (همان مهار backend + بازگشت + اعمال در بوت مانند `keystore-restore`). با `WARN_KS_REBOOT` پایان می‌یابد (جدا). |
| `keystore-app-check` | `{package,user?}` | `{ok,keystore}` بررسی پیش از اجرا فقط-خواندنی: اینکه آیا یک برنامه نصب‌شده رازهای مبتنی بر KeyStore نگه می‌دارد (یک نشانگر `shared_prefs` یا یک کلید `keystore2` برای uid آن)، تا دیالوگ پشتیبان بتواند پیش از پشتیبان هشدار دهد، نه فقط بعد از آن در جزئیات پشتیبان. |
| `sysmount-status` | `{}` | `{ok,nomount,nm,ksu,live_capable,metamodule}` (`metamodule` = متاماژول سوارسازی فعال، خالی وقتی چیزی یافت نشود) |
| `sysmount-add` / `sysmount-del` / `sysmount-list` | `{package,priv?,force?}` | سوار کردن یک برنامه نصب‌شده به‌عنوان برنامه سیستمی (زیرماژول systemless، زنده از طریق NoMount وگرنه در راه‌اندازی بعدی)، `priv:true` آن را از `/system/priv-app` سرو می‌کند و فهرست مجاز privapp-permissions آن را به‌طور خودکار می‌نویسد. ‏`sysmount-add` مقدار `{ok,package,location,live,reboot_needed,install_source,install_source_opid,privapp_perms,hide_hint}` را برمی‌گرداند و منبع نصب ثبت‌شدهٔ برنامه را هم پاک می‌کند. هنگامی که تغییر سوارسازی دیگری در جریان است `ERR_SYSMOUNT_BUSY` برمی‌گرداند، و اگر بسته از پیش در محفظهٔ مشترک سوار شده باشد `ERR_ALREADY_MOUNTED` (با `by` و `sub`)، برای جایگزینی آن `force:true` را پاس دهید. ‏`sysmount-del` یک سوارسازی را حذف می‌کند و اگر آخرین مورد باشد، محفظهٔ خالی سوارسازی خود را نابود می‌کند (`container_removed:true`) (`sysmount-list`: `{ok,mounts:[{package,sub}]}`) |
| `sysmount-verify` | `{package?}` | `{ok,verifies:[{package,sub,ctx_ok,mounted_system,reboot_pending,healthy}]}` سلامت هر سوارسازی (همه، یا یکی): `ctx_ok` همان برچسب SELinux به نام `system_file` است که PMS نیاز دارد، `mounted_system` یعنی آیا PMS پیش‌تر آن را از `/system` سرو می‌کند، `reboot_pending` یعنی در انتظار راه‌اندازی مجدد. منبع نصب (نشانهٔ لودهنده) از طریق `install-source-status` بررسی می‌شود |
| `sysmount-gc` | `{}` | `{ok,container_removed}` خوددرمانی: اگر هیچ سوارسازی باقی نماند ظرف سوارسازی را حذف می‌کند (مثلا کاربر برنامه‌های سوارشده را دستی پاک کرده است). در راه‌اندازی اجرا می‌شود و از رابط کاربری قابل فراخوانی است |
| `hma-status` | `{packages:[...]}` | `{ok,hma_installed,config,results:[{package,hidden}]}` فقط‌خواندنی: آیا بسته‌های داده‌شده برای پنهان‌شدن در HMA-OSS پیکربندی شده‌اند؟ یک بسته `hidden` است اگر در `appList` یک قالب فهرست سیاه یا در هر `extraAppList` ویژهٔ یک هدف از پیکربندی زنده باشد. هرگز HMA-OSS را تغییر نمی‌دهد (پنهان‌سازی کار کاربر می‌ماند)، برای تأیید و یادآوری به کار می‌رود، نه برای اقدام |
| `sysmount-migrate` | `{}` | `{ok,migrated}` یک‌بار و خنثی‌اثر: سوارسازی‌ها را از ماژول قدیمی ویژهٔ هر ابزار به ماژول ناوگان مشترک `vdsysmount` منتقل می‌کند (هر دو ماژول VD اینجا سوار می‌کنند). گذارهای NoMount زنده‌اند، یک متاماژول هم‌پوشان راه‌اندازی بعدی را می‌گیرد (ماژول قدیمی برای حذف نشانه‌گذاری شده است). در راه‌اندازی اجرا می‌شود |
| `sysmount-apk` | `{apk,splits?,priv?,package?,force?}` | یک فایل APK سایدلودشده را مستقیما به‌عنوان برنامه سیستمی سوار می‌کند بدون آنکه نخست آن را نصب کند (`splits` آرایه‌ای از مسیرهای APK تکه‌تکه است که کنار پایه سوار می‌شوند، `force:true` یک سوارسازی موجود را جایگزین می‌کند وگرنه `ERR_ALREADY_MOUNTED` را با `by` و `sub` برمی‌گرداند) (بدون pm-install، بدون ورودی در /data)، یک سوارسازی تازه هیچ منبع نصبی ثبت نمی‌کند، پس داخلی به نظر می‌رسد، `priv:true` آن را از `/system/priv-app` سرو می‌کند اما فهرست مجاز privapp-permissions را به‌طور خودکار تولید نمی‌کند (بسته نخست نصب نمی‌شود)، پوشهٔ سوارسازی در صورت داده‌شدن با `package` نام‌گذاری می‌شود وگرنه با نام پایهٔ APK. `{ok,folder,location,live,reboot_needed,privapp_autogen,hide_hint}` را برمی‌گرداند، `hide_hint` از رابط کاربری می‌خواهد پنهان‌کردن برنامهٔ سیستمی جدید با HMA-OSS و مسیر سوارسازی آن با SUSFS را پیشنهاد دهد |
| `install-source-status` | `{package}` | `{ok,installer,initiating,originating,package_source,system,system_mounted,is_tell}` منبع نصب زندهٔ یک برنامه و اینکه آیا یک نشانهٔ لودهنده است (یک برنامهٔ سیستمی که هنوز نصب‌کنندهٔ یک فروشگاه را حمل می‌کند)، فقط‌خواندنی، برای هر کاربر یکسان |
| `install-source` | `{package,mode:"clear"\|"store",installer?}` | `{ok,opid}` تنظیم یا پاک‌کردن منبع نصب ثبت‌شدهٔ یک برنامهٔ نصب‌شده (جدا). `clear` آن را شبیه یک برنامهٔ سیستمی نشان می‌دهد، `store` نصب‌کننده و بستهٔ آغازگر را روی Play Store تنظیم می‌کند. پایگاه‌دادهٔ بسته‌ها نخست پشتیبان گرفته می‌شود، پس از یک راه‌اندازی مجدد اعمال می‌شود |
| `verifier-health` | `{}` | `{ok,package_verifier_enable,user_consent,adb_installs,is_tell}` گزارش فقط-خواندنی از تنظیمات راستی‌آزمای زمانِ-نصب، `is_tell` وقتی true است که کلید قدیمیِ `package_verifier_enable` حاضر و نه `1` باشد (یک تلِ وفاداری که یک نسخهٔ قدیمی‌تر می‌توانست جا بگذارد)، قابل‌پاک‌سازی به حالتِ غایبِ stock |
| `verifier-clean` | `{}` | `{ok,cleaned}` تنها با فرمانِ کاربر (هرگز خودکار): تنظیمِ قدیمیِ باقی‌ماندهٔ `package_verifier_enable` را حذف می‌کند تا به حالتِ غایبِ stock بازگردد، کلیدهای مدرن دست‌نخورده می‌مانند |
| `companion-status` / `companion-install` | `{}` | وضعیت همراه Google Drive `{ok,installed,bundled,versionCode}` / نصب درخواستی `{ok,installed,hma}` |
| `telegram-check` | `{}` | `{ok,is_auth}` وضعیت نشست تلگرام، به‌علاوهٔ حساب و کانال پس از ورود. ‏`is_auth:true` یعنی وارد شده، `ok:true` به‌تنهایی چنین معنایی ندارد |
| `telegram-send-code` / `telegram-sign-in` | `{phone}` / `{phone,code,password?}` | ورود به تلگرام، اگر حساب 2FA داشته باشد و `password` نباشد، `sign-in` مقدار `2FA_REQUIRED` برمی‌گرداند |
| `telegram-logout` | `{}` | `{ok,loggedout}`، نشست تلگرام را می‌بندد |
| `telegram-list` | `{}` | `{ok,backups:[{message_id,name,size,date}]}`، پشتیبان‌های ذخیره‌شده در کانال تلگرام (نام‌ها `<pkg>__<ts>_<vc>.vdb.tar`) |
| `telegram-pull` | `{message_id,name,user?}` | `{ok,opid}` یک پشتیبان را از تلگرام به حافظهٔ محلی دانلود می‌کند (detached)، سپس با جریان عادی `restore` بازیابی می‌شود |
| `telegram-delete` | `{message_id}` | `{ok,deleted:[...]}` یک پشتیبان را از کانال تلگرام با `message_id` حذف می‌کند (دسته‌ای: جداشده با کاما) |
| `rclone-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,rref,package,tsvc,kind?,name?}]}`، پشتیبان‌های Full که فقط روی ریموت در یک مقصد rclone ذخیره شده‌اند (‏`dest` شناسهٔ مقصد است و `rref` برابر `<pkg>/<ts_vc>` است). آینه‌ای که آنجا باشد با `mode:"mirror"`، مقدار `user` خودش و نام بسته در `rref` می‌آید. مقصدی که هنوز پشتیبانی ندارد فهرست خالی برمی‌گرداند، و مقصدی که شکست بخورد `ERR_DEST_UNREACH`، `ERR_DEST_TIMEOUT`، `ERR_DEST_AUTH` (ورود رد شد)، `ERR_DEST_DENIED` یا `ERR_DEST_PATH` برمی‌گرداند. ‏`timeout` به ثانیه است (پیش‌فرض 30) |
| `rclone-pull` | `{dest,rref,user?}` | `{ok,opid}` یک پشتیبان rclone که فقط روی ریموت ذخیره شده را به حافظهٔ محلی دانلود می‌کند (detached)، سپس با جریان عادی `restore` بازیابی می‌شود |
| `rclone-delete` | `{dest,rref}` | `{ok,deleted}` یک پشتیبان را از یک ریموت rclone حذف می‌کند، `rref` باید دقیقاً `<pkg>/<ts_vc>` باشد. برای حذف یک آینه، `{dest,rref:"<pkg>",mode:"mirror",user?}` را بفرستید |
| `snapshot-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,snapshot,sid,package,tsvc,host,user,size}]}` عکس‌های فوریِ restic که این ابزار روی یک مقصد restic ساخته است (`dest` شناسهٔ مقصد است، `snapshot` شناسهٔ کوتاه restic است، `package` از برچسبِ به‌ازای-بستهٔ عکس فوری می‌آید). WebUI این‌ها را با فهرست‌های rclone و Drive ادغام می‌کند |
| `gdrive-list` | `{dest}` | `{ok,dest,backups:[{dest,rref,package,tsvc,folder}]}` پشتیبان‌های Full ذخیره‌شده روی یک مقصد Google Drive (از راه برنامهٔ همدم)، `rref` برابر `<pkg>/<ts_vc>` است و `folder` شناسهٔ پوشهٔ Drive است که `gdrive-pull`/`gdrive-delete` می‌گیرند، یا `{ok:false,code:"ERR_DRIVE"}` |
| `gdrive-pull` | `{dest,rref,folder,user?}` | `{ok,opid}` (جدا) یک پشتیبانِ تنها-روی-ریموتِ Drive را در حافظهٔ محلی دانلود می‌کند (`rref` برابر `<pkg>/<ts_vc>`، `folder` شناسهٔ پوشهٔ Drive از `gdrive-list`)، سپس از راه جریان عادیِ `restore` بازیابی می‌شود |
| `gdrive-delete` | `{dest,folder}` | `{ok,deleted}` یک پشتیبان را از یک مقصد Google Drive با شناسهٔ `folder` درایو آن حذف می‌کند |
| `dests-list` / `dest-add` / `dest-test` / `dest-del` | `{}` / `{id,type,...}` / `{id,timeout?}` / `{id,force?}` | مدیریت مقصد. `type` یکی از `local` (`path`)، `rclone` (`remote`، `path?`)، `restic` (`repo`، `password`)، `gdrive` (`path?`) یا `telegram` (`path?` = نام یا شناسهٔ کانال) است. ‏`dests-list` مقدار `{ok,dests:[...]}` را برمی‌گرداند، `dest-add` مقدار `{ok,saved,removable}` را (`removable:true` = کارت SD یا درایو USB رمزگذاری‌نشده)، `dest-test` مقدار `{ok,reachable}` را، و `dest-del` مقصد محلی‌ای را که هنوز پشتیبان برنامه دارد با `ERR_DEST_HAS_BACKUPS` رد می‌کند مگر با `force:true` |
| `remote-add` / `remote-list` / `remote-del` | `{name,backend,params:{...}}` | مدیریت ریموت rclone (ورودی `rclone.conf` را می‌سازد که مقصدی از نوع `type:"rclone"` به آن اشاره می‌کند)، `backend` می‌تواند هر backendِ rclone باشد، بدون فهرست سفید (`{ok,name,backend}` / `{ok,remotes:[{name,type}]}` / `{ok,deleted}`) |
| `remote-authorize` | `{backend,client_id?,client_secret?}` | `{ok:true,url}` (موتور همین حالا مرورگر گوشی را از طریق یک Intent از نوع VIEW در اندروید روی آن URLِ رضایت باز کرده است) یا `{ok:false,code:"ERR_AUTHORIZE"}`. برای OAuthِ روی‌دستگاه، `rclone authorize <backend>` را روی یک سرور callback محلی (`127.0.0.1:53682`) اجرا می‌کند. |
| `remote-authorize-poll` | `{}` | در حال انتظار `{ok:true,done:false,url}`، پس از آنکه کاربر رضایت داد `{ok:true,done:true,token}` (همان `token` که باید به `remote-add` پاس داده شود)، یا `{ok:false,code:"ERR_AUTHORIZE"}`. |
| `remote-authorize-cancel` | `{}` | `{ok:true,cancelled:true}`، یک مجوزدهی در حال انتظار را متوقف می‌کند. |
| `cloud-status` | `{}` | `{ok,rclone,restic,fetchable,size}` (آیا فایل‌های اجرایی `rclone`/`restic` موجودند، آیا این نسخه `lite` می‌تواند آن‌ها را بیاورد، و حجم دانلود به بایت) |
| `cloud-fetch` | `{}` | `{ok,opid}` (جدا) دانلود+راستی‌آزمایی+نصب افزونه `rclone`/`restic` روی نسخه `lite` |
| `schedule-set` / `schedule-list` / `schedule-delete` | پایین را ببینید | کارهای زمان‌بندی‌شده (یک پشتیبان یا یک بازیابی، هدف‌گیری یک برنامه، یک مجموعه، یا همهٔ برنامه‌ها) (`{ok,job}` / `{ok,jobs:[...]}` / `{ok,deleted}`) |
| `scheduler-tick` | `{}` | `{ok,now,checked,ran,auto}` کارهای سررسیده را اجرا می‌کند + نگه‌داشت را اعمال می‌کند + ناظر پشتیبان‌گیری خودکار را اجرا می‌کند (ضربان راه‌اندازی این را فرا می‌خواند). پیش از نخستین بازگشایی قفل `{ok,skipped:"ce_locked"}` برمی‌گرداند |
| `update-check` | `{timeout?}` | `{ok,current_version,current_code,latest_version,latest_code,update_available,zipUrl,changelog,notes}` (جدا نیست، بی‌درنگ برمی‌گردد، در صورت شکست `ERR_UPDATE_CHECK`، پایین را ببینید) |
| `backup-batch` | `{packages:[...], ...backup args}` | `{ok,opid}` (detached) چندین برنامه را در یک عملیات جدا پشتیبان‌گیری می‌کند، پیشرفت `n`/`of` را حمل می‌کند. شکست یک برنامه دسته را متوقف نمی‌کند. |
| `restore-batch` | `{refs:[...],batch_password?,ssaid_pkgs?, ...restore args}` | `{ok,opid}` (جدا) چندین پشتیبان را در یک عملیات جدا بازیابی می‌کند، پیشرفت `n`/`of` را حمل می‌کند. شکست یک برنامه دسته را متوقف نمی‌کند. ‏`batch_password` روی برنامه‌هایی امتحان می‌شود که عبارت عبور ذخیره‌شده‌شان کار نمی‌کند، و `ssaid_pkgs` تنها برنامه‌هایی را فهرست می‌کند که SSAID آن‌ها بازیابی می‌شود. |
| `list-volumes` | `{}` | `{ok,volumes:[{path,removable,id?}]}` حجم‌های ذخیره‌سازی برای انتخابگر پوشه: داخلی به‌علاوه کارت SD / USB جداشدنی. |
| `config-export` | `{password,dest?}` | `{ok,opid}` (جدا) تنظیمات، کارها، مقصدها، اعتبارنامه‌ها و کلیدها را به یک فایل رمزگذاری‌شده با عبارت عبور زیر `.export/` در پوشه پشتیبان‌ها، یا در مقصد محلی نام‌برده در `dest` (مقصد ابری رد می‌شود)، برون‌بری می‌کند. ورود تلگرام در آن گنجانده نمی‌شود. |
| `config-import` | `{ref,password}` | `{ok,opid}` (جدا) یک فایل تنظیمات برون‌بری‌شده را دوباره در این دستگاه ادغام می‌کند. مدخل‌های هم‌نام با موارد درون‌ریزی‌شده جایگزین می‌شوند و بقیه نگه داشته می‌شوند. کلید رمزگذاری خود این دستگاه می‌ماند و کلید درون‌ریزی‌شده به آن افزوده می‌شود. |
| `config-exports` | `{dest?}` | `{ok,exports:[{ref,name,size}]}` فایل‌های تنظیمات رمزگذاری‌شده موجود برای درون‌ریزی را فهرست می‌کند. |
| `wipe-credentials` | `{}` | `{ok,wiped}` هر ورود ذخیره‌شده را حذف می‌کند: گذرواژه‌های مقصدها، عبارت‌های عبور پیش‌فرض، ریموت‌های rclone، نشست تلگرام و کلید رمزگذاری دستگاه. مقصدها، کارها و پشتیبان‌ها می‌مانند. |
| `reset-data` | `{config?,backups?}` | `{ok,reset}` از نو شروع می‌کند و قابل بازگشت نیست (WebUI یک تأیید صریح می‌خواهد). تنها وضعیت خود ماژول، اعتبارنامه‌ها و پوشه‌های پشتیبان محلی آن را حذف می‌کند. هرگز به آنچه در یک ریموت ابری ذخیره شده دست نمی‌زند. ‏`backups:true` پوشه‌های پشتیبان محلی را حذف می‌کند. ‏`config:true` پیکربندی، مقصدها، کارها، کلیدها و اعتبارنامه‌های این ماژول را حذف می‌کند، از جمله ورودهای rclone و نشست تلگرامِ ذخیره‌شده روی این دستگاه. ‏`reset` نام می‌برد چه چیزی پاک شد |
| `pass-set-global` | `{password}` | `{ok,set}` عبارت‌عبور پیش‌فرضِ سراسریِ پشتیبان را ذخیره (یا با یک `password` خالی، پاک) می‌کند، فقط-root و فقط-نوشتنی، مقدار هرگز بازگردانده نمی‌شود، `set` می‌گوید آیا اکنون یکی ذخیره شده است |
| `pass-set-app` | `{package,password}` | `{ok,set}` عبارت‌عبور پیش‌فرضِ به‌ازای-برنامه را ذخیره یا پاک می‌کند (`password` خالی پاک می‌کند)، برای آن بسته هنگامی که هیچ عبارت‌عبور صریحی داده نشده باشد به کار می‌رود |
| `pass-status` | `{package?}` | `{ok,global,app}` اینکه آیا یک عبارت‌عبور پیش‌فرضِ سراسری ذخیره شده و، وقتی `package` داده شود، آیا آن برنامه از آنِ خود را دارد، تنها بولی‌ها، هرگز خودِ عبارت‌عبور |
| `log-prune` | `{}` | `{ok,pruned}` گزارش‌های عملیات مدت‌ها پیش پایان‌یافته را هرس می‌کند، دنباله ممیزی را محدود می‌کند و آیکون‌های کهنه را حذف می‌کند (سرویس بوت آن را فرا می‌خواند). |
| `sanitize` | `{}` | `{ok,sanitized}` نمایانی پوشه‌های پشتیبان (0755) را برای هر کاربر اندروید دوباره اعمال می‌کند، تا یک مدیر فایل بتواند پوشه‌هایی را باز کند که یک کپی خام root یا یک پشتیبان پیش از v1.03.2 تنها برای مالک قابل دسترسی گذاشته است، و پوشه‌ها را از گالری‌ها بیرون نگه می‌دارد. |
| `boot-sweep` | `{}` | `{ok,reaped}` باقی‌مانده‌های یک پشتیبان را که قطع یا به‌اجبار متوقف شده جمع می‌کند (سرویس بوت آن را فرا می‌خواند)، پشتیبانی که شکست می‌خورد یا لغو می‌شود پیش‌تر توسط کارگر خودش پاک‌سازی شده است. |
| `sysrestore-sweep` / `keystore-vault-apply` | هیچ | قلاب‌های بوت، برای فراخوانی توسط عامل نیستند: نخستین دادهٔ یک بازیابی-به‌عنوان-سیستمِ در انتظار را اعمال می‌کند، دومی گاوصندوق KeyStore آماده‌شده توسط `keystore-restore` را جایگزین می‌کند |

> سوارسازی‌های برنامه‌های سیستمی در ماژول ناوگان مشترک `/data/adb/modules/vdsysmount` زندگی می‌کنند (یک ماژول بار خنثی که هر ماژول VD که زودتر سوار کند آن را بایت‌به‌بایت یکسان می‌کارد). منشأ هر سوارسازی زیر `vdsysmount/.vdmeta/<sub>/<pkg>` (بیرون از درخت هم‌پوشان `system/`) نگه داشته می‌شود، و ماژول به‌محض آنکه هیچ سوارسازی باقی نماند خود را نابود می‌کند، از هر یک از دو ابزار.

### میدان‌های `progress`

پرس‌وجوی `progress` فایل زنده `progress-<opid>.json` عملیات را برمی‌گرداند. این‌ها **میدان‌های
پایه** هستند (`item` پس از پایان عملیات حذف می‌شود):

| میدان | نوع | معنا |
|-------|------|---------|
| `opid` | string | شناسه عملیات |
| `percent` | int | پیشرفت ۰ تا ۱۰۰ |
| `phase` | string | برچسب فاز کنونی |
| `item` | string | نوع موردی که در حال پردازش است |
| `done` | bool | در یک نوشتن پایانی (finish / dry-run / restore-test) برابر true می‌شود |

یک نوشتن پایانی `ok` (bool)، `code` (در موفقیت `ERR_NONE`) و گاهی `warn` را می‌افزاید.

یک عملیات در حال اجرا ممکن است این میدان‌های زنده **اختیاری** را نیز داشته باشد. هنگام
نامعلوم‌بودن غایب یا خالی‌اند و **در نوشتن‌های پایانی حذف می‌شوند** (یک دستهٔ پایان‌یافته
`n` و `of` را نگه می‌دارد):

| میدان | نوع | معنا |
|-------|------|---------|
| `rate` | string | سرعت انتقال، مثلا `"4.2 MiB/s"` (خالی = نامعلوم) |
| `eta` | string | زمان تخمینی باقی‌مانده، مثلا `"1m12s"` (خالی = نامعلوم) |
| `n` | int | نمایه مورد کنونی (۰ = نامعلوم) |
| `of` | int | شمار کل اقلام (۰ = نامعلوم) |
| `cur` | string | نام مورد کنونی (خالی = هیچ) |

انتقال‌های rclone مقدارهای `rate`/`eta` را پر می‌کنند (درصد از rclone می‌آید)، پشتیبان‌های Full
محلی `n`/`of`/`cur` را پر می‌کنند، و یک دسته `eta` را با برآورد خودش پر می‌کند. برچسب‌های فاز
شامل فاز مهر جمع کنترلی **`verified`** و، برای انتقال‌های ابری، **`transfer`** و
**`mirror <item>`** هستند.

### آرگومان‌های `backup`

```json
{
  "package": "com.example.app",
  "user": 0,
  "mode": "full",                 // full | snapshot | mirror | differential
  "compression": "zstd:10",       // none | lz4 | zstd[:N] | gzip
  "items": ["apk","data","data_de","obb","external","media"],
  "encrypt_data": false,
  "encrypt_apk": false,
  "password": "...",              // وقتی encrypt_data یا encrypt_apk برابر true باشد لازم است،
                                  // مگر آنکه عبارت عبور پیش‌فرضی ذخیره شده باشد
  "dest": "local",                // local | <destination id>
  "verify": true,                 // هر بایگانی را در برابر مانیفست دوباره هش می‌کند (پیش‌فرض روشن برای Full)
  "dry_run": false,               // true = برنامهٔ اندازه را گزارش می‌دهد، چیزی نمی‌نویسد
  "ssaid": false,                 // با انتخاب صریح، پایین را ببینید
  "netpolicy": false,             // با انتخاب صریح، خط‌مشی شبکهٔ ویژهٔ برنامه
  "manual": false                 // true = یک پشتیبان تعاملی تکی، همین موردها را دقیقا نگه می‌دارد
                                  // حذف یا false می‌گذارد config.app_items (نگاشت مورد برای هر برنامه)
                                  // این مجموعه را در اجراهای گروهی، خودکار و زمان‌بندی‌شده تغییر دهد
}
```

درخواست رمزگذاری بدون عبارت عبور، و بدون عبارت پیش‌فرض ذخیره‌شده، با `ERR_CRYPTO_PASS` شکست می‌خورد.
هیچ چیز بدون رمز نوشته نمی‌شود: حالتی که نمی‌توان رمزگذاری‌اش کرد، کار را با `ERR_MIRROR_ENC` یا
`ERR_DIFF_ENC` رد می‌کند.

‏`restore`/`import` مقدار `{ref}` (یک دایرکتوری پشتیبان / مرجع اسکن) را می‌گیرند.
‏`restore` همچنین این‌ها را می‌پذیرد: `"items"` (زیرمجموعه‌ای از انواع موردهای پشتیبان برای
بازیابی، برای همه آن را حذف کنید، فهرست خالی با `ERR_RESTORE` رد می‌شود)، `"test": true` (استخراج به یک دایرکتوری موقت و راستی‌آزمایی،
بدون دست‌زدن به برنامه زنده)، `"password"` برای یک پشتیبان
رمزگذاری‌شده، `"ssaid"` و `"netpolicy"` (هر دو با انتخاب صریح)، و گزینه‌های منبع نصب `"spoof_installer"` (پیش‌فرض از
پیکربندی، نصب‌کننده را هنگام نصب روی Play Store تنظیم می‌کند) و `"deep_spoof": true` (پیشرفته و با
انتخاب صریح، افزون بر آن با ویرایش پایگاه‌دادهٔ بسته‌ها بستهٔ آغازگر و منبع بسته را جعل می‌کند و پس از
یک راه‌اندازی مجدد اعمال می‌شود)، و`"as_system": true` (سوار کردن APK(های) پشتیبان‌گرفته‌شده به‌عنوان یک برنامهٔ سیستمی به‌جای نصب آن‌ها، پس برنامه در راه‌اندازی مجدد بعدی به یک برنامهٔ سیستمی تبدیل می‌شود، آنگاه که یک قلاب بوت دادهٔ پشتیبان‌گرفته‌شده را به‌صورت یک بازیابی فقط-داده اعمال می‌کند، و دادهٔ رمزگذاری‌شده به تعویق نمی‌افتد بلکه پس از راه‌اندازی مجدد به‌صورت دستی بازیابی می‌شود)، و`"data_only": true` (بازیابی تنها داده‌ها در یک برنامهٔ از پیش موجود، که آن قلاب بوت از آن استفاده می‌کند). `sysrestore-sweep` خودِ همان قلاب بوت است (هنگام بوت از service.sh اجرا می‌شود و هر بازیابی-به‌عنوان-سیستمِ در انتظار را به‌محض آنکه برنامه uid بگیرد اعمال می‌کند). ‏`import` مقدار `"from": "neo" | "databackup"` و، برای یک پشتیبان
Neo رمزگذاری‌شده، مقدار `"password"` را می‌گیرد.

یک عکس فوری یا آینه با مقصد و بسته بازیابی می‌شود، بدون `ref`: این را بفرستید
`{"mode":"snapshot","dest":"<id>","package":"com.example.app","snapshot":"<id>"}` (برای تازه‌ترین
عکس فوری آن بسته، `snapshot` را ننویسید) یا
`{"mode":"mirror","dest":"<id>","package":"com.example.app"}`، به‌علاوهٔ `"user"` وقتی کاربر، مالک
نباشد. آینه `"items"` را هم رعایت می‌کند. در یک مقصد مشترک، هر کاربر Android یک Mirror جداگانه از برنامه دارد.
‏`"test": true` برای پشتیبانی است که `ref` دارد، عکس فوری یا آینه آن را با `ERR_INVALID_ARGS` رد می‌کند.
بازیابی پیش از نخستین تغییر همه‌چیز را بررسی می‌کند: کمبود فضا با `ERR_RESTORE_SPACE` شکست می‌خورد، و نبودن هیچ‌یک از
`items` درخواستی در پشتیبان با `ERR_NO_ITEMS`، و در هر دو حالت برنامه دست‌نخورده می‌ماند.

### آرگومان‌های `schedule-set`

یک کار زمان‌بندی‌شده **یک** هدف و یک **کنش** برمی‌گزیند:

```json
{
  "id": "nightly-games",
  "action": "backup",             // "backup" (پیش‌فرض) | "restore"
  "package": "com.example.app",   // یک برنامه   (یا)
  "packages": ["com.a","com.b"],  // یک مجموعه برنامه   (یا)
  "all": true,                    // همهٔ برنامه‌هایی که کاربر نصب کرده، منهای فهرست برنامه‌های مستثنا
  "user": 0,                      // یک کاربر Android برای پشتیبان‌گیری (پیش‌فرض 0، مالک)
  "users": "all",                 // یا چند کاربر: "all" (هر کاربر در زمان اجرا) | [0, 10]
  "cron": "daily",                // hourly | daily | weekly
  "at": "02:30",                  // HH:MM
  "mode": "full",
  "dest": "local",
  "keep": 5,
  "items": ["apk","data"],
  "require_wifi": false,          // دروازه: اجرا تنها روی Wi-Fi
  "require_charging": false,      // دروازه: اجرا تنها هنگام شارژ
  "min_battery": 0,               // دروازه: اجرا تنها در این سطح باتری یا بالاتر % (0-100)
  "days": [1,2,3,4,5]             // دروازه: اجرا تنها در این روزهای هفته (0=یکشنبه)
}
```

برای هدف دقیقا **یکی** از `package` یا `packages` یا `all` را بدهید. یک کار `backup` همان
`mode`/`dest`/`keep`/`items` همیشگی را نگه می‌دارد (برای همه‌چیز `items` را حذف کنید). برنامه‌ای
که در نگاشت پیکربندی `app_items` مجموعهٔ خودش را دارد به‌جای آن از همان مجموعه استفاده می‌کند.
‏`keep` تنها انبارهٔ داخلی را هرس می‌کند، پس نسخه‌هایی که فقط در مقصد محلی دیگر یا یک ریموت
هستند هرس نمی‌شوند. یک کار `restore` (‏`action: "restore"`) **تازه‌ترین** پشتیبان هر برنامهٔ هدف
(یا یک `ref` صریح) را بازمی‌گرداند و **در هر اجرا داده‌های کنونی برنامه را
بازنویسی می‌کند**: عمدی و با انتخاب صریح است، پس تنها بنا بر درخواست مستقیم کاربر آن را تنظیم
کنید.

«تازه‌ترین» در انبارهٔ داخلی و در مقصدهای محلی تنظیم‌شده جست‌وجو می‌شود، و تنها میان پشتیبان‌های
کاربری که کار برای اوست. وقتی رمزنگاری روشن است، کار `mirror` با `ERR_MIRROR_ENC` رد می‌شود مگر آنکه
`encrypt_data: false` و `encrypt_apk: false` را داشته باشد، چون Mirror فایل‌های رمزنشده است.
`schedule-list` کار ذخیره‌شده‌ای را که رد خواهد شد با `blocked` نشان می‌دهد.

کاربران هدف را یا با `user` (یک شناسهٔ کاربر Android، پیش‌فرض 0، مالک) یا با `users` تعیین کنید:
آرایه‌ای از شناسه‌ها، یا رشتهٔ `"all"` برای پوشش هر کاربر موجود در زمان اجرا، تا نمایهٔ کاری که
بعدا افزوده شود همچنان پشتیبان‌گیری شود. این کار برای هر کاربر یک پشتیبان اجرا می‌کند. اگر هیچ‌یک
از دو میدان را ندهید، مالک (کاربر 0) استفاده می‌شود.

### مهار زمان‌بند

یک کار زمان‌بندی‌شده ممکن است **شرط‌های دروازه اختیاری** داشته باشد. وقتی دروازه یک کار
سررسیده برآورده نشود، کار **رد می‌شود و در تیک بعدی بدون پیش‌بردن زمان‌بندی‌اش دوباره تلاش
می‌شود** (`last_run` آن مهر نمی‌شود، پس به‌محض برقراری شرط اجرا می‌شود):

| میدان | نوع | دروازه |
|-------|------|------|
| `require_wifi` | bool | اجرا تنها هنگام اتصال به Wi-Fi |
| `require_charging` | bool | اجرا تنها هنگام شارژ |
| `min_battery` | int (0-100) | اجرا تنها در این سطح باتری یا بالاتر |
| `days` | array of int (0-6، 0=یکشنبه) | اجرا تنها در این روزهای هفته |

افزون بر این‌ها همواره یک بررسی کمینه **ایمنی حرارتی** اعمال می‌شود: یک عملیات زمان‌بندی‌شده
تا وقتی دستگاه به‌طور بحرانی داغ است رد می‌شود. هر رد دروازه در رد پای حسابرسی به‌صورت
`op:"scheduler-gated"` با `reason` ای از `wifi` / `charging` / `battery` / `days` /
`thermal` نوشته می‌شود.

### قابلیت اطمینان دسته

یک دسته (`backup-batch` با `packages`، `restore-batch` با `refs`) هر برنامه را در زیرپوستهٔ خودش اجرا می‌کند، تا یک برنامه نتواند بقیه را خراب کند:

- **‏`batch_app_timeout`** (پیکربندی، ثانیه، پیش‌فرض `1800`، `0` غیرفعال می‌کند): اگر برنامه‌ای بیشتر طول بکشد، درخت فرایندهایش پایان می‌یابد، به‌عنوان `ERR_TIMEOUT` ثبت می‌شود و دسته ادامه می‌یابد، تا یک برنامهٔ گیرکرده هرگز کل اجرا را متوقف نکند.
- **نتیجهٔ جزئی**: نوشتهٔ پایانی شامل `ok`، `n` از `of`، شمارش `fails` به‌صورت `{code:count}` (مثلاً `{"ERR_NO_SPACE":24}`)، `failed` (`[{pkg,code}]`، کدام برنامه‌ها شکست خوردند و چرا)، `skipped` (چند مورد عمدا کنار گذاشته شد، مانند مدیر روت) و `free` (بایت‌های باقی‌مانده در سیستم‌فایل پشتیبان‌ها) است. دستهٔ جزئی `ERR_BATCH_PARTIAL` است، نه یک خطای کور.
- **یک تلاش دوباره**: برنامه‌ای که به دلیلی گذرا شکست بخورد (نوشتن ناقص، انتقال قطع‌شده) پیش از آنکه شکست‌خورده به شمار آید یک بار دیگر امتحان می‌شود.
- **تنظیم حرارتی** (پیکربندی `thermal_throttle`، پیش‌فرض روشن): میان برنامه‌ها وقتی دستگاه داغ است، کارگر برای خنک‌شدن مکث می‌کند و یک مرحلهٔ پیشرفت `cooling` منتشر می‌کند، تا اجرای طولانی دستگاه را بیش از حد گرم نکند.
- **برآورد فضا پیش از اجرا** (پیکربندی `space_preflight`، پیش‌فرض روشن): پیش از یک دسته به مقصد محلی، حجم فشرده‌نشدهٔ دادهٔ برنامه‌های انتخاب‌شده جمع زده می‌شود، اگر هم‌اکنون از فضای آزاد مقصد فراتر رود، دسته از پیش با `ERR_NO_SPACE` (به‌همراه فیلد `need`) متوقف می‌شود، به‌جای آنکه دیسک را نیمه‌کاره پر کند. برای مقاصد دوردست جریانی رد می‌شود.

### پوشه‌ها، فضای ابری و ویرایش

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

‏`path-backup` با `paths` برای هر پوشه یک پشتیبان می‌سازد و `keep` پشتیبان‌های قدیمی‌تر هر کدام
را هرس می‌کند. زمان‌بندی با `kind` برابر `files` یا `adb` برنامه‌ای نمی‌گیرد و `files` مسیر
`/data/adb` را با `ERR_JOB_PATH` رد می‌کند. `restore-batch` با `cloud` هر مورد را دانلود و
بازیابی می‌کند و نسخه دانلودشده را برمی‌دارد. فهرست‌های ابری پشتیبان‌های پوشه و `/data/adb` را
با `kind` برابر `path` یا `adb` و `package` خالی نشان می‌دهند. `snapshot-delete` مقدار کامل
`sid` را از `snapshot-list` می‌گیرد و وقتی فضا آزاد نشود با `WARN_SNAPSHOT_SPACE` هشدار می‌دهد.
`remote-info` هرگز گذرواژه برنمی‌گرداند و `edit` فقط پارامترهایی را که می‌فرستید تغییر می‌دهد.

با کلید پیکربندی `cloud_keep=true`، `keep` نسخه‌های کهنه‌تر را در فضای ابری یا مخزن عکس‌لحظه‌ای هم
حذف می‌کند. تنها آنچه را این دستگاه فرستاده می‌شمارد، و وقتی چیزی حذف نشود با `WARN_CLOUD_KEEP`
پایان می‌یابد.

### آرگومان‌های `remote-add`

یک مقصد ابری مقصدی از نوع `type:"rclone"` است که یک ریموت `rclone` را نام می‌برد،
آن ریموت را نخست با `remote-add` بسازید. `backend` می‌تواند **هر backendِ rclone** باشد،
هیچ فهرست سفیدی وجود ندارد. `remote-add` هر نام backend ای را می‌پذیرد (`dropbox`، `onedrive`،
`box`، `pcloud`، `mega`، `b2`، `s3`، `sftp`، `smb`، `webdav`، `ftp`، `drive` و حدود ۷۰ مورد
دیگری که rclone پشتیبانی می‌کند)، و `params` مستقیماً به‌صورت جفت‌های `key=value` به پیکربندی
`rclone` منتقل می‌شوند. میدان‌های گذرواژه مبهم‌شده ذخیره می‌شوند، هرگز به‌صورت صریح. backendهای
رایج و `params` آن‌ها:

```
sftp   : host, port, user, pass           smb  : host, port, user, pass
ftp    : host, port, user, pass           webdav: url, vendor, user, pass
s3     : provider, access_key_id, secret_access_key, endpoint, region
drive  : token, scope                     (token = output of `rclone authorize "drive"`)
```

**‏OAuthِ روی‌دستگاه (بدون رایانه).** backendهایی که به ورود از طریق مرورگر نیاز دارند
(Google Drive، Dropbox، OneDrive، Box، pCloud) به رایانه یا توکنِ دستی‌چسبانده نیاز ندارند.
`remote-authorize` را با `{backend}` فراخوانی کنید: موتور `rclone authorize <backend>` را
روی یک سرور callback محلی (`127.0.0.1:53682`) اجرا می‌کند و مرورگر خودِ گوشی را از طریق یک
Intent از نوع VIEW در اندروید روی صفحه رضایتِ ارائه‌دهنده باز می‌کند و `{ok:true,url}`
برمی‌گرداند (یا `{ok:false,code:"ERR_AUTHORIZE"}`). `remote-authorize-poll` (`{}`) را poll
کنید: در حال انتظار `{ok:true,done:false,url}` و پس از تأیید کاربر `{ok:true,done:true,token}`
برمی‌گرداند، آن `token` را به `remote-add` پاس دهید. `remote-authorize-cancel` (`{}`) یک
مجوزدهی در حال انتظار را متوقف می‌کند (`{ok:true,cancelled:true}`). چسباندن دستیِ خروجی
`rclone authorize "<backend>"` از هر رایانه‌ای همچنان به‌عنوان راه‌حل پشتیبان پشتیبانی می‌شود.

‏Google Drive دو مسیر دارد: همین ریموت `drive` یا برنامهٔ همراه اختیاری. rclone کلاینت OAuth مشترک خود را کنار
می‌گذارد، پس از کلاینت خود کاربر استفاده کنید: `client_id` و `client_secret` را به `remote-authorize` بدهید و همان
دو را همراه توکن در `params` مربوط به `remote-add` بگذارید. توکن تنها با کلاینتی کار می‌کند که آن را درخواست کرده
است. هر دو به‌صورت مقصدهای عادی پایان می‌یابند.

### سیاست شبکه

میدان پیکربندی `network_policy` کنترل می‌کند که انتقال‌های ابری از کدام اتصال می‌توانند استفاده
کنند: `any` (پیش‌فرض)، `wifi`، `mobile`، یا `off` (هیچ انتقال ابری). آن را با `config-set` تنظیم
کنید. وقتی `wifi` یا `mobile` باشد، هر انتقال ابری (بارگذاری Full با `rclone`/Drive، همگام‌سازی
Mirror، پشتیبان/بازیابی snapshot ریموت `restic`، بازیابی Mirror) نخست حامل فعال را بررسی می‌کند
و اگر همخوان نباشد با `ERR_NET_POLICY` سقط می‌شود، هم برای کارهای دستی و هم زمان‌بندی‌شده. با
`off` همهٔ آن‌ها با همین کد سقط می‌شوند. مقصدهای محلی هرگز محدود نمی‌شوند.

### یکپارچگی و سهمیه ابری

- **مهر جمع کنترلی (rclone، حالت Full).** پس از یک کپی موفق به یک ریموت `rclone`، وقتی `verify`
  روشن باشد، موتور یک بررسی جمع کنترلی ریموت (`rclone check`) اجرا می‌کند، ناسازگاری عملیات را
  با `ERR_VERIFY` ناموفق می‌کند. بک‌اندهایی که هیچ هش مشترکی با سمت محلی ندارند رد می‌شوند (شکست
  نیست).
- **بررسی سهمیه (ابری، حالت Full).** پیش از یک بارگذاری در حالت Full به یک ریموت `rclone`،
  موتور فضای آزاد ریموت (`rclone about --json`) را پرس‌وجو می‌کند و اگر پشتیبان جا نشود با
  `ERR_QUOTA` رد می‌کند. ریموت‌هایی که اطلاعات سهمیه گزارش نمی‌کنند رد می‌شوند. حالت Mirror یک
  همگام‌سازی دلتاست و مستثناست.

### فایل‌های اجرایی ابری (نسخه `lite`)

نسخه `full` همه فایل‌های اجرایی را بسته‌بندی‌شده دارد و هرگز به شبکه نیاز ندارد. نسخه `lite` دو
فایل بزرگ‌تر، `rclone` و `restic`، را حذف می‌کند و آن‌ها را هنگام نیاز در نخستین باری که یک کنش
ابری یا snapshot اجرا می‌کنید می‌آورد. `cloud-status` گزارش می‌دهد که آیا از پیش موجودند، آیا این
نسخه می‌تواند آن‌ها را بیاورد، و حجم دانلود به بایت. `cloud-fetch` **جدا** اجرا می‌شود (`progress`
را با `opid` آن پرس‌وجو کنید): افزونه `rclone`+`restic` مخصوص هر معماری را دانلود می‌کند، آن را در
برابر SHA-256 پخته‌شده در ماژول راستی‌آزمایی می‌کند، و آن را در کش زمان اجرا نصب می‌کند. فازهای
پیشرفت آن `downloading` و `verifying` و `installing` هستند، کد نهایی در صورت موفقیت `ERR_NONE` است،
و در صورت شکست `ERR_FETCH` (دانلود ناموفق) / `ERR_FETCH_VERIFY` (ناسازگاری جمع کنترلی، دور انداخته
شد). روی نسخه `full` غیرضروری است. یک `backup`/`restore` به مقصد ابری یا snapshot روی نسخه `lite`،
پیش از آنکه فایل‌های اجرایی موجود باشند، با `ERR_CLOUD_FETCHABLE` شکست می‌خورد، کلاینت باید اجرای
`cloud-fetch` را پیشنهاد دهد و سپس دوباره تلاش کند.

### دسته‌های پشتیبان ویژه

‏`special-categories` گزارش می‌دهد که یک دستگاه چه دسته‌های سیستم‌گستری دارد، `special-backup`
آن‌هایی را که در `categories` پاس می‌دهید می‌گیرد و `special-restore` دوباره آن‌ها را اعمال می‌کند.
دسته‌ها این‌هایند:

| دسته | چیست | معنای بازیابی |
|----------|-----------|-------------------|
| `messages` | SMS/MMS | جایگزینی ارائه‌دهنده (پاک‌سازی + استخراج) |
| `rcs` | گفتگوی RCS (Google Messages، `bugle_db`)، همچنین به‌صورت قابل‌حمل به `rcs.json` صادر می‌شود | جایگزینی داده‌های برنامه (پاک‌سازی + استخراج)، همان دستگاه |
| `contacts` | مخاطبان و گزارش تماس | جایگزینی ارائه‌دهنده (پاک‌سازی + استخراج) |
| `wifi` | شبکه‌های Wi-Fi ذخیره‌شده | جایگزینی ارائه‌دهنده (پاک‌سازی + استخراج) |
| `bluetooth` | جفت‌شدن‌های Bluetooth | جایگزینی ارائه‌دهنده (پاک‌سازی + استخراج) |
| `calendar` | ارائه‌دهنده تقویم (`com.android.providers.calendar`، برنامه + داده)، همچنین به‌صورت قابل‌حمل به `calendar.json` صادر می‌شود | جایگزینی ارائه‌دهنده (پاک‌سازی + استخراج) |
| `wallpaper` | کاغذدیواری صفحه خانه و قفل به‌علاوه `wallpaper_info.xml`، خام (دودویی) ذخیره‌شده | فایل‌ها جایگزین می‌شوند |
| `dns` | حالت و مشخص‌گر DNS خصوصی، خوانده‌شده از تنظیمات | `settings put` خنثی‌پذیر |
| `system_settings` | تخلیه کامل تنظیمات system/global/secure | **انتخابی**، `settings put` خنثی‌پذیر، تنظیمات دستگاه را بازنویسی می‌کند |

**‏`system_settings` به‌شدت انتخابی و در بازیابی ویرانگر است.** مانند `ssaid`، هنگام بازیابی
تنظیمات سراسر دستگاه را بازنویسی می‌کند، پس پشت رضایت صریح کاربر مهار شده و در رد پای حسابرسی
نوشته می‌شود. آوردن نام دسته کافی نیست: فراخوان باید `"system_settings": true` را هم، در
پشتیبان‌گیری و در بازیابی، داشته باشد، وگرنه رد می‌شود. هرگز آن را به‌صورت پیش‌فرض برنگزینید،
تنها بنا بر درخواست مستقیم و عامدانه کاربر.
آنچه به خود دستگاه تعلق دارد هرگز نوشته نمی‌شود: شناسه‌های آن، اشکال‌زدایی USB، بررسی‌کننده برنامه‌ها و وضعیت راه‌اندازی اولیه.

### پشتیبان مستقل مسیر

‏`path-backup` / `path-restore` از **هر مسیر مطلق**: یک پوشه یا یک فایل تنها، روی ذخیره مشترک یا
زیر `/data`، بیرون از مدل هر-برنامه، پشتیبان می‌گیرند و آن را بازمی‌گردانند. بایگانی به‌صورت
`tar.zst` به‌علاوه یک `manifest.json` با قالب خودِ VDBackup نوشته می‌شود (مهر‌و‌موم‌شده با SHA-256، با
یک کیت RECOVERY هنگام رمزگذاری) زیر `.paths/` در دایرکتوری پشتیبان‌ها.

```json
// path-backup
{ "path": "/sdcard/DCIM/Camera", "compression": "zstd:10",
  "encrypt_data": true, "password": "..." }
// path-restore
{ "ref": "<.paths ref>", "confirm": true, "password": "..." }
```

- مسیر منبع باید **مطلق** باشد و زیر یکی از ریشه‌های مجاز: `/storage/emulated`، `/data/media`،
  `/sdcard`، `/data`، یا یک کارت SD یا درایو USB سوارشده (`/storage/<id>`، `/mnt/media_rw/<id>`). مسیری که وجود ندارد با `ERR_NO_PATH` شکست می‌خورد، مسیری بیرون از ریشه‌های
  مجاز، یا مسیری که `..` دارد، با `ERR_BAD_PATH` شکست می‌خورد.
- ‏`path-restore` به مکان اصلی بازمی‌نویسد، پس ویرانگر است و `"confirm": true` را می‌طلبد، یک مهار
  پراصطکاک، مانند `special-restore`. یک `ref` که پشتیبان مسیر معتبری نیست با `ERR_BAD_REF` شکست
  می‌خورد.
- **رمزگذاری** وقتی روشن است که `encrypt_data` درست باشد، در فراخوان یا در پیکربندی، یا وقتی فراخوان
  فقط یک `password` بفرستد. عبارت عبور همان `password` است، یا عبارت پیش‌فرض ذخیره‌شده. اگر هیچ‌کدام
  در دسترس نباشد پشتیبان‌گیری با `ERR_CRYPTO_PASS` شکست می‌خورد، هرگز بدون رمز نوشته نمی‌شود.
- هر دو **جدا** اجرا می‌شوند، `progress` را با `opid` بازگشتی پرس‌وجو کنید.

### پشتیبان سیستم‌فایل /data/adb

‏`adb-backup` / `adb-restore` محیط روت زیر /data/adb (ماژول‌ها، داده‌ها و پیکربندی‌هایشان) را
پشتیبان می‌گیرند و بازمی‌گردانند، با یک انتخابگر درخت تنبل (`adb-list` هر بار یک سطح، و `adb-du`
برای اندازه یک پوشه به‌هنگام درخواست).

- کامل یا گزینشی در هر دو سو: برای همه‌چیز `paths` را حذف کنید، یا زیرمسیرهای انتخاب‌شده را بدهید
  (نسبت به /data/adb)، بازگردانی همان `paths` را می‌گیرد.
- **وفاداری برای هر فایل:** بایگانی زمینه SELinux، مالک و xattrs هر فایل را نگه می‌دارد و بازگردانی
  به آن تکیه می‌کند، هرگز یک `chcon` فراگیر اعمال نمی‌کند، که زمینه‌های ناهمگون /data/adb را تخت
  می‌کند و روت را از کار می‌اندازد. ‏`adb-restore` روی درخت زنده استخراج می‌کند، هرگز آن را پاک نمی‌کند.
- **برگشت‌پذیر:** پیش از آنکه چیزی را بازنویسی کند، `adb-restore` یک snapshot بازگشت دقیقا از مسیرهایی که
  بازنویسی خواهد کرد می‌گیرد (همان وفاداری برای هر فایل) در `.adb_rollback/` بیرون از /data/adb، که هرگز
  به‌طور خودکار پاک نمی‌شود، پس می‌توان بازگردانی را واگرداند، و اگر نتوان آن snapshot را گرفت، به‌جای
  بازنویسیِ بازگشت‌ناپذیر متوقف می‌شود.
  اگر پشتیبان رمزگذاری شده باشد، نمای بازگشت نیز با همان عبارت عبور رمزگذاری می‌شود.
- خوداشاره: خروجی خودِ پشتیبان و محل تجهیز ماژول کنار گذاشته می‌شوند، پس یک پشتیبان هرگز خودش را در بر ندارد.
- ‏`adb-index` فهرست فایل‌های ذخیره‌شده یک پشتیبان را بازمی‌گرداند تا بازگردانی بتواند درختش را نشان
  دهد، انتخاب رابط کاربری کاملا از طریق `paths` بیان می‌شود (پوشه کاملا تیک‌خورده یک مسیر است، پوشه
  نیمه‌تیک‌خورده به فرزندان تیک‌خورده‌اش فرو می‌رود، پس فهرست استثنا لازم نیست).
- ‏`adb-restore` به `"confirm": true` نیاز دارد (مهار پراصطکاک)، هر دو جدا اجرا می‌شوند، `progress` را پرس‌وجو کنید.

### `keystore-*` (گاوصندوق KeyStore)

برنامه‌ها رازها (ورودها، توکن‌ها) را پشت کلیدهای Android KeyStore نگه می‌دارند که بیرون از پوشهٔ دادهٔ برنامه هستند. یک پشتیبان کامل رمزگذاری‌شده و یک عکس‌لحظه‌ای کلیدها و حساب‌های برنامه را همراه می‌برند (نوع مورد `login`، خاموش با کلید پیکربندی `app_logins=false`)، و بازیابی آن‌ها را برمی‌گرداند و هر کلید را می‌آزماید. گاوصندوق برای کل دستگاه است: روی یک backend نرم‌افزاری (TEESimulator، OhMyKeymint، TrickyStore) `keystore-backup` از `/data/misc/keystore` + رمزنگاری backend فعال به‌عنوان یک واحد snapshot می‌گیرد و `keystore-restore` آن‌ها را روی **همان** backend بازمی‌گرداند.

- **همیشه رمزگذاری‌شده:** گاوصندوق مادهٔ کلید خام است، پس `keystore-backup` بدون یک عبارت عبور رد می‌کند و با age رمزگذاری می‌کند.
- **مهار backend:** `keystore-restore` با `ERR_KS_BACKEND_MISMATCH` رد می‌کند وقتی backend کنونی (نگاه کنید به `keystore-info`) با آنچه در زمان پشتیبان ثبت شده فرق دارد، زیرا کلیدها زیر یک ریشهٔ KeyMint متفاوت رمزگشایی نمی‌شوند.
- **قفل صفحه:** ‏keystore کلیدِ پشت قفل صفحه را هم نگه می‌دارد. جابه‌جایی کامل تنها وقتی انجام می‌شود که آن کلید در گاوصندوق و روی دستگاه یکی باشد، و این هنگام فراخوانی و دوباره در بوت بررسی می‌شود.
- **برگشت‌پذیر + اعمال‌شده در بوت:** پیش از آنکه چیزی تغییر کند، از keystore کنونی به `.keystore_rollback/` یک snapshot می‌گیرد (هرگز خودکار پاک نمی‌شود)، بررسی می‌کند که پایگاه‌داده db آماده‌شده باز می‌شود (`PRAGMA integrity_check`)، و یک جابه‌جایی را مسلح می‌کند که `post-fs-data.sh` در بوت بعدی پیش از آنکه keystore2 پایگاه‌داده db را باز کند اعمال می‌کند (بازنویسی آن به‌صورت زنده خرابش می‌کند). عملیات با `WARN_KS_REBOOT` پایان می‌یابد. برای اعمال، راه‌اندازی مجدد کنید.
  اگر پشتیبان رمزگذاری شده باشد، نمای بازگشت نیز با همان عبارت عبور رمزگذاری می‌شود.
- **محافظ‌های پیش‌دستانه:** `keystore-safeguard` (در بوت توسط `service.sh` اجرا می‌شود، انصراف با پیکربندی `keystore_safeguard=false`) یک snapshot محلی، فقط-root، keep-last-N با وضعیت خوب شناخته‌شده نگه می‌دارد، با sha حذف تکراری‌شده، تا خطایی که بیرونِ VDBackup رخ داده (یک جابه‌جایی backend) از طریق `keystore-safeguard-restore` بدون آنکه نخست یک پشتیبان دستی گاوصندوق ساخته باشید قابل بازگشت باشد. همان آموزهٔ نسخه‌های ایمنی `.bak` برای `ssaid`/`packages.xml`، که `xml_edit` پیش از هر ویرایش XML سیستم از پیش می‌نویسد.

### `update-check`

‏`update-check` گزارش می‌دهد که آیا نسخهٔ جدیدتری از ماژول منتشر شده است یا نه، تا یک عامل (یا
WebUI) بتواند آن را نمایش دهد. این یک **فعل خواندنی است که بی‌درنگ برمی‌گردد**: **جدا نیست**، پس
هیچ `opid` برای poll کردن وجود ندارد. WebUI آن را از **بررسی به‌روزرسانی‌ها** و نیز خودبه‌خود
هنگام باز شدن، حداکثر ساعتی یک بار، فرا می‌خواند. مانیفست به‌روزرسانی منتشرشدهٔ ماژول (نشانی
`updateJson` از `module.prop`) را با `curl` همراه، یا اگر آن شکست بخورد با `rclone`، از طریق یک
درخواست HTTP سمت روت می‌گیرد، این بیرون از WebView اجرا می‌شود، پس مشمول CSP در WebUI نیست، و
`versionCode` منتشرشده را با نسخهٔ نصب‌شده مقایسه می‌کند. تنها آرگومان یک `timeout` اختیاری به
ثانیه است (پیش‌فرض 20).

در صورت موفقیت برمی‌گرداند:

| فیلد | نوع | معنا |
|------|-----|------|
| `ok` | bool | `true` |
| `current_version` | string | versionName نصب‌شده |
| `current_code` | int | versionCode نصب‌شده |
| `latest_version` | string | versionName منتشرشده |
| `latest_code` | int | versionCode منتشرشده |
| `update_available` | bool | `true` وقتی `latest_code` بزرگ‌تر از `current_code` باشد |
| `zipUrl` | string | نشانی zip منتشرشده |
| `changelog` | string | نشانی changelog منتشرشده |
| `notes` | string | یادداشت‌های انتشار |

اگر نشانی `updateJson` وجود نداشته باشد، درخواست شبکه شکست بخورد، یا بیانیه قابل تجزیه نباشد،
`{"ok":false,"code":"ERR_UPDATE_CHECK"}` برمی‌گرداند.

‏`update-check` فقط در دسترس بودن و یادداشت‌های انتشار را **گزارش** می‌کند. خودِ به‌روزرسانی را
به‌روزرسان خود ماژول (زبانهٔ **به‌روزرسانی‌ها**) یا مدیر روت شما (KernelSU / APatch / Magisk) از
طریق `updateJson` ماژول انجام می‌دهد، هرگز این فعل.

## نرده‌های ایمنی که عامل شما باید رعایت کند

- **‏`ssaid` به‌شدت انتخابی است (پیش‌فرض خاموش).** از ANDROID_ID دستگاه با بازنویسی
  یک فایل سیستمی پشتیبان می‌گیرد / آن را بازمی‌گرداند، بازیابی تنها پس از یک
  راه‌اندازی مجدد اعمال می‌شود، و فایل پیشین همواره نخست برای بازگشت ذخیره
  می‌شود. ‏`"ssaid": true` را تنها بر پایه درخواست مستقیم و عامدانه کاربر بفرستید،
  هرگز به‌صورت پیش‌فرض.
- **کنش‌های دگرگون‌کننده (بازیابی، حذف، ورود) ویرانگرند** و در یک رد پای حسابرسی
  محلی (`logs/audit.jsonl`) ثبت می‌شوند. بازیابی وفادار است (پاک‌سازی سپس
  استخراج)، پس برنامه را به حالت دقیق پشتیبان بازمی‌گرداند. پیش از فراخواندن آن‌ها
  از نیت مطمئن شوید.
- **`system_settings` انتخابی و ویرانگر است، درست مانند `ssaid`.** بازیابی آن تنظیمات سراسر دستگاه
  را بازنویسی می‌کند، پس تنها بنا بر درخواست مستقیم کاربر آن را بفرستید، پشت رضایت صریح مهار شده و در
  رد پای حسابرسی ثبت می‌شود.
- **بازیابی خنثی‌پذیر است.** بازیابی‌های خام ارائه‌دهنده (messages/contacts/wifi/bluetooth/calendar)
  به‌جای ادغام **جایگزین** می‌کنند: داده ارائه‌دهنده پاک می‌شود و بایگانی روی آن استخراج می‌شود، پس
  بازیابی دوباره همان پشتیبان نمی‌تواند ردیف‌ها را دوبرابر کند. `dns` و `system_settings` با
  `settings put` خنثی‌پذیر دوباره اعمال می‌شوند.
- **استخراج بایگانی در برابر پیمایش مسیر مهار شده است.** بازیابی با دسترسی root اجرا می‌شود، پس
  هر بایگانی (restore، import، special-restore، path-restore) پیش از استخراج و پیش از پاک شدن
  داده‌ای که جایگزینش می‌شود بررسی می‌شود: بایگانی‌ای که اعضایش مسیرهای مطلق به کار می‌برند یا
  `..` دارند با `ERR_UNSAFE_ARCHIVE` رد می‌شود. یک بایگانی دست‌کاری‌شده هرگز نمی‌تواند از
  دایرکتوری هدف خود بگریزد.
- **هرگز سست نکنید** حفظ (SELinux/uid/gid/حالت‌ها/xattr) یا قاعده APK را (فایل‌های
  APK همواره فشرده می‌شوند، و هرگز رمزگذاری نمی‌شوند مگر `encrypt_apk` تنظیم شده
  باشد).
- خروجی JSON را سرچشمه حقیقت بدانید، `ok`/`code` را بررسی کنید، `progress` را
  پرس‌وجو کنید، و به‌جای حدس‌زدن کدهای `ERR_*` را نمایان کنید.

برای درون‌مایه‌ها [ARCHITECTURE.md](ARCHITECTURE.md) و
[FILE-STRUCTURE.md](FILE-STRUCTURE.md) را ببینید.

<!-- doc-footer -->

---

> _این مستندات با Claude (Anthropic) تولید شده و توسط VD171 نگهداری می‌شود. اصلاحات و بهبودها خوش‌آمد است، به [CONTRIBUTING.md](CONTRIBUTING.md) مراجعه کنید._
