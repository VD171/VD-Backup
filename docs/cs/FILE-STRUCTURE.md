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

> **Languages:** [English](../FILE-STRUCTURE.md) · [العربية](../ar/FILE-STRUCTURE.md) · Čeština · [Deutsch](../de/FILE-STRUCTURE.md) · [Español](../es/FILE-STRUCTURE.md) · [فارسی](../fa/FILE-STRUCTURE.md) · [Français](../fr/FILE-STRUCTURE.md) · [हिन्दी](../hi/FILE-STRUCTURE.md) · [Bahasa Indonesia](../id/FILE-STRUCTURE.md) · [Italiano](../it/FILE-STRUCTURE.md) · [日本語](../ja/FILE-STRUCTURE.md) · [한국어](../ko/FILE-STRUCTURE.md) · [Nederlands](../nl/FILE-STRUCTURE.md) · [Polski](../pl/FILE-STRUCTURE.md) · [Português](../pt/FILE-STRUCTURE.md) · [Русский](../ru/FILE-STRUCTURE.md) · [Svenska](../sv/FILE-STRUCTURE.md) · [ไทย](../th/FILE-STRUCTURE.md) · [Türkçe](../tr/FILE-STRUCTURE.md) · [Українська](../uk/FILE-STRUCTURE.md) · [Tiếng Việt](../vi/FILE-STRUCTURE.md) · [中文](../zh/FILE-STRUCTURE.md)

---

# Struktura souborů

Okomentovaná mapa repozitáře, abyste věděli, kde začít.

```
VD-Backup/
├── module/                         # flashovatelný modul (TOTO je kořen zipu)
│   ├── module.prop                 # id, název, verze (v1.0, v1.01...), versionCode, autor
│   ├── customize.sh                # instalace: pojistky, výchozí konfigurace, nastavení oprávnění
│   ├── service.sh                  # boot hook: čeká na start systému, spouští plánovač
│   ├── uninstall.sh                # zachovává uživatelská data, odstraňuje jen přechodný stav
│   ├── sepolicy.rule               # pravidla SELinux (zatím žádná nejsou potřeba)
│   ├── update.json                 # manifest aktualizátoru v aplikaci
│   ├── scripts/                    # shellový backend (dispatcher + odpojený engine)
│   │   ├── common.sh               # sdílený backend SSOT, načítaný pomocí helper + worker
│   │   ├── helper.sh               # dispatcher příkazů WebUI (sloveso -> JSON)
│   │   └── worker.sh               # odpojený engine zálohy/obnovy (přežije zavření UI)
│   ├── META-INF/.../update-binary  # standardní instalační stub (Magisk/KernelSU/APatch)
│   ├── bin/<abi>/                  # statické binárky podle ABI (tar, zstd, rclone, ...)
│   │   ├── arm64-v8a/  armeabi-v7a/  x86/  x86_64/
│   ├── etc/                        # notify.sh, curl-ca.sh, authorize-landing.html (OAuth), RECOVERY.md, vdbackup_helper.dex, companion.apk
│   └── webroot/                    # WebUI
│       ├── index.html              # rozvržení (karty: Apps, Backups, Destinations, Settings)
│       ├── ns.js                   # prime namespace WebUI (načítá se jako první)
│       ├── boot.js                 # prime motivu/měřítka anti-FOUC v <head>
│       ├── shell.js                # sdílený shell: motiv, měřítko rozhraní, akcent, popisek jazyka
│       ├── scripts.js              # logika aplikace + root most (execCommand/helper)
│       ├── i18n.js                 # překladový engine (I18N.t / apply / init / set)
│       ├── cs-dropdown.js          # vlastní rozbalovací nabídky s motivem (sdílená komponenta)
│       ├── cs-dropdown.css         # vlastní rozbalovací nabídky s motivem, styly
│       ├── vdlu.js                 # panel VDLiveUpdate ve WebUI (inkrementální samoaktualizace)
│       ├── vdlu.css                # styly panelu VDLiveUpdate
│       ├── vdlu-i18n/              # překlady panelu VDLiveUpdate, podle jazyka
│       ├── theme.css               # sdílené tokeny motivu + 3 stavy (světlý / tmavý / auto) + měřítko
│       ├── fonts.css               # self-hosted @font-face pro Poppins + Roboto Mono
│       ├── styles.css              # styly specifické pro VDBackup (paleta + základ body z theme.css)
│       ├── config.json             # manifest WebUI (titulek, ikona, přísné CSP, bez sítě)
│       ├── assets/                 # logo-icon.svg, logo-wordmark.svg
│       ├── fonts/                  # Poppins + Roboto Mono woff2
│       └── lang/                   # en.js (fallback) + en.json + dalších 21 <code>.json
├── README.md + README.<code>.md    # angličtina + 21 standardních jazyků
├── CHANGELOG.md                    # pouze angličtina
├── CONTRIBUTING.md                 # jak přispět
├── CODE_OF_CONDUCT.md              # kodex chování přispěvatelů
├── SECURITY.md                     # bezpečnostní zásady + jak nahlásit
├── LICENSE                         # GNU AGPL-3.0-or-later
├── docs/                           # veškerá veřejná dokumentace (rozepsáno níže)
├── tools/screenshots/              # vývojářský harness: vykresluje WebUI -> docs/screenshots (není součástí balíčku)
└── .github/
    ├── workflows/ci.yml            # build/kontrola při každém push a PR
    ├── workflows/VD-Backup.yml     # ruční vydání (workflow_dispatch)
    ├── workflows/refresh-release-notes.yml  # znovu publikuje poznámky k vydání (bot, bez rebuildu)
    ├── scripts/version.sh          # navýšení verze (v1.0 -> v1.01 ...) + update.json
    ├── scripts/build_bin.sh        # sestaví statické binárky podle ABI
    ├── scripts/release-notes-body.sh  # tělo vydání: changelog + banner @Priv8_VD
    ├── ISSUE_TEMPLATE/             # šablony bug / feature
    └── PULL_REQUEST_TEMPLATE.md
```

## Kde začít

- **WebUI/UX nebo překlady:** `module/webroot/` (a `lang/`).
- **Logika zálohování/obnovy:** `module/scripts/helper.sh` a `module/scripts/worker.sh`.
- **Balení/CI:** `.github/`.

## Dokumentace (docs/)

```
docs/                               # veškerá veřejná dokumentace
├── USER-GUIDE.md                   # příručka pro koncového uživatele
├── ARCHITECTURE.md                 # jak VDBackup funguje uvnitř
├── FILE-STRUCTURE.md               # tento soubor
├── BINARIES.md                     # přibalené binárky: původ, verze, sha256
├── AI-AGENTS.md                    # poznámky pro AI agenty pracující na repozitáři
├── <code>/                         # 21 překladů (ar cs de es fa fr hi id it ja ko nl pl pt ru sv th tr uk vi zh)
│   ├── USER-GUIDE.md  ARCHITECTURE.md  FILE-STRUCTURE.md  BINARIES.md  AI-AGENTS.md
│   ├── SECURITY.md  CODE_OF_CONDUCT.md  CONTRIBUTING.md
│   └── RECOVERY.md  bug_report.md  feature_request.md  PULL_REQUEST_TEMPLATE.md
└── screenshots/<code>/             # generované snímky obrazovky WebUI, podle jazyka
```

<!-- doc-footer -->

---

> _Tato dokumentace byla vytvořena pomocí Claude (Anthropic) a spravuje ji VD171. Opravy a vylepšení jsou vítány, viz [CONTRIBUTING.md](CONTRIBUTING.md)._
