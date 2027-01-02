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

> **Languages:** [English](../BINARIES.md) · [العربية](../ar/BINARIES.md) · [Čeština](../cs/BINARIES.md) · [Deutsch](../de/BINARIES.md) · [Español](../es/BINARIES.md) · [فارسی](../fa/BINARIES.md) · Français · [हिन्दी](../hi/BINARIES.md) · [Bahasa Indonesia](../id/BINARIES.md) · [Italiano](../it/BINARIES.md) · [日本語](../ja/BINARIES.md) · [한국어](../ko/BINARIES.md) · [Nederlands](../nl/BINARIES.md) · [Polski](../pl/BINARIES.md) · [Português](../pt/BINARIES.md) · [Русский](../ru/BINARIES.md) · [Svenska](../sv/BINARIES.md) · [ไทย](../th/BINARIES.md) · [Türkçe](../tr/BINARIES.md) · [Українська](../uk/BINARIES.md) · [Tiếng Việt](../vi/BINARIES.md) · [中文](../zh/BINARIES.md)

---

# Binaires inclus : provenance et audit

La confidentialité et la sécurité ne sont pas optionnelles dans VDBackup. Un outil de
sauvegarde s'exécute en root sur vos données les plus personnelles, vous devez donc pouvoir
voir exactement ce qui est inclus à l'intérieur. Cette page documente chaque binaire et
bibliothèque préconstruits que le module transporte, d'où provient chacun, et comment
vérifier que rien d'opaque n'a été glissé dedans.

## Principes

- **Rien d'opaque.** Chaque binaire et bibliothèque livrés sont traçables jusqu'à un upstream public
  et nommé avec la version exacte et la SHA-256 enregistrées. Aucun blob n'est inclus sans une
  entrée que vous pouvez contrôler.
- **Récupéré depuis l'upstream, jamais depuis un appareil.** Les outils natifs proviennent du dépôt
  de paquets officiel Termux (les fichiers `.deb` signés sur `packages.termux.dev/apt`), jamais
  copiés depuis un Termux installé sur un téléphone. Si l'un de ces outils manque, le build
  s'arrête.
  Le programme `lz4` fait exception, il est compilé depuis ses sources officielles.
- **Vérifiable.** Chaque build prend les paquets upstream du moment et enregistre la version exacte,
  l'adresse et la SHA-256 utilisées. Récupérez à nouveau ces sources enregistrées et les valeurs
  correspondent, tant que l'upstream garde cette version disponible.
- **La piste d'audit est livrée avec le module.** Elle n'est pas seulement sur le site web, elle
  voyage à l'intérieur du module installé, sur votre appareil, pour que vous puissiez auditer
  hors ligne.

## Ce qui est inclus, et d'où

| Artefact | Source | Comment c'est construit |
|---|---|---|
| `bin/<abi>/` outils natifs (`tar`, `zstd`, `gzip`, `jq`, `rclone`, `restic`, `rsync`, `ssh`/`sftp`, `age`, `age-keygen`, `script`, `sqlite3`, `curl`, `openssl`) + leur closure `lib/` | Dépôt apt **Termux** officiel (`packages.termux.dev/apt`), paquets `.deb` officiels | `.github/scripts/build_bin.sh` télécharge les fichiers `.deb` + leurs dépendances transitives, les extrait, et copie les binaires ainsi que seulement les bibliothèques partagées dont chacun a besoin |
| `bin/<abi>/abx2xml`, `bin/<abi>/xml2abx` (repli du convertisseur ABX) | Release GitHub de **rhythmcache/android-xml-converter** (`ABX_RELEASE`, ELF statique) | téléchargé depuis la release épinglée par `build_bin.sh` |
| `bin/<abi>/mtproto-store` (CLI de stockage d'objets Telegram) | Release GitHub de **VictorGabriel7Dev/mtproto-store** (binaire Go statique, asset par ABI) | téléchargé depuis la release la plus récente (repli épinglé `MTPROTO_FALLBACK` quand l'API est injoignable) par `build_bin.sh`, avec sa propre entrée `PROVENANCE.json` |
| `bin/<abi>/lz4` (outil de compression lz4) | Archive officielle des sources de **lz4/lz4** (<https://github.com/lz4/lz4>), release 1.12.0, épinglée par SHA-256. Le programme est sous GPL-2.0-or-later, sa bibliothèque sous BSD-2-Clause | compilé depuis les sources officielles avec l'Android NDK dans le workflow de release, un exécutable par ABI avec sa propre bibliothèque liée statiquement, l'URL des sources et la SHA-256 de l'archive étant enregistrées dans `PROVENANCE.json` |
| `companion.apk` (compagnon Google Drive optionnel) | **Ce dépôt**, `companion/` (Gradle/Kotlin) | construit depuis les sources par la CI et signé avec la clé du projet, pas un blob préconstruit |
| `vdbackup_helper.dex` (assistant framework) | **Ce dépôt**, `dex/src/` (Java) | compilé depuis les sources par la CI avec `javac` + `d8` |

Les trois premières lignes sont des binaires tiers préconstruits, les deux dernières sont
construites depuis des sources qui vivent dans ce dépôt et peuvent être lues et reconstruites.
La ligne `lz4` est du code tiers compilé depuis ses sources officielles, pas un binaire préconstruit.

> **Éditions Full vs lite.** Les éditions lite n'omettent que `rclone` et `restic` (les deux plus
> gros binaires) pour rester petites et les récupèrent à la demande (vérifiés par SHA-256) la
> première fois que vous utilisez une destination cloud ou le mode instantané, `rsync` et
> `ssh`/`sftp` sont toujours présents, et tous les autres binaires listés ci-dessus sont également
> présents. Les éditions Full fournissent `rclone` (fournisseurs cloud) et `restic` (instantanés)
> intégrés, de sorte que rien n'est jamais téléchargé.

