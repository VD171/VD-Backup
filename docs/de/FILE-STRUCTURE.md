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

> **Languages:** [English](../FILE-STRUCTURE.md) · [العربية](../ar/FILE-STRUCTURE.md) · [Čeština](../cs/FILE-STRUCTURE.md) · Deutsch · [Español](../es/FILE-STRUCTURE.md) · [فارسی](../fa/FILE-STRUCTURE.md) · [Français](../fr/FILE-STRUCTURE.md) · [हिन्दी](../hi/FILE-STRUCTURE.md) · [Bahasa Indonesia](../id/FILE-STRUCTURE.md) · [Italiano](../it/FILE-STRUCTURE.md) · [日本語](../ja/FILE-STRUCTURE.md) · [한국어](../ko/FILE-STRUCTURE.md) · [Nederlands](../nl/FILE-STRUCTURE.md) · [Polski](../pl/FILE-STRUCTURE.md) · [Português](../pt/FILE-STRUCTURE.md) · [Русский](../ru/FILE-STRUCTURE.md) · [Svenska](../sv/FILE-STRUCTURE.md) · [ไทย](../th/FILE-STRUCTURE.md) · [Türkçe](../tr/FILE-STRUCTURE.md) · [Українська](../uk/FILE-STRUCTURE.md) · [Tiếng Việt](../vi/FILE-STRUCTURE.md) · [中文](../zh/FILE-STRUCTURE.md)

---

# Dateistruktur

Eine kommentierte Karte des Repositorys, damit du weißt, wo du anfangen sollst.

```
VD-Backup/
├── module/                         # das flashbare Modul (DIES ist die Zip-Wurzel)
│   ├── module.prop                 # id, Name, Version (v1.0, v1.01...), versionCode, Autor
│   ├── customize.sh                # Installation: Schutzvorkehrungen, Konfiguration anlegen, Berechtigungen setzen
│   ├── service.sh                  # Boot-Hook: wartet auf den Start, startet den Scheduler
│   ├── uninstall.sh                # behält Benutzerdaten, entfernt nur den flüchtigen Zustand
│   ├── sepolicy.rule               # SELinux-Regeln (bisher keine nötig)
│   ├── update.json                 # Manifest des In-App-Updaters
│   ├── scripts/                    # Shell-Backend (Dispatcher + losgelöste Engine)
│   │   ├── common.sh               # gemeinsames Backend-SSOT, eingebunden von helper + worker
│   │   ├── helper.sh               # WebUI-Befehls-Dispatcher (Verb -> JSON)
│   │   └── worker.sh               # losgelöste Backup-/Wiederherstellungs-Engine (übersteht das Schließen der UI)
│   ├── META-INF/.../update-binary  # Standard-Installer-Stub (Magisk/KernelSU/APatch)
│   ├── bin/<abi>/                  # statische Binärdateien pro ABI (tar, zstd, rclone, ...)
│   │   ├── arm64-v8a/  armeabi-v7a/  x86/  x86_64/
│   ├── etc/                        # notify.sh, curl-ca.sh, authorize-landing.html (OAuth), RECOVERY.md, vdbackup_helper.dex, companion.apk
│   └── webroot/                    # die WebUI
│       ├── index.html              # Layout (Tabs: Apps, Backups, Destinations, Settings)
│       ├── ns.js                   # WebUI-Namespace-Prime (lädt zuerst)
│       ├── boot.js                 # Anti-FOUC-Theme-/Skalierungs-Prime im <head>
│       ├── shell.js                # gemeinsame Shell: Theme, Oberflächenskalierung, Akzent, Sprachbezeichnung
│       ├── scripts.js              # App-Logik + Root-Bridge (execCommand/helper)
│       ├── i18n.js                 # Übersetzungs-Engine (I18N.t / apply / init / set)
│       ├── cs-dropdown.js          # benutzerdefinierte Dropdowns mit Theme (gemeinsame Komponente)
│       ├── cs-dropdown.css         # benutzerdefinierte Dropdowns mit Theme, Stile
│       ├── vdlu.js                 # VDLiveUpdate-WebUI-Panel (inkrementelle Selbstaktualisierung)
│       ├── vdlu.css                # Stile des VDLiveUpdate-Panels
│       ├── vdlu-i18n/              # Übersetzungen des VDLiveUpdate-Panels, pro Sprache
│       ├── theme.css               # gemeinsame Theme-Tokens + 3 Zustände (hell / dunkel / auto) + Skalierung
│       ├── fonts.css               # self-hosted @font-face für Poppins + Roboto Mono
│       ├── styles.css              # VDBackup-spezifische Stile (Palette + Body-Basis aus theme.css)
│       ├── config.json             # WebUI-Manifest (Titel, Icon, strikte CSP, kein Netzwerk)
│       ├── assets/                 # logo-icon.svg, logo-wordmark.svg
│       ├── fonts/                  # Poppins + Roboto Mono woff2
│       └── lang/                   # en.js (fallback) + en.json + 21 weitere <code>.json
├── README.md + README.<code>.md    # Englisch + die 21 Standardsprachen
├── CHANGELOG.md                    # nur Englisch
├── CONTRIBUTING.md                 # wie man beiträgt
├── CODE_OF_CONDUCT.md              # Verhaltenskodex für Mitwirkende
├── SECURITY.md                     # Sicherheitsrichtlinie + wie man meldet
├── LICENSE                         # GNU AGPL-3.0-or-later
├── docs/                           # alle öffentlichen Dokumente (unten ausführlich)
├── tools/screenshots/              # Dev-Harness: rendert die WebUI -> docs/screenshots (nicht im Paket)
└── .github/
    ├── workflows/ci.yml            # Build/Prüfung bei jedem push und PR
    ├── workflows/VD-Backup.yml     # manuelles Release (workflow_dispatch)
    ├── workflows/refresh-release-notes.yml  # Release-Notizen neu veröffentlichen (Bot, kein Rebuild)
    ├── scripts/version.sh          # Versionssprung (v1.0 -> v1.01 ...) + update.json
    ├── scripts/build_bin.sh        # die statischen Binärdateien pro ABI bauen
    ├── scripts/release-notes-body.sh  # Release-Text: Changelog + @Priv8_VD-Banner
    ├── ISSUE_TEMPLATE/             # Vorlagen für bug / feature
    └── PULL_REQUEST_TEMPLATE.md
```

