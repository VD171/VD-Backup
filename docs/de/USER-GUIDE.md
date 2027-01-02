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

> **Languages:** [English](../USER-GUIDE.md) · [العربية](../ar/USER-GUIDE.md) · [Čeština](../cs/USER-GUIDE.md) · Deutsch · [Español](../es/USER-GUIDE.md) · [فارسی](../fa/USER-GUIDE.md) · [Français](../fr/USER-GUIDE.md) · [हिन्दी](../hi/USER-GUIDE.md) · [Bahasa Indonesia](../id/USER-GUIDE.md) · [Italiano](../it/USER-GUIDE.md) · [日本語](../ja/USER-GUIDE.md) · [한국어](../ko/USER-GUIDE.md) · [Nederlands](../nl/USER-GUIDE.md) · [Polski](../pl/USER-GUIDE.md) · [Português](../pt/USER-GUIDE.md) · [Русский](../ru/USER-GUIDE.md) · [Svenska](../sv/USER-GUIDE.md) · [ไทย](../th/USER-GUIDE.md) · [Türkçe](../tr/USER-GUIDE.md) · [Українська](../uk/USER-GUIDE.md) · [Tiếng Việt](../vi/USER-GUIDE.md) · [中文](../zh/USER-GUIDE.md)

---

# VDBackup-Benutzerhandbuch

Eine vollständige, freundliche Durchführung durch VDBackup, von der Installation des Moduls
über dein erstes Backup, dessen Wiederherstellung, das Senden in die Cloud, das Planen bis
hin zum Öffnen auf einem PC Jahre später. Wenn du zuvor Swift Backup, Neo-Backup oder
Android-DataBackup genutzt hast, wird sich das vertraut anfühlen, nur dass alles an einem
Ort geschieht, ohne dass etwas "erlaubt" werden muss.

## Inhaltsverzeichnis

