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

> **Languages:** [English](../FILE-STRUCTURE.md) · [العربية](../ar/FILE-STRUCTURE.md) · [Čeština](../cs/FILE-STRUCTURE.md) · [Deutsch](../de/FILE-STRUCTURE.md) · [Español](../es/FILE-STRUCTURE.md) · [فارسی](../fa/FILE-STRUCTURE.md) · [Français](../fr/FILE-STRUCTURE.md) · [हिन्दी](../hi/FILE-STRUCTURE.md) · [Bahasa Indonesia](../id/FILE-STRUCTURE.md) · Italiano · [日本語](../ja/FILE-STRUCTURE.md) · [한국어](../ko/FILE-STRUCTURE.md) · [Nederlands](../nl/FILE-STRUCTURE.md) · [Polski](../pl/FILE-STRUCTURE.md) · [Português](../pt/FILE-STRUCTURE.md) · [Русский](../ru/FILE-STRUCTURE.md) · [Svenska](../sv/FILE-STRUCTURE.md) · [ไทย](../th/FILE-STRUCTURE.md) · [Türkçe](../tr/FILE-STRUCTURE.md) · [Українська](../uk/FILE-STRUCTURE.md) · [Tiếng Việt](../vi/FILE-STRUCTURE.md) · [中文](../zh/FILE-STRUCTURE.md)

---

# Struttura dei file

Una mappa commentata del repository, così sai da dove iniziare.

```
VD-Backup/
├── module/                         # il modulo flashabile (QUESTA è la radice dello zip)
│   ├── module.prop                 # id, nome, versione (v1.29, v1.29.1...), versionCode, autore
│   ├── customize.sh                # installazione: salvaguardie, configurazione iniziale, impostazione dei permessi
│   ├── service.sh                  # hook di avvio: attende l'avvio, avvia lo scheduler
│   ├── post-fs-data.sh             # hook di avvio anticipato: applica un ripristino già preparato del vault KeyStore (+ SSAID)
│   ├── uninstall.sh                # mantiene i dati utente, rimuove solo lo stato transitorio
│   ├── sepolicy.rule               # regole SELinux (nessuna necessaria per ora)
│   ├── update.json                 # manifest dell'updater integrato nell'app
│   ├── update-*.json               # lo stesso manifest, uno per edizione
│   ├── vdlu/                       # engine di VDLiveUpdate, la sua config predefinita e il verificatore di firma
│   ├── .vd/sha256-gate.sh          # controllo di integrità dei file inclusi al momento del flash
│   ├── scripts/                    # backend shell (dispatcher + engine distaccato)
│   │   ├── common.sh               # SSOT del backend condiviso, incluso da helper + worker
│   │   ├── helper.sh               # dispatcher dei comandi della WebUI (verbo -> JSON)
│   │   ├── login.sh                # chiavi KeyStore e account di un'app, controllo del blocco schermo del vault
│   │   └── worker.sh               # engine di backup/ripristino distaccato (sopravvive alla chiusura della UI)
│   ├── META-INF/.../update-binary  # stub di installer standard (Magisk/KernelSU/APatch)
│   ├── bin/<abi>/                  # binari statici per ABI (tar, zstd, rclone, ...)
│   │   ├── arm64-v8a/  armeabi-v7a/  x86/  x86_64/
│   ├── etc/                        # notify.sh, curl-ca.sh, authorize-landing.html (OAuth), RECOVERY.md, vdbackup_helper.dex, companion.apk
│   └── webroot/                    # la WebUI
│       ├── index.html              # layout (schede: App, Backup, Destinazioni, Impostazioni, Pianificazione, Aggiornamenti, Info)
│       ├── ns.js                   # prime del namespace della WebUI (si carica per primo)
│       ├── boot.js                 # prime di tema/scala anti-FOUC in <head>
│       ├── shell.js                # shell condivisa: tema, scala dell'interfaccia, accento, etichetta della lingua
│       ├── scripts.js              # logica dell'app + bridge root (execCommand/helper)
│       ├── i18n.js                 # engine di traduzione (I18N.t / apply / init / set)
│       ├── cs-dropdown.js          # menu a tendina personalizzati con tema (componente condiviso)
│       ├── cs-dropdown.css         # menu a tendina personalizzati con tema, stili
│       ├── vdlu.js                 # pannello WebUI di VDLiveUpdate (autoaggiornamento incrementale)
│       ├── vdlu.css                # stili del pannello VDLiveUpdate
│       ├── vdlu-i18n/              # traduzioni del pannello VDLiveUpdate, per lingua
│       ├── theme.css               # token di tema condivisi + 3 stati (chiaro / scuro / auto) + scala
│       ├── fonts.css               # self-hosted @font-face per Poppins + Roboto Mono
│       ├── styles.css              # stili specifici di VDBackup (palette + base del body da theme.css)
│       ├── config.json             # manifest della WebUI (titolo, icona, CSP rigorosa)
│       ├── assets/                 # logo-icon.svg, logo-wordmark.svg, logo-wordmark.png
│       ├── fonts/                  # Poppins + Roboto Mono woff2
│       └── lang/                   # en.js (fallback) + en.json + altri 21 <code>.json
├── companion/                      # app companion opzionale per Google Drive (Gradle/Kotlin)
├── dex/                            # sorgente dell'helper del framework (Java) + script di build
├── README.md + README.<code>.md    # inglese + le 21 lingue standard
├── CHANGELOG.md                    # solo inglese
├── CONTRIBUTING.md                 # come contribuire
├── CODE_OF_CONDUCT.md              # codice di condotta del contributore
├── SECURITY.md                     # politica di sicurezza + come segnalare
├── LICENSE                         # GNU AGPL-3.0-or-later
├── NOTICE.md                       # note di terze parti
├── module.yaml                     # metadati del catalogo dei moduli
├── docs/                           # tutta la documentazione pubblica (espansa sotto)
├── tools/screenshots/              # harness di dev: renderizza la WebUI -> docs/screenshots (non incluso nel pacchetto)
└── .github/
    ├── workflows/ci.yml            # build/controllo a ogni push e PR
    ├── workflows/VD-Backup.yml     # release manuale (workflow_dispatch)
    ├── workflows/bin-refresh.yml   # controllo settimanale: release di patch quando uno strumento incluso è cambiato
    ├── workflows/wiki-sync.yml     # replica docs/ nella wiki
    ├── workflows/refresh-release-notes.yml  # ripubblica le note di una release (bot, senza rebuild)
    ├── bin-versions.lock           # versioni degli strumenti inclusi nell'ultima build
    ├── scripts/version.sh          # incremento di versione (v1.29 -> v1.30 ...) + update.json
    ├── scripts/build_bin.sh        # compila i binari statici per ABI
    ├── scripts/package-variants.sh # impacchetta i sei zip della release
    ├── scripts/gen_wiki.sh         # genera le pagine della wiki da docs/
    ├── scripts/provenance-check.sh # controlla il manifest dei binari prima di una release
    ├── scripts/*-lint.sh           # controlli eseguiti dalla CI (accessibilità, workflow, staging)
    ├── scripts/release-notes-body.sh  # corpo della release: changelog + banner @Priv8_VD
    ├── ISSUE_TEMPLATE/             # modelli di bug / feature
    └── PULL_REQUEST_TEMPLATE.md
```

