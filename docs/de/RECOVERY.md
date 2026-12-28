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

> **Languages:** [English](../../module/etc/RECOVERY.md) · [العربية](../ar/RECOVERY.md) · [Čeština](../cs/RECOVERY.md) · Deutsch · [Español](../es/RECOVERY.md) · [فارسی](../fa/RECOVERY.md) · [Français](../fr/RECOVERY.md) · [हिन्दी](../hi/RECOVERY.md) · [Bahasa Indonesia](../id/RECOVERY.md) · [Italiano](../it/RECOVERY.md) · [日本語](../ja/RECOVERY.md) · [한국어](../ko/RECOVERY.md) · [Nederlands](../nl/RECOVERY.md) · [Polski](../pl/RECOVERY.md) · [Português](../pt/RECOVERY.md) · [Русский](../ru/RECOVERY.md) · [Svenska](../sv/RECOVERY.md) · [ไทย](../th/RECOVERY.md) · [Türkçe](../tr/RECOVERY.md) · [Українська](../uk/RECOVERY.md) · [Tiếng Việt](../vi/RECOVERY.md) · [中文](../zh/RECOVERY.md)

---

# VDBackup, ein Backup auf einem PC wiederherstellen (Windows / macOS / Linux)

Deine VDBackup-Backups verwenden **Standardformate**, sodass du sie überall öffnen kannst, ohne
dieses Modul. Ein Backup-Ordner enthält eine `manifest.json`, die APKs (`*.apk.zst`) und die
Datenarchive (`<item>.tar.zst`, `.tar.gz`, `.tar.lz4` oder einfaches `.tar`), optional verschlüsselt
mit einem nachgestellten `.age`. Spezial-, Ordner- und `/data/adb`-Backups sind Ordner derselben
Art, mit Archiven, die nach ihrem Inhalt benannt sind.

**Wenn die Daten verschlüsselt sind**, sind auch die Metadaten verschlüsselt, sodass nichts davon an
jemanden gelangt, der nur die Dateien hat. Der Ordner enthält dann zusätzlich `manifest.full.age`
(das vollständige Manifest) und zwei kleine `stub.*.age`-Dateien. `manifest.json` ist in diesem Fall
nur ein winziger, nicht sensibler Marker, und die eigentlichen Details stehen in
`manifest.full.age`. Alles Portable (die Datenarchive und `manifest.full.age`) wird allein mit
deiner **Passphrase** entschlüsselt, siehe Schritt 1. Die Dateien `stub.dev.age` / `stub.pass.age`
sind nur der geräteinterne Auflistungs-Cache des Moduls. Auf einem PC kannst du sie ignorieren.

## Werkzeuge, die du brauchen könntest

- **zstd**: https://github.com/facebook/zstd/releases  (macOS: `brew install zstd`, Linux: `apt install zstd`)
- **age** (nur für `.age`-Dateien): https://github.com/FiloSottile/age/releases
- `tar` ist in macOS, Linux und modernem Windows 10/11 eingebaut.
- `gzip` ist überall eingebaut, für `.tar.gz` brauchst du nichts Zusätzliches.
- **lz4** (nur für `.tar.lz4`): https://github.com/lz4/lz4/releases
- **GNU tar** (nur für ein Differenzielles Backup, macOS: `brew install gnu-tar`, dann `gtar`
  verwenden).
- **restic** (nur für ein Snapshot-Backup): https://github.com/restic/restic/releases

## 1. Entschlüsseln (nur wenn die Datei auf `.age` endet)

Passphrase (der portable Weg, funktioniert auf jedem PC allein mit deiner Passphrase):

```
age -d -o data.tar.zst  data.tar.zst.age      # age will prompt for the passphrase
```

Mach dasselbe für jede `*.age`-Datei (APKs und Datenarchive). Wenn das Backup verschlüsselt
ist, entschlüssele `manifest.full.age` auf dieselbe Weise, um das vollständige Manifest zu
lesen:

```
age -d -o manifest.json  manifest.full.age    # the full, readable manifest
```

## 2. Dekomprimieren + extrahieren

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

`.tar` (Komprimierung aus):

```
tar -xf data.tar
```

APKs sind einfach zstd-komprimierte APK-(ZIP-)Dateien:

```
zstd -d base.apk.zst            # -> base.apk  (a normal installable APK)
```

## 3. Differenzielle Backups

Ein Differenzielles enthält nur, was sich seit dem Voll-Backup geändert hat, aus dem es erstellt wurde.
Entpacke zuerst das Voll-Backup, dann das Differenzielle darüber, in denselben Ordner und mit GNU tar. Mit
der folgenden Option wendet tar auch die Löschungen an:

```
tar --listed-incremental=/dev/null -xf full/data.tar
tar --listed-incremental=/dev/null -xf differential/data.tar
```

## 4. Backups, die kein Ordner sind

- **Telegram:** jedes Backup ist eine einzelne `.vdb.tar`-Datei. Entpacke sie mit `tar -xf` und du
  erhältst den oben beschriebenen Ordner.
- **Snapshot (restic):** liste auf, was das Repository enthält, und stelle dann einen über seine id
  wieder her:

```
restic -r <repository> snapshots --tag vdbackup
restic -r <repository> restore <id> --target restored
```

- **Spiegel:** einfache Dateien, unverändert kopiert. Nur die APKs sind komprimiert (`*.apk.zst`).
- **Einstellungs-Export:** `vdbackup-config-<date>.tar.zst.age`, wird mit den Schritten 1 und 2
  geöffnet. Er enthält deine gespeicherten Zugangsdaten, behandle ihn also wie ein Passwort.

## Hinweise

- Extrahierte Dateien behalten ihre relativen Pfade, der SELinux-Kontext, uid/gid und Modi
  sind im tar (und werden erst korrekt erneut angewendet, wenn du auf Android wiederherstellst).
- `manifest.json` beschreibt genau, was jede Datei ist, die App-Version und den
  ursprünglichen Eigentümer/Kontext. Es ist die Quelle der Wahrheit. Bei einem
  verschlüsselten Backup ist das vollständige Manifest `manifest.full.age` (entschlüssele
  es wie in Schritt 1), und die Klartext-`manifest.json` ist nur ein kleiner Marker und enthält
  keine sensiblen Daten.
- Nichts hier ist an ein bestimmtes Gerät gebunden: dieselbe Passphrase funktioniert auf
  jeder Maschine.

<!-- doc-footer -->

---

> _Diese Dokumentation wurde mit Claude (Anthropic) erstellt und wird von VD171 gepflegt. Korrekturen und Verbesserungen sind willkommen, siehe [CONTRIBUTING.md](CONTRIBUTING.md)._
