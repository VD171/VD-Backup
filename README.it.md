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
  <b>Backup e ripristino completi di app e dati come root, gestiti interamente da una WebUI.</b><br>
  Modulo KernelSU / APatch / Magisk. Nessun avviso "concedi su", nessun cambio di <code>sucompat</code>.
</p>

<p align="center">
  <a href="https://github.com/VD171/VD-Backup/releases">Releases</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/it-Home">Wiki</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/it-USER-GUIDE">Guida utente</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/it-AI-AGENTS">Agenti IA</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/it-ARCHITECTURE">Architettura</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/it-BINARIES">Binari inclusi</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/it-CHANGELOG">Changelog</a> ·
  <a href="https://xdaforums.com/t/VD-Backup.4807267/">XDA thread</a>
</p>

> **Languages:** [English](README.md) · [العربية](README.ar.md) · [Čeština](README.cs.md) · [Deutsch](README.de.md) · [Español](README.es.md) · [فارسی](README.fa.md) · [Français](README.fr.md) · [हिन्दी](README.hi.md) · [Bahasa Indonesia](README.id.md) · Italiano · [日本語](README.ja.md) · [한국어](README.ko.md) · [Nederlands](README.nl.md) · [Polski](README.pl.md) · [Português](README.pt.md) · [Русский](README.ru.md) · [Svenska](README.sv.md) · [ไทย](README.th.md) · [Türkçe](README.tr.md) · [Українська](README.uk.md) · [Tiếng Việt](README.vi.md) · [中文](README.zh.md)

| Home | App | Pianificazione |
|:---:|:---:|:---:|
| <img src="docs/screenshots/it/home-dark.png" alt="Home" width="100%"> | <img src="docs/screenshots/it/apps-dark.png" alt="App" width="100%"> | <img src="docs/screenshots/it/schedule-dark.png" alt="Pianificazione" width="100%"> |
| **Destinazioni** | **Impostazioni** | **Registro attività** |
| <img src="docs/screenshots/it/destinations-dark.png" alt="Destinazioni" width="100%"> | <img src="docs/screenshots/it/settings-dark.png" alt="Impostazioni" width="100%"> | <img src="docs/screenshots/it/activitylog-dark.png" alt="Registro attività" width="100%"> |

---

## Perché

VDBackup è un **modulo WebUI** root che esegue il backup e il ripristino delle tue app e dei
loro dati **senza un'app companion per le funzioni principali**: perché il modulo è
già root, non c'è nulla da "consentire". Punta a coprire tutto ciò che fanno le app di
backup più popolari, in un unico posto, con una WebUI pulita.

È pensato come il **successore** aperto e root-nativo di **Swift Backup, Neo-Backup e
Android-DataBackup**: l'unione di ciò che fanno, sotto AGPLv3, e può persino
importare i backup esistenti di Neo-Backup e Android-DataBackup così da poter migrare.

## Funzionalità

- **App:** APK (base + splits), dati dell'app (`/data/data`), dati protetti dal dispositivo
  (`/data/user_de`), dati esterni (`Android/data`), OBB, media.
