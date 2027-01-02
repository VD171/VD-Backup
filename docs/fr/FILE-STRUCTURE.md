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

> **Languages:** [English](../FILE-STRUCTURE.md) · [العربية](../ar/FILE-STRUCTURE.md) · [Čeština](../cs/FILE-STRUCTURE.md) · [Deutsch](../de/FILE-STRUCTURE.md) · [Español](../es/FILE-STRUCTURE.md) · [فارسی](../fa/FILE-STRUCTURE.md) · Français · [हिन्दी](../hi/FILE-STRUCTURE.md) · [Bahasa Indonesia](../id/FILE-STRUCTURE.md) · [Italiano](../it/FILE-STRUCTURE.md) · [日本語](../ja/FILE-STRUCTURE.md) · [한국어](../ko/FILE-STRUCTURE.md) · [Nederlands](../nl/FILE-STRUCTURE.md) · [Polski](../pl/FILE-STRUCTURE.md) · [Português](../pt/FILE-STRUCTURE.md) · [Русский](../ru/FILE-STRUCTURE.md) · [Svenska](../sv/FILE-STRUCTURE.md) · [ไทย](../th/FILE-STRUCTURE.md) · [Türkçe](../tr/FILE-STRUCTURE.md) · [Українська](../uk/FILE-STRUCTURE.md) · [Tiếng Việt](../vi/FILE-STRUCTURE.md) · [中文](../zh/FILE-STRUCTURE.md)

---

# Structure des fichiers

Une carte commentée du dépôt, pour savoir par où commencer.

```
VD-Backup/
├── module/                         # le module flashable (CECI est la racine du zip)
│   ├── module.prop                 # id, nom, version (v1.29, v1.29.1...), versionCode, auteur
│   ├── customize.sh                # installation : garde-fous, amorce de la configuration, définition des permissions
│   ├── service.sh                  # hook de démarrage : attend le démarrage, lance le planificateur
│   ├── post-fs-data.sh             # hook de démarrage précoce : applique une restauration de coffre KeyStore en attente (+ SSAID)
│   ├── uninstall.sh                # conserve les données utilisateur, ne retire que l'état transitoire
│   ├── sepolicy.rule               # règles SELinux (aucune nécessaire pour l'instant)
│   ├── update.json                 # manifeste de l'outil de mise à jour intégré à l'application
│   ├── update-*.json               # le même manifeste, un par édition
│   ├── vdlu/                       # moteur VDLiveUpdate, sa configuration par défaut et le vérificateur de signature
│   ├── .vd/sha256-gate.sh          # contrôle d'intégrité des fichiers livrés au moment du flash
│   ├── scripts/                    # backend shell (dispatcher + moteur détaché)
│   │   ├── common.sh               # SSOT du backend partagé, importé par helper + worker
│   │   ├── helper.sh               # dispatcher de commandes de la WebUI (verbe -> JSON)
│   │   ├── login.sh                # clés KeyStore et comptes d'une application, contrôle du verrouillage d'écran du coffre
│   │   └── worker.sh               # moteur de sauvegarde/restauration détaché (survit à la fermeture de l'UI)
│   ├── META-INF/.../update-binary  # stub d'installateur standard (Magisk/KernelSU/APatch)
│   ├── bin/<abi>/                  # binaires statiques par ABI (tar, zstd, rclone, ...)
│   │   ├── arm64-v8a/  armeabi-v7a/  x86/  x86_64/
│   ├── etc/                        # notify.sh, curl-ca.sh, authorize-landing.html (OAuth), RECOVERY.md, vdbackup_helper.dex, companion.apk
│   └── webroot/                    # la WebUI
│       ├── index.html              # disposition (onglets : Applications, Sauvegardes, Destinations, Paramètres, Planification, Mises à jour, À propos)
│       ├── ns.js                   # prime du namespace de la WebUI (chargé en premier)
│       ├── boot.js                 # prime de thème/échelle anti-FOUC dans <head>
│       ├── shell.js                # shell partagé : thème, échelle de l'interface, accent, libellé de langue
│       ├── scripts.js              # logique de l'application + pont root (execCommand/helper)
│       ├── i18n.js                 # moteur de traduction (I18N.t / apply / init / set)
│       ├── cs-dropdown.js          # menus déroulants personnalisés avec thème (composant partagé)
│       ├── cs-dropdown.css         # menus déroulants personnalisés avec thème, styles
│       ├── vdlu.js                 # panneau WebUI de VDLiveUpdate (auto-mise à jour incrémentale)
│       ├── vdlu.css                # styles du panneau VDLiveUpdate
│       ├── vdlu-i18n/              # traductions du panneau VDLiveUpdate, par langue
│       ├── theme.css               # tokens de thème partagés + 3 états (clair / sombre / auto) + échelle
│       ├── fonts.css               # self-hosted @font-face pour Poppins + Roboto Mono
│       ├── styles.css              # styles spécifiques à VDBackup (palette + base du body depuis theme.css)
│       ├── config.json             # manifeste de la WebUI (titre, icône, CSP stricte)
│       ├── assets/                 # logo-icon.svg, logo-wordmark.svg, logo-wordmark.png
│       ├── fonts/                  # Poppins + Roboto Mono woff2
│       └── lang/                   # en.js (fallback) + en.json + 21 autres <code>.json
├── companion/                      # application compagnon Google Drive optionnelle (Gradle/Kotlin)
├── dex/                            # source du helper du framework (Java) + script de build
├── README.md + README.<code>.md    # anglais + les 21 langues standard
├── CHANGELOG.md                    # anglais uniquement
├── CONTRIBUTING.md                 # comment contribuer
├── CODE_OF_CONDUCT.md              # code de conduite du contributeur
├── SECURITY.md                     # politique de sécurité + comment signaler
├── LICENSE                         # GNU AGPL-3.0-or-later
├── NOTICE.md                       # mentions relatives aux tiers
├── module.yaml                     # métadonnées du module pour le catalogue
├── docs/                           # toute la documentation publique (détaillée ci-dessous)
├── tools/screenshots/              # harness de dev : rend la WebUI -> docs/screenshots (non inclus dans le paquet)
└── .github/
    ├── workflows/ci.yml            # build/vérification à chaque push et PR
    ├── workflows/VD-Backup.yml     # release manuelle (workflow_dispatch)
    ├── workflows/bin-refresh.yml   # contrôle hebdomadaire : release corrective quand un outil inclus a changé
    ├── workflows/wiki-sync.yml     # recopie docs/ dans le wiki
    ├── workflows/refresh-release-notes.yml  # republier les notes d'une release (bot, sans rebuild)
    ├── bin-versions.lock           # versions des outils inclus dans le dernier build
    ├── scripts/version.sh          # montée de version (v1.29 -> v1.30 ...) + update.json
    ├── scripts/build_bin.sh        # compiler les binaires statiques par ABI
    ├── scripts/package-variants.sh # empaquette les six zips de la release
    ├── scripts/gen_wiki.sh         # génère les pages du wiki à partir de docs/
    ├── scripts/provenance-check.sh # vérifie le manifeste des binaires avant une release
    ├── scripts/*-lint.sh           # garde-fous exécutés par la CI (accessibilité, workflows, staging)
    ├── scripts/release-notes-body.sh  # corps de la release : changelog + bannière @Priv8_VD
    ├── ISSUE_TEMPLATE/             # modèles de bug / feature
    └── PULL_REQUEST_TEMPLATE.md
```

