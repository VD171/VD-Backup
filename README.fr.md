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

# VD Backup

<p align="center">
  <img src="module/webroot/assets/logo-wordmark.png" alt="VD Backup" width="320">
</p>

<p align="center">
  <a href="https://github.com/VD171/VD-Backup/releases/latest"><img src="https://img.shields.io/github/v/release/VD171/VD-Backup?label=release&color=0969da" alt="Release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-AGPL--3.0--or--later-1a7f37" alt="License"></a>
  <a href="https://github.com/VD171/VD-Backup/releases"><img src="https://img.shields.io/github/downloads/VD171/VD-Backup/total?label=downloads&color=8250df" alt="Downloads"></a>
  <a href="https://github.com/VD171/VD-Backup/stargazers"><img src="https://img.shields.io/github/stars/VD171/VD-Backup?color=d29922" alt="Stars"></a>
</p>

<p align="center">
  <b>Sauvegarde et restauration complètes des applis et des données en root, pilotées entièrement depuis une WebUI.</b><br>
  Module KernelSU / APatch / Magisk. Aucune invite "accorder su", aucun basculement de <code>sucompat</code>.
</p>

<p align="center">
  <a href="https://github.com/VD171/VD-Backup/releases">Releases</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/fr-Home">Wiki</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/fr-USER-GUIDE">Guide de l'utilisateur</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/fr-AI-AGENTS">Agents d'IA</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/fr-ARCHITECTURE">Architecture</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/fr-BINARIES">Binaires inclus</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/fr-CHANGELOG">Journal des modifications</a> ·
  <a href="https://xdaforums.com/t/VD-Backup.4807267/">XDA thread</a>
</p>

> **Languages:** [English](README.md) · [العربية](README.ar.md) · [Čeština](README.cs.md) · [Deutsch](README.de.md) · [Español](README.es.md) · [فارسی](README.fa.md) · Français · [हिन्दी](README.hi.md) · [Bahasa Indonesia](README.id.md) · [Italiano](README.it.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Nederlands](README.nl.md) · [Polski](README.pl.md) · [Português](README.pt.md) · [Русский](README.ru.md) · [Svenska](README.sv.md) · [ไทย](README.th.md) · [Türkçe](README.tr.md) · [Українська](README.uk.md) · [Tiếng Việt](README.vi.md) · [中文](README.zh.md)

| Accueil | Applications | Planification |
|:---:|:---:|:---:|
| <img src="docs/screenshots/fr/home-dark.png" alt="Accueil" width="100%"> | <img src="docs/screenshots/fr/apps-dark.png" alt="Applications" width="100%"> | <img src="docs/screenshots/fr/schedule-dark.png" alt="Planification" width="100%"> |
| **Destinations** | **Paramètres** | **Journal d'activité** |
| <img src="docs/screenshots/fr/destinations-dark.png" alt="Destinations" width="100%"> | <img src="docs/screenshots/fr/settings-dark.png" alt="Paramètres" width="100%"> | <img src="docs/screenshots/fr/activitylog-dark.png" alt="Journal d'activité" width="100%"> |

---

## Pourquoi

VDBackup est un **module WebUI** root qui sauvegarde et restaure vos applications et leurs
données **sans application compagnon pour les fonctions principales** : parce que le module est
déjà root, il n'y a rien à "autoriser". Il vise à couvrir tout ce que font les applications de
sauvegarde populaires, au même endroit, avec une WebUI épurée.

Il se veut le **successeur** ouvert et root-natif de **Swift Backup, Neo-Backup et
Android-DataBackup** : l'union de ce qu'ils font, sous AGPLv3, et il peut même
importer les sauvegardes existantes de Neo-Backup et d'Android-DataBackup pour que vous puissiez migrer.

## Fonctionnalités

- **Applications :** APK (base + splits), données de l'application (`/data/data`), données protégées
  par l'appareil (`/data/user_de`), données externes (`Android/data`), OBB, médias.
- **Données système/spéciales :** permissions, AppOps et (en option) SSAID, là où le root l'autorise.
- **Modes de sauvegarde :** **Complète** (`tar.zst` portable), **Instantané** (incrémental +
  versionné, via `restic`), **Miroir** (synchronisation 1:1, via `rclone`/`rsync`) et
  **Différentielle** (seulement ce qui a changé depuis la dernière Complète, en `tar` incrémental standard, compressé comme une Complète).
