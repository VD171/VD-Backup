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

> **Languages:** [English](../FILE-STRUCTURE.md) · [العربية](../ar/FILE-STRUCTURE.md) · [Čeština](../cs/FILE-STRUCTURE.md) · [Deutsch](../de/FILE-STRUCTURE.md) · [Español](../es/FILE-STRUCTURE.md) · [فارسی](../fa/FILE-STRUCTURE.md) · [Français](../fr/FILE-STRUCTURE.md) · [हिन्दी](../hi/FILE-STRUCTURE.md) · [Bahasa Indonesia](../id/FILE-STRUCTURE.md) · [Italiano](../it/FILE-STRUCTURE.md) · [日本語](../ja/FILE-STRUCTURE.md) · [한국어](../ko/FILE-STRUCTURE.md) · [Nederlands](../nl/FILE-STRUCTURE.md) · [Polski](../pl/FILE-STRUCTURE.md) · [Português](../pt/FILE-STRUCTURE.md) · [Русский](../ru/FILE-STRUCTURE.md) · Svenska · [ไทย](../th/FILE-STRUCTURE.md) · [Türkçe](../tr/FILE-STRUCTURE.md) · [Українська](../uk/FILE-STRUCTURE.md) · [Tiếng Việt](../vi/FILE-STRUCTURE.md) · [中文](../zh/FILE-STRUCTURE.md)

---

# Filstruktur

En kommenterad karta över repositoryt, så att du vet var du ska börja.

```
VD-Backup/
├── module/                         # den flashbara modulen (detta ÄR zip-roten)
│   ├── module.prop                 # id, namn, version (v1.29, v1.29.1...), versionCode, författare
│   ├── customize.sh                # installation: skydd, seed-config, sätt behörigheter
│   ├── service.sh                  # boot-hook: väntar på boot, startar schemaläggaren
│   ├── post-fs-data.sh             # tidig boot-hook: tillämpar en förberedd återställning av KeyStore-valvet (+ SSAID)
│   ├── uninstall.sh                # behåller användardata, tar bara bort tillfälligt tillstånd
│   ├── sepolicy.rule               # SELinux-regler (inga behövs än)
│   ├── update.json                 # manifest för uppdatering i appen
│   ├── update-*.json               # samma manifest, ett per utgåva
│   ├── vdlu/                       # VDLiveUpdate-motorn, dess standardkonfiguration och signaturverifierare
│   ├── .vd/sha256-gate.sh          # integritetskontroll av de levererade filerna vid flashning
│   ├── scripts/                    # shell-backend (dispatcher + frånkopplad motor)
│   │   ├── common.sh               # delad backend-SSOT, inkluderas av helper + worker
│   │   ├── helper.sh               # WebUI-kommandodispatcher (verb -> JSON)
│   │   ├── login.sh                # KeyStore-nycklar och konton för en app, kontroll av skärmlåset för valvet
│   │   └── worker.sh               # frånkopplad backup-/återställningsmotor (överlever stängd UI)
│   ├── META-INF/.../update-binary  # standardinstallerar-stub (Magisk/KernelSU/APatch)
│   ├── bin/<abi>/                  # statiska binärer per ABI (tar, zstd, rclone, ...)
│   │   ├── arm64-v8a/  armeabi-v7a/  x86/  x86_64/
│   ├── etc/                        # notify.sh, curl-ca.sh, authorize-landing.html (OAuth), RECOVERY.md, vdbackup_helper.dex, companion.apk
│   └── webroot/                    # WebUI
│       ├── index.html              # layout (flikar: Appar, Säkerhetskopior, Mål, Inställningar, Schema, Uppdateringar, Om)
│       ├── ns.js                   # WebUI-namnrymd-prime (laddas först)
│       ├── boot.js                 # anti-FOUC tema/skala-prime i <head>
│       ├── shell.js                # delad shell: tema, gränssnittsskala, accent, språketikett
│       ├── scripts.js              # app-logik + root-brygga (execCommand/helper)
│       ├── i18n.js                 # översättningsmotor (I18N.t / apply / init / set)
│       ├── cs-dropdown.js          # temaanpassade rullgardinsmenyer (delad komponent)
│       ├── cs-dropdown.css         # temaanpassade rullgardinsmenyer, stilar
│       ├── vdlu.js                 # VDLiveUpdate WebUI-panel (inkrementell självuppdatering)
│       ├── vdlu.css                # VDLiveUpdate-panelens stilar
│       ├── vdlu-i18n/              # VDLiveUpdate-panelens översättningar, per språk
│       ├── theme.css               # delade tematokens + 3 lägen (ljust / mörkt / auto) + skala
│       ├── fonts.css               # egenhostade Poppins + Roboto Mono @font-face
│       ├── styles.css              # VDBackup-specifika stilar (palett + body-bas från theme.css)
│       ├── config.json             # WebUI-manifest (titel, ikon, strikt CSP)
│       ├── assets/                 # logo-icon.svg, logo-wordmark.svg, logo-wordmark.png
│       ├── fonts/                  # Poppins + Roboto Mono woff2
│       └── lang/                   # en.js (reserv) + en.json + 21 till <code>.json
├── companion/                      # valfri följeslagarapp för Google Drive (Gradle/Kotlin)
├── dex/                            # källkod till ramverkshjälparen (Java) + byggskript
├── README.md + README.<code>.md    # engelska + de 21 standardspråken
├── CHANGELOG.md                    # endast engelska
├── CONTRIBUTING.md                 # hur man bidrar
├── CODE_OF_CONDUCT.md              # uppförandekod för bidragsgivare
├── SECURITY.md                     # säkerhetspolicy + hur man rapporterar
├── LICENSE                         # GNU AGPL-3.0-or-later
├── NOTICE.md                       # meddelanden om tredjepartsprogram
├── module.yaml                     # metadata för modulkatalogen
├── docs/                           # all offentlig dokumentation (utökad nedan)
├── tools/screenshots/              # dev-verktyg: renderar WebUI -> docs/screenshots (levereras inte)
└── .github/
    ├── workflows/ci.yml            # bygge/sanity vid varje push och PR
    ├── workflows/VD-Backup.yml     # manuell release (workflow_dispatch)
    ├── workflows/bin-refresh.yml   # veckokontroll: patch-release när ett medföljande verktyg ändrats
    ├── workflows/wiki-sync.yml     # speglar docs/ till wikin
    ├── workflows/refresh-release-notes.yml  # återpublicera en release-notis (bot, ingen ombyggnad)
    ├── bin-versions.lock           # versioner av de medföljande verktygen i det senaste bygget
    ├── scripts/version.sh          # versionshöjning (v1.29 -> v1.30 ...) + update.json
    ├── scripts/build_bin.sh        # bygg de statiska binärerna per ABI
    ├── scripts/package-variants.sh # paketerar de sex zip-filerna för releasen
    ├── scripts/gen_wiki.sh         # bygger wikisidorna från docs/
    ├── scripts/provenance-check.sh # kontrollerar binärmanifestet före en release
    ├── scripts/*-lint.sh           # kontroller som CI kör (tillgänglighet, arbetsflöden, staging)
    ├── scripts/release-notes-body.sh  # release-text: changelog + @Priv8_VD-banner
    ├── ISSUE_TEMPLATE/             # mallar för bug / feature
    └── PULL_REQUEST_TEMPLATE.md
```