## Da dove iniziare

- **WebUI/UX o traduzioni:** `module/webroot/` (e `lang/`).
- **Logica di backup/ripristino:** `module/scripts/helper.sh` e `module/scripts/worker.sh`.
- **Packaging/CI:** `.github/`.

## Documentazione (docs/)

```
docs/                               # tutta la documentazione pubblica
├── USER-GUIDE.md                   # guida per l'utente finale
├── ARCHITECTURE.md                 # come funziona VDBackup internamente
├── FILE-STRUCTURE.md               # questo file
├── BINARIES.md                     # binari inclusi: origine, versione, sha256
├── AI-AGENTS.md                    # note per gli agenti IA che lavorano sul repo
├── <code>/                         # 21 traduzioni (ar cs de es fa fr hi id it ja ko nl pl pt ru sv th tr uk vi zh)
│   ├── USER-GUIDE.md  ARCHITECTURE.md  FILE-STRUCTURE.md  BINARIES.md  AI-AGENTS.md
│   ├── SECURITY.md  CODE_OF_CONDUCT.md  CONTRIBUTING.md
│   └── RECOVERY.md  bug_report.md  feature_request.md  PULL_REQUEST_TEMPLATE.md
├── _tree-comments/                 # commenti tradotti di questo albero, per lingua
└── screenshots/<code>/             # screenshot della WebUI generati, per lingua
```

<!-- doc-footer -->

---

> _Questa documentazione è stata generata con Claude (Anthropic) ed è gestita da VD171. Correzioni e miglioramenti sono benvenuti, vedi [CONTRIBUTING.md](CONTRIBUTING.md)._