- **Dati di sistema/speciali:** permessi, AppOps e (opzionale) SSAID, dove il root lo consente.
- **Modalità di backup:** **Completo** (`tar.zst` portatile), **Snapshot** (incrementale +
  versionato, tramite `restic`), **Mirror** (sincronizzazione 1:1, tramite `rclone`/`rsync`) e **Differenziale** (solo ciò che
  è cambiato dall'ultimo Completo, come un `tar` incrementale standard, compresso come un Completo).
- **Conservazione fedele:** contesti SELinux, uid/gid, modes, xattr e capabilities.
- **Compressione:** nessuna / lz4 / zstd / gzip (gzip = "modalità compatibilità", si apre ovunque).
- **Cifratura:** opzionale e portatile (`age` + passphrase), mai
  legata all'hardware del dispositivo, così un backup si ripristina su un altro dispositivo o si apre su un PC. Un backup cifrato sigilla anche i suoi metadati (permessi, etichetta dell'app, l'elenco dei file), così i file da soli non rivelano nulla, mentre la WebUI continua a elencarlo istantaneamente.
- **Destinazioni:** archiviazione locale, scheda SD o unità USB, SFTP, SMB, WebDAV, FTP, S3 e oltre 70
  altre (`rclone`), oltre ai repository `restic`. Google Drive opzionale tramite un piccolo companion opt-in.
- **Telegram:** esegui il backup su un canale Telegram privato come archiviazione cloud illimitata tramite MTProto, ripristino ed eliminazione anche dalla WebUI.
- **Integrità:** gli archivi di dati sono verificati rispetto al manifest dopo ogni backup, un controllo della
  corruzione rilegge i backup che hai già, e dry-run e restore-test ti permettono di controllare senza toccare
  nulla.
- **Ripristino selettivo e in blocco:** ripristina qualsiasi sottoinsieme degli elementi di un backup, oppure
  seleziona più backup e ripristinali tutti in una volta, elimina i backup e mantieni un log di attività/audit di
  ogni azione distruttiva.
- **Backup speciali:** messaggi (SMS/MMS/RCS), contatti e registro chiamate, Wi-Fi e Bluetooth,
  calendario, sfondo, DNS privato e (opzionale) tutte le impostazioni di sistema, con un'esportazione JSON portatile opzionale di messaggi, registro chiamate, contatti e calendario che puoi aprire su un PC.
- **File di sistema (`/data/adb`):** esegui il backup dell'ambiente root stesso (moduli, i loro
  dati e le loro configurazioni) tutto quanto o un sottoalbero che scegli da un albero dei file, con
  ogni file ripristinato al suo proprietario e contesto SELinux originali così che root continui a funzionare. Avanzato, solo ciò che scegli.
- **Segreti basati su KeyStore:** rileva le app i cui login risiedono dietro una chiave Android KeyStore
  (AndroidX EncryptedSharedPreferences, flutter_secure_storage, o qualsiasi app che possiede una chiave)
  e porta con sé le loro chiavi e i loro account Android in un backup cifrato o in uno Snapshot. Il
  ripristino li rimette al loro posto senza riavvio e prova ogni chiave, così sai se devi accedere di
  nuovo. Un **vault KeyStore** avanzato può catturare e ripristinare l'intero keystore del dispositivo
  sullo **stesso backend software KeyMint** (TEESimulator, OhMyKeymint, TrickyStore), con salvaguardie
  automatiche in stato valido al boot.
- **Pianificazione + automazione:** job ricorrenti di **backup o ripristino** con bersaglio una singola app, un
  insieme, o tutte le app che hai installato, per uno o più utenti Android (incluso un profilo di lavoro), con pruning keep-N, più backup automatico opt-in all'installazione/aggiornamento e un
  elenco di app escluse.
- **Origine di installazione:** le app ripristinate riportano il Play Store come origine di installazione per
  impostazione predefinita (commutabile), un'opzione avanzata opt-in forgia anche il pacchetto e l'origine iniziatori.
- **Montaggio come app di sistema:** monta un'app installata, o ripristina una di cui è stato fatto il
  backup, come app di sistema senza toccare la partizione `/system` reale (sottomodulo overlay systemless,
  compatibile con NoMount), con un suggerimento e un controllo per nasconderla con HMA-OSS e SUSFS.
- **In background:** backup/restore vengono eseguiti in modo scollegato e sopravvivono alla chiusura della WebUI, con
  notifiche di inizio/fine.
- **Migrare qui:** importa i backup esistenti di Neo-Backup e Android-DataBackup,
  inclusi quelli protetti da password.

## Agenti AI

