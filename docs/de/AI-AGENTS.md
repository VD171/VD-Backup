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

> **Languages:** [English](../AI-AGENTS.md) · [العربية](../ar/AI-AGENTS.md) · [Čeština](../cs/AI-AGENTS.md) · Deutsch · [Español](../es/AI-AGENTS.md) · [فارسی](../fa/AI-AGENTS.md) · [Français](../fr/AI-AGENTS.md) · [हिन्दी](../hi/AI-AGENTS.md) · [Bahasa Indonesia](../id/AI-AGENTS.md) · [Italiano](../it/AI-AGENTS.md) · [日本語](../ja/AI-AGENTS.md) · [한국어](../ko/AI-AGENTS.md) · [Nederlands](../nl/AI-AGENTS.md) · [Polski](../pl/AI-AGENTS.md) · [Português](../pt/AI-AGENTS.md) · [Русский](../ru/AI-AGENTS.md) · [Svenska](../sv/AI-AGENTS.md) · [ไทย](../th/AI-AGENTS.md) · [Türkçe](../tr/AI-AGENTS.md) · [Українська](../uk/AI-AGENTS.md) · [Tiếng Việt](../vi/AI-AGENTS.md) · [中文](../zh/AI-AGENTS.md)

---

# VDBackup von einem KI-Agenten aus steuern

VDBackup ist so gebaut, dass ein KI-Assistent oder -Agent **jeden** Inhalt und
jede Aktion des Moduls ohne Oberfläche verwalten kann, genauso wie ein Mensch es über die
WebUI tut. Die WebUI ist nur ein Client einer kleinen JSON-API, dein Agent ist ein
weiterer. Nutze die API, scrape nicht die WebUI.

## Der Vertrag

Alles läuft über einen einzigen Einstiegspunkt, als root auf dem Gerät ausgeführt:

```
sh /data/adb/modules/vdbackup/scripts/helper.sh <verb> <base64(JSON-args)>
```

- Argumente sind ein einzelnes JSON-Objekt, **base64-kodiert**, als ein argv-Token übergeben.
- Der Befehl gibt **ein JSON-Objekt** auf stdout aus: `{"ok":true,...}` oder
  `{"ok":false,"code":"ERR_...","message":"..."}`. Parse das, scrape niemals Text.
- Lange Operationen (`backup`, `restore`, `import` und jedes andere Verb, das laut der Tabelle unten
  `{ok,opid}` zurückgibt) antworten sofort mit `{"ok":true,"opid":"..."}` und laufen **abgekoppelt**
  (sie überleben es, wenn der Aufrufer/die WebUI verschwindet). Frage ihren Fortschritt per Polling
  ab, sie sind nicht fertig, wenn der Aufruf zurückkehrt.
- `progress` und `cancel` nehmen **base64 der rohen opid-Zeichenkette**, kein JSON-Objekt.
- Eine abgeschlossene Wiederherstellung kann ein nicht fatales `warn` neben `ok:true` tragen: `WARN_KEYSTORE_SECRETS` (ein KeyStore-Schlüssel oder Konto der App konnte nicht zurückgebracht werden, der Nutzer muss sich möglicherweise erneut anmelden) oder `WARN_KEYSTORE_BACKEND_CHANGED` (das KeyStore/KeyMint-Backend hat sich seit dem Backup geändert, sodass diese Geheimnisse mit Sicherheit verloren sind). Zeige es an, behandle es nicht als Fehlschlag. `WARN_ACCESS_NOT_RESTORED` bedeutet, dass die App zurück ist, Android ihr den Zugriff auf Benachrichtigungen oder Bedienungshilfen aber nicht zurückgegeben hat, der Nutzer muss ihn also erneut aktivieren.
- Jede Operation endet mit einem Ergebnis. Eine abgebrochene endet mit `done:true`, `ok:false` und
  `ERR_CANCELLED`, und eine, deren Worker gestorben ist (zum Beispiel vom System beendet), endet mit
  `ERR_WORKER_DIED`.

Ein winziger Helfer für deine Shell:

```sh
b64() { printf '%s' "$1" | base64 -w0; }
H=/data/adb/modules/vdbackup/scripts/helper.sh
sh "$H" backup "$(b64 '{"package":"com.example.app","mode":"full"}')"
```

Um es von einer Workstation aus zu steuern, führe das über deinen üblichen root-Kanal
zum Gerät aus (adb shell als root oder ein SSH-zu-root-Setup). Das Modul liefert gebündelte
Binärdateien mit, sodass es nach der Installation **kein Internet** für lokales
Backup/Restore benötigt, nur Cloud-Ziele (`rclone`/`restic`/ssh) sprechen mit dem Netzwerk.

## Verben

