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

> **Languages:** [English](../FILE-STRUCTURE.md) · [العربية](../ar/FILE-STRUCTURE.md) · [Čeština](../cs/FILE-STRUCTURE.md) · [Deutsch](../de/FILE-STRUCTURE.md) · [Español](../es/FILE-STRUCTURE.md) · [فارسی](../fa/FILE-STRUCTURE.md) · [Français](../fr/FILE-STRUCTURE.md) · हिन्दी · [Bahasa Indonesia](../id/FILE-STRUCTURE.md) · [Italiano](../it/FILE-STRUCTURE.md) · [日本語](../ja/FILE-STRUCTURE.md) · [한국어](../ko/FILE-STRUCTURE.md) · [Nederlands](../nl/FILE-STRUCTURE.md) · [Polski](../pl/FILE-STRUCTURE.md) · [Português](../pt/FILE-STRUCTURE.md) · [Русский](../ru/FILE-STRUCTURE.md) · [Svenska](../sv/FILE-STRUCTURE.md) · [ไทย](../th/FILE-STRUCTURE.md) · [Türkçe](../tr/FILE-STRUCTURE.md) · [Українська](../uk/FILE-STRUCTURE.md) · [Tiếng Việt](../vi/FILE-STRUCTURE.md) · [中文](../zh/FILE-STRUCTURE.md)

---

# फ़ाइल संरचना

repository का एक commented map, ताकि आप जानें कि कहाँ से शुरू करना है।

```
VD-Backup/
├── module/                         # फ़्लैश करने योग्य मॉड्यूल (यही zip की रूट है)
│   ├── module.prop                 # id, नाम, संस्करण (v1.29, v1.29.1...), versionCode, लेखक
│   ├── customize.sh                # इंस्टॉल: गार्ड, कॉन्फ़िग सीड करना, अनुमतियाँ सेट करना
│   ├── service.sh                  # बूट हुक: बूट का इंतज़ार करता है, शेड्यूलर शुरू करता है
│   ├── post-fs-data.sh             # शुरुआती बूट हुक: तैयार रखी गई KeyStore वॉल्ट पुनर्स्थापना लागू करता है (+ SSAID)
│   ├── uninstall.sh                # उपयोगकर्ता डेटा रखता है, केवल क्षणिक स्थिति हटाता है
│   ├── sepolicy.rule               # SELinux नियम (अभी किसी की ज़रूरत नहीं)
│   ├── update.json                 # इन-ऐप अपडेटर मैनिफ़ेस्ट
│   ├── update-*.json               # वही मैनिफ़ेस्ट, हर संस्करण के लिए एक
│   ├── vdlu/                       # VDLiveUpdate इंजन, उसकी डिफ़ॉल्ट कॉन्फ़िग और हस्ताक्षर सत्यापक
│   ├── .vd/sha256-gate.sh          # फ़्लैश के समय भेजी गई फ़ाइलों की अखंडता जाँच
│   ├── scripts/                    # shell बैकएंड (डिस्पैचर + अलग किया गया इंजन)
│   │   ├── common.sh               # साझा बैकएंड SSOT, helper + worker द्वारा सोर्स किया जाता है
│   │   ├── helper.sh               # WebUI कमांड डिस्पैचर (verb -> JSON)
│   │   ├── login.sh                # ऐप की KeyStore कुंजियाँ और खाते, वॉल्ट के लिए स्क्रीन लॉक की जाँच
│   │   └── worker.sh               # अलग किया गया बैकअप/रिस्टोर इंजन (UI बंद होने पर भी चलता रहता है)
│   ├── META-INF/.../update-binary  # मानक इंस्टॉलर स्टब (Magisk/KernelSU/APatch)
│   ├── bin/<abi>/                  # प्रति-ABI स्टैटिक बाइनरी (tar, zstd, rclone, ...)
│   │   ├── arm64-v8a/  armeabi-v7a/  x86/  x86_64/
│   ├── etc/                        # notify.sh, curl-ca.sh, authorize-landing.html (OAuth), RECOVERY.md, vdbackup_helper.dex, companion.apk
│   └── webroot/                    # WebUI
│       ├── index.html              # लेआउट (टैब: ऐप्स, बैकअप, गंतव्य, सेटिंग्स, शेड्यूल, अपडेट, परिचय)
│       ├── ns.js                   # WebUI namespace prime (सबसे पहले लोड होता है)
│       ├── boot.js                 # <head> में anti-FOUC थीम/स्केल prime
│       ├── shell.js                # साझा shell: थीम, इंटरफ़ेस स्केल, एक्सेंट, भाषा लेबल
│       ├── scripts.js              # ऐप लॉजिक + root ब्रिज (execCommand/helper)
│       ├── i18n.js                 # अनुवाद इंजन (I18N.t / apply / init / set)
│       ├── cs-dropdown.js          # थीम वाले कस्टम ड्रॉपडाउन (साझा कंपोनेंट)
│       ├── cs-dropdown.css         # थीम वाले कस्टम ड्रॉपडाउन, स्टाइल
│       ├── vdlu.js                 # VDLiveUpdate WebUI पैनल (इंक्रीमेंटल सेल्फ-अपडेट)
│       ├── vdlu.css                # VDLiveUpdate पैनल की स्टाइल
│       ├── vdlu-i18n/              # VDLiveUpdate पैनल के अनुवाद, प्रति भाषा
│       ├── theme.css               # साझा थीम tokens + 3 स्थितियाँ (लाइट / डार्क / auto) + स्केल
│       ├── fonts.css               # सेल्फ-होस्टेड Poppins + Roboto Mono @font-face
│       ├── styles.css              # VDBackup-विशिष्ट स्टाइल (पैलेट + theme.css से body बेस)
│       ├── config.json             # WebUI मैनिफ़ेस्ट (शीर्षक, आइकन, सख्त CSP)
│       ├── assets/                 # logo-icon.svg, logo-wordmark.svg, logo-wordmark.png
│       ├── fonts/                  # Poppins + Roboto Mono woff2
│       └── lang/                   # en.js (fallback) + en.json + 21 और <code>.json
├── companion/                      # वैकल्पिक Google Drive साथी ऐप (Gradle/Kotlin)
├── dex/                            # फ़्रेमवर्क हेल्पर का स्रोत (Java) + बिल्ड स्क्रिप्ट
├── README.md + README.<code>.md    # अंग्रेज़ी + 21 मानक भाषाएँ
├── CHANGELOG.md                    # केवल अंग्रेज़ी
├── CONTRIBUTING.md                 # योगदान कैसे करें
├── CODE_OF_CONDUCT.md              # योगदानकर्ता आचार संहिता
├── SECURITY.md                     # सुरक्षा नीति + रिपोर्ट कैसे करें
├── LICENSE                         # GNU AGPL-3.0-or-later
├── NOTICE.md                       # तृतीय-पक्ष सूचनाएँ
├── module.yaml                     # मॉड्यूल कैटलॉग मेटाडेटा
├── docs/                           # सभी सार्वजनिक दस्तावेज़ (नीचे विस्तृत)
├── tools/screenshots/              # dev harness: WebUI को रेंडर करता है -> docs/screenshots (पैकेज में शामिल नहीं)
└── .github/
    ├── workflows/ci.yml            # हर push और PR पर build/sanity
    ├── workflows/VD-Backup.yml     # मैनुअल रिलीज़ (workflow_dispatch)
    ├── workflows/bin-refresh.yml   # साप्ताहिक जाँच: कोई बंडल किया गया टूल बदलने पर पैच रिलीज़
    ├── workflows/wiki-sync.yml     # docs/ को विकी में मिरर करता है
    ├── workflows/refresh-release-notes.yml  # किसी रिलीज़ के नोट्स फिर से प्रकाशित करना (bot, कोई रीबिल्ड नहीं)
    ├── bin-versions.lock           # पिछले बिल्ड के बंडल किए गए टूल के संस्करण
    ├── scripts/version.sh          # संस्करण बंप (v1.29 -> v1.30 ...) + update.json
    ├── scripts/build_bin.sh        # प्रति-ABI स्टैटिक बाइनरी बनाना
    ├── scripts/package-variants.sh # रिलीज़ के छह zip पैकेज करता है
    ├── scripts/gen_wiki.sh         # docs/ से विकी पेज बनाता है
    ├── scripts/provenance-check.sh # रिलीज़ से पहले बाइनरी मैनिफ़ेस्ट जाँचता है
    ├── scripts/*-lint.sh           # CI द्वारा चलाए जाने वाले गार्ड (एक्सेसिबिलिटी, वर्कफ़्लो, स्टेजिंग)
    ├── scripts/release-notes-body.sh  # रिलीज़ बॉडी: changelog + @Priv8_VD बैनर
    ├── ISSUE_TEMPLATE/             # बग / फ़ीचर टेम्पलेट
    └── PULL_REQUEST_TEMPLATE.md
```

