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

> **Languages:** [English](../USER-GUIDE.md) · [العربية](../ar/USER-GUIDE.md) · [Čeština](../cs/USER-GUIDE.md) · [Deutsch](../de/USER-GUIDE.md) · [Español](../es/USER-GUIDE.md) · [فارسی](../fa/USER-GUIDE.md) · [Français](../fr/USER-GUIDE.md) · [हिन्दी](../hi/USER-GUIDE.md) · [Bahasa Indonesia](../id/USER-GUIDE.md) · Italiano · [日本語](../ja/USER-GUIDE.md) · [한국어](../ko/USER-GUIDE.md) · [Nederlands](../nl/USER-GUIDE.md) · [Polski](../pl/USER-GUIDE.md) · [Português](../pt/USER-GUIDE.md) · [Русский](../ru/USER-GUIDE.md) · [Svenska](../sv/USER-GUIDE.md) · [ไทย](../th/USER-GUIDE.md) · [Türkçe](../tr/USER-GUIDE.md) · [Українська](../uk/USER-GUIDE.md) · [Tiếng Việt](../vi/USER-GUIDE.md) · [中文](../zh/USER-GUIDE.md)

---

# Guida utente di VDBackup

Una panoramica completa e accessibile di VDBackup, dall'installazione del modulo alla creazione del
tuo primo backup, al suo ripristino, all'invio nel cloud, alla pianificazione e all'apertura
su un PC anni dopo. Se hai già usato Swift Backup, Neo-Backup o
Android-DataBackup, questo ti sembrerà familiare, solo che tutto avviene in un unico
posto, senza nulla da "consentire".

## Indice