| Verb | Args (JSON) | Gibt zurück |
|------|-------------|---------|
| `ping` | `{}` | `{ok,version,abi,crypto_ok}` (`crypto_ok` = die für die Passphrase-Verschlüsselung nötigen Werkzeuge sind vorhanden) |
| `overview` | `{user?}` | `{ok:true,apps,instances,path_backups,jobs,backups_size,free,total}` Zählungen (Größen in Bytes): Apps mit Backups, Gesamtzahl der Backup-Instanzen, eigenständige Pfad-Backups, geplante Aufträge, Gesamtgröße der Backups und frei/gesamt des Backup-Dateisystems. Nicht abgekoppelt, kehrt sofort zurück, von der WebUI-Startübersicht verwendet. |
| `config-get` | `{}` | das rohe config-Objekt, ohne `ok`-Hülle (`{}`, solange noch keines gespeichert ist) |
| `config-set` | das config-Objekt oder nur die zu ändernden Schlüssel | `{ok,saved}` führt in die gespeicherte Konfiguration zusammen, weggelassene Schlüssel bleiben also erhalten. Listen und die App-bezogenen Maps `app_items`, `app_tags` und `app_note` werden als Ganzes ersetzt, sende sie daher vollständig: ein weggelassener Eintrag wird entfernt |
| `keygen` | `{}` | `{ok,created,public}` oder `{ok,exists,public}` erzeugt das `age`-Schlüsselpaar des Geräts, das nur die Auflistung verschlüsselter Backups auf dem Gerät versiegelt. Die Backups selbst werden mit einer Passphrase verschlüsselt, und das Schlüsselpaar entsteht beim ersten Bedarf von selbst |
| `list-apps` | `{user?}` | `{ok,source,apps:[{package,label,system,versionCode}]}`. Wenn der Framework-Helfer nicht verfügbar ist (`source:"shell"`), besteht jeder Eintrag nur aus `{package,base}` |
| `installed-packages` | `{}` | `{ok,packages}` Namen der Pakete, die für irgendeinen Android-Benutzer installiert sind, in einem einzigen schnellen Aufruf. Lässt sich eine Liste nicht lesen, schlägt der ganze Aufruf fehl |
| `icon` | `{package,user?,vc?}` | `{ok,package,icon}` (base64-PNG, pro package+`vc` zwischengespeichert) |
| `backup` | siehe unten | `{ok,opid}` (abgekoppelt) |
| `restore` | siehe unten | `{ok,opid}` (abgekoppelt) |
| `import` | `{from,ref,password,salt,user}` | `{ok,opid}` (abgekoppelt) |
| `import-scan` | `{from,path}` | `{ok,from,backups:[...]}` |
| `progress` | base64(opid) | das Live-`progress-<opid>.json` |
| `cancel` | base64(opid) | `{ok,cancelled}` |
| `list-ops` | `{}` | `{ok,ops:[...]}` (nach dem Wiederverbinden erneut anhängen) |
| `icons` | `{user?,items:[{package,vc}]}` | `{ok,icons:{<package>:<b64>}}` gebündeltes `icon`, Pakete ohne Icon werden weggelassen |
| `list-backups` | `{package?,user?}` | `{ok,backups:[{ref,package,label,versionName,versionCode,created_at,mode,note,tags,pinned,encrypted,locked,items}]}` (`encrypted` = die Metadaten sind versiegelt, `locked` = verschlüsselt, und dieses Gerät kann nicht einmal den Auflistungs-Stub lesen, z. B. ein Backup von einem anderen Gerät, es lässt sich weiterhin mit der Passphrase wiederherstellen). Ein Mirror-Eintrag trägt zusätzlich `dest`. `keystore_secrets` und `keystore_backend` geben an, ob die App KeyStore-Geheimnisse hält und auf welchem Backend |
| `backup-index` | `{user?}` | `{ok,index:{<package>:<versionCode>}}` eine schnelle Zuordnung des neuesten versionCode pro Paket für das Badge und den Filter des Apps-Tabs, ohne die Kosten eines vollständigen `list-backups`, ein Mirror (kein versionCode im Verzeichnisnamen) wird auf `0` abgebildet, was die UI als gesichert behandelt, nie als veraltete Version |
| `note-set` | `{ref,note?,tags?}` | `{ok}` setzt oder löscht den eigenen Namen einer Sicherung (`note`) und freie `tags`, gespeichert in einer Begleitdatei, die mit der Sicherung mitwandert, durchsuchbar über `list-backups`. Die `ref` muss im internen Speicher oder in einem konfigurierten lokalen Ziel liegen |
| `pin-set` | `{ref,pinned}` | `{ok,pinned}` heftet ein Backup an oder löst die Heftung, sodass die Aufbewahrung (`prune`) es nie löscht, ein `.pinned`-Marker im Backup-Verzeichnis, der beim Export/Import mitwandert, dieselben `ref`-Regeln wie `note-set` |
| `list-users` | `{}` | `{ok,users:[{id,name}]}` Android-Benutzer des Geräts (Mehrbenutzer). |
| `list-dirs` | `{path, files?}` | `{ok,path,parent,dirs:[...],files?:[...]}` Unterverzeichnisse eines Pfads (Datei-/Ordnerauswahl), übergib `files:true`, um auch die Dateien aufzulisten, für Eingaben, die eine Datei auswählen. |
| `make-dir` | `{path, name}` | `{ok,path}` erstellt einen Unterordner in einem Speicherpfad (die Aktion Neuer Ordner des Pickers), auf den Speicher beschränkt, lehnt einen Namen mit einem Schrägstrich ab. |
| `path-list` | `{user?}` | `{ok,backups:[{ref,source,created_at,encryption,compression,encrypted,locked}]}` eigenständige Ordner-/Datei-Backups. |
| `provenance` | `{}` | Audit-Manifest der mitgelieferten Binärdateien (`PROVENANCE.json`). |
| `backup-info` | `{ref,password?}` | `{ok,...}` alle Details eines Backups (Version, Installationsquelle, Status, Datum, Modus, Größe, Elemente, Berechtigungszählungen, Gerät, `keystore_secrets`, `keystore_backend`). Bei einem verschlüsselten Backup liefert es `encrypted:true`, `unlocked:false` und nur die Felder auf Stub-Ebene. Übergib die Passphrase als `password`, um die versiegelten Details ohne Wiederherstellung zu lesen (`unlocked:true`, oder `ERR_CRYPTO_PASS`, wenn sie falsch ist). `keystore_secrets` = die App hält Geheimnisse hinter einem Android-KeyStore-Schlüssel, den kein Backup mitnehmen kann, `keystore_backend` = die Signatur des KeyStore/KeyMint-Backends zum Backup-Zeitpunkt |
| `keystore-info` | `{}` | `{ok,backend}` die Signatur des aktiven KeyStore/KeyMint-Backends (z. B. `teesim:77+trickystore`, oder `stock`). Ein Wechsel des Backends macht jeden Schlüssel ungültig, der unter dem alten erzeugt wurde, sodass Apps mit KeyStore-gestützten Geheimnissen (Anmeldungen) abgemeldet werden, damit lässt sich dem Nutzer zeigen, wovon diese Geheimnisse abhängen. |
| `backup-icon` | `{ref}` | `{ok,icon}` base64-PNG aus dem Manifest (funktioniert, wenn die App deinstalliert ist) |
| `backup-icons` | `{refs:[...]}` | `{ok,icons:{<ref>:<b64 or "">}}` gebündeltes `backup-icon`, `""` = kein Icon, unbekannte refs ausgelassen |
| `delete-backup` | `{ref,force?}` | `{ok,deleted}` (ref muss unter dem backups-Verzeichnis liegen). Verweigert mit `ERR_BASE_IN_USE`, wenn differenzielle Backups darauf aufbauen, `force:true` löscht es trotzdem. |
| `prune` | `{package,user?,keep}` | `{ok,pruned:[...]}` die neuesten N eines Pakets behalten. Wirkt nur auf den internen Speicher: Backups auf einem anderen lokalen Ziel oder einem Remote werden nie beschnitten. Angeheftete Backups und ein Full, das ein Differential noch braucht, werden immer behalten |
| `integrity-sweep` | `{user?}` | `{ok,opid}` (abgekoppelt) prüft jedes gespeicherte Full- und Differential-App-Backup sowie die Spezial-, Ordner-, /data/adb- und KeyStore-Tresor-Backups erneut, im internen Speicher und in lokalen Zielen. Bei einem Klartext-Backup werden die Archive neu gehasht und mit den beim Schreiben festgehaltenen Prüfsummen verglichen, und seine APKs, für die es keine festgehaltene Prüfsumme gibt, werden auf Schäden getestet. Ein verschlüsseltes (ohne Passphrase) wird auf leere Dateien geprüft, und auf fehlende Datenarchive, wenn dieses Gerät es erstellt hat. Mirrors sind nicht abgedeckt. Schreibgeschützt, endet immer ok, die Bilanz landet in `sweep_result.json`, lies sie mit `sweep-result` |
| `sweep-result` | `{}` | `{ok,result}` die Bilanz des letzten Integritätsdurchlaufs (`{checked,ok,failed:[{package,backup,problem}]}`), oder `result:null`, wenn keiner gelaufen ist |
| `log-read` | `{limit?}` | `{ok,entries:[...]}` Audit-Protokoll, das Neueste zuerst |
| `log-export` | `{user?}` | `{ok:true,path}` (absoluter Pfad einer geschriebenen `.txt` im Backup-Verzeichnis) oder `{ok:false,code:"ERR_LOG_EXPORT"}`. Schreibt einen Build-/Geräte-Header, die letzten 200 Aktivitätseinträge sowie die neuesten Operationsprotokolle und Fortschritts-Snapshots in eine einzelne, für den Benutzer sichtbare Textdatei für einen Fehlerbericht. App-Namen, Ziele und Pfade werden unkenntlich gemacht. Nicht abgekoppelt, kehrt sofort zurück. |
| `log-clear` | `{}` | `{ok,cleared}` löscht das Aktivitätsprotokoll (`audit.jsonl`) und behält einen einzigen Stempel, der die Löschung und ihren Zeitpunkt festhält, sodass die Löschung selbst auditierbar ist |
| `special-categories` | `{user?}` | `{ok,categories:[{id,available}]}` (messages/rcs/contacts/wifi/bluetooth/calendar/wallpaper/dns/system_settings, letztere zusätzlich mit `opt_in` markiert) |
| `special-backup` | `{categories,compression?,encrypt_data?,password?,portable?,system_settings?,dest?,user?}` | `{ok,opid}` systemweites Backup (abgekoppelt). `dest` darf ein lokales Ziel wie eine SD-Karte sein, ein Cloud-Ziel wird mit `ERR_DEST_INCOMPAT` abgelehnt und ein nicht eingehängtes Wechselvolume mit `ERR_DEST_AUTH`. Die Kategorie `system_settings` braucht zusätzlich `system_settings:true`, siehe unten |
| `special-restore` | `{ref,confirm:true,categories?,password?,system_settings?,user?}` | `{ok,opid}` (Neustart erforderlich, `confirm` schaltet es frei). Stellt für den Benutzer wieder her, für den das Backup erstellt wurde, `user` wird nur verwendet, wenn das Backup keinen festhält |
| `special-list` | `{user?,dest?}` | `{ok,backups:[{ref,created_at,categories,encrypted,locked}]}` der interne Speicher oder das in `dest` genannte lokale Ziel |
| `special-import` | `{ref,categories?,password?,user?}` | `{ok,opid}` (abgekoppelt) geräteübergreifendes ZUSAMMENFÜHREN der `sms`/`calls`/`calendar`-Begleitdateien eines Spezial-Backups (intern oder auf einem lokalen Ziel) in die Live-Provider über `content insert`, additiv, kann also Zeilen duplizieren. Eine Zeile, deren Text einen Zeilenumbruch trägt oder die der Provider ablehnt, wird übersprungen und gezählt. `contacts` bringt nur die Anrufliste mit, Kontakteinträge und `rcs` werden nicht unterstützt und als solche gemeldet, die Bilanz pro Kategorie landet in `import_result.json`, lies sie mit `import-result` |
| `import-result` | `{}` | `{ok,result}` die Bilanz des letzten geräteübergreifenden special-import (`{imported:[{category,status,count,skipped}]}`, `status` ist `imported`, `locked`, `unsupported` oder `no_calendar`), oder `result:null`, wenn keiner gelaufen ist |
| `path-backup` | `{path,compression?,encrypt_data?,password?,dest?,user?}` | `{ok,opid}` sichert einen beliebigen absoluten Pfad als `tar.zst`+`manifest.json` unter `.paths/` (abgekoppelt). Es wird verschlüsselt, wenn `encrypt_data` true ist oder ein `password` gesendet wird |
| `path-restore` | `{ref,confirm:true,password?}` | `{ok,opid}` stellt ein Pfad-Backup an seinem ursprünglichen Ort wieder her (`confirm` schaltet es frei, abgekoppelt) |
| `adb-list` | `{path?}` | `{ok,path,entries:[{name,type,size,has_children}]}` eine faule Ebene des /data/adb-Baums (Standard `/data/adb`), für den Picker. |
| `adb-du` | `{path}` | `{ok,path,size}` rekursive Byte-Größe eines /data/adb-Teilbaums, auf Anfrage. |
| `adb-backup` | `{paths?,exclude?,compression?,encrypt_data?,password?,dest?}` | `{ok,opid}` sichert /data/adb, vollständig (`paths` weglassen) oder die gewählten Unterpfade, mit datei-genauer SELinux-/Eigentümer-Treue, unter `.adb/` (abgekoppelt) |
| `adb-restore` | `{ref,paths?,confirm:true,password?}` | `{ok,opid}` stellt ein /data/adb-Backup ÜBER den Live-Baum wieder her, vollständig oder gewählte Unterpfade, unter Beibehaltung des Kontexts jeder Datei (nie ein pauschales chcon), `confirm` schaltet es frei (abgekoppelt) |
| `adb-backups` | `{}` | `{ok,backups:[{ref,created_at,mode,paths,encryption,encrypted,locked}]}` die /data/adb-Dateisystem-Backups. |
| `adb-index` | `{ref,password?}` | `{ok,lines:[...]}` die gespeicherte ausführliche Dateiliste eines Backups, für den Wiederherstellungs-Baum-Picker. Ein verschlüsseltes Backup versiegelt auch diese Liste, daher braucht es das `password`. |
| `keystore-backup` | `{password}` | `{ok,opid}` macht einen Snapshot des Geräte-KeyStore (`/data/misc/keystore`) + der Krypto des aktiven KeyMint-Backends als Einheit, IMMER passphrasenverschlüsselt (rohes Schlüsselmaterial), unter `.keystore/` (abgekoppelt). Geräte-Wiederherstellungsmaterial, damit KeyStore-gebundene App-Anmeldungen einen Wipe überleben können. |
| `keystore-restore` | `{ref,confirm:true,password}` | `{ok,opid}` stellt einen Tresor wieder her. Lehnt mit `ERR_KS_BACKEND_MISMATCH` ab, wenn sich das Backend geändert hat (Schlüssel ließen sich nicht entschlüsseln), macht einen Snapshot des aktuellen Keystores für Rollback und wendet den Tausch beim NÄCHSTEN Neustart an (post-fs-data, bevor keystore2 die db öffnet). Schließt mit `WARN_KS_REBOOT` ab. Bei einer anderen Bildschirmsperre oder Installation werden nur die Schlüssel der installierten Apps zurückgespielt, im laufenden Betrieb, und es schließt mit `WARN_KS_APPS` ab, oder mit `ERR_KS_OTHER_LOCK`, wenn der Tresor die Apps nicht zuordnen kann. `confirm` schaltet es frei (abgekoppelt). |
| `keystore-backups` | `{}` | `{ok,backend,backups:[{ref,created_at,keystore_backend,sha256}]}` die lokalen Tresor-Backups + das jetzt laufende Backend. |
| `keystore-safeguard` | `{}` | `{ok,saved\|skipped}` erstellt einen proaktiven, lokalen, nur-Root, keep-last-N bekannt-guten Snapshot des Keystores (+ Backend-Krypto), dedupliziert per sha. Wird beim Booten von `service.sh` ausgeführt, Opt-out über Konfig `keystore_safeguard=false`, Tiefe über `keystore_safeguard_keep` (Standard 3). |
| `keystore-safeguards` | `{}` | `{ok,backend,safeguards:[{ref,ts,backend,size}]}` die proaktiven Schutzkopien (neueste zuerst). |
| `keystore-safeguard-restore` | `{ref,confirm:true}` | `{ok,opid}` stellt eine Sicherung wieder her (gleiches Backend-Gate + Rollback + Boot-Anwendung wie `keystore-restore`). Schließt mit `WARN_KS_REBOOT` ab (abgekoppelt). |
| `keystore-app-check` | `{package,user?}` | `{ok,keystore}` schreibgeschützte Vorprüfung: ob eine installierte App KeyStore-gestützte Geheimnisse behält (ein `shared_prefs`-Marker oder ein `keystore2`-Schlüssel für ihre uid), damit der Backup-Dialog vor dem Backup warnen kann, nicht erst in den Details des Backups danach. |
| `sysmount-status` | `{}` | `{ok,nomount,nm,ksu,live_capable,metamodule}` (`metamodule` = das aktive Mount-Metamodul, leer, wenn keines gefunden wurde) |
| `sysmount-add` / `sysmount-del` / `sysmount-list` | `{package,priv?,force?}` | eine installierte App als System-App einhängen (systemless Submodul, live über NoMount, sonst beim nächsten Start), `priv:true` stellt sie aus `/system/priv-app` bereit und schreibt automatisch ihre privapp-permissions-Allowlist. `sysmount-add` gibt `{ok,package,location,live,reboot_needed,install_source,install_source_opid,privapp_perms,hide_hint}` zurück und löscht auch die festgehaltene Installationsquelle der App. Gibt `ERR_SYSMOUNT_BUSY` zurück, während eine andere Mount-Änderung läuft, und `ERR_ALREADY_MOUNTED` (mit `by` und `sub`), wenn das Paket bereits im gemeinsamen Container eingehängt ist, übergib `force:true`, um es zu ersetzen. `sysmount-del` entfernt eine Einhängung und löst, wenn es die letzte war, den leeren Mount-Container selbst auf (`container_removed:true`) (`sysmount-list`: `{ok,mounts:[{package,sub}]}`) |
| `sysmount-verify` | `{package?}` | `{ok,verifies:[{package,sub,ctx_ok,mounted_system,reboot_pending,healthy}]}` Zustand jedes Mounts (alle oder einer): `ctx_ok` ist das SELinux-Label `system_file`, das PMS braucht, `mounted_system` ist, ob PMS ihn bereits aus `/system` bereitstellt, `reboot_pending` ist das Warten auf einen Neustart. Die Installationsquelle (verräterisches Zeichen) wird über `install-source-status` geprüft |
| `sysmount-gc` | `{}` | `{ok,container_removed}` Selbstheilung: entfernt den Mount-Container, wenn keine Mounts mehr übrig sind (z. B. hat der Benutzer die gemounteten Apps von Hand gelöscht). Läuft beim Start und ist per UI aufrufbar |
| `hma-status` | `{packages:[...]}` | `{ok,hma_installed,config,results:[{package,hidden}]}` schreibgeschützt: sind die angegebenen Pakete so konfiguriert, dass sie in HMA-OSS versteckt werden? Ein Paket ist `hidden`, wenn es in der `appList` einer Blacklist-Vorlage oder in einer zielbezogenen `extraAppList` der Live-Konfiguration steht. Ändert HMA-OSS nie (das Verstecken bleibt Aufgabe des Benutzers), dient zum Überprüfen und Erinnern, nicht zum Handeln |
| `sysmount-migrate` | `{}` | `{ok,migrated}` einmalig, idempotent: verschiebt Mounts aus dem alten werkzeugeigenen Modul in das gemeinsame Flotten-Modul `vdsysmount` (beide VD-Module mounten hier). NoMount-Übergänge sind live, ein Overlay-Metamodul übernimmt beim nächsten Neustart (das alte Modul wird zum Entfernen markiert). Läuft beim Start |
| `sysmount-apk` | `{apk,splits?,priv?,package?,force?}` | hängt eine per Sideload geladene APK-Datei direkt als System-App ein, ohne sie zuerst zu installieren (`splits` ist ein Array von Split-APK-Pfaden, die neben der Basis gemountet werden, `force:true` ersetzt einen bestehenden Mount, sonst gibt es `ERR_ALREADY_MOUNTED` mit `by` und `sub` zurück) (kein pm-install, kein /data-Eintrag), ein frischer Mount zeichnet keine Installationsquelle auf, wirkt also eingebaut, `priv:true` stellt sie aus `/system/priv-app` bereit, erzeugt aber KEINE privapp-permissions-Allowlist automatisch (das Paket wird nicht zuerst installiert), der Mount-Ordner wird nach `package` benannt, falls angegeben, sonst nach dem APK-Basisnamen. Gibt `{ok,folder,location,live,reboot_needed,privapp_autogen,hide_hint}` zurück, `hide_hint` bittet die UI, das Verstecken der neuen System-App mit HMA-OSS und ihres Mount-Pfads mit SUSFS vorzuschlagen |
| `install-source-status` | `{package}` | `{ok,installer,initiating,originating,package_source,system,system_mounted,is_tell}` die Live-Installationsquelle einer App und ob sie ein verräterisches Zeichen ist (eine System-App, die noch einen Store-Installer trägt), schreibgeschützt, für jeden Benutzer gleich |
| `install-source` | `{package,mode:"clear"\|"store",installer?}` | `{ok,opid}` setzt oder löscht die aufgezeichnete Installationsquelle einer installierten App (abgekoppelt). `clear` lässt sie wie eine System-App aussehen, `store` setzt den Installer und das initiierende Paket auf den Play Store. Die Paketdatenbank wird zuerst gesichert, wird nach einem Neustart wirksam |
| `verifier-health` | `{}` | `{ok,package_verifier_enable,user_consent,adb_installs,is_tell}` schreibgeschützter Bericht über die Verifier-Einstellungen zur Installationszeit, `is_tell` ist true, wenn der veraltete Schalter `package_verifier_enable` vorhanden und nicht `1` ist (ein verräterisches Zeichen, das ein älterer Build hinterlassen konnte), bereinigbar auf den stock-abwesenden Zustand |
| `verifier-clean` | `{}` | `{ok,cleaned}` nur benutzerausgelöst (nie automatisch): löscht die verbliebene veraltete Einstellung `package_verifier_enable`, sodass sie auf stock-abwesend zurückkehrt, die modernen Schalter bleiben unberührt |
| `companion-status` / `companion-install` | `{}` | Status des Google-Drive-Begleiters `{ok,installed,bundled,versionCode}` / Installation bei Bedarf `{ok,installed,hma}` |
| `telegram-check` | `{}` | `{ok,is_auth}` Status der Telegram-Sitzung, nach der Anmeldung zusätzlich Konto und Kanal. `is_auth:true` bedeutet angemeldet, `ok:true` allein nicht |
| `telegram-send-code` / `telegram-sign-in` | `{phone}` / `{phone,code,password?}` | Telegram-Anmeldung, `sign-in` gibt `2FA_REQUIRED` zurück, wenn das Konto 2FA hat und `password` fehlt |
| `telegram-logout` | `{}` | `{ok,loggedout}`, beendet die Telegram-Sitzung |
| `telegram-list` | `{}` | `{ok,backups:[{message_id,name,size,date}]}`, im Telegram-Kanal gespeicherte Backups (Namen sind `<pkg>__<ts>_<vc>.vdb.tar`) |
| `telegram-pull` | `{message_id,name,user?}` | `{ok,opid}` lädt eine Telegram-Sicherung in den lokalen Speicher (abgekoppelt), sie wird dann über den normalen `restore`-Ablauf wiederhergestellt |
| `telegram-delete` | `{message_id}` | `{ok,deleted:[...]}` löscht eine Sicherung aus dem Telegram-Kanal per `message_id` (Batch: kommagetrennt) |
| `rclone-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,rref,package,tsvc,kind?,name?}]}` Full-Sicherungen, die nur-remote auf einem rclone-Ziel gespeichert sind (`dest` ist die Ziel-id, `rref` ist `<pkg>/<ts_vc>`). Ein Mirror dort kommt mit `mode:"mirror"`, seinem `user` und dem Paket als `rref`. Ein Ziel ohne Backups gibt eine leere Liste zurück, eines, das fehlschlägt, gibt `ERR_DEST_UNREACH`, `ERR_DEST_TIMEOUT`, `ERR_DEST_AUTH` (Anmeldung abgelehnt), `ERR_DEST_DENIED` oder `ERR_DEST_PATH` zurück. `timeout` ist in Sekunden (Standard 30) |
| `rclone-pull` | `{dest,rref,user?}` | `{ok,opid}` lädt eine nur-remote gespeicherte rclone-Sicherung in den lokalen Speicher (abgekoppelt), sie wird dann über den normalen `restore`-Ablauf wiederhergestellt |
| `rclone-delete` | `{dest,rref}` | `{ok,deleted}` löscht eine Sicherung von einem rclone-Remote, `rref` muss genau `<pkg>/<ts_vc>` sein. Um einen Mirror zu löschen, sende `{dest,rref:"<pkg>",mode:"mirror",user?}` |
| `snapshot-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,snapshot,sid,package,tsvc,host,user,size}]}` restic-Snapshots, die dieses Werkzeug auf einem restic-Ziel erstellt hat (`dest` ist die Ziel-id, `snapshot` ist die restic-Kurz-id, `package` stammt aus dem paketbezogenen Tag des Snapshots). Die WebUI führt diese mit den rclone- und Drive-Listen zusammen |
| `gdrive-list` | `{dest}` | `{ok,dest,backups:[{dest,rref,package,tsvc,folder}]}` Full-Backups, die auf einem Google-Drive-Ziel gespeichert sind (über die Begleit-App), `rref` ist `<pkg>/<ts_vc>` und `folder` ist die Drive-Ordner-id, die `gdrive-pull`/`gdrive-delete` nehmen, oder `{ok:false,code:"ERR_DRIVE"}` |
| `gdrive-pull` | `{dest,rref,folder,user?}` | `{ok,opid}` (abgekoppelt) lädt ein nur-remote auf Drive gespeichertes Backup in den lokalen Speicher (`rref` ist `<pkg>/<ts_vc>`, `folder` ist die Drive-Ordner-id aus `gdrive-list`), es wird dann über den normalen `restore`-Ablauf wiederhergestellt |
| `gdrive-delete` | `{dest,folder}` | `{ok,deleted}` löscht ein Backup von einem Google-Drive-Ziel anhand seiner Drive-`folder`-id |
| `dests-list` / `dest-add` / `dest-test` / `dest-del` | `{}` / `{id,type,...}` / `{id,timeout?}` / `{id,force?}` | Zielverwaltung. `type` ist `local` (`path`), `rclone` (`remote`, `path?`), `restic` (`repo`, `password`), `gdrive` (`path?`) oder `telegram` (`path?` = Kanalname oder -id). `dests-list` gibt `{ok,dests:[...]}` zurück, `dest-add` gibt `{ok,saved,removable}` zurück (`removable:true` = eine unverschlüsselte SD-Karte oder ein USB-Laufwerk), `dest-test` gibt `{ok,reachable}` zurück, und `dest-del` lehnt ein lokales Ziel, das noch App-Backups enthält, mit `ERR_DEST_HAS_BACKUPS` ab, außer mit `force:true` |
| `remote-add` / `remote-list` / `remote-del` | `{name,backend,params:{...}}` | rclone-Remote-Verwaltung (erstellt den `rclone.conf`-Eintrag, auf den ein `type:"rclone"`-Ziel zeigt), `backend` kann jedes rclone-Backend sein, keine Whitelist (`{ok,name,backend}` / `{ok,remotes:[{name,type}]}` / `{ok,deleted}`) |
| `remote-authorize` | `{backend,client_id?,client_secret?}` | `{ok:true,url}` (die Engine hat den Telefon-Browser bereits über einen Android-VIEW-Intent auf dieser Zustimmungs-URL geöffnet) oder `{ok:false,code:"ERR_AUTHORIZE"}`. Führt `rclone authorize <backend>` auf einem lokalen Callback-Server (`127.0.0.1:53682`) für On-Device-OAuth aus. |
| `remote-authorize-poll` | `{}` | `{ok:true,done:false,url}` während des Wartens, `{ok:true,done:true,token}` sobald der Nutzer zugestimmt hat (der `token`, der an `remote-add` zu übergeben ist), oder `{ok:false,code:"ERR_AUTHORIZE"}`. |
| `remote-authorize-cancel` | `{}` | `{ok:true,cancelled:true}`, stoppt eine ausstehende Autorisierung. |
| `cloud-status` | `{}` | `{ok,rclone,restic,fetchable,size}` (ob die Binärdateien `rclone`/`restic` vorhanden sind, ob diese `lite`-Edition sie holen kann, Download-Größe in Bytes) |
| `cloud-fetch` | `{}` | `{ok,opid}` (abgekoppelt) holt+verifiziert+installiert das `rclone`/`restic`-Addon in einer `lite`-Edition |
| `schedule-set` / `schedule-list` / `schedule-delete` | siehe unten | geplante Aufträge (ein Backup oder eine Wiederherstellung, zielt auf eine App, einen Satz oder alle Apps) (`{ok,job}` / `{ok,jobs:[...]}` / `{ok,deleted}`) |
| `scheduler-tick` | `{}` | `{ok,now,checked,ran,auto}` führt fällige Aufträge aus + wendet Aufbewahrung an + den Auto-Backup-Beobachter (der Boot-Heartbeat ruft das auf). Gibt vor der ersten Entsperrung `{ok,skipped:"ce_locked"}` zurück |
| `update-check` | `{timeout?}` | `{ok,current_version,current_code,latest_version,latest_code,update_available,zipUrl,changelog,notes}` (nicht abgekoppelt, kehrt sofort zurück, `ERR_UPDATE_CHECK` bei Fehlschlag, siehe unten) |
| `backup-batch` | `{packages:[...], ...backup args}` | `{ok,opid}` (detached) sichert viele Apps in einem abgekoppelten Vorgang, der Fortschritt führt `n`/`of`. Ein Fehler pro App stoppt den Stapel nicht. |
| `restore-batch` | `{refs:[...],batch_password?,ssaid_pkgs?, ...restore args}` | `{ok,opid}` (abgekoppelt) stellt viele Backups in einem abgekoppelten Vorgang wieder her, der Fortschritt führt `n`/`of`. Ein Fehler pro App stoppt den Stapel nicht. `batch_password` wird bei Apps versucht, deren gespeicherte Passphrase nicht funktioniert, `ssaid_pkgs` listet die einzigen Apps auf, deren SSAID wiederhergestellt wird. |
| `list-volumes` | `{}` | `{ok,volumes:[{path,removable,id?}]}` Speichervolumes für die Ordnerauswahl: intern plus wechselbare SD-Karte / USB. |
| `config-export` | `{password,dest?}` | `{ok,opid}` (abgekoppelt) exportiert Konfig, Jobs, Ziele, Zugangsdaten und Schlüssel in eine einzige passphrase-verschlüsselte Datei unter `.export/` im Backup-Verzeichnis oder in dem in `dest` genannten lokalen Ziel (ein Cloud-Ziel wird abgelehnt). Die Telegram-Anmeldung ist nicht enthalten. |
| `config-import` | `{ref,password}` | `{ok,opid}` (abgekoppelt) führt eine exportierte Konfigdatei in dieses Gerät zusammen. Einträge mit demselben Namen werden durch die importierten ersetzt, alles andere bleibt erhalten. Der eigene Verschlüsselungsschlüssel dieses Geräts bleibt, und der importierte kommt hinzu. |
| `config-exports` | `{dest?}` | `{ok,exports:[{ref,name,size}]}` listet die verschlüsselten Konfigdateien auf, die zum Import verfügbar sind. |
| `wipe-credentials` | `{}` | `{ok,wiped}` entfernt jede gespeicherte Anmeldung: Zielpasswörter, Standard-Passphrasen, die rclone-Remotes, die Telegram-Sitzung und den Geräteverschlüsselungsschlüssel. Ziele, Jobs und Backups bleiben. |
| `reset-data` | `{config?,backups?}` | `{ok,reset}` beginnt von vorn und kann nicht rückgängig gemacht werden (die WebUI fragt nach einer ausdrücklichen Bestätigung). Es löscht nur den eigenen Zustand, die Zugangsdaten und die lokalen Backup-Ordner des Moduls. Was in einem Cloud-Remote gespeichert ist, wird nie angetastet. `backups:true` löscht die lokalen Backup-Ordner. `config:true` löscht Konfiguration, Ziele, Jobs, Schlüssel und Zugangsdaten dieses Moduls, einschließlich der auf diesem Gerät gespeicherten rclone-Anmeldungen und der Telegram-Sitzung. `reset` benennt, was gelöscht wurde |
| `pass-set-global` | `{password}` | `{ok,set}` speichert (oder löscht, mit einem leeren `password`) die globale Standard-Backup-Passphrase, nur-Root und nur-Schreiben, der Wert wird nie zurückgegeben, `set` sagt, ob nun eine gespeichert ist |
| `pass-set-app` | `{package,password}` | `{ok,set}` speichert oder löscht eine app-bezogene Standard-Passphrase (leeres `password` löscht), für dieses Paket verwendet, wenn keine ausdrückliche Passphrase angegeben ist |
| `pass-status` | `{package?}` | `{ok,global,app}` ob eine globale Standard-Passphrase gespeichert ist und, wenn `package` angegeben ist, ob diese App eine eigene hat, nur Booleans, nie die Passphrase selbst |
| `log-prune` | `{}` | `{ok,pruned}` beschneidet längst beendete Vorgangsprotokolle, begrenzt das Audit-Protokoll und entfernt veraltete Icons (der Boot-Dienst ruft dies auf). |
| `sanitize` | `{}` | `{ok,sanitized}` stellt die Sichtbarkeit (0755) der Backup-Ordner für jeden Android-Benutzer wieder her, damit ein Dateimanager Ordner öffnen kann, die eine rohe Root-Kopie oder ein Backup vor v1.03.2 nur für den Eigentümer zugänglich gelassen hat, und hält die Ordner aus Galerien heraus. |
| `boot-sweep` | `{}` | `{ok,reaped}` räumt Überreste eines Backups auf, das unterbrochen oder zwangsweise beendet wurde (der Boot-Dienst ruft dies auf), ein Backup, das fehlschlägt oder abgebrochen wird, wird bereits von seinem eigenen Worker aufgeräumt. |
| `sysrestore-sweep` / `keystore-vault-apply` | keine | Boot-Hooks, nicht für den Aufruf durch einen Agenten gedacht: der erste wendet die Daten einer ausstehenden Wiederherstellung-als-System an, der zweite setzt einen durch `keystore-restore` vorgemerkten KeyStore-Tresor ein |