VDBackup è costruito per accogliere assistenti e agenti IA, non solo le persone.
Il engine parla JSON (ogni verbo di `helper.sh` restituisce un singolo oggetto JSON), il
codice, la documentazione e la struttura dei file sono disposti per la lettura da parte delle macchine, e
i contributi assistiti dall'IA vengono esaminati e accettati come qualsiasi altro. Un agente può amministrare
**ogni** azione del modulo senza interfaccia attraverso la stessa API che usa la WebUI. Vedi
**[docs/AI-AGENTS.md](docs/AI-AGENTS.md)** per la superficie di controllo completa, e
[CONTRIBUTING.md](CONTRIBUTING.md#ai-contributors-welcome) per contribuire.

## Installazione

1. Scarica il `VD-Backup-<version>-<edition>.zip` più recente da [Versioni](https://github.com/VD171/VD-Backup/releases) (Android 8.0 o successivo, le edizioni sono spiegate più sotto).
2. Installalo nel gestore KernelSU / APatch / Magisk, utilizzabile subito, senza bisogno di riavviare.
3. Apri la **WebUI** del modulo per configurare ed eseguire i backup. Tutto qui.

**Edizioni.** Ogni release è distribuita come sei zip. `universal-full`, ogni architettura e ogni binario incorporato (incl. `rclone` per i provider cloud e `restic` per gli snapshot), completamente offline, non viene mai scaricato nulla, qualsiasi dispositivo, il più grande. `universal-lite`, ogni architettura senza i due binari più grandi (`rclone`, `restic`), il più piccolo che funziona su qualsiasi dispositivo, esegue ancora backup locali e un Mirror locale senza alcun download, e la prima volta che usi una destinazione cloud (`rclone`) o la modalità snapshot (`restic`) propone di scaricare una volta quel piccolo addon per-architettura (verificato con SHA-256) e lo memorizza nella cache, così anche quelle funzioni funzionano. `<abi>-full` (`arm64-v8a`, `armeabi-v7a`, `x86`, `x86_64`), una singola architettura con ogni binario incorporato, molto più piccolo di `universal-full`. Conosci la tua architettura -> scegli `<abi>-full`, vuoi un solo zip per qualsiasi dispositivo e non ti dispiace un download una tantum per cloud o snapshot -> `universal-lite`, vuoi tutto incorporato senza alcun download (offline / ripristino) -> un'edizione full. Vedi [Versioni](https://github.com/VD171/VD-Backup/releases).

Sei nuovo? La [Guida utente](docs/USER-GUIDE.md) ti accompagna dall'installazione al ripristino.

## Sicurezza

VDBackup viene eseguito come root e gestisce i dati delle tue app e, facoltativamente, le tue credenziali e le passphrase di cifratura, un backup può contenere dati sensibili, quindi proteggilo con una passphrase e conservalo in un luogo di cui ti fidi. Le credenziali sono conservate in file accessibili solo a root nell'archiviazione di Android cifrata per credenziale, bloccata fino al primo sblocco dopo un riavvio. La cifratura dei backup non è mai legata all'hardware del dispositivo, perciò è la passphrase a proteggere un backup cifrato. Segnala una vulnerabilità secondo [SECURITY.md](SECURITY.md).

## Compilazione

Il modulo è shell + WebUI più binari statici per ABI (`tar`, `zstd`, `lz4`,
`rclone`, `rsync`, ssh, `restic`) compilati per `armeabi-v7a`, `arm64-v8a`, `x86`,
`x86_64`. Vedi [CONTRIBUTING.md](CONTRIBUTING.md) e i workflow di CI.

## Portabilità

I tuoi backup **non restano bloccati in questo modulo**. Tutto usa formati standard
(`tar`, `gzip`, `zstd`, `lz4`, `age`, `restic`) che si aprono su Windows, macOS e
Linux con strumenti comuni o gestori di file. Ogni backup cifrato include una
nota **RECOVERY** con i comandi esatti per decifrare ed estrarre su un PC.

## Aggiornamenti incrementali (VDLU)

VDBackup include l'engine **[VDLiveUpdate](https://github.com/VD171/VDLiveUpdate) (VDLU)** (incorporato in `vdlu/`): il modulo si aggiorna scaricando solo i
file che sono cambiati (blob indirizzati per contenuto + un `manifest.json` firmato), invece di riscaricare
l'intero `.zip`. Profilo **Hardened**: la firma ed25519 è obbligatoria e i downgrade sono bloccati, il
`.zip` completo resta valido come ripiego.

- **Live** (senza riavvio per quasi tutto): gli aggiornamenti si applicano all'apertura della WebUI o in background al boot tramite `service.sh`, senza effetto quando nessun feed è raggiungibile. I pochi file che Android legge solo al boot attendono il riavvio successivo, e la WebUI lo segnala.
- **Stato** in `/data/adb/vdbackup/vdlu/`, fuori dal modulo, così da sopravvivere a un reflash.
- **WebUI:** un pannello **Aggiornamenti** con un toast di avanzamento e annullamento. Gli aggiornamenti automatici sono attivi per impostazione predefinita, al boot e all'apertura della WebUI, e si possono disattivare lì.

## Documentazione

- **[Wiki](https://github.com/VD171/VD-Backup/wiki/it-Home)**: la documentazione, consultabile online.
- **[Guida utente](https://github.com/VD171/VD-Backup/wiki/it-USER-GUIDE)**: dall'inizio alla fine, dall'installazione al ripristino.
- **[Agenti IA](https://github.com/VD171/VD-Backup/wiki/it-AI-AGENTS)**: gestisci ogni azione senza interfaccia tramite l'API JSON.
- **[Architettura](https://github.com/VD171/VD-Backup/wiki/it-ARCHITECTURE)** e **[Struttura dei file](https://github.com/VD171/VD-Backup/wiki/it-FILE-STRUCTURE)**: come funziona.
- **[Binari inclusi](https://github.com/VD171/VD-Backup/wiki/it-BINARIES)**: provenienza e SHA-256 di ogni binario precompilato, per un audit completo.
- **[Ripristino](https://github.com/VD171/VD-Backup/wiki/it-RECOVERY)**: apri e decifra un backup su un PC, senza il modulo.
- **[Come contribuire](https://github.com/VD171/VD-Backup/wiki/it-CONTRIBUTING)** e **[Sicurezza](https://github.com/VD171/VD-Backup/wiki/it-SECURITY)**.
- **[Changelog](https://github.com/VD171/VD-Backup/wiki/it-CHANGELOG)** e **[Codice di condotta](https://github.com/VD171/VD-Backup/wiki/it-CODE_OF_CONDUCT)**.

<!-- /vd-docs -->

## Vedi anche

- **[COPG-VD](https://github.com/VD171/COPG-VD)**: spoofing globale dell'impronta del dispositivo, sull'intero dispositivo con ambito per app e una WebUI.
- **[VDdropbear](https://github.com/VD171/VD-dropbear)**: un demone SSH autonomo con root (Dropbear).
- **[VDGoogle](https://github.com/VD171/VD-Google)**: i tuoi servizi Google (RCS, Wallet, attestazioni Play Integrity), letti sul tuo dispositivo tramite root.
- **[VDInstaller](https://github.com/VD171/VD-Installer)**: un installer root via sideload senza attriti per APK singoli, in batch e split, con un interruttore per il verificatore Play Protect e spoofing dell'origine di installazione.
- **[VDInfos](https://github.com/VD171/VD-Infos)**: un debugger di metodi per il dispositivo che legge ogni voce tramite ogni metodo in grado di leggerla e li confronta fianco a fianco.
- **[VDLiveUpdate](https://github.com/VD171/VDLiveUpdate)**: un motore di autoaggiornamento incrementale e senza flash, integrato nei moduli KernelSU, APatch e Magisk.
- **[VDModules](https://github.com/VD171/VD-Modules)**: la casa e il catalogo dell'ecosistema Android di VD171.
- **[@VictorGabriel7Dev/build.prop](https://github.com/VictorGabriel7Dev/build.prop)**: un dataset di fingerprint `build.prop` di Pixel (fork di [@T3SL4](https://github.com/0x11DFE)).
- **[@VictorGabriel7Dev/mtproto-store](https://github.com/VictorGabriel7Dev/mtproto-store)**: usa Telegram come archivio di oggetti da un piccolo CLI Go.

## Contatti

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

## Licenza

[GNU AGPL-3.0-or-later](LICENSE). Copyleft di rete: se esegui una versione modificata,
anche come servizio, devi offrirne il codice sorgente.

## Marchi

VDBackup è un progetto indipendente e non ufficiale. Non è affiliato, approvato o sponsorizzato da Google LLC o da qualsiasi altro fornitore. "Google Drive", "Android" e i relativi nomi e loghi sono marchi dei rispettivi proprietari. VDBackup viene eseguito sul tuo dispositivo e carica solo sulle destinazioni che configuri.

## Etichette

`android` `backup` `restore` `app-data` `migration` `neo-backup` `databackup` `kernelsu` `apatch` `magisk` `webui` `root` `tar` `zstd` `restic` `rclone` `age` `encryption` `ssaid` `appops` `on-device` `agpl` `ai-friendly` `telegram` `rcs` `vdbackup`

---

📣 **Unisciti al canale per gli aggiornamenti:** @Priv8_VD https://t.me/Priv8_VD
