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

> **Languages:** [English](../FILE-STRUCTURE.md) · [العربية](../ar/FILE-STRUCTURE.md) · [Čeština](../cs/FILE-STRUCTURE.md) · [Deutsch](../de/FILE-STRUCTURE.md) · [Español](../es/FILE-STRUCTURE.md) · [فارسی](../fa/FILE-STRUCTURE.md) · [Français](../fr/FILE-STRUCTURE.md) · [हिन्दी](../hi/FILE-STRUCTURE.md) · [Bahasa Indonesia](../id/FILE-STRUCTURE.md) · [Italiano](../it/FILE-STRUCTURE.md) · [日本語](../ja/FILE-STRUCTURE.md) · [한국어](../ko/FILE-STRUCTURE.md) · [Nederlands](../nl/FILE-STRUCTURE.md) · [Polski](../pl/FILE-STRUCTURE.md) · [Português](../pt/FILE-STRUCTURE.md) · [Русский](../ru/FILE-STRUCTURE.md) · [Svenska](../sv/FILE-STRUCTURE.md) · [ไทย](../th/FILE-STRUCTURE.md) · Türkçe · [Українська](../uk/FILE-STRUCTURE.md) · [Tiếng Việt](../vi/FILE-STRUCTURE.md) · [中文](../zh/FILE-STRUCTURE.md)

---

# Dosya yapısı

Nereden başlayacağınızı bilmeniz için deponun yorumlu bir haritası.

```
VD-Backup/
├── module/                         # flash'lanabilir modül (bu, zip kökünün TA KENDİSİdir)
│   ├── module.prop                 # id, ad, sürüm (v1.29, v1.29.1...), versionCode, yazar
│   ├── customize.sh                # kurulum: korumalar, başlangıç config, izinleri ayarla
│   ├── service.sh                  # boot kancası: boot'u bekler, zamanlayıcıyı başlatır
│   ├── post-fs-data.sh             # erken önyükleme hook'u: hazırlanmış KeyStore kasası geri yüklemesini uygular (+ SSAID)
│   ├── uninstall.sh                # kullanıcı verisini korur, yalnızca geçici durumu kaldırır
│   ├── sepolicy.rule               # SELinux kuralları (henüz gerekmiyor)
│   ├── update.json                 # uygulama içi güncelleyici manifestosu
│   ├── update-*.json               # aynı manifest, her sürüm çeşidi için bir tane
│   ├── vdlu/                       # VDLiveUpdate motoru, varsayılan yapılandırması ve imza doğrulayıcısı
│   ├── .vd/sha256-gate.sh          # gönderilen dosyaların flash sırasındaki bütünlük denetimi
│   ├── scripts/                    # shell arka ucu (dağıtıcı + ayrık motor)
│   │   ├── common.sh               # paylaşılan arka uç SSOT, helper + worker tarafından source edilir
│   │   ├── helper.sh               # WebUI komut dağıtıcısı (verb -> JSON)
│   │   ├── login.sh                # bir uygulamanın KeyStore anahtarları ve hesapları, kasa için ekran kilidi denetimi
│   │   └── worker.sh               # ayrık yedekleme/geri yükleme motoru (UI kapansa da sürer)
│   ├── META-INF/.../update-binary  # standart yükleyici taslağı (Magisk/KernelSU/APatch)
│   ├── bin/<abi>/                  # ABI başına statik ikililer (tar, zstd, rclone, ...)
│   │   ├── arm64-v8a/  armeabi-v7a/  x86/  x86_64/
│   ├── etc/                        # notify.sh, curl-ca.sh, authorize-landing.html (OAuth), RECOVERY.md, vdbackup_helper.dex, companion.apk
│   └── webroot/                    # WebUI
│       ├── index.html              # düzen (sekmeler: Uygulamalar, Yedekler, Hedefler, Ayarlar, Zamanlama, Güncellemeler, Hakkında)
│       ├── ns.js                   # WebUI ad alanı önyüklemesi (ilk yüklenir)
│       ├── boot.js                 # <head> içinde anti-FOUC tema/ölçek önyüklemesi
│       ├── shell.js                # paylaşılan kabuk: tema, arayüz ölçeği, vurgu, dil etiketi
│       ├── scripts.js              # uygulama mantığı + root köprüsü (execCommand/helper)
│       ├── i18n.js                 # çeviri motoru (I18N.t / apply / init / set)
│       ├── cs-dropdown.js          # temalı özel açılır menüler (paylaşılan bileşen)
│       ├── cs-dropdown.css         # temalı özel açılır menüler, stiller
│       ├── vdlu.js                 # VDLiveUpdate WebUI paneli (artımlı kendini güncelleme)
│       ├── vdlu.css                # VDLiveUpdate panel stilleri
│       ├── vdlu-i18n/              # VDLiveUpdate panel çevirileri, dile göre
│       ├── theme.css               # paylaşılan tema token'ları + 3 durum (açık / koyu / otomatik) + ölçek
│       ├── fonts.css               # kendi sunucusunda barındırılan Poppins + Roboto Mono @font-face
│       ├── styles.css              # VDBackup'a özgü stiller (palet + theme.css'ten body tabanı)
│       ├── config.json             # WebUI manifesti (başlık, simge, katı CSP)
│       ├── assets/                 # logo-icon.svg, logo-wordmark.svg, logo-wordmark.png
│       ├── fonts/                  # Poppins + Roboto Mono woff2
│       └── lang/                   # en.js (yedek) + en.json + 21 adet daha <code>.json
├── companion/                      # isteğe bağlı Google Drive eşlikçi uygulaması (Gradle/Kotlin)
├── dex/                            # framework yardımcısının kaynağı (Java) + derleme betiği
├── README.md + README.<code>.md    # İngilizce + 21 standart dil
├── CHANGELOG.md                    # yalnızca İngilizce
├── CONTRIBUTING.md                 # nasıl katkı sağlanır
├── CODE_OF_CONDUCT.md              # katkıda bulunan davranış kuralları
├── SECURITY.md                     # güvenlik politikası + nasıl bildirilir
├── LICENSE                         # GNU AGPL-3.0-or-later
├── NOTICE.md                       # üçüncü taraf bildirimleri
├── module.yaml                     # modül kataloğu üst verisi
├── docs/                           # tüm genel belgeler (aşağıda genişletildi)
├── tools/screenshots/              # geliştirici aracı: WebUI'yi -> docs/screenshots olarak render eder (pakete girmez)
└── .github/
    ├── workflows/ci.yml            # her push ve PR'da derleme/sağlık kontrolü
    ├── workflows/VD-Backup.yml     # manuel yayın (workflow_dispatch)
    ├── workflows/bin-refresh.yml   # haftalık denetim: paketlenmiş bir araç değiştiyse yama sürümü
    ├── workflows/wiki-sync.yml     # docs/ klasörünü wiki'ye yansıtır
    ├── workflows/refresh-release-notes.yml  # bir yayının notlarını yeniden yayımlar (bot, yeniden derleme yok)
    ├── bin-versions.lock           # son derlemedeki paketlenmiş araçların sürümleri
    ├── scripts/version.sh          # sürüm yükseltme (v1.29 -> v1.30 ...) + update.json
    ├── scripts/build_bin.sh        # ABI başına statik ikilileri derle
    ├── scripts/package-variants.sh # altı sürüm zip'ini paketler
    ├── scripts/gen_wiki.sh         # wiki sayfalarını docs/ klasöründen oluşturur
    ├── scripts/provenance-check.sh # sürümden önce ikili manifestini denetler
    ├── scripts/*-lint.sh           # CI'nin çalıştırdığı denetimler (erişilebilirlik, workflows, staging)
    ├── scripts/release-notes-body.sh  # yayın gövdesi: changelog + @Priv8_VD afişi
    ├── ISSUE_TEMPLATE/             # bug / feature şablonları
    └── PULL_REQUEST_TEMPLATE.md
```