> System-App-Mounts leben im gemeinsamen Flotten-Modul `/data/adb/modules/vdsysmount` (ein neutrales Payload-Modul, das von dem zuerst mountenden VD-Modul byte-identisch angelegt wird). Die Herkunft jedes Mounts wird unter `vdsysmount/.vdmeta/<sub>/<pkg>` (außerhalb des überlagerten `system/`-Baums) festgehalten, und das Modul zerstört sich selbst, sobald kein Mount mehr übrig ist, von jedem der beiden Werkzeuge aus.

### `progress`-Felder

Das Abfragen von `progress` gibt das Live-`progress-<opid>.json` der Operation zurück. Dies sind die
**Basisfelder** (`item` entfällt, sobald die Operation fertig ist):

| Feld | Typ | Bedeutung |
|------|-----|-----------|
| `opid` | string | die Operations-ID |
| `percent` | int | Fortschritt 0-100 |
| `phase` | string | Bezeichnung der aktuellen Phase |
| `item` | string | aktuell verarbeiteter Elementtyp |
| `done` | bool | true bei einem finalen Schreibvorgang (finish / dry-run / restore-test) |

Ein finaler Schreibvorgang ergänzt `ok` (bool), `code` (`ERR_NONE` bei Erfolg) und manchmal `warn`.

