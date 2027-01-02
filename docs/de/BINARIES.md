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

> **Languages:** [English](../BINARIES.md) · [العربية](../ar/BINARIES.md) · [Čeština](../cs/BINARIES.md) · Deutsch · [Español](../es/BINARIES.md) · [فارسی](../fa/BINARIES.md) · [Français](../fr/BINARIES.md) · [हिन्दी](../hi/BINARIES.md) · [Bahasa Indonesia](../id/BINARIES.md) · [Italiano](../it/BINARIES.md) · [日本語](../ja/BINARIES.md) · [한국어](../ko/BINARIES.md) · [Nederlands](../nl/BINARIES.md) · [Polski](../pl/BINARIES.md) · [Português](../pt/BINARIES.md) · [Русский](../ru/BINARIES.md) · [Svenska](../sv/BINARIES.md) · [ไทย](../th/BINARIES.md) · [Türkçe](../tr/BINARIES.md) · [Українська](../uk/BINARIES.md) · [Tiếng Việt](../vi/BINARIES.md) · [中文](../zh/BINARIES.md)

---

# Mitgelieferte Binärdateien: Herkunft und Prüfung

Datenschutz und Sicherheit sind in VDBackup nicht optional. Ein Backup-Tool läuft als root über
deine persönlichsten Daten, daher musst du genau sehen können, was darin mitgeliefert wird. Diese
Seite dokumentiert jede vorgebaute Binärdatei und Bibliothek, die das Modul mitbringt, woher jede
stammt und wie du überprüfst, dass nichts Undurchsichtiges eingeschleust wurde.

## Grundsätze

- **Nichts Undurchsichtiges.** Jede mitgelieferte Binärdatei und Bibliothek ist auf einen benannten,
  öffentlichen Upstream zurückführbar, mit erfasster exakter Version und SHA-256. Kein Blob wird
  ohne einen Eintrag mitgeliefert, den du prüfen kannst.
- **Vom Upstream geholt, nie von einem Gerät.** Native Werkzeuge stammen aus dem offiziellen
  Termux-Paket-Repository (die signierten `.deb`-Dateien unter `packages.termux.dev/apt`), nie aus
  einem auf irgendeinem Telefon installierten Termux kopiert. Fehlt eines dieser Werkzeuge, bricht
  der Build ab.
  Die Ausnahme ist das Programm `lz4`, es wird aus seinem offiziellen Quellcode kompiliert.
- **Überprüfbar.** Jeder Build nimmt die aktuellen Upstream-Pakete und hält die exakte Version,
  Adresse und SHA-256 fest, die er verwendet hat. Hole diese erfassten Quellen erneut und die Werte
  stimmen überein, solange der Upstream diese Version verfügbar hält.
- **Der Prüfpfad wird mit dem Modul mitgeliefert.** Er steht nicht nur auf der Website, er reist im
  installierten Modul mit, auf deinem Gerät, sodass du offline prüfen kannst.

## Was mitgeliefert wird und woher

