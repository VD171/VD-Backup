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

> **Languages:** [English](../../module/etc/RECOVERY.md) · [العربية](../ar/RECOVERY.md) · [Čeština](../cs/RECOVERY.md) · [Deutsch](../de/RECOVERY.md) · [Español](../es/RECOVERY.md) · [فارسی](../fa/RECOVERY.md) · [Français](../fr/RECOVERY.md) · हिन्दी · [Bahasa Indonesia](../id/RECOVERY.md) · [Italiano](../it/RECOVERY.md) · [日本語](../ja/RECOVERY.md) · [한국어](../ko/RECOVERY.md) · [Nederlands](../nl/RECOVERY.md) · [Polski](../pl/RECOVERY.md) · [Português](../pt/RECOVERY.md) · [Русский](../ru/RECOVERY.md) · [Svenska](../sv/RECOVERY.md) · [ไทย](../th/RECOVERY.md) · [Türkçe](../tr/RECOVERY.md) · [Українська](../uk/RECOVERY.md) · [Tiếng Việt](../vi/RECOVERY.md) · [中文](../zh/RECOVERY.md)

---

# VDBackup, एक PC पर एक backup recover करें (Windows / macOS / Linux)

आपके VDBackup backups **standard formats** का उपयोग करते हैं, इसलिए आप उन्हें कहीं भी, इस
मॉड्यूल के बिना खोल सकते हैं। एक backup folder में एक `manifest.json`, APKs (`*.apk.zst`) और
data archives (`<item>.tar.zst`, `.tar.gz`, `.tar.lz4` या सादा `.tar`) होते हैं, वैकल्पिक रूप से
एक trailing `.age` के साथ encrypted। Special, folder और `/data/adb` backups भी इसी तरह के folder
हैं, जिनके archives का नाम उनकी सामग्री पर रखा जाता है।

**अगर data encrypted है**, तो metadata भी encrypted होता है, इसलिए किसी ऐसे व्यक्ति को जिसके पास केवल
files हैं, इसमें से कुछ भी leak नहीं होता। तब folder में `manifest.full.age` (पूरा manifest) और दो छोटी
`stub.*.age` files भी होती हैं। उस स्थिति में `manifest.json` केवल एक छोटा non-sensitive marker है, और असली
details `manifest.full.age` में हैं। सब कुछ portable (data archives और `manifest.full.age`) केवल आपके
**passphrase** से decrypt होता है, step 1 देखें। `stub.dev.age` / `stub.pass.age` files केवल मॉड्यूल की
on-device listing cache हैं। आप उन्हें PC पर अनदेखा कर सकते हैं।

## उपकरण जिनकी आपको जरूरत पड़ सकती है

- **zstd**: https://github.com/facebook/zstd/releases  (macOS: `brew install zstd`, Linux: `apt install zstd`)
- **age** (केवल `.age` files के लिए): https://github.com/FiloSottile/age/releases
- `tar` macOS, Linux और आधुनिक Windows 10/11 में built-in है।
- `gzip` हर जगह built in है, `.tar.gz` के लिए आपको कुछ अतिरिक्त की जरूरत नहीं।
- **lz4** (केवल `.tar.lz4` के लिए): https://github.com/lz4/lz4/releases
- **GNU tar** (केवल Differential backup के लिए, macOS: `brew install gnu-tar`, फिर `gtar` का उपयोग करें)।
- **restic** (केवल Snapshot backup के लिए): https://github.com/restic/restic/releases

## 1. डिक्रिप्ट करें (केवल अगर फ़ाइल `.age` में समाप्त होती है)

Passphrase (portable तरीका, केवल आपके passphrase से किसी भी PC पर काम करता है):

```
age -d -o data.tar.zst  data.tar.zst.age      # age will prompt for the passphrase
```

प्रत्येक `*.age` file के लिए यही करें (APKs और data archives)। अगर backup encrypted है, तो पूरा manifest
पढ़ने के लिए `manifest.full.age` को उसी तरह decrypt करें:

```
age -d -o manifest.json  manifest.full.age    # the full, readable manifest
```

## 2. असंपीड़ित करें और निकालें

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

`.tar` (compression बंद):

```
tar -xf data.tar
```

APKs बस zstd-compressed APK (ZIP) files हैं:

```
zstd -d base.apk.zst            # -> base.apk  (a normal installable APK)
```

## 3. डिफ़रेंशियल बैकअप

एक Differential में केवल वही होता है जो उस Full backup के बाद बदला जिससे वह बनाया गया था। पहले Full
को निकालें, फिर उसके ऊपर Differential को, उसी folder में और GNU tar के साथ। नीचे दिया गया विकल्प tar
से deletions भी लागू करवाता है:

```
tar --listed-incremental=/dev/null -xf full/data.tar
tar --listed-incremental=/dev/null -xf differential/data.tar
```

## 4. वे बैकअप जो folder नहीं हैं

- **टेलीग्राम:** हर backup एक `.vdb.tar` फ़ाइल है। उसे `tar -xf` से निकालें और आपको ऊपर बताया गया
  folder मिल जाता है।
- **Snapshot (restic):** repository में क्या है उसकी सूची देखें, फिर किसी एक को उसकी id से restore करें:

```
restic -r <repository> snapshots --tag vdbackup
restic -r <repository> restore <id> --target restored
```

- **Mirror:** सादी फ़ाइलें, जैसी हैं वैसी ही कॉपी की गई। केवल APKs संपीड़ित होते हैं (`*.apk.zst`)।
- **सेटिंग्स निर्यात:** `vdbackup-config-<date>.tar.zst.age`, जिसे चरण 1 और 2 से खोला जाता है। इसमें
  आपके सहेजे गए credentials होते हैं, इसलिए इसे password की तरह रखें।

## टिप्पणियाँ

- Extracted files अपने relative paths रखती हैं, SELinux context, uid/gid और modes
  tar के अंदर हैं (और केवल तभी ठीक से फिर से लागू होते हैं जब आप Android पर restore करते हैं)।
- `manifest.json` ठीक-ठीक वर्णन करता है कि प्रत्येक file क्या है, app version और
  मूल owner/context। यह source of truth है। encrypted backup के लिए पूरा manifest
  `manifest.full.age` है (इसे step 1 की तरह decrypt करें), और plaintext `manifest.json`
  केवल एक छोटा marker है और इसमें कोई sensitive data नहीं होता।
- यहाँ कुछ भी एक specific device से बंधा नहीं है: वही passphrase किसी भी
  machine पर काम करता है।

<!-- doc-footer -->

---

> _यह दस्तावेज़ Claude (Anthropic) से तैयार किया गया है और इसे VD171 द्वारा अनुरक्षित किया जाता है। सुधार और संशोधन का स्वागत है, देखें [CONTRIBUTING.md](CONTRIBUTING.md)।_
