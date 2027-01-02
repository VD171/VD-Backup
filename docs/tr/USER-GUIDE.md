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

> **Languages:** [English](../USER-GUIDE.md) · [العربية](../ar/USER-GUIDE.md) · [Čeština](../cs/USER-GUIDE.md) · [Deutsch](../de/USER-GUIDE.md) · [Español](../es/USER-GUIDE.md) · [فارسی](../fa/USER-GUIDE.md) · [Français](../fr/USER-GUIDE.md) · [हिन्दी](../hi/USER-GUIDE.md) · [Bahasa Indonesia](../id/USER-GUIDE.md) · [Italiano](../it/USER-GUIDE.md) · [日本語](../ja/USER-GUIDE.md) · [한국어](../ko/USER-GUIDE.md) · [Nederlands](../nl/USER-GUIDE.md) · [Polski](../pl/USER-GUIDE.md) · [Português](../pt/USER-GUIDE.md) · [Русский](../ru/USER-GUIDE.md) · [Svenska](../sv/USER-GUIDE.md) · [ไทย](../th/USER-GUIDE.md) · Türkçe · [Українська](../uk/USER-GUIDE.md) · [Tiếng Việt](../vi/USER-GUIDE.md) · [中文](../zh/USER-GUIDE.md)

---

# VDBackup kullanıcı kılavuzu

Modülü kurmaktan ilk yedeğinizi almaya, geri yüklemeye, buluta göndermeye,
zamanlamaya ve yıllar sonra bir PC'de açmaya kadar VDBackup'ın eksiksiz, dostane bir
rehberi. Daha önce Swift Backup, Neo-Backup veya Android-DataBackup kullandıysanız,
bu size tanıdık gelecek, yalnızca her şey tek bir yerde olur ve "izin vermeniz"
gereken hiçbir şey yoktur.

## İçindekiler