- **Préservation fidèle :** contextes SELinux, uid/gid, modes, xattr et capabilities.
- **Compression :** aucune / lz4 / zstd / gzip (gzip = "mode compatibilité", s'ouvre partout).
- **Chiffrement :** optionnel et portable (`age` + phrase secrète), jamais lié au matériel de
  l'appareil, de sorte qu'une sauvegarde se restaure sur un autre appareil ou s'ouvre sur un PC. Une
  sauvegarde chiffrée scelle aussi ses métadonnées (permissions, nom de l'application, liste des
  fichiers), donc les fichiers seuls ne révèlent rien, tandis que la WebUI la liste toujours
  instantanément.
- **Destinations :** stockage local, carte SD ou clé USB, SFTP, SMB, WebDAV, FTP, S3 et plus de 70
  autres (`rclone`), ainsi que les dépôts `restic`. Google Drive en option via un petit compagnon
  opt-in.
- **Telegram :** sauvegardez vers un canal Telegram privé comme stockage cloud illimité via MTProto, restauration et suppression aussi depuis la WebUI.
- **Intégrité :** les archives de données sont vérifiées par rapport au manifeste après chaque
  sauvegarde, un contrôle de corruption relit les sauvegardes que vous avez déjà, et dry-run et
  restore-test vous permettent de contrôler sans rien toucher.
- **Restauration sélective et par lot :** restaurez n'importe quel sous-ensemble des éléments d'une sauvegarde,
  ou sélectionnez plusieurs sauvegardes et restaurez-les toutes en une fois, supprimez des sauvegardes et
  conservez un journal d'activité/d'audit de chaque action destructrice.
- **Sauvegardes spéciales :** messages (SMS/MMS/RCS), contacts et journal d'appels, Wi-Fi et Bluetooth,
  calendrier, fond d'écran, DNS privé et (en option) la totalité des réglages système, avec une exportation
  JSON portable optionnelle des messages, du journal d'appels, des contacts et du calendrier que vous pouvez ouvrir sur un PC.
- **Fichiers système (`/data/adb`) :** sauvegardez l'environnement root lui-même (les modules, leurs
  données et configs) tout ou un sous-arbre que vous choisissez dans une arborescence de fichiers, chaque
  fichier étant restauré avec son propriétaire et son contexte SELinux d'origine pour que root continue de
  fonctionner. Avancé, seulement ce que vous choisissez.
- **Secrets adossés à KeyStore :** détecte les applications dont les connexions vivent derrière une
  clé Android KeyStore (AndroidX EncryptedSharedPreferences, flutter_secure_storage, ou toute
  application qui possède une clé) et emporte leurs clés et leurs comptes Android dans une
  sauvegarde chiffrée ou un Instantané. La restauration les remet en place sans redémarrage et
  essaie chaque clé, vous savez donc si vous devez vous reconnecter. Un **coffre KeyStore** avancé
  peut prendre un instantané du keystore entier de l'appareil et le restaurer sur le **même backend
  KeyMint logiciel** (TEESimulator, OhMyKeymint, TrickyStore), avec des garde-fous automatiques de
  bon état connu au démarrage.
- **Planification + automatisation :** tâches récurrentes de **sauvegarde ou de restauration**
  ciblant une seule application, un ensemble, ou toutes les applications que vous avez
  installées, pour un ou plusieurs
  utilisateurs Android (un profil professionnel inclus), avec élagage keep-N, plus une sauvegarde
  automatique opt-in à l'installation/mise à jour et une liste d'applications exclues.
- **Source d'installation :** les applications restaurées indiquent le Play Store comme source
  d'installation par défaut (désactivable), une option avancée opt-in forge également le paquet et
  la source à l'origine de l'installation.
