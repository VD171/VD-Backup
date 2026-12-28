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

> **Languages:** [English](../../module/etc/RECOVERY.md) · [العربية](../ar/RECOVERY.md) · [Čeština](../cs/RECOVERY.md) · [Deutsch](../de/RECOVERY.md) · [Español](../es/RECOVERY.md) · [فارسی](../fa/RECOVERY.md) · [Français](../fr/RECOVERY.md) · [हिन्दी](../hi/RECOVERY.md) · [Bahasa Indonesia](../id/RECOVERY.md) · [Italiano](../it/RECOVERY.md) · [日本語](../ja/RECOVERY.md) · [한국어](../ko/RECOVERY.md) · [Nederlands](../nl/RECOVERY.md) · [Polski](../pl/RECOVERY.md) · [Português](../pt/RECOVERY.md) · [Русский](../ru/RECOVERY.md) · [Svenska](../sv/RECOVERY.md) · [ไทย](../th/RECOVERY.md) · Türkçe · [Українська](../uk/RECOVERY.md) · [Tiếng Việt](../vi/RECOVERY.md) · [中文](../zh/RECOVERY.md)

---

# VDBackup, bir yedeği bir PC'de kurtarma (Windows / macOS / Linux)

VDBackup yedekleriniz **standart biçimler** kullanır, dolayısıyla onları bu modül olmadan
her yerde açabilirsiniz. Bir yedek klasörü bir `manifest.json`, APK'ları (`*.apk.zst`) ve
veri arşivlerini (`<item>.tar.zst`, `.tar.gz`, `.tar.lz4` veya düz `.tar`) içerir, isteğe bağlı olarak
sonunda bir `.age` ile şifrelenmiş. Özel, klasör ve `/data/adb` yedekleri de aynı türden klasörlerdir,
arşivleri içlerindekilere göre adlandırılır.

**Veri şifrelenmişse** üst veri de şifrelenir, dolayısıyla yalnızca dosyalara sahip olan birine
hiçbiri sızmaz. Klasör o zaman ayrıca `manifest.full.age` (tam manifesto) ve iki küçük
`stub.*.age` dosyası tutar. Bu durumda `manifest.json` yalnızca küçük, hassas olmayan bir
işaretçidir ve gerçek ayrıntılar `manifest.full.age` içindedir. Taşınabilir olan her şey (veri
arşivleri ve `manifest.full.age`) yalnızca **parola ifadenizle** şifresi çözülür, bkz. adım 1.
`stub.dev.age` / `stub.pass.age` dosyaları yalnızca modülün cihaz üzerindeki listeleme
önbelleğidir. Bir PC'de bunları yok sayabilirsiniz.

## İhtiyaç duyabileceğiniz araçlar

- **zstd**: https://github.com/facebook/zstd/releases  (macOS: `brew install zstd`, Linux: `apt install zstd`)
- **age** (yalnızca `.age` dosyaları için): https://github.com/FiloSottile/age/releases
- `tar`, macOS, Linux ve modern Windows 10/11'de yerleşiktir.
- `gzip` her yerde yerleşiktir, `.tar.gz` için fazladan hiçbir şeye ihtiyacınız yoktur.
- **lz4** (yalnızca `.tar.lz4` için): https://github.com/lz4/lz4/releases
- **GNU tar** (yalnızca Diferansiyel bir yedek için, macOS: `brew install gnu-tar`, ardından `gtar` kullanın).
- **restic** (yalnızca Anlık görüntü yedeği için): https://github.com/restic/restic/releases

## 1. Şifre çözme (yalnızca dosya `.age` ile bitiyorsa)

Parola ifadesi (taşınabilir yol, yalnızca parola ifadenizle herhangi bir PC'de çalışır):

```
age -d -o data.tar.zst  data.tar.zst.age      # age will prompt for the passphrase
```

Her `*.age` dosyası için aynısını yapın (APK'lar ve veri arşivleri). Yedek şifrelenmişse, tam
manifestoyu okumak için `manifest.full.age` dosyasının şifresini aynı şekilde çözün:

```
age -d -o manifest.json  manifest.full.age    # the full, readable manifest
```

## 2. Sıkıştırmayı aç + çıkar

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

`.tar` (sıkıştırma kapalı):

```
tar -xf data.tar
```

APK'lar yalnızca zstd-sıkıştırılmış APK (ZIP) dosyalarıdır:

```
zstd -d base.apk.zst            # -> base.apk  (normal, kurulabilir bir APK)
```

## 3. Diferansiyel yedekler

Bir Diferansiyel yedek, yalnızca oluşturulduğu Tam yedekten bu yana değişenleri tutar. Önce Tam yedeği,
ardından üzerine Diferansiyeli, aynı klasöre ve GNU tar ile çıkarın. Aşağıdaki seçenek, tar'ın silmeleri
de uygulamasını sağlar:

```
tar --listed-incremental=/dev/null -xf full/data.tar
tar --listed-incremental=/dev/null -xf differential/data.tar
```

## 4. Klasör olmayan yedekler

- **Telegram:** her yedek tek bir `.vdb.tar` dosyasıdır. `tar -xf` ile çıkarın, yukarıda anlatılan
  klasörü elde edersiniz.
- **Anlık görüntü (restic):** deponun içindekileri listeleyin, ardından birini id'siyle geri yükleyin:

```
restic -r <repository> snapshots --tag vdbackup
restic -r <repository> restore <id> --target restored
```

- **Ayna:** olduğu gibi kopyalanmış düz dosyalar. Yalnızca APK'lar sıkıştırılır (`*.apk.zst`).
- **Ayar dışa aktarımı:** `vdbackup-config-<date>.tar.zst.age`, 1. ve 2. adımlarla açılır. Kayıtlı kimlik
  bilgilerinizi içerir, bu yüzden ona bir parola gibi davranın.

## Notlar

- Çıkarılan dosyalar göreli yollarını korur, SELinux bağlamı, uid/gid ve modlar tar'ın
  içindedir (ve yalnızca Android'de geri yüklediğinizde düzgün bir şekilde yeniden uygulanır).
- `manifest.json`, her dosyanın tam olarak ne olduğunu, uygulama sürümünü ve orijinal
  sahibi/bağlamı açıklar. Doğruluk kaynağıdır. Şifrelenmiş bir yedek için tam manifesto
  `manifest.full.age` dosyasıdır (adım 1'deki gibi şifresini çözün) ve düz metin `manifest.json`
  yalnızca küçük bir işaretçidir ve hassas veri taşımaz.
- Buradaki hiçbir şey belirli bir cihaza bağlı değildir: aynı parola ifadesi herhangi
  bir makinede çalışır.

<!-- doc-footer -->

---

> _Bu belgeler Claude (Anthropic) ile oluşturulmuş olup VD171 tarafından yürütülmektedir. Düzeltmeler ve iyileştirmeler memnuniyetle karşılanır, bkz. [CONTRIBUTING.md](CONTRIBUTING.md)._