Eine laufende Operation kann außerdem diese **optionalen** Live-Felder tragen. Sie fehlen oder sind
leer, wenn unbekannt, und werden **bei finalen Schreibvorgängen weggelassen** (ein abgeschlossener
Stapel behält `n` und `of`):

| Feld | Typ | Bedeutung |
|------|-----|-----------|
| `rate` | string | Übertragungsgeschwindigkeit, z. B. `"4.2 MiB/s"` (leer = unbekannt) |
| `eta` | string | geschätzte Restzeit, z. B. `"1m12s"` (leer = unbekannt) |
| `n` | int | aktueller Elementindex (0 = unbekannt) |
| `of` | int | Gesamtzahl der Elemente (0 = unbekannt) |
| `cur` | string | Name des aktuellen Elements (leer = keines) |

rclone-Transfers füllen `rate`/`eta` (der percent-Wert kommt von rclone), lokale Full-Backups füllen
`n`/`of`/`cur`, und ein Stapel füllt `eta` mit seiner eigenen Schätzung. Phasenbezeichnungen
umfassen die Prüfsummen-Versiegelungsphase **`verified`** und, für Cloud-Transfers, **`transfer`**
und **`mirror <item>`**.

### `backup`-Args

```json
{
  "package": "com.example.app",
  "user": 0,
  "mode": "full",                 // full | snapshot | mirror | differential
  "compression": "zstd:10",       // none | lz4 | zstd[:N] | gzip
  "items": ["apk","data","data_de","obb","external","media"],
  "encrypt_data": false,
  "encrypt_apk": false,
  "password": "...",              // nötig, wenn encrypt_data oder encrypt_apk true ist,
                                  // außer eine Standard-Passphrase ist gespeichert
  "dest": "local",                // local | <destination id>
  "verify": true,                 // jedes Archiv neu hashen und mit dem Manifest abgleichen (bei Full standardmäßig an)
  "dry_run": false,               // true = nur einen Größenplan melden, nichts schreiben
  "ssaid": false,                 // OPT-IN, siehe unten
  "netpolicy": false,             // OPT-IN, die Netzwerkrichtlinie der App
  "manual": false                 // true = einzelnes interaktives Backup, behält genau diese Elemente,
                                  // weggelassen/false: config.app_items (Elemente pro App) ersetzt
                                  // die Auswahl bei Massen-, Auto- und geplanten Läufen
}
```

