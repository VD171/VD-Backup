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

> **Languages:** [English](../../SECURITY.md) · [العربية](../ar/SECURITY.md) · [Čeština](../cs/SECURITY.md) · [Deutsch](../de/SECURITY.md) · [Español](../es/SECURITY.md) · [فارسی](../fa/SECURITY.md) · [Français](../fr/SECURITY.md) · [हिन्दी](../hi/SECURITY.md) · [Bahasa Indonesia](../id/SECURITY.md) · [Italiano](../it/SECURITY.md) · [日本語](../ja/SECURITY.md) · [한국어](../ko/SECURITY.md) · [Nederlands](../nl/SECURITY.md) · [Polski](../pl/SECURITY.md) · [Português](../pt/SECURITY.md) · [Русский](../ru/SECURITY.md) · [Svenska](../sv/SECURITY.md) · [ไทย](../th/SECURITY.md) · Türkçe · [Українська](../uk/SECURITY.md) · [Tiếng Việt](../vi/SECURITY.md) · [中文](../zh/SECURITY.md)

---

# Güvenlik Politikası

VDBackup root olarak çalışır ve verilerinizi ve (isteğe bağlı olarak) kimlik
bilgilerinizi ve şifreleme parola ifadelerinizi işler. Güvenliği ciddiye alıyoruz.

## Bir güvenlik açığını bildirme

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

Açık bir açıklama ve mümkünse yeniden üretme adımlarını ekleyin. Elimizden geldiğince
çabuk yanıt vereceğiz ve isterseniz size atıfta bulunacağız.

## Kapsam notları

- Kayıtlı kimlik bilgileri ve parola ifadeleri, Android'in şifrelediği depolamada yalnızca root'un erişebildiği
  dosyalardır. Yedekler asla cihaza bağlı donanım anahtarlarına bağlanmaz (böylece taşınabilir kalırlar),
  bu da şifreli bir yedeği parola ifadesinin koruduğu anlamına gelir. Güçlü bir parola ifadesi seçin.
- Bu kimlik bilgileri, yeniden başlatmadan sonraki ilk kilit açmaya kadar kilitli kalan kimlik bilgisiyle şifreli depolamada (`/data/misc_ce`) bulunur, bu nedenle `/data/adb`'nin aksine o açılmadan önce asla okunamaz. Bir modül güncellemesi eski kopyaları oraya kalıcı olarak taşır (orijinali silmeden önce her birini doğrular) ve yeniden kurulumlar arasında kalıcıdır. Tek bir istisna vardır: bir restic deposunun adresi içine yazılan oturum bilgileri, o hedefle birlikte `/data/adb` altında saklanır, bu yüzden böyle bir bilgiye ihtiyaç duyan depoyu buna göre koruyun.
- Yerel bir yedek hedefi de beklemede şifreli kalmalıdır: yalnızca dahili ve çıkarılabilir kullanıcı depolaması izinlidir, asla `/data/adb`, `/data/system` ya da ilk kilit açmadan önce okunabilen başka yollar ve asla bir `..` geçişi. Çıkarılabilir SD/USB beklemede hiç şifreli değildir, bu yüzden bunun için yedek şifrelemesini açmanız konusunda uyarılırsınız (engellenmezsiniz).
- İsteğe bağlı Google Drive yardımcı uygulaması, root'u veya kilidi açılmış bir
  önyükleyiciyi ifşa etmemesi için her zaman [HMA-OSS](https://github.com/frknkrc44/HMA-OSS) ile gizlenmelidir.
- Geri yükleme root olarak çalışır, bu yüzden her arşiv çıkarılmadan ve yerine geçtiği veri silinmeden
  önce denetlenir: içeriği hedefinin dışını gösteren bir arşiv (mutlak bir yol veya bir `..`
  bileşeni) reddedilir.
- Her önceden derlenmiş ikili dosya ve kütüphane, tam sürümü, adresi ve SHA-256 değeri kaydedilmiş olarak
  herkese açık bir üst kaynağa kadar izlenebilir ve manifest cihazda birlikte gelir, böylece paketlenmiş
  yük denetlenebilir. Bkz. [BINARIES.md](BINARIES.md).

<!-- doc-footer -->

---

> _Bu belgeler Claude (Anthropic) ile oluşturulmuş olup VD171 tarafından yürütülmektedir. Düzeltmeler ve iyileştirmeler memnuniyetle karşılanır, bkz. [CONTRIBUTING.md](CONTRIBUTING.md)._