- [1. Was VDBackup ist](#1-was-vdbackup-ist)
- [2. Voraussetzungen](#2-voraussetzungen)
- [3. Installation und erster Start](#3-installation-und-erster-start)
- [4. Die WebUI-Tour](#4-die-webui-tour)
- [5. Ein Backup erstellen](#5-ein-backup-erstellen)
  - [5.1 Auswählen, was gesichert werden soll](#51-auswählen-was-gesichert-werden-soll)
  - [5.2 Backup-Modi: Voll, Snapshot, Spiegel, Differenziell](#52-backup-modi-voll-snapshot-spiegel-differenziell)
  - [5.3 Komprimierung](#53-komprimierung)
  - [5.4 Verschlüsselung](#54-verschlüsselung)
  - [5.5 Nach dem Backup überprüfen und Testlauf](#55-nach-dem-backup-überprüfen-und-testlauf)
  - [5.6 Spezial-Backups (Nachrichten, Anrufliste, WLAN, Bluetooth, Kalender, Hintergrundbild, DNS, Systemeinstellungen)](#56-spezial-backups-nachrichten-anrufliste-wlan-bluetooth-kalender-hintergrundbild-dns-systemeinstellungen)
  - [5.7 Eigenständige Backups von Ordnern und Dateien](#57-eigenständige-backups-von-ordnern-und-dateien)
  - [5.8 Systemdateien (/data/adb)](#58-systemdateien-dataadb)
  - [5.9 An das Gerät gebundene App-Geheimnisse (KeyStore)](#59-an-das-gerät-gebundene-app-geheimnisse-keystore)
  - [5.10 KeyStore-Tresor (fortgeschritten)](#510-keystore-tresor-fortgeschritten)
  - [5.11 Gespeicherte Backups auf Beschädigung prüfen (Integritätsdurchlauf)](#511-gespeicherte-backups-auf-beschädigung-prüfen-integritätsdurchlauf)
  - [5.12 Spezialdaten auf ein anderes Gerät importieren](#512-spezialdaten-auf-ein-anderes-gerät-importieren)
- [6. Ein Backup wiederherstellen](#6-ein-backup-wiederherstellen)
- [7. Ziele: lokal und remote](#7-ziele-lokal-und-remote)
  - [7.1 Deine Einstellungen sichern](#71-deine-einstellungen-sichern)
- [8. Planung und Aufbewahrung](#8-planung-und-aufbewahrung)
- [9. Hereinmigrieren: Neo-Backup und Android-DataBackup importieren](#9-hereinmigrieren-neo-backup-und-android-databackup-importieren)
- [10. SSAID (Geräte-ANDROID_ID)](#10-ssaid-geräte-android_id)
- [11. Portabilität: Backups auf einem PC öffnen](#11-portabilität-backups-auf-einem-pc-öffnen)
- [12. VDBackup von einem KI-Assistenten aus steuern](#12-vdbackup-von-einem-ki-assistenten-aus-steuern)
- [13. Fehlerbehebung und FAQ](#13-fehlerbehebung-und-faq)
- [14. Deinstallation](#14-deinstallation)

---

## 1. Was VDBackup ist

VDBackup ist ein root-Modul mit einer integrierten WebUI, das deine Apps und ihre Daten
sichert und wiederherstellt. Es ist als der offene, root-native Nachfolger von Swift Backup,
Neo-Backup und Android-DataBackup konzipiert: Es zielt darauf ab, die Vereinigung dessen zu
leisten, was diese Werkzeuge tun, an einem einzigen Ort, und es kann sogar deine bestehenden
Neo-Backup- und Android-DataBackup-Backups importieren, sodass du umziehen kannst, ohne etwas
zu verlieren.

Der entscheidende Unterschied zu einer gewöhnlichen Backup-App: VDBackup läuft **vollständig
aus der WebUI deines root-Managers**, und das Modul ist bereits root. Es gibt keine Begleit-App
zu installieren für die Kernfunktionen, keine "su gewähren"-Aufforderung zu bestätigen und
nichts einzuschalten. Du öffnest die WebUI, wählst aus, was gesichert werden soll, und führst
es aus.

Alles, was VDBackup erzeugt, verwendet **Standardformate** (tar, gzip, zstd, lz4, age,
restic), sodass deine Backups nie an das Modul gebunden und nie an dein spezielles Gerät
gekoppelt sind. Siehe [Abschnitt 11](#11-portabilität-backups-auf-einem-pc-öffnen).

## Screenshots

| Start | Apps | Zeitplan |
|:---:|:---:|:---:|
| ![Start](../screenshots/de/home-dark.png) | ![Apps](../screenshots/de/apps-dark.png) | ![Zeitplan](../screenshots/de/schedule-dark.png) |
| **Ziele** | **Einstellungen** | **Aktivitätsprotokoll** |
| ![Ziele](../screenshots/de/destinations-dark.png) | ![Einstellungen](../screenshots/de/settings-dark.png) | ![Aktivitätsprotokoll](../screenshots/de/activitylog-dark.png) |

## 2. Voraussetzungen

- **Ein gerootetes Android-Gerät**, verwaltet von **KernelSU**, **APatch** oder **Magisk**.
  VDBackup wird als Modul aus diesem Manager installiert.
- **Android 8.0 oder neuer.**
- Genügend freier Speicher für deine Backups (lokale Backups liegen in `/sdcard/VDBackup`, siehe
  [Abschnitt 3](#3-installation-und-erster-start)).
- Sonst nichts. Das Modul bündelt die benötigten Binärdateien (tar, zstd, age, rclone, rsync, ssh,
  restic und einige mehr, die **lite**-Edition holt rclone und restic bei der ersten Nutzung),
  sodass **lokales Backup und Restore vollständig offline funktionieren**.

Einige feingranulare Extras (AppOps, SSAID, ein paar privilegierte Systembits) stützen sich auf
das Android-Framework, das Modul handhabt diese intern, mit einem reinen Shell-Fallback, und
sie degradieren elegant, wenn sie auf deinem Gerät nicht verfügbar sind.

## 3. Installation und erster Start

1. Lade das Zip des neuesten Releases herunter (`VD-Backup-<ver>-<edition>.zip`, welches, steht
   weiter unten).
2. Flashe in deinem KernelSU-/APatch-/Magisk-Manager die Modul-Zip wie jedes andere Modul.
3. Es ist sofort nutzbar, **kein Neustart nötig**. (Nur manche Wiederherstellungen verlangen einen,
   etwa SSAID, Spezialdaten und der KeyStore-Tresor, und der jeweilige Abschnitt weist darauf hin.)
4. Öffne die **WebUI** des Moduls aus dem Manager. Das ist die gesamte Oberfläche.

**Welche Edition herunterladen.** Jedes Release wird als mehrere flashbare Zip-Editionen ausgeliefert, sodass du nur herunterlädst, was du brauchst. Wähle eine:

- **`VD-Backup-<ver>-universal-full.zip`**: jede CPU-Architektur und jede Binärdatei eingebettet, einschließlich `rclone` (Cloud-Anbieter: Google Drive, S3 und 70+ weitere rclone-Backends) und `restic` (deduplizierte Snapshots). Vollständig offline, nie wird etwas heruntergeladen. Funktioniert auf jedem Gerät. Größter Download.
- **`VD-Backup-<ver>-universal-lite.zip`**: jede Architektur, aber **ohne** die zwei größten
  Binärdateien (`rclone` und `restic`). Das kleinste Zip, das auf jedem Gerät
  läuft, erledigt weiterhin lokale Backups und
  einen lokalen **Spiegel** ohne jeden Download, mit portabler `age`-Verschlüsselung. Beim ersten
  Mal, wenn du ein Cloud-Ziel (`rclone`) oder den Snapshot-Modus (`restic`) nutzt, bietet die WebUI
  an, dieses kleine, architekturspezifische Add-on einmalig herunterzuladen (per SHA-256
  verifiziert) und zwischenzuspeichern. Danach laufen auch diese Funktionen.
- **`VD-Backup-<ver>-<abi>-full.zip`** (eine von `arm64-v8a`, `armeabi-v7a`, `x86`, `x86_64`), eine einzige Architektur mit jeder Binärdatei eingebettet (dieselben Funktionen wie `universal-full`, aber nur für die Architektur deines Geräts, also viel kleiner). Auf einem ARM-Telefon ist es der kleinste Download von allen.

Wenn du die Architektur deines Geräts kennst und alles eingebettet willst, wähle die passende **`<abi>-full`** (die meisten Telefone sind **`arm64-v8a`**). Wenn du ein einziges Zip willst, das auf jedem Gerät läuft, und nichts gegen einen einmaligen, per SHA-256 verifizierten Download beim ersten Nutzen von Cloud-Anbietern (`rclone`) oder Snapshots (`restic`) hast, wähle **`universal-lite`**. Wenn du alles eingebettet ohne jeden Download (offline / Wiederherstellung) willst und dir bei der Architektur nicht sicher bist, wähle eine **full**-Edition. Bei der Installation behält das Modul unabhängig von der geflashten Edition nur die Architektur deines Geräts.

Beim ersten Start legt das Modul eine Standardkonfiguration an (nur falls noch keine existiert),
sodass deine Einstellungen über Modul-Updates hinweg erhalten bleiben.

**Wo der Zustand lebt.** VDBackups Arbeitsdaten (deine Konfiguration, geplante Aufträge,
gespeicherte Ziele, Protokolle und Audit-Trail sowie der Staging-Bereich) liegen unter:

```
/data/adb/vdbackup/
```

Passwörter, Passphrasen, Cloud-Anmeldungen und der Geräteschlüssel werden getrennt aufbewahrt, in
`/data/misc_ce/0/vdbackup`, das gesperrt bleibt, bis du das Gerät nach einem Neustart zum ersten Mal
entsperrst.

**Wo Backups leben.** Die Backups selbst werden in benutzersichtbaren, zugangsdaten-verschlüsselten
Speicher geschrieben (sodass sie erst lesbar sind, nachdem du das Gerät entsperrt hast, und
sie das Deinstallieren des Moduls überleben), ein Ordner pro Android-Benutzer:

```
/sdcard/VDBackup/            (= /data/media/<user>/VDBackup)
```

Behalte das aus zwei Gründen im Kopf: Backups belegen Platz unter `/sdcard/VDBackup`, und
`/data/adb/vdbackup/logs/` ist der Ort, an dem du nachschaust, wenn etwas schiefgeht.

## 4. Die WebUI-Tour

Die WebUI ist in einige wenige Tabs gegliedert:

- **Apps**: beginnt mit einer Übersicht deiner Backups (Apps, Backups, Ordner und geplante Aufträge)
  und einem Speicherbalken, der zeigt, wie viel Platz sie im Vergleich zum freien Speicher belegen.
  Darunter steht die Liste der installierten Apps (Benutzer und System), jede mit ihrem echten
  Namen, ihrem Paketnamen und ihrem Symbol angezeigt (Symbole laden verzögert und werden
  zwischengespeichert, sodass die Liste reaktionsschnell bleibt). Die Schaltfläche in einer Zeile
  sichert die App, ein Tippen auf die Zeile öffnet den Backup-Verlauf dieser App, wo du jedes
  frühere Backup wiederherstellen kannst. Du kannst die Liste nach **Backup-Zustand** filtern, nicht
  gesichert, gesichert, oder seit dem letzten Backup aktualisiert, und jede Zeile trägt ein kleines
  Badge für ihren Zustand, sodass die Apps, die noch ein Backup brauchen, oder ein frisches nach
  einem Update, leicht zu finden sind. **Auswählen** sichert mehrere Apps auf einmal.
- **Backups**: die Backups, die du bereits hast, jedes zeigt den App-Namen in einer Zeile und das
  Paket in der nächsten. Tippe auf ein Backup, um seine vollständigen Details zu sehen (Version,
  Datum, Größe, enthaltene Elemente, Berechtigungszählungen und das Gerät, von dem es stammt). Hier
  stellst du auch wieder her, führst einen Wiederherstellungstest aus, löschst ein Backup oder importierst
  Backups aus Neo-Backup oder Android-DataBackup. Du kannst einem Backup auch einen Namen und Tags
  geben und danach suchen, und eines **Anheften**, damit die keep-N-Aufbewahrung es nie entfernt.
- **Ziele**: verwalte, wohin Backups gehen: lokaler Speicher plus beliebige Remote-Ziele, die
  du hinzufügst (siehe [Abschnitt 7](#7-ziele-lokal-und-remote)). Du kannst ein Ziel
  hier testen, bevor du dich darauf verlässt.
- **Einstellungen**: eine Themenauswahl (System, Dunkel oder Hell), eine Akzentfarbauswahl
  (Voreinstellungen, eine eigene Farbe oder Zurücksetzen), eine Sprachauswahl (die Oberfläche wird
  für Arabisch und Persisch von rechts nach links dargestellt), ein Schieberegler für die
  Oberflächenskalierung, mit dem du die gesamte Oberfläche (Kopfzeile, Inhalt und untere Navigation
  zusammen) von 85% bis 120% skalierst (100% ist die Voreinstellung), für Bildschirme
  unterschiedlicher Pixeldichte, Standardwerte für neue Aufträge (Standardkomprimierung, Überprüfung
  an/aus, Standardverschlüsselung), die Netzwerkrichtlinie für Cloud-Transfers (siehe [Abschnitt
  7](#7-ziele-lokal-und-remote)), Auto-Backup und die Liste ausgeschlossener Apps, die
  Installationsquellen-Option, eine Standard-Passphrase, Voreinstellungen, die Prüfung der Backups
  auf Beschädigung, der Export der Einstellungen und ein Zurücksetzen. Ein/Aus-Einstellungen
  verwenden Umschalter im Android-Stil.
- **Zeitplan**: deine geplanten Aufträge, das Formular zum Hinzufügen und das Aktivitätsprotokoll
  (siehe [Abschnitt 8](#8-planung-und-aufbewahrung)).
- **Aktualisierungen**: der eigene Updater des Moduls und seine Optionen, dazu **Nach Updates
  suchen**, das meldet, ob eine neuere Version veröffentlicht wurde. Der Updater lädt nur die
  geänderten Dateien herunter und wendet sie ohne Flashen an. Er läuft von selbst beim Booten und
  beim Öffnen der WebUI, und beides kannst du hier ausschalten. Ein neueres Zip in deinem
  Root-Manager zu flashen funktioniert ebenfalls.
- **Über**: Version, Links, die zugehörigen VD-Module (Siehe auch) und das Audit-Manifest der
  gebündelten Binärdateien.

Die App sucht außerdem bei jedem Öffnen von selbst nach einer neueren Version (höchstens einmal pro
Stunde) und zeigt das Update-Banner im Tab **Aktualisierungen** nur, wenn es eine gibt, sie bleibt
still, wenn du auf dem neuesten Stand oder offline bist.

Bestätigungen und Meldungen nutzen App-interne Dialoge (nicht die alten System-Pop-ups), und
eine Wiederherstellung oder ein Import bittet dich zu bestätigen, dass die aktuellen App-Daten
überschrieben werden, bevor er fortfährt.

Backups und Wiederherstellungen laufen **abgekoppelt** als Hintergrund-root-Prozess. Du kannst
die WebUI schließen oder sogar den root-Manager schließen, und die Operation läuft weiter. Wenn
du zurückkommst, hängt sich die WebUI wieder an und zeigt den Live-Fortschritt mit einem
lokalisierten Phasen-Label. Bei einem laufenden Auftrag zeigt die Fortschrittskarte außerdem
die Live-Übertragungsgeschwindigkeit und die geschätzte Restzeit sowie einen Elementzähler
(zum Beispiel "12 von 40") mit dem Namen des aktuellen Elements. Auf ROMs, die
Shell-Benachrichtigungen durchreichen, erhältst du
außerdem eine Android-Benachrichtigung, wenn ein Auftrag startet und endet, in jedem Fall ist
die App-interne Fortschrittskarte der verlässliche Indikator.

## 5. Ein Backup erstellen

Der grundlegende Ablauf: öffne **Apps**, wähle eine App, wähle aus, was einbezogen werden soll,
wähle einen Modus, stelle Komprimierung und (optional) Verschlüsselung ein, dann führe aus. Der
Fortschritt erscheint live, und eine Benachrichtigung sagt dir, wann er fertig ist.

Während ein Backup oder eine Wiederherstellung läuft, hat ihre Fortschrittskarte eine Schaltfläche
**Abbrechen**. Das Abbrechen eines Backups stoppt es und entfernt jede teilweise Kopie, die es
begonnen hatte, sodass nichts halb Geschriebenes zurückbleibt. Das Abbrechen einer Wiederherstellung
stoppt sie ebenfalls, aber die App bleibt möglicherweise teilweise wiederhergestellt, daher warnt
dich VDBackup zuerst, führe die Wiederherstellung erneut aus, um sie abzuschließen. In beiden Fällen
wird die Operation danach als abgebrochen gemeldet und bleibt nie hängen.

Im Backup-Dialog kannst du auch das **Ziel** dieses Backups wählen, lokaler Speicher oder ein von dir hinzugefügtes Cloud-/Remote-Ziel, ohne vorher das Standardziel in den Einstellungen zu ändern.

VDBackup führt während eines Backups zwei automatische Schutzmaßnahmen aus, beide in den Einstellungen standardmäßig an. **"Zum Abkühlen pausieren, wenn das Gerät heiß wird"** lässt einen langen Vorgang durchatmen und wartet, bis das Gerät abkühlt, wenn es wirklich heiß ist, sodass ein großes Backup das Telefon nie überhitzt, nur das Tempo ändert sich, nie die Originaltreue. **"Freien Speicher vor einer Stapelsicherung prüfen"** schätzt, was eine Mehr-App-Sicherung benötigt, und stoppt am Anfang statt auf halbem Weg, falls der Speicher nicht ausreicht.

Einige weitere Schalter in den Einstellungen regeln, wie Backups laufen. **"App-Caches in Backups
einbeziehen"** ist standardmäßig aus, weil die App ihre Caches neu aufbaut und sie das Backup nur
größer machen. **"Zeitlimit pro App in einem Stapel (Sekunden)"** überspringt eine App, die zu lange
braucht, damit der Rest des Stapels weiterläuft (standardmäßig 1800, 0 schaltet es aus). **"Apps
nach einem Backup erneut öffnen"** startet die App nach einem einzelnen Backup wieder, wenn sie
vorher lief.

### 5.1 Auswählen, was gesichert werden soll

Für jede App kannst du eine beliebige Kombination dieser Elemente einbeziehen:

| Element | Was es ist |
|------|-----------|
| **APK** | Die installierte App selbst (Basis-APK + etwaige Split-APKs). |
| **data** | Die privaten Daten der App (`/data/data`). Das sind die üblichen "App-Daten". |
| **device-protected data** | Direct-Boot-/gerätegeschützter Speicher (`/data/user_de`). Manche Apps legen hier Einstellungen ab. |
| **external** | Die externen Daten der App unter `Android/data`. |
| **OBB** | Die OBB-Erweiterungsdateien der App (`Android/obb`), von manchen Spielen genutzt. |
| **media** | Die Medien der App unter `Android/media`. |

Ein guter Standard für "diese App vollständig sichern" ist, sie alle einzubeziehen. Wenn du nur
die Daten möchtest (zum Beispiel, um einen Spielstand zu verschieben), kannst du das APK und die
großen OBB-/Medien-Elemente abwählen.

VDBackup bewahrt außerdem die Dinge, die eine Wiederherstellung originalgetreu machen:
SELinux-Kontexte, uid/gid-Eigentümerschaft, Dateimodi, erweiterte Attribute (xattr) und
Capabilities.

Bei manchen ROMs kannst du das Netzwerk für eine einzelne App sperren. **Netzwerkrichtlinie pro App
einbeziehen** in den Einstellungen sichert diese Wahl und wendet sie bei der Wiederherstellung
wieder an. Das ist optional und standardmäßig aus, wie SSAID.

### 5.2 Backup-Modi: Voll, Snapshot, Spiegel, Differenziell

VDBackup bietet vier Modi. Die WebUI wählt **Voll** vor, was für die meisten Menschen die
richtige Wahl ist.

- **Voll**: ein vollständiges, eigenständiges, portables Backup, geschrieben als `tar.zst`
  (oder deine gewählte Komprimierung). Jeder Lauf erzeugt ein alleinstehendes Backup, das du
  überallhin kopieren und auf einem PC öffnen kannst. Am besten für: einen sauberen, portablen
  Snapshot einer App, den du archivieren und herumbewegen kannst. Das ist der Standard und die
  portabelste Option.
- **Snapshot**: inkrementell und versioniert, gestützt auf `restic`. Jeder Lauf fügt einem
  Repository einen neuen Zeitpunkt-Snapshot hinzu, speichert nur das Geänderte und
  dedupliziert über Snapshots hinweg. Am besten für: einen laufenden Verlauf einer App zu
  führen, ohne bei jedem Lauf die volle Größe zu zahlen.
- **Spiegel**: eine 1:1-Synchronisierung der Live-Daten zum Ziel, gestützt auf `rclone`/`rsync`.
  Es hält das Ziel identisch mit dem, was gerade jetzt auf dem Gerät ist (geänderte Dateien
  werden kopiert, entfernte Dateien werden am Ziel gelöscht). Am besten für: eine schnelle,
  stets aktuelle Kopie, zum Beispiel zu einem Cloud-Remote. Beachte, dass das APK auch in
  einem Spiegel komprimiert gespeichert wird, nie roh. Ein Spiegel ist **nicht verschlüsselt**, seine
  Dateien bleiben am Ziel lesbar, daher wird er bei eingeschalteter Verschlüsselung abgelehnt statt
  geschrieben.
- **Differenziell**: nur das, was sich seit dem letzten lokalen **Voll**-Backup geändert hat,
  geschrieben als standardmäßiges inkrementelles `tar`, komprimiert wie ein Voll-Backup, das sich auf einem PC ohne restic öffnen lässt. Eine
  Wiederherstellung legt zuerst das Basis-Voll-Backup an und wendet dann das Differenzielle
  darüber an. Am besten für: eine schnelle, kleine Ergänzung zwischen Voll-Backups. Verfügbar
  für lokale, unverschlüsselte Backups (es braucht das Basis-Voll-Backup und seinen vorhandenen
  Änderungsindex).

### 5.3 Komprimierung

Du kannst die Komprimierung für ein Voll-Backup wählen:

- **keine**: keine Komprimierung (am schnellsten, am größten).
- **lz4**: sehr schnell, leichte Komprimierung.
- **zstd**: der Standard, eine starke Balance aus Geschwindigkeit und Verhältnis. Du kannst
  auch eine Stufe wählen (zum Beispiel eine höhere Stufe für eine kleinere Datei).
- **gzip**: der **"Kompatibilitätsmodus"**. gzip lässt sich mit eingebauten Werkzeugen auf
  praktisch jedem Computer und in den meisten Dateimanagern öffnen, ohne dass etwas Zusätzliches
  zu installieren ist. Wähle dies, wenn dir am wichtigsten ist, das Archiv überall öffnen zu
  können.

Wenn du nichts wählst, verwendet VDBackup seinen konfigurierten Standard (zstd auf einer
sinnvollen Stufe).

### 5.4 Verschlüsselung

Verschlüsselung ist **optional** und portabel. VDBackup verschlüsselt mit **age** unter
Verwendung einer Passphrase (scrypt), was speziell wegen der Portabilität gewählt wurde: jedes
standardmäßige `age`-Werkzeug auf jedem Betriebssystem kann dein Backup allein mit der
Passphrase entschlüsseln. Verschlüsselung ist **nie** an die Hardware-Schlüssel deines Geräts
gebunden, sodass ein verschlüsseltes Backup auf einem anderen Gerät wiederhergestellt und auf
einem PC geöffnet werden kann.

Wenn ein Backup verschlüsselt ist, werden auch seine **Metadaten versiegelt**, die
Berechtigungen, die App-Bezeichnung, die Dateigrößen und die Dateiliste sind alle
verschlüsselt, sodass jemand, der nur die Dateien in die Hände bekommt (eine Cloud-Kopie,
eine entnommene SD-Karte), nichts daraus erfährt. Die WebUI listet deine verschlüsselten
Backups weiterhin sofort auf, weil ein kleiner Auflistungs-Stub verschlüsselt mit einem
nur-geräteeigenen Schlüssel vorgehalten wird, und ein auf ein anderes Gerät verschobenes Backup
bleibt dort auflistbar, sobald du seine Passphrase eingibst. Nur der Paketname der App bleibt
im Ordnernamen sichtbar, sodass die Backups portabel und einfach zu verwalten bleiben.

Um Verschlüsselung zu nutzen, schalte **Daten verschlüsseln** in den Einstellungen ein und gib beim
Sichern eine Passphrase ein. Wenn du sie nicht jedes Mal eintippen möchtest, speichere eine
**Standard-Passphrase** in den Einstellungen, und eine App kann stattdessen ihre eigene Passphrase
haben (**Elemente und Tags pro App**). Ist die Verschlüsselung an und keine Passphrase verfügbar,
oder lässt sich der Modus nicht verschlüsseln (Spiegel und Differenziell), stoppt das Backup mit einem Fehler. Es wird nie unverschlüsselt geschrieben. Die Passphrase ist das,
was das Backup schützt, also wähle eine starke, es gibt keinen Hardware-Schlüssel und keine
Wiederherstellungs-Hintertür.
Beim Erstellen eines Backups gibst du sie zweimal ein, damit dich ein Tippfehler nicht aussperrt.

**Die APK-Regel (wichtig):**

- Das **APK wird immer komprimiert gespeichert**, nie roh, um Platz zu sparen.
- Das **APK wird standardmäßig nicht verschlüsselt**, da das APK einer App öffentlicher Inhalt ist.
- APK-Verschlüsselung und Datenverschlüsselung sind **unabhängige Schalter**. Das Einschalten
  der Datenverschlüsselung verschlüsselt das APK **nicht**. Wenn du ausdrücklich möchtest, dass
  auch das APK verschlüsselt wird, aktiviere den APK-Verschlüsselungsschalter explizit.

### 5.5 Nach dem Backup überprüfen und Testlauf

Zwei Sicherheitsoptionen helfen dir, einem Backup zu vertrauen, bevor du dich darauf verlässt:

- **Nach dem Backup überprüfen**: nach dem Schreiben re-hasht VDBackup jedes Datenarchiv und prüft es gegen das
  Manifest. Dies ist **standardmäßig an für Voll**-Backups. Wenn eine Datei nicht übereinstimmt,
  schlägt der Auftrag mit einem klaren Fehler fehl, statt dir ein stillschweigend beschädigtes
  Backup zu hinterlassen.
- **Testlauf (nur Schätzung)**: plant den Auftrag und meldet die Größen, die er erzeugen würde, **ohne etwas zu
  schreiben**. Nutze es, um Platz abzuschätzen oder deine Elementauswahl zu prüfen, bevor du die
  echte Sache ausführst.

Wenn ein Voll-Backup an ein **rclone**-Remote geht, fügt VDBackup zwei weitere Absicherungen hinzu.
Es führt einen abschließenden **prüfsummenverifizierten** Schritt aus, der die hochgeladene Kopie
erneut gegen das Original auf dem Remote prüft, und lässt den Auftrag fehlschlagen (statt eine
beschädigte Kopie in der Cloud zu hinterlassen), wenn sie nicht übereinstimmen. Und vor einem
Voll-Upload prüft es den **freien Speicher** des Remotes und stoppt frühzeitig mit einem klaren
**"nicht genug Speicherplatz"**-Fehler, wenn das Backup nicht passen würde, statt das Remote zu
füllen und auf halbem Weg zu scheitern. (Eine Prüfung wird übersprungen, wenn das Remote seinen
freien Speicher nicht meldet oder keinen gemeinsamen Prüfsummentyp hat. Das Backup selbst läuft trotzdem.)

### 5.6 Spezial-Backups (Nachrichten, Anrufliste, WLAN, Bluetooth, Kalender, Hintergrundbild, DNS, Systemeinstellungen)

Unterhalb der App-Listen im **Backups**-Tab decken **Spezielle Backups** systemweite Daten ab, die
nicht an eine einzelne App gebunden sind. Wähle die Kategorien und sichere sie, sie werden mit
derselben SELinux-/xattr-Bewahrung und optionalen Verschlüsselung wie App-Backups archiviert. Die
Auswahl **Ziel** dort bestimmt, wohin sie geschrieben werden und welche die Liste zeigt: den
internen Speicher oder einen lokalen Ordner, den du unter Ziele hinzugefügt hast, etwa auf einer
SD-Karte. Die Karte muss eingelegt sein, und Cloud-Ziele stehen für Spezial-Backups nicht zur
Verfügung. Die Kategorien sind:

| Kategorie | Was es ist |
|----------|-----------|
| **Nachrichten (SMS/MMS)** | Deine Textnachrichten. |
| **RCS-Chat (Google Messages)** | Deine RCS-Chats aus Google Messages, als Rohkopie (wird auf demselben Gerät wiederhergestellt) plus ein lesbarer Export. |
| **Kontakte und Anrufliste** | Deine Kontakte und dein Anrufverlauf. |
| **Wi-Fi-Netzwerke** | Deine gespeicherten WLAN-Netzwerke. |
| **Bluetooth** | Deine Bluetooth-Kopplungen. |
| **Kalender** | Der Kalender-Provider (App und Daten). Außerdem wird eine **portable `calendar.json`** geschrieben, sodass deine Termine auf einem PC ohne das Modul lesbar sind. |
| **Hintergrundbild** | Dein Start- und Sperrbildschirm-Hintergrund samt `wallpaper_info.xml`, als rohes Bild gespeichert. |
| **DNS** | Dein privater DNS-Modus und -Server. |
| **Systemeinstellungen** | Ein vollständiger Dump der system-, global- und secure-Einstellungen des Geräts. |

Für Nachrichten, Anrufliste, Kontakte und Kalender wird außerdem eine **portable Kopie** (öffenbares JSON)
geschrieben, sodass du eine geräteübergreifende Kopie hast, die du auf einem PC ohne das Modul lesen
kannst.

**Systemeinstellungen sind Opt-in und überschreiben bei der Wiederherstellung deine Geräteeinstellungen.**
Genau wie SSAID (siehe [Abschnitt 10](#10-ssaid-geräte-android_id)) ist die Kategorie **Systemeinstellungen** die
sensibelste: ihre Wiederherstellung überschreibt deine geräteweiten Einstellungen, daher ist sie aus,
es sei denn, du wählst sie bewusst, bittet dich zuerst um Bestätigung und wird in das
Aktivitätsprotokoll geschrieben.
Was zum Gerät selbst gehört, wird nie geschrieben: seine IDs, USB-Debugging, die App-Überprüfung und der Einrichtungsstatus.

Das Wiederherstellen eines Spezial-Backups überschreibt Live-Systemdaten und braucht einen Neustart,
daher ist es hinter einer auffälligen Bestätigung abgesichert und auf demselben Gerät und derselben
ROM zuverlässig. Wiederherstellungen sind **idempotent**: die rohen Kategorien (Nachrichten, Kontakte,
WLAN, Bluetooth, Kalender) werden wiederhergestellt, indem die Daten **ersetzt** statt zusammengeführt
werden, sodass das zweimalige Wiederherstellen desselben Backups nie Duplikate erzeugt, und DNS sowie
Systemeinstellungen werden einfach erneut angewendet.

### 5.7 Eigenständige Backups von Ordnern und Dateien

Manchmal möchtest du einen einfachen Ordner oder eine Datei sichern, die keine App ist, einen
Kameraordner, ein Dokumentenverzeichnis, eine einzelne Datenbank. VDBackup kann **jeden absoluten
Pfad** auf dem geteilten Speicher, auf einer SD-Karte oder einem USB-Laufwerk oder unter `/data`
sichern, mit demselben portablen Format wie ein App-Backup: ein `tar.zst`-Archiv plus eine
`manifest.json`, SHA-256-versiegelt, mit einer RECOVERY-Notiz, wenn du es verschlüsselst. Diese
Pfad-Backups werden getrennt gehalten, unter einem `.paths`-Ordner in deinem Backup-Verzeichnis.

- **Wähle einen Pfad und sichere ihn.** Die Quelle muss ein absoluter Pfad unter einem der erlaubten
  Orte sein (`/storage/emulated`, `/data/media`, `/sdcard`, `/data` oder eine eingehängte SD-Karte
  oder ein USB-Laufwerk). Pfade, die mit `..` auszubrechen versuchen, werden abgelehnt.
  Ebenso ein Pfad, der sich später nicht wiederherstellen ließe: das gesamte Stammverzeichnis eines
  Speichers oder alles unter `/data/adb` (nutze dafür
  [Systemdateien](#58-systemdateien-dataadb)).
- **Das Wiederherstellen schreibt an den ursprünglichen Ort zurück**, daher ist es wie jede
  Wiederherstellung destruktiv und bittet dich zu **bestätigen**, bevor es irgendetwas überschreibt.
- Wie App-Backups laufen Pfad-Backups und -Wiederherstellungen **abgekoppelt** mit Live-Fortschritt,
  nutzen deine gewählte Komprimierung und können mit einer Passphrase verschlüsselt werden.

### 5.8 Systemdateien (`/data/adb`)

`/data/adb` ist der Ort, an dem dein root-Manager installierte Module, ihre Daten und ihre Konfiguration
aufbewahrt, die root-Umgebung selbst. VDBackup kann dies sichern, ganz oder teilweise, sodass du deine
root-Einrichtung über ein Löschen oder einen ROM-Wechsel mitnimmst.

- **Ganz oder selektiv.** Sichere ganz `/data/adb`, oder öffne den Dateibaum und wähle genau die Ordner
  und Dateien, die du willst, ein halb angekreuzter Ordner umfasst nur die Kinder, die du angehakt hast.
- **Alles bleibt in deiner Hand.** Der Baum ist neutral, nichts ist vorausgewählt oder versteckt, außer
  VDBackups eigenen Arbeitsdateien, die sonst nur sich selbst sichern würden. Komprimierung und
  Verschlüsselung sind dieselben portablen Optionen wie bei jedem anderen Backup.
- **Die Wiederherstellung hält root funktionsfähig.** Jede Datei wird mit ihrem ursprünglichen Eigentümer,
  ihrer Gruppe, ihrem Modus und SELinux-Kontext zurückgeschrieben, eine Datei nach der anderen, über den
  lebenden Baum (nie ein pauschales Löschen), sodass die unterschiedlichen Kontexte unter `/data/adb`
  erhalten bleiben und dein root-Manager weiterhin bootet.
- **Fortgeschritten.** Dies berührt die root-Umgebung direkt. Das Wiederherstellen ist destruktiv und
  bittet dich zu bestätigen, eine selektive Wiederherstellung schreibt nur die von dir gewählten Pfade zurück.
  Bevor es irgendetwas überschreibt, erstellt VDBackup einen Rollback-Snapshot genau der Pfade, die es
  berührt, außerhalb von `/data/adb` aufbewahrt, sodass die Wiederherstellung rückgängig gemacht werden
  kann, und wenn dieser Snapshot nicht erstellt werden kann, stoppt die Wiederherstellung, statt
  unwiederbringlich zu überschreiben.
  Ist das Backup verschlüsselt, wird der Rollback-Snapshot mit derselben Passphrase verschlüsselt.

### 5.9 An das Gerät gebundene App-Geheimnisse (KeyStore)

Manche Apps bewahren ihre sensibelsten Daten, Anmeldungen, Token, Sitzungsschlüssel, hinter einem
**Android-KeyStore**-Schlüssel auf, und manche führen ein **Konto** in Androids eigener Liste.
Beides liegt **außerhalb des Datenordners der App**. Ein **verschlüsseltes Backup** und ein
**Snapshot** nehmen auch das mit, und eine Wiederherstellung bringt es ohne Neustart zurück. Jeder
Schlüssel wird danach einmal ausprobiert, so wie die App selbst ihn benutzen würde, das Ergebnis,
das du siehst, ist also geprüft und nicht nur angenommen.

Was eine Wiederherstellung nicht zurückbringen kann:

- **Schlüssel auf einem anderen Gerät.** Ein Schlüssel, den die sichere Hardware des Geräts
  erzeugt hat, funktioniert nur auf dem Gerät, das ihn erzeugt hat. VDBackup entfernt die, die
  nicht funktionieren, damit die App neue erzeugt, und sagt dir, dass **du dich eventuell erneut
  anmelden musst**.
- **An die Bildschirmsperre gebundene Schlüssel**, nachdem das Gerät formatiert wurde.
- **Backups ohne Verschlüsselung und Spiegel.** Schlüssel und Kontopasswörter werden nie im
  Klartext geschrieben. Schalte die Verschlüsselung ein, um sie mitzunehmen.
- **Die eigenen Dienste von Google.** Ihre Schlüssel und Konten gehören zur Registrierung des
  Geräts.

VDBackup markiert eine App, die Geheimnisse im KeyStore aufbewahrt, mit einem Abzeichen
**KeyStore-Geheimnisse** in den Details des Backups. Um Schlüssel und Konten aus jedem Backup und
jeder Wiederherstellung herauszulassen, schalte **App-Logins sichern (Schlüssel und Konten)** in
den Einstellungen aus.

Auf einem gerooteten Gerät kann das KeyStore-Backend ein Modul wie TEESimulator, TrickyStore oder
OhMyKeymint sein. **Ein Wechsel zwischen ihnen macht jeden Schlüssel ungültig, der unter dem
vorherigen erstellt wurde**, was jede App mit KeyStore-gestützten Geheimnissen abmeldet, nicht nur
die, die du wiederhergestellt hast. Wenn das seit dem Backup geschehen ist, sagt es die
Wiederherstellung klar. Um diese Anmeldungen über einen Wipe oder ROM-Wechsel hinweg zu behalten,
**lege ein Backend fest und wechsle es nicht**.

### 5.10 KeyStore-Tresor (fortgeschritten)

Die Schlüssel jeder App sind bereits in ihrem verschlüsselten Backup enthalten, wie Abschnitt 5.9
erklärt. Der **KeyStore-Tresor** sichert den gesamten Geräte-Keystore auf einmal. Er ist für ein
**Software**-KeyMint-Backend gedacht (ein Root-Modul wie TEESimulator, OhMyKeymint oder
TrickyStore), bei dem das Schlüsselmaterial auf der Festplatte liegt. Du findest ihn im Bereich
für Fortgeschrittenes bei /data/adb.

- **Den Tresor sichern.** Er macht einen Snapshot des Geräte-Keystores (`/data/misc/keystore`) zusammen mit
  der eigenen Krypto des aktiven Backends. Weil dies rohes Schlüsselmaterial ist, ist der Tresor **immer
  verschlüsselt** mit einer Passphrase, die du wählst. Das Panel zeigt das **aktive Backend**, damit du weißt,
  wovon der Tresor abhängt.
- **Den Tresor wiederherstellen.** Das funktioniert nur auf dem **selben Backend**, unter dem der
  Tresor erstellt wurde. Hat sich das Backend geändert, lehnt VDBackup ab und sagt es dir, weil
  die Schlüssel sich nicht mehr entschlüsseln ließen. Die Wiederherstellung **greift beim nächsten
  Neustart** (sie wird eingespielt, bevor das System den Keystore öffnet, sodass die
  Live-Datenbank niemals darunter überschrieben wird), und der aktuelle Keystore wird **zuerst als
  Snapshot gesichert**, sodass die Wiederherstellung rückgängig gemacht werden kann. Das
  Schlüsselmaterial des Backends wird mit zurückgespielt. Seine Einstellungen und deine Keybox
  bleiben, wie sie jetzt sind.
- **Eine andere Bildschirmsperre.** Der Geräte-Keystore enthält auch den Schlüssel hinter deiner
  Bildschirmsperre. Wenn du seitdem PIN, Muster oder Passwort geändert oder das Gerät formatiert
  hast, könnte es **dich aussperren**, alles zu ersetzen. VDBackup prüft das zweimal, wenn du es
  anforderst und noch einmal beim Booten. In diesem Fall spielt es nur die Schlüssel der
  installierten Apps zurück, sofort und ohne Neustart. Ein Tresor, der vor v1.31 erstellt wurde,
  gibt nicht an, zu welcher App jeder Schlüssel gehört, und wird deshalb abgelehnt.
- **Automatische Schutzkopien.** Damit du auch ohne manuelles Tresor-Backup abgesichert bist, hält
  VDBackup einen kleinen Ring **bekannt-guter Snapshots** des Keystores, automatisch beim Booten
  aufgenommen (ein neuer nur, wenn er sich geändert hat). Wenn ein Fehler außerhalb von VDBackup,
  etwa das Wechseln des KeyMint-Backends, deine Apps abmeldet, stelle die Schutzkopie von **vor**
  dem Fehler wieder her, nach Datum. Das ist leichtgewichtig (dedupliziert, keep-last-N). Um es
  auszuschalten, setze `keystore_safeguard` in `/data/adb/vdbackup/config.json` auf `false`.

Das ist dieselbe Sicherheitsdoktrin, die VDBackup bereits auf die anderen sensiblen Systemdateien anwendet,
die es bearbeitet: eine byte-genaue Sicherungskopie von `settings_ssaid.xml` und von `packages.xml` wird
**vor** jeder Änderung geschrieben und behalten, sodass auch jene Änderungen umkehrbar sind.

### 5.11 Gespeicherte Backups auf Beschädigung prüfen (Integritätsdurchlauf)

Ein Backup hilft nur, wenn es noch intakt ist, wenn du es brauchst. **Backups auf Beschädigung
prüfen** in den Einstellungen gleicht deine gespeicherten Backups erneut mit den Prüfsummen ab, die
VDBackup beim Schreiben jedes einzelnen festgehalten hat, sodass stille Beschädigung, Bitfäule oder
eine Platte, die mitten im Kopieren vollgelaufen ist, jetzt auffällt statt erst in dem Moment, in
dem du wiederherstellen willst. Das umfasst App-, Spezial-, Ordner-, /data/adb- und
KeyStore-Tresor-Backups, im internen Speicher und in deinen lokalen Zielen. Mirrors gehören nicht dazu.

Bei einem Klartext-Backup wird jedes Datenarchiv **neu gehasht** und jedes APK auf Schäden getestet.
Ein verschlüsseltes Backup lässt sich ohne seine Passphrase nicht hashen, daher wird es auf leere
Dateien geprüft, und auf fehlende Datenarchive, wenn es auf diesem Gerät erstellt wurde. Der
Durchlauf läuft im Hintergrund und wird immer fertig, er meldet, wie viele Backups geprüft wurden,
wie viele bestanden haben, und listet alle fehlgeschlagenen mit der Datei auf, die nicht
übereinstimmte, sodass du ein fehlerhaftes löschen und neu erstellen kannst.

### 5.12 Spezialdaten auf ein anderes Gerät importieren

Ein Spezial-Backup (Abschnitt 5.6) schreibt portable `sms`-, `calls`- und `calendar`-Begleitdateien,
die du auf ein anderes Telefon mitnehmen kannst, zum Beispiel auf einer SD-Karte. **Importieren
(zusammenführen)** fügt diese Begleitdateien über die Android-Provider den aktuellen Nachrichten,
der Anrufliste und dem Kalender des neuen Geräts hinzu, sodass du deine SMS, deinen Anrufverlauf und
deine Termine geräteübergreifend umziehst. Der Import ist **additiv**: er fügt Zeilen hinzu, statt
sie zu ersetzen, sodass das Ausführen gegen Daten, die du bereits hast, Duplikate erzeugen kann, die
WebUI sagt das, bevor du beginnst. Eine Zeile, deren Text einen Zeilenumbruch enthält, lässt sich
auf diesem Weg nicht importieren, ebenso wenig eine, die Android ablehnt. Beide werden übersprungen
und gezählt, nie stillschweigend verworfen, und das Ergebnis sagt dir, wie viele jeder Kategorie
hereinkamen und wie viele übersprungen wurden. **Kontakte und RCS werden nicht unterstützt** vom
geräteübergreifenden Import (Kontakte brauchen verknüpfte raw-contact- und data-Zeilen, RCS hat
keine Import-API) und werden als nicht unterstützt gemeldet.

## 6. Ein Backup wiederherstellen

Öffne den **Backups**-Tab, wähle das gewünschte Backup und starte die Wiederherstellung. Da die
Wiederherstellung eine destruktive Aktion ist, bittet VDBackup dich zuerst um **Bestätigung**,
und es hält die Aktion in einem lokalen Audit-Protokoll fest.

Eine Wiederherstellung ist **originalgetreu**: VDBackup löscht den aktuellen Zustand der App und
extrahiert das Backup, sodass die App auf den **exakten Zustand** zurückgesetzt wird, der in
diesem Backup erfasst wurde (einschließlich Eigentümerschaft, Modi, SELinux-Kontexte und xattr).
Es ist keine Zusammenführung, es ist eine echte Wiederherstellung auf den Zeitpunkt des Backups.
Da eine Wiederherstellung als root läuft, prüft VDBackup außerdem jedes Archiv, bevor es
irgendetwas extrahiert, und verweigert ein manipuliertes, das außerhalb seines Ziels zu schreiben
versucht, sodass ein verändertes Backup nie den Rest deines Systems überschreiben kann.

Nützliche Wiederherstellungsoptionen:

- **Wiederherstellungstest**: extrahiert das Backup in einen temporären Staging-Bereich und verifiziert
  es, **ohne die Live-App zu berühren**. Dies ist der sichere Weg zu bestätigen, dass ein Backup
  intakt und wiederherstellbar ist, bevor du irgendetwas überschreibst. Wenn der Test fehlschlägt,
  erhältst du einen klaren Fehler, und deine installierte App bleibt unberührt.
- **Teilweise Wiederherstellung**: stelle nur einen Teil der gesicherten Elemente wieder her. Zum
  Beispiel nur die App-Daten wiederherstellen, ohne das APK neu zu installieren, oder die
  Speicherdateien wiederherstellen ohne die großen OBB/Medien. Wähle die gewünschten Elemente im
  Wiederherstellungsbildschirm, mindestens eines muss angehakt sein. Das funktioniert auch bei einem
  **Spiegel**.
- Bei **Snapshot**- und **Spiegel**-Backups zieht die Wiederherstellung jeweils aus dem
  versionierten Repository bzw. der gespiegelten Kopie.
- **Installationsquelle**: standardmäßig meldet eine wiederhergestellte App den **Play Store**
  als ihre Installationsquelle (statt sideloaded auszusehen), was die meisten Apps und
  App-Prüfungen erwarten. Du kannst dies global in den Einstellungen oder pro Wiederherstellung
  ausschalten, ausgeschaltet bleibt die ursprüngliche Installationsquelle erhalten. Ein
  erweiterter Opt-in-Schalter **"Auch die initiierende Quelle
  fälschen"** geht weiter und lässt auch
  das initiierende Paket und die Paketquelle der App Play-installiert aussehen, er bearbeitet die
  System-Paketdatenbank (zuvor gesichert) und wird nach einem Neustart wirksam.
- **Als System-App wiederherstellen**: hake bei einer App, die eine System-App war, im
  Wiederherstellungsbildschirm **Als System-App wiederherstellen** an. Statt sie nach `/data` zu
  installieren, hängt VDBackup das gesicherte APK (und seine Splits) unter `/system` ein, sodass das
  System sie beim **nächsten Neustart** als echte System-App erkennt und ihre Daten dann angewendet
  werden. Ein Neustart ist nötig, und die Daten eines verschlüsselten Backups werden nach diesem Neustart
  von Hand wiederhergestellt. Wie bei jeder als System eingehängten App solltest du erwägen, sie mit
  **HMA-OSS** und ihren Einhängepfad mit **SUSFS** zu verbergen.

**Stapelweises Wiederherstellen.** Der Tab **Backups** hat einen **Auswählen**-Modus, genauso wie
ihn der Tab Apps für die Stapelsicherung hat. Schalte **Auswählen** ein, hake die gewünschten
Backups über ihre Kontrollkästchen an und stelle sie alle auf einmal wieder her. **Deinstalliert**
hakt die Backups der Apps an, die nicht mehr auf dem Gerät sind. Ein einziger Optionsdialog deckt
die gesamte Auswahl ab: die Überschreiben-Bestätigung, der restore-test und die Wahl der
Installationsquelle gelten für jedes von dir ausgewählte Backup, und sie werden nacheinander
wiederhergestellt. Schlagen einige fehl, nennt das Ergebnis sie.
Jede App wird nur einmal wiederhergestellt, aus ihrem neuesten ausgewählten Backup.

**Ein Backup löschen.** Öffne die Details eines Backups (oder den Verlauf einer App) und nutze
**Löschen**. Du wirst um Bestätigung gebeten, und die Löschung wird in das Aktivitätsprotokoll
geschrieben. Du kannst außerdem begrenzen, wie viele Backups pro App behalten werden (Aufbewahrung),
sodass alte im internen Speicher automatisch beschnitten werden.

**Eine installierte App als System-App einhängen.** Aus dem Backup-Verlauf einer App stellt **Als
System einbinden** das APK der App in ein VDBackup-Overlay-Submodul bereit, sodass der root-Manager
es aus `/system/app` (oder `/system/priv-app`) bereitstellt, die echte `/system`-Partition wird nie
angefasst. Eine privilegierte App erhält zudem automatisch ihre privapp-permissions-Allowlist
geschrieben, sodass ihre privilegierten Berechtigungen auf ROMs gewährt werden, die sie erzwingen.
Mit **NoMount** auf KernelSU greift es live, andernfalls greift es nach einem Neustart. Dies hängt
nie davon ab, dass NoMount installiert ist. Die Liste **Eingebundene System-Apps** im Tab Backups
zeigt jede so eingehängte App, lässt dich eine **aushängen** und prüft, ob jede tatsächlich in
HMA-OSS verborgen ist. Nach einem Einhängen schlägt VDBackup vor, die App mit **HMA-OSS** und ihren
Einhängepfad mit **SUSFS** zu verbergen, damit eine von dir hinzugefügte System-App keinen root
verrät.

**Die Installationsquelle einer installierten App setzen oder löschen.** Aus dem Backup-Verlauf einer App öffnet **Installationsquelle** einen Dialog, der zeigt, was das System derzeit als Installer der App erfasst, und warnt dich, wenn die App ein verräterisches Zeichen ist: eine System-App, die noch einen Store-Installer trägt, was keine echte System-App hat. Du kannst die Quelle **löschen** (damit sie wie eine echte System-App aussieht) oder sie **auf den Play Store setzen** (damit sie store-installiert aussieht). Die Paketdatenbank wird zuerst gesichert und die Änderung wird nach einem Neustart wirksam. Die Quelle zu löschen ist die natürliche Folgeaktion, nachdem eine App als System-App eingehängt wurde.

## 7. Ziele: lokal und remote

Standardmäßig werden Backups in **lokalen** Speicher geschrieben, nach `/sdcard/VDBackup`. Du kannst
im **Ziele**-Tab auch Remote-Ziele hinzufügen. Bei einem lokalen Ziel öffnet **Durchsuchen** einen
Ordnerauswähler, sodass du einen Unterordner wählen kannst, statt den Pfad einzutippen. Der
Auswähler zeigt eine Verknüpfung zu jedem Speichervolume, sodass du auf internen Speicher oder auf
eine wechselbare **SD-Karte oder ein USB-Laufwerk** sichern kannst. Die Karte ist nicht
verschlüsselt, daher erinnert dich VDBackup daran, die Backup-Verschlüsselung dafür einzuschalten.
Systempfade wie `/data/adb`, die vor der ersten Entsperrung lesbar sind, werden abgelehnt. Bei einem
**Remote**-Ziel (ein Cloud- oder rclone-Remote) ist das optionale Feld **Pfad / Unterordner** ein Unterordner auf
dem Remote, in dem die Backups abgelegt werden, zum Beispiel `Backups/Phone`, statt in seinem
Wurzelverzeichnis. Lass es leer, um die Wurzel zu verwenden. Jede App erhält darin weiterhin ihren
eigenen Ordner.

Der Remote-Transport wird von den gebündelten Werkzeugen gehandhabt:

- **rclone**: die Drehscheibe für eine riesige Bandbreite an Remotes: **SFTP, SMB, WebDAV, FTP,
  S3, Google Drive** und 70+ weitere Dienste.
- **rsync**: hält einen **Spiegel** auf lokalem Speicher synchron.
- **restic**: verschlüsselte, deduplizierte **Snapshot**-Repositories (lokal oder remote).
- **Telegram**: dein eigenes Telegram-Konto als unbegrenzter externer Speicher. Wähle das Ziel
  **Telegram**, melde dich einmal an (Telefon -> Code -> Zwei-Faktor-Passwort, falls vorhanden), und
  Sicherungen werden in einen privaten Kanal hochgeladen. **Aus Telegram wiederherstellen** im Tab
  **Backups** holt eine Sicherung zurück auf dieses Gerät, wo sie wie jede lokale wiederhergestellt
  wird. Die Wiederherstellung auf **demselben Gerät** ist der verlässliche Fall (die Sitzung bleibt
  auf diesem Gerät).

**Ein Cloud-Remote erstellen (kein SSH nötig).** Wähle im Ziele-Tab den **rclone**-Zieltyp und nutze
**Cloud-Remote hinzufügen**. Du kannst **jedes rclone-Backend** verbinden: das Dropdown bietet die
gängigen an (**Google Drive, Dropbox, OneDrive, Box, pCloud, Mega, Backblaze B2, S3, SFTP, WebDAV,
FTP, SMB**) sowie eine Option **Benutzerdefiniert (erweitert)**, in der du jeden anderen Backend-Typ
und seine `key=value`-Parameter eintippst. Fülle die Felder aus (Host/Benutzer/Passwort oder zum
Beispiel die S3-Schlüssel) und speichere. Für Anbieter, die dich per Browser anmelden (Google Drive,
Dropbox, OneDrive, Box, pCloud), nutze die Schaltfläche **Im Browser autorisieren**: sie meldet dich
über den Browser des Telefons selbst an und erfasst den Token automatisch, sodass **kein PC nötig
ist** (einen Token von Hand einzufügen funktioniert weiterhin als Fallback). Das Remote erscheint
dann in der Remote-Liste des Ziels. Passwörter werden verschleiert gespeichert, nie im Klartext. Du
kannst deine Remotes von derselben Stelle aus auflisten und löschen.

Zwei Regeln halten die Remote-Nutzung sicher:

- **Zugangsdaten bleiben auf verschlüsseltem Speicher.** Sie liegen in nur für root lesbaren Dateien
  unter `/data/misc_ce/0/vdbackup`, das Android nach einem Neustart bis zur ersten Entsperrung
  gesperrt hält. Eine Anmeldung, die in der Adresse eines restic-Repositorys steht, ist die
  Ausnahme: sie wird mit dem Ziel unter `/data/adb/vdbackup` gespeichert.
- **Vor der Nutzung validieren.** Nutze den Zieltest im Ziele-Tab, um zu bestätigen, dass ein
  Ziel funktioniert, bevor du ein echtes Backup darauf richtest.

**Netzwerkrichtlinie (WLAN vs. mobile Daten).** In den Einstellungen lässt dich "Cloud-Übertragungen
über" einschränken, welche Verbindung Cloud-Transfers nutzen dürfen: **WLAN und mobile Daten** (der
Standard), **Nur WLAN**, **Nur mobile Daten** oder **Aus (kein Netzwerk)**, was alle Cloud-Transfers
stoppt. Wenn du es einschränkst, prüft jeder Cloud-Transfer, manuell oder geplant, Upload oder
Restore, zuerst die aktive Verbindung und weigert sich, auf der falschen zu laufen, sodass eine
Nur-WLAN-Richtlinie nie mobile Daten verbraucht. Lokale Backups sind nie betroffen.

**Eine lokale Kopie behalten oder nur-remote arbeiten.** Wenn ein Backup an ein Remote geht, das
VDBackup selbst auflisten und zurückholen kann (Telegram oder ein rclone-Remote), ist es
**standardmäßig nur-remote**: das Backup wird hochgeladen und nichts bleibt auf diesem Gerät, was
Platz spart und keine lokale Spur hinterlässt. Ein Backup, das in einen anderen lokalen Ordner geht,
etwa auf eine SD-Karte, bleibt ebenso nur dort. Google Drive über den Begleiter behält immer auch
eine lokale Kopie. Schalte in den Einstellungen **"Lokale Kopie behalten, wenn eine Sicherung an ein
Ziel geht"** ein, um die Kopie zusätzlich für ein sofortiges lokales Restore auf dem Gerät zu
behalten. So oder so kannst du ein Remote-Backup mit **Aus Cloud-Remote wiederherstellen** im
Backups-Tab zurückholen, der deine Remote-Backups auflistet und das von dir gewählte herunterlädt.

**Mehrere auf einmal, und Bearbeiten.** Unter **Aus Cloud-Remote wiederherstellen** und **Aus
Telegram wiederherstellen** kannst du mehrere Backups ankreuzen und sie zusammen
wiederherstellen oder löschen. Backups von Ordnern und von `/data/adb` stehen dort ebenfalls:
Lade eines herunter und stelle es dann in seinem eigenen Bereich wieder her. Snapshots zeigen
ihre Größe und lassen sich löschen, was auch ihren Platz im Repository freigibt. Ziele,
Cloud-Remotes und Zeitpläne haben eine Schaltfläche **Bearbeiten**. Ein leer gelassenes
Passwort bleibt, wie es ist.

**Google Drive.** Du hast zwei Wege, Google Drive zu erreichen:

1. **Über rclone**: füge Drive wie jedes andere Ziel als rclone-Remote hinzu, ohne zusätzliche
   App. rclone stellt den Google-Zugang ein, den sich alle Nutzer teilen. Erstelle deshalb eine
   eigene **Client-ID** (kostenlos, [Anleitung hier](https://rclone.org/drive/#making-your-own-client-id)) und trage sie mit ihrem Clientschlüssel
   im Formular des Remotes ein. Tippe dann auf **Im Browser autorisieren**, oder führe `rclone authorize "drive" ID SECRET` auf einem
   Computer aus und füge den ausgegebenen Token ein. Ohne Client-ID wird der geteilte Zugang
   verwendet, solange er noch funktioniert.
2. **Über den optionalen Begleiter**: eine winzige, Opt-in-Begleit-App, die die Google-Anmeldung und
   den Drive-Upload handhabt. Sie wird **nur installiert, wenn du ausdrücklich das Google
   Drive-Begleitziel wählst**, nie standardmäßig, und du kannst sie wie jede andere App
   deinstallieren, sobald du sie nicht mehr nutzt. Der einmalige Google-Zustimmungsbildschirm ist
   der einzige Schritt, der außerhalb der WebUI geschieht. Wenn der Begleiter installiert ist,
   erinnert VDBackup dich daran, ihn **immer mit [HMA-OSS](https://github.com/frknkrc44/HMA-OSS) zu
   verbergen**, damit seine Anwesenheit nicht root oder einen entsperrten Bootloader verrät, und es
   bietet an, ihn für dich zur [HMA-OSS](https://github.com/frknkrc44/HMA-OSS)-Liste hinzuzufügen.
   VDBackup erinnert dich außerdem, wenn du lokale Backups hast, den Backup-Ordner
   (/sdcard/VDBackup) aus demselben Grund mit SUSFS zu verbergen.

### 7.1 Deine Einstellungen sichern

Deine VDBackup-Einrichtung selbst, die Ziele, Zeitpläne, Voreinstellungen und gespeicherten
Zugangsdaten, kann in eine einzige Datei geschrieben und auf ein anderes Gerät mitgenommen oder nach
einer Neuinstallation wiederhergestellt werden. Unter **Einstellungen**, bei
**Einstellungssicherung**:

- **Einstellungen exportieren** schreibt eine verschlüsselte Datei nach `VDBackup/.export` oder in
  das lokale Ziel, das du dort auswählst, etwa eine SD-Karte. Es verlangt immer eine Passphrase,
  weil die Datei deine Remote-Passwörter enthält.
- **Einstellungen importieren** liest eine solche Datei wieder ein und führt sie mit diesem Gerät
  zusammen. Einträge mit demselben Namen werden durch die importierten ersetzt, alles andere bleibt:
  deine übrigen Cloud-Remotes, Voreinstellungen und ausgeschlossenen Apps sowie der Schlüssel, der die
  auf diesem Gerät erstellten Backups öffnet.
- **Gespeicherte Zugangsdaten löschen** entfernt jede gespeicherte Anmeldung in einem Schritt:
  Remote-Passwörter, Standard-Passphrasen, die Cloud-Remotes, die Telegram-Sitzung und den
  Geräteverschlüsselungsschlüssel. Deine Ziele, Zeitpläne und Backups bleiben erhalten.

Die Telegram-Anmeldung ist nicht Teil der Datei, melde dich also auf dem neuen Gerät erneut an.

**Zurücksetzen / neu beginnen**, ebenfalls in den Einstellungen, löscht die eigenen Einstellungen
dieses Moduls, seine lokalen Backups oder beides, je nachdem, was du anhakst. Das kann nicht
rückgängig gemacht werden. Das Zurücksetzen der Einstellungen entfernt auch die auf diesem Gerät
gespeicherten Cloud-Anmeldungen. Was in der Cloud gespeichert ist, wird nie angetastet.

## 8. Planung und Aufbewahrung

VDBackup kann Backups, und Wiederherstellungen, automatisch nach einem Zeitplan ausführen.
Im Planer definierst du einen Auftrag mit:

- einem **Ziel**: einer einzelnen App, einem Satz von Apps oder **allen Apps**, die du
  installiert hast (System-Apps sind nicht dabei, und ausgeschlossene Apps werden übersprungen), und den zu verwendenden Elementen/dem Modus,
- den **zu sichernden Nutzern**: auf einem Gerät mit mehr als einem Nutzer wähle bestimmte Nutzer
  oder **Alle Benutzer** (was auch einen später hinzugefügten Nutzer abdeckt, etwa ein
  Arbeitsprofil), und der Auftrag führt dann ein Backup pro Nutzer aus,
- einer **Aktion**: **Sichern** (Standard) oder **Neuestes wiederherstellen**, die das neueste
  Backup jeder Ziel-App im internen Speicher wiederherstellt,
- einem Ziel,
- einem **cron-artigen Zeitplan**: stündlich, täglich oder wöchentlich, zu einer von dir
  gewählten Zeit (HH:MM),
- einer **Aufbewahrungs**-Einstellung: **N behalten** der neuesten Backups jeder App, ältere werden
  automatisch beschnitten (nur interner Speicher, siehe unten),
- optionalen **Ausführungsbedingungen**: nur im **WLAN**, nur während des **Ladens**, nur ab
  einem **Mindest-Akkustand** und nur an gewählten **Wochentagen**.

Geplante Aufträge werden durch einen Boot-Zeit-Heartbeat im Modul ausgelöst: wenn ein Auftrag
fällig ist, läuft er, hält seine letzte Laufzeit fest, damit er nicht zweimal auslöst, und
wendet Aufbewahrung an, um alte Backups zu beschneiden. Da alles als root im Hintergrund läuft,
brauchen geplante Backups nicht, dass die WebUI offen ist.

**Was die Aufbewahrung abdeckt.** Keep-N wirkt auf die Backups in `/sdcard/VDBackup`. Backups, die
nur auf einer SD-Karte, einem Cloud-Remote oder Telegram liegen, werden nicht beschnitten, lösche
alte dort also selbst über die WebUI oder schalte **"Letzte N behalten" auch auf Clouds und
Snapshots anwenden** in den Einstellungen ein. Dann werden auch dort die älteren gelöscht, wobei
nur zählt, was dieses Gerät ab v1.31 gesendet hat. Angeheftete Backups werden immer behalten,
ebenso ein Voll-Backup, das ein Differenzielles noch braucht. Backups, die du von Hand startest,
werden nur beschnitten, wenn du **"Letzte N behalten" auch auf manuelle Backups anwenden**
einschaltest.

**Ordner und `/data/adb`.** Ein Job kann statt Apps einen oder mehrere Ordner oder `/data/adb`
sichern. Keep-N zählt dann die Kopien jedes Ordners oder von `/data/adb`. Auch ein von Hand
gestartetes Ordner-Backup nimmt mehrere Ordner auf einmal.

**Ausführungsbedingungen (Gates).** Ein geplanter Auftrag kann Bedingungen tragen, die erfüllt sein
müssen, damit er läuft: nur WLAN, nur Laden, ein Mindest-Akkustand und bestimmte Wochentage. Wenn
ein Auftrag fällig ist, aber eine Bedingung nicht erfüllt ist, wird er **übersprungen und bei der
nächsten Prüfung erneut versucht**. Sein Zeitplan rückt nicht vor, sodass er läuft, sobald die
Bedingung erfüllt ist. Eine eingebaute thermische Sicherheitsprüfung überspringt einen geplanten
Auftrag außerdem, während das Gerät zu heiß ist. Jedes solche Überspringen wird im
Aktivitätsprotokoll festgehalten.

**Geplante Wiederherstellung überschreibt bei jedem Lauf.** Ein **Neuestes wiederherstellen**-Auftrag
stellt bei jeder Auslösung erneut das neueste Backup jeder Ziel-App wieder her, und
Wiederherstellen ist destruktiv: bei jedem Lauf **überschreibt es die aktuellen Daten der App**
mit dem neuesten Backup. Das ist beabsichtigt und opt-in, wähle es nur, wenn du die Ziele auf
ihrem neuesten Backup halten willst.

**Auto-Backup bei Installation/Update.** In den Einstellungen kannst du **automatisches Backup**
aktivieren: derselbe Hintergrund-Heartbeat bemerkt neu installierte oder aktualisierte Apps und
sichert sie für dich (mit keep-N-Aufbewahrung). Der erste Lauf erfasst nur, was installiert ist,
sodass das Aktivieren nie dein ganzes Gerät auf einmal sichert.

**Ausgeschlossene Apps (Sperrliste).** Ebenfalls in den Einstellungen kannst du Apps ausschließen,
die du nie automatisch oder nach Zeitplan gesichert haben möchtest, du kannst mehrere auf einmal hinzufügen (Mehrfachauswahl), und ausgeschlossene Apps werden
von beiden übersprungen.

**Backup-Voreinstellungen.** Ebenfalls in den Einstellungen kannst du benannte Voreinstellungen speichern, Sätze von Elementen wie nur APK oder APK + OBB, und eine im Backup-Dialog wählen, um die Elementauswahl auf einmal zu füllen.

**Backup-Elemente pro App.** Ebenfalls in den Einstellungen kannst du genau wählen, welche Elemente jede App in Massen-, automatischen und geplanten Backups sichert, zum Beispiel nur APK oder APK + OBB. Ein einzelnes manuelles Backup lässt dich weiterhin wählen, ausgehend von der App-Auswahl. Apps, die du hier nicht festlegst, sichern alles.

**App-Tags.** Tippe in den Einstellungen (Elemente und Tags pro App) auf eine App, um ihr freie
Labels zu geben, zum Beispiel games oder work. Deine Labels erscheinen dann als Chips zum Antippen
über der App-Liste: Tippe einen oder mehrere an, um die Apps zu zeigen, die eines davon tragen, und
sichere die ganze Gruppe auf einmal. Du erreichst es auch über den Tab Apps: Tippe auf eine App und
dann auf Elemente und Tags. Dort gibt es auch eine **Notiz** als Freitext für die App.

**Aktivitätsprotokoll.** Der Zeitplan-Tab hat eine Schaltfläche **Aktivitätsprotokoll anzeigen**,
die einen ganzen Bildschirm (sofort) öffnet und den lokalen Audit-Trail zeigt, Backups,
Wiederherstellungen, Löschungen, geplante und automatische Läufe sowie Bereinigungen, das
Neueste zuerst. Eine Aktion **Protokolle exportieren** speichert eine Protokolldatei (im
Backups-Ordner), die du an eine Rückmeldung oder einen Fehlerbericht anhängen kannst.

## 9. Hereinmigrieren: Neo-Backup und Android-DataBackup importieren

Wenn du von Neo-Backup oder Android-DataBackup kommst, musst du nicht von vorne anfangen. Vom
**Backups**-Tab aus kannst du deine bestehenden Backups **importieren**:

1. Richte VDBackup auf deinen bestehenden Neo-Backup- oder Android-DataBackup-Backup-Ort
   (import-scan listet auf, was es dort findet).
2. Wähle, welche Backups importiert werden sollen.
3. Starte den Import. Wie andere lange Operationen läuft er abgekoppelt mit Live-Fortschritt.

**Passwortverschlüsselte Neo-Backup-Backups werden unterstützt.** Neo-Backups AES-256-verschlüsselte
Backups können importiert werden, du wirst **nach dem Passwort gefragt**, wenn es benötigt
wird, und das Passwort wird nur zum Entschlüsseln verwendet, nie in der Befehlszeile gespeichert.

## 10. SSAID (Geräte-ANDROID_ID)

SSAID ist die pro-App-`ANDROID_ID`, ein geräteweiter Bezeichner, den manche Apps lesen.
VDBackup kann ihn sichern und wiederherstellen, aber dies ist das Sensibelste, das es berührt,
daher wird es mit besonderer Sorgfalt behandelt:

- **Es ist OPTIONAL und standardmäßig AUS.** VDBackup wird **niemals** SSAID erfassen oder
  wiederherstellen, es sei denn, du schaltest es für diesen Auftrag explizit ein. Die WebUI
  zeigt einen klar markierten, hervorgehobenen "Optional"-Hinweis, wo immer SSAID erscheint
  (Backup und Restore), und es bleibt aus, bis du dich dafür entscheidest.
- **Es greift bei der Wiederherstellung erst nach einem Neustart.** Der Android-Einstellungsanbieter
  cacht diese Werte, sodass ein wiederhergestelltes SSAID erst nach einem Neustart des Geräts
  wirksam wird.
  Starte neu, bevor du die wiederhergestellte App öffnest: Vorher geöffnet, meldet sie sich mit einer neuen ID an.
- **Der vorherige Wert wird immer zuerst gesichert.** Bevor irgendein SSAID überschrieben wird,
  kopiert VDBackup die Live-`settings_ssaid.xml` Byte für Byte in ein zeitgestempeltes Backup
  (das nie automatisch gelöscht wird). Wenn diese Sicherheitskopie nicht erstellt werden kann,
  geschieht das Überschreiben nicht. Um ein Rollback durchzuführen, stelle diese gesicherte
  Datei wieder her und starte neu.

**Empfehlung:** lass SSAID aus, es sei denn, du weißt ausdrücklich, dass du es brauchst (zum
Beispiel eine bestimmte App, die sich an die Geräte-ID koppelt und die du bewusst migrierst).
Für gewöhnliche App- und Datenbackups brauchst du es nicht.

## 11. Portabilität: Backups auf einem PC öffnen

Deine Backups sind **nicht an dieses Modul gebunden** und sind **nie hardwaregebunden**. Alles
verwendet Standardformate, sodass du ein Backup auf Windows, macOS oder Linux ohne installiertes
VDBackup öffnen kannst.

Ein Voll-Backup-Ordner enthält eine `manifest.json` (die Quelle der Wahrheit, die jede Datei, die
App-Version und den ursprünglichen Eigentümer/Kontext beschreibt), die APKs als `*.apk.zst` und die
Datenarchive als `<item>.tar.zst` (oder `.tar.gz`, `.tar.lz4` oder einfaches `.tar` ohne
Komprimierung), optional mit einem angehängten `.age`, wenn verschlüsselt.

Um eines auf einem PC zu öffnen, kurz gesagt:

- **Entschlüsseln** (nur wenn die Datei auf `.age` endet) mit dem standardmäßigen `age`-Werkzeug und
  deiner Passphrase.
- **Dekomprimieren und extrahieren**: `.tar.zst` mit `zstd` dann `tar`, `.tar.gz` mit `tar` direkt,
  `.tar.lz4` mit dem `lz4`-Werkzeug (`lz4 -d`) dann `tar`. Ein APK ist einfach ein
  zstd-komprimiertes APK, sodass das Dekomprimieren von `base.apk.zst` dir ein normales
  installierbares `base.apk` gibt.
- **Differenzielle** Backups brauchen das Voll-Backup, aus dem sie erstellt wurden, in `base` innerhalb von
  `manifest.json` genannt. Extrahiere zuerst das Voll-Backup und dann das Differenzielle darüber, beide mit
  GNU tar und `--listed-incremental=/dev/null`. Ohne diese Option tauchen Dateien, die seit dem Voll-Backup
  gelöscht wurden, wieder auf.
- **Telegram**-Backups werden als eine einzige `<package>__<date>_<version>.vdb.tar`
  heruntergeladen. Extrahiere sie mit `tar` und du hast den normalen Backup-Ordner.
- **Snapshot**-Repositorys lassen sich mit dem standardmäßigen `restic`-Werkzeug und dem Passwort
  des Repositorys öffnen.

Jedes verschlüsselte Backup wird mit einer **RECOVERY**-Notiz ausgeliefert, die die exakten
Copy-Paste-Befehle für Windows, macOS und Linux enthält. Siehe
[`../module/etc/RECOVERY.md`](RECOVERY.md) für das vollständige, schrittweise Kit.

Beachte, dass SELinux-Kontexte, uid/gid und Modi im tar gespeichert sind und nur dann richtig
wieder angewendet werden, wenn du auf Android wiederherstellst, auf einem PC bekommst du
trotzdem all deine Dateien, nur ohne dass die Android-spezifische Eigentümerschaft erzwungen wird.

## 12. VDBackup von einem KI-Assistenten aus steuern

VDBackup ist darauf ausgelegt, nicht nur für Menschen, sondern auch für KI-Assistenten und
-Agenten freundlich zu sein. Die WebUI ist nur ein Client einer kleinen JSON-API, ein Agent
kann **jede** Aktion des Moduls ohne Oberfläche über dieselbe API verwalten (jeder Befehl gibt ein
einzelnes JSON-Objekt zurück, lange Operationen laufen abgekoppelt und du fragst ihren
Fortschritt per Polling ab, und dieselben Sicherheitsleitplanken gelten, SSAID bleibt Opt-in,
mutierende Aktionen bleiben bestätigt und auditiert).

Wenn du möchtest, dass ein Assistent deine Backups und Wiederherstellungen für dich ausführt,
verweise ihn auf [`AI-AGENTS.md`](AI-AGENTS.md), das die vollständige Steuerungsoberfläche
dokumentiert: den Befehlsvertrag, jedes Verb mit seinen Argumenten und seinem Rückgabewert und
die Sicherheitsregeln, die ein Agent beachten muss.

## 13. Fehlerbehebung und FAQ

**Wo sind die Protokolle?** Unter dem Modul-Zustandsverzeichnis, `/data/adb/vdbackup/logs/`.
Der Live-Fortschritt für eine laufende Operation ist in `progress-<opid>.json`, und der
**Audit-Trail** mutierender Aktionen (restore, delete, import, SSAID-Änderungen) ist in
`audit.jsonl`.

**Ein Backup/Restore scheint zu hängen oder ich habe die WebUI geschlossen.** Operationen laufen
abgekoppelt, sodass das Schließen der WebUI sie nicht stoppt. Öffne die WebUI erneut, und sie
hängt sich wieder an jede laufende Operation an und zeigt den aktuellen Fortschritt.

**Ich habe eine `ERR_...`-Meldung erhalten.** Fehler werden mit einem klaren Code gemeldet.
Einige häufige:
- `ERR_VERIFY`, ein geschriebenes Archiv stimmte nicht mit seinem Manifest-Hash überein (die
  Verifizierung hat ein fehlerhaftes Backup erwischt). Führe das Backup erneut aus.
- `ERR_RESTORE_TEST`, ein Wiederherstellungstest ist fehlgeschlagen, das Backup ließ sich nicht sauber
  extrahieren/verifizieren, und deine Live-App blieb unberührt.
- `ERR_UNSAFE_ARCHIVE`, ein Archiv wurde abgelehnt, weil es außerhalb seines Zielverzeichnisses
  schreiben wollte (absolute oder `..`-Pfade). Das schützt dich vor einem manipulierten Backup, es
  wurde nichts geschrieben.
- `ERR_QUOTA`, ein Cloud-Remote hatte nicht genug freien Speicher für einen Voll-Upload, das
  Backup wurde gestoppt, bevor irgendetwas hochgeladen wurde.
- `ERR_CRYPTO_PASS`, die Verschlüsselung ist an, aber es wurde keine Passphrase angegeben oder
  gespeichert, oder die angegebene ist falsch.
- `ERR_DEST_AUTH`, das Ziel hat die Anmeldung abgelehnt. Prüfe bei einer SD-Karte oder einem USB-Laufwerk,
  ob es eingelegt oder angeschlossen ist.
- `ERR_DEST_UNREACH` oder `ERR_DEST_TIMEOUT`, das Ziel konnte nicht erreicht werden oder hat zu lange
  zum Antworten gebraucht. Prüfe das Netzwerk und die Adresse.
- `ERR_DEST_DENIED` oder `ERR_DEST_PATH`, die Anmeldung funktioniert, aber dieser Ordner lässt sich
  nicht verwenden: die Berechtigung fehlt, oder er existiert nicht.
- `ERR_RESTORE_SPACE`, es ist nicht genug Speicher zum Wiederherstellen frei. Das wird zuerst geprüft,
  daher wurde nichts verändert.
- `ERR_NO_ITEMS`, das Backup enthält keines der von dir ausgewählten Elemente.
- `ERR_MIRROR_ENC`, ein Spiegel kann nicht verschlüsselt werden. Nutze Voll oder Snapshot für ein
  verschlüsseltes Backup.
- `ERR_DEST_EXISTS` oder `ERR_REMOTE_EXISTS`, der Name wird bereits von einem anderen Ziel oder Remote
  verwendet.
- `WARN_SNAPSHOT_PARTIAL`, der Snapshot wurde ohne einige Dateien gespeichert, die nicht gelesen werden
  konnten.
- `ERR_CANCELLED`, du hast die Operation abgebrochen.
- `ERR_WORKER_DIED`, die Operation wurde beendet, bevor sie fertig werden konnte, oft weil dem Gerät
  der Arbeitsspeicher ausging. Führe sie erneut aus.

**Mein Remote-Ziel schlägt fehl.** Nutze den Ziel-**Test** im Ziele-Tab, um Zugangsdaten und
Konnektivität zu validieren. Denke daran, dass nur Cloud-Ziele das Netzwerk brauchen, lokales
Backup/Restore ist vollständig offline.

**Telefoniert irgendetwas davon nach Hause oder lädt zur Laufzeit herunter?** Es meldet niemandem
etwas über dich oder deine Backups. Abgesehen von den Cloud-Zielen, die du einrichtest, nutzt es das
Netzwerk für zwei Dinge. Es sucht nach Modul-Updates und installiert sie, und die automatische
Installation lässt sich im Tab **Aktualisierungen** ausschalten. Nur in der **lite**-Edition lädt es
`rclone` und `restic` einmalig herunter, nachdem du zugestimmt hast.

**Wird mein Backup auf einem anderen Telefon wiederhergestellt?** Ja, Backups sind portabel
und nicht an die Gerätehardware gebunden. (SSAID ist die eine gerätespezifische Ausnahme, und
es ist Opt-in und wird per Neustart angewendet, siehe [Abschnitt 10](#10-ssaid-geräte-android_id).)

**Mein verschlüsseltes Backup lässt sich nicht öffnen, ich habe die Passphrase verloren.** Es
gibt bauartbedingt keine Wiederherstellungs-Hintertür, die Passphrase ist das, was das Backup
schützt. Bewahre sie sicher auf.

## 14. Deinstallation

Deinstalliere VDBackup wie jedes andere Modul über deinen KernelSU- / APatch- / Magisk-Manager. Die
Deinstallation **bewahrt deine Einrichtung** und entfernt nur transienten Zustand, sodass eine
spätere Neuinstallation deine Konfiguration, Ziele und Zeitpläne übernimmt. Sie behält deine Backups
unter `/sdcard/VDBackup` (Standardformate, auf einem PC ohne das Modul zu öffnen), deine
Konfiguration unter `/data/adb/vdbackup` und deine gespeicherten Zugangsdaten, die
rclone-Konfiguration und den age-Schlüssel unter credential-verschlüsseltem
`/data/misc_ce/0/vdbackup` (gesperrt bis zur ersten Entsperrung). Um eines davon ebenfalls zu
entfernen, lösche dieses Verzeichnis nach der Deinstallation manuell.

<!-- doc-footer -->

---

> _Diese Dokumentation wurde mit Claude (Anthropic) erstellt und wird von VD171 gepflegt. Korrekturen und Verbesserungen sind willkommen, siehe [CONTRIBUTING.md](CONTRIBUTING.md)._