Wird Verschlüsselung ohne Passphrase verlangt und ist auch keine Standard-Passphrase gespeichert,
schlägt der Aufruf mit `ERR_CRYPTO_PASS` fehl. Nichts wird im Klartext geschrieben: ein Modus,
der sich nicht verschlüsseln lässt, lehnt den Auftrag mit `ERR_MIRROR_ENC` oder `ERR_DIFF_ENC` ab.

`restore`/`import` nehmen `{ref}` (ein Backup-Verzeichnis / Scan-ref). `restore` akzeptiert
außerdem: `"items"` (eine Teilmenge der Elementtypen des Backups zum Wiederherstellen, weglassen für
alle, eine leere Liste wird mit `ERR_RESTORE` abgelehnt), `"test": true` (in ein temporäres
Verzeichnis extrahieren und verifizieren, ohne die Live-App zu berühren), `"password"` für ein
verschlüsseltes Backup, `"ssaid"` und `"netpolicy"` (beide opt-in) und die
Installationsquellen-Optionen `"spoof_installer"` (Standard aus der Konfiguration, setzt den
Installer zur Installationszeit auf den Play Store) und `"deep_spoof": true` (erweitertes Opt-in,
fälscht zusätzlich das initiierende Paket und die Paketquelle durch Bearbeiten der Paketdatenbank,
wirkt nach einem Neustart), `"as_system": true` (die gesicherte(n) APK(s) als System-App einhängen,
statt sie zu installieren, sodass die App beim nächsten Neustart zur System-App wird, wenn ein
Boot-Hook die gesicherten Daten als reine Daten-Wiederherstellung anwendet, wobei verschlüsselte
Daten nicht aufgeschoben, sondern nach dem Neustart von Hand wiederhergestellt werden) und
`"data_only": true` (nur die Daten in eine bereits vorhandene App wiederherstellen, von diesem
Boot-Hook verwendet). `sysrestore-sweep` ist dieser Boot-Hook selbst (beim Start aus service.sh
ausgeführt und wendet jede ausstehende Wiederherstellung-als-System an, sobald die App eine uid
hat). `import` nimmt `"from": "neo" | "databackup"` und, für ein verschlüsseltes Neo-Backup,
`"password"`.

Ein Snapshot oder ein Mirror wird über Ziel und Paket wiederhergestellt, ohne `ref`: sende
`{"mode":"snapshot","dest":"<id>","package":"com.example.app","snapshot":"<id>"}` (lass `snapshot`
weg für den neuesten dieses Pakets) oder
`{"mode":"mirror","dest":"<id>","package":"com.example.app"}`, dazu `"user"`, wenn es nicht der
Eigentümer ist. Ein Mirror beachtet auch `"items"`.
Auf einem gemeinsamen Ziel hat jeder Android-Benutzer einen eigenen Mirror der App.
`"test": true` ist für ein Backup mit einem `ref`, ein Snapshot oder ein Mirror lehnt es mit
`ERR_INVALID_ARGS` ab. Eine Wiederherstellung prüft alles vor ihrer ersten Änderung: fehlt der Platz,
schlägt sie mit `ERR_RESTORE_SPACE` fehl, enthält das Backup keines der angeforderten `items`, mit
`ERR_NO_ITEMS`, und in beiden Fällen bleibt die App unangetastet.

### `schedule-set`-Args

Ein geplanter Auftrag wählt **ein** Ziel und eine **Aktion**:

```json
{
  "id": "nightly-games",
  "action": "backup",             // "backup" (Standard) | "restore"
  "package": "com.example.app",   // eine App   (ODER)
  "packages": ["com.a","com.b"],  // ein Satz von Apps   (ODER)
  "all": true,                    // alle vom Benutzer installierten Apps, abzüglich der Liste ausgeschlossener Apps
  "user": 0,                      // ein Android-Nutzer zum Sichern (Standard 0, der Besitzer)
  "users": "all",                 // ODER mehrere Nutzer: "all" (jeder Nutzer zur Laufzeit) | [0, 10]
  "cron": "daily",                // hourly | daily | weekly
  "at": "02:30",                  // HH:MM
  "mode": "full",
  "dest": "local",
  "keep": 5,
  "items": ["apk","data"],
  "require_wifi": false,          // Gate: nur im WLAN ausführen
  "require_charging": false,      // Gate: nur während des Ladens ausführen
  "min_battery": 0,               // Gate: nur ab diesem Akkustand % ausführen (0-100)
  "days": [1,2,3,4,5]             // Gate: nur an diesen Wochentagen ausführen (0=Sonntag)
}
```

