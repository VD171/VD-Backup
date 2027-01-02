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

> **Languages:** [English](../FILE-STRUCTURE.md) · [العربية](../ar/FILE-STRUCTURE.md) · [Čeština](../cs/FILE-STRUCTURE.md) · [Deutsch](../de/FILE-STRUCTURE.md) · [Español](../es/FILE-STRUCTURE.md) · [فارسی](../fa/FILE-STRUCTURE.md) · [Français](../fr/FILE-STRUCTURE.md) · [हिन्दी](../hi/FILE-STRUCTURE.md) · [Bahasa Indonesia](../id/FILE-STRUCTURE.md) · [Italiano](../it/FILE-STRUCTURE.md) · [日本語](../ja/FILE-STRUCTURE.md) · [한국어](../ko/FILE-STRUCTURE.md) · Nederlands · [Polski](../pl/FILE-STRUCTURE.md) · [Português](../pt/FILE-STRUCTURE.md) · [Русский](../ru/FILE-STRUCTURE.md) · [Svenska](../sv/FILE-STRUCTURE.md) · [ไทย](../th/FILE-STRUCTURE.md) · [Türkçe](../tr/FILE-STRUCTURE.md) · [Українська](../uk/FILE-STRUCTURE.md) · [Tiếng Việt](../vi/FILE-STRUCTURE.md) · [中文](../zh/FILE-STRUCTURE.md)

---

# Bestandsstructuur

Een becommentarieerde kaart van de repository, zodat je weet waar te beginnen.

```
VD-Backup/
├── module/                         # de flashbare module (DIT is de zip-root)
│   ├── module.prop                 # id, naam, versie (v1.29, v1.29.1...), versionCode, auteur
│   ├── customize.sh                # installatie: beveiligingen, configuratie aanmaken, rechten instellen
│   ├── service.sh                  # boot-hook: wacht op het opstarten, start de scheduler
│   ├── post-fs-data.sh             # vroege boot-hook: past een klaargezet herstel van de KeyStore-kluis toe (+ SSAID)
│   ├── uninstall.sh                # behoudt gebruikersgegevens, verwijdert alleen de tijdelijke staat
│   ├── sepolicy.rule               # SELinux-regels (nog geen nodig)
│   ├── update.json                 # manifest van de in-app-updater
│   ├── update-*.json               # hetzelfde manifest, één per editie
│   ├── vdlu/                       # VDLiveUpdate-engine, de standaardconfiguratie en de handtekeningcontrole
│   ├── .vd/sha256-gate.sh          # integriteitscontrole van de meegeleverde bestanden tijdens het flashen
│   ├── scripts/                    # shell-backend (dispatcher + losgekoppelde engine)
│   │   ├── common.sh               # gedeelde backend-SSOT, ingeladen door helper + worker
│   │   ├── helper.sh               # WebUI-commando-dispatcher (werkwoord -> JSON)
│   │   ├── login.sh                # KeyStore-sleutels en accounts van een app, schermvergrendelingscontrole van de kluis
│   │   └── worker.sh               # losgekoppelde back-up-/herstel-engine (overleeft het sluiten van de UI)
│   ├── META-INF/.../update-binary  # standaard installer-stub (Magisk/KernelSU/APatch)
│   ├── bin/<abi>/                  # statische binaries per ABI (tar, zstd, rclone, ...)
│   │   ├── arm64-v8a/  armeabi-v7a/  x86/  x86_64/
│   ├── etc/                        # notify.sh, curl-ca.sh, authorize-landing.html (OAuth), RECOVERY.md, vdbackup_helper.dex, companion.apk
│   └── webroot/                    # de WebUI
│       ├── index.html              # lay-out (tabbladen: Apps, Back-ups, Bestemmingen, Instellingen, Planning, Updates, Over)
│       ├── ns.js                   # WebUI-namespace-prime (laadt als eerste)
│       ├── boot.js                 # anti-FOUC-thema-/schaal-prime in <head>
│       ├── shell.js                # gedeelde shell: thema, interfaceschaal, accent, taallabel
│       ├── scripts.js              # app-logica + root-bridge (execCommand/helper)
│       ├── i18n.js                 # vertaalengine (I18N.t / apply / init / set)
│       ├── cs-dropdown.js          # aangepaste dropdowns met thema (gedeelde component)
│       ├── cs-dropdown.css         # aangepaste dropdowns met thema, stijlen
│       ├── vdlu.js                 # VDLiveUpdate-WebUI-paneel (incrementele zelfupdate)
│       ├── vdlu.css                # stijlen van het VDLiveUpdate-paneel
│       ├── vdlu-i18n/              # vertalingen van het VDLiveUpdate-paneel, per taal
│       ├── theme.css               # gedeelde thematokens + 3 toestanden (licht / donker / auto) + schaal
│       ├── fonts.css               # self-hosted @font-face voor Poppins + Roboto Mono
│       ├── styles.css              # VDBackup-specifieke stijlen (palet + body-basis uit theme.css)
│       ├── config.json             # WebUI-manifest (titel, icoon, strikte CSP)
│       ├── assets/                 # logo-icon.svg, logo-wordmark.svg, logo-wordmark.png
│       ├── fonts/                  # Poppins + Roboto Mono woff2
│       └── lang/                   # en.js (fallback) + en.json + 21 andere <code>.json
├── companion/                      # optionele Google Drive-begeleidingsapp (Gradle/Kotlin)
├── dex/                            # broncode van de framework-helper (Java) + buildscript
├── README.md + README.<code>.md    # Engels + de 21 standaardtalen
├── CHANGELOG.md                    # alleen Engels
├── CONTRIBUTING.md                 # hoe bij te dragen
├── CODE_OF_CONDUCT.md              # gedragscode voor bijdragers
├── SECURITY.md                     # beveiligingsbeleid + hoe te melden
├── LICENSE                         # GNU AGPL-3.0-or-later
├── NOTICE.md                       # vermeldingen van derden
├── module.yaml                     # metadata voor de modulecatalogus
├── docs/                           # alle openbare documentatie (hieronder uitgewerkt)
├── tools/screenshots/              # dev-harness: rendert de WebUI -> docs/screenshots (niet meegeleverd)
└── .github/
    ├── workflows/ci.yml            # build/controle bij elke push en PR
    ├── workflows/VD-Backup.yml     # handmatige release (workflow_dispatch)
    ├── workflows/bin-refresh.yml   # wekelijkse controle: patchrelease wanneer een meegeleverde tool is gewijzigd
    ├── workflows/wiki-sync.yml     # spiegelt docs/ naar de wiki
    ├── workflows/refresh-release-notes.yml  # release-notities opnieuw publiceren (bot, geen rebuild)
    ├── bin-versions.lock           # versies van de meegeleverde tools van de laatste build
    ├── scripts/version.sh          # versieverhoging (v1.29 -> v1.30 ...) + update.json
    ├── scripts/build_bin.sh        # de statische binaries per ABI bouwen
    ├── scripts/package-variants.sh # verpakt de zes release-zips
    ├── scripts/gen_wiki.sh         # bouwt de wikipagina's uit docs/
    ├── scripts/provenance-check.sh # controleert het manifest van de binaries vóór een release
    ├── scripts/*-lint.sh           # controles die de CI uitvoert (toegankelijkheid, workflows, staging)
    ├── scripts/release-notes-body.sh  # release-tekst: changelog + @Priv8_VD-banner
    ├── ISSUE_TEMPLATE/             # sjablonen voor bug / feature
    └── PULL_REQUEST_TEMPLATE.md
```