## Var du ska börja

- **WebUI/UX eller översättningar:** `module/webroot/` (och `lang/`).
- **Backup/återställningslogik:** `module/scripts/helper.sh` och `module/scripts/worker.sh`.
- **Paketering/CI:** `.github/`.

## Dokumentation (docs/)

```
docs/                               # all offentlig dokumentation
├── USER-GUIDE.md                   # guide för slutanvändare
├── ARCHITECTURE.md                 # hur VDBackup fungerar internt
├── FILE-STRUCTURE.md               # den här filen
├── BINARIES.md                     # medföljande binärer: ursprung, version, sha256
├── AI-AGENTS.md                    # anteckningar för AI-agenter som arbetar med repot
├── <code>/                         # 21 översättningar (ar cs de es fa fr hi id it ja ko nl pl pt ru sv th tr uk vi zh)
│   ├── USER-GUIDE.md  ARCHITECTURE.md  FILE-STRUCTURE.md  BINARIES.md  AI-AGENTS.md
│   ├── SECURITY.md  CODE_OF_CONDUCT.md  CONTRIBUTING.md
│   └── RECOVERY.md  bug_report.md  feature_request.md  PULL_REQUEST_TEMPLATE.md
├── _tree-comments/                 # översatta kommentarer för detta träd, per språk
└── screenshots/<code>/             # genererade WebUI-skärmbilder, per språk
```

<!-- doc-footer -->

---

> _Denna dokumentation genererades med Claude (Anthropic) och underhålls av VD171. Rättelser och förbättringar välkomnas, se [CONTRIBUTING.md](CONTRIBUTING.md)._