- [1. VDBackup nedir](#1-vdbackup-nedir)
- [2. Gereksinimler](#2-gereksinimler)
- [3. Kurulum ve ilk çalıştırma](#3-kurulum-ve-ilk-çalıştırma)
- [4. WebUI turu](#4-webui-turu)
- [5. Yedek alma](#5-yedek-alma)
  - [5.1 Neyi yedekleyeceğinizi seçme](#51-neyi-yedekleyeceğinizi-seçme)
  - [5.2 Yedekleme modları: Tam, Anlık görüntü, Ayna, Diferansiyel](#52-yedekleme-modları-tam-anlık-görüntü-ayna-diferansiyel)
  - [5.3 Sıkıştırma](#53-sıkıştırma)
  - [5.4 Şifreleme](#54-şifreleme)
  - [5.5 Doğrulama ve deneme çalışması](#55-doğrulama-ve-deneme-çalışması)
  - [5.6 Özel yedekler (mesajlar, arama günlüğü, Wi-Fi, Bluetooth, takvim, duvar kağıdı, DNS, sistem ayarları)](#56-özel-yedekler-mesajlar-arama-günlüğü-wi-fi-bluetooth-takvim-duvar-kağıdı-dns-sistem-ayarları)
  - [5.7 Bağımsız klasör ve dosya yedekleri](#57-bağımsız-klasör-ve-dosya-yedekleri)
  - [5.8 Sistem dosyaları (/data/adb)](#58-sistem-dosyaları-dataadb)
  - [5.9 Cihaza bağlı uygulama sırları (KeyStore)](#59-cihaza-bağlı-uygulama-sırları-keystore)
  - [5.10 KeyStore kasası (gelişmiş)](#510-keystore-kasası-gelişmiş)
  - [5.11 Saklanan yedekleri bozulmaya karşı kontrol etme (bütünlük taraması)](#511-saklanan-yedekleri-bozulmaya-karşı-kontrol-etme-bütünlük-taraması)
  - [5.12 Özel verileri başka bir cihaza aktarma](#512-özel-verileri-başka-bir-cihaza-aktarma)
- [6. Bir yedeği geri yükleme](#6-bir-yedeği-geri-yükleme)
- [7. Hedefler: yerel ve uzak](#7-hedefler-yerel-ve-uzak)
  - [7.1 Ayarlarınızı yedekleme](#71-ayarlarınızı-yedekleme)
- [8. Zamanlama ve saklama](#8-zamanlama-ve-saklama)
- [9. Neo-Backup ve Android-DataBackup'ı içe aktarma](#9-neo-backup-ve-android-databackupı-içe-aktarma)
- [10. SSAID (cihaz ANDROID_ID)](#10-ssaid-cihaz-android_id)
- [11. Taşınabilirlik: yedekleri bir PC'de açma](#11-taşınabilirlik-yedekleri-bir-pcde-açma)
- [12. VDBackup'ı bir YZ asistanından yönetme](#12-vdbackupı-bir-yz-asistanından-yönetme)
- [13. Sorun giderme ve SSS](#13-sorun-giderme-ve-sss)
- [14. Kaldırma](#14-kaldırma)

---

## 1. VDBackup nedir

VDBackup, uygulamalarınızı ve verilerini yedekleyen ve geri yükleyen, yerleşik bir
WebUI'ye sahip bir root modülüdür. Swift Backup, Neo-Backup ve Android-DataBackup'ın
açık, root-yerel halefi olarak tasarlanmıştır: bu araçların yaptıklarının birleşimini
tek bir yerde yapmayı hedefler ve hiçbir şey kaybetmeden geçiş yapabilmeniz için mevcut
Neo-Backup ve Android-DataBackup yedeklerinizi bile içe aktarabilir.

Sıradan bir yedekleme uygulamasından temel farkı: VDBackup **tamamen root
yöneticinizin WebUI'sinden** çalışır ve modül zaten root'tur. Temel özellikler için
kurulacak eşlik eden bir uygulama, onaylanacak bir "su ver" istemi ve açılacak hiçbir
şey yoktur. WebUI'yi açar, neyi yedekleyeceğinizi seçer ve çalıştırırsınız.

VDBackup'ın ürettiği her şey **standart formatlar** kullanır (tar, gzip, zstd, lz4, age,
restic), bu nedenle yedekleriniz asla modüle kilitlenmez ve asla belirli cihazınıza
bağlı değildir. Bkz. [bölüm 11](#11-taşınabilirlik-yedekleri-bir-pcde-açma).

## Ekran görüntüleri

| Ana ekran | Uygulamalar | Zamanlama |
|:---:|:---:|:---:|
| ![Ana ekran](../screenshots/tr/home-dark.png) | ![Uygulamalar](../screenshots/tr/apps-dark.png) | ![Zamanlama](../screenshots/tr/schedule-dark.png) |
| **Hedefler** | **Ayarlar** | **Etkinlik günlüğü** |
| ![Hedefler](../screenshots/tr/destinations-dark.png) | ![Ayarlar](../screenshots/tr/settings-dark.png) | ![Etkinlik günlüğü](../screenshots/tr/activitylog-dark.png) |

## 2. Gereksinimler

- **KernelSU**, **APatch** veya **Magisk** tarafından yönetilen **root'lanmış bir
  Android cihaz**. VDBackup, o yöneticiden bir modül olarak kurulur.
- **Android 8.0 veya üstü.**
- Yedekleriniz için yeterli boş depolama (yerel yedekler `/sdcard/VDBackup` içinde bulunur, bkz.
  [bölüm 3](#3-kurulum-ve-ilk-çalıştırma)).
- Başka hiçbir şey. Modül, ihtiyaç duyduğu ikili dosyaları paketler (tar, zstd, age, rclone, rsync,
  ssh, restic ve birkaçı daha, **lite** çeşidi rclone ve restic'i ilk kullanımda indirir), bu nedenle
  **yerel yedekleme ve geri yükleme tamamen çevrimdışı çalışır**.

Bazı ince taneli ekstralar (AppOps, SSAID, birkaç ayrıcalıklı sistem biti) Android
çerçevesine dayanır, modül bunları dahili olarak, düz kabuk yedeğiyle ele alır ve
cihazınızda kullanılamadıklarında zarif bir şekilde devre dışı kalırlar.

## 3. Kurulum ve ilk çalıştırma

1. En son sürümün zip dosyasını indirin (`VD-Backup-<ver>-<edition>.zip`, hangisi olduğu için aşağıya bakın).
2. KernelSU / APatch / Magisk yöneticinizde, modül zip'ini başka herhangi bir modül
   gibi flaşlayın.
3. Hemen kullanılabilir, **yeniden başlatma gerekmez**. (Yalnızca bazı geri yüklemeler bunu ister,
   örneğin SSAID, özel veriler ve KeyStore kasası, ve ilgili bölüm bunu belirtir.)
4. Yöneticiden modülün **WebUI**'sini açın. Bu, tüm arayüzdür.

**Hangi sürümü indirmeli.** Her sürüm, yalnızca ihtiyacınız olanı indirmeniz için birkaç
flaşlanabilir zip sürümü halinde gelir. Birini seçin:

- **`VD-Backup-<ver>-universal-full.zip`**: her CPU mimarisi ve her ikili dosya gömülü halde,
  `rclone` (bulut sağlayıcıları: Google Drive, S3 ve 70+ diğer rclone arka ucu) ve `restic`
  (tekilleştirilmiş anlık görüntüler) dahil. Tamamen çevrimdışı, hiçbir şey asla indirilmez. Her
  cihazda çalışır. En büyük indirme.
- **`VD-Backup-<ver>-universal-lite.zip`**: her mimari, ancak en büyük iki ikili dosya (`rclone` ve
  `restic`) **olmadan**. Her cihazda çalışan en küçük zip, yine de taşınabilir `age` şifrelemesiyle
  yerel yedekleri ve yerel bir **Aynayı** indirme olmadan yapar. Bir bulut hedefini (`rclone`) ya da
  anlık görüntü modunu (`restic`) ilk kez kullandığınızda, WebUI o küçük mimariye özel eklentiyi bir
  kez indirmeyi önerir (SHA-256 ile doğrulanır) ve önbelleğe alır. Ardından o özellikler de çalışır.
- **`VD-Backup-<ver>-<abi>-full.zip`** (`arm64-v8a`, `armeabi-v7a`, `x86`, `x86_64` sürümlerinden
  biri), her ikili dosya gömülü halde tek bir mimari (`universal-full` ile aynı özellikler, ancak
  yalnızca cihazınızın mimarisi için, dolayısıyla çok daha küçük). ARM işlemcili bir telefonda tüm
  indirmelerin en küçüğüdür.

Cihazınızın mimarisini biliyor ve her şeyi gömülü halde istiyorsanız, eşleşen **`<abi>-full`**'u
seçin (çoğu telefon **`arm64-v8a`**'dır). Her cihazda çalışan tek bir zip istiyor ve bulut
sağlayıcılarını (`rclone`) veya anlık görüntüleri (`restic`) ilk kez kullandığınızda tek seferlik,
SHA-256 ile doğrulanan bir indirmeye aldırmıyorsanız **`universal-lite`** seçin. Her şeyi gömülü
halde ve hiçbir indirme olmadan istiyor (çevrimdışı / kurtarma) ama mimariden emin değilseniz bir
**full** sürüm seçin. Kurulumda modül, hangi sürümü flaşlarsanız flaşlayın yalnızca cihazınızın
mimarisini tutar.

İlk çalıştırmada modül, varsayılan bir yapılandırma tohumlar (yalnızca henüz yoksa),
böylece ayarlarınız modül güncellemeleri boyunca korunur.

**Durum nerede yaşar.** VDBackup'ın çalışan verileri (yapılandırmanız, zamanlanmış işleriniz,
kaydedilmiş hedefleriniz, günlükler ve denetim izi ile hazırlık alanı) şurada yaşar:

```
/data/adb/vdbackup/
```

Parolalar, parola ifadeleri, bulut oturum bilgileri ve cihaz anahtarı ayrı tutulur: `/data/misc_ce/0/vdbackup` içinde.
Burası, yeniden başlatmadan sonra cihazın kilidini ilk kez açana kadar kilitli kalır.

**Yedekler nerede yaşar.** Yedeklerin kendisi, kullanıcıya görünür, kimlik bilgisiyle
şifrelenmiş depolamaya yazılır (böylece yalnızca cihazın kilidini açtıktan sonra
okunabilirler ve modülü kaldırmaktan sağ çıkarlar), her Android kullanıcısı için bir
klasör:

```
/sdcard/VDBackup/            (= /data/media/<user>/VDBackup)
```

Bunu iki nedenle aklınızda tutun: yedekler `/sdcard/VDBackup` altında yer kaplar ve bir
şeyler ters giderse baktığınız yer `/data/adb/vdbackup/logs/`dir.

## 4. WebUI turu

WebUI birkaç sekmeye düzenlenmiştir:
- **Uygulamalar**: yedeklerinizin genel görünümüyle (uygulamalar, yedekler, klasörler ve zamanlanmış
  işler) ve boş alana kıyasla ne kadar yer kapladıklarını gösteren bir depolama çubuğuyla açılır. Altında
  kurulu uygulamaların listesi bulunur (kullanıcı ve sistem), her biri gerçek adı,
  paket adı ve simgesiyle gösterilir (simgeler tembel yüklenir ve önbelleklenir, böylece
  liste duyarlı kalır). Bir satırdaki düğme uygulamayı yedekler, satıra dokunmak o
  uygulamanın yedek geçmişini açar, burada herhangi bir önceki yedeği geri
  yükleyebilirsiniz. **Seç** ile aynı anda birkaç uygulamayı yedeklersiniz. Listeyi **yedek durumuna** göre filtreleyebilirsiniz, yedeklenmemiş, yedeklenmiş veya son yedeğinden bu yana güncellenmiş, ve her satır durumu için küçük bir rozet taşır, böylece hâlâ bir yedeğe veya güncellemeden sonra yeni bir yedeğe ihtiyaç duyan uygulamalar kolayca bulunur.
- **Yedekler**: zaten sahip olduğunuz yedekler, her biri uygulama adını bir satırda ve
  paketi bir sonraki satırda gösterir. Tüm ayrıntılarını (sürüm, tarih, boyut, dahil
  edilen öğeler, izin sayıları ve geldiği cihaz) görmek için bir yedeğe dokunun. Burası
  ayrıca bir yedeği geri yüklediğiniz, bir geri yükleme testi çalıştırdığınız, bir yedeği
  sildiğiniz veya Neo-Backup ya da Android-DataBackup'tan yedekleri içe aktardığınız
  yerdir. Bir yedeğe ad ve etiketler verip bunlara göre arama yapabilir, **Sabitle** ile de son-N-tut
  saklamasının onu asla kaldırmamasını sağlayabilirsiniz.
- **Hedefler**: yedeklerin nereye gittiğini yönetin: yerel depolama artı eklediğiniz
  herhangi bir uzak hedef (bkz. [bölüm 7](#7-hedefler-yerel-ve-uzak)). Bir hedefe
  güvenmeden önce burada test edebilirsiniz.
- **Ayarlar**: bir tema seçici (Sistem, Koyu veya Açık), bir vurgu rengi seçici (hazır ayarlar, özel bir
  renk veya sıfırlama) ve bir dil seçici (arayüz Arapça ve Farsça için sağdan sola görüntülenir), sürükleyerek tüm arayüzü (üstbilgi, içerik ve alt gezinme birlikte) %85 ile %120 arasında yeniden
  ölçeklendirdiğiniz bir arayüz ölçek kaydırıcısı (%100 varsayılandır), farklı piksel yoğunluklu ekranlar için,
  yeni işler için varsayılanlar
  (varsayılan sıkıştırma, doğrulama açık/kapalı, varsayılan şifreleme), bulut aktarımları
  için ağ politikası (bkz. [bölüm 7](#7-hedefler-yerel-ve-uzak)), otomatik yedekleme ve hariç tutulan
  uygulamalar listesi, kurulum kaynağı seçeneği, varsayılan parola ifadesi, ön ayarlar, yedeklerin bozulma denetimi, ayarların dışa
  aktarılması ve sıfırlama. Açık/kapalı ayarları Android tarzı aç/kapat anahtarları kullanır.
- **Zamanlama**: zamanlanmış işleriniz, yeni bir iş ekleme formu ve etkinlik günlüğü (bkz.
  [bölüm 8](#8-zamanlama-ve-saklama)).
- **Güncellemeler**: modülün kendi güncelleyicisi ve seçenekleri, ayrıca daha yeni bir sürümün yayınlanıp
  yayınlanmadığını bildiren **Güncellemeleri denetle**. Güncelleyici yalnızca değişen dosyaları indirir ve
  flaşlamadan uygular. Açılışta ve WebUI açıldığında kendiliğinden çalışır, ikisini de buradan
  kapatabilirsiniz. Root yöneticinizde daha yeni bir zip'i flaşlamak da işe yarar.
- **Hakkında**: sürüm, bağlantılar, ilgili VD modülleri (See also) ve paketlenmiş ikili dosya
  denetim manifestosu.

Uygulama ayrıca her açılışında kendisi daha yeni bir sürüm olup olmadığını denetler (saatte en fazla bir kez) ve güncelleme afişini **Güncellemeler** sekmesinde yalnızca varsa gösterir, güncel veya çevrimdışıysa sessiz kalır.

Onaylar ve mesajlar, uygulama içi diyalogları kullanır (eski sistem açılır pencereleri
değil) ve bir geri yükleme veya içe aktarma, ilerlemeden önce mevcut uygulama verilerinin
üzerine yazdığını kabul etmenizi ister.

Yedekler ve geri yüklemeler, arka plan root işlemi olarak **ayrık** çalışır. WebUI'yi
veya hatta root yöneticisini kapatabilirsiniz ve işlem devam eder. Geri döndüğünüzde,
WebUI yeniden eklenir ve yerelleştirilmiş bir aşama etiketiyle canlı ilerlemeyi gösterir.
Çalışan bir iş için ilerleme kartı ayrıca canlı aktarım hızını ve tahmini kalan süreyi, artı
mevcut öğenin adıyla birlikte bir öğe sayacını (örneğin "40 içinde 12") gösterir.
Kabuk bildirimlerini yüzeye çıkaran ROM'larda, bir iş başladığında ve bittiğinde ayrıca
bir Android bildirimi alırsınız, her durumda, uygulama içi ilerleme kartı güvenilir
göstergedir.

## 5. Yedek alma

Temel akış: **Uygulamalar**'ı açın, bir uygulama seçin, neyi dahil edeceğinizi seçin, bir mod
seçin, sıkıştırmayı ve (isteğe bağlı olarak) şifrelemeyi ayarlayın, sonra çalıştırın.
İlerleme canlı olarak görünür ve bir bildirim bittiğinde size haber verir.

Bir yedekleme ya da geri yükleme sürerken, ilerleme kartında bir **İptal** düğmesi bulunur. Bir yedeklemeyi iptal etmek onu durdurur ve başlatmış olduğu kısmi kopyayı kaldırır, böylece yarım yazılmış hiçbir şey geride kalmaz. Bir geri yüklemeyi iptal etmek de onu durdurur, ancak uygulama kısmen geri yüklenmiş kalabilir, bu yüzden VDBackup önce sizi uyarır, bitirmek için geri yüklemeyi yeniden çalıştırın. Her iki durumda da işlem ardından iptal edildi olarak bildirilir, asla askıda kalmaz.

Yedekleme iletişim kutusunda bu yedeğin **hedefini** de seçebilirsiniz, yerel depolama ya da eklediğiniz herhangi bir bulut/uzak hedef, önce Ayarlar'daki varsayılan hedefi değiştirmeden.

VDBackup bir yedekleme sırasında, ikisi de Ayarlar'da varsayılan olarak açık olan iki otomatik güvenlik önlemi çalıştırır. **"Cihaz ısındığında soğuması için duraklat"** uzun bir işe nefes aldırır ve cihaz gerçekten sıcaksa soğumasını bekler, böylece büyük bir yedekleme telefonu asla aşırı ısıtmaz, yalnızca tempo değişir, sadakat asla. **"Toplu yedeklemeden önce boş alanı denetle"**, çok uygulamalı bir yedeklemenin neye ihtiyaç duyacağını tahmin eder ve depolama yetmeyecekse yarı yolda değil, en başta durur.

Ayarlar'daki birkaç anahtar daha yedeklemelerin nasıl çalıştığını ince ayarlar. **"Uygulama önbelleklerini yedeklere dahil et"** varsayılan olarak kapalıdır, çünkü önbellekleri uygulama yeniden oluşturur ve bunlar yedeği yalnızca büyütür. **"Bir toplu işte uygulama başına zaman sınırı (saniye)"**, çok uzun süren bir uygulamayı atlar, böylece toplu işlemin geri kalanı devam eder (varsayılan 1800, 0 sınırı kapatır). **"Yedeklemeden sonra uygulamaları yeniden aç"**, tek bir yedeklemeden sonra uygulamayı, öncesinde çalışıyorsa yeniden başlatır.

### 5.1 Neyi yedekleyeceğinizi seçme

Her uygulama için bu öğelerin herhangi bir kombinasyonunu dahil edebilirsiniz:

| Öğe | Ne olduğu |
|------|-----------|
| **APK** | Kurulu uygulamanın kendisi (temel APK + herhangi bir split APK). |
| **data** | Uygulamanın özel verisi (`/data/data`). Bu, olağan "uygulama verisi"dir. |
| **device-protected data** | Direct-boot / cihaz korumalı depolama (`/data/user_de`). Bazı uygulamalar ayarları burada tutar. |
| **external** | Uygulamanın `Android/data` altındaki harici verisi. |
| **OBB** | Uygulamanın OBB genişletme dosyaları (`Android/obb`), bazı oyunlar tarafından kullanılır. |
| **media** | Uygulamanın `Android/media` altındaki medyası. |

"Bu uygulamayı tamamen yedekle" için iyi bir varsayılan, hepsini dahil etmektir. Yalnızca
veriyi istiyorsanız (örneğin bir oyun kaydını taşımak için), APK'yı ve büyük OBB/media
öğelerini seçimden kaldırabilirsiniz.

VDBackup ayrıca bir geri yüklemeyi sadık kılan şeyleri de korur: SELinux bağlamları,
uid/gid sahipliği, dosya modları, genişletilmiş öznitelikler (xattr) ve yetenekler.

Bazı ROM'lar tek bir uygulama için ağı engellemenize izin verir. Ayarlar'daki **Uygulama başına ağ
ilkesini dahil et**, bu seçimi yedekler ve geri yüklemede yeniden uygular. SSAID gibi isteğe bağlıdır ve
varsayılan olarak kapalıdır.

### 5.2 Yedekleme modları: Tam, Anlık görüntü, Ayna, Diferansiyel

VDBackup dört mod sunar. WebUI, çoğu kişi için doğru seçim olan **Tam**'ı önceden seçer.

- **Tam**: `tar.zst` (veya seçtiğiniz sıkıştırma) olarak yazılan eksiksiz, kendi
  kendine yeten, taşınabilir bir yedek. Her çalıştırma, herhangi bir yere kopyalayıp bir
  PC'de açabileceğiniz bağımsız bir yedek üretir. En iyisi: arşivleyip etrafta
  taşıyabileceğiniz temiz, taşınabilir bir uygulama anlık görüntüsü için. Bu varsayılandır
  ve en taşınabilir seçenektir.
- **Anlık görüntü**: `restic` ile desteklenen artımlı ve sürümlenmiş. Her çalıştırma bir
  depoya yeni bir zaman noktası anlık görüntüsü ekler, yalnızca değişeni saklar ve anlık
  görüntüler arasında yineleme giderir. En iyisi: her çalıştırmada tam boyut ödemeden bir
  uygulamanın çalışan bir geçmişini tutmak için.
- **Ayna**: `rclone`/`rsync` ile desteklenen, canlı verinin hedefe 1:1 senkronizasyonu. Hedefi şu
  anda cihazda olanla aynı tutar (değişen dosyalar kopyalanır, kaldırılan dosyalar hedefte silinir).
  En iyisi: örneğin bir bulut uzak birimine hızlı, her zaman güncel bir kopya için. Bir mirror'da
  bile APK'nın hâlâ sıkıştırılmış olarak saklandığını, asla ham olmadığını unutmayın. Bir Ayna
  **şifrelenmez**, dosyaları hedefte okunabilir kalır, bu yüzden şifreleme açıkken yazılmak yerine
  reddedilir.
- **Diferansiyel**: son **Tam** yerel yedekten bu yana yalnızca değişenler, restic olmadan
  bir PC'de açılan, Tam yedek gibi sıkıştırılmış standart bir artımlı `tar` olarak yazılır. Bir geri yükleme önce temel Tam yedeği
  yerleştirir, sonra diferansiyeli onun üzerine uygular. En iyisi: Tam yedekler arasında
  hızlı, küçük bir tamamlama için. Yerel, şifrelenmemiş yedekler için kullanılabilir (temel
  Tam yedeğin ve onun değişiklik dizininin mevcut olmasını gerektirir).

### 5.3 Sıkıştırma

Bir Tam yedeği için sıkıştırmayı seçebilirsiniz:

- **yok**: sıkıştırma yok (en hızlı, en büyük).
- **lz4**: çok hızlı, hafif sıkıştırma.
- **zstd**: varsayılan, hız ve oran arasında güçlü bir denge. Ayrıca bir seviye de
  seçebilirsiniz (örneğin daha küçük bir dosya için daha yüksek bir seviye).
- **gzip**: **"uyumluluk modu"**. gzip, pratikte her bilgisayarda ve çoğu dosya
  yöneticisinde yerleşik araçlarla, ekstra kurulacak bir şey olmadan açılır. Arşivi her
  yerde açabilmeyi en çok önemsediğinizde bunu seçin.

Seçmezseniz, VDBackup yapılandırılmış varsayılanını kullanır (makul bir seviyede zstd).

### 5.4 Şifreleme

Şifreleme **isteğe bağlıdır** ve taşınabilirdir. VDBackup, özellikle taşınabilirlik için
seçilen bir parola ifadesi (scrypt) kullanarak **age** ile şifreler: herhangi bir işletim
sistemindeki herhangi bir standart `age` aracı, yedeğinizi yalnızca parola ifadesiyle çözebilir.
Şifreleme **asla** cihazınızın donanım anahtarlarına bağlı değildir, bu nedenle
şifrelenmiş bir yedek başka bir cihazda geri yüklenir ve bir PC'de açılır.

Bir yedek şifrelendiğinde, **üst verisi de mühürlenir**, izinler, uygulama etiketi, dosya
boyutları ve dosya listesinin tümü şifrelenir, böylece yalnızca dosyaları ele geçiren biri (bir
bulut kopyası, çıkarılmış bir SD kart) onlardan hiçbir şey öğrenemez. WebUI şifreli yedeklerinizi
yine de anında listeler, çünkü küçük bir listeleme taslağı yalnızca cihaza özgü bir anahtarla
şifrelenmiş olarak tutulur ve başka bir cihaza taşınan bir yedek, parola ifadesini girdiğinizde orada
listelenebilir kalır. Klasör adında yalnızca uygulamanın paket adı görünür kalır, böylece yedekler
taşınabilir ve yönetimi kolay kalır.

Şifrelemeyi kullanmak için Ayarlar'da **Verileri şifrele**'yi açın ve yedekleme yaparken bir parola
ifadesi girin. Her seferinde yazmak istemiyorsanız Ayarlar'da bir **Varsayılan parola ifadesi**
kaydedin, bir uygulamanın kendi parola ifadesi de olabilir (**Uygulama başına öğeler ve
etiketler**). Şifreleme açıkken hiçbir parola ifadesi yoksa veya mod şifrelenemiyorsa (Ayna ve
Diferansiyel) yedekleme bir hatayla durur. Asla şifrelenmeden yazılmaz. Yedeği koruyan şey parola
ifadesidir, bu yüzden güçlü bir tane seçin, donanım anahtarı ve kurtarma arka kapısı yoktur. Yedek
oluştururken iki kez yazılır, böylece bir yazım hatası yedeği açmanızı engellemez.

**APK kuralı (önemli):**

- **APK her zaman sıkıştırılmış olarak saklanır**, yer kazanmak için asla ham değildir.
- **APK varsayılan olarak şifrelenmez**, çünkü bir uygulamanın APK'sı herkese açık
  içeriktir.
- APK şifreleme ve veri şifreleme **bağımsız geçişlerdir**. Veri şifrelemeyi açmak APK'yı
  **şifrelemez**. APK'nın da özellikle şifrelenmesini istiyorsanız, APK şifreleme geçişini
  açıkça etkinleştirin.

### 5.5 Doğrulama ve deneme çalışması

İki güvenlik seçeneği, bir yedeğe güvenmeden önce ona güvenmenize yardımcı olur:

- **Yedekten sonra doğrula**: yazdıktan sonra, VDBackup her veri arşivini yeniden karmalar ve manifeste karşı
  kontrol eder. Bu, **Tam** yedekler için **varsayılan olarak açıktır**. Bir dosya
  eşleşmezse, iş sessizce bozuk bir yedekle sizi bırakmak yerine açık bir hatayla
  başarısız olur.
- **Deneme çalışması (yalnızca tahmin)**: işi planlar ve üreteceği boyutları **hiçbir şey yazmadan** bildirir. Alan
  tahmin etmek veya gerçek işi çalıştırmadan önce öğe seçiminizi kontrol etmek için
  kullanın.

Bir Tam yedek bir **rclone** uzak birimine gittiğinde, VDBackup iki güvence daha ekler. Yüklenen kopyayı uzak
birimdeki orijinaline karşı yeniden kontrol eden son bir **checksum-verified** adımı çalıştırır
ve eşleşmezlerse (buluta bozuk bir kopya bırakmak yerine) işi başarısız kılar. Ve bir Tam
yüklemeden önce uzak birimin **boş alanını** kontrol eder ve yedek sığmayacaksa, uzak birimi
doldurup yarı yolda başarısız olmak yerine, açık bir **"not enough space"** hatasıyla erkenden
durur. (Uzak birim boş alanını bildirmiyorsa veya ortak bir sağlama toplamı türü
paylaşmıyorsa ilgili kontrol atlanır. Yedeklemenin kendisi yine de çalışır.)

### 5.6 Özel yedekler (mesajlar, arama günlüğü, Wi-Fi, Bluetooth, takvim, duvar kağıdı, DNS, sistem ayarları)

**Yedekler** sekmesindeki uygulama listelerinin altında, **Özel yedekler** tek bir
uygulamaya bağlı olmayan sistem genelindeki verileri kapsar. Kategorileri seçin ve
yedekleyin, uygulama yedekleriyle aynı SELinux/xattr koruması ve isteğe bağlı şifrelemeyle
arşivlenirler. Oradaki **Hedef** seçicisi, bunların nereye yazılacağını ve listede hangilerinin
gösterileceğini belirler: dahili depolama veya Hedefler sekmesinde eklediğiniz, örneğin SD karttaki bir
yerel klasör. Kartın takılı olması gerekir ve bulut hedefleri özel yedekler için kullanılamaz.
Kategoriler şunlardır:

| Kategori | Ne olduğu |
|----------|-----------|
| **Mesajlar (SMS/MMS)** | Metin mesajlarınız. |
| **RCS sohbet (Google Messages)** | Google Messages'tan RCS sohbetleriniz, ham kopya (aynı cihazda geri yüklenir) ve okunabilir bir dışa aktarma olarak. |
| **Kişiler ve arama kaydı** | Kişileriniz ve arama geçmişiniz. |
| **Wi-Fi ağları** | Kaydettiğiniz Wi-Fi ağları. |
| **Bluetooth** | Bluetooth eşleştirmeleriniz. |
| **Takvim** | Takvim provider'ı (uygulama ve veri). Ayrıca **taşınabilir bir `calendar.json`** da yazılır, böylece etkinlikleriniz modül olmadan bir PC'de okunabilir. |
| **Duvar kağıdı** | Ana ekran ve kilit ekranı duvar kağıdınız artı `wallpaper_info.xml`, ham görüntü olarak saklanır. |
| **DNS** | Özel DNS modunuz ve sunucunuz. |
| **Sistem ayarları** | Cihazın system, global ve secure ayarlarının tam dökümü. |

Mesajlar, arama günlüğü, kişiler ve takvim için ayrıca bir **taşınabilir kopya** (açılabilir JSON) da
yazılır, böylece modül olmadan bir PC'de okuyabileceğiniz, cihazlar arası bir kopyanız olur.

**Sistem ayarları katılımlıdır ve geri yüklemede cihaz ayarlarınızın üzerine yazar.** Tıpkı SSAID
gibi (bkz. [bölüm 10](#10-ssaid-cihaz-android_id)), **Sistem ayarları** kategorisi en hassas olanıdır: onu geri
yüklemek cihaz genelindeki ayarlarınızın üzerine yazar, bu yüzden onu kasıtlı olarak seçmediğiniz
sürece kapalıdır, önce onaylamanızı ister ve etkinlik günlüğüne yazılır.
Cihazın kendisine ait olanlar hiçbir zaman yazılmaz: kimlikleri, USB hata ayıklama, uygulama doğrulayıcı ve ilk kurulum durumu.

Bir özel yedeği geri yüklemek canlı sistem verisinin üzerine yazar ve yeniden başlatma gerektirir,
bu yüzden belirgin bir onayın arkasında kapı tutulur ve aynı cihaz ile ROM'da güvenilirdir. Geri
yüklemeler **idempotenttir**: ham kategoriler (mesajlar, kişiler, Wi-Fi, Bluetooth, takvim) verileri
birleştirmek yerine **değiştirerek** geri yüklenir, bu yüzden aynı yedeği iki kez geri yüklemek asla
yinelenenler oluşturmaz, ve DNS ile sistem ayarları yalnızca yeniden uygulanır.

### 5.7 Bağımsız klasör ve dosya yedekleri

Bazen bir uygulama olmayan sade bir klasörü veya dosyayı yedeklemek istersiniz: bir kamera klasörü,
bir belgeler dizini, tek bir veritabanı. VDBackup, paylaşılan depolamada, bir SD kartta veya USB sürücüsünde ya da `/data` altında
**herhangi bir mutlak yolu**, bir uygulama yedeğiyle aynı taşınabilir formatta yedekleyebilir: bir
`tar.zst` arşivi artı bir `manifest.json`, SHA-256 ile mühürlü, onu şifrelediğinizde bir RECOVERY
notuyla. Bu yol yedekleri ayrı tutulur, yedekler dizininizdeki bir `.paths` klasörünün altında.

- **Bir yol seçin ve yedekleyin.** Kaynak, izin verilen konumlardan birinin altında mutlak bir yol
  olmalıdır (`/storage/emulated`, `/data/media`, `/sdcard`, `/data` veya bağlı bir SD kart ya da USB
  sürücüsü). `..` ile dışarı çıkmaya çalışan yollar reddedilir. Daha sonra geri yüklenemeyecek bir
  yol da reddedilir: bir depolamanın kök dizininin tamamı veya `/data/adb` altındaki herhangi bir
  şey (bunun için [Sistem dosyaları](#58-sistem-dosyaları-dataadb) bölümünü kullanın).
- **Geri yükleme orijinal konuma geri yazar**, bu yüzden, herhangi bir geri yükleme gibi, yıkıcıdır
  ve bir şeyin üzerine yazmadan önce **onaylamanızı** ister.
- Uygulama yedekleri gibi, yol yedekleri ve geri yüklemeleri de canlı ilerlemeyle **ayrık** çalışır,
  seçtiğiniz sıkıştırmayı kullanır ve bir parola ifadesiyle şifrelenebilir.

### 5.8 Sistem dosyaları (`/data/adb`)

`/data/adb`, root yöneticinizin kurulu modülleri, verilerini ve yapılandırmalarını, yani root
ortamının kendisini sakladığı yerdir. VDBackup bunu tamamen veya kısmen yedekleyebilir, böylece
root kurulumunuzu bir silme işlemi veya bir ROM değişikliği boyunca taşıyabilirsiniz.

- **Tümü veya seçmeli.** `/data/adb`'nin tamamını yedekleyin ya da dosya ağacını açıp tam olarak
  istediğiniz klasörleri ve dosyaları seçin, yarısı işaretli bir klasör yalnızca işaretlediğiniz
  alt öğeleri içerir.
- **Her şey sizin elinizde kalır.** Ağaç tarafsızdır, VDBackup'ın kendi çalışma dosyaları dışında
  hiçbir şey önceden seçili veya gizli değildir, o dosyalar aksi halde yalnızca kendisini
  yedeklerdi. Sıkıştırma ve şifreleme, diğer herhangi bir yedekle aynı taşınabilir seçeneklerdir.
- **Geri yükleme root'u çalışır tutar.** Her dosya kendi özgün sahibi, grubu, modu ve SELinux
  bağlamıyla, teker teker, canlı ağacın üzerine geri yazılır (asla toptan bir silme değil), böylece
  `/data/adb` altındaki farklı bağlamlar korunur ve root yöneticiniz hâlâ önyükleme yapar.
- **Gelişmiş.** Bu, doğrudan root ortamına dokunur. Geri yükleme yıkıcıdır ve onaylamanızı ister,
  seçmeli bir geri yükleme yalnızca seçtiğiniz yolları geri yazar. Herhangi bir şeyin üzerine
  yazmadan önce VDBackup, tam olarak dokunacağı yolların, `/data/adb` dışında tutulan bir geri alma
  anlık görüntüsünü alır, böylece geri yükleme geri alınabilir ve o anlık görüntü alınamazsa geri
  yükleme kurtarılamaz biçimde üzerine yazmak yerine durur.
  Yedek şifreliyse geri alma anlık görüntüsü de aynı parola ifadesiyle şifrelenir.

### 5.9 Cihaza bağlı uygulama sırları (KeyStore)

Bazı uygulamalar en hassas verilerini, oturumları, token'ları, oturum anahtarlarını bir **Android KeyStore** anahtarının arkasında tutar, bazıları da Android'in kendi listesinde bir **hesap** bulundurur. İkisi de **uygulamanın veri klasörünün dışında** bulunur. **Şifreli bir yedek** ve bir **Anlık görüntü** bunları da taşır, geri yükleme ise yeniden başlatma olmadan yerine koyar. Ardından her anahtar, uygulamanın kendisinin kullanacağı şekilde bir kez denenir, böylece gördüğünüz sonuç varsayılmış değil, kanıtlanmıştır.

Bir geri yüklemenin geri getiremeyecekleri:

- **Başka bir cihazdaki anahtarlar.** Cihazın güvenli donanımının oluşturduğu bir anahtar yalnızca onu oluşturan cihazda çalışır. VDBackup çalışmayanları kaldırır, böylece uygulama yenilerini oluşturur, ve size **yeniden oturum açmanız gerekebileceğini** bildirir.
- **Ekran kilidine bağlı anahtarlar**, cihaz biçimlendirildikten sonra.
- **Şifrelenmemiş yedekler ve Aynalar.** Anahtarlar ve hesap parolaları asla açık metin olarak yazılmaz. Onları dahil etmek için şifrelemeyi açın.
- **Google'ın kendi hizmetleri.** Anahtarları ve hesapları cihazın kaydına aittir.

VDBackup, KeyStore'da sır tutan bir uygulamayı yedeğin ayrıntılarında bir **KeyStore sırları** rozetiyle işaretler. Anahtarları ve hesapları tüm yedeklerin ve geri yüklemelerin dışında bırakmak için Ayarlar'da **Uygulama oturumlarını kaydet (anahtarlar ve hesaplar)** seçeneğini kapatın.

Root'lanmış bir cihazda KeyStore arka ucu TEESimulator, TrickyStore veya OhMyKeymint gibi bir modül olabilir. **Bunlar arasında geçiş yapmak, bir öncekinin altında yapılan her anahtarı geçersiz kılar**, bu da sadece geri yüklediğinizi değil, KeyStore tabanlı sırları olan her uygulamanın oturumunu kapatır. Bu yedekten bu yana olduysa, geri yükleme bunu açıkça söyler. Bu oturumları bir silme veya ROM değişikliği boyunca korumak için, **bir arka uç sabitleyin ve onu değiştirmeyin**.

### 5.10 KeyStore kasası (gelişmiş)

Bölüm 5.9'un açıkladığı gibi, her uygulamanın anahtarları zaten kendi şifreli yedeğiyle taşınır. **KeyStore kasası** cihazın tüm keystore'unu tek seferde kaydeder. Anahtar materyalinin diskte olduğu bir **yazılım** KeyMint arka ucu (TEESimulator, OhMyKeymint veya TrickyStore gibi bir root modülü) için tasarlanmıştır. /data/adb ile birlikte gelişmiş bölümün altındadır.

- **Kasayı yedekleyin.** Cihazın keystore'unun (`/data/misc/keystore`) etkin arka ucun kendi kriptosuyla birlikte anlık görüntüsünü alır. Bu ham anahtar materyali olduğu için kasa seçtiğiniz bir parola ifadesiyle **her zaman şifrelidir**. Panel, kasanın neye bağlı olduğunu bilmeniz için **etkin arka ucu** gösterir.
- **Kasayı geri yükleyin.** Yalnızca kasanın oluşturulduğu **aynı arka uçta** çalışır. Arka uç değiştiyse VDBackup reddeder ve size söyler, çünkü anahtarların artık şifresi çözülemezdi. Geri yükleme **bir sonraki yeniden başlatmada uygulanır** (sistem keystore'u açmadan önce yerine takılır, böylece canlı veritabanı asla altından üzerine yazılmaz) ve mevcut keystore'un **önce anlık görüntüsü alınır**, böylece geri yükleme geri alınabilir. Arka ucun anahtar materyali de onunla birlikte geri döner. Arka ucun ayarları ve keybox'ınız şu anki gibi kalır.
- **Farklı bir ekran kilidi.** Cihazın keystore'u, ekran kilidinizin arkasındaki anahtarı da barındırır. O zamandan beri PIN'i, deseni veya parolayı değiştirdiyseniz ya da cihazı biçimlendirdiyseniz, her şeyi değiştirmek **sizi cihazın dışında bırakabilir**. VDBackup bunu iki kez denetler, siz istediğinizde ve önyüklemede yeniden. Bu durumda yalnızca yüklü uygulamaların anahtarlarını, hemen ve yeniden başlatma olmadan geri koyar. v1.31'den önce oluşturulan bir kasa hangi anahtarın hangi uygulamaya ait olduğunu belirtmez, bu yüzden reddedilir.
- **Otomatik koruma kopyaları.** Manuel bir kasa yedeği olmadan bile korunmanız için VDBackup, keystore'un önyüklemede otomatik olarak alınan (yalnızca değiştiğinde yenisi) küçük bir **bilinen-iyi anlık görüntü** halkası tutar. VDBackup dışında bir hata, örneğin KeyMint arka ucunu değiştirmek, uygulamalarınızın oturumunu kapatırsa, hatadan **önceki** koruma kopyasını tarihe göre geri yükleyin. Hafiftir (tekilleştirilmiş, son-N-tut). Kapatmak için `/data/adb/vdbackup/config.json` içinde `keystore_safeguard` değerini `false` yapın.

Bu, VDBackup'ın düzenlediği diğer hassas sistem dosyalarına zaten uyguladığı aynı güvenlik doktrinidir: `settings_ssaid.xml` ve `packages.xml`'in bayt-tam bir yedek kopyası herhangi bir değişiklikten **önce** yazılır ve saklanır, böylece o düzenlemeler de geri alınabilir.

### 5.11 Saklanan yedekleri bozulmaya karşı kontrol etme (bütünlük taraması)

Bir yedek ancak ihtiyaç duyduğunuzda hâlâ sağlamsa işe yarar. Ayarlar'daki **Yedekleri bozulmaya karşı
denetle**, saklanan yedeklerinizi VDBackup'ın her biri yazıldığında kaydettiği
sağlama toplamlarına karşı yeniden kontrol eder, böylece sessiz bozulma, bit
çürümesi veya kopyalama sırasında dolan bir disk, geri yüklemeyi denediğiniz anda değil şimdi
yakalanır. Dahili depolamadaki ve yerel hedeflerinizdeki uygulama, özel, klasör, /data/adb ve KeyStore
kasası yedeklerini kapsar. Aynalar buna dahil değildir.

Düz metin bir yedekte her veri arşivi **yeniden karmalanır** ve her APK hasara karşı sınanır. Şifreli bir
yedek parola ifadesi olmadan karmalanamaz, bu yüzden boş dosyalar, bu cihazda oluşturulduysa eksik veri
arşivleri de kontrol edilir. Tarama arka planda çalışır ve her zaman
biter, kaç yedeğin kontrol edildiğini, kaçının geçtiğini bildirir ve başarısız olanları eşleşmeyen
dosyayla birlikte listeler, böylece bozuk olanı silip yeniden yapabilirsiniz.

### 5.12 Özel verileri başka bir cihaza aktarma

Bir özel yedek (bölüm 5.6), örneğin bir SD kartla başka bir telefona taşıyabileceğiniz taşınabilir `sms`,
`calls` ve `calendar` yan dosyaları yazar. **İçe aktar (birleştir)**, bu yan dosyaları Android
sağlayıcıları aracılığıyla yeni cihazın mevcut mesajlarına, arama günlüğüne ve takvimine ekler, böylece
mesajlarınızı,
arama geçmişinizi ve etkinliklerinizi cihazlar arasında taşırsınız. İçe aktarma **eklemelidir**:
satırları değiştirmek yerine ekler, bu yüzden zaten sahip olduğunuz verilere karşı çalıştırmak
çoğaltmalar oluşturabilir, WebUI başlamadan önce bunu söyler. Metni bir satır sonu içeren bir satır
bu şekilde içe aktarılamaz, Android'in reddettiği bir satır da öyle. İkisi de atlanır ve sayılır, asla
sessizce bırakılmaz ve sonuç size her
kategoriden kaçının girdiğini ve kaçının atlandığını söyler. **Kişiler ve RCS**, cihazlar arası içe
aktarma tarafından **desteklenmez** (kişiler bağlı raw-contact ve data satırları gerektirir, RCS'nin
içe aktarma API'si yoktur) ve desteklenmeyen olarak bildirilir.

## 6. Bir yedeği geri yükleme

**Yedekler** sekmesini açın, istediğiniz yedeği seçin ve geri yüklemeyi başlatın. Geri
yükleme yıkıcı bir eylem olduğundan, VDBackup önce **onaylamanızı** ister ve eylemi yerel
bir denetim günlüğüne kaydeder.

Bir geri yükleme **sadıktır**: VDBackup uygulamanın mevcut durumunu siler ve yedeği
çıkarır, böylece uygulama o yedekte yakalanan **tam duruma** döndürülür (sahiplik,
modlar, SELinux bağlamları ve xattr dahil). Bu bir birleştirme değildir, yedeğin zaman
noktasına gerçek bir geri yüklemedir. Bir geri yükleme root olarak çalıştığından, VDBackup ayrıca
herhangi bir şey çıkarmadan önce her arşivi kontrol eder ve hedefinin dışına yazmaya çalışan
kurcalanmış bir arşivi reddeder, böylece değiştirilmiş bir yedek sisteminizin geri kalanının asla
üzerine yazamaz.

Yararlı geri yükleme seçenekleri:

- **Restore-test**: yedeği geçici bir hazırlık alanına çıkarır ve **canlı uygulamaya
  dokunmadan** doğrular. Bu, herhangi bir şeyin üzerine yazmadan önce bir yedeğin sağlam
  ve geri yüklenebilir olduğunu doğrulamanın güvenli yoludur. Test başarısız olursa açık
  bir hata alırsınız ve kurulu uygulamanız dokunulmadan bırakılır.
- **Kısmi geri yükleme**: yedeklenen öğelerin yalnızca bazılarını geri yükleyin. Örneğin,
  APK'yı yeniden kurmadan yalnızca uygulama verisini geri yükleyin veya büyük OBB/media
  olmadan kayıt dosyalarını geri yükleyin. Geri yükleme ekranında istediğiniz öğeleri
  seçin, en az biri işaretli olmalıdır. Bu, bir **Ayna** için de çalışır.
- **Anlık görüntü** ve **Ayna** yedekleri için, geri yükleme sırasıyla sürümlenmiş depodan
  veya yansıtılmış kopyadan çeker.
- **Kurulum kaynağı**: varsayılan olarak geri yüklenen bir uygulama, kurulum kaynağı
  olarak (sideload edilmiş görünmek yerine) **Play Store**'u bildirir ki çoğu uygulama ve
  uygulama denetimi bunu bekler. Bunu Ayarlar'da genel olarak veya geri yükleme başına
  kapatabilirsiniz ve kapalıyken orijinal kurulum kaynağı korunur. Gelişmiş, katılımlı bir
  **"Başlatan kaynağı da taklit et"** geçişi daha ileri gider ve ayrıca uygulamanın başlatan
  paketini ve paket kaynağını Play'den kurulmuş gibi gösterir, sistem paket veritabanını
  düzenler (önce yedeklenir) ve yeniden başlatmadan sonra geçerli olur.
- **Sistem uygulaması olarak geri yükle**: sistem uygulaması olan bir uygulama için, geri yükleme
  ekranında **Sistem uygulaması olarak geri yükle**'yi işaretleyin. VDBackup onu `/data`'ya kurmak
  yerine, yedeklenen APK'yı (ve splitlerini) `/system` altına bağlar, böylece sistem onu **sonraki
  yeniden başlatmada** gerçek bir sistem uygulaması olarak tanır ve verisi o zaman uygulanır. Bir yeniden
  başlatma gerekir ve şifrelenmiş bir yedeğin verisi o yeniden başlatmadan sonra elle geri yüklenir. Sistem
  olarak bağlanan herhangi bir uygulamada olduğu gibi, onu HMA-OSS ile ve bağlama yolunu SUSFS ile
  gizlemeyi düşünün.

**Toplu geri yükleme.** **Yedekler** sekmesinde, Uygulamalar sekmesinin toplu yedekleme için sahip
olduğu gibi bir **Seç** modu bulunur. **Seç**'i açın, istediğiniz yedekleri onay
kutularıyla işaretleyin ve hepsini tek seferde geri yükleyin. **Kaldırılan**, artık cihazda olmayan uygulamaların yedeklerini
işaretler. Tek bir seçenek iletişim
kutusu seçimin tamamını kapsar: üzerine yazma onayı, geri yükleme testi ve kurulum
kaynağı seçimi seçtiğiniz her yedeğe uygulanır, ve bunlar art arda geri yüklenir. Bazıları başarısız olursa sonuç onları adlandırır.
Her uygulama, seçilen en yeni yedeğinden bir kez geri yüklenir.

**Bir yedeği silme.** Bir yedeğin ayrıntılarını (veya bir uygulamanın geçmişini) açın ve
**Sil**'i kullanın, onaylamanız istenir ve silme işlemi etkinlik günlüğüne yazılır.
Ayrıca uygulama başına kaç yedek tutulacağını da sınırlayabilirsiniz (saklama), böylece
dahili depolamadaki eskiler otomatik olarak
budanır.

**Kurulu bir uygulamayı sistem uygulaması olarak bağlama.** Bir uygulamanın yedek
geçmişinden, **Sistem olarak bağla**, uygulamanın APK'sını bir VDBackup overlay alt-modülüne
hazırlar, böylece root yöneticisi onu `/system/app`'ten (veya `/system/priv-app`'ten)
sunar, gerçek `/system` bölümüne asla dokunulmaz. Ayrıcalıklı bir uygulama ayrıca privapp-permissions izin listesini otomatik olarak
yazar, böylece ayrıcalıklı izinleri, bunları zorunlu kılan ROM'larda verilir. KernelSU'da **NoMount** ile canlı
olarak uygulanır, aksi takdirde yeniden başlatmadan sonra uygulanır. Bu asla NoMount'un
kurulu olmasına bağlı değildir. Yedekler sekmesindeki **Bağlı sistem uygulamaları** listesi bu şekilde
bağlanan her uygulamayı gösterir, birini ayırmanıza izin verir ve her birinin **HMA-OSS**'ta gerçekten
gizli olup olmadığını denetler. Bir bağlamadan sonra VDBackup, eklediğiniz bir sistem uygulamasının
root'u açığa vurmaması için uygulamayı **HMA-OSS** ile ve bağlama yolunu **SUSFS** ile gizlemenizi önerir.

**Kurulu bir uygulamanın kurulum kaynağını ayarlama veya temizleme.** Bir uygulamanın yedek
geçmişinden, **Kurulum kaynağı**, sistemin şu anda uygulamayı kuran olarak neyi kaydettiğini gösteren
bir iletişim kutusu açar ve uygulama bir ele veren işaretse sizi uyarır: hâlâ bir mağaza yükleyicisi
taşıyan bir sistem uygulaması, ki hiçbir gerçek sistem uygulamasında bu yoktur. Kaynağı
**temizleyebilir** (böylece gerçek bir sistem uygulaması gibi görünür) veya **Play Store'a
ayarlayabilirsiniz** (böylece mağazadan kurulmuş gibi görünür). Sistem paket veritabanı önce
yedeklenir ve değişiklik yeniden başlatmadan sonra geçerli olur. Kaynağı temizlemek, bir uygulamayı
sistem uygulaması olarak bağlamanın doğal devamıdır.

## 7. Hedefler: yerel ve uzak

Varsayılan olarak, yedekler **yerel** depolamaya, `/sdcard/VDBackup` içine yazılır.
Ayrıca **Hedefler** sekmesinde uzak hedefler de ekleyebilirsiniz. Yerel bir hedef için,
**Gözat** bir klasör seçici açar, böylece yolu yazmak yerine bir alt klasör seçebilirsiniz.
Seçici her depolama birimine bir kısayol gösterir, böylece dahili depolamaya ya da
çıkarılabilir bir **SD karta veya USB sürücüye** yedekleme yapabilirsiniz. Kart şifreli değildir, bu yüzden VDBackup onun için yedek şifrelemesini açmanızı
hatırlatır. İlk kilit açmadan önce okunabilen `/data/adb` gibi sistem yolları reddedilir. Bir **uzak** hedef için (bir bulut veya rclone uzak birimi), isteğe bağlı **yol / alt klasör** alanı, yedeklerin tutulacağı, uzak birimdeki bir alt klasördür, örneğin `Backups/Phone`, kökü yerine. Kökü kullanmak için boş bırakın. Her uygulama yine de içeride kendi klasörünü alır.

Uzak taşıma, paketlenmiş araçlar tarafından ele alınır:

- **rclone**: çok çeşitli uzak birimlerin merkezi: **SFTP, SMB, WebDAV, FTP, S3,
  Google Drive** ve 70'ten fazla başka hizmet.
- **rsync**: yerel depolamadaki bir **Aynayı** eşitlenmiş hâlde tutar.
- **restic**: şifrelenmiş, yineleme giderilmiş **Anlık görüntü** depoları (yerel veya uzak).
- **Telegram**: yedekleme için kendi Telegram hesabınız (sınırsız dış depolama). **Telegram** hedefini seçin, bir kez giriş yapın (telefon -> kod -> varsa iki faktörlü parola) ve yedekler özel bir kanala yüklenir. **Yedekler** sekmesindeki **Telegram'dan geri yükle**, bir yedeği bu cihaza geri çeker, orada herhangi bir yerel yedek gibi geri yüklenir. **Aynı cihazda** geri yükleme güvenilir durumdur (oturum o cihazda kalır).

**Bir bulut uzak birimi oluşturma (SSH gerekmez).** **Hedefler** sekmesinde, **rclone**
hedef türünü seçin ve **Bulut uzak birimi ekle**'yi kullanın. **Herhangi bir rclone arka ucunu**
bağlayabilirsiniz: açılır menü popüler olanları sunar (**Google Drive, Dropbox, OneDrive,
Box, pCloud, Mega, Backblaze B2, S3, SFTP, WebDAV, FTP, SMB**), ayrıca başka herhangi bir
arka uç türünü ve onun `key=value` parametrelerini yazdığınız bir **Özel (gelişmiş)**
seçeneği vardır. Alanları doldurun (örneğin host/user/password veya S3 anahtarları) ve
kaydedin. Sizi bir tarayıcıyla oturum açtıran sağlayıcılar için (Google Drive, Dropbox,
OneDrive, Box, pCloud) **Tarayıcıda yetkilendir** düğmesini kullanın: sizi telefonun kendi
tarayıcısı üzerinden oturum açtırır ve token'ı otomatik olarak yakalar, böylece **PC
gerekmez** (token'ı elle yapıştırmak hâlâ bir yedek olarak çalışır). Uzak birim daha sonra
hedefin uzak birim listesinde görünür. Parolalar gizlenmiş olarak saklanır, asla açık metin
olarak değil. Uzak birimlerinizi aynı yerden listeleyebilir ve silebilirsiniz.

İki kural uzak kullanımı güvende tutar:

- **Kimlik bilgileri şifreli depolamada kalır.** Android'in yeniden başlatmadan sonraki ilk kilit açmaya
  kadar kilitli tuttuğu `/data/misc_ce/0/vdbackup` altında, yalnızca root'un erişebildiği dosyalarda
  tutulurlar. Bir restic deposunun adresi içine yazılan oturum bilgileri istisnadır: hedefle birlikte
  `/data/adb/vdbackup` altında kaydedilirler.
- **Kullanmadan önce doğrulayın.** Gerçek bir yedeği ona yönlendirmeden önce bir hedefin
  çalıştığını doğrulamak için **Hedefler** sekmesindeki hedef testini kullanın.

**Ağ politikası (Wi-Fi vs mobil veri).** Ayarlar'da, "Bulut aktarımları şu bağlantıyla", bulut
aktarımlarının hangi bağlantıyı kullanabileceğini kısıtlamanıza izin verir: **Wi-Fi ve
mobil veri** (varsayılan), **Yalnızca Wi-Fi**, **Yalnızca mobil veri** veya tüm bulut aktarımlarını
durduran **Kapalı (ağ yok)**.
Kısıtladığınızda, manuel veya zamanlanmış, yükleme veya geri yükleme olsun, her bulut aktarımı
önce etkin bağlantıyı kontrol eder ve yanlış olanda çalışmayı reddeder, böylece yalnızca
Wi-Fi politikası asla mobil veri harcamaz. Yerel yedekler asla etkilenmez.

**Yerel bir kopya tutun ya da yalnızca uzağa gidin.** Bir yedek, VDBackup'ın kendi başına listeleyip geri çekebileceği bir uzak birime (Telegram ya da bir rclone uzak birimi) gittiğinde, **varsayılan olarak yalnızca uzaktır**: yedek yüklenir ve bu cihazda hiçbir şey tutulmaz, bu da yerden tasarruf sağlar ve yerel bir iz bırakmaz. SD kart gibi başka bir yerel klasöre gönderilen bir yedek de yalnızca orada tutulur. Eşlikçi üzerinden Google Drive da her zaman yerel bir kopya tutar. Kopyayı anında yerel geri yükleme için cihazda da tutmak üzere Ayarlar'da **"Bir yedek bir hedefe giderken yerel bir kopya tut"** seçeneğini açın. Her iki durumda da bir uzak yedeği, **Yedekler** sekmesindeki **Bulut uzak biriminden geri yükle** ile geri alabilirsiniz, bu, uzak yedeklerinizi listeler ve seçtiğinizi geri çeker.

**Birden fazlası ve düzenleme.** **Bulut uzak biriminden geri yükle** ve **Telegram'dan geri
yükle** içinde birkaç yedeği işaretleyip birlikte geri yükleyebilir veya silebilirsiniz. Klasör
ve `/data/adb` yedekleri de orada listelenir: birini indirin, sonra kendi bölümünden geri
yükleyin. Anlık görüntüler boyutlarını gösterir ve silinebilir, bu da depodaki alanlarını boşaltır.
Hedeflerin, bulut uzaklarının ve zamanlamaların bir **Düzenle** düğmesi vardır. Boş bırakılan
parola olduğu gibi kalır.

**Google Drive.** Google Drive'a ulaşmanın iki yolu vardır:

1. **rclone aracılığıyla**: Drive'ı başka herhangi bir hedef gibi bir rclone uzak birimi olarak
   ekleyin, ekstra uygulama gerekmez. rclone, tüm kullanıcılarının paylaştığı Google erişimini
   sonlandırıyor, bu yüzden kendi **istemci kimliğinizi** oluşturun (ücretsiz, [adımlar burada](https://rclone.org/drive/#making-your-own-client-id)) ve
   gizli anahtarıyla birlikte uzak birim formuna girin. Ardından **Tarayıcıda yetkilendir** düğmesine dokunun
   ya da bir bilgisayarda `rclone authorize "drive" ID SECRET` çalıştırıp yazdırdığı token'ı yapıştırın. İstemci
   kimliği olmadan, hâlâ çalıştığı sürece paylaşılan erişim kullanılır.
2. **İsteğe bağlı eşlik eden uygulama aracılığıyla**: Google oturum açmasını ve Drive
   yüklemesini ele alan küçük, katılımlı bir eşlik eden uygulama. **Yalnızca açıkça
   Google Drive eşlik eden hedefi seçtiğinizde** kurulur, asla varsayılan olarak değil ve
   artık kullanmadığınızda onu diğer uygulamalar gibi kaldırabilirsiniz. Tek seferlik Google onay ekranı, WebUI
   dışında gerçekleşen tek adımdır. Eşlik eden uygulama kuruluyken, VDBackup, varlığının
   root'u veya kilitsiz bir önyükleyiciyi açığa çıkarmaması için onu **her zaman [HMA-OSS](https://github.com/frknkrc44/HMA-OSS)
   ile gizlemenizi** hatırlatır ve sizin için [HMA-OSS](https://github.com/frknkrc44/HMA-OSS) listesine eklemeyi teklif eder. VDBackup ayrıca, yerel yedekleriniz olduğunda, aynı nedenle yedek klasörünü (/sdcard/VDBackup) SUSFS ile gizlemenizi hatırlatır.

### 7.1 Ayarlarınızı yedekleme

VDBackup kurulumunuzun kendisi, yani hedefler, zamanlamalar, hazır ayarlar ve kayıtlı kimlik bilgileri, tek bir dosyaya yazılabilir ve başka bir cihaza taşınabilir veya temiz kurulumdan sonra geri yüklenebilir. **Ayarlar**'da, **Ayar yedeği** altında:

- **Ayarları dışa aktar**, `VDBackup/.export` içine veya orada seçtiğiniz, SD kart gibi bir yerel hedefe şifreli bir dosya yazar. Dosya uzak birim parolalarınızı içerdiği için her zaman bir parola ifadesi ister.
- **Ayarları içe aktar**, böyle bir dosyayı geri okur ve bu cihazla birleştirir. Aynı ada sahip girdiler içe aktarılanlarla değiştirilir, geri kalan her şey korunur: diğer bulut uzak birimleriniz, hazır ayarlarınız ve hariç tutulan uygulamalarınız ile bu cihazda alınan yedekleri açan anahtar.
- **Kayıtlı kimlik bilgilerini sil**, kayıtlı tüm oturum bilgilerini tek adımda kaldırır: uzak birim parolaları, varsayılan parola ifadeleri, bulut uzak birimleri, Telegram oturumu ve cihaz şifreleme anahtarı. Hedefleriniz, zamanlamalarınız ve yedekleriniz yerinde kalır.

Telegram oturumu dosyaya dahil değildir, bu yüzden yeni cihazda yeniden oturum açın.

Yine Ayarlar'daki **Sıfırla / baştan başla**, hangisini işaretlerseniz bu modülün kendi ayarlarını, yerel
yedeklerini veya ikisini birden siler. Geri alınamaz. Ayarları sıfırlamak, bu cihazda kayıtlı bulut oturumlarını da kaldırır. Bulutta saklananlara asla dokunulmaz.

## 8. Zamanlama ve saklama

VDBackup, yedekleri, ve geri yüklemeleri, bir zamanlamaya göre otomatik olarak
çalıştırabilir. Zamanlayıcıda şu şekilde bir iş tanımlarsınız:

- bir **hedef**: tek bir uygulama, bir uygulama kümesi veya yüklediğiniz **tüm uygulamalar** (sistem uygulamaları dahil değildir, hariç tutulan uygulamalar atlanır) ve kullanılacak öğeler/mod,
- **yedeklenecek kullanıcılar**: birden fazla kullanıcısı olan bir cihazda, belirli kullanıcıları veya **Tüm kullanıcılar** seçeneğini seçin (bu, sonradan eklenen bir kullanıcıyı da kapsar, örneğin bir iş profili) ve iş o zaman kullanıcı başına bir yedek çalıştırır,
- bir **eylem**: **Yedekle** (varsayılan) veya **En sonu geri yükle**, bu, her hedef
  uygulamanın dahili depolamadaki en son yedeğini geri yükler,
- bir hedef,
- bir **cron benzeri zamanlama**: saatlik, günlük veya haftalık, seçtiğiniz bir saatte
  (HH:MM),
- bir **saklama** ayarı: her uygulamanın en son **N yedeğini tut**, daha eskiler otomatik olarak
  budanır (yalnızca dahili depolamada, aşağıya bakın),
- isteğe bağlı **çalıştırma koşulları**: yalnızca **Wi-Fi'de**, yalnızca **şarj olurken**,
  yalnızca bir **minimum pil düzeyinde** veya üzerinde ve yalnızca seçilen **hafta günlerinde**.

Zamanlanmış işler, modüldeki açılış zamanlı bir sinyalle tetiklenir: bir iş vadesi
geldiğinde çalışır, iki kez tetiklenmemesi için son çalıştırma zamanını kaydeder ve eski
yedekleri budamak için saklamayı uygular. Her şey arka planda root olarak çalıştığından,
zamanlanmış yedekler WebUI'nin açık olmasına ihtiyaç duymaz.

**Saklama neyi kapsar.** Son-N-tut kuralı `/sdcard/VDBackup` içindeki yedeklerde çalışır. Yalnızca
bir SD kartta, bir bulut uzak biriminde veya Telegram'da bulunan yedekler budanmaz, bu yüzden
oradaki eskileri WebUI'den kendiniz silin ya da Ayarlar'da **"Son N tanesini tut" kuralını
bulutlara ve anlık görüntülere de uygula** seçeneğini açın. O zaman eskiler orada da silinir ve
yalnızca bu cihazın v1.31'den itibaren gönderdikleri sayılır. Sabitlenmiş yedekler ve bir
Diferansiyelin hâlâ ihtiyaç duyduğu Tam yedek her zaman korunur. Elle başlattığınız yedekler
yalnızca **"Son N tanesini tut" kuralını manuel yedeklere de uygula** seçeneğini açarsanız
budanır.

**Klasörler ve `/data/adb`.** Bir görev, uygulamalar yerine bir veya daha fazla klasörü ya da
`/data/adb` dizinini yedekleyebilir. Keep-N o zaman her klasörün veya `/data/adb` dizininin
kopyalarını sayar. Elle başlattığınız klasör yedeği de aynı anda birkaç klasör alabilir.

**Çalıştırma koşulları (kapılar).** Zamanlanmış bir iş, çalışması için sağlanması gereken
koşullar taşıyabilir: yalnızca Wi-Fi, yalnızca şarj, bir minimum pil düzeyi ve belirli hafta
günleri. Bir işin vadesi geldiğinde ama bir koşul karşılanmadığında, iş **atlanır ve sonraki
kontrolde yeniden denenir**. Zamanlaması ilerlemez, böylece koşul sağlanır sağlanmaz çalışır.
Yerleşik bir termal güvenlik kontrolü de cihaz çok sıcakken zamanlanmış bir işi atlar. Böyle her
atlama etkinlik günlüğüne kaydedilir.

**Zamanlanmış geri yükleme her çalıştırmada üzerine yazar.** Bir **En sonu geri yükle** işi,
her tetiklendiğinde her hedef uygulamanın en son yedeğini yeniden geri yükler ve geri
yükleme yıkıcıdır: her çalıştırmada **uygulamanın mevcut verilerinin üzerine** en son
yedekle **yazar**. Bu, kasıtlı ve isteğe bağlıdır, yalnızca hedefleri en son yedeklerinde
tutmak istediğinizde bunu seçin.

**Kurulum/güncellemede otomatik yedekleme.** Ayarlar'da **otomatik yedeklemeyi**
açabilirsiniz: aynı arka plan sinyali, yeni kurulan veya güncellenen uygulamaları fark
eder ve bunları sizin için yedekler (keep-N saklamayla). İlk çalıştırma yalnızca neyin
kurulu olduğunu kaydeder, böylece onu etkinleştirmek asla tüm cihazınızı bir kerede
yedeklemez.

**Hariç tutulan uygulamalar (engelleme listesi).** Yine Ayarlar'da, otomatik olarak veya
bir zamanlamayla asla yedeklenmesini istemediğiniz uygulamaları hariç tutabilirsiniz, aynı anda
birkaçını ekleyebilirsiniz (çoklu seçim) ve hariç tutulan uygulamalar her ikisi tarafından da atlanır.

**Yedek ön ayarları.** Yine Ayarlar'da, adlandırılmış ön ayarlar, dahil edilecek öğe kümeleri, yalnızca APK veya APK + OBB gibi, kaydedip yedek penceresinde birini seçerek öğe seçimlerini tek seferde doldurabilirsiniz.

**Uygulama başına yedek öğeleri.** Yine Ayarlar'da, toplu, otomatik ve zamanlanmış yedeklerde her uygulamanın tam olarak hangi öğeleri yedekleyeceğini seçebilirsiniz, örneğin yalnızca APK veya APK + OBB. Tek bir elle yedekte, uygulamanın kümesinden başlayarak yine o anda seçebilirsiniz. Burada ayarlamadığınız uygulamalar her şeyi yedekler.

**Uygulama etiketleri.** Serbest etiketler vermek için Ayarlar'da (Uygulama başına öğeler ve etiketler) bir uygulamaya dokunun, örneğin games veya work. Ardından etiketleriniz, uygulama listesinin üstünde dokununca açılıp kapanan çipler olarak görünür: içlerinden herhangi birini taşıyan uygulamaları göstermek için bir veya daha fazlasına dokunun ve grubun tamamını tek seferde yedekleyin. Buna Uygulamalar sekmesinden de ulaşabilirsiniz: bir uygulamaya dokunun, sonra Öğeler ve etiketler. Aynı yerde, uygulama için serbest metinli bir **Not** da bulunur.

**Etkinlik günlüğü.** **Zamanlama** sekmesinde, yerel denetim izini, yedekler, geri
yüklemeler, silmeler, zamanlanmış ve otomatik çalıştırmalar ve budamalar, en yeni önce
gösteren, tam bir ekranı (anında) açan bir **Etkinlik günlüğünü görüntüle** düğmesi vardır. Bir **Günlükleri dışa aktar**
eylemi, bir geri bildirim veya hata raporuna ekleyebileceğiniz bir günlük dosyasını (yedekler klasörü
altına) kaydeder.

## 9. Neo-Backup ve Android-DataBackup'ı içe aktarma

Neo-Backup veya Android-DataBackup'tan geliyorsanız, baştan başlamak zorunda değilsiniz.
**Yedekler** sekmesinden mevcut yedeklerinizi **içe aktarabilirsiniz**:

1. VDBackup'ı mevcut Neo-Backup veya Android-DataBackup yedek konumunuza yönlendirin
   (import-scan orada bulduğunu listeler).
2. Hangi yedekleri içe aktaracağınızı seçin.
3. İçe aktarmayı başlatın. Diğer uzun işlemler gibi, canlı ilerlemeyle ayrık çalışır.

**Parola şifreli Neo-Backup yedekleri desteklenir.** Neo-Backup'ın AES-256 şifreli
yedekleri içe aktarılabilir, gerektiğinde **parola istenir** ve parola yalnızca
şifre çözmek için kullanılır, asla komut satırında saklanmaz.

## 10. SSAID (cihaz ANDROID_ID)

SSAID, uygulama başına `ANDROID_ID`'dir, bazı uygulamaların okuduğu cihaz düzeyinde bir
tanımlayıcı. VDBackup onu yedekleyip geri yükleyebilir, ancak bu, dokunduğu en hassas
şeydir, bu yüzden ekstra özenle ele alınır:

- **İSTEĞE BAĞLIDIR ve varsayılan olarak KAPALIDIR.** VDBackup, o iş için açıkça
  açmadıkça SSAID'yi **asla** yakalamaz veya geri yüklemez. WebUI, SSAID'nin göründüğü
  her yerde (yedekleme ve geri yükleme) açıkça işaretlenmiş, vurgulanmış bir
  "İsteğe bağlı" uyarısı gösterir ve siz katılana kadar kapalı kalır.
- **Geri yüklemede yalnızca yeniden başlatmadan sonra uygulanır.** Android ayarlar
  sağlayıcısı bu değerleri önbelleğe alır, bu nedenle geri yüklenen bir SSAID yalnızca
  cihazı yeniden başlattıktan sonra etkili olur.
  Geri yüklenen uygulamayı açmadan önce yeniden başlatın: daha önce açılırsa yeni bir kimlikle kaydolur.
- **Önceki değer her zaman önce yedeklenir.** Herhangi bir SSAID'nin üzerine yazmadan
  önce, VDBackup canlı `settings_ssaid.xml`'i bayt bayt zaman damgalı bir yedeğe kopyalar
  (bu asla otomatik silinmez). O güvenlik kopyası yapılamazsa, üzerine yazma gerçekleşmez.
  Geri almak için, o kaydedilmiş dosyayı geri yükleyin ve yeniden başlatın.

**Öneri:** özellikle ihtiyacınız olduğunu bilmiyorsanız (örneğin, kendini cihaz kimliğine
anahtarlayan ve kasıtlı olarak taşıdığınız belirli bir uygulama) SSAID'yi kapalı
bırakın. Sıradan uygulama ve veri yedekleri için ona ihtiyacınız yoktur.

## 11. Taşınabilirlik: yedekleri bir PC'de açma

Yedekleriniz **bu modüle kilitli değildir** ve **asla donanıma bağlı değildir**. Her şey
standart formatlar kullanır, bu nedenle bir yedeği VDBackup kurulu olmadan Windows, macOS
veya Linux'ta açabilirsiniz.

Bir Tam yedek klasörü bir `manifest.json` (her dosyayı, uygulama sürümünü ve orijinal
sahip/bağlamı tanımlayan gerçeğin kaynağı), `*.apk.zst` olarak APK'lar ve `<item>.tar.zst`
(veya `.tar.gz`, `.tar.lz4` ya da sıkıştırmasız düz `.tar`) olarak veri arşivleri içerir, şifrelendiğinde isteğe bağlı
olarak sonda bir `.age` ile.

Birini bir PC'de açmak için, kısaca:

- **Şifre çöz** (yalnızca dosya `.age` ile bitiyorsa) standart `age` aracı ve parola ifadenizle.
- **Sıkıştırmayı aç ve çıkar**: `.tar.zst`'yi `zstd` sonra `tar` ile, `.tar.gz`'yi
  doğrudan `tar` ile, `.tar.lz4`'ü `lz4` aracıyla (`lz4 -d`) sonra `tar` ile. Bir APK, yalnızca
  zstd ile sıkıştırılmış bir APK'dır, bu nedenle `base.apk.zst`'yi sıkıştırmadan açmak size
  kurulabilir normal bir `base.apk` verir.
- **Diferansiyel** yedekler, oluşturuldukları Tam yedeğe ihtiyaç duyar, bu yedek `manifest.json` içindeki
  `base` alanında belirtilir. Önce Tam yedeği, ardından üzerine diferansiyeli, ikisini de GNU tar ve
  `--listed-incremental=/dev/null` ile çıkarın. Bu seçenek olmadan, Tam yedekten bu yana silinen dosyalar
  geri gelir.
- **Telegram** yedekleri tek bir `<package>__<date>_<version>.vdb.tar` olarak iner. `tar` ile çıkarın,
  normal yedek klasörünü elde edersiniz.
- **Anlık görüntü** depoları standart `restic` aracı ve depo parolasıyla açılır.

Her şifrelenmiş yedek, Windows, macOS ve Linux için tam kopyala-yapıştır komutlarını
içeren bir **RECOVERY** notuyla gelir. Tam, adım adım kit için
[`../module/etc/RECOVERY.md`](RECOVERY.md) dosyasına bakın.

SELinux bağlamları, uid/gid ve modların tar içinde saklandığını ve yalnızca Android'de
geri yüklediğinizde düzgün bir şekilde yeniden uygulandığını unutmayın, bir PC'de yine
de tüm dosyalarınızı alırsınız, yalnızca Android'e özgü sahiplik zorunlu kılınmadan.

## 12. VDBackup'ı bir YZ asistanından yönetme

VDBackup, yalnızca insanlara değil, YZ asistanlarına ve ajanlarına dostane olacak şekilde
inşa edilmiştir. WebUI, küçük bir JSON API'nin yalnızca bir istemcisidir, bir ajan,
modülün **her** eylemini aynı API üzerinden başsız olarak yönetebilir (her komut tek bir
JSON nesnesi döndürür, uzun işlemler ayrık çalışır ve ilerlemelerini yoklarsınız ve aynı
güvenlik korkulukları uygulanır, SSAID katılımlı kalır, değiştiren eylemler onaylı ve
denetlenmiş kalır).

Bir asistanın yedeklerinizi ve geri yüklemelerinizi sizin için çalıştırmasını
istiyorsanız, onu tam kontrol yüzeyini belgeleyen [`AI-AGENTS.md`](AI-AGENTS.md)'ye
yönlendirin: komut sözleşmesi, argümanları ve dönüş değeri olan her fiil ve bir ajanın
uyması gereken güvenlik kuralları.

## 13. Sorun giderme ve SSS

**Günlükler nerede?** Modül durum dizini altında, `/data/adb/vdbackup/logs/`. Çalışan bir
işlemin canlı ilerlemesi `progress-<opid>.json`'dadır ve değiştiren eylemlerin (restore,
delete, import, SSAID değişiklikleri) **denetim izi** `audit.jsonl`'dedir.

**Bir yedek/geri yükleme takılmış gibi görünüyor veya WebUI'yi kapattım.** İşlemler ayrık
çalışır, bu nedenle WebUI'yi kapatmak onları durdurmaz. WebUI'yi yeniden açın, çalışan
herhangi bir işleme yeniden eklenir ve mevcut ilerlemeyi gösterir.

**Bir `ERR_...` mesajı aldım.** Hatalar açık bir kodla bildirilir. Birkaç yaygın olanı:
- `ERR_VERIFY`, yazılan bir arşiv manifest hash'iyle eşleşmedi (doğrulama kötü bir yedeği
  yakaladı). Yedeği yeniden çalıştırın.
- `ERR_RESTORE_TEST`, bir geri yükleme testi başarısız oldu, yedek temiz bir şekilde
  çıkarılmadı/doğrulanmadı ve canlı uygulamanız dokunulmadan bırakıldı.
- `ERR_UNSAFE_ARCHIVE`, bir arşiv, hedef dizininin dışına yazmaya çalıştığı için reddedildi (mutlak
  veya `..` yolları). Bu sizi kurcalanmış bir yedekten korur, hiçbir şey yazılmadı.
- `ERR_QUOTA`, bir bulut uzak biriminde bir Tam yükleme için yeterli boş alan yoktu, yedek,
  hiçbir şey yüklenmeden önce durduruldu.
- `ERR_CRYPTO_PASS`, şifreleme açık ama parola ifadesi verilmemiş veya kayıtlı değil ya da verilen
  parola ifadesi yanlış.
- `ERR_DEST_AUTH`, hedef oturum açmayı reddetti. SD kart veya USB sürücüsü için takılı olduğunu
  kontrol edin.
- `ERR_DEST_UNREACH` veya `ERR_DEST_TIMEOUT`, hedefe ulaşılamadı ya da yanıt vermesi çok uzun sürdü.
  Ağı ve adresi kontrol edin.
- `ERR_DEST_DENIED` veya `ERR_DEST_PATH`, oturum açılabiliyor ama o klasör kullanılamıyor: izin yok
  veya klasör mevcut değil.
- `ERR_RESTORE_SPACE`, geri yüklemek için yeterli boş alan yok. Bu en başta denetlenir, bu yüzden
  hiçbir şey değiştirilmedi.
- `ERR_NO_ITEMS`, yedekte seçtiğiniz öğelerin hiçbiri yok.
- `ERR_MIRROR_ENC`, bir Ayna şifrelenemez. Şifreli bir yedek için Tam veya Anlık görüntü kullanın.
- `ERR_DEST_EXISTS` veya `ERR_REMOTE_EXISTS`, bu ad zaten başka bir hedef veya uzak birim tarafından
  kullanılıyor.
- `WARN_SNAPSHOT_PARTIAL`, anlık görüntü, okunamayan bazı dosyalar olmadan kaydedildi.
- `ERR_CANCELLED`, işlemi iptal ettiniz.
- `ERR_WORKER_DIED`, işlem bitemeden durdu, çoğunlukla cihazın belleği azaldığı için. Yeniden
  çalıştırın.

**Uzak hedefim başarısız oluyor.** Kimlik bilgilerini ve bağlantıyı doğrulamak için
**Hedefler** sekmesindeki hedef **testini** kullanın. Yalnızca bulut hedeflerinin ağa
ihtiyaç duyduğunu unutmayın, yerel yedekleme/geri yükleme tamamen çevrimdışıdır.

**Bunlardan herhangi biri eve telefon eder mi veya çalışma zamanında indirir mi?** Modül, sizin veya
yedekleriniz hakkında kimseye hiçbir şey bildirmez. Ayarladığınız bulut hedefleri dışında ağı iki şey için
kullanır. Modül güncellemelerini denetler ve kurar, otomatik kurulum **Güncellemeler** sekmesinden
kapatılabilir. Yalnızca **lite** çeşidinde, onayınızdan sonra `rclone` ve `restic`'i bir kez indirir.

**Yedeğim farklı bir telefonda geri yüklenir mi?** Evet, yedekler taşınabilirdir ve
cihaz donanımına bağlı değildir. (SSAID, tek cihaza özgü istisnadır ve katılımlı ve
yeniden başlatmada uygulanır, bkz. [bölüm 10](#10-ssaid-cihaz-android_id).)

**Şifrelenmiş yedeğim açılmıyor, parola ifadesini kaybettim.** Tasarım gereği kurtarma arka
kapısı yoktur, yedeği koruyan şey parola ifadesidir. Onu güvende tutun.

## 14. Kaldırma

VDBackup'ı diğer modüller gibi KernelSU / APatch / Magisk yöneticinizden kaldırın. Kaldırma **kurulumunuzu korur** ve yalnızca geçici durumu siler, böylece sonradan yeniden kurmak yapılandırmanızı, hedeflerinizi ve zamanlamalarınızı geri alır. Yedeklerinizi `/sdcard/VDBackup` (standart biçimler, modül olmadan bir PC'de açılabilir), yapılandırmanızı `/data/adb/vdbackup` ve kayıtlı kimlik bilgilerinizi, rclone.conf ve age anahtarını kimlik bilgisiyle şifreli `/data/misc_ce/0/vdbackup` (ilk kilit açmaya kadar kilitli) içinde tutar. Bunlardan herhangi birini de kaldırmak için, kaldırmadan sonra o dizini elle silin.

<!-- doc-footer -->

---

> _Bu belgeler Claude (Anthropic) ile oluşturulmuş olup VD171 tarafından yürütülmektedir. Düzeltmeler ve iyileştirmeler memnuniyetle karşılanır, bkz. [CONTRIBUTING.md](CONTRIBUTING.md)._