Gib als Ziel genau **eines** von `package`, `packages` oder `all` an. Ein `backup`-Auftrag behält
die üblichen `mode`/`dest`/`keep`/`items` (lass `items` weg für alles). Eine App mit einer eigenen
Auswahl in der config-Map `app_items` verwendet stattdessen diese. `keep` beschneidet nur den
internen Speicher, Kopien, die nur auf einem anderen lokalen Ziel oder einem Remote liegen, werden
also nicht beschnitten. Ein `restore`-Auftrag (`action: "restore"`) stellt das **neueste** Backup
jeder Ziel-App wieder her (oder eine explizite `ref`) und **überschreibt bei
jedem Lauf die aktuellen Daten der App**: das ist beabsichtigt und opt-in, setze es also nur auf
direkte Anforderung des Nutzers.

„Neueste“ wird im internen Speicher und in den eingerichteten lokalen Zielen gesucht, und nur unter
den Backups des Nutzers, für den der Auftrag gilt. Bei aktivierter Verschlüsselung wird ein
`mirror`-Auftrag mit `ERR_MIRROR_ENC` abgelehnt, außer er enthält `encrypt_data: false` und
`encrypt_apk: false`, denn ein Mirror besteht aus unverschlüsselten Dateien. `schedule-list`
kennzeichnet einen gespeicherten Auftrag, der abgelehnt würde, mit `blocked`.

Lege die Ziel-**Nutzer** entweder mit `user` (eine einzelne Android-Nutzer-ID, Standard 0, der
Besitzer) oder `users` fest: ein Array von IDs oder der String `"all"`, um jeden zur Laufzeit
vorhandenen Nutzer abzudecken, sodass ein später hinzugefügtes Arbeitsprofil weiterhin gesichert
wird. Der Auftrag führt ein Backup pro Nutzer aus. Gibst du keines der Felder an, wird der Besitzer
(Nutzer 0) verwendet.

### Scheduler-Gating

Ein geplanter Auftrag kann **optionale Gate-Bedingungen** tragen. Wenn das Gate eines fälligen
Auftrags nicht erfüllt ist, wird er **übersprungen und beim nächsten Tick erneut versucht, ohne
seinen Zeitplan voranzutreiben** (seine `last_run` wird nicht gestempelt, sodass er feuert,
sobald die Bedingung erfüllt ist):

| Feld | Typ | Gate |
|------|-----|------|
| `require_wifi` | bool | nur im WLAN ausführen |
| `require_charging` | bool | nur während des Ladens ausführen |
| `min_battery` | int (0-100) | nur ab diesem Akkustand ausführen |
| `days` | array of int (0-6, 0=Sonntag) | nur an diesen Wochentagen ausführen |

Zusätzlich wird eine minimale **thermische Sicherheitsprüfung** immer angewendet: eine geplante
Operation wird übersprungen, während das Gerät kritisch heiß ist. Jedes Gate-Überspringen wird
als `op:"scheduler-gated"` mit einem `reason` von `wifi` / `charging` / `battery` / `days` /
`thermal` in den Audit-Trail geschrieben.

### Zuverlässigkeit des Stapels

Ein Stapel (`backup-batch` mit `packages`, `restore-batch` mit `refs`) führt jede App in ihrer
eigenen Subshell aus, sodass eine App die anderen nicht beschädigen kann:

- **`batch_app_timeout`** (Konfig, Sekunden, Standard `1800`, `0` deaktiviert): dauert eine App länger, wird ihr Prozessbaum beendet, sie wird als `ERR_TIMEOUT` vermerkt und der Stapel läuft weiter, sodass eine hängende App nie den gesamten Lauf einfriert.
- **Teilergebnis**: der Abschluss-Schreibvorgang enthält `ok`, `n` von `of`, eine `fails`-Zählung
  `{code:count}` (z. B. `{"ERR_NO_SPACE":24}`), `failed` (`[{pkg,code}]`, welche Apps fehlgeschlagen
  sind und warum), `skipped` (wie viele absichtlich ausgelassen wurden, etwa der Root-Manager) und
  `free` (freie Bytes im Dateisystem der Sicherungen). Ein Teilstapel ist `ERR_BATCH_PARTIAL`, nie
  ein blinder Fehler.
- **Ein erneuter Versuch**: eine App, die aus einem vorübergehenden Grund fehlschlägt (ein
  unvollständiger Schreibvorgang, eine abgebrochene Übertragung), wird noch einmal versucht, bevor
  sie als fehlgeschlagen zählt.
- **Thermisches Takten** (Konfig `thermal_throttle`, standardmäßig an): zwischen Apps pausiert der Worker zum Abkühlen, wenn das Gerät heiß ist, und gibt eine `cooling`-Fortschrittsphase aus, sodass ein langer Lauf das Gerät nicht überhitzt.
- **Speicherschätzung vor dem Lauf** (Konfig `space_preflight`, standardmäßig an): vor einem Stapel
  an ein lokales Ziel wird der unkomprimierte Umfang der App-Daten der ausgewählten Apps summiert,
  übersteigt er bereits den freien Speicher des Ziels, stoppt der Stapel vorab mit `ERR_NO_SPACE`
  (plus einem `need`-Feld), statt den Datenträger mittendrin vollzuschreiben. Bei gestreamten
  entfernten Zielen übersprungen.

### Ordner, Clouds und Bearbeiten

```
path-backup      {"paths":["/sdcard/DCIM","/sdcard/Documents"],"dest":"<dest>","keep":5}
schedule-set     {"id":"photos","kind":"files","paths":["/sdcard/DCIM"],"cron":"daily","at":"02:30","dest":"<dest>","keep":5}
schedule-set     {"id":"root","kind":"adb","cron":"weekly","dest":"<dest>"}
restore-batch    {"cloud":[{"type":"rclone","dest":"<dest>","rref":"<rref>","package":"<pkg>"},
                           {"type":"gdrive","dest":"<dest>","rref":"<rref>","folder":"<folder>","package":"<pkg>"},
                           {"type":"telegram","message_id":"<id>","name":"<name>","package":"<pkg>"},
                           {"type":"mirror","dest":"<dest>","package":"<pkg>"},
                           {"type":"restic","dest":"<dest>","snapshot":"<snapshot>","package":"<pkg>"}]}
snapshot-delete  {"dest":"<dest>","snapshots":["<sid>"]}
remote-info      {"name":"<remote>"}
remote-add       {"name":"<remote>","backend":"sftp","params":{"host":"nas"},"edit":true}
```

`path-backup` mit `paths` macht ein Backup pro Ordner, und `keep` entfernt die älteren jedes
Ordners. Ein Zeitplan mit `kind` `files` oder `adb` nimmt keine App, und `files` lehnt
`/data/adb` mit `ERR_JOB_PATH` ab. `restore-batch` mit `cloud` lädt jedes Element herunter,
stellt es wieder her und entfernt die heruntergeladene Kopie. Cloud-Listen zeigen Backups von
Ordnern und von `/data/adb` mit `kind` `path` oder `adb` und leerem `package`.
`snapshot-delete` nimmt die vollständige `sid` aus `snapshot-list` und warnt mit
`WARN_SNAPSHOT_SPACE`, wenn der Platz nicht freigegeben werden konnte. `remote-info` gibt nie
Passwörter zurück, und `edit` ändert nur die gesendeten Parameter.

Mit dem Config-Schlüssel `cloud_keep=true` löscht `keep` auch die älteren Kopien in der Cloud oder
im Snapshot-Repository. Es zählt nur, was dieses Gerät gesendet hat, und schließt mit
`WARN_CLOUD_KEEP` ab, wenn etwas nicht gelöscht werden konnte.

### `remote-add`-Args

Ein Cloud-Ziel ist ein `type:"rclone"`-Ziel, das ein `rclone`-Remote benennt, erstelle dieses Remote
zuerst mit `remote-add`. Das `backend` kann **jedes rclone-Backend** sein, es gibt keine Whitelist.
`remote-add` akzeptiert jeden Backend-Namen (`dropbox`, `onedrive`, `box`, `pcloud`, `mega`, `b2`,
`s3`, `sftp`, `smb`, `webdav`, `ftp`, `drive` und die ~70 anderen, die rclone unterstützt), und die
`params` werden direkt als `key=value`-Paare an die `rclone`-Konfiguration durchgereicht.
Passwort-Felder werden verschleiert gespeichert, nie im Klartext. Gängige Backends und ihre
`params`:

```
sftp   : host, port, user, pass           smb  : host, port, user, pass
ftp    : host, port, user, pass           webdav: url, vendor, user, pass
s3     : provider, access_key_id, secret_access_key, endpoint, region
drive  : token, scope                     (token = output of `rclone authorize "drive"`)
```

**On-Device-OAuth (kein PC).** Backends, die eine Browser-Anmeldung brauchen (Google Drive,
Dropbox, OneDrive, Box, pCloud), benötigen keinen Desktop und keinen manuell eingefügten
Token. Rufe `remote-authorize` mit `{backend}` auf: die Engine führt `rclone authorize <backend>`
gegen einen lokalen Callback-Server (`127.0.0.1:53682`) aus und öffnet den Browser des Telefons
selbst über einen Android-VIEW-Intent auf der Zustimmungsseite des Anbieters und gibt
`{ok:true,url}` zurück (oder `{ok:false,code:"ERR_AUTHORIZE"}`). Frage `remote-authorize-poll`
(`{}`) ab: es gibt `{ok:true,done:false,url}` während des Wartens und `{ok:true,done:true,token}`
zurück, sobald der Nutzer zustimmt, übergib diesen `token` an `remote-add`.
`remote-authorize-cancel` (`{}`) stoppt eine ausstehende Autorisierung (`{ok:true,cancelled:true}`).
Das manuelle Einfügen der Ausgabe von `rclone authorize "<backend>"` von einem beliebigen
Computer wird weiterhin als Fallback unterstützt.