## Nereden başlamalı

- **WebUI/UX veya çeviriler:** `module/webroot/` (ve `lang/`).
- **Yedekleme/geri yükleme mantığı:** `module/scripts/helper.sh` ve `module/scripts/worker.sh`.
- **Paketleme/CI:** `.github/`.

## Belgeler (docs/)

```
docs/                               # tüm genel belgeler
├── USER-GUIDE.md                   # son kullanıcı kılavuzu
├── ARCHITECTURE.md                 # VDBackup'ın içeride nasıl çalıştığı
├── FILE-STRUCTURE.md               # bu dosya
├── BINARIES.md                     # paket içi ikililer: köken, sürüm, sha256
├── AI-AGENTS.md                    # repoda çalışan yapay zeka ajanları için notlar
├── <code>/                         # 21 çeviri (ar cs de es fa fr hi id it ja ko nl pl pt ru sv th tr uk vi zh)
│   ├── USER-GUIDE.md  ARCHITECTURE.md  FILE-STRUCTURE.md  BINARIES.md  AI-AGENTS.md
│   ├── SECURITY.md  CODE_OF_CONDUCT.md  CONTRIBUTING.md
│   └── RECOVERY.md  bug_report.md  feature_request.md  PULL_REQUEST_TEMPLATE.md
├── _tree-comments/                 # bu ağacın çevrilmiş yorumları, dil başına
└── screenshots/<code>/             # oluşturulan WebUI ekran görüntüleri, dile göre
```

<!-- doc-footer -->

---

> _Bu belgeler Claude (Anthropic) ile oluşturulmuş olup VD171 tarafından yürütülmektedir. Düzeltmeler ve iyileştirmeler memnuniyetle karşılanır, bkz. [CONTRIBUTING.md](CONTRIBUTING.md)._
