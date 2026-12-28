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

> **Languages:** [English](../../SECURITY.md) · [العربية](../ar/SECURITY.md) · [Čeština](../cs/SECURITY.md) · Deutsch · [Español](../es/SECURITY.md) · [فارسی](../fa/SECURITY.md) · [Français](../fr/SECURITY.md) · [हिन्दी](../hi/SECURITY.md) · [Bahasa Indonesia](../id/SECURITY.md) · [Italiano](../it/SECURITY.md) · [日本語](../ja/SECURITY.md) · [한국어](../ko/SECURITY.md) · [Nederlands](../nl/SECURITY.md) · [Polski](../pl/SECURITY.md) · [Português](../pt/SECURITY.md) · [Русский](../ru/SECURITY.md) · [Svenska](../sv/SECURITY.md) · [ไทย](../th/SECURITY.md) · [Türkçe](../tr/SECURITY.md) · [Українська](../uk/SECURITY.md) · [Tiếng Việt](../vi/SECURITY.md) · [中文](../zh/SECURITY.md)

---

# Sicherheitsrichtlinie

VDBackup läuft als Root und verarbeitet deine Daten und (optional) deine Zugangsdaten und
Verschlüsselungspassphrasen. Wir nehmen Sicherheit ernst.

## Eine Schwachstelle melden

- **Site:** https://vd171.ru
- **Site:** https://vd.priv8.ru
- **Issues:** https://github.com/VD171/VD-Backup/issues
- **GitHub:** [@VD171](https://github.com/VD171)
- **XDA-Developers:** [@VD171](https://xdaforums.com/m/vd171.4699873/)
- **XDA thread:** https://xdaforums.com/t/VD-Backup.4807267/
- **Telegram:** [@VD_Priv8](https://t.me/VD_Priv8)
- **Channel:** [@Priv8_VD](https://t.me/Priv8_VD)
- **Discord:** [@VD.Priv8](https://discord.com/users/1296831918989639721)
- **E-Mail:** vd.priv8@pm.me

Füge eine klare Beschreibung und, wenn möglich, Schritte zur Reproduktion bei. Wir antworten so
schnell wir können und nennen dich, wenn du möchtest.

## Hinweise zum Geltungsbereich

- Gespeicherte Zugangsdaten und Passphrasen sind nur für root lesbare Dateien auf einem Speicher,
  den Android verschlüsselt. Backups sind niemals an geräteabhängige Hardware-Schlüssel gebunden
  (damit sie portabel bleiben), was auch bedeutet, dass die Passphrase das ist, was ein
  verschlüsseltes Backup schützt. Wähle eine starke.
- Diese Zugangsdaten liegen auf credential-verschlüsseltem Speicher (`/data/misc_ce`), gesperrt bis
  zur ersten Entsperrung nach einem Neustart, also vor dieser Entsperrung nie lesbar, anders als
  `/data/adb`. Ein Modul-Update verschiebt Altkopien dauerhaft dorthin (jede wird vor dem Entfernen
  des Originals geprüft), und sie bleiben über Neuinstallationen erhalten. Eine Ausnahme: eine
  Anmeldung, die in der Adresse eines restic-Repositorys steht, wird mit diesem Ziel unter
  `/data/adb` gespeichert, schütze ein Repository, das eine braucht, also entsprechend.
- Ein lokales Backup-Ziel muss selbst im Ruhezustand verschlüsselt bleiben: erlaubt sind nur interner und wechselbarer Nutzerspeicher, nie `/data/adb`, `/data/system` oder andere vor der ersten Entsperrung lesbare Pfade und nie ein `..`-Durchlauf. Wechselmedien (SD/USB) sind im Ruhezustand nicht verschlüsselt, daher wirst du gewarnt (nicht blockiert), die Backup-Verschlüsselung dafür zu aktivieren.
- Die optionale Google-Drive-Begleit-App sollte immer mit [HMA-OSS](https://github.com/frknkrc44/HMA-OSS) versteckt werden, damit sie
  weder Root noch einen entsperrten Bootloader verrät.
- Die Wiederherstellung läuft als Root, daher wird jedes Archiv geprüft, bevor es entpackt wird und
  bevor die Daten, die es ersetzt, gelöscht werden: eines, dessen Inhalte außerhalb ihres Ziels
  zeigen (ein absoluter Pfad oder eine `..`-Komponente), wird abgelehnt.
- Jede vorkompilierte Binärdatei und Bibliothek ist auf einen öffentlichen Upstream
  zurückverfolgbar, mit festgehaltener exakter Version, Adresse und SHA-256, und das Manifest wird
  auf dem Gerät mitgeliefert, sodass die gebündelte Nutzlast geprüft werden kann. Siehe
  [BINARIES.md](BINARIES.md).

<!-- doc-footer -->

---

> _Diese Dokumentation wurde mit Claude (Anthropic) erstellt und wird von VD171 gepflegt. Korrekturen und Verbesserungen sind willkommen, siehe [CONTRIBUTING.md](CONTRIBUTING.md)._