- [1. Cos'è VDBackup](#1-cosè-vdbackup)
- [2. Requisiti](#2-requisiti)
- [3. Installazione e primo avvio](#3-installazione-e-primo-avvio)
- [4. Visita della WebUI](#4-visita-della-webui)
- [5. Creare un backup](#5-creare-un-backup)
  - [5.1 Scegliere cosa salvare](#51-scegliere-cosa-salvare)
  - [5.2 Modalità di backup: Completo, Snapshot, Mirror, Differenziale](#52-modalità-di-backup-completo-snapshot-mirror-differenziale)
  - [5.3 Compressione](#53-compressione)
  - [5.4 Cifratura](#54-cifratura)
  - [5.5 Verifica dopo il backup e simulazione](#55-verifica-dopo-il-backup-e-simulazione)
  - [5.6 Backup speciali (messaggi, registro chiamate, Wi-Fi, Bluetooth, calendario, sfondo, DNS, impostazioni di sistema)](#56-backup-speciali-messaggi-registro-chiamate-wi-fi-bluetooth-calendario-sfondo-dns-impostazioni-di-sistema)
  - [5.7 Backup autonomi di cartelle e file](#57-backup-autonomi-di-cartelle-e-file)
  - [5.8 File di sistema (/data/adb)](#58-file-di-sistema-dataadb)
  - [5.9 Segreti dell'app legati al dispositivo (KeyStore)](#59-segreti-dellapp-legati-al-dispositivo-keystore)
  - [5.10 Vault KeyStore (avanzato)](#510-vault-keystore-avanzato)
  - [5.11 Controllare i backup archiviati per la corruzione (integrity sweep)](#511-controllare-i-backup-archiviati-per-la-corruzione-integrity-sweep)
  - [5.12 Importare dati speciali su un altro dispositivo](#512-importare-dati-speciali-su-un-altro-dispositivo)
- [6. Ripristinare un backup](#6-ripristinare-un-backup)
- [7. Destinazioni: locale e remota](#7-destinazioni-locale-e-remota)
  - [7.1 Backup delle tue impostazioni](#71-backup-delle-tue-impostazioni)
- [8. Pianificazione e ritenzione](#8-pianificazione-e-ritenzione)
- [9. Migrare: importare Neo-Backup e Android-DataBackup](#9-migrare-importare-neo-backup-e-android-databackup)
- [10. SSAID (ANDROID_ID del dispositivo)](#10-ssaid-android_id-del-dispositivo)
- [11. Portabilità: aprire i backup su un PC](#11-portabilità-aprire-i-backup-su-un-pc)
- [12. Pilotare VDBackup da un assistente IA](#12-pilotare-vdbackup-da-un-assistente-ia)
- [13. Risoluzione dei problemi e FAQ](#13-risoluzione-dei-problemi-e-faq)
- [14. Disinstallazione](#14-disinstallazione)

---

## 1. Cos'è VDBackup

VDBackup è un modulo root con una WebUI integrata che esegue il backup e il ripristino delle tue app
e dei loro dati. È progettato come il successore aperto e root-nativo di Swift Backup,
Neo-Backup e Android-DataBackup: mira a fare l'unione di ciò che fanno quegli strumenti, in
un unico posto, e può persino importare i tuoi backup Neo-Backup e
Android-DataBackup esistenti così da poter migrare senza perdere nulla.

La differenza chiave rispetto a una normale app di backup: VDBackup funziona **interamente
dalla WebUI del tuo gestore root**, e il modulo è già root. Non c'è nessuna app compagna
da installare per le funzioni principali, nessun prompt "concedi su" da approvare, e nulla da attivare.
Apri la WebUI, scegli cosa salvare, ed esegui.

Tutto ciò che VDBackup produce usa **formati standard** (tar, gzip, zstd, lz4, age,
restic), quindi i tuoi backup non sono mai bloccati nel modulo e non sono mai legati al tuo
dispositivo specifico. Vedi la [sezione 11](#11-portabilità-aprire-i-backup-su-un-pc).

## Screenshot

| Home | App | Pianificazione |
|:---:|:---:|:---:|
| ![Home](../screenshots/it/home-dark.png) | ![App](../screenshots/it/apps-dark.png) | ![Pianificazione](../screenshots/it/schedule-dark.png) |
| **Destinazioni** | **Impostazioni** | **Registro attività** |
| ![Destinazioni](../screenshots/it/destinations-dark.png) | ![Impostazioni](../screenshots/it/settings-dark.png) | ![Registro attività](../screenshots/it/activitylog-dark.png) |

## 2. Requisiti

- **Un dispositivo Android con root** gestito da **KernelSU**, **APatch** o **Magisk**.
  VDBackup si installa come modulo da quel gestore.
- **Android 8.0 o successivo.**
- Spazio di archiviazione libero sufficiente per i tuoi backup (i backup locali risiedono in
  `/sdcard/VDBackup`, vedi la [sezione 3](#3-installazione-e-primo-avvio)).
- Nient'altro. Il modulo include i binari di cui ha bisogno (tar, zstd, age, rclone, rsync, ssh, restic e
  alcuni altri, l'edizione **lite** scarica rclone e restic al primo utilizzo), quindi **il backup e il
  ripristino locali funzionano completamente offline**.

Alcuni extra a grana fine (AppOps, SSAID, alcuni pezzi di sistema privilegiati) si appoggiano al
framework Android, il modulo li gestisce internamente, con un ripiego in shell puro,
e degradano in modo elegante quando non sono disponibili sul tuo dispositivo.

## 3. Installazione e primo avvio

1. Scarica lo zip dell'ultima release (`VD-Backup-<ver>-<edition>.zip`, vedi sotto quale).
2. Nel tuo gestore KernelSU / APatch / Magisk, flasha lo zip del modulo come qualsiasi altro
   modulo.
3. È utilizzabile immediatamente, **nessun riavvio necessario**. (Solo alcuni ripristini ne richiedono uno,
   come il SSAID, i dati speciali e il vault KeyStore, e ogni sezione lo indica.)
4. Apri la **WebUI** del modulo dal gestore. Quella è l'intera interfaccia.

**Quale edizione scaricare.** Ogni release è distribuita come diverse edizioni zip flashabili, così scarichi solo ciò che ti serve. Scegline una:

- **`VD-Backup-<ver>-universal-full.zip`**: ogni architettura CPU e ogni binario incorporato, inclusi `rclone` (provider cloud: Google Drive, S3 e oltre 70 altri backend rclone) e `restic` (snapshot deduplicati). Completamente offline, non viene mai scaricato nulla. Funziona su qualsiasi dispositivo. Il download più grande.
- **`VD-Backup-<ver>-universal-lite.zip`**: ogni architettura, ma **senza** i due binari più grandi (`rclone` e `restic`). Lo zip più piccolo che funziona su qualsiasi dispositivo, fa comunque backup locali e un **Mirror** locale senza alcun download, con cifratura portabile `age`. La prima volta che usi una destinazione cloud (`rclone`) o la modalità snapshot (`restic`), la WebUI propone di scaricare una volta quel piccolo addon per-architettura (verificato con SHA-256) e lo memorizza nella cache, da quel momento anche quelle funzioni funzionano.
- **`VD-Backup-<ver>-<abi>-full.zip`** (una tra `arm64-v8a`, `armeabi-v7a`, `x86`, `x86_64`), una singola architettura con ogni binario incorporato (le stesse funzioni di `universal-full` ma solo per l'architettura del tuo dispositivo, quindi molto più piccola). Su un telefono ARM è il download più piccolo di tutti.

Se conosci l'architettura del tuo dispositivo e vuoi tutto incorporato, scegli la **`<abi>-full`** corrispondente (la maggior parte dei telefoni è **`arm64-v8a`**). Se vuoi un solo zip che funzioni su qualsiasi dispositivo e non ti dispiace un download una tantum, verificato con SHA-256, la prima volta che usi i provider cloud (`rclone`) o gli snapshot (`restic`), scegli **`universal-lite`**. Se vuoi tutto incorporato senza alcun download (offline / ripristino) e non sei sicuro dell'architettura, scegli un'edizione **full**. All'installazione il modulo conserva solo l'architettura del tuo dispositivo, indipendentemente dall'edizione che flashi.

Al primo avvio il modulo inizializza una configurazione predefinita (solo se non ne esiste ancora una), così che
le tue impostazioni siano preservate attraverso gli aggiornamenti del modulo.

**Dove risiedono i dati di stato.** I dati di lavoro di VDBackup (la tua configurazione, i lavori
pianificati, le destinazioni salvate, i log e la traccia di audit, e l'area di preparazione) risiedono sotto:

```
/data/adb/vdbackup/
```

Password, passphrase, accessi cloud e la chiave del dispositivo sono tenuti a parte, in
`/data/misc_ce/0/vdbackup`, che resta bloccato finché non sblocchi il dispositivo per la prima volta dopo un
riavvio.

**Dove risiedono i backup.** I backup stessi vengono scritti in un'archiviazione visibile all'utente e
cifrata con le credenziali (così sono leggibili solo dopo lo sblocco del dispositivo, e
sopravvivono alla disinstallazione del modulo), una cartella per utente Android:

```
/sdcard/VDBackup/            (= /data/media/<user>/VDBackup)
```

Tienilo a mente per due motivi: i backup occupano spazio sotto `/sdcard/VDBackup`, e
`/data/adb/vdbackup/logs/` è dove guardare se qualcosa va storto.

## 4. Visita della WebUI

La WebUI è organizzata in alcune schede:

- **App**: si apre con una panoramica dei tuoi backup (app, backup, cartelle e lavori pianificati) e una barra di
  archiviazione che mostra quanto spazio usano rispetto a quello libero. Sotto c'è l'elenco delle app installate
  (utente e sistema), ognuna mostrata con il suo vero
  nome, il suo nome di package, e la sua icona (le icone si caricano pigramente e sono in cache, così l'elenco
  resta reattivo). Il pulsante su una riga esegue il backup dell'app, toccare la riga apre la cronologia di
  backup di quell'app, dove puoi ripristinare qualsiasi backup precedente. Puoi filtrare la lista per
  **stato del backup**, non salvato, salvato, o aggiornato dall'ultimo backup, e ogni riga porta un
  piccolo badge per il suo stato, così le app che hanno ancora bisogno di un backup, o di uno nuovo dopo
  un aggiornamento, sono facili da trovare.
  **Seleziona** esegue il backup di più app in una volta.
- **Backup**: i backup che hai già, ognuno che mostra il nome dell'app su una riga e
  il package su quella successiva. Tocca un backup per vedere tutti i suoi dettagli (versione, data, dimensione,
  items inclusi, conteggi di permessi, e il dispositivo da cui proviene). Qui è anche dove
  ripristini, esegui un test di ripristino, elimini un backup, o importi backup da Neo-Backup o
  Android-DataBackup. Puoi anche dare a un backup un nome e dei tag e cercarlo tramite questi, e **Fissa** ne
  blocca uno così che la ritenzione keep-N non lo rimuova mai.
- **Destinazioni**: gestisci dove vanno i backup: l'archiviazione locale più qualsiasi destinazione
  remota che aggiungi (vedi la [sezione 7](#7-destinazioni-locale-e-remota)). Puoi
  testare una destinazione qui prima di affidartici.
- **Impostazioni**: un selettore del tema (Sistema, Scuro o Chiaro), un selettore del colore d'accento (preset, un colore
  personalizzato, o ripristino) e un selettore di lingua (l'interfaccia viene visualizzata da destra a sinistra per l'arabo e il persiano), un cursore di scala dell'interfaccia che trascini
  per ridimensionare l'intera interfaccia (intestazione, contenuto e navigazione inferiore insieme) da 85% a 120% (100% è il valore predefinito), per schermi di diverse densità di pixel,
  i valori predefiniti per i nuovi
  lavori (compressione predefinita, verify attivo/disattivo, cifratura predefinita), la politica di rete per i
  trasferimenti cloud (vedi la [sezione 7](#7-destinazioni-locale-e-remota)), il backup automatico e l'elenco delle app escluse,
  l'opzione dell'origine di installazione, una passphrase predefinita, i preset, il controllo della corruzione dei
  backup, l'esportazione delle impostazioni e un ripristino da zero. Le impostazioni on/off usano interruttori in
  stile Android.
- **Pianificazione**: i tuoi lavori pianificati, il modulo per aggiungerne uno, e il registro attività (vedi la
  [sezione 8](#8-pianificazione-e-ritenzione)).
- **Aggiornamenti**: l'updater del modulo stesso e le sue opzioni, più **Controlla aggiornamenti**, che segnala se
  è stata pubblicata una versione più recente. L'updater scarica solo i file cambiati e li applica senza flash. Si
  avvia da solo al boot e all'apertura della WebUI, e qui puoi disattivare entrambi. Funziona anche flashare uno
  zip più recente dal tuo gestore root.
- **Info**: versione, link, i moduli VD correlati (Vedi anche) e il manifesto di audit dei binari impacchettati.

L'app controlla inoltre da sola se c'è una versione più recente ogni volta che la apri (al massimo una volta all'ora) e mostra il banner di aggiornamento nella scheda **Aggiornamenti** solo quando c'è, resta in silenzio se aggiornata o offline.

Le conferme e i messaggi usano finestre di dialogo integrate nell'app (non i vecchi pop-up di sistema), e un
ripristino o un'importazione ti chiede di riconoscere che sovrascrive i dati attuali dell'app prima
di procedere.

I backup e i ripristini vengono eseguiti **staccati** come processo root in background. Puoi chiudere la
WebUI, o persino chiudere il gestore root, e l'operazione continua. Quando
torni, la WebUI si riaggancia e mostra l'avanzamento in tempo reale con un'etichetta di fase localizzata. Per
un lavoro in corso la scheda di avanzamento mostra anche la velocità di trasferimento in tempo
reale e il tempo rimanente stimato, più un contatore di item (per esempio "12 di 40") con il nome
dell'item corrente. Sulle
ROM che espongono le notifiche shell ricevi anche una notifica Android quando un lavoro
inizia e finisce, in ogni caso, la scheda di avanzamento integrata nell'app è l'indicatore affidabile.

## 5. Creare un backup

Il flusso di base: apri **App**, scegli un'app, seleziona cosa includere, scegli una modalità,
imposta la compressione e (opzionalmente) la cifratura, poi esegui. L'avanzamento appare in tempo reale e una
notifica ti dice quando è finito.

Mentre un backup o un ripristino è in corso, la sua scheda di avanzamento ha un pulsante **Annulla**. Annullare un backup lo ferma e rimuove qualsiasi copia parziale che aveva iniziato, così non resta nulla scritto a metà. Annullare un ripristino lo ferma anch'esso, ma l'app potrebbe restare parzialmente ripristinata, perciò VDBackup ti avvisa prima, esegui di nuovo il ripristino per completarlo. In entrambi i casi l'operazione viene poi segnalata come annullata, mai lasciata in sospeso.

Nella finestra di backup puoi anche scegliere la **destinazione** di questo backup, archiviazione locale o qualsiasi destinazione cloud/remota aggiunta, senza prima cambiare la destinazione predefinita nelle Impostazioni.

VDBackup esegue due salvaguardie automatiche durante un backup, entrambe attive per impostazione predefinita nelle Impostazioni. **"Metti in pausa per raffreddare quando il dispositivo si surriscalda"** lascia respirare un lavoro lungo, e aspetta che il dispositivo si raffreddi se è davvero caldo, così un backup grande non surriscalda mai il telefono, cambia solo il ritmo, mai la fedeltà. **"Controlla lo spazio libero prima di un backup in blocco"** stima ciò di cui avrà bisogno un backup di più app e si ferma all'inizio, invece che a metà, se l'archiviazione non lo conterrebbe.

Qualche altro interruttore nelle Impostazioni regola come vengono eseguiti i backup. **"Includi le cache delle app nei backup"** è disattivato per impostazione predefinita, perché l'app ricostruisce le cache e queste rendono solo più grande il backup. **"Limite di tempo per app in un blocco (secondi)"** salta un'app che impiega troppo tempo così che il resto del blocco prosegua (1800 per impostazione predefinita, 0 lo disattiva). **"Riapri le app dopo un backup"** riavvia l'app dopo un backup singolo se prima era in esecuzione.

### 5.1 Scegliere cosa salvare

Per ogni app puoi includere qualsiasi combinazione di questi items:

| Item | Cos'è |
|------|-----------|
| **APK** | L'applicazione installata stessa (APK di base + eventuali APK split). |
| **data** | I dati privati dell'app (`/data/data`). Questi sono i soliti "dati dell'app". |
| **device-protected data** | Archiviazione direct-boot / protetta dal dispositivo (`/data/user_de`). Alcune app ci tengono le impostazioni. |
| **external** | I dati esterni dell'app sotto `Android/data`. |
| **OBB** | I file di espansione OBB dell'app (`Android/obb`), usati da alcuni giochi. |
| **media** | I media dell'app sotto `Android/media`. |

Un buon valore predefinito per "salvare completamente questa app" è includerli tutti. Se
vuoi solo i dati (per esempio per spostare un salvataggio di gioco), puoi deselezionare l'APK e i
grandi items OBB/media.

VDBackup preserva anche le cose che rendono un ripristino fedele: contesti SELinux,
proprietà uid/gid, modi dei file, attributi estesi (xattr) e capacità.

Alcune ROM permettono di bloccare la rete per una singola app. **Includi la politica di rete per app** nelle
Impostazioni salva quella scelta e la riapplica al ripristino. È opzionale e disattivata per impostazione
predefinita, come il SSAID.

### 5.2 Modalità di backup: Completo, Snapshot, Mirror, Differenziale

VDBackup offre quattro modalità. La WebUI preseleziona **Completo**, che è la scelta giusta
per la maggior parte delle persone.

- **Completo**: un backup completo, autonomo e portabile, scritto come `tar.zst` (o
  la compressione che scegli). Ogni esecuzione produce un backup indipendente che puoi copiare
  ovunque e aprire su un PC. Ideale per: un'istantanea pulita e portabile di un'app che puoi
  archiviare e spostare. Questa è l'opzione predefinita e la più portabile.
- **Snapshot**: incrementale e versionato, supportato da `restic`. Ogni esecuzione aggiunge un nuovo
  snapshot puntuale a un repository, memorizzando solo ciò che è cambiato e
  deduplicando tra gli snapshot. Ideale per: mantenere una cronologia continua di un'app
  senza pagare la dimensione completa a ogni esecuzione.
- **Mirror**: una sincronizzazione 1:1 dei dati in uso verso la destinazione, supportata da
  `rclone`/`rsync`. Mantiene la destinazione identica a ciò che è sul dispositivo in questo
  momento (i file modificati vengono copiati, i file rimossi vengono eliminati sulla destinazione). Ideale
  per: una copia veloce e sempre aggiornata, per esempio verso un remote cloud. Nota che l'APK
  viene comunque memorizzato compresso anche in un mirror, mai grezzo. Un Mirror **non è cifrato**, i suoi file
  restano leggibili nella destinazione, quindi con la cifratura attiva viene rifiutato invece di essere scritto.
- **Differenziale**: solo ciò che è cambiato dall'ultimo backup locale **Completo**, scritto come
  un `tar` incrementale standard, compresso come un Completo, che si apre su un PC senza restic. Un ripristino posa prima il Completo di
  base, poi applica il differenziale sopra. Ideale per: un'aggiunta rapida e piccola tra un
  backup Completo e l'altro. Disponibile per backup locali e non cifrati (richiede la presenza
  del Completo di base e del suo indice delle modifiche).

### 5.3 Compressione

Puoi scegliere la compressione per un backup Completo:

- **nessuna**: nessuna compressione (la più veloce, la più grande).
- **lz4**: compressione molto veloce e leggera.
- **zstd**: quella predefinita, un buon equilibrio tra velocità e rapporto. Puoi anche scegliere un
  livello (per esempio un livello più alto per un file più piccolo).
- **gzip**: la **"modalità compatibilità"**. gzip si apre con strumenti integrati su
  praticamente qualsiasi computer e nella maggior parte dei gestori di file, senza nulla di extra da installare.
  Scegli questa quando ti interessa soprattutto poter aprire l'archivio ovunque.

Se non scegli, VDBackup usa il suo valore predefinito configurato (zstd a un livello ragionevole).

### 5.4 Cifratura

La cifratura è **opzionale** e portabile. VDBackup cifra con **age** usando una
passphrase (scrypt), scelta specificamente per la portabilità: qualsiasi strumento `age`
standard su qualsiasi sistema operativo può decifrare il tuo backup con la sola passphrase.
La cifratura non è **mai** legata alle chiavi hardware del tuo dispositivo, quindi un backup cifrato
si ripristina su un altro dispositivo e si apre su un PC.

Quando un backup è cifrato, anche i suoi **metadati sono sigillati**, i permessi, l'etichetta
dell'app, le dimensioni dei file e l'elenco dei file sono tutti cifrati, così chiunque metta le mani
solo sui file (una copia nel cloud, una scheda SD rimossa) non ne apprende nulla. La WebUI continua a
elencare istantaneamente i tuoi backup cifrati, perché un piccolo stub di listing è conservato
cifrato con una chiave solo-dispositivo, e un backup spostato su un altro dispositivo resta elencabile
lì una volta inserita la sua passphrase. Solo il nome del pacchetto dell'app resta visibile nel nome
della cartella, così i backup restano portatili e facili da gestire.

Per usare la cifratura, attiva **Cifra i dati** nelle Impostazioni e inserisci una passphrase quando esegui il
backup. Se preferisci non digitarla ogni volta, memorizza una **Passphrase predefinita** nelle Impostazioni, e
un'app può avere invece la propria (**Elementi e tag per app**). Se la cifratura è attiva e non è disponibile
alcuna passphrase, o la modalità non può essere cifrata (Mirror e Differenziale), il backup si ferma con un errore. Non viene mai scritto senza cifratura. La passphrase è ciò
che protegge il backup, quindi scegline una forte, non c'è chiave hardware e nessuna backdoor di recupero.
Quando crei un backup la digiti due volte, così un errore di battitura non ti impedisce di aprirlo.

**La regola dell'APK (importante):**

- L'**APK è sempre memorizzato compresso**, mai grezzo, per risparmiare spazio.
- L'**APK non è cifrato per default**, perché l'APK di un'app è contenuto pubblico.
- La cifratura dell'APK e la cifratura dei dati sono **interruttori indipendenti**. Attivare la cifratura
  dei dati **non** cifra l'APK. Se vuoi specificamente che anche l'APK sia cifrato,
  abilita esplicitamente l'interruttore di cifratura dell'APK.

### 5.5 Verifica dopo il backup e simulazione

Due opzioni di sicurezza ti aiutano a fidarti di un backup prima di affidartici:

- **Verifica dopo il backup**: dopo la scrittura, VDBackup ri-calcola l'hash di ogni archivio di dati e lo confronta con
  il manifesto. Questo è **attivo per default per i backup Completi**. Se un file non corrisponde,
  il lavoro fallisce con un errore chiaro invece di lasciarti con un backup silenziosamente corrotto.
- **Simulazione (solo stima)**: pianifica il lavoro e riporta le dimensioni che produrrebbe **senza scrivere
  nulla**. Usalo per stimare lo spazio o per verificare la tua selezione di items prima di eseguire
  l'operazione vera.

Quando un backup Completo va verso un remote **rclone**, VDBackup aggiunge due salvaguardie in più.
Esegue un passo finale **verificato con checksum** che ricontrolla la copia caricata rispetto
all'originale sul remote, e fa fallire il lavoro (invece di lasciare una copia corrotta nel cloud)
se non corrispondono. E prima di un caricamento Completo controlla lo **spazio libero** del remote e si
ferma per tempo con un chiaro errore di **"spazio insufficiente"** se il backup non ci sta, invece
di riempire il remote e fallire a metà strada. (Un controllo viene saltato quando il remote non riporta lo spazio libero o non
condivide alcun tipo di checksum. Il backup in sé viene comunque eseguito.)

### 5.6 Backup speciali (messaggi, registro chiamate, Wi-Fi, Bluetooth, calendario, sfondo, DNS, impostazioni di sistema)

Sotto gli elenchi di app nella scheda **Backup**, i **Backup speciali** coprono dati a livello
di sistema che non sono legati a una singola app. Scegli le categorie ed eseguine il backup, vengono
archiviati con la stessa conservazione SELinux/xattr e la stessa cifratura opzionale dei backup di app.
Il selettore **Destinazione** di quella sezione stabilisce dove vengono scritti e quali mostra l'elenco:
l'archiviazione interna, o una cartella locale che hai aggiunto in Destinazioni, come una su una scheda SD. La
scheda deve essere inserita, e le destinazioni cloud non sono disponibili per i backup speciali. Le categorie
sono:

| Categoria | Cos'è |
|----------|-----------|
| **Messaggi (SMS/MMS)** | I tuoi messaggi di testo. |
| **Chat RCS (Google Messages)** | Le tue chat RCS da Google Messages, come copia grezza (si ripristina sullo stesso dispositivo) più un'esportazione leggibile. |
| **Contatti e registro chiamate** | I tuoi contatti e la cronologia delle chiamate. |
| **Reti Wi-Fi** | Le tue reti Wi-Fi salvate. |
| **Bluetooth** | I tuoi abbinamenti Bluetooth. |
| **Calendario** | Il provider del calendario (app e dati). Viene scritto anche un **`calendar.json` portabile**, così i tuoi eventi sono leggibili su un PC senza il modulo. |
| **Sfondo** | Il tuo sfondo della home e della schermata di blocco più `wallpaper_info.xml`, memorizzato come immagine grezza. |
| **DNS** | La tua modalità DNS privata e il server. |
| **Impostazioni di sistema** | Un dump completo delle impostazioni system, global e secure del dispositivo. |

Per i messaggi, il registro chiamate, i contatti e il calendario viene scritta anche una **copia portabile** (JSON
apribile), così hai una copia multi-dispositivo che puoi leggere su un PC senza il modulo.

**Le impostazioni di sistema sono opt-in e sovrascrivono le impostazioni del dispositivo al ripristino.**
Proprio come SSAID (vedi la [sezione 10](#10-ssaid-android_id-del-dispositivo)), la categoria **Impostazioni di sistema** è la più
sensibile: ripristinarla sovrascrive le impostazioni a livello di dispositivo, quindi è disattivata a
meno che tu non la selezioni deliberatamente, ti chiede prima di riconoscere, ed è scritta nel log di
attività.
Ciò che appartiene al dispositivo stesso non viene mai scritto: i suoi ID, il debug USB, la verifica delle app e lo stato della configurazione iniziale.

Il ripristino di un backup speciale sovrascrive i dati di sistema in uso e richiede un riavvio, quindi è
protetto da un riconoscimento prominente ed è affidabile sullo stesso dispositivo e sulla stessa ROM. I
ripristini sono **idempotenti**: le categorie grezze (messaggi, contatti, Wi-Fi, Bluetooth, calendario)
vengono ripristinate **sostituendo** i dati invece di fonderli, così ripristinare lo stesso backup due
volte non crea mai duplicati, e DNS e impostazioni di sistema vengono semplicemente riapplicati.

### 5.7 Backup autonomi di cartelle e file

A volte vuoi eseguire il backup di una semplice cartella o di un file che non è un'app, una cartella
della fotocamera, una directory di documenti, un singolo database. VDBackup può eseguire il backup di
**qualsiasi percorso assoluto** sull'archiviazione condivisa, su una scheda SD o unità USB, o sotto `/data`, con lo stesso formato
portabile di un backup di app: un archivio `tar.zst` più un `manifest.json`, sigillato in SHA-256, con
una nota RECOVERY quando lo cifri. Questi backup di percorso sono tenuti separatamente, sotto una
cartella `.paths` nella tua directory dei backup.

- **Scegli un percorso ed eseguine il backup.** La sorgente deve essere un percorso assoluto sotto una
  delle posizioni consentite (`/storage/emulated`, `/data/media`, `/sdcard`, `/data`, o una scheda SD o
  unità USB montata). I percorsi che
  cercano di uscire con `..` vengono rifiutati. Viene rifiutato anche un percorso che poi non si potrebbe
  ripristinare: l'intera radice di un'archiviazione, o qualsiasi cosa sotto `/data/adb` (per quello usa
  [File di sistema](#58-file-di-sistema-dataadb)).
- **Il ripristino riscrive nella posizione originale**, quindi, come ogni ripristino, è distruttivo e ti
  chiede di **confermare** prima di sovrascrivere qualcosa.
- Come i backup di app, i backup e i ripristini di percorso vengono eseguiti **staccati** con avanzamento
  in tempo reale, usano la compressione che scegli, e possono essere cifrati con una passphrase.

### 5.8 File di sistema (`/data/adb`)

`/data/adb` è dove il tuo manager root tiene i moduli installati, i loro dati e la loro
configurazione, l'ambiente root stesso. VDBackup può eseguirne il backup, in tutto o in parte,
così da poter portare la tua configurazione root attraverso un wipe o un cambio di ROM.

- **Totale o selettivo.** Esegui il backup di tutto `/data/adb`, oppure apri l'albero dei file e
  scegli esattamente le cartelle e i file che vuoi, una cartella spuntata a metà include solo i
  figli che hai selezionato.
- **Tutto resta nelle tue mani.** L'albero è neutro, niente è preselezionato o nascosto, tranne i
  file di lavoro di VDBackup stesso, che altrimenti si limiterebbero a fare il backup di sé stesso.
  La compressione e la cifratura sono le stesse opzioni portabili di qualsiasi altro backup.
- **Il ripristino mantiene root funzionante.** Ogni file viene riscritto con il suo proprietario,
  gruppo, modo e contesto SELinux originali, un file alla volta, sopra l'albero vivo (mai una
  cancellazione totale), così che i contesti differenti sotto `/data/adb` siano preservati e il tuo
  manager root continui ad avviarsi.
- **Avanzato.** Questo tocca direttamente l'ambiente root. Il ripristino è distruttivo e ti chiede
  di confermare, un ripristino selettivo riscrive solo i percorsi che hai scelto. Prima di
  sovrascrivere qualcosa, VDBackup scatta uno snapshot di rollback esattamente delle path che toccherà,
  tenuto fuori da `/data/adb`, così il ripristino può essere annullato, e se quello snapshot non può
  essere scattato il ripristino si ferma invece di sovrascrivere in modo irrecuperabile.
  Se il backup è cifrato, lo snapshot di ripristino è cifrato con la stessa passphrase.

### 5.9 Segreti dell'app legati al dispositivo (KeyStore)

Alcune app conservano i loro dati più sensibili, login, token, chiavi di sessione, dietro una chiave
**Android KeyStore**, e alcune tengono un **account** nell'elenco di Android stesso. Entrambi si trovano
**al di fuori della cartella dati dell'app**. Anche questi viaggiano in un **backup cifrato** e in uno
**Snapshot**, e il ripristino li rimette al loro posto senza riavvio. Ogni chiave viene poi provata una
volta, come la userebbe l'app stessa, quindi il risultato che vedi è dimostrato, non presunto.

Cosa un ripristino non può riportare:

- **Chiavi su un altro dispositivo.** Una chiave creata dall'hardware sicuro del dispositivo funziona
  solo sul dispositivo che l'ha creata. VDBackup rimuove quelle che non funzionano, così l'app ne crea di
  nuove, e ti avvisa che **potresti dover accedere di nuovo**.
- **Chiavi legate al blocco schermo**, dopo che il dispositivo è stato formattato.
- **Backup senza cifratura e Mirror.** Le chiavi e le password degli account non vengono mai scritte in
  chiaro. Attiva la cifratura per includerle.
- **I servizi propri di Google.** Le loro chiavi e i loro account appartengono alla registrazione del
  dispositivo.

VDBackup contrassegna un'app che conserva segreti nel KeyStore con un badge **Segreti KeyStore** nei
dettagli del backup. Per lasciare chiavi e account fuori da ogni backup e ripristino, disattiva **Salva
le credenziali delle app (chiavi e account)** nelle Impostazioni.

Su un dispositivo con root il backend KeyStore può essere un modulo come TEESimulator, TrickyStore o
OhMyKeymint. **Passare dall'uno all'altro invalida ogni chiave creata sotto il precedente**, il che
disconnette ogni app con segreti basati su KeyStore, non solo quella che hai ripristinato. Se è successo
dopo il backup, il ripristino lo dice chiaramente. Per mantenere questi login attraverso un wipe o un
cambio di ROM, **fissa un backend e non cambiarlo**.

### 5.10 Vault KeyStore (avanzato)

Le chiavi di ogni app viaggiano già con il suo backup cifrato, come spiega la sezione 5.9. Il **vault
KeyStore** salva in una volta sola l'intero keystore del dispositivo. È pensato per un backend KeyMint
**software** (un modulo root come TEESimulator, OhMyKeymint o TrickyStore), dove il materiale di chiave è
su disco. Si trova nella sezione avanzata insieme a /data/adb.

- **Fare il backup del vault.** Cattura uno snapshot del keystore del dispositivo
  (`/data/misc/keystore`) insieme alla crittografia del backend attivo stesso. Poiché questo è materiale di
  chiave grezzo, il vault è **sempre cifrato** con una passphrase che scegli tu. Il pannello mostra il
  **backend attivo** così sai da cosa dipende il vault.
- **Ripristinare il vault.** Funziona solo sullo **stesso backend** sotto cui il vault è stato
  creato. Se il backend è cambiato, VDBackup rifiuta e te lo dice, perché le chiavi non si decifrerebbero più.
  Il ripristino **si applica al prossimo riavvio** (viene inserito prima che il sistema apra il keystore,
  così il database vivo non viene mai sovrascritto sotto), e il keystore attuale viene **catturato in uno
  snapshot prima** così il ripristino può essere annullato. Il materiale di chiave del backend torna
  insieme a esso. Le sue impostazioni e la tua keybox restano come sono ora.
- **Un blocco schermo diverso.** Il keystore del dispositivo contiene anche la chiave dietro il tuo
  blocco schermo. Se da allora hai cambiato il PIN, la sequenza o la password, o hai formattato il
  dispositivo, sostituire tutto potrebbe **chiuderti fuori dal dispositivo**. VDBackup lo controlla due
  volte, quando lo chiedi e di nuovo al boot. In quel caso rimette solo le chiavi delle app installate,
  subito e senza riavvio. Un vault creato prima della v1.31 non indica a quale app appartiene ogni
  chiave, quindi viene rifiutato.
- **Salvaguardie automatiche.** Così sei coperto anche senza un backup manuale del vault, VDBackup
  mantiene un piccolo anello di **snapshot in stato valido** del keystore, presi automaticamente al boot
  (uno nuovo solo quando è cambiato). Se un errore fuori da VDBackup, come cambiare il backend KeyMint,
  disconnette le tue app, ripristina la salvaguardia di **prima** dell'errore, per data. È leggero
  (deduplicato, keep-last-N). Per disattivarlo, imposta `keystore_safeguard` su `false` in
  `/data/adb/vdbackup/config.json`.

Questa è la stessa dottrina di sicurezza che VDBackup applica già agli altri file di sistema sensibili che
modifica: una copia di backup byte-esatta di `settings_ssaid.xml` e di `packages.xml` viene scritta **prima**
di qualsiasi modifica, e conservata, così anche quelle modifiche sono reversibili.

### 5.11 Controllare i backup archiviati per la corruzione (integrity sweep)

Un backup serve solo se è ancora intatto quando ne hai bisogno. **Controlla la corruzione dei
backup** nelle Impostazioni ricontrolla i tuoi backup archiviati rispetto ai checksum che VDBackup ha registrato
quando ciascuno è stato scritto, così la corruzione silenziosa, il degrado dei bit o un disco che si è riempito a
metà copia vengono colti ora invece che nel momento in cui provi a ripristinare. Copre i backup di app, speciali,
di cartelle, di /data/adb e del vault KeyStore, nell'archiviazione interna e nelle tue destinazioni locali.
I mirror non ne fanno parte.

Di un backup in chiaro viene **ri-hashato** ogni archivio di dati e ogni APK viene verificato per eventuali danni.
Un backup cifrato non può essere hashato senza la sua passphrase, quindi viene controllato per file vuoti, e per
archivi di dati mancanti se è stato creato su questo dispositivo. Il controllo viene eseguito in
background e termina sempre, riporta quanti backup sono stati controllati, quanti sono passati, ed
elenca quelli falliti con il file che non corrispondeva, così puoi eliminare e rifare quello difettoso.

### 5.12 Importare dati speciali su un altro dispositivo

Un backup speciale (sezione 5.6) scrive file affiancati `sms`, `calls` e `calendar` portabili che puoi
portare su un altro telefono, per esempio su una scheda SD. **Importa (unisci)** aggiunge quei file affiancati ai
messaggi, al registro chiamate e al calendario attuali del nuovo dispositivo tramite i provider Android, così sposti i tuoi
messaggi, la cronologia delle chiamate e gli eventi tra dispositivi. L'importazione è **additiva**:
aggiunge righe invece di sostituirle, quindi eseguirla contro dati che hai già può creare duplicati, la
WebUI lo segnala prima che tu cominci. Una riga il cui testo contiene
un'interruzione di riga non può essere importata in questo modo, e nemmeno una che Android rifiuta. Entrambe vengono
saltate e conteggiate, mai scartate in silenzio, e il risultato
ti dice quante ne sono entrate per ogni categoria e quante sono state saltate. **Contatti e RCS non sono
supportati** dall'importazione cross-dispositivo (i contatti richiedono righe raw-contact e data
collegate, RCS non ha un'API di importazione), e vengono segnalati come non supportati.

## 6. Ripristinare un backup

Apri la scheda **Backup**, scegli il backup che vuoi, e avvia il ripristino. Poiché
il ripristino è un'azione distruttiva, VDBackup ti chiede di **confermare** prima, e
registra l'azione in un log di audit locale.

Un ripristino è **fedele**: VDBackup cancella lo stato attuale dell'app ed estrae il
backup, così l'app è riportata allo **stato esatto** catturato in quel backup
(inclusi proprietà, modi, contesti SELinux e xattr). Non è una fusione, è un
vero ripristino al punto temporale del backup. Poiché un ripristino viene eseguito come root,
VDBackup controlla anche ogni archivio prima di estrarre qualsiasi cosa e rifiuta un archivio manomesso
che cerca di scrivere fuori dalla sua destinazione, così un backup modificato non può mai sovrascrivere
il resto del tuo sistema.

Opzioni di ripristino utili:

- **Restore-test**: estrae il backup in un'area di preparazione temporanea e lo verifica
  **senza toccare l'app in uso**. Questo è il modo sicuro per confermare che un backup sia
  intatto e ripristinabile prima di sovrascrivere qualcosa. Se il test fallisce ottieni un
  errore chiaro e la tua app installata resta intatta.
- **Ripristino parziale**: ripristina solo alcuni degli elementi di cui è stato fatto il backup. Per
  esempio, ripristina solo i dati dell'app senza reinstallare l'APK, o ripristina i
  file di salvataggio senza i grandi OBB/media. Scegli gli elementi che vuoi nella schermata di
  ripristino, almeno uno deve essere selezionato. Funziona anche per un **Mirror**.
- Per i backup **Snapshot** e **Mirror**, il ripristino attinge rispettivamente dal repository versionato
  o dalla copia in mirror.
- **Origine di installazione**: per impostazione predefinita un'app ripristinata riporta il **Play Store**
  come origine di installazione (invece di sembrare caricata lateralmente), che è ciò che la maggior parte
  delle app e dei controlli delle app si aspetta. Puoi disattivarlo globalmente nelle Impostazioni o per singolo
  ripristino, e quando è disattivato viene mantenuta l'origine di installazione originale. Un'opzione avanzata
  opt-in **"Falsifica anche l'origine iniziatrice"** va oltre e fa sembrare installati dal Play Store anche il
  pacchetto e l'origine iniziatori dell'app, modifica il database dei pacchetti di sistema (prima ne esegue
  il backup) e ha effetto dopo un riavvio.
- **Ripristina come app di sistema**: per un'app che era un'app di sistema, spunta **Ripristina come app
  di sistema** nella schermata di ripristino. Invece di installarla su `/data`, VDBackup monta l'APK di cui
  è stato fatto il backup (e i suoi split) sotto `/system`, così il sistema la riconosce come una vera app
  di sistema al **riavvio successivo**, e i suoi dati vengono applicati allora. È necessario un riavvio, e i
  dati di un backup cifrato vengono ripristinati a mano dopo quel riavvio. Come per qualsiasi app montata
  come sistema, valuta di nasconderla con **HMA-OSS** e il suo percorso di mount con **SUSFS**.

**Ripristino in blocco.** La scheda **Backup** ha una modalità **Seleziona**, nello stesso modo in cui la scheda
**App** ce l'ha per il backup in blocco. Attiva **Seleziona**, spunta i backup che vuoi con le loro caselle, e
ripristinali tutti in una volta. **Disinstallate** seleziona i backup delle app che non sono più sul dispositivo.
Un'unica finestra di opzioni copre l'intera selezione: il riconoscimento della sovrascrittura, il restore-test e la
scelta della sorgente di installazione si applicano a ogni backup scelto, e vengono ripristinati uno dopo l'altro.
Se alcuni falliscono, il risultato indica quali.
Ogni app viene ripristinata una volta sola, dal suo backup selezionato più recente.

**Eliminare un backup.** Apri i dettagli di un backup (o la cronologia di un'app) e usa **Elimina**.
Ti viene chiesto di confermare, e l'eliminazione viene scritta nel registro attività. Puoi anche
limitare quanti backup mantenere per app (retention) così che quelli vecchi nell'archiviazione interna vengano
potati automaticamente.

**Montare un'app installata come app di sistema.** Dalla cronologia di backup di un'app, **Monta
come sistema** prepara l'APK dell'app in un sottomodulo overlay di VDBackup così che il gestore root lo
serva da `/system/app` (o `/system/priv-app`), la partizione `/system` reale non viene mai toccata. Un'app privilegiata ottiene anche la scrittura automatica della sua allowlist privapp-permissions, così le sue autorizzazioni privilegiate vengono concesse sulle ROM che le impongono. Con
**NoMount** su KernelSU si applica a caldo, altrimenti si applica dopo un riavvio. Questo non dipende mai
dall'avere NoMount installato. L'elenco **App di sistema montate** nella scheda **Backup** mostra ogni app
montata in questo modo, ti permette di usare **Smonta** su una di esse, e controlla se ciascuna è
effettivamente nascosta in HMA-OSS. Dopo un mount, VDBackup suggerisce di nascondere l'app con **HMA-OSS** e
il suo percorso di mount con **SUSFS**, così un'app di sistema che hai aggiunto non rivela il root.

**Impostare o cancellare l'origine di installazione di un'app installata.** Dalla cronologia di
backup di un'app, **Origine di installazione** apre una finestra di dialogo che mostra ciò che il
sistema registra attualmente come installatore dell'app, e ti avvisa se l'app è un indizio
rivelatore: un'app di sistema che porta ancora un installer dello store, cosa che nessuna vera app
di sistema ha. Puoi **cancellare** l'origine (così sembra una vera app di sistema) o **impostarla
sul Play Store** (così sembra installata dallo store). Prima viene eseguito il backup del database
dei pacchetti e la modifica ha effetto dopo un riavvio. Cancellare l'origine è il seguito naturale
del montare un'app come app di sistema.

## 7. Destinazioni: locale e remota

Per default, i backup vengono scritti nell'archiviazione **locale**, in `/sdcard/VDBackup`. Puoi anche aggiungere destinazioni remote nella scheda **Destinazioni**. Per una destinazione
locale, **Sfoglia** apre un selettore di cartelle così che tu possa scegliere una sottocartella invece
di digitare il percorso. Il selettore mostra una scorciatoia a ogni volume di archiviazione, così puoi
eseguire il backup sull'archiviazione interna o su una **scheda SD o unità USB** rimovibile. La scheda non è
cifrata, quindi VDBackup ti ricorda di attivare la cifratura dei backup per essa. I percorsi di sistema come
`/data/adb`, leggibili prima del primo sblocco, vengono rifiutati. Per una destinazione **remota**
(un cloud o un remote rclone), il campo **percorso / sottocartella** opzionale è una sottocartella sul remote in cui tenere
i backup, per esempio `Backups/Phone`, invece della sua radice. Lascialo vuoto per usare la radice. Ogni
app ottiene comunque la propria cartella al suo interno.

Il trasporto remoto è gestito dagli strumenti impacchettati:

- **rclone**: l'hub per un'enorme gamma di remote: **SFTP, SMB, WebDAV, FTP, S3,
  Google Drive** e oltre 70 altri servizi.
- **rsync**: mantiene un **Mirror** sincronizzato sull'archiviazione locale.
- **restic**: repository **Snapshot** cifrati e deduplicati (locali o remoti).
- **Telegram**: il tuo account Telegram come archiviazione esterna illimitata. Scegli la destinazione **Telegram**, accedi una volta (telefono -> codice -> password a due fattori se ne hai una), e i backup vengono caricati in un canale privato. **Ripristina da Telegram** nella scheda **Backup** riporta un backup su questo dispositivo, dove si ripristina come qualsiasi backup locale. Ripristinare sullo **stesso dispositivo** è il caso affidabile (la sessione resta su quel dispositivo).

**Creare un remote cloud (nessun SSH necessario).** Nella scheda Destinazioni, scegli il
tipo di destinazione **rclone** e usa **Aggiungi remoto cloud**. Puoi collegare **qualsiasi backend
rclone**: il menu a tendina offre quelli più diffusi (**Google Drive, Dropbox, OneDrive, Box,
pCloud, Mega, Backblaze B2, S3, SFTP, WebDAV, FTP, SMB**) più un'opzione **Personalizzato (avanzato)**
dove digiti qualsiasi altro tipo di backend e i suoi parametri `key=value`. Compila i campi
(host/user/password, o le chiavi S3, per esempio) e salva. Per i provider che ti fanno accedere
con un browser (Google Drive, Dropbox, OneDrive, Box, pCloud) usa il pulsante **Autorizza nel
browser**: ti fa accedere tramite il browser del telefono stesso e cattura il token
automaticamente, quindi **non serve alcun PC** (incollare un token a mano funziona ancora come
fallback). Il remote appare quindi nell'elenco dei remote della destinazione. Le password sono
memorizzate offuscate, mai in chiaro. Puoi elencare ed eliminare i tuoi remote dallo stesso posto.

Due regole rendono sicuro l'uso remoto:

- **Le credenziali restano su archiviazione cifrata.** Sono conservate in file accessibili solo a root sotto
  `/data/misc_ce/0/vdbackup`, che Android tiene bloccato fino al primo sblocco dopo un riavvio. Un login digitato
  dentro l'indirizzo di un repository restic è l'eccezione: viene salvato con la destinazione sotto
  `/data/adb/vdbackup`.
- **Valida prima di usare.** Usa il test di destinazione nella scheda Destinazioni per
  confermare che una destinazione funzioni prima di puntarci un backup reale.

**Politica di rete (Wi-Fi vs dati mobili).** Nelle Impostazioni, "Trasferimenti cloud tramite" ti permette di
limitare quale connessione i trasferimenti cloud possono usare: **Wi-Fi e dati mobili** (il
valore predefinito), **Solo Wi-Fi**, **Solo dati mobili**, o **Disattivato (nessuna rete)**, che ferma
tutti i trasferimenti cloud. Quando lo limiti, ogni trasferimento
cloud, manuale o pianificato, caricamento o ripristino, verifica prima la connessione attiva
e rifiuta di eseguirsi su quella sbagliata, così una politica solo-Wi-Fi non spende mai dati mobili.
I backup locali non sono mai interessati.

**Tieni una copia locale, o vai solo-remoto.** Quando un backup va verso un remoto che VDBackup può elencare e riscaricare da solo (Telegram o un remoto rclone), è **solo-remoto per impostazione predefinita**: il backup viene caricato e sul dispositivo non resta nulla, il che fa risparmiare spazio e non lascia alcuna traccia locale. Anche un backup inviato a un'altra cartella locale, come una scheda SD, viene tenuto solo lì. Anche Google Drive tramite il compagno conserva sempre una copia locale. Attiva **"Conserva una copia locale quando un backup va a una destinazione"** nelle Impostazioni per tenere la copia anche sul dispositivo per un ripristino locale istantaneo. In entrambi i casi puoi recuperare un backup remoto con **Ripristina dal remoto cloud** nella scheda **Backup**, che elenca i tuoi backup remoti e scarica quello che scegli.

**Più di uno alla volta, e modifica.** In **Ripristina dal remoto cloud** e **Ripristina da
Telegram** puoi selezionare più backup e ripristinarli o eliminarli insieme. Anche i backup di
cartelle e di `/data/adb` compaiono lì: scaricane uno, poi ripristinalo dalla sua sezione. Gli
Snapshot mostrano la dimensione e si possono eliminare, il che libera anche il loro spazio nel
repository. Destinazioni, remoti cloud e pianificazioni hanno un pulsante **Modifica**. Una
password lasciata vuota resta com'è.

**Google Drive.** Hai due modi per raggiungere Google Drive:

1. **Tramite rclone**: aggiungi Drive come un remote rclone come qualsiasi altra destinazione, senza
   app extra. rclone sta ritirando l'accesso a Google condiviso da tutti i suoi utenti, quindi crea il
   tuo **ID client** (gratis, [passaggi qui](https://rclone.org/drive/#making-your-own-client-id)) e inseriscilo con il suo secret nel modulo del
   remote. Poi tocca **Autorizza nel browser**, oppure esegui `rclone authorize "drive" ID SECRET` su un computer e incolla il token
   che stampa. Senza un ID client si usa l'accesso condiviso, finché funziona ancora.
2. **Tramite il compagno opzionale**: una piccola app compagna opt-in che gestisce
   l'accesso a Google e il caricamento su Drive. Viene installata **solo quando scegli esplicitamente
   la destinazione compagna Google Drive**, mai per default, e puoi disinstallarla come
   qualsiasi altra app quando non la usi più. La schermata di consenso Google una tantum è l'unico passo che avviene
   fuori dalla WebUI. Quando il compagno è installato, VDBackup ti ricorda di
   **nasconderlo sempre con [HMA-OSS](https://github.com/frknkrc44/HMA-OSS)** così che la sua presenza non riveli né root né
   un bootloader sbloccato, e si offre di aggiungerlo alla lista [HMA-OSS](https://github.com/frknkrc44/HMA-OSS) per te. VDBackup ti ricorda anche, quando hai backup locali, di nascondere la cartella dei backup (/sdcard/VDBackup) con SUSFS per lo stesso motivo.

### 7.1 Backup delle tue impostazioni

La tua stessa configurazione di VDBackup, le destinazioni, le pianificazioni, le preimpostazioni e le credenziali salvate, può essere scritta in un unico file e portata su un altro dispositivo o ripristinata dopo un'installazione pulita. In **Impostazioni**, sotto **Backup delle impostazioni**:

- **Esporta impostazioni** scrive un file cifrato in `VDBackup/.export`, o nella destinazione locale che scegli lì, come una scheda SD. Chiede sempre una passphrase, perché il file contiene le tue password remote.
- **Importa impostazioni** rilegge un tale file e lo unisce a questo dispositivo. Le voci con lo stesso nome vengono sostituite da quelle importate, tutto il resto rimane: gli altri tuoi remote cloud, i preset e le app escluse, e la chiave che apre i backup fatti su questo dispositivo.
- **Cancella credenziali salvate** rimuove ogni accesso memorizzato in un solo passaggio: password remote, passphrase predefinite, i remoti cloud, la sessione Telegram e la chiave di cifratura del dispositivo. Le tue destinazioni, pianificazioni e backup restano al loro posto.

L'accesso a Telegram non fa parte del file, quindi accedi di nuovo sul nuovo dispositivo.

**Azzera / riparti da zero**, sempre nelle Impostazioni, cancella le impostazioni di questo modulo, i suoi backup locali, o entrambi, a seconda di cosa selezioni. Non può essere annullato. Azzerare le impostazioni rimuove anche gli accessi al cloud salvati su questo dispositivo. Ciò che è archiviato nel cloud non viene mai toccato.

## 8. Pianificazione e ritenzione

VDBackup può eseguire i backup, e i ripristini, automaticamente secondo una pianificazione. Nel pianificatore
definisci un lavoro con:

- un **bersaglio**: una singola app, un insieme di app, o **tutte le app** che hai installato
  (le app di sistema non sono incluse, e le app escluse vengono saltate), e gli items/la modalità da usare,
- gli **utenti di cui fare backup**: su un dispositivo con più di un utente, scegli utenti specifici o
  **Tutti gli utenti** (che copre anche un utente aggiunto in seguito, come un profilo di lavoro), e il
  lavoro esegue poi un backup per utente,
- un'**azione**: **Esegui backup** (predefinita) o **Ripristina l'ultimo**, che ripristina il backup più recente di ogni app
  bersaglio nell'archiviazione interna,
- una destinazione,
- una **pianificazione di tipo cron**: oraria, giornaliera o settimanale, a un orario che scegli (HH:MM),
- un'impostazione di **ritenzione**: **mantieni gli N** backup più recenti di ogni app, quelli più vecchi
  vengono potati automaticamente (solo nell'archiviazione interna, vedi sotto),
- **condizioni di esecuzione** opzionali: solo in **Wi-Fi**, solo mentre è in **carica**, solo con
  un **livello minimo di batteria**, e solo nei **giorni della settimana** scelti.

I lavori pianificati sono attivati da un battito di cuore all'avvio nel modulo: quando un lavoro è
dovuto viene eseguito, registra l'orario della sua ultima esecuzione così da non attivarsi due volte, e applica la
ritenzione per potare i vecchi backup. Poiché tutto viene eseguito come root in background, i
backup pianificati non hanno bisogno che la WebUI sia aperta.

**Che cosa copre la ritenzione.** Keep-N agisce sui backup in `/sdcard/VDBackup`. I backup che risiedono solo
su una scheda SD, un remoto cloud o Telegram non vengono potati, quindi elimina tu stesso quelli vecchi da lì
tramite la WebUI, oppure attiva **Applica "Conserva gli ultimi N" anche ai cloud e agli Snapshot** nelle
Impostazioni. In questo modo i più vecchi vengono eliminati anche lì, contando solo ciò che questo dispositivo
ha inviato dalla v1.31 in poi. I backup fissati vengono sempre mantenuti, così come un backup Completo di cui
un Differenziale ha ancora bisogno. I backup che avvii a mano vengono potati solo se attivi **Applica
"Conserva gli ultimi N" anche ai backup manuali**.

**Cartelle e `/data/adb`.** Un'attività può salvare una o più cartelle, o `/data/adb`, al posto
delle app. Keep-N conta allora le copie di ogni cartella, o di `/data/adb`. Anche un backup di
cartella avviato a mano accetta più cartelle alla volta.

**Condizioni di esecuzione (gate).** Un lavoro pianificato può portare condizioni che devono valere
perché venga eseguito: solo Wi-Fi, solo in carica, un livello minimo di batteria, e giorni
specifici della settimana. Quando un lavoro è dovuto ma una condizione non è soddisfatta, viene
**saltato e riprovato al controllo successivo**. La sua pianificazione non avanza, quindi viene
eseguito non appena la condizione è soddisfatta. Un controllo termico integrato salta anche un
lavoro pianificato mentre il dispositivo è troppo caldo. Ognuno di questi salti viene registrato nel
registro attività.

**Il ripristino pianificato sovrascrive a ogni esecuzione.** Un lavoro **Ripristina l'ultimo** ripristina di nuovo il
backup più recente di ogni app bersaglio ogni volta che scatta, e il ripristino è distruttivo: a ogni esecuzione
**sovrascrive i dati attuali dell'app** con il backup più recente. Questo è deliberato e opt-in, sceglilo solo
quando vuoi mantenere i bersagli al loro backup più recente.

**Backup automatico all'installazione/aggiornamento.** Nelle Impostazioni puoi attivare il **backup
automatico**: lo stesso battito di cuore in background nota le app appena installate o aggiornate e
ne esegue il backup per te (con ritenzione keep-N). La prima esecuzione registra solo ciò che è
installato, così abilitarlo non esegue mai il backup dell'intero dispositivo tutto in una volta.

**App escluse (blocklist).** Sempre nelle Impostazioni, puoi escludere le app di cui non vuoi mai eseguire
il backup automaticamente o su pianificazione, puoi aggiungerne diverse in una volta (selezione multipla), e le app escluse vengono saltate da entrambi.

**Preset di backup.** Anche nelle Impostazioni puoi salvare preset con nome, insiemi di elementi da includere, come solo APK o APK + OBB, e sceglierne uno nel dialogo di backup per riempire le scelte in una volta.

**Elementi di backup per app.** Anche nelle Impostazioni puoi scegliere esattamente quali elementi ogni app salva nei backup di massa, automatici e pianificati, per esempio solo APK, o APK + OBB. Un singolo backup manuale ti lascia comunque scegliere sul momento, partendo dal set dell'app. Le app che non imposti qui salvano tutto.

**Tag delle app.** Tocca un'app nelle Impostazioni (Elementi e tag per app) per darle etichette libere, ad esempio games o work. Le tue etichette compaiono allora come chip da toccare per attivare sopra l'elenco delle app: toccane una o più per mostrare le app che ne hanno una qualsiasi, e salva l'intero gruppo in una volta. Puoi raggiungerlo anche dalla scheda App: tocca un'app, poi Elementi e tag. Nello stesso posto c'è una **Nota** a testo libero per l'app.

**Registro attività.** La scheda Pianificazione ha un pulsante **Mostra registro attività** che apre una schermata completa
(istantaneamente) che mostra la traccia di audit locale, backup, ripristini, eliminazioni, esecuzioni pianificate e automatiche, e potature, dalla più recente. Un'azione **Esporta registro** salva un file di log (nella cartella dei backup) che puoi allegare a una segnalazione di feedback o di bug.

## 9. Migrare: importare Neo-Backup e Android-DataBackup

Se vieni da Neo-Backup o Android-DataBackup, non devi ricominciare
da capo. Dalla scheda **Backup** puoi **importare** i tuoi backup esistenti:

1. Punta VDBackup alla posizione dei tuoi backup Neo-Backup o Android-DataBackup
   esistenti (import-scan elenca ciò che vi trova).
2. Scegli quali backup importare.
3. Avvia l'importazione. Come le altre operazioni lunghe viene eseguita staccata con avanzamento in tempo reale.

**I backup Neo-Backup cifrati con password sono supportati.** I backup Neo-Backup
cifrati in AES-256 possono essere importati, ti viene **richiesta la password** quando è
necessaria, e la password è usata solo per decifrare, mai memorizzata nella riga di comando.

## 10. SSAID (ANDROID_ID del dispositivo)

Il SSAID è l'`ANDROID_ID` per-app, un identificatore a livello di dispositivo che alcune app leggono.
VDBackup può eseguirne il backup e il ripristino, ma questa è la cosa più sensibile che
tocca, quindi è gestita con cura extra:

- **È OPZIONALE e DISATTIVATO per default.** VDBackup non catturerà né ripristinerà **mai** il
  SSAID a meno che tu non lo attivi esplicitamente per quel lavoro. La WebUI mostra un avviso "Facoltativo"
  chiaramente contrassegnato ed evidenziato ovunque appaia il SSAID (backup e
  ripristino), e resta disattivato finché non aderisci.
- **Si applica solo dopo un riavvio al ripristino.** Il provider delle impostazioni Android mette in cache
  questi valori, quindi un SSAID ripristinato ha effetto solo dopo aver riavviato il dispositivo.
  Riavvia prima di aprire l'app ripristinata: aperta prima, si registra con un nuovo ID.
- **Il valore precedente viene sempre salvato prima.** Prima di sovrascrivere qualsiasi SSAID,
  VDBackup copia il `settings_ssaid.xml` in uso byte per byte in un backup con marca temporale
  (che non viene mai eliminato automaticamente). Se quella copia di sicurezza non può essere fatta, la sovrascrittura
  non avviene. Per tornare indietro, ripristina quel file salvato e riavvia.

**Raccomandazione:** lascia il SSAID disattivato a meno che tu non sappia specificamente di averne bisogno (per
esempio, una particolare app che si lega all'ID del dispositivo e che stai migrando
deliberatamente). Per i normali backup di app e dati non ne hai bisogno.

## 11. Portabilità: aprire i backup su un PC

I tuoi backup **non sono bloccati in questo modulo** e non sono **mai legati all'hardware**.
Tutto usa formati standard, quindi puoi aprire un backup su Windows, macOS o Linux
senza VDBackup installato.

Una cartella di backup Completo contiene un `manifest.json` (la fonte di verità che descrive ogni
file, la versione dell'app e il proprietario/contesto originale), gli APK come `*.apk.zst`, e
gli archivi di dati come `<item>.tar.zst` (o `.tar.gz`, `.tar.lz4`, o `.tar` semplice senza compressione), opzionalmente con un
`.age` finale quando cifrati.

Per aprirne uno su un PC, in breve:

- **Decifra** (solo se il file termina in `.age`) con lo strumento standard `age` e la tua
  passphrase.
- **Decomprimi ed estrai**: `.tar.zst` con `zstd` poi `tar`, `.tar.gz` con `tar`
  direttamente, `.tar.lz4` con lo strumento `lz4` (`lz4 -d`) poi `tar`. Un APK è solo un APK compresso con zstd,
  quindi decomprimere `base.apk.zst` ti dà un normale `base.apk` installabile.
- I backup **Differenziali** richiedono il Completo da cui sono stati creati, indicato in `base` dentro
  `manifest.json`. Estrai prima il Completo e poi il differenziale sopra, entrambi con GNU tar e
  `--listed-incremental=/dev/null`. Senza quell'opzione, i file eliminati dopo il Completo ricompaiono.
- I backup di **Telegram** si scaricano come un unico `<package>__<date>_<version>.vdb.tar`. Estrailo con `tar` e hai
  la normale cartella di backup.
- I repository **Snapshot** si aprono con lo strumento `restic` standard e la password del repository.

Ogni backup cifrato viene fornito con una nota **RECOVERY** contenente gli esatti comandi
da copiare e incollare per Windows, macOS e Linux. Vedi
[`../module/etc/RECOVERY.md`](RECOVERY.md) per il kit completo, passo dopo passo.

Nota che i contesti SELinux, uid/gid e modi sono memorizzati all'interno del tar e vengono
riapplicati correttamente solo quando ripristini su Android, su un PC ottieni comunque tutti i tuoi file,
solo senza che la proprietà specifica di Android venga imposta.

## 12. Pilotare VDBackup da un assistente IA

VDBackup è costruito per essere accogliente verso gli assistenti e gli agenti IA, non solo le persone. La
WebUI è solo uno dei client di una piccola API JSON, un agente può amministrare **ogni** azione
del modulo senza interfaccia tramite quella stessa API (ogni comando restituisce un singolo oggetto JSON,
le operazioni lunghe vengono eseguite staccate e ne interroghi l'avanzamento, e si applicano le stesse
protezioni, il SSAID resta opt-in, le azioni mutanti restano confermate e auditate).

Se vuoi che un assistente esegua i tuoi backup e ripristini per te, indirizzalo a
[`AI-AGENTS.md`](AI-AGENTS.md), che documenta l'intera superficie di controllo: il contratto di
comando, ogni verbo con i suoi argomenti e il suo valore di ritorno, e le regole di sicurezza che un
agente deve rispettare.

## 13. Risoluzione dei problemi e FAQ

**Dove sono i log?** Sotto la directory di stato del modulo,
`/data/adb/vdbackup/logs/`. L'avanzamento in tempo reale di un'operazione in corso è in
`progress-<opid>.json`, e la **traccia di audit** delle azioni mutanti (ripristino, eliminazione,
importazione, modifiche al SSAID) è in `audit.jsonl`.

**Un backup/ripristino sembra bloccato o ho chiuso la WebUI.** Le operazioni vengono eseguite staccate, quindi
chiudere la WebUI non le ferma. Riapri la WebUI e si riaggancia a qualsiasi
operazione in corso e mostra l'avanzamento attuale.

**Ho ricevuto un messaggio `ERR_...`.** Gli errori sono riportati con un codice chiaro. Alcuni
comuni:
- `ERR_VERIFY`, un archivio scritto non corrispondeva all'hash del suo manifesto (la verifica
  ha colto un backup difettoso). Riesegui il backup.
- `ERR_RESTORE_TEST`, un test di ripristino è fallito, il backup non si è estratto/verificato
  in modo pulito e la tua app in uso è rimasta intatta.
- `ERR_UNSAFE_ARCHIVE`, un archivio è stato rifiutato perché cercava di scrivere fuori dalla sua
  directory di destinazione (percorsi assoluti o `..`). Questo ti protegge da un backup manomesso.
  Non è stato scritto nulla.
- `ERR_QUOTA`, un remote cloud non aveva spazio libero sufficiente per un caricamento Completo, il
  backup è stato interrotto prima di caricare qualsiasi cosa.
- `ERR_CRYPTO_PASS`, la cifratura è attiva ma non è stata fornita né memorizzata alcuna passphrase, oppure quella
  fornita è sbagliata.
- `ERR_DEST_AUTH`, la destinazione ha rifiutato l'accesso. Per una scheda SD o un'unità USB, controlla che sia
  inserita.
- `ERR_DEST_UNREACH` o `ERR_DEST_TIMEOUT`, non è stato possibile raggiungere la destinazione, oppure ha impiegato
  troppo tempo a rispondere. Controlla la rete e l'indirizzo.
- `ERR_DEST_DENIED` o `ERR_DEST_PATH`, l'accesso funziona, ma quella cartella non può essere usata: manca il
  permesso, oppure non esiste.
- `ERR_RESTORE_SPACE`, non c'è abbastanza spazio libero per il ripristino. Viene controllato per primo, quindi
  nulla è stato modificato.
- `ERR_NO_ITEMS`, il backup non contiene nessuno degli elementi che hai selezionato.
- `ERR_MIRROR_ENC`, un Mirror non può essere cifrato. Usa Completo o Snapshot per un backup cifrato.
- `ERR_DEST_EXISTS` o `ERR_REMOTE_EXISTS`, il nome è già usato da un'altra destinazione o da un altro remote.
- `WARN_SNAPSHOT_PARTIAL`, lo snapshot è stato salvato senza alcuni file che non è stato possibile leggere.
- `ERR_CANCELLED`, hai annullato l'operazione.
- `ERR_WORKER_DIED`, l'operazione si è fermata prima di poter finire, spesso perché il dispositivo era a corto di
  memoria. Eseguila di nuovo.

**La mia destinazione remota fallisce.** Usa il **test** di destinazione nella scheda Destinazioni
per validare credenziali e connettività. Ricorda che solo le destinazioni cloud hanno bisogno
della rete, il backup/ripristino locale è completamente offline.

**Qualcosa di tutto questo telefona a casa o scarica a runtime?** Non comunica a nessuno nulla su di te o sui
tuoi backup. A parte le destinazioni cloud che configuri, usa la rete per due cose. Controlla se ci sono
aggiornamenti del modulo e li installa, e l'installazione automatica si può disattivare nella scheda
**Aggiornamenti**. Solo nell'edizione **lite**, scarica `rclone` e `restic` una volta, dopo il tuo consenso.

**Il mio backup si ripristinerà su un telefono diverso?** Sì, i backup sono portabili e non
legati all'hardware del dispositivo. (Il SSAID è l'unica eccezione specifica del dispositivo, ed è opt-in
e applicato al riavvio, vedi la [sezione 10](#10-ssaid-android_id-del-dispositivo).)

**Il mio backup cifrato non si apre, ho perso la passphrase.** Non c'è backdoor di recupero
per progettazione, la passphrase è ciò che protegge il backup. Tienila al sicuro.

## 14. Disinstallazione

Disinstalla VDBackup come qualsiasi altro modulo dal tuo gestore KernelSU / APatch / Magisk. La disinstallazione **conserva la tua configurazione** e rimuove solo lo stato transitorio, quindi reinstallando poi riprende la tua configurazione, le destinazioni e le pianificazioni. Mantiene i tuoi backup in `/sdcard/VDBackup` (formati standard, apribili su un PC senza il modulo), la tua configurazione in `/data/adb/vdbackup`, e le tue credenziali salvate, il rclone.conf e la chiave age in `/data/misc_ce/0/vdbackup` cifrato per credenziale (bloccato fino al primo sblocco). Per rimuovere anche uno di questi, elimina quella cartella manualmente dopo la disinstallazione.

<!-- doc-footer -->

---

> _Questa documentazione è stata generata con Claude (Anthropic) ed è gestita da VD171. Correzioni e miglioramenti sono benvenuti, vedi [CONTRIBUTING.md](CONTRIBUTING.md)._