Google Drive hat zwei Wege: dieses `drive`-Remote oder die optionale Begleit-App. rclone stellt seinen
geteilten OAuth-Client ein, nutze also den des Nutzers: übergib `client_id` und `client_secret` an
`remote-authorize` und dieselben beiden in den `params` von `remote-add` zusammen mit dem Token. Ein Token
funktioniert nur mit dem Client, der ihn angefordert hat. Beide enden als gewöhnliche Ziele.

### Netzwerkrichtlinie

Das config-Feld `network_policy` steuert, welche Verbindung Cloud-Transfers nutzen dürfen: `any`
(Standard), `wifi`, `mobile` oder `off` (gar kein Cloud-Transfer). Setze es mit `config-set`. Wenn
es `wifi` oder `mobile` ist, prüft jeder Cloud-Transfer (Full-`rclone`/Drive-Upload, Mirror-Sync,
`restic`-Remote-Snapshot-Backup/-Restore, Mirror-Restore) zuerst den aktiven Transport und bricht
mit `ERR_NET_POLICY` ab, wenn er nicht passt, sowohl für manuelle als auch für geplante Aufträge.
Bei `off` brechen sie alle mit diesem Code ab. Lokale Ziele werden nie eingeschränkt.

### Cloud-Integrität und Kontingent

- **Prüfsummen-Versiegelung (rclone, Full-Modus).** Nach einem erfolgreichen Kopiervorgang auf ein
  `rclone`-Remote führt, bei aktivem `verify`, die Engine eine Remote-Prüfsummenprüfung
  (`rclone check`) durch, eine Abweichung lässt die Operation mit `ERR_VERIFY` fehlschlagen.
  Backends, die keinen gemeinsamen Hash mit der lokalen Seite teilen, werden übersprungen (kein
  Fehlschlag).
- **Kontingentprüfung (Cloud, Full-Modus).** Vor einem Upload im Full-Modus zu einem
  `rclone`-Remote fragt die Engine den freien Speicher des Remotes ab (`rclone about --json`) und
  verweigert mit `ERR_QUOTA`, wenn das Backup nicht passen würde. Remotes, die keine
  Kontingentinformationen melden, werden übersprungen. Der Mirror-Modus ist ein Delta-Sync und
  ist ausgenommen.

### Cloud-Binärdateien (`lite`-Edition)

Eine `full`-Edition bündelt alle Binärdateien und braucht nie das Netzwerk. Die `lite`-Edition
lässt die zwei größten weg, `rclone` und `restic`, und holt sie bei Bedarf beim ersten Mal, wenn
du eine Cloud- oder Snapshot-Aktion ausführst. `cloud-status` meldet, ob sie bereits vorhanden
sind, ob diese Edition sie holen kann, und die Download-Größe in Bytes. `cloud-fetch` läuft
**abgekoppelt** (frage `progress` mit seiner `opid` per Polling ab): es lädt das
architekturspezifische `rclone`+`restic`-Addon herunter, verifiziert es gegen die im Modul
eingebackene SHA-256 und installiert es in den Runtime-Cache. Seine Fortschrittsphasen sind
`downloading`, `verifying` und `installing`, der finale Code ist `ERR_NONE` bei Erfolg oder
`ERR_FETCH` (Download fehlgeschlagen) / `ERR_FETCH_VERIFY` (Prüfsumme stimmt nicht, verworfen)
bei Fehlschlag. In einer `full`-Edition ist es überflüssig. Ein `backup`/`restore` zu einem
Cloud- oder Snapshot-Ziel in der `lite`-Edition schlägt, bevor die Binärdateien vorhanden sind,
mit `ERR_CLOUD_FETCHABLE` fehl, der Client sollte anbieten, `cloud-fetch` auszuführen, und es
dann erneut versuchen.

### Spezial-Backup-Kategorien

`special-categories` meldet, welche systemweiten Kategorien ein Gerät hat, `special-backup`
erfasst die, die du in `categories` übergibst, und `special-restore` wendet sie erneut an. Die
Kategorien sind:

| Kategorie | Was es ist | Restore-Semantik |
|----------|-----------|-------------------|
| `messages` | SMS/MMS | Provider-Ersetzung (löschen + extrahieren) |
| `rcs` | RCS-Chat (Google Messages, `bugle_db`), auch portabel nach `rcs.json` exportiert | App-Daten ersetzen (löschen + extrahieren), dasselbe Gerät |
| `contacts` | Kontakte und Anrufliste | Provider-Ersetzung (löschen + extrahieren) |
| `wifi` | gespeicherte WLAN-Netzwerke | Provider-Ersetzung (löschen + extrahieren) |
| `bluetooth` | Bluetooth-Kopplungen | Provider-Ersetzung (löschen + extrahieren) |
| `calendar` | der Kalender-Provider (`com.android.providers.calendar`, App + Daten), außerdem portabel nach `calendar.json` exportiert | Provider-Ersetzung (löschen + extrahieren) |
| `wallpaper` | Start- und Sperrbildschirm-Hintergrund samt `wallpaper_info.xml`, roh (binär) gespeichert | Dateien ersetzt |
| `dns` | der private DNS-Modus und -Spezifizierer, aus den Einstellungen gelesen | idempotentes `settings put` |
| `system_settings` | der vollständige Dump der system-/global-/secure-Einstellungen | **Opt-in**, idempotentes `settings put`, überschreibt Geräteeinstellungen |

**`system_settings` ist strikt Opt-in und bei der Wiederherstellung destruktiv.** Wie `ssaid`
überschreibt es beim Wiederherstellen geräteweite Einstellungen, daher ist es hinter einer
ausdrücklichen Nutzereinwilligung abgesichert und wird in den Audit-Trail geschrieben. Die Kategorie
nur aufzulisten reicht nicht: der Aufruf muss auch `"system_settings": true` tragen, beim Backup und
bei der Wiederherstellung, sonst wird sie übersprungen. Wähle sie nie standardmäßig aus, nur auf
eine direkte, bewusste Nutzeranfrage hin.
Was zum Gerät selbst gehört, wird nie geschrieben: seine IDs, USB-Debugging, die App-Überprüfung und der Einrichtungsstatus.

### Eigenständiges Pfad-Backup

`path-backup` / `path-restore` sichern und stellen **jeden absoluten Pfad** wieder her, einen Ordner
oder eine einzelne Datei, auf dem geteilten Speicher oder unter `/data`, außerhalb des
App-bezogenen Modells. Das Archiv wird als `tar.zst` plus eine `manifest.json` in VDBackups eigenem
Format geschrieben (SHA-256-versiegelt, mit einem RECOVERY-Kit, wenn verschlüsselt) unter `.paths/`
im Backup-Verzeichnis.

```json
// path-backup
{ "path": "/sdcard/DCIM/Camera", "compression": "zstd:10",
  "encrypt_data": true, "password": "..." }
// path-restore
{ "ref": "<.paths ref>", "confirm": true, "password": "..." }
```

- Der Quellpfad muss **absolut** sein und unter einem der erlaubten Roots liegen:
  `/storage/emulated`, `/data/media`, `/sdcard`, `/data` oder eine eingehängte SD-Karte oder ein
  USB-Laufwerk (`/storage/<id>`, `/mnt/media_rw/<id>`). Ein Pfad, der nicht existiert, schlägt mit
  `ERR_NO_PATH` fehl, ein Pfad außerhalb der erlaubten Roots oder einer, der `..` enthält, schlägt
  mit `ERR_BAD_PATH` fehl.
- `path-restore` schreibt an den ursprünglichen Ort zurück, ist also destruktiv und erfordert
  `"confirm": true`, eine reibungsstarke Sperre, wie `special-restore`. Ein `ref`, das kein gültiges
  Pfad-Backup ist, schlägt mit `ERR_BAD_REF` fehl.
- **Verschlüsselung** ist an, wenn `encrypt_data` true ist, im Aufruf oder in der Konfiguration,
  oder wenn der Aufruf nur ein `password` sendet. Die Passphrase ist `password` oder die
  gespeicherte Standard-Passphrase. Ist keine von beiden verfügbar, schlägt das Backup mit
  `ERR_CRYPTO_PASS` fehl, es wird nie im Klartext geschrieben.
- Beide laufen **abgekoppelt**, frage `progress` mit der zurückgegebenen `opid` per Polling ab.

### /data/adb-Dateisystem-Backup

`adb-backup` / `adb-restore` sichern und stellen die Root-Umgebung unter /data/adb wieder her (Module,
ihre Daten und Konfigurationen), gesteuert von einem faulen Baum-Picker (`adb-list` eine Ebene nach der
anderen, `adb-du` für die Größe eines Ordners auf Anfrage).

- Vollständig oder selektiv an beiden Enden: lass `paths` für alles weg, oder übergib die gewählten
  Unterpfade (relativ zu /data/adb), die Wiederherstellung nimmt dieselben `paths`.
- **Datei-genaue Treue:** das Archiv behält den SELinux-Kontext, Eigentümer und xattrs jeder Datei, und
  die Wiederherstellung verlässt sich darauf, sie wendet NIE ein pauschales `chcon` an, das die
  heterogenen Kontexte von /data/adb einebnen und Root brechen würde. `adb-restore` extrahiert ÜBER den
  Live-Baum, es wischt ihn nie.