## कहाँ से शुरू करें

- **WebUI/UX या translations:** `module/webroot/` (और `lang/`)।
- **Backup/restore logic:** `module/scripts/helper.sh` और `module/scripts/worker.sh`।
- **Packaging/CI:** `.github/`।

## दस्तावेज़ (docs/)

```
docs/                               # सभी सार्वजनिक दस्तावेज़ीकरण
├── USER-GUIDE.md                   # अंतिम-उपयोगकर्ता गाइड
├── ARCHITECTURE.md                 # VDBackup आंतरिक रूप से कैसे काम करता है
├── FILE-STRUCTURE.md               # यह फ़ाइल
├── BINARIES.md                     # बंडल की गई बाइनरी: मूल, संस्करण, sha256
├── AI-AGENTS.md                    # repo पर काम कर रहे AI एजेंट्स के लिए नोट्स
├── <code>/                         # 21 अनुवाद (ar cs de es fa fr hi id it ja ko nl pl pt ru sv th tr uk vi zh)
│   ├── USER-GUIDE.md  ARCHITECTURE.md  FILE-STRUCTURE.md  BINARIES.md  AI-AGENTS.md
│   ├── SECURITY.md  CODE_OF_CONDUCT.md  CONTRIBUTING.md
│   └── RECOVERY.md  bug_report.md  feature_request.md  PULL_REQUEST_TEMPLATE.md
├── _tree-comments/                 # इस ट्री की अनूदित टिप्पणियाँ, प्रति भाषा
└── screenshots/<code>/             # जनरेट किए गए WebUI स्क्रीनशॉट, प्रति भाषा
```

<!-- doc-footer -->

---

> _यह दस्तावेज़ Claude (Anthropic) से तैयार किया गया है और इसे VD171 द्वारा अनुरक्षित किया जाता है। सुधार और संशोधन का स्वागत है, देखें [CONTRIBUTING.md](CONTRIBUTING.md)।_
