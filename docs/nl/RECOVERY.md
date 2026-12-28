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

> **Languages:** [English](../../module/etc/RECOVERY.md) · [العربية](../ar/RECOVERY.md) · [Čeština](../cs/RECOVERY.md) · [Deutsch](../de/RECOVERY.md) · [Español](../es/RECOVERY.md) · [فارسی](../fa/RECOVERY.md) · [Français](../fr/RECOVERY.md) · [हिन्दी](../hi/RECOVERY.md) · [Bahasa Indonesia](../id/RECOVERY.md) · [Italiano](../it/RECOVERY.md) · [日本語](../ja/RECOVERY.md) · [한국어](../ko/RECOVERY.md) · Nederlands · [Polski](../pl/RECOVERY.md) · [Português](../pt/RECOVERY.md) · [Русский](../ru/RECOVERY.md) · [Svenska](../sv/RECOVERY.md) · [ไทย](../th/RECOVERY.md) · [Türkçe](../tr/RECOVERY.md) · [Українська](../uk/RECOVERY.md) · [Tiếng Việt](../vi/RECOVERY.md) · [中文](../zh/RECOVERY.md)

---

# VDBackup, een back-up herstellen op een pc (Windows / macOS / Linux)

Je VDBackup-back-ups gebruiken **standaardformaten**, zodat je ze overal kunt openen, zonder deze
module. Een back-upmap bevat een `manifest.json`, de APK's (`*.apk.zst`) en de data-archieven
(`<item>.tar.zst`, `.tar.gz`, `.tar.lz4` of gewone `.tar`), optioneel versleuteld met een
achterliggende `.age`. Speciale, map- en `/data/adb`-back-ups zijn hetzelfde soort map, met
archieven die naar hun inhoud zijn genoemd.

**Als de data is versleuteld**, wordt de metadata ook versleuteld, zodat er niets
van uitlekt naar iemand die alleen de bestanden heeft. De map bevat dan ook
`manifest.full.age` (het volledige manifest) en twee kleine `stub.*.age`-bestanden.
`manifest.json` is in dat geval slechts een piepkleine, niet-gevoelige markering, de
echte details staan in `manifest.full.age`. Alles wat draagbaar is (de data-archieven
en `manifest.full.age`) ontsleutel je met alleen je **wachtwoordzin**, zie stap 1. De
`stub.dev.age` / `stub.pass.age`-bestanden zijn alleen de listing-cache van de module op
het apparaat, op een pc kun je ze negeren.

## Tools die je nodig kunt hebben

- **zstd**: https://github.com/facebook/zstd/releases  (macOS: `brew install zstd`, Linux: `apt install zstd`)
- **age** (alleen voor `.age`-bestanden): https://github.com/FiloSottile/age/releases
- `tar` is ingebouwd in macOS, Linux en modern Windows 10/11.
- `gzip` is overal ingebouwd, voor `.tar.gz` heb je niets extra's nodig.
- **lz4** (alleen voor `.tar.lz4`): https://github.com/lz4/lz4/releases
- **GNU tar** (alleen voor een Differentiële back-up, macOS: `brew install gnu-tar`, gebruik daarna
  `gtar`).
- **restic** (alleen voor een Momentopname-back-up): https://github.com/restic/restic/releases

## 1. Ontsleutelen (alleen als het bestand eindigt op `.age`)

Wachtwoordzin (de draagbare manier, werkt op elke pc met alleen je wachtwoordzin):

```
age -d -o data.tar.zst  data.tar.zst.age      # age will prompt for the passphrase
```

Doe hetzelfde voor elk `*.age`-bestand (APK's en data-archieven). Als de back-up
versleuteld is, ontsleutel je `manifest.full.age` op dezelfde manier om het volledige
manifest te lezen:

```
age -d -o manifest.json  manifest.full.age    # the full, readable manifest
```

## 2. Decomprimeren + uitpakken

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

`.tar` (compressie uit):

```
tar -xf data.tar
```

APK's zijn gewoon zstd-gecomprimeerde APK- (ZIP-)bestanden:

```
zstd -d base.apk.zst            # -> base.apk  (a normal installable APK)
```

## 3. Differentiële back-ups

Een Differentiële bevat alleen wat er is veranderd sinds de Volledige back-up waaruit hij is gemaakt. Pak
eerst de Volledige uit, daarna de Differentiële eroverheen, in dezelfde map en met GNU tar. Met de optie
hieronder past tar ook de verwijderingen toe:

```
tar --listed-incremental=/dev/null -xf full/data.tar
tar --listed-incremental=/dev/null -xf differential/data.tar
```

## 4. Back-ups die geen map zijn

- **Telegram:** elke back-up is één `.vdb.tar`-bestand. Pak het uit met `tar -xf` en je krijgt de
  hierboven beschreven map.
- **Momentopname (restic):** bekijk wat de repository bevat en herstel er daarna een via zijn id:

```
restic -r <repository> snapshots --tag vdbackup
restic -r <repository> restore <id> --target restored
```

- **Spiegel:** gewone bestanden, gekopieerd zoals ze zijn. Alleen de APK's zijn gecomprimeerd
  (`*.apk.zst`).
- **Export van instellingen:** `vdbackup-config-<date>.tar.zst.age`, te openen met stap 1 en 2. Hij
  bevat je opgeslagen inloggegevens, behandel hem dus als een wachtwoord.

## Notities

- Uitgepakte bestanden behouden hun relatieve paden, de SELinux-context, uid/gid en modes
  zitten binnen de tar (en worden alleen goed opnieuw toegepast wanneer je op Android terugzet).
- `manifest.json` beschrijft precies wat elk bestand is, de app-versie en de
  oorspronkelijke eigenaar/context. Het is de bron van de waarheid. Bij een versleutelde
  back-up is het volledige manifest `manifest.full.age` (ontsleutel het zoals in stap 1), de
  leesbare `manifest.json` is slechts een kleine markering en bevat geen gevoelige gegevens.
- Niets hier is gebonden aan een specifiek apparaat: dezelfde wachtwoordzin werkt op elke
  machine.

<!-- doc-footer -->

---

> _Deze documentatie is gegenereerd met Claude (Anthropic) en wordt onderhouden door VD171. Correcties en verbeteringen zijn welkom, zie [CONTRIBUTING.md](CONTRIBUTING.md)._