| Artefakt | Quelle | Wie es gebaut wird |
|---|---|---|
| `bin/<abi>/` native Werkzeuge (`tar`, `zstd`, `gzip`, `jq`, `rclone`, `restic`, `rsync`, `ssh`/`sftp`, `age`, `age-keygen`, `script`, `sqlite3`, `curl`, `openssl`) + ihre `lib/`-Closure | Offizielles **Termux**-apt-Repo (`packages.termux.dev/apt`), offizielle `.deb`-Pakete | `.github/scripts/build_bin.sh` lädt die `.deb`-Dateien + ihre transitiven Abhängigkeiten herunter, extrahiert sie und kopiert die Binärdateien sowie nur die gemeinsam genutzten Bibliotheken, die jede benötigt |
| `bin/<abi>/abx2xml`, `bin/<abi>/xml2abx` (ABX-Konverter-Fallback) | **rhythmcache/android-xml-converter** GitHub-Release (`ABX_RELEASE`, statisches ELF) | von `build_bin.sh` aus dem fixierten Release heruntergeladen |
| `bin/<abi>/mtproto-store` (Telegram-Objektspeicher-CLI) | **VictorGabriel7Dev/mtproto-store** GitHub-Release (statische Go-Binärdatei, Asset pro ABI) | von `build_bin.sh` aus dem neuesten Release heruntergeladen (fixierter Fallback `MTPROTO_FALLBACK`, wenn die API nicht erreichbar ist), mit eigenem `PROVENANCE.json`-Eintrag |
| `bin/<abi>/lz4` (lz4-Kompressionswerkzeug) | Offizielles Quellarchiv von **lz4/lz4** (<https://github.com/lz4/lz4>), Release 1.12.0, per SHA-256 fixiert. Das Programm steht unter GPL-2.0-or-later, seine Bibliothek unter BSD-2-Clause | im Release-Workflow mit dem Android NDK aus dem offiziellen Quellcode kompiliert, eine ausführbare Datei pro ABI mit statisch eingebundener eigener Bibliothek, Quell-URL und SHA-256 des Archivs sind in `PROVENANCE.json` erfasst |
| `companion.apk` (optionaler Google-Drive-Begleiter) | **Dieses Repository**, `companion/` (Gradle/Kotlin) | von der CI aus dem Quellcode gebaut und mit dem Projektschlüssel signiert, kein vorgebauter Blob |
| `vdbackup_helper.dex` (Framework-Helfer) | **Dieses Repository**, `dex/src/` (Java) | von der CI aus dem Quellcode mit `javac` + `d8` kompiliert |

Die ersten drei Zeilen sind vorgebaute Drittanbieter-Binärdateien, die letzten beiden
werden aus Quellcode gebaut, der in diesem Repository liegt und gelesen und neu gebaut werden
kann.
Die Zeile `lz4` ist Drittanbieter-Code, der aus seinem offiziellen Quellcode kompiliert wird, keine vorgebaute Binärdatei.

> **Full- vs. lite-Editionen.** Die lite-Editionen lassen nur `rclone` und `restic` (die zwei
> größten Binärdateien) weg, um klein zu bleiben, und laden sie bei Bedarf (per SHA-256 verifiziert)
> beim ersten Nutzen eines Cloud-Ziels oder des Snapshot-Modus nach, `rsync` und `ssh`/`sftp` sind
> weiterhin vorhanden, und jede andere oben aufgeführte Binärdatei ist ebenfalls vorhanden. Die
> Full-Editionen liefern `rclone` (Cloud-Anbieter) und `restic` (Snapshots) eingebettet, sodass nie
> etwas heruntergeladen wird.

## Das Manifest auf dem Gerät: `PROVENANCE.json`

`build_bin.sh` schreibt eine `bin/<abi>/PROVENANCE.json` pro ABI. Bei der Installation behält das
Modul nur die ABI deines Geräts, sodass diese Datei auf dem Gerät unter
`/data/adb/modules/vdbackup/bin/<abi>/PROVENANCE.json` verbleibt. Sie erfasst:

- `sources`: jedes Upstream-`.deb` (Paket, Version, vollständige URL, SHA-256 des `.deb`) und
   das ABX-Release (URL, SHA-256 des Archivs).
   Auch das Quellarchiv von `lz4` wird erfasst (URL, SHA-256 des Archivs).
- `files`: jede tatsächlich unter `bin/<abi>/` mitgelieferte Datei (Pfad, Größe, SHA-256).

Du kannst es in der WebUI lesen (der Tab **Über** verlinkt darauf) oder über die Agent-API:

```sh
sh /data/adb/modules/vdbackup/scripts/helper.sh provenance
```

## Wie man prüft (Schritt für Schritt)

1. **Prüfe die mitgelieferten Dateien.** Hashe jede Datei unter `bin/<abi>/` auf deinem Gerät und
   vergleiche sie mit `files[].sha256` in `PROVENANCE.json`:
   ```sh
   cd /data/adb/modules/vdbackup/bin/<abi>
   sha256sum tar zstd jq rclone ... lib/*
   ```
2. **Prüfe die Dateien gegen den Upstream.** Lade für jeden `sources[]`-Eintrag das erfasste `.deb`
   von seiner URL herunter, bestätige, dass seine SHA-256 mit `deb_sha256` übereinstimmt, extrahiere
   es und bestätige, dass die darin enthaltenen Binärdateien/Bibliotheken zu denselben
   mitgelieferten Werten hashen. Die `.deb`-Dateien im Termux-Repo werden selbst aus dem signierten
   apt-Repository von Termux ausgeliefert.
   Bei `lz4` verweist der Eintrag auf das Quellarchiv, prüfe also die SHA-256 dieses Archivs und kompiliere es wie in Schritt 3.
3. **Von Grund auf neu bauen.** Führe `.github/scripts/build_bin.sh` selbst aus (benötigt nur
   `curl`, `ar`, `tar`, `xz`, `zstd`, `readelf` sowie das Android NDK zum Kompilieren von `lz4`) und vergleiche die Ausgabe mit dem, was
   mitgeliefert wurde. Dateien, deren Upstream seit diesem Release auf eine neuere Version
   gewechselt ist, weichen ab.
4. **Begleiter und dex.** Baue `companion/` und `dex/` aus dem Quellcode neu, die Signatur des
   Begleiters ist der Projektschlüssel (SHA-256
   `F3:F8:2B:B9:2F:2C:69:A1:75:90:1D:40:BD:65:DD:A6:8F:2B:B5:88:69:77:F5:EA:8B:BA:AA:51:40:E5:25:2B`).

## Melden

Wenn eine mitgelieferte Datei nicht zu ihrer erfassten Quelle passt, behandle es als
Sicherheitsproblem und melde es (siehe [SECURITY.md](SECURITY.md)). Genau diese Art von Abweichung
soll dieses Manifest sichtbar machen.

<!-- doc-footer -->

---

> _Diese Dokumentation wurde mit Claude (Anthropic) erstellt und wird von VD171 gepflegt. Korrekturen und Verbesserungen sind willkommen, siehe [CONTRIBUTING.md](CONTRIBUTING.md)._