- **Umkehrbar:** bevor es irgendetwas überschreibt, erstellt `adb-restore` einen Rollback-Snapshot
  genau der Pfade, die es überschreiben wird (dieselbe Datei-genaue Treue), nach `.adb_rollback/`
  außerhalb von /data/adb, nie automatisch entfernt, sodass die Wiederherstellung rückgängig gemacht
  werden kann, und wenn dieser Snapshot nicht erstellt werden kann, bricht es ab, statt unwiederbringlich
  zu überschreiben.
  Ist das Backup verschlüsselt, wird der Rollback-Snapshot mit derselben Passphrase verschlüsselt.
- Selbstreferenz: die eigene Ausgabe des Backups und das Staging des Moduls werden ausgeschlossen, sodass
  ein Backup nie sich selbst enthält.
- `adb-index` gibt die gespeicherte Dateiliste eines Backups zurück, damit eine Wiederherstellung ihren
  Baum zeigen kann, die UI-Auswahl wird vollständig über `paths` ausgedrückt (ein voll angehakter Ordner
  ist ein Pfad, ein teilweise angehakter steigt zu seinen angehakten Kindern ab, sodass keine
  Ausschlussliste nötig ist).
- `adb-restore` erfordert `"confirm": true` (reibungsstarke Sperre), beide laufen abgekoppelt, frage `progress` ab.

### `keystore-*` (KeyStore-Tresor)

Apps bewahren Geheimnisse (Anmeldungen, Token) hinter Android-KeyStore-Schlüsseln auf, die
außerhalb des Datenordners der App liegen. Ein verschlüsseltes Voll-Backup und ein Snapshot
enthalten die Schlüssel und die Konten der App (Elementtyp `login`, abschaltbar mit dem
Config-Schlüssel `app_logins=false`), und eine Wiederherstellung bringt sie zurück und probiert
jeden Schlüssel aus. Der Tresor gilt für das ganze Gerät: auf einem Software-Backend
(TEESimulator, OhMyKeymint, TrickyStore) sichert `keystore-backup` `/data/misc/keystore` und die
Krypto des aktiven Backends als Einheit als Snapshot, und `keystore-restore` spielt sie auf das
SELBE Backend zurück.

- **Immer verschlüsselt:** der Tresor ist rohes Schlüsselmaterial, sodass `keystore-backup` ohne eine
  Passphrase ablehnt und mit age verschlüsselt.
- **Backend-Gate:** `keystore-restore` lehnt mit `ERR_KS_BACKEND_MISMATCH` ab, wenn das aktuelle Backend
  (siehe `keystore-info`) von dem zur Backup-Zeit aufgezeichneten abweicht, weil die Schlüssel sich unter
  einer anderen KeyMint-Wurzel nicht entschlüsseln ließen.
- **Bildschirmsperre:** der Keystore enthält auch den Schlüssel hinter der Bildschirmsperre. Der
  vollständige Tausch findet nur statt, wenn dieser Schlüssel im Tresor und auf dem Gerät derselbe
  ist, geprüft beim Aufruf und noch einmal beim Booten.
- **Umkehrbar + beim Booten angewendet:** bevor sich irgendetwas ändert, macht es einen Snapshot des aktuellen
  Keystores nach `.keystore_rollback/` (nie automatisch entfernt), prüft, dass sich die bereitgestellte db
  öffnen lässt (`PRAGMA integrity_check`), und richtet einen Tausch ein, den `post-fs-data.sh` beim nächsten
  Booten anwendet, BEVOR keystore2 die db öffnet (ein Überschreiben im laufenden Betrieb würde sie
  beschädigen). Die Operation schließt mit `WARN_KS_REBOOT` ab. Zum Anwenden neu starten.
  Ist das Backup verschlüsselt, wird der Rollback-Snapshot mit derselben Passphrase verschlüsselt.
- **Proaktive Schutzkopien:** `keystore-safeguard` (beim Booten von `service.sh` ausgeführt,
  Opt-out-Konfig `keystore_safeguard=false`) hält einen lokalen, nur-Root, keep-last-N bekannt-guten
  Snapshot, dedupliziert per sha, sodass ein AUSSERHALB von VDBackup gemachter Fehler (ein
  Backend-Wechsel) über `keystore-safeguard-restore` rückgängig gemacht werden kann, ohne zuvor ein
  manuelles Tresor-Backup gemacht zu haben. Dieselbe Doktrin wie die `.bak`-Sicherungskopien von
  `ssaid`/`packages.xml`, die `xml_edit` bereits vor jeder System-XML-Bearbeitung schreibt.

### `update-check`

`update-check` meldet, ob eine neuere Version des Moduls veröffentlicht wurde, damit ein Agent (oder
die WebUI) sie anzeigen kann. Es ist ein **Lese-Verb, das sofort zurückkehrt**: es ist **nicht**
abgekoppelt, es gibt also keine `opid` zum Abfragen. Die WebUI ruft es über **Nach Updates suchen**
auf und beim Öffnen von selbst, höchstens einmal pro Stunde. Es ruft das veröffentlichte
Update-Manifest des Moduls ab (die `updateJson`-URL aus `module.prop`) mit dem mitgelieferten
`curl`, oder mit `rclone`, wenn das fehlschlägt, über eine root-seitige HTTP-Anfrage, das läuft
außerhalb des WebView und unterliegt daher nicht der CSP der WebUI, und vergleicht den
veröffentlichten `versionCode` mit dem installierten. Das einzige Argument ist ein optionaler
`timeout` in Sekunden (Standard 20).

Bei Erfolg gibt es zurück:

| Feld | Typ | Bedeutung |
|------|-----|-----------|
| `ok` | bool | `true` |
| `current_version` | string | der installierte versionName |
| `current_code` | int | der installierte versionCode |
| `latest_version` | string | der veröffentlichte versionName |
| `latest_code` | int | der veröffentlichte versionCode |
| `update_available` | bool | `true`, wenn `latest_code` größer als `current_code` ist |
| `zipUrl` | string | die URL des veröffentlichten Zips |
| `changelog` | string | die URL des veröffentlichten Changelogs |
| `notes` | string | die Release-Notes |

Wenn es keine `updateJson`-URL gibt, die Netzwerkanfrage fehlschlägt oder das Manifest nicht
geparst werden kann, gibt es `{"ok":false,"code":"ERR_UPDATE_CHECK"}` zurück.

`update-check` **meldet** nur die Verfügbarkeit und die Release-Notes. Das Update selbst wird vom
eigenen Updater des Moduls (Tab **Aktualisierungen**) oder von deinem Root-Manager (KernelSU /
APatch / Magisk) über das `updateJson` des Moduls durchgeführt, nie von diesem Verb.

## Sicherheitsleitplanken, die dein Agent beachten muss

- **`ssaid` ist strikt Opt-in (standardmäßig aus).** Es sichert / stellt die ANDROID_ID des
  Geräts wieder her, indem es eine Systemdatei umschreibt, eine Wiederherstellung greift erst
  nach einem Neustart, und die vorherige Datei wird für ein Rollback immer zuerst gesichert.
  Sende `"ssaid": true` nur auf eine direkte, bewusste Benutzeranfrage hin, niemals standardmäßig.
- **Mutierende Aktionen (restore, delete, import) sind destruktiv** und werden in einem lokalen
  Audit-Protokoll (`logs/audit.jsonl`) festgehalten. Restore ist originalgetreu
  (löschen-dann-extrahieren), sodass die App auf den exakten Zustand des Backups zurückgesetzt
  wird. Bestätige die Absicht, bevor du sie aufrufst.
- **`system_settings` ist Opt-in und destruktiv, genau wie `ssaid`.** Das Wiederherstellen
  überschreibt geräteweite Einstellungen, sende es also nur auf eine direkte Nutzeranfrage hin, es ist
  durch ausdrückliche Einwilligung abgesichert und wird im Audit-Trail festgehalten.
- **Restore ist idempotent.** Rohe Provider-Restores (messages/contacts/wifi/bluetooth/calendar)
  **ersetzen** statt zusammenzuführen, die Provider-Daten werden gelöscht und das Archiv wird darüber
  extrahiert, sodass ein erneutes Wiederherstellen desselben Backups keine Zeilen duplizieren kann.
  `dns` und `system_settings` werden mit idempotentem `settings put` erneut angewendet.
- **Die Archiv-Extraktion ist gegen Path-Traversal abgesichert.** Restore läuft als root, daher wird
  jedes Archiv (restore, import, special-restore, path-restore) geprüft, bevor es extrahiert wird
  und bevor die Daten, die es ersetzt, gelöscht werden: eines, dessen Mitglieder absolute Pfade
  verwenden oder `..` enthalten, wird mit `ERR_UNSAFE_ARCHIVE` abgelehnt. Ein manipuliertes Archiv
  kann nie aus seinem Zielverzeichnis ausbrechen.
- **Schwäche niemals** die Bewahrung ab (SELinux/uid/gid/Modi/xattr) oder die APK-Regel (APKs
  werden immer komprimiert, nie verschlüsselt, es sei denn, `encrypt_apk` ist gesetzt).
- Behandle die JSON-Ausgabe als Quelle der Wahrheit, prüfe `ok`/`code`, frage `progress` per
  Polling ab und gib `ERR_*`-Codes aus, statt zu raten.

Siehe [ARCHITECTURE.md](ARCHITECTURE.md) und
[FILE-STRUCTURE.md](FILE-STRUCTURE.md) für die Interna.

<!-- doc-footer -->

---

> _Diese Dokumentation wurde mit Claude (Anthropic) erstellt und wird von VD171 gepflegt. Korrekturen und Verbesserungen sind willkommen, siehe [CONTRIBUTING.md](CONTRIBUTING.md)._
