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

> **Languages:** [English](../AI-AGENTS.md) · [العربية](../ar/AI-AGENTS.md) · [Čeština](../cs/AI-AGENTS.md) · [Deutsch](../de/AI-AGENTS.md) · [Español](../es/AI-AGENTS.md) · [فارسی](../fa/AI-AGENTS.md) · [Français](../fr/AI-AGENTS.md) · [हिन्दी](../hi/AI-AGENTS.md) · [Bahasa Indonesia](../id/AI-AGENTS.md) · [Italiano](../it/AI-AGENTS.md) · [日本語](../ja/AI-AGENTS.md) · [한국어](../ko/AI-AGENTS.md) · [Nederlands](../nl/AI-AGENTS.md) · [Polski](../pl/AI-AGENTS.md) · [Português](../pt/AI-AGENTS.md) · [Русский](../ru/AI-AGENTS.md) · [Svenska](../sv/AI-AGENTS.md) · [ไทย](../th/AI-AGENTS.md) · Türkçe · [Українська](../uk/AI-AGENTS.md) · [Tiếng Việt](../vi/AI-AGENTS.md) · [中文](../zh/AI-AGENTS.md)

---

# VDBackup'ı bir YZ ajanından yönetme

VDBackup, bir YZ asistanının veya ajanının modülün **her** içeriğini ve
eylemini, tıpkı bir kişinin WebUI üzerinden yaptığı gibi başsız (headless) olarak
yönetebilmesi için tasarlanmıştır. WebUI, küçük bir JSON API'nin yalnızca bir
istemcisidir, ajanınız da bir diğeridir. API'yi kullanın, WebUI'yi kazımayın.

## Sözleşme

Her şey, cihazda root olarak çalıştırılan tek bir giriş noktasından geçer:

```
sh /data/adb/modules/vdbackup/scripts/helper.sh <verb> <base64(JSON-args)>
```

- Argümanlar tek bir JSON nesnesidir, **base64 ile kodlanır** ve tek bir argv token'ı olarak geçirilir.
- Komut, stdout üzerine **tek bir JSON nesnesi** yazdırır: `{"ok":true,...}` veya
  `{"ok":false,"code":"ERR_...","message":"..."}`. Bunu ayrıştırın, asla metni kazımayın.
- Uzun işlemler (`backup`, `restore`, `import` ve aşağıdaki tabloda `{ok,opid}` döndürdüğü
  gösterilen diğer tüm fiiller) hemen `{"ok":true,"opid":"..."}` yanıtını verir ve
  **ayrık (detached)** çalışır (çağıran/WebUI kapansa bile hayatta kalırlar). İlerlemelerini
  yoklayın, çağrı döndüğünde henüz bitmemişlerdir.
- `progress` ve `cancel`, bir JSON nesnesi değil, **ham opid dizesinin base64'ünü** alır.
- Tamamlanmış bir geri yükleme, `ok:true` ile birlikte ölümcül olmayan bir `warn` taşıyabilir: `WARN_KEYSTORE_SECRETS` (uygulamanın bir KeyStore anahtarı veya hesabı geri getirilemedi, kullanıcının yeniden oturum açması gerekebilir) veya `WARN_KEYSTORE_BACKEND_CHANGED` (KeyStore/KeyMint arka ucu yedekten bu yana değişti, dolayısıyla o sırlar kesinlikle kayboldu). Bunu öne çıkarın, bir başarısızlık gibi ele almayın. `WARN_ACCESS_NOT_RESTORED`, uygulamanın geri geldiğini ama Android'in bildirim veya erişilebilirlik erişimini geri vermeyi reddettiğini belirtir, bu yüzden kullanıcının bunu yeniden açması gerekir.
- Her işlem bir sonuçla biter. İptal edilen bir işlem `done:true`, `ok:false` ve `ERR_CANCELLED`
  ile, worker'ı ölen bir işlem (örneğin sistem tarafından sonlandırılmışsa) `ERR_WORKER_DIED` ile
  sonuçlanır.

Kabuğunuz için küçük bir yardımcı:

```sh
b64() { printf '%s' "$1" | base64 -w0; }
H=/data/adb/modules/vdbackup/scripts/helper.sh
sh "$H" backup "$(b64 '{"package":"com.example.app","mode":"full"}')"
```

Bunu bir iş istasyonundan yönetmek için, cihaza giden olağan root kanalınız üzerinden
çalıştırın (root olarak adb shell veya SSH-to-root kurulumu). Modül, paketlenmiş ikili
dosyalarla gelir, bu yüzden kurulduktan sonra yerel yedekleme/geri yükleme için
**internet gerektirmez**, yalnızca bulut hedefleri (`rclone`/`restic`/ssh) ağla konuşur.

## Fiiller