## Par où commencer

- **WebUI/UX ou traductions :** `module/webroot/` (et `lang/`).
- **Logique de backup/restore :** `module/scripts/helper.sh` et `module/scripts/worker.sh`.
- **Packaging/CI :** `.github/`.

## Documentation (docs/)

```
docs/                               # toute la documentation publique
├── USER-GUIDE.md                   # guide de l'utilisateur final
├── ARCHITECTURE.md                 # comment VDBackup fonctionne en interne
├── FILE-STRUCTURE.md               # ce fichier
├── BINARIES.md                     # binaires inclus : origine, version, sha256
├── AI-AGENTS.md                    # notes pour les agents d'IA travaillant sur le dépôt
├── <code>/                         # 21 traductions (ar cs de es fa fr hi id it ja ko nl pl pt ru sv th tr uk vi zh)
│   ├── USER-GUIDE.md  ARCHITECTURE.md  FILE-STRUCTURE.md  BINARIES.md  AI-AGENTS.md
│   ├── SECURITY.md  CODE_OF_CONDUCT.md  CONTRIBUTING.md
│   └── RECOVERY.md  bug_report.md  feature_request.md  PULL_REQUEST_TEMPLATE.md
├── _tree-comments/                 # commentaires traduits de cette arborescence, par langue
└── screenshots/<code>/             # captures d'écran de la WebUI générées, par langue
```

<!-- doc-footer -->

---

> _Cette documentation a été générée avec Claude (Anthropic) et est maintenue par VD171. Les corrections et améliorations sont les bienvenues, voir [CONTRIBUTING.md](CONTRIBUTING.md)._