## Waar te beginnen

- **WebUI/UX of vertalingen:** `module/webroot/` (en `lang/`).
- **Back-up/restore-logica:** `module/scripts/helper.sh` en `module/scripts/worker.sh`.
- **Verpakking/CI:** `.github/`.

## Documentatie (docs/)

```
docs/                               # alle openbare documentatie
├── USER-GUIDE.md                   # handleiding voor eindgebruikers
├── ARCHITECTURE.md                 # hoe VDBackup intern werkt
├── FILE-STRUCTURE.md               # dit bestand
├── BINARIES.md                     # meegeleverde binaries: herkomst, versie, sha256
├── AI-AGENTS.md                    # notities voor AI-agenten die aan de repo werken
├── <code>/                         # 21 vertalingen (ar cs de es fa fr hi id it ja ko nl pl pt ru sv th tr uk vi zh)
│   ├── USER-GUIDE.md  ARCHITECTURE.md  FILE-STRUCTURE.md  BINARIES.md  AI-AGENTS.md
│   ├── SECURITY.md  CODE_OF_CONDUCT.md  CONTRIBUTING.md
│   └── RECOVERY.md  bug_report.md  feature_request.md  PULL_REQUEST_TEMPLATE.md
├── _tree-comments/                 # vertaalde commentaren van deze boom, per taal
└── screenshots/<code>/             # gegenereerde WebUI-screenshots, per taal
```

<!-- doc-footer -->

---

> _Deze documentatie is gegenereerd met Claude (Anthropic) en wordt onderhouden door VD171. Correcties en verbeteringen zijn welkom, zie [CONTRIBUTING.md](CONTRIBUTING.md)._