## Le manifeste sur l'appareil : `PROVENANCE.json`

`build_bin.sh` écrit un `bin/<abi>/PROVENANCE.json` par ABI. À l'installation, le module ne garde
que l'ABI de votre appareil, donc ce fichier reste sur l'appareil à
`/data/adb/modules/vdbackup/bin/<abi>/PROVENANCE.json`. Il enregistre :

- `sources` : chaque `.deb` d'upstream (paquet, version, URL complète, SHA-256 du `.deb`) et la
   release ABX (URL, SHA-256 de l'archive).
   L'archive des sources de `lz4` est également enregistrée (URL, SHA-256 de l'archive).
- `files` : chaque fichier réellement livré sous `bin/<abi>/` (chemin, taille, SHA-256).

Vous pouvez le lire dans la WebUI (l'onglet **À propos** y renvoie) ou via l'API agent :

```sh
sh /data/adb/modules/vdbackup/scripts/helper.sh provenance
```

## Comment vérifier (étape par étape)

1. **Contrôlez les fichiers livrés.** Hachez chaque fichier sous `bin/<abi>/` sur votre appareil et
   comparez à `files[].sha256` dans `PROVENANCE.json` :
   ```sh
   cd /data/adb/modules/vdbackup/bin/<abi>
   sha256sum tar zstd jq rclone ... lib/*
   ```
2. **Contrôlez les fichiers face à l'upstream.** Pour chaque entrée `sources[]`, téléchargez le
   `.deb` enregistré depuis son URL, confirmez que sa SHA-256 correspond à `deb_sha256`,
   extrayez-le, et confirmez que les binaires/bibliothèques qu'il contient produisent les mêmes
   valeurs que celles livrées. Les fichiers `.deb` du dépôt Termux sont eux-mêmes servis depuis le
   dépôt apt signé de Termux.
   Pour `lz4`, l'entrée pointe vers l'archive des sources, contrôlez donc la SHA-256 de cette archive et compilez-la comme à l'étape 3.
3. **Reconstruisez depuis zéro.** Lancez vous-même `.github/scripts/build_bin.sh` (ne nécessite que
   `curl`, `ar`, `tar`, `xz`, `zstd`, `readelf`, ainsi que l'Android NDK pour compiler `lz4`) et comparez la sortie à ce qui a été livré. Les
   fichiers dont l'upstream est passé à une version plus récente depuis cette release seront
   différents.
4. **Compagnon et dex.** Reconstruisez `companion/` et `dex/` depuis les sources, la signature du
   compagnon est la clé du projet (SHA-256
   `F3:F8:2B:B9:2F:2C:69:A1:75:90:1D:40:BD:65:DD:A6:8F:2B:B5:88:69:77:F5:EA:8B:BA:AA:51:40:E5:25:2B`).

## Signalement

Si un fichier livré ne correspond pas à sa source enregistrée, traitez cela comme un problème de
sécurité et signalez-le (voir [SECURITY.md](SECURITY.md)). C'est exactement le genre d'écart que
ce manifeste existe pour rendre visible.

<!-- doc-footer -->

---

> _Cette documentation a été générée avec Claude (Anthropic) et est maintenue par VD171. Les corrections et améliorations sont les bienvenues, voir [CONTRIBUTING.md](CONTRIBUTING.md)._