## Wo anfangen

- **WebUI/UX oder Übersetzungen:** `module/webroot/` (und `lang/`).
- **Backup/Restore-Logik:** `module/scripts/helper.sh` und `module/scripts/worker.sh`.
- **Packaging/CI:** `.github/`.

## Dokumentation (docs/)

```
docs/                               # gesamte öffentliche Dokumentation
├── USER-GUIDE.md                   # Handbuch für Endnutzer
├── ARCHITECTURE.md                 # wie VDBackup intern funktioniert
├── FILE-STRUCTURE.md               # diese Datei
├── BINARIES.md                     # mitgelieferte Binärdateien: Herkunft, Version, sha256
├── AI-AGENTS.md                    # Hinweise für KI-Agenten, die am Repo arbeiten
├── <code>/                         # 21 Übersetzungen (ar cs de es fa fr hi id it ja ko nl pl pt ru sv th tr uk vi zh)
│   ├── USER-GUIDE.md  ARCHITECTURE.md  FILE-STRUCTURE.md  BINARIES.md  AI-AGENTS.md
│   ├── SECURITY.md  CODE_OF_CONDUCT.md  CONTRIBUTING.md
│   └── RECOVERY.md  bug_report.md  feature_request.md  PULL_REQUEST_TEMPLATE.md
└── screenshots/<code>/             # generierte WebUI-Screenshots, pro Sprache
```

<!-- doc-footer -->

---

> _Diese Dokumentation wurde mit Claude (Anthropic) erstellt und wird von VD171 gepflegt. Korrekturen und Verbesserungen sind willkommen, siehe [CONTRIBUTING.md](CONTRIBUTING.md)._