| Fiil | Argümanlar (JSON) | Döndürür |
|------|-------------|---------|
| `ping` | `{}` | `{ok,version,abi,crypto_ok}` (`crypto_ok` = parola ifadesiyle şifrelemenin ihtiyaç duyduğu araçlar mevcut) |
| `overview` | `{user?}` | `{ok:true,apps,instances,path_backups,jobs,backups_size,free,total}` sayılar (boyutlar bayt cinsinden): yedeği olan uygulamalar, toplam yedek örneği, bağımsız yol yedekleri, zamanlanmış işler, toplam yedek boyutu ve yedek dosya sisteminin boş/toplam alanı. Ayrık değildir, hemen döner, WebUI başlangıç genel görünümü tarafından kullanılır. |
| `config-get` | `{}` | ham config nesnesi, `ok` sarmalayıcısı olmadan (henüz hiçbiri kaydedilmediyse `{}`) |
| `config-set` | config nesnesi veya yalnızca değiştirilecek anahtarlar | `{ok,saved}` kayıtlı yapılandırmayla birleştirir, bu yüzden yazmadığınız anahtarlar korunur. Listeler ile uygulama başına eşlemeler `app_items`, `app_tags` ve `app_note` bütün olarak değiştirilir, bu yüzden onları eksiksiz gönderin: yazmadığınız bir girdi silinir |
| `keygen` | `{}` | `{ok,created,public}` veya `{ok,exists,public}` cihazın `age` anahtar çiftini oluşturur, bu çift yalnızca şifreli yedeklerin cihazdaki listesini mühürler. Yedeklerin kendisi bir parola ifadesiyle şifrelenir ve anahtar çifti ilk gerektiğinde kendiliğinden oluşturulur |
| `list-apps` | `{user?}` | `{ok,source,apps:[{package,label,system,versionCode}]}`. Framework yardımcısı kullanılamadığında (`source:"shell"`) her girdi yalnızca `{package,base}` olur |
| `installed-packages` | `{}` | `{ok,packages}` herhangi bir Android kullanıcısında yüklü olan paketlerin adları, tek ve hızlı bir çağrıda. Listelerden biri okunamazsa çağrının tamamı başarısız olur |
| `icon` | `{package,user?,vc?}` | `{ok,package,icon}` (base64 PNG, paket+`vc` başına önbelleklenir) |
| `backup` | aşağıya bakın | `{ok,opid}` (ayrık) |
| `restore` | aşağıya bakın | `{ok,opid}` (ayrık) |
| `import` | `{from,ref,password,salt,user}` | `{ok,opid}` (ayrık) |
| `import-scan` | `{from,path}` | `{ok,from,backups:[...]}` |
| `progress` | base64(opid) | canlı `progress-<opid>.json` |
| `cancel` | base64(opid) | `{ok,cancelled}` |
| `list-ops` | `{}` | `{ok,ops:[...]}` (yeniden bağlandıktan sonra yeniden eklenir) |
| `icons` | `{user?,items:[{package,vc}]}` | `{ok,icons:{<package>:<b64>}}` toplu `icon`, simgesi olmayan paketler dışarıda bırakılır |
| `list-backups` | `{package?,user?}` | `{ok,backups:[{ref,package,label,versionName,versionCode,created_at,mode,note,tags,pinned,encrypted,locked,items}]}` (`encrypted` = üst veri mühürlüdür, `locked` = şifreli ve bu cihaz listeleme taslağını bile okuyamaz, örn. başka bir cihazdan gelen bir yedek, yine de parola ifadesiyle geri yüklenir). Bir Ayna girdisi ayrıca `dest` taşır. `keystore_secrets` ve `keystore_backend`, uygulamanın KeyStore sırları tutup tutmadığını ve bunların hangi arka uçta olduğunu bildirir |
| `backup-index` | `{user?}` | `{ok,index:{<package>:<versionCode>}}` Apps sekmesi rozeti ve filtresi için paket başına en yeni versionCode haritasını, tam bir `list-backups` maliyeti olmadan hızlıca verir, bir mirror (dizin adında versionCode yok) `0` ile eşlenir ve arayüz bunu yedeklenmiş olarak değerlendirir, asla eski bir sürüm olarak değil |
| `note-set` | `{ref,note?,tags?}` | `{ok}` bir yedeğin özel adını (`note`) ve serbest `tags` değerini ayarlar veya temizler, yedekle birlikte taşınan bir yardımcı dosyada saklanır, `list-backups` üzerinden aranabilir. `ref`, dahili depoda veya yapılandırılmış bir yerel hedefte bulunmalıdır |
| `pin-set` | `{ref,pinned}` | `{ok,pinned}` bir yedeği sabitler veya sabitlemesini kaldırır, böylece saklama (`prune`) onu asla silmez, yedek dizininde dışa/içe aktarmada onunla birlikte taşınan bir `.pinned` işaretçisidir, `note-set` ile aynı `ref` kuralları |
| `list-users` | `{}` | `{ok,users:[{id,name}]}` cihazın Android kullanıcıları (çoklu kullanıcı). |
| `list-dirs` | `{path, files?}` | `{ok,path,parent,dirs:[...],files?:[...]}` bir yolun alt dizinleri (dosya/klasör seçici), bir dosya seçen girişler için dosyaları da listelemek üzere `files:true` geçirin. |
| `make-dir` | `{path, name}` | `{ok,path}` bir depolama yolunda bir alt klasör oluşturur (seçicinin Yeni klasör eylemi), depolamayla sınırlı, eğik çizgi içeren bir adı reddeder. |
| `path-list` | `{user?}` | `{ok,backups:[{ref,source,created_at,encryption,compression,encrypted,locked}]}` bağımsız klasör/dosya yedekleri. |
| `provenance` | `{}` | paket ikili dosyaların denetim bildirimi (`PROVENANCE.json`). |
| `backup-info` | `{ref,password?}` | `{ok,...}` bir yedeğin tüm ayrıntıları (sürüm, kurulum kaynağı, durum, tarih, mod, boyut, öğeler, izin sayıları, cihaz, `keystore_secrets`, `keystore_backend`). Şifrelenmiş bir yedek için `encrypted:true`, `unlocked:false` ve yalnızca taslak düzeyindeki alanları döndürür. Mühürlü ayrıntıları geri yüklemeden okumak için parola ifadesini `password` olarak geçirin (`unlocked:true` veya parola ifadesi yanlışsa `ERR_CRYPTO_PASS`). `keystore_secrets` = uygulama, hiçbir yedeğin taşıyamayacağı bir Android KeyStore anahtarının arkasında sırlar tutar, `keystore_backend` = yedekleme sırasındaki KeyStore/KeyMint arka ucu imzası |
| `keystore-info` | `{}` | `{ok,backend}` etkin KeyStore/KeyMint arka ucu imzası (örn. `teesim:77+trickystore` veya `stock`). Arka ucu değiştirmek, eskisi altında üretilen her anahtarı geçersiz kılar, bu yüzden KeyStore tabanlı sırları olan uygulamaların (oturumların) oturumu kapatılır, bunu, kullanıcıya o sırların neye bağlı olduğunu göstermek için kullanın. |
| `backup-icon` | `{ref}` | `{ok,icon}` manifestten base64 PNG (uygulama kaldırıldığında da çalışır) |
| `backup-icons` | `{refs:[...]}` | `{ok,icons:{<ref>:<b64 or "">}}` toplu `backup-icon`, `""` = simge yok, bilinmeyen ref'ler dışarıda bırakılır |
| `delete-backup` | `{ref,force?}` | `{ok,deleted}` (ref, backups dizininin altında olmalıdır). Üzerine kurulu diferansiyel yedekler varsa `ERR_BASE_IN_USE` ile reddeder, `force:true` yine de siler. |
| `prune` | `{package,user?,keep}` | `{ok,pruned:[...]}` bir paketin en yeni N yedeğini tutar. Yalnızca dahili depoda çalışır: başka bir yerel hedefte veya uzak birimde tutulan yedekler asla budanmaz. Sabitlenmiş yedekler ve bir Diferansiyelin hâlâ ihtiyaç duyduğu Tam yedek her zaman korunur |
| `integrity-sweep` | `{user?}` | `{ok,opid}` (ayrık) dahili depodaki ve yerel hedeflerdeki kayıtlı her Tam ve Diferansiyel uygulama yedeğini, ayrıca özel yedekleri, klasör, /data/adb ve KeyStore kasası yedeklerini yeniden denetler. Düz metin bir yedeğin arşivleri yeniden karmalanıp yazma sırasında kaydedilen sağlama toplamlarıyla karşılaştırılır, sağlama toplamı kaydedilmeyen APK'ları ise hasara karşı sınanır. Şifreli bir yedekte (parola ifadesi olmadan) boş dosyalar, yedek bu cihazda oluşturulduysa eksik veri arşivleri de denetlenir. Aynalar kapsam dışıdır. Salt okunur, her zaman başarıyla biter, sayım `sweep_result.json` içine düşer, onu `sweep-result` ile okuyun |
| `sweep-result` | `{}` | `{ok,result}` son bütünlük taramasının sayımı (`{checked,ok,failed:[{package,backup,problem}]}`) veya hiç çalışmadıysa `result:null` |
| `log-read` | `{limit?}` | `{ok,entries:[...]}` denetim günlüğü, en yeni önce |
| `log-export` | `{user?}` | `{ok:true,path}` (yedek dizini altında yazılmış bir `.txt` dosyasının mutlak yolu) veya `{ok:false,code:"ERR_LOG_EXPORT"}`. Bir hata raporu için, yapı/cihaz başlığını, son 200 etkinlik kaydını ve en yeni işlem günlükleriyle ilerleme anlık görüntülerini kullanıcıya görünür tek bir metin dosyasına yazar. Uygulama adları, hedefler ve yollar gizlenir. Ayrık değildir, hemen döner. |
| `log-clear` | `{}` | `{ok,cleared}` etkinlik günlüğünü (`audit.jsonl`) siler, temizlemeyi ve ne zaman yapıldığını kaydeden tek bir damga tutar, böylece temizleme işleminin kendisi denetlenebilir |
| `special-categories` | `{user?}` | `{ok,categories:[{id,available}]}` (messages/rcs/contacts/wifi/bluetooth/calendar/wallpaper/dns/system_settings, sonuncusu ayrıca `opt_in` olarak işaretlenir) |
| `special-backup` | `{categories,compression?,encrypt_data?,password?,portable?,system_settings?,dest?,user?}` | `{ok,opid}` sistem genelinde yedek (ayrık). `dest`, SD kart gibi yerel bir hedef olabilir, bulut hedefi `ERR_DEST_INCOMPAT` ile, bağlı olmayan çıkarılabilir bir birim ise `ERR_DEST_AUTH` ile reddedilir. `system_settings` kategorisi ayrıca `system_settings:true` gerektirir, aşağıya bakın |
| `special-restore` | `{ref,confirm:true,categories?,password?,system_settings?,user?}` | `{ok,opid}` (yeniden başlatma gerekir, `confirm` buna kapı tutar). Yedeğin oluşturulduğu kullanıcıya geri yükler, `user` yalnızca yedekte kullanıcı kaydı yoksa kullanılır |
| `special-list` | `{user?,dest?}` | `{ok,backups:[{ref,created_at,categories,encrypted,locked}]}` dahili depo veya `dest` içinde adı verilen yerel hedef |
| `special-import` | `{ref,categories?,password?,user?}` | `{ok,opid}` (ayrık) özel bir yedeğin (dahili depoda veya yerel bir hedefte) `sms`/`calls`/`calendar` yan dosyalarının canlı sağlayıcılara `content insert` yoluyla cihazlar arası BİRLEŞTİRİLMESİ, eklemeli olduğu için satırları çoğaltabilir. Metni satır sonu içeren veya sağlayıcının reddettiği bir satır atlanır ve sayılır. `contacts` yalnızca arama kaydını getirir, kişi girdileri ve `rcs` desteklenmez ve böyle bildirilir, kategori başına sayım `import_result.json` içine düşer, onu `import-result` ile okuyun |
| `import-result` | `{}` | `{ok,result}` son cihazlar arası special-import sayımı (`{imported:[{category,status,count,skipped}]}`, `status` şunlardan biridir: `imported`, `locked`, `unsupported` veya `no_calendar`) veya hiç çalışmadıysa `result:null` |
| `path-backup` | `{path,compression?,encrypt_data?,password?,dest?,user?}` | `{ok,opid}` herhangi bir mutlak yolu `tar.zst`+`manifest.json` olarak `.paths/` altında yedekler (ayrık). `encrypt_data` true olduğunda veya bir `password` gönderildiğinde şifrelenir |
| `path-restore` | `{ref,confirm:true,password?}` | `{ok,opid}` bir yol yedeğini orijinal konumuna geri yükler (`confirm` buna kapı tutar, ayrık) |
| `adb-list` | `{path?}` | `{ok,path,entries:[{name,type,size,has_children}]}` /data/adb ağacının bir tembel seviyesi (varsayılan `/data/adb`), seçici için. |
| `adb-du` | `{path}` | `{ok,path,size}` bir /data/adb alt ağacının özyinelemeli bayt boyutu, istek üzerine. |
| `adb-backup` | `{paths?,exclude?,compression?,encrypt_data?,password?,dest?}` | `{ok,opid}` /data/adb'yi yedekler, tamamını (`paths`'i atla) veya seçilen alt yolları, dosya başına SELinux/sahip sadakatiyle, `.adb/` altında (ayrık) |
| `adb-restore` | `{ref,paths?,confirm:true,password?}` | `{ok,opid}` bir /data/adb yedeğini canlı ağacın ÜZERİNE geri yükler, tamamı veya seçilen alt yollar, her dosyanın bağlamını koruyarak (asla toptan chcon), `confirm` buna kapı tutar (ayrık) |
| `adb-backups` | `{}` | `{ok,backups:[{ref,created_at,mode,paths,encryption,encrypted,locked}]}` /data/adb dosya sistemi yedekleri. |
| `adb-index` | `{ref,password?}` | `{ok,lines:[...]}` bir yedeğin depolanmış ayrıntılı dosya listesi, geri yükleme ağacı seçicisi için. Şifreli bir yedek bu listeyi de mühürler, bu yüzden `password` gerekir. |
| `keystore-backup` | `{password}` | `{ok,opid}` cihazın KeyStore'unun (`/data/misc/keystore`) + etkin KeyMint arka ucunun kriptosunun tek bir birim olarak anlık görüntüsü, HER ZAMAN parola ifadesiyle şifreli (ham anahtar materyali), `.keystore/` altında (ayrık). KeyStore'a bağlı uygulama oturumlarının bir silme işlemini atlatabilmesi için cihaz kurtarma materyali. |
| `keystore-restore` | `{ref,confirm:true,password}` | `{ok,opid}` bir kasayı geri yükle. Arka uç değiştiyse `ERR_KS_BACKEND_MISMATCH` ile reddeder (anahtarlar şifre çözülemezdi), geri alma için mevcut keystore'un anlık görüntüsünü alır ve takası BİR SONRAKİ yeniden başlatmada uygular (post-fs-data, keystore2 veritabanını açmadan önce). `WARN_KS_REBOOT` ile biter. Başka bir ekran kilidi veya kurulum söz konusuysa yalnızca yüklü uygulamaların anahtarları canlı olarak geri konur ve `WARN_KS_APPS` ile, kasa uygulamaları ayırt edemiyorsa `ERR_KS_OTHER_LOCK` ile biter. `confirm` onu kapılar (ayrık). |
| `keystore-backups` | `{}` | `{ok,backend,backups:[{ref,created_at,keystore_backend,sha256}]}` yerel kasa yedekleri + şu anda çalışan arka uç. |
| `keystore-safeguard` | `{}` | `{ok,saved\|skipped}` keystore'un (+ arka uç kriptosu) proaktif, yerel, yalnızca-root, son-N-tut bilinen-iyi bir anlık görüntüsünü yap, sha ile tekilleştirilmiş. Önyüklemede `service.sh` tarafından çalıştırılır, config `keystore_safeguard=false` ile devre dışı bırakılır, derinlik `keystore_safeguard_keep` ile (varsayılan 3). |
| `keystore-safeguards` | `{}` | `{ok,backend,safeguards:[{ref,ts,backend,size}]}` proaktif koruma kopyaları (en yeniler önce). |
| `keystore-safeguard-restore` | `{ref,confirm:true}` | `{ok,opid}` bir koruma kopyasını geri yükle (`keystore-restore` ile aynı arka uç kapısı + geri alma + yeniden başlatmada uygulama). `WARN_KS_REBOOT` ile biter (ayrık). |
| `keystore-app-check` | `{package,user?}` | `{ok,keystore}` salt okunur ön kontrol: kurulu bir uygulamanın KeyStore tabanlı sırlar tutup tutmadığı (uid'si için bir `shared_prefs` işareti veya bir `keystore2` anahtarı), böylece yedekleme iletişim kutusu yedeklemeden sonra yalnızca ayrıntılarda değil, yedeklemeden önce uyarabilir. |
| `sysmount-status` | `{}` | `{ok,nomount,nm,ksu,live_capable,metamodule}` (`metamodule` = etkin bağlama metamodülü, bulunamadıysa boş) |
| `sysmount-add` / `sysmount-del` / `sysmount-list` | `{package,priv?,force?}` | kurulu bir uygulamayı sistem uygulaması olarak bağlar (systemless alt modül, NoMount ile canlı, yoksa sonraki açılışta), `priv:true` onu `/system/priv-app`'ten sunar ve privapp-permissions izin listesini otomatik olarak yazar. `sysmount-add`, `{ok,package,location,live,reboot_needed,install_source,install_source_opid,privapp_perms,hide_hint}` döndürür ve uygulamanın kayıtlı kurulum kaynağını da temizler. Başka bir bağlama değişikliği çalışırken `ERR_SYSMOUNT_BUSY`, paket paylaşılan kapsayıcıda zaten bağlıyken `ERR_ALREADY_MOUNTED` (`by` ve `sub` ile) döndürür, onu değiştirmek için `force:true` geçirin. `sysmount-del` bir bağlamayı kaldırır ve o sonuncuysa boş bağlama kapsayıcısını kendiliğinden yok eder (`container_removed:true`) (`sysmount-list`: `{ok,mounts:[{package,sub}]}`) |
| `sysmount-verify` | `{package?}` | `{ok,verifies:[{package,sub,ctx_ok,mounted_system,reboot_pending,healthy}]}` her bağlamanın sağlığı (tümü veya biri): `ctx_ok` PMS'nin ihtiyaç duyduğu SELinux `system_file` etiketidir, `mounted_system` PMS'nin onu zaten `/system`'den sunup sunmadığıdır, `reboot_pending` bir yeniden başlatmayı beklemedir. Kurulum kaynağı (ele veren işaret) `install-source-status` tarafından kontrol edilir |
| `sysmount-gc` | `{}` | `{ok,container_removed}` kendini onarma: hiç bağlama kalmadıysa bağlama konteynerini kaldırır (ör. kullanıcı bağlanmış uygulamaları elle sildi). Açılışta çalışır ve UI'den çağrılabilir |
| `hma-status` | `{packages:[...]}` | `{ok,hma_installed,config,results:[{package,hidden}]}` salt okunur: verilen paketler HMA-OSS'te gizlenecek şekilde yapılandırılmış mı? Bir paket, canlı yapılandırmanın bir kara liste şablonunun `appList`'inde veya herhangi bir hedef-başına `extraAppList`'inde ise `hidden`'dır. HMA-OSS'i asla değiştirmez (gizleme kullanıcının işi olarak kalır), eylem için değil, doğrulamak ve dürtmek için kullanılır |
| `sysmount-migrate` | `{}` | `{ok,migrated}` tek seferlik, idempotent: bağlamaları eski araç-başına modülden paylaşılan filo modülü `vdsysmount`'a taşır (her iki VD modülü de buraya bağlar). NoMount geçişleri canlıdır, bir overlay meta-modülü sonraki yeniden başlatmada devreye girer (eski modül kaldırılmak üzere işaretlenir). Açılışta çalışır |
| `sysmount-apk` | `{apk,splits?,priv?,package?,force?}` | yandan yüklenen bir APK dosyasını önce kurmadan doğrudan sistem uygulaması olarak bağlar (`splits`, temelin yanında bağlanan split-APK yollarının bir dizisidir, `force:true` mevcut bir bağlamayı değiştirir, aksi halde `by` ve `sub` ile `ERR_ALREADY_MOUNTED` döndürür) (pm-install yok, /data girişi yok), yeni bir bağlama hiçbir kurulum kaynağı kaydetmez, bu yüzden yerleşik görünür, `priv:true` onu `/system/priv-app`'ten sunar ama privapp-permissions izin listesini otomatik oluşturMAZ (paket önce kurulmaz), bağlama klasörü verildiğinde `package` ile, yoksa APK temel adıyla adlandırılır. `{ok,folder,location,live,reboot_needed,privapp_autogen,hide_hint}` döndürür, `hide_hint`, UI'den yeni sistem uygulamasını HMA-OSS ile ve bağlama yolunu SUSFS ile gizlemeyi önermesini ister |
| `install-source-status` | `{package}` | `{ok,installer,initiating,originating,package_source,system,system_mounted,is_tell}` bir uygulamanın canlı kurulum kaynağı ve bir ele veren işaret olup olmadığı (hâlâ bir mağaza yükleyicisi taşıyan bir sistem uygulaması), salt okunur, her kullanıcı için aynı |
| `install-source` | `{package,mode:"clear"\|"store",installer?}` | `{ok,opid}` kurulu bir uygulamanın kayıtlı kurulum kaynağını ayarlar veya temizler (detached). `clear` onu bir sistem uygulaması gibi gösterir, `store` yükleyiciyi ve başlatan paketi Play Store'a ayarlar. Sistem paket veritabanı önce yedeklenir, yeniden başlatmadan sonra geçerli olur |
| `verifier-health` | `{}` | `{ok,package_verifier_enable,user_consent,adb_installs,is_tell}` kurulum zamanı doğrulayıcı ayarlarının salt okunur raporu, eski `package_verifier_enable` düğmesi mevcut olduğunda ve `1` olmadığında `is_tell` true olur (daha eski bir yapının bırakabileceği bir doğruluk ipucu), stok-yok durumuna temizlenebilir |
| `verifier-clean` | `{}` | `{ok,cleaned}` yalnızca kullanıcı tarafından tetiklenir (asla otomatik değil): kalıntı eski `package_verifier_enable` ayarını siler, böylece stok-yok durumuna döner, modern düğmelere dokunulmaz |
| `companion-status` / `companion-install` | `{}` | Google Drive eşlikçi durumu `{ok,installed,bundled,versionCode}` / istek üzerine kurulum `{ok,installed,hma}` |
| `telegram-check` | `{}` | `{ok,is_auth}` Telegram oturum durumu, oturum açıldıktan sonra hesap ve kanal da eklenir. `is_auth:true` oturum açık demektir, tek başına `ok:true` bu anlama gelmez |
| `telegram-send-code` / `telegram-sign-in` | `{phone}` / `{phone,code,password?}` | Telegram girişi, hesapta 2FA varsa ve `password` yoksa `sign-in` `2FA_REQUIRED` döndürür |
| `telegram-logout` | `{}` | `{ok,loggedout}`, Telegram oturumunu kapatır |
| `telegram-list` | `{}` | `{ok,backups:[{message_id,name,size,date}]}`, Telegram kanalında saklanan yedekler (adlar `<pkg>__<ts>_<vc>.vdb.tar` biçimindedir) |
| `telegram-pull` | `{message_id,name,user?}` | `{ok,opid}` bir Telegram yedeğini yerel depolamaya indirir (ayrık), sonra normal `restore` akışıyla geri yüklenir |
| `telegram-delete` | `{message_id}` | `{ok,deleted:[...]}` Telegram kanalından `message_id` ile bir yedeği siler (toplu: virgülle ayrılmış) |
| `rclone-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,rref,package,tsvc,kind?,name?}]}`, bir rclone hedefinde yalnızca uzakta saklanan Tam yedekler (`dest` hedef id'sidir, `rref` ise `<pkg>/<ts_vc>`). Oradaki bir Ayna `mode:"mirror"`, kendi `user` değeri ve `rref` olarak paket adıyla gelir. Henüz yedeği olmayan bir hedef boş liste döndürür, başarısız olan bir hedef ise `ERR_DEST_UNREACH`, `ERR_DEST_TIMEOUT`, `ERR_DEST_AUTH` (oturum açma reddedildi), `ERR_DEST_DENIED` veya `ERR_DEST_PATH` döndürür. `timeout` saniye cinsindendir (varsayılan 30) |
| `rclone-pull` | `{dest,rref,user?}` | `{ok,opid}` yalnızca-uzakta saklanan bir rclone yedeğini yerel depolamaya indirir (ayrık), sonra normal `restore` akışıyla geri yüklenir |
| `rclone-delete` | `{dest,rref}` | `{ok,deleted}` bir rclone uzak biriminden bir yedeği siler, `rref` tam olarak `<pkg>/<ts_vc>` olmalıdır. Bir Aynayı silmek için `{dest,rref:"<pkg>",mode:"mirror",user?}` gönderin |
| `snapshot-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,snapshot,sid,package,tsvc,host,user,size}]}` bu aracın bir restic hedefinde oluşturduğu restic anlık görüntüleri (`dest` hedef kimliğidir, `snapshot` restic kısa kimliğidir, `package` anlık görüntünün paket başına etiketinden gelir). WebUI bunları rclone ve Drive listeleriyle birleştirir |
| `gdrive-list` | `{dest}` | `{ok,dest,backups:[{dest,rref,package,tsvc,folder}]}` bir Google Drive hedefinde (eşlikçi uygulama aracılığıyla) saklanan Full yedekler, `rref` `<pkg>/<ts_vc>` değeridir ve `folder`, `gdrive-pull`/`gdrive-delete` komutlarının aldığı Drive klasör kimliğidir, ya da `{ok:false,code:"ERR_DRIVE"}` |
| `gdrive-pull` | `{dest,rref,folder,user?}` | `{ok,opid}` (ayrık) yalnızca Drive'da bulunan bir yedeği yerel depolamaya indirir (`rref` `<pkg>/<ts_vc>` değeridir, `folder` `gdrive-list` tarafından verilen Drive klasör kimliğidir), ardından normal `restore` akışıyla geri yükler |
| `gdrive-delete` | `{dest,folder}` | `{ok,deleted}` bir Google Drive hedefinden bir yedeği Drive `folder` kimliğine göre siler |
| `dests-list` / `dest-add` / `dest-test` / `dest-del` | `{}` / `{id,type,...}` / `{id,timeout?}` / `{id,force?}` | hedef yönetimi. `type` şunlardan biridir: `local` (`path`), `rclone` (`remote`, `path?`), `restic` (`repo`, `password`), `gdrive` (`path?`) veya `telegram` (`path?` = kanal adı veya id'si). `dests-list`, `{ok,dests:[...]}` döndürür, `dest-add`, `{ok,saved,removable}` döndürür (`removable:true` = şifrelenmemiş SD kart veya USB sürücüsü), `dest-test`, `{ok,reachable}` döndürür, `dest-del` ise hâlâ uygulama yedeği barındıran yerel bir hedefi, `force:true` verilmedikçe `ERR_DEST_HAS_BACKUPS` ile reddeder |
| `remote-add` / `remote-list` / `remote-del` | `{name,backend,params:{...}}` | rclone uzak yönetimi (bir `type:"rclone"` hedefinin işaret ettiği `rclone.conf` girdisini oluşturur), `backend` herhangi bir rclone backend'i olabilir, whitelist yok (`{ok,name,backend}` / `{ok,remotes:[{name,type}]}` / `{ok,deleted}`) |
| `remote-authorize` | `{backend,client_id?,client_secret?}` | `{ok:true,url}` (motor, telefon tarayıcısını o onay URL'sine bir Android VIEW intent ile zaten açtı) veya `{ok:false,code:"ERR_AUTHORIZE"}`. Cihaz üzerinde OAuth için yerel bir geri çağırma sunucusunda (`127.0.0.1:53682`) `rclone authorize <backend>` çalıştırır. |
| `remote-authorize-poll` | `{}` | beklerken `{ok:true,done:false,url}`, kullanıcı onay verdiğinde `{ok:true,done:true,token}` (`remote-add`'e geçirilecek `token`), veya `{ok:false,code:"ERR_AUTHORIZE"}`. |
| `remote-authorize-cancel` | `{}` | `{ok:true,cancelled:true}`, bekleyen bir yetkilendirmeyi durdurur. |
| `cloud-status` | `{}` | `{ok,rclone,restic,fetchable,size}` (`rclone`/`restic` ikili dosyaları mevcut mu, bu `lite` sürümü onları getirebilir mi, bayt cinsinden indirme boyutu) |
| `cloud-fetch` | `{}` | `{ok,opid}` (ayrık) bir `lite` sürümünde `rclone`/`restic` eklentisini indirir+doğrular+kurar |
| `schedule-set` / `schedule-list` / `schedule-delete` | aşağıya bakın | zamanlanmış işler (bir yedekleme veya bir geri yükleme, tek bir uygulamayı, bir kümeyi veya tüm uygulamaları hedefler) (`{ok,job}` / `{ok,jobs:[...]}` / `{ok,deleted}`) |
| `scheduler-tick` | `{}` | `{ok,now,checked,ran,auto}` vadesi gelen işleri çalıştırır + saklama uygular + otomatik yedekleme gözlemcisi (açılış sinyali bunu çağırır). İlk kilit açılışından önce `{ok,skipped:"ce_locked"}` döndürür |
| `update-check` | `{timeout?}` | `{ok,current_version,current_code,latest_version,latest_code,update_available,zipUrl,changelog,notes}` (ayrık değil, hemen döner, başarısızlıkta `ERR_UPDATE_CHECK`, aşağıya bakın) |
| `backup-batch` | `{packages:[...], ...backup args}` | `{ok,opid}` (detached) birçok uygulamayı tek bir ayrık işlemde yedekler, ilerleme `n`/`of` taşır. Uygulama başına bir hata partiyi durdurmaz. |
| `restore-batch` | `{refs:[...],batch_password?,ssaid_pkgs?, ...restore args}` | `{ok,opid}` (ayrık) birçok yedeği tek bir ayrık işlemde geri yükler, ilerleme `n`/`of` taşır. Uygulama başına bir hata partiyi durdurmaz. `batch_password`, kayıtlı parola ifadesi işe yaramayan uygulamalarda denenir, `ssaid_pkgs` ise SSAID'si geri yüklenecek tek uygulamaları listeler. |
| `list-volumes` | `{}` | `{ok,volumes:[{path,removable,id?}]}` klasör seçici için depolama birimleri: dahili artı çıkarılabilir SD kart / USB. |
| `config-export` | `{password,dest?}` | `{ok,opid}` (ayrık) yapılandırmayı, işleri, hedefleri, kimlik bilgilerini ve anahtarları parola ifadesiyle şifreli tek bir dosyaya, yedek dizinindeki `.export/` altına veya `dest` içinde adı verilen yerel hedefe aktarır (bulut hedefi reddedilir). Telegram oturumu dahil değildir. |
| `config-import` | `{ref,password}` | `{ok,opid}` (ayrık) dışa aktarılmış bir yapılandırma dosyasını bu cihaza geri birleştirir. Aynı ada sahip girdiler içe aktarılanlarla değiştirilir, geri kalan her şey korunur. Bu cihazın kendi şifreleme anahtarı kalır, içe aktarılan anahtar da ona eklenir. |
| `config-exports` | `{dest?}` | `{ok,exports:[{ref,name,size}]}` içe aktarmak için mevcut şifreli yapılandırma dosyalarını listeler. |
| `wipe-credentials` | `{}` | `{ok,wiped}` kayıtlı tüm oturum bilgilerini kaldırır: hedef parolaları, varsayılan parola ifadeleri, rclone uzak birimleri, Telegram oturumu ve cihaz şifreleme anahtarı. Hedefler, işler ve yedekler kalır. |
| `reset-data` | `{config?,backups?}` | `{ok,reset}` her şeye baştan başlatır ve geri alınamaz (WebUI açık bir onay ister). Yalnızca modülün kendi durumunu, kimlik bilgilerini ve yerel yedek klasörlerini siler. Bir bulut uzak biriminde saklananlara asla dokunmaz. `backups:true` yerel yedek klasörlerini siler. `config:true` bu modülün yapılandırmasını, hedeflerini, işlerini, anahtarlarını ve kimlik bilgilerini, bu cihazda saklanan rclone oturum bilgileri ve Telegram oturumu dahil siler. `reset` neyin temizlendiğini adlandırır |
| `pass-set-global` | `{password}` | `{ok,set}` genel varsayılan yedekleme parola ifadesini saklar (veya boş bir `password` ile temizler), yalnızca root ve yalnızca yazılır, değer asla döndürülmez, `set` artık birinin saklanıp saklanmadığını söyler |
| `pass-set-app` | `{package,password}` | `{ok,set}` uygulama başına varsayılan bir parola ifadesini saklar veya temizler (boş `password` temizler), açık bir parola ifadesi verilmediğinde o paket için kullanılır |
| `pass-status` | `{package?}` | `{ok,global,app}` genel bir varsayılan parola ifadesinin saklanıp saklanmadığı ve `package` verildiğinde o uygulamanın kendine ait bir parola ifadesi olup olmadığı, yalnızca boole değerleri, asla parola ifadesinin kendisi değil |
| `log-prune` | `{}` | `{ok,pruned}` çoktan bitmiş işlem günlüklerini budar, denetim izini sınırlar ve eski simgeleri temizler (önyükleme hizmeti bunu çağırır). |
| `sanitize` | `{}` | `{ok,sanitized}` yedek klasörlerinin görünürlüğünü (0755) her Android kullanıcısında yeniden uygular, böylece bir dosya yöneticisi, ham bir root kopyasının veya v1.03.2 öncesi bir yedeğin yalnızca sahibine erişilebilir bıraktığı klasörleri açabilir, ayrıca klasörleri galerilerin dışında tutar. |
| `boot-sweep` | `{}` | `{ok,reaped}` kesintiye uğramış veya zorla sonlandırılmış bir yedekten kalanları toplar (önyükleme hizmeti bunu çağırır), başarısız olan veya iptal edilen bir yedek zaten kendi worker'ı tarafından temizlenir. |
| `sysrestore-sweep` / `keystore-vault-apply` | yok | önyükleme hook'ları, bir ajan tarafından çağrılmaları amaçlanmamıştır: ilki bekleyen bir sistem-olarak-geri-yüklemenin verisini uygular, ikincisi `keystore-restore` ile hazırlanan bir KeyStore kasasını yerine koyar |

> Sistem uygulaması bağlamaları paylaşılan filo modülü `/data/adb/modules/vdsysmount`'ta yaşar (ilk bağlayan hangi VD modülüyse onun tarafından bayt-bayt aynı şekilde tohumlanan nötr bir yük modülü). Her bağlamanın kökeni `vdsysmount/.vdmeta/<sub>/<pkg>` altında tutulur (üst üste bindirilen `system/` ağacının dışında) ve hiç bağlama kalmadığında modül, iki araçtan herhangi birinden kendini imha eder.

### `progress` alanları

`progress` sorgulamak, işlemin canlı `progress-<opid>.json` dosyasını döndürür. **Temel alanlar**
şunlardır (`item`, işlem bitince kaldırılır):

| Alan | Tür | Anlamı |
|------|-----|--------|
| `opid` | string | işlem kimliği |
| `percent` | int | 0-100 tamamlanma |
| `phase` | string | mevcut aşama etiketi |
| `item` | string | işlenmekte olan mevcut öğe türü |
| `done` | bool | sonlandırıcı yazımda true (finish / dry-run / restore-test) |

Sonlandırıcı bir yazım `ok` (bool), `code` (başarıda `ERR_NONE`) ve bazen `warn` ekler.

Çalışan bir işlem şu **isteğe bağlı** canlı alanları da taşıyabilir. Bilinmediğinde yok ya da
boştur ve **sonlandırıcı yazımlarda atlanır** (biten bir toplu işlem `n` ve `of` alanlarını korur):

| Alan | Tür | Anlamı |
|------|-----|--------|
| `rate` | string | aktarım hızı, örn. `"4.2 MiB/s"` (boş = bilinmiyor) |
| `eta` | string | tahmini kalan süre, örn. `"1m12s"` (boş = bilinmiyor) |
| `n` | int | mevcut öğe dizini (0 = bilinmiyor) |
| `of` | int | toplam öğe sayısı (0 = bilinmiyor) |
| `cur` | string | mevcut öğe adı (boş = yok) |

rclone aktarımları `rate`/`eta` alanlarını doldurur (percent rclone'dan gelir), yerel Tam
yedekler `n`/`of`/`cur` alanlarını doldurur, bir toplu işlem ise `eta` alanını kendi tahminiyle
doldurur. Aşama etiketleri sağlama toplamı mühürleme aşaması
**`verified`** ile, bulut aktarımları için, **`transfer`** ve **`mirror <item>`** aşamalarını
içerir.

### `backup` argümanları

```json
{
  "package": "com.example.app",
  "user": 0,
  "mode": "full",                 // full | snapshot | mirror | differential
  "compression": "zstd:10",       // none | lz4 | zstd[:N] | gzip
  "items": ["apk","data","data_de","obb","external","media"],
  "encrypt_data": false,
  "encrypt_apk": false,
  "password": "...",              // encrypt_data veya encrypt_apk true olduğunda gerekir,
                                  // kayıtlı bir varsayılan parola ifadesi yoksa
  "dest": "local",                // local | <hedef id'si>
  "verify": true,                 // her arşivi manifeste karşı yeniden karmalar (Full için varsayılan açık)
  "dry_run": false,               // true = boyut planı bildirir, hiçbir şey yazmaz
  "ssaid": false,                 // KATILIMLI, aşağıya bakın
  "netpolicy": false,             // KATILIMLI, uygulamanın kendi ağ ilkesi
  "manual": false                 // true = tek, etkileşimli yedek, tam olarak bu öğeleri kullanır,
                                  // yazılmazsa/false ise config.app_items (uygulama başına öğe eşlemesi)
                                  // toplu, otomatik ve zamanlanmış çalıştırmalarda bu kümenin yerine geçer
}
```

Parola ifadesi verilmeden ve kayıtlı bir varsayılan parola ifadesi yokken şifreleme istemek
`ERR_CRYPTO_PASS` ile başarısız olur. Hiçbir şey açık metin olarak yazılmaz: şifrelenemeyen bir mod,
işi `ERR_MIRROR_ENC` veya `ERR_DIFF_ENC` ile reddeder.

`restore`/`import`, `{ref}` alır (bir yedek dizini / tarama ref'i). `restore` ayrıca şunları
kabul eder: `"items"` (geri yüklenecek, yedeğin öğe türlerinin bir alt kümesi, hepsi için
atlayın, boş bir liste `ERR_RESTORE` ile reddedilir), `"test": true` (geçici bir dizine çıkarır ve
canlı uygulamaya dokunmadan doğrular), şifrelenmiş bir yedek için `"password"`, `"ssaid"` ve
`"netpolicy"` (ikisi de katılımlı)
ve kurulum kaynağı seçenekleri `"spoof_installer"` (yapılandırmadan varsayılan, kurulum
sırasında yükleyiciyi Play Store olarak ayarlar) ve `"deep_spoof": true` (gelişmiş katılımlı,
ayrıca paket veritabanını düzenleyerek başlatan paketi ve paket kaynağını sahteler, yeniden
başlatmadan sonra uygulanır), `"as_system": true` (yedeklenen APK'yı/APK'ları kurmak yerine bir
sistem uygulaması olarak bağlar, böylece uygulama bir sonraki yeniden başlatmada sistem uygulaması olur, o
sırada bir boot hook'u yedeklenen veriyi yalnızca-veri (data-only) geri yüklemesi olarak uygular.
Şifreli veri ertelenmez ve yeniden başlatmadan sonra elle geri yüklenir) ve `"data_only": true`
(yalnızca veriyi zaten mevcut bir uygulamaya geri yükler, o boot hook'u tarafından kullanılır).
`sysrestore-sweep` o boot hook'unun kendisidir (açılışta service.sh'ten çalışıp uygulama bir uid'e
sahip olur olmaz bekleyen her sistem-olarak-geri-yüklemeyi uygular). `import`,
`"from": "neo" | "databackup"` alır ve şifrelenmiş bir Neo yedeği için `"password"`.

Bir anlık görüntü veya ayna, `ref` olmadan, hedef ve paketle geri yüklenir:
`{"mode":"snapshot","dest":"<id>","package":"com.example.app","snapshot":"<id>"}` (o paketin en
yenisi için `snapshot` alanını atlayın) veya
`{"mode":"mirror","dest":"<id>","package":"com.example.app"}` gönderin, kullanıcı cihaz sahibi
değilse `"user"` da ekleyin. Bir ayna `"items"` alanını da dikkate alır. Paylaşılan bir hedefte her
Android kullanıcısının uygulama için ayrı bir Mirror'ı olur. `"test": true`, `ref` değeri olan bir
yedek içindir, bir anlık görüntü veya ayna bunu `ERR_INVALID_ARGS` ile reddeder. Bir geri yükleme,
ilk değişikliğinden önce her şeyi denetler: yer yoksa `ERR_RESTORE_SPACE` ile, istenen `items`
öğelerinin hiçbiri yedekte yoksa `ERR_NO_ITEMS` ile başarısız olur ve her iki durumda da uygulamaya
dokunulmaz.

### `schedule-set` argümanları

Bir zamanlama işi **bir** hedef ve bir **eylem** seçer:

```json
{
  "id": "nightly-games",
  "action": "backup",             // "backup" (varsayılan) | "restore"
  "package": "com.example.app",   // tek bir uygulama   (VEYA)
  "packages": ["com.a","com.b"],  // bir uygulama kümesi   (VEYA)
  "all": true,                    // kullanıcının yüklediği tüm uygulamalar, hariç tutulan uygulamalar listesi çıkarılarak
  "user": 0,                      // yedeklenecek bir Android kullanıcısı (varsayılan 0, sahip)
  "users": "all",                 // VEYA birden çok kullanıcı: "all" (çalışma zamanındaki her kullanıcı) | [0, 10]
  "cron": "daily",                // hourly | daily | weekly
  "at": "02:30",                  // HH:MM
  "mode": "full",
  "dest": "local",
  "keep": 5,
  "items": ["apk","data"],
  "require_wifi": false,          // kapı: yalnızca Wi-Fi'de çalıştır
  "require_charging": false,      // kapı: yalnızca şarj olurken çalıştır
  "min_battery": 0,               // kapı: yalnızca pil >= bu % iken çalıştır (0-100)
  "days": [1,2,3,4,5]             // kapı: yalnızca bu hafta günlerinde çalıştır (0=Pazar)
}
```

Hedef için `package`, `packages` veya `all` değerlerinden tam olarak **birini** verin. Bir
`backup` işi her zamanki `mode`/`dest`/`keep`/`items` değerlerini korur (her şey için `items`
alanını atlayın). Yapılandırma eşlemesi `app_items` içinde kendi kümesi olan bir uygulama onun yerine o
kümeyi kullanır. `keep` yalnızca dahili depoyu budar, yani yalnızca başka bir yerel hedefte veya uzak
birimde bulunan kopyalar budanmaz. Bir `restore` işi
(`action: "restore"`) her hedef uygulamanın **en son** yedeğini (veya açık bir `ref`) geri
yükler ve **her çalıştırmada uygulamanın mevcut verilerinin üzerine yazar**: bu, kasıtlı ve
isteğe bağlıdır, bu yüzden yalnızca doğrudan bir kullanıcı isteği üzerine ayarlayın.

"En son" yedek, dahili depoda ve ayarlanmış yerel hedeflerde, yalnızca işin ait olduğu kullanıcıdan
alınmış yedekler arasında aranır. Şifreleme açıkken bir `mirror` işi, `encrypt_data: false` ve
`encrypt_apk: false` içermedikçe `ERR_MIRROR_ENC` ile reddedilir, çünkü Mirror şifrelenmemiş
dosyalardan oluşur. `schedule-list`, reddedilecek kayıtlı bir işi `blocked` ile işaretler.

Kullanıcıları ya `user` (tek bir Android kullanıcı kimliği, varsayılan 0, sahip) ya da `users` ile hedefleyin: bir kimlik dizisi veya çalışma zamanında mevcut her kullanıcıyı kapsamak için `"all"` dizesi, böylece sonradan eklenen bir iş profili de yedeklenir. İş, kullanıcı başına bir yedek çalıştırır. Hiçbir alanı vermezseniz sahibi (kullanıcı 0) kullanır.

### Zamanlayıcı kapılama

Zamanlanmış bir iş **isteğe bağlı kapı koşulları** taşıyabilir. Vadesi gelen bir işin kapısı
karşılanmadığında iş **atlanır ve zamanlaması ilerletilmeden sonraki tıkta yeniden denenir**
(`last_run` damgalanmaz, böylece koşul sağlanır sağlanmaz çalışır):

| Alan | Tür | Kapı |
|------|-----|------|
| `require_wifi` | bool | yalnızca Wi-Fi'ye bağlıyken çalıştır |
| `require_charging` | bool | yalnızca şarj olurken çalıştır |
| `min_battery` | int (0-100) | yalnızca pil bu düzeyde veya üzerindeyken çalıştır |
| `days` | array of int (0-6, 0=Pazar) | yalnızca bu hafta günlerinde çalıştır |

Bunların üzerine her zaman minimal bir **termal güvenlik** kontrolü uygulanır: cihaz kritik
derecede sıcakken zamanlanmış bir işlem atlanır. Her kapı atlaması denetim izine
`op:"scheduler-gated"` olarak, `reason` değeri `wifi` / `charging` / `battery` / `days` /
`thermal` ile yazılır.

### Toplu işlem güvenilirliği

Bir toplu işlem (`packages` ile `backup-batch`, `refs` ile `restore-batch`) her uygulamayı kendi alt kabuğunda çalıştırır, böylece bir uygulama diğerlerini bozamaz:

- **`batch_app_timeout`** (yapılandırma, saniye, varsayılan `1800`, `0` devre dışı bırakır): bir uygulama daha uzun sürerse işlem ağacı sonlandırılır, `ERR_TIMEOUT` olarak kaydedilir ve toplu işlem devam eder, böylece takılan bir uygulama tüm çalışmayı asla dondurmaz.
- **Kısmi sonuç**: bitiş yazması `ok`, `of` içinden `n`, bir `fails` dökümü `{code:count}` (örn. `{"ERR_NO_SPACE":24}`), `failed` (`[{pkg,code}]`, hangi uygulamaların neden başarısız olduğu), `skipped` (root yöneticisi gibi kaç tanesinin bilerek dışarıda bırakıldığı) ve `free` (yedeklerin dosya sistemindeki boş bayt) içerir. Kısmi bir toplu işlem `ERR_BATCH_PARTIAL` değeridir, asla kör bir hata değil.
- **Tek yeniden deneme**: geçici bir nedenle (eksik bir yazma, kopan bir aktarım) başarısız olan bir uygulama, başarısız sayılmadan önce bir kez daha denenir.
- **Termal hız ayarı** (yapılandırma `thermal_throttle`, varsayılan açık): uygulamalar arasında cihaz sıcakken worker soğumak için duraklar ve bir `cooling` ilerleme aşaması yayar, böylece uzun bir çalışma cihazı aşırı ısıtmaz.
- **Çalıştırma öncesi alan tahmini** (yapılandırma `space_preflight`, varsayılan açık): yerel bir hedefe toplu işlemden önce, seçilen uygulamaların sıkıştırılmamış veri boyutu toplanır, bu zaten hedefin boş alanını aşıyorsa, toplu işlem diski yarıya kadar doldurmak yerine önceden `ERR_NO_SPACE` (ve bir `need` alanı) ile durur. Akışlı uzak birimler için atlanır.

### Klasörler, bulutlar ve düzenleme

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

`paths` ile `path-backup` her klasör için bir yedek yapar, `keep` her birinin eskilerini
temizler. `kind` değeri `files` veya `adb` olan zamanlama uygulama almaz, `files` ise
`/data/adb` dizinini `ERR_JOB_PATH` ile reddeder. `cloud` ile `restore-batch` her öğeyi
indirir, geri yükler ve indirilen kopyayı kaldırır. Bulut listeleri klasör ve `/data/adb`
yedeklerini `kind` `path` veya `adb` ve boş `package` ile gösterir. `snapshot-delete`,
`snapshot-list` çıktısındaki tam `sid` değerini alır ve alan boşaltılamadığında
`WARN_SNAPSHOT_SPACE` ile uyarır. `remote-info` parolaları asla döndürmez, `edit` yalnızca
gönderdiğiniz parametreleri değiştirir.

`cloud_keep=true` yapılandırma anahtarıyla `keep`, buluttaki veya anlık görüntü deposundaki eski
kopyaları da siler. Yalnızca bu cihazın gönderdiklerini sayar ve bir şey silinemediğinde
`WARN_CLOUD_KEEP` ile biter.

### `remote-add` argümanları

Bir bulut hedefi, bir `rclone` uzak biriminin adını veren bir `type:"rclone"` hedefidir,
o uzak birimi önce `remote-add` ile oluşturun. `backend` **herhangi bir rclone backend'i**
olabilir, whitelist yoktur. `remote-add` herhangi bir backend adını kabul eder (`dropbox`,
`onedrive`, `box`, `pcloud`, `mega`, `b2`, `s3`, `sftp`, `smb`, `webdav`, `ftp`, `drive` ve
rclone'un desteklediği ~70 diğeri) ve `params`, `rclone` yapılandırmasına doğrudan `key=value`
çiftleri olarak aktarılır. Parola alanları gizlenmiş olarak saklanır, asla açık metin olarak
değil. Sık kullanılan backend'ler ve bunların `params`'ı:

```
sftp   : host, port, user, pass           smb  : host, port, user, pass
ftp    : host, port, user, pass           webdav: url, vendor, user, pass
s3     : provider, access_key_id, secret_access_key, endpoint, region
drive  : token, scope                     (token = `rclone authorize "drive"` çıktısı)
```

**Cihaz üzerinde OAuth (PC gerekmez).** Tarayıcıyla oturum açmayı gerektiren backend'ler
(Google Drive, Dropbox, OneDrive, Box, pCloud) bir masaüstü ya da elle yapıştırılan bir token
gerektirmez. `remote-authorize`'ı `{backend}` ile çağırın: motor yerel bir geri çağırma
sunucusuna (`127.0.0.1:53682`) karşı `rclone authorize <backend>` çalıştırır ve bir Android
VIEW intent ile telefonun kendi tarayıcısını sağlayıcının onay sayfasında açar, `{ok:true,url}`
(veya `{ok:false,code:"ERR_AUTHORIZE"}`) döndürür. `remote-authorize-poll`'u (`{}`) yoklayın:
beklerken `{ok:true,done:false,url}` ve kullanıcı onayladığında `{ok:true,done:true,token}`
döndürür, o `token`'ı `remote-add`'e geçirin. `remote-authorize-cancel` (`{}`) bekleyen bir
yetkilendirmeyi durdurur (`{ok:true,cancelled:true}`). `rclone authorize "<backend>"` çıktısını
herhangi bir bilgisayardan elle yapıştırmak hâlâ bir yedek olarak desteklenir.

Google Drive'ın iki yolu vardır: bu `drive` uzak birimi ya da isteğe bağlı yardımcı uygulama. rclone paylaşılan OAuth
istemcisini sonlandırıyor, bu yüzden kullanıcının kendisininkini kullanın: `client_id` ve `client_secret` değerlerini
`remote-authorize` için verin, aynı ikisini token ile birlikte `remote-add` komutunun `params` alanında da gönderin. Bir
token yalnızca onu isteyen istemciyle çalışır. Her ikisi de sıradan hedefler olarak sonuçlanır.

### Ağ politikası

`network_policy` config alanı, bulut aktarımlarının hangi bağlantıyı kullanabileceğini denetler:
`any` (varsayılan), `wifi`, `mobile` veya `off` (hiç bulut aktarımı yok). `config-set` ile ayarlayın.
`wifi` veya `mobile`
olduğunda, her bulut aktarımı (Full `rclone`/Drive yüklemesi, Mirror senkronizasyonu, uzak
`restic` anlık yedek yedekleme/geri yükleme, Mirror geri yükleme) önce etkin taşıyıcıyı
kontrol eder ve eşleşmezse `ERR_NET_POLICY` ile iptal eder, hem manuel hem de zamanlanmış
işler için. `off` olduğunda hepsi bu kodla iptal edilir.
Yerel hedefler asla kapılanmaz.

### Bulut bütünlüğü ve kota

- **Sağlama toplamı mührü (rclone, Full modu).** Bir `rclone` uzak birimine başarılı bir kopyadan sonra,
  `verify` açıkken, motor uzak bir sağlama
  toplamı kontrolü (`rclone check`) çalıştırır, bir uyuşmazlık işlemi `ERR_VERIFY` ile başarısız
  kılar. Yerel tarafla ortak bir karma paylaşmayan arka uçlar atlanır (bir başarısızlık değildir).
- **Kota kontrolü (bulut, Full modu).** Bir `rclone` uzak birimine Full modunda yüklemeden önce
  motor uzak birimin boş alanını sorgular (`rclone about --json`) ve yedek sığmayacaksa `ERR_QUOTA`
  ile reddeder. Kota bilgisi bildirmeyen uzak birimler atlanır. Mirror modu bir delta eşitlemesidir
  ve muaftır.

### Bulut ikilileri (`lite` sürümü)

Bir `full` sürüm tüm ikilileri paketler ve asla ağa ihtiyaç duymaz. `lite` sürüm en büyük ikisini,
`rclone` ve `restic`, atlar ve bir bulut veya snapshot eylemini ilk çalıştırdığınızda onları istek
üzerine getirir. `cloud-status`, bunların zaten mevcut olup olmadığını, bu sürümün onları getirip
getiremeyeceğini ve bayt cinsinden indirme boyutunu bildirir. `cloud-fetch` **ayrık** çalışır
(kendi `opid`'si ile `progress`'i yoklayın): mimariye özgü `rclone`+`restic` eklentisini indirir,
onu modüle gömülü SHA-256 ile doğrular ve çalışma zamanı önbelleğine kurar. İlerleme aşamaları
`downloading`, `verifying` ve `installing`'dir, son kod başarıda `ERR_NONE`, başarısızlıkta
`ERR_FETCH` (indirme başarısız) / `ERR_FETCH_VERIFY` (sağlama toplamı uyuşmuyor, atıldı) olur. Bir
`full` sürümde gereksizdir. `lite` sürümde ikililer mevcut olmadan önce bir bulut veya snapshot
hedefine yapılan `backup`/`restore`, `ERR_CLOUD_FETCHABLE` ile başarısız olur, istemci
`cloud-fetch` çalıştırmayı önermeli, ardından yeniden denemelidir.

### Özel yedek kategorileri

`special-categories`, bir cihazın hangi sistem genelindeki kategorilere sahip olduğunu bildirir,
`special-backup`, `categories` içinde ilettiklerinizi yakalar ve `special-restore` onları yeniden
uygular. Kategoriler şunlardır:

| Kategori | Ne olduğu | Geri yükleme semantiği |
|----------|-----------|-------------------|
| `messages` | SMS/MMS | provider değiştirme (sil + çıkar) |
| `rcs` | RCS sohbet (Google Messages, `bugle_db`), ayrıca taşınabilir şekilde `rcs.json`'a aktarılır | uygulama verisi değiştirme (siler + çıkarır), aynı cihaz |
| `contacts` | kişiler ve arama günlüğü | provider değiştirme (sil + çıkar) |
| `wifi` | kaydedilmiş Wi-Fi ağları | provider değiştirme (sil + çıkar) |
| `bluetooth` | Bluetooth eşleştirmeleri | provider değiştirme (sil + çıkar) |
| `calendar` | takvim provider'ı (`com.android.providers.calendar`, uygulama + veri), ayrıca `calendar.json`'a taşınabilir olarak dışa aktarılır | provider değiştirme (sil + çıkar) |
| `wallpaper` | ana ekran ve kilit ekranı duvar kağıdı artı `wallpaper_info.xml`, ham (ikili) olarak saklanır | dosyalar değiştirilir |
| `dns` | ayarlardan okunan özel DNS modu ve belirteci | idempotent `settings put` |
| `system_settings` | sistem/global/secure ayarlarının tam dökümü | **katılımlı**, idempotent `settings put`, cihaz ayarlarının üzerine yazar |

**`system_settings` kesinlikle katılımlıdır ve geri yüklemede yıkıcıdır.** `ssaid` gibi, geri
yüklendiğinde cihaz genelindeki ayarların üzerine yazar, bu yüzden açık kullanıcı rızasının arkasında
kapı tutulur ve denetim izine yazılır. Kategoriyi listelemek yeterli değildir: çağrı hem yedeklemede
hem de geri yüklemede `"system_settings": true` da taşımalıdır, aksi hâlde kategori atlanır. Onu asla
varsayılan olarak seçmeyin, yalnızca doğrudan,
kasıtlı bir kullanıcı isteğinde.
Cihazın kendisine ait olanlar hiçbir zaman yazılmaz: kimlikleri, USB hata ayıklama, uygulama doğrulayıcı ve ilk kurulum durumu.

### Bağımsız yol yedeği

`path-backup` / `path-restore`, uygulama başına modelin dışında, paylaşılan depolamada veya `/data`
altında **herhangi bir mutlak yolu**: bir klasör veya tek bir dosya, yedekler ve geri yükler.
Arşiv, backups dizini altındaki `.paths/` içinde VDBackup'ın kendi formatında (SHA-256 ile mühürlü,
şifrelendiğinde bir RECOVERY kitiyle) `tar.zst` artı bir `manifest.json` olarak yazılır.

```json
// path-backup
{ "path": "/sdcard/DCIM/Camera", "compression": "zstd:10",
  "encrypt_data": true, "password": "..." }
// path-restore
{ "ref": "<.paths ref>", "confirm": true, "password": "..." }
```

- Kaynak yol **mutlak** olmalı ve izin verilen köklerden birinin altında olmalıdır:
  `/storage/emulated`, `/data/media`, `/sdcard`, `/data` veya bağlı bir SD kart ya da USB sürücüsü
  (`/storage/<id>`, `/mnt/media_rw/<id>`). Var olmayan bir yol `ERR_NO_PATH` ile
  başarısız olur, izin verilen köklerin dışındaki veya `..` içeren bir yol `ERR_BAD_PATH` ile
  başarısız olur.
- `path-restore`, orijinal konuma geri yazar, bu yüzden yıkıcıdır ve `"confirm": true` gerektirir,
  `special-restore` gibi yüksek sürtünmeli bir kapıdır. Geçerli bir yol yedeği olmayan bir `ref`,
  `ERR_BAD_REF` ile başarısız olur.
- **Şifreleme**, çağrıda veya yapılandırmada `encrypt_data` true olduğunda ya da çağrı yalnızca bir
  `password` gönderdiğinde açıktır. Parola ifadesi, `password` değeri veya kayıtlı varsayılan parola ifadesidir. İkisi de
  yoksa yedekleme `ERR_CRYPTO_PASS` ile başarısız olur, asla açık metin olarak yazılmaz.
- İkisi de **ayrık** çalışır, döndürülen `opid` ile `progress`'i yoklayın.

### /data/adb dosya sistemi yedeği

`adb-backup` / `adb-restore`, /data/adb altındaki root ortamını (modüller, verileri ve yapılandırmaları)
yedekler ve geri yükler, tembel bir ağaç seçicisiyle sürülür (`adb-list` bir seferde bir seviye, `adb-du`
istek üzerine bir klasörün boyutu için).

- Her iki uçta da tam veya seçmeli: her şey için `paths`'i atla, ya da seçilen alt yolları geç
  (/data/adb'ye göreli), geri yükleme aynı `paths`'i alır.
- **Dosya başına sadakat:** arşiv her dosyanın SELinux bağlamını, sahibini ve xattrs'ını saklar ve geri
  yükleme buna dayanır, ASLA toptan bir `chcon` uygulamaz, bu, /data/adb'nin heterojen bağlamlarını
  düzleştirip root'u bozardı. `adb-restore` canlı ağacın ÜZERİNE çıkarır, onu asla silmez.
- **Geri alınabilir:** herhangi bir şeyin üzerine yazmadan önce `adb-restore`, tam olarak üzerine
  yazacağı yolların bir geri alma anlık görüntüsünü (aynı dosya başına sadakatle) /data/adb
  dışındaki `.adb_rollback/` dizinine alır, bu dizin asla otomatik kaldırılmaz, böylece geri yükleme
  geri alınabilir ve o anlık görüntü alınamazsa kurtarılamaz biçimde üzerine yazmak yerine iptal eder.
  Yedek şifreliyse geri alma anlık görüntüsü de aynı parola ifadesiyle şifrelenir.
- Öz-referans: yedeğin kendi çıktısı ve modülün staging'i dışlanır, böylece bir yedek asla kendini
  içermez.
- `adb-index` bir yedeğin depolanmış dosya listesini döndürür, böylece bir geri yükleme kendi ağacını
  gösterebilir, UI seçimi tamamen `paths` ile ifade edilir (tamamen işaretli bir klasör tek bir yoldur,
  kısmen işaretli olan, işaretli çocuklarına iner, bu yüzden bir exclude listesine gerek yoktur).
- `adb-restore`, `"confirm": true` gerektirir (yüksek sürtünmeli kapı), ikisi de ayrık çalışır, `progress`'i yoklayın.

### `keystore-*` (KeyStore kasası)

Uygulamalar sırları (oturumlar, token'lar) uygulamanın veri dizininin dışında bulunan Android KeyStore anahtarlarının arkasında tutar. Şifreli bir Tam yedek ve bir Anlık görüntü, uygulamanın anahtarlarını ve hesaplarını taşır (öğe türü `login`, `app_logins=false` yapılandırma anahtarıyla kapatılır), geri yükleme de bunları yerine koyar ve her anahtarı dener. Kasa ise tüm cihaz içindir: bir yazılım arka ucunda (TEESimulator, OhMyKeymint, TrickyStore) `keystore-backup`, `/data/misc/keystore` + etkin arka ucun kriptosunun tek bir birim olarak anlık görüntüsünü alır ve `keystore-restore` onları AYNI arka uca geri koyar.

- **Her zaman şifreli:** kasa ham anahtar materyalidir, bu yüzden `keystore-backup` bir parola ifadesi olmadan reddeder ve age ile şifreler.
- **Arka uç kapısı:** `keystore-restore`, mevcut arka uç (bkz. `keystore-info`) yedekleme sırasında kaydedilenden farklı olduğunda `ERR_KS_BACKEND_MISMATCH` ile reddeder, çünkü anahtarlar farklı bir KeyMint kökü altında şifre çözülemezdi.
- **Ekran kilidi:** keystore, ekran kilidinin arkasındaki anahtarı da barındırır. Tam takas yalnızca bu anahtar kasada ve cihazda aynıysa yapılır, bu da çağrı sırasında ve önyüklemede yeniden denetlenir.
- **Geri alınabilir + önyüklemede uygulanır:** herhangi bir şey değişmeden önce mevcut keystore'un anlık görüntüsünü `.keystore_rollback/`'a alır (asla otomatik kaldırılmaz), hazırlanan veritabanının açıldığını doğrular (`PRAGMA integrity_check`) ve `post-fs-data.sh`'nin bir sonraki önyüklemede keystore2 veritabanını açmadan ÖNCE uygulayacağı bir takası kurar (onu canlı üzerine yazmak bozardı). İşlem `WARN_KS_REBOOT` ile biter. Uygulamak için yeniden başlatın.
  Yedek şifreliyse geri alma anlık görüntüsü de aynı parola ifadesiyle şifrelenir.
- **Proaktif koruma kopyaları:** `keystore-safeguard` (önyüklemede `service.sh` tarafından çalıştırılır, config `keystore_safeguard=false` ile devre dışı bırakılır) yerel, yalnızca-root, son-N-tut bilinen-iyi bir anlık görüntü tutar, sha ile tekilleştirilmiş, böylece VDBackup DIŞINDA yapılan bir hata (bir arka uç değişimi) önceden manuel bir kasa yedeği yapmadan `keystore-safeguard-restore` ile geri alınabilir. `ssaid`/`packages.xml` için `.bak` güvenlik kopyalarıyla aynı doktrin, ki `xml_edit` bunları her system-XML düzenlemesinden önce zaten yazar.

### `update-check`

`update-check`, modülün daha yeni bir sürümünün yayınlanıp yayınlanmadığını bildirir, böylece bir
ajan (veya WebUI) bunu gösterebilir. **Hemen dönen bir okuma fiilidir**: ayrık **değildir**,
dolayısıyla sorgulanacak bir `opid` yoktur. WebUI onu **Güncellemeleri denetle** ile ve açıldığında
kendiliğinden, en fazla saatte bir kez çağırır.
Modülün yayınlanmış güncelleme manifestini (`module.prop` içindeki `updateJson` URL'si) paketlenmiş
`curl` ile, o başarısız olursa `rclone` ile, root tarafındaki bir HTTP isteği üzerinden alır, bu, WebView
dışında çalışır, bu yüzden
WebUI'nin CSP'sine tabi değildir, ve yayınlanan `versionCode` ile kurulu olanı karşılaştırır.
Tek argüman, saniye cinsinden isteğe bağlı bir `timeout` değeridir (varsayılan 20).

Başarılı olduğunda şunu döner:

| Alan | Tür | Anlamı |
|------|-----|--------|
| `ok` | bool | `true` |
| `current_version` | string | kurulu versionName |
| `current_code` | int | kurulu versionCode |
| `latest_version` | string | yayınlanan versionName |
| `latest_code` | int | yayınlanan versionCode |
| `update_available` | bool | `latest_code`, `current_code`'dan büyük olduğunda `true` |
| `zipUrl` | string | yayınlanan zip'in URL'si |
| `changelog` | string | yayınlanan changelog'un URL'si |
| `notes` | string | sürüm notları |

`updateJson` URL'si yoksa, ağ isteği başarısız olursa veya manifest ayrıştırılamıyorsa
`{"ok":false,"code":"ERR_UPDATE_CHECK"}` döner.

`update-check` yalnızca kullanılabilirliği ve sürüm notlarını **bildirir**. Güncellemenin kendisini
modülün kendi güncelleyicisi (**Güncellemeler** sekmesi) veya root yöneticiniz (KernelSU / APatch /
Magisk) modülün `updateJson`'ı aracılığıyla yapar, asla bu fiil yapmaz.

## Ajanınızın uyması gereken güvenlik korkulukları

- **`ssaid` kesinlikle katılımlıdır (varsayılan kapalı).** Cihaz ANDROID_ID'sini bir sistem
  dosyasını yeniden yazarak yedekler / geri yükler, bir geri yükleme yalnızca yeniden başlatmadan
  sonra uygulanır ve önceki dosya geri alma için her zaman önce kaydedilir. `"ssaid": true`'yu
  yalnızca doğrudan, kasıtlı bir kullanıcı isteğinde gönderin, asla varsayılan olarak.
- **Değiştiren eylemler (restore, delete, import) yıkıcıdır** ve yerel bir denetim izine
  (`logs/audit.jsonl`) kaydedilir. Geri yükleme sadıktır (önce sil-sonra çıkar), bu nedenle
  uygulamayı yedeğin tam durumuna döndürür. Çağırmadan önce niyeti onaylayın.
- **`system_settings`, tıpkı `ssaid` gibi katılımlı ve yıkıcıdır.** Onu geri yüklemek cihaz
  genelindeki ayarların üzerine yazar, bu yüzden onu yalnızca doğrudan bir kullanıcı isteğinde
  gönderin, açık rızayla kapı tutulur ve denetim izine kaydedilir.
- **Geri yükleme idempotenttir.** Ham provider geri yüklemeleri (messages/contacts/wifi/bluetooth/
  calendar) birleştirmek yerine **değiştirir**: provider verisi silinir ve arşiv onun üzerine
  çıkarılır, bu yüzden aynı yedeği yeniden geri yüklemek satırları çoğaltamaz. `dns` ve
  `system_settings` idempotent `settings put` ile yeniden uygulanır.
- **Arşiv çıkarma, yol geçişine (path traversal) karşı korunur.** Geri yükleme root olarak çalışır,
  bu yüzden her arşiv (restore, import, special-restore, path-restore) çıkarılmadan ve yerine geçtiği
  veri silinmeden önce kontrol edilir: üyeleri mutlak yollar kullanan veya `..` içeren bir arşiv
  `ERR_UNSAFE_ARCHIVE` ile reddedilir. Kurcalanmış bir arşiv, hedef dizininden asla kaçamaz.
- Korumayı (SELinux/uid/gid/modlar/xattr) veya APK kuralını (APK'lar her zaman sıkıştırılır,
  `encrypt_apk` ayarlanmadıkça asla şifrelenmez) **asla zayıflatmayın**.
- JSON çıktısını gerçeğin kaynağı olarak ele alın, `ok`/`code`'u kontrol edin, `progress`'i
  yoklayın ve tahmin etmek yerine `ERR_*` kodlarını yüzeye çıkarın.

Dahili yapı için [ARCHITECTURE.md](ARCHITECTURE.md) ve
[FILE-STRUCTURE.md](FILE-STRUCTURE.md) dosyalarına bakın.

<!-- doc-footer -->

---

> _Bu belgeler Claude (Anthropic) ile oluşturulmuş olup VD171 tarafından yürütülmektedir. Düzeltmeler ve iyileştirmeler memnuniyetle karşılanır, bkz. [CONTRIBUTING.md](CONTRIBUTING.md)._