- **Montage d'application système :** montez une application installée, ou restaurez-en une
  sauvegardée, en tant qu'application système sans toucher à la vraie partition `/system`
  (sous-module d'overlay systemless, compatible NoMount), avec une suggestion et une vérification
  pour la masquer avec HMA-OSS et SUSFS.
- **En arrière-plan :** backup/restore s'exécutent détachés et survivent à la fermeture de la WebUI, avec
  des notifications de début/fin.
- **Migrer vers ici :** importe les sauvegardes existantes de Neo-Backup et d'Android-DataBackup,
  y compris celles protégées par mot de passe.

## Agents d'IA

VDBackup est conçu pour accueillir les assistants et agents d'IA, pas seulement les personnes. Le
moteur parle JSON (chaque verbe de `helper.sh` renvoie un seul objet JSON), le code, la
documentation et la structure des fichiers sont agencés pour la lecture par machine, et les
contributions assistées par IA sont examinées et acceptées comme toute autre. Un agent peut
administrer **chaque** action du module sans interface via la même API que celle qu'utilise la
WebUI. Voir **[docs/AI-AGENTS.md](docs/AI-AGENTS.md)** pour la surface de contrôle complète, et
[CONTRIBUTING.md](CONTRIBUTING.md#ai-contributors-welcome) pour contribuer.

## Installation

1. Téléchargez le `VD-Backup-<version>-<edition>.zip` le plus récent depuis
   [Versions](https://github.com/VD171/VD-Backup/releases) (Android 8.0 ou plus récent, les éditions
   sont expliquées ci-dessous).
2. Installez-le dans le gestionnaire KernelSU / APatch / Magisk, utilisable immédiatement, sans redémarrage.
3. Ouvrez la **WebUI** du module pour configurer et lancer les sauvegardes. C'est tout.

**Éditions.** Chaque release est livrée en six zips. `universal-full`, toutes les architectures et
tous les binaires intégrés (dont `rclone` pour les fournisseurs cloud et `restic` pour les
instantanés), entièrement hors ligne, rien n'est jamais téléchargé, n'importe quel appareil, le plus
gros. `universal-lite`, toutes les architectures sans les deux plus gros binaires (`rclone`,
`restic`), le plus petit qui fonctionne sur n'importe quel appareil, gère toujours les sauvegardes locales et un Miroir local sans aucun
téléchargement, et la première fois que vous utilisez une destination cloud (`rclone`) ou le mode
instantané (`restic`), il propose de télécharger une seule fois ce petit module complémentaire
propre à l'architecture (vérifié par SHA-256) et le met en cache, de sorte que ces fonctions
marchent aussi. `<abi>-full` (`arm64-v8a`, `armeabi-v7a`, `x86`, `x86_64`), une seule architecture
avec tous les binaires intégrés, bien plus petit que `universal-full`. Vous connaissez votre architecture
-> choisissez `<abi>-full`, vous voulez un seul zip pour n'importe quel appareil et un téléchargement unique pour le cloud ou
les instantanés ne vous dérange pas -> `universal-lite`, vous voulez tout intégré sans aucun
téléchargement (hors ligne / récupération) -> une édition full. Voir
[Versions](https://github.com/VD171/VD-Backup/releases).

Nouveau ici ? Le [Guide de l'utilisateur](docs/USER-GUIDE.md) vous accompagne de l'installation à la restauration.

## Sécurité

VDBackup s'exécute en root et manipule les données de vos applications et, en option, vos
identifiants et phrases secrètes de chiffrement, une sauvegarde peut contenir des données sensibles,
alors protégez-la avec une phrase secrète et conservez-la dans un endroit de confiance. Les
identifiants sont conservés dans des fichiers accessibles au seul root, sur le stockage d'Android
chiffré par identifiants, verrouillé jusqu'au premier déverrouillage après un redémarrage. Le
chiffrement des sauvegardes n'est jamais lié au matériel de l'appareil, c'est donc la phrase secrète
qui protège une sauvegarde chiffrée. Signalez une vulnérabilité conformément à
[SECURITY.md](SECURITY.md).

## Compilation

Le module, c'est du shell + WebUI plus des binaires statiques par ABI (`tar`, `zstd`, `lz4`,
`rclone`, `rsync`, ssh, `restic`) compilés pour `armeabi-v7a`, `arm64-v8a`, `x86`,
`x86_64`. Voir [CONTRIBUTING.md](CONTRIBUTING.md) et les workflows de CI.

## Portabilité

Vos sauvegardes **ne sont pas enfermées dans ce module**. Tout utilise des formats standard
(`tar`, `gzip`, `zstd`, `lz4`, `age`, `restic`) qui s'ouvrent sous Windows, macOS et
Linux avec des outils courants ou des gestionnaires de fichiers. Chaque sauvegarde chiffrée est livrée avec une
note **RECOVERY** contenant les commandes exactes pour déchiffrer et extraire sur un PC.

## Mises à jour incrémentielles (VDLU)

VDBackup embarque l'engine **[VDLiveUpdate](https://github.com/VD171/VDLiveUpdate) (VDLU)**
(intégré dans `vdlu/`) : le module se met à jour en ne récupérant que les fichiers qui ont changé
(blobs adressés par contenu + un `manifest.json` signé), au lieu de retélécharger tout le `.zip`.
Profil **Hardened** : la signature ed25519 est obligatoire et les rétrogradations sont bloquées, le
`.zip` complet reste valide comme solution de repli.

- **Live** (sans redémarrage pour presque tout) : les mises à jour s'appliquent à
  l'ouverture de la WebUI ou en arrière-plan au démarrage via `service.sh`, sans effet quand aucun
  feed n'est accessible. Les rares fichiers qu'Android ne lit qu'au démarrage attendent le prochain
  redémarrage, et la WebUI le signale.
- **État** dans `/data/adb/vdbackup/vdlu/`, hors du module, pour survivre à un reflash.
- **WebUI :** un panneau **Mises à jour** avec un toast de progression et une annulation. Les mises
  à jour automatiques sont activées par défaut, au démarrage et à l'ouverture de la WebUI, et
  peuvent y être désactivées.

## Documentation

- **[Wiki](https://github.com/VD171/VD-Backup/wiki/fr-Home)** : la documentation, consultable en
  ligne.
- **[Guide de l'utilisateur](https://github.com/VD171/VD-Backup/wiki/fr-USER-GUIDE)** : de bout en
  bout, de l'installation à la restauration.
- **[Agents d'IA](https://github.com/VD171/VD-Backup/wiki/fr-AI-AGENTS)** : pilotez chaque action
  sans interface via l'API JSON.
- **[Architecture](https://github.com/VD171/VD-Backup/wiki/fr-ARCHITECTURE)** et **[Structure des
  fichiers](https://github.com/VD171/VD-Backup/wiki/fr-FILE-STRUCTURE)** : comment ça marche.
- **[Binaires inclus](https://github.com/VD171/VD-Backup/wiki/fr-BINARIES)** : provenance et SHA-256
  de chaque binaire précompilé, pour un audit complet.
- **[Récupération](https://github.com/VD171/VD-Backup/wiki/fr-RECOVERY)** : ouvrir et déchiffrer une
  sauvegarde sur un PC, sans le module.
- **[Comment contribuer](https://github.com/VD171/VD-Backup/wiki/fr-CONTRIBUTING)** et **[Sécurité](https://github.com/VD171/VD-Backup/wiki/fr-SECURITY)**.
- **[Journal des modifications](https://github.com/VD171/VD-Backup/wiki/fr-CHANGELOG)** et **[Code de conduite](https://github.com/VD171/VD-Backup/wiki/fr-CODE_OF_CONDUCT)**.

<!-- /vd-docs -->

## Voir aussi

- **[COPG-VD](https://github.com/VD171/COPG-VD)**: usurpation globale de l'empreinte de l'appareil, pour tout l'appareil avec une portée par application et une WebUI.
- **[VDdropbear](https://github.com/VD171/VD-dropbear)**: un démon SSH autonome en root (Dropbear).
- **[VDGoogle](https://github.com/VD171/VD-Google)**: vos services Google (RCS, Wallet, attestations Play Integrity), lus sur votre appareil via root.
- **[VDInstaller](https://github.com/VD171/VD-Installer)**: un installateur root par sideload sans friction pour les APK uniques, par lots et scindés, avec un commutateur pour le vérificateur Play Protect et l'usurpation de la source d'installation.
- **[VDInfos](https://github.com/VD171/VD-Infos)**: un débogueur de méthodes pour l'appareil qui lit chaque élément via toutes les méthodes capables de le lire et les compare côte à côte.
- **[VDLiveUpdate](https://github.com/VD171/VDLiveUpdate)**: un moteur d'auto-mise à jour incrémentale et sans flash, intégré aux modules KernelSU, APatch et Magisk.
- **[VDModules](https://github.com/VD171/VD-Modules)**: le foyer et le catalogue de l'écosystème Android de VD171.
- **[@VictorGabriel7Dev/build.prop](https://github.com/VictorGabriel7Dev/build.prop)**: un jeu de données d'empreintes `build.prop` de Pixel (fork de [@T3SL4](https://github.com/0x11DFE)).
- **[@VictorGabriel7Dev/mtproto-store](https://github.com/VictorGabriel7Dev/mtproto-store)**: utilisez Telegram comme stockage d'objets depuis un petit CLI Go.

## Contacts

- https://vd171.ru
- https://vd.priv8.ru
- https://vd171.github.io/VD-Modules/
- **Telegram:** @VD_Priv8 https://t.me/VD_Priv8
- **Channel:** @Priv8_VD https://t.me/Priv8_VD
- **Discord:** @VD.Priv8 https://discord.com/users/1296831918989639721
- **E-mail:** vd.priv8@pm.me
- **XDA-Developers:** @VD171 https://xdaforums.com/m/vd171.4699873/
- **XDA thread:** https://xdaforums.com/t/VD-Backup.4807267/
- **GitHub:** @VD171 https://github.com/VD171

## Licence

[GNU AGPL-3.0-or-later](LICENSE). Copyleft réseau : si vous exécutez une version modifiée,
même en tant que service, vous devez en proposer le code source.

## Marques

VDBackup est un projet indépendant et non officiel. Il n'est pas affilié à Google LLC ni à aucun autre fournisseur, et n'est ni approuvé ni sponsorisé par eux. "Google Drive", "Android" et les noms et logos associés sont des marques commerciales de leurs propriétaires respectifs. VDBackup s'exécute sur votre appareil et n'envoie des données qu'aux destinations que vous configurez.

## Étiquettes

`android` `backup` `restore` `app-data` `migration` `neo-backup` `databackup` `kernelsu` `apatch` `magisk` `webui` `root` `tar` `zstd` `restic` `rclone` `age` `encryption` `ssaid` `appops` `on-device` `agpl` `ai-friendly` `telegram` `rcs` `vdbackup`

---

📣 **Rejoignez le canal pour les mises à jour :** @Priv8_VD https://t.me/Priv8_VD
