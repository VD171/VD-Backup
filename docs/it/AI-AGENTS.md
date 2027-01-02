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

> **Languages:** [English](../AI-AGENTS.md) · [العربية](../ar/AI-AGENTS.md) · [Čeština](../cs/AI-AGENTS.md) · [Deutsch](../de/AI-AGENTS.md) · [Español](../es/AI-AGENTS.md) · [فارسی](../fa/AI-AGENTS.md) · [Français](../fr/AI-AGENTS.md) · [हिन्दी](../hi/AI-AGENTS.md) · [Bahasa Indonesia](../id/AI-AGENTS.md) · Italiano · [日本語](../ja/AI-AGENTS.md) · [한국어](../ko/AI-AGENTS.md) · [Nederlands](../nl/AI-AGENTS.md) · [Polski](../pl/AI-AGENTS.md) · [Português](../pt/AI-AGENTS.md) · [Русский](../ru/AI-AGENTS.md) · [Svenska](../sv/AI-AGENTS.md) · [ไทย](../th/AI-AGENTS.md) · [Türkçe](../tr/AI-AGENTS.md) · [Українська](../uk/AI-AGENTS.md) · [Tiếng Việt](../vi/AI-AGENTS.md) · [中文](../zh/AI-AGENTS.md)

---

# Pilotare VDBackup da un agente IA

VDBackup è costruito in modo che un assistente o un agente IA possa amministrare **ogni** contenuto e
azione del modulo senza interfaccia, allo stesso modo in cui una persona lo fa tramite la WebUI. La
WebUI è solo uno dei client di una piccola API JSON, il tuo agente ne è un altro. Usa l'API,
non raschiare la WebUI.

## Il contratto

Tutto passa attraverso un unico punto di ingresso, eseguito come root sul dispositivo:

```
sh /data/adb/modules/vdbackup/scripts/helper.sh <verb> <base64(JSON-args)>
```

- Gli argomenti sono un singolo oggetto JSON, **codificato in base64**, passato come un unico token argv.
- Il comando stampa **un solo oggetto JSON** su stdout: `{"ok":true,...}` o
  `{"ok":false,"code":"ERR_...","message":"..."}`. Analizzalo, non raschiare mai il testo.
- Le operazioni lunghe (`backup`, `restore`, `import` e ogni altro verbo che la tabella qui sotto mostra
  restituire `{ok,opid}`) rispondono `{"ok":true,"opid":"..."}` immediatamente e vengono eseguite **staccate**
  (sopravvivono alla scomparsa del chiamante/della WebUI). Interroga il loro avanzamento, non sono terminate
  quando la chiamata ritorna.
- `progress` e `cancel` prendono il **base64 della stringa opid grezza**, non un oggetto JSON.
- Un ripristino completato può portare un `warn` non fatale insieme a `ok:true`: `WARN_KEYSTORE_SECRETS`
  (qualche chiave KeyStore o account dell'app non è stato riportato, l'utente potrebbe dover accedere di
  nuovo) o `WARN_KEYSTORE_BACKEND_CHANGED` (il backend KeyStore/KeyMint è cambiato dal backup, quindi
  quei segreti sono di certo persi). Mostralo, non trattarlo come un fallimento.
  `WARN_ACCESS_NOT_RESTORED` significa che l'app è tornata, ma Android ha rifiutato di restituirle l'accesso alle notifiche o all'accessibilità, quindi l'utente deve riattivarlo.
- Ogni operazione termina con un risultato. Una annullata finisce con `done:true`, `ok:false` e
  `ERR_CANCELLED`, e una il cui worker è morto (terminato dal sistema, per esempio) finisce con
  `ERR_WORKER_DIED`.

Un piccolo helper per la tua shell:

```sh
b64() { printf '%s' "$1" | base64 -w0; }
H=/data/adb/modules/vdbackup/scripts/helper.sh
sh "$H" backup "$(b64 '{"package":"com.example.app","mode":"full"}')"
```

Per pilotarlo da una workstation, esegui quel comando tramite il tuo canale root abituale verso il dispositivo
(adb shell come root, o una configurazione SSH-verso-root). Il modulo include binari impacchettati, quindi
una volta installato non necessita di **alcun accesso a internet** per il backup/ripristino locale, solo le
destinazioni cloud (`rclone`/`restic`/ssh) comunicano con la rete.

## Verbi

| Verbo | Args (JSON) | Restituisce |
|------|-------------|---------|
| `ping` | `{}` | `{ok,version,abi,crypto_ok}` (`crypto_ok` = sono presenti gli strumenti necessari alla cifratura con passphrase) |
| `overview` | `{user?}` | `{ok:true,apps,instances,path_backups,jobs,backups_size,free,total}` conteggi (dimensioni in byte): app con backup, totale delle istanze di backup, backup di percorso autonomi, lavori pianificati, dimensione totale dei backup, e lo spazio libero/totale del filesystem dei backup. Non staccata, ritorna immediatamente, usata dalla panoramica iniziale della WebUI. |
| `config-get` | `{}` | l'oggetto di configurazione grezzo, senza l'involucro `ok` (`{}` quando non ne è ancora memorizzato nessuno) |
| `config-set` | l'oggetto di configurazione, o solo le chiavi da cambiare | `{ok,saved}` unisce nella config memorizzata, quindi le chiavi che ometti vengono mantenute. Le liste e le mappe per-app `app_items`, `app_tags` e `app_note` vengono sostituite per intero, quindi inviale complete: una voce che ometti viene rimossa |
| `keygen` | `{}` | `{ok,created,public}` o `{ok,exists,public}` crea la coppia di chiavi `age` del dispositivo, che sigilla soltanto il listing sul dispositivo dei backup cifrati. I backup stessi sono cifrati con una passphrase, e la coppia di chiavi viene creata da sola la prima volta che serve |
| `list-apps` | `{user?}` | `{ok,source,apps:[{package,label,system,versionCode}]}`. Quando l'helper del framework non è disponibile (`source:"shell"`), ogni voce è solo `{package,base}` |
| `installed-packages` | `{}` | `{ok,packages}` nomi dei pacchetti installati per qualsiasi utente Android, in un'unica chiamata rapida. Se una lista non può essere letta, l'intera chiamata fallisce |
| `icon` | `{package,user?,vc?}` | `{ok,package,icon}` (PNG base64, in cache per package+`vc`) |
| `backup` | vedi sotto | `{ok,opid}` (staccato) |
| `restore` | vedi sotto | `{ok,opid}` (staccato) |
| `import` | `{from,ref,password,salt,user}` | `{ok,opid}` (staccato) |
| `import-scan` | `{from,path}` | `{ok,from,backups:[...]}` |
| `progress` | base64(opid) | il `progress-<opid>.json` in tempo reale |
| `cancel` | base64(opid) | `{ok,cancelled}` |
| `list-ops` | `{}` | `{ok,ops:[...]}` (si riaggancia dopo la riconnessione) |
| `icons` | `{user?,items:[{package,vc}]}` | `{ok,icons:{<package>:<b64>}}` `icon` in blocco, i pacchetti senza icona vengono omessi |
| `list-backups` | `{package?,user?}` | `{ok,backups:[{ref,package,label,versionName,versionCode,created_at,mode,note,tags,pinned,encrypted,locked,items}]}` (`encrypted` = i metadati sono sigillati, `locked` = cifrato e questo dispositivo non può leggere nemmeno lo stub di listing, es. un backup da un altro dispositivo, si ripristina comunque con la passphrase). Una voce Mirror riporta anche `dest`. `keystore_secrets` e `keystore_backend` indicano se l'app conserva segreti nel KeyStore e su quale backend |
| `backup-index` | `{user?}` | `{ok,index:{<package>:<versionCode>}}` una mappa veloce del versionCode più recente per package, per il badge e il filtro della scheda Apps, senza il costo di un `list-backups` completo, un mirror (senza versionCode nel nome della sua directory) si mappa a `0`, che la UI considera come già sottoposto a backup, mai come una versione obsoleta |
| `note-set` | `{ref,note?,tags?}` | `{ok}` imposta o cancella il nome personalizzato di un backup (`note`) e le `tags` libere, memorizzato in un file affiancato che viaggia con il backup, ricercabile da `list-backups`. Il `ref` deve trovarsi nell'archivio interno o in una destinazione locale configurata |
| `pin-set` | `{ref,pinned}` | `{ok,pinned}` fissa o sblocca un backup così che la ritenzione (`prune`) non lo elimini mai, un marcatore `.pinned` nella directory del backup che viaggia con esso all'esportazione/importazione, stesse regole di `ref` di `note-set` |
| `list-users` | `{}` | `{ok,users:[{id,name}]}` utenti Android del dispositivo (multi-utente). |
| `list-dirs` | `{path, files?}` | `{ok,path,parent,dirs:[...],files?:[...]}` sottocartelle di un percorso (il selettore file/cartelle), passa `files:true` per elencare anche i file, per gli input che selezionano un file. |
| `make-dir` | `{path, name}` | `{ok,path}` crea una sottocartella in un percorso di archiviazione (l'azione Nuova cartella del selettore), confinata all'archiviazione, rifiuta un nome che contiene una barra. |
| `path-list` | `{user?}` | `{ok,backups:[{ref,source,created_at,encryption,compression,encrypted,locked}]}` backup autonomi di cartella/file. |
| `provenance` | `{}` | manifesto di audit dei binari inclusi (`PROVENANCE.json`). |
| `backup-info` | `{ref,password?}` | `{ok,...}` tutti i dettagli di un backup (versione, origine di installazione, stato, data, modalità, dimensione, elementi, conteggi di permessi, dispositivo, `keystore_secrets`, `keystore_backend`). Per un backup cifrato restituisce `encrypted:true`, `unlocked:false` e i soli campi a livello di stub. Passa la passphrase come `password` per leggere i dettagli sigillati senza ripristinare (`unlocked:true`, o `ERR_CRYPTO_PASS` quando è sbagliata). `keystore_secrets` = l'app conserva segreti dietro una chiave Android KeyStore che nessun backup può portare con sé, `keystore_backend` = la firma del backend KeyStore/KeyMint al momento del backup |
| `keystore-info` | `{}` | `{ok,backend}` la firma del backend KeyStore/KeyMint attivo (es. `teesim:77+trickystore`, o `stock`). Cambiare il backend invalida ogni chiave coniata sotto quello vecchio, quindi le app con segreti basati su KeyStore (login) vengono disconnesse, usalo per mostrare all'utente da cosa dipendono quei segreti. |
| `backup-icon` | `{ref}` | `{ok,icon}` PNG base64 dal manifest (funziona quando l'app è disinstallata) |
| `backup-icons` | `{refs:[...]}` | `{ok,icons:{<ref>:<b64 or "">}}` `backup-icon` in batch, `""` = nessuna icona, ref sconosciute omesse |
| `delete-backup` | `{ref,force?}` | `{ok,deleted}` (ref deve essere sotto la directory dei backup). Rifiuta con `ERR_BASE_IN_USE` se vi si basano backup differenziali, `force:true` lo elimina comunque. |
| `prune` | `{package,user?,keep}` | `{ok,pruned:[...]}` mantiene gli N più recenti di un pacchetto. Agisce solo sull'archivio interno: i backup tenuti su un'altra destinazione locale o su un remote non vengono mai potati. I backup fissati, e un Full di cui un Differential ha ancora bisogno, vengono sempre mantenuti |
| `integrity-sweep` | `{user?}` | `{ok,opid}` (staccato) ricontrolla ogni backup Full e Differential delle app archiviato, e quelli speciali, di cartella, di /data/adb e del vault KeyStore, nell'archivio interno e nelle destinazioni locali. Di un backup in chiaro vengono ri-hashati gli archivi rispetto ai checksum registrati al momento della scrittura, e i suoi APK, che non hanno un checksum registrato, vengono verificati per eventuali danni. Uno cifrato (senza passphrase) viene controllato per file vuoti, e per archivi di dati mancanti quando lo ha creato questo dispositivo. I Mirror non sono coperti. Sola lettura, termina sempre ok, il conteggio finisce in `sweep_result.json`, leggilo con `sweep-result` |
| `sweep-result` | `{}` | `{ok,result}` il conteggio dell'ultima integrity sweep (`{checked,ok,failed:[{package,backup,problem}]}`), oppure `result:null` se nessuna è stata eseguita |
| `log-read` | `{limit?}` | `{ok,entries:[...]}` log di audit, dal più recente |
| `log-export` | `{user?}` | `{ok:true,path}` (percorso assoluto di un `.txt` scritto sotto la directory dei backup) o `{ok:false,code:"ERR_LOG_EXPORT"}`. Scrive un'intestazione build/dispositivo, le ultime 200 voci di attività e i log delle operazioni e gli snapshot di avanzamento più recenti in un unico file di testo visibile all'utente, per una segnalazione di bug. I nomi delle app, le destinazioni e i percorsi vengono oscurati. Non staccata, ritorna immediatamente. |
| `log-clear` | `{}` | `{ok,cleared}` cancella il log delle attività (`audit.jsonl`), mantenendo un singolo timbro che registra la cancellazione e quando, così che la cancellazione sia essa stessa verificabile |
| `special-categories` | `{user?}` | `{ok,categories:[{id,available}]}` (messages/rcs/contacts/wifi/bluetooth/calendar/wallpaper/dns/system_settings, l'ultima contrassegnata anche come `opt_in`) |
| `special-backup` | `{categories,compression?,encrypt_data?,password?,portable?,system_settings?,dest?,user?}` | `{ok,opid}` backup a livello di sistema (staccato). `dest` può essere una destinazione locale come una scheda SD, una cloud viene rifiutata con `ERR_DEST_INCOMPAT` e un volume rimovibile non montato con `ERR_DEST_AUTH`. La categoria `system_settings` richiede anche `system_settings:true`, vedi sotto |
| `special-restore` | `{ref,confirm:true,categories?,password?,system_settings?,user?}` | `{ok,opid}` (richiede riavvio, `confirm` lo abilita). Ripristina per l'utente per cui è stato fatto il backup, `user` si usa solo quando il backup non ne registra uno |
| `special-list` | `{user?,dest?}` | `{ok,backups:[{ref,created_at,categories,encrypted,locked}]}` l'archivio interno, o la destinazione locale indicata in `dest` |
| `special-import` | `{ref,categories?,password?,user?}` | `{ok,opid}` (staccato) UNIONE cross-dispositivo dei file affiancati `sms`/`calls`/`calendar` di un backup speciale (interno o su una destinazione locale) nei provider attuali tramite `content insert`, additiva quindi può duplicare righe. Una riga il cui testo contiene un'interruzione di riga, o che il provider rifiuta, viene saltata e conteggiata. `contacts` importa solo il registro chiamate, le voci dei contatti e `rcs` non sono supportati e vengono segnalati come tali, il conteggio per categoria finisce in `import_result.json`, leggilo con `import-result` |
| `import-result` | `{}` | `{ok,result}` il conteggio dell'ultimo special-import cross-dispositivo (`{imported:[{category,status,count,skipped}]}`, `status` è `imported`, `locked`, `unsupported` o `no_calendar`), oppure `result:null` se nessuno è stato eseguito |
| `path-backup` | `{path,compression?,encrypt_data?,password?,dest?,user?}` | `{ok,opid}` esegue il backup di qualsiasi percorso assoluto come `tar.zst`+`manifest.json` sotto `.paths/` (staccato). È cifrato quando `encrypt_data` è true o viene inviata una `password` |
| `path-restore` | `{ref,confirm:true,password?}` | `{ok,opid}` ripristina un backup di percorso nella sua posizione originale (`confirm` lo abilita, staccato) |
| `adb-list` | `{path?}` | `{ok,path,entries:[{name,type,size,has_children}]}` un livello lazy dell'albero /data/adb (default `/data/adb`), per il selettore. |
| `adb-du` | `{path}` | `{ok,path,size}` dimensione ricorsiva in byte di un sottoalbero /data/adb, su richiesta. |
| `adb-backup` | `{paths?,exclude?,compression?,encrypt_data?,password?,dest?}` | `{ok,opid}` esegue il backup di /data/adb, totale (ometti `paths`) o le sotto-path scelte, con fedeltà SELinux/proprietario per file, sotto `.adb/` (staccato) |
| `adb-restore` | `{ref,paths?,confirm:true,password?}` | `{ok,opid}` ripristina un backup /data/adb SOPRA l'albero vivo, totale o sotto-path scelte, mantenendo il contesto di ogni file (mai un chcon generale), `confirm` lo abilita (staccato) |
| `adb-backups` | `{}` | `{ok,backups:[{ref,created_at,mode,paths,encryption,encrypted,locked}]}` i backup del filesystem /data/adb. |
| `adb-index` | `{ref,password?}` | `{ok,lines:[...]}` l'elenco file dettagliato memorizzato di un backup, per il selettore dell'albero di ripristino. Un backup cifrato sigilla anche questo elenco, quindi serve la `password`. |
| `keystore-backup` | `{password}` | `{ok,opid}` cattura uno snapshot del KeyStore del dispositivo (`/data/misc/keystore`) + la crittografia del backend KeyMint attivo come un'unità, SEMPRE cifrato con passphrase (materiale di chiave grezzo), sotto `.keystore/` (staccato). Materiale di ripristino del dispositivo affinché i login delle app legati al KeyStore sopravvivano a un wipe. |
| `keystore-restore` | `{ref,confirm:true,password}` | `{ok,opid}` ripristina un vault. Rifiuta con `ERR_KS_BACKEND_MISMATCH` se il backend è cambiato (le chiavi non si decifrerebbero), cattura uno snapshot del keystore attuale per il rollback e applica lo scambio al PROSSIMO riavvio (post-fs-data, prima che keystore2 apra il db). Termina con `WARN_KS_REBOOT`. Con un altro blocco schermo o un'altra installazione, tornano solo le chiavi delle app installate, a caldo, e termina con `WARN_KS_APPS`, o con `ERR_KS_OTHER_LOCK` quando il vault non sa a quale app appartiene ogni chiave. `confirm` lo abilita (staccato). |
| `keystore-backups` | `{}` | `{ok,backend,backups:[{ref,created_at,keystore_backend,sha256}]}` i backup locali del vault + il backend in esecuzione ora. |
| `keystore-safeguard` | `{}` | `{ok,saved\|skipped}` crea uno snapshot proattivo, locale, solo-root, keep-last-N e notoriamente valido del keystore (+ crittografia del backend), deduplicato per sha. Eseguito al boot da `service.sh`, disattivabile con la config `keystore_safeguard=false`, profondità con `keystore_safeguard_keep` (predefinito 3). |
| `keystore-safeguards` | `{}` | `{ok,backend,safeguards:[{ref,ts,backend,size}]}` le salvaguardie proattive (dalla più recente). |
| `keystore-safeguard-restore` | `{ref,confirm:true}` | `{ok,opid}` ripristina una salvaguardia (stesso gate di backend + rollback + applicazione-al-riavvio di `keystore-restore`). Termina con `WARN_KS_REBOOT` (staccato). |
| `keystore-app-check` | `{package,user?}` | `{ok,keystore}` pre-controllo in sola lettura: se un'app installata conserva segreti basati su KeyStore (un marcatore `shared_prefs` o una chiave `keystore2` per il suo uid), così che il dialogo di backup possa avvisare prima del backup, non solo nei dettagli del backup dopo. |
| `sysmount-status` | `{}` | `{ok,nomount,nm,ksu,live_capable,metamodule}` (`metamodule` = il metamodulo di mount attivo, vuoto quando non ne è stato trovato nessuno) |
| `sysmount-add` / `sysmount-del` / `sysmount-list` | `{package,priv?,force?}` | monta un'app installata come app di sistema (sottomodulo systemless, a caldo tramite NoMount altrimenti al boot successivo), `priv:true` la serve da `/system/priv-app` e scrive automaticamente la sua allowlist privapp-permissions. `sysmount-add` restituisce `{ok,package,location,live,reboot_needed,install_source,install_source_opid,privapp_perms,hide_hint}` e cancella anche l'origine di installazione registrata dell'app. Restituisce `ERR_SYSMOUNT_BUSY` mentre è in corso un'altra modifica dei mount, e `ERR_ALREADY_MOUNTED` (con `by` e `sub`) quando il pacchetto è già montato nel contenitore condiviso, passa `force:true` per sostituirlo. `sysmount-del` rimuove un mount e, quando era l'ultimo, autodistrugge il contenitore di mount vuoto (`container_removed:true`) (`sysmount-list`: `{ok,mounts:[{package,sub}]}`) |
| `sysmount-verify` | `{package?}` | `{ok,verifies:[{package,sub,ctx_ok,mounted_system,reboot_pending,healthy}]}` salute di ogni mount (tutti, o uno): `ctx_ok` è l'etichetta SELinux `system_file` di cui PMS ha bisogno, `mounted_system` indica se PMS lo serve già da `/system`, `reboot_pending` è in attesa di un riavvio. L'origine di installazione (indizio) viene controllata da `install-source-status` |
| `sysmount-gc` | `{}` | `{ok,container_removed}` auto-riparazione: rimuove il container dei mount se non resta alcun mount (es. l'utente ha eliminato a mano le app montate). Viene eseguito al boot ed è richiamabile dalla UI |
| `hma-status` | `{packages:[...]}` | `{ok,hma_installed,config,results:[{package,hidden}]}` sola lettura: i pacchetti indicati sono configurati per essere nascosti in HMA-OSS? Un pacchetto è `hidden` se è nell'`appList` di un template blacklist o in un qualsiasi `extraAppList` per-target della configurazione live. Non modifica mai HMA-OSS (nascondere resta compito dell'utente), serve a verificare e sollecitare, non ad agire |
| `sysmount-migrate` | `{}` | `{ok,migrated}` una tantum, idempotente: sposta i mount dal vecchio modulo per-strumento al modulo di flotta condiviso `vdsysmount` (entrambi i moduli VD montano qui). Le transizioni NoMount avvengono live, un metamodulo overlay subentra al prossimo riavvio (il vecchio modulo viene contrassegnato per la rimozione). Viene eseguito al boot |
| `sysmount-apk` | `{apk,splits?,priv?,package?,force?}` | monta un file APK sideloaded direttamente come app di sistema senza installarlo prima (`splits` è un array di percorsi di split-APK montati accanto al base, `force:true` sostituisce un mount esistente, altrimenti restituisce `ERR_ALREADY_MOUNTED` con `by` e `sub`) (niente pm-install, nessuna voce in /data), un mount nuovo non registra alcuna origine di installazione, quindi sembra preinstallato, `priv:true` lo serve da `/system/priv-app` ma NON genera automaticamente una allowlist privapp-permissions (il pacchetto non viene installato prima), la cartella del mount prende il nome da `package` se fornito, altrimenti dal basename dell'APK. Restituisce `{ok,folder,location,live,reboot_needed,privapp_autogen,hide_hint}`, `hide_hint` chiede alla UI di suggerire di nascondere la nuova app di sistema con HMA-OSS e il suo percorso di mount con SUSFS |
| `install-source-status` | `{package}` | `{ok,installer,initiating,originating,package_source,system,system_mounted,is_tell}` l'origine di installazione live di un'app e se è un indizio rivelatore (un'app di sistema che porta ancora un installer dello store), sola lettura, uguale per ogni utente |
| `install-source` | `{package,mode:"clear"\|"store",installer?}` | `{ok,opid}` imposta o cancella l'origine di installazione registrata di un'app installata (staccato). `clear` la fa sembrare un'app di sistema, `store` imposta l'installer e il pacchetto iniziatore sul Play Store. Prima viene eseguito il backup del database dei pacchetti, si applica dopo un riavvio |
| `verifier-health` | `{}` | `{ok,package_verifier_enable,user_consent,adb_installs,is_tell}` report in sola lettura delle impostazioni del verifier al momento dell'installazione, `is_tell` è vero quando la vecchia manopola `package_verifier_enable` è presente e diversa da `1` (un indizio di fedeltà che una build più vecchia poteva lasciare), ripulibile fino allo stato assente-di-fabbrica |
| `verifier-clean` | `{}` | `{ok,cleaned}` solo su azione dell'utente (mai automatico): elimina l'impostazione residua e obsoleta `package_verifier_enable` così che torni ad assente-di-fabbrica, le manopole moderne restano intatte |
| `companion-status` / `companion-install` | `{}` | stato del companion di Google Drive `{ok,installed,bundled,versionCode}` / installazione su richiesta `{ok,installed,hma}` |
| `telegram-check` | `{}` | `{ok,is_auth}` stato della sessione Telegram, più l'account e il canale una volta effettuato l'accesso. `is_auth:true` significa accesso effettuato, `ok:true` da solo no |
| `telegram-send-code` / `telegram-sign-in` | `{phone}` / `{phone,code,password?}` | accesso a Telegram, `sign-in` restituisce `2FA_REQUIRED` se l'account ha la 2FA e manca `password` |
| `telegram-logout` | `{}` | `{ok,loggedout}`, chiude la sessione Telegram |
| `telegram-list` | `{}` | `{ok,backups:[{message_id,name,size,date}]}`, backup archiviati nel canale Telegram (i nomi sono `<pkg>__<ts>_<vc>.vdb.tar`) |
| `telegram-pull` | `{message_id,name,user?}` | `{ok,opid}` scarica un backup Telegram nell'archiviazione locale (staccato), poi si ripristina con il normale flusso `restore` |
| `telegram-delete` | `{message_id}` | `{ok,deleted:[...]}` elimina un backup dal canale Telegram tramite `message_id` (batch: separati da virgola) |
| `rclone-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,rref,package,tsvc,kind?,name?}]}`, backup Full archiviati solo in remoto su una destinazione rclone (`dest` è l'id della destinazione, `rref` è `<pkg>/<ts_vc>`). Un Mirror lì compare con `mode:"mirror"`, il suo `user` e il pacchetto come `rref`. Una destinazione ancora senza backup restituisce un elenco vuoto, una che fallisce restituisce `ERR_DEST_UNREACH`, `ERR_DEST_TIMEOUT`, `ERR_DEST_AUTH` (accesso rifiutato), `ERR_DEST_DENIED` o `ERR_DEST_PATH`. `timeout` è in secondi (predefinito 30) |
| `rclone-pull` | `{dest,rref,user?}` | `{ok,opid}` scarica un backup rclone archiviato solo in remoto nell'archiviazione locale (staccato), poi si ripristina con il normale flusso `restore` |
| `rclone-delete` | `{dest,rref}` | `{ok,deleted}` elimina un backup da un remote rclone, `rref` deve essere esattamente `<pkg>/<ts_vc>`. Per eliminare un Mirror, invia `{dest,rref:"<pkg>",mode:"mirror",user?}` |
| `snapshot-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,snapshot,sid,package,tsvc,host,user,size}]}` snapshot restic che questo strumento ha creato su una destinazione restic (`dest` è l'id della destinazione, `snapshot` è lo short id di restic, `package` proviene dal tag per-package dello snapshot). La WebUI li unisce con gli elenchi rclone e Drive |
| `gdrive-list` | `{dest}` | `{ok,dest,backups:[{dest,rref,package,tsvc,folder}]}` backup Full archiviati su una destinazione Google Drive (tramite l'app companion), `rref` è `<pkg>/<ts_vc>` e `folder` è l'id della cartella Drive che `gdrive-pull`/`gdrive-delete` accettano, oppure `{ok:false,code:"ERR_DRIVE"}` |
| `gdrive-pull` | `{dest,rref,folder,user?}` | `{ok,opid}` (staccato) scarica un backup solo-remoto da Drive nell'archiviazione locale (`rref` è `<pkg>/<ts_vc>`, `folder` è l'id della cartella Drive da `gdrive-list`), poi si ripristina col flusso `restore` normale |
| `gdrive-delete` | `{dest,folder}` | `{ok,deleted}` elimina un backup da una destinazione Google Drive tramite il suo id di `folder` Drive |
| `dests-list` / `dest-add` / `dest-test` / `dest-del` | `{}` / `{id,type,...}` / `{id,timeout?}` / `{id,force?}` | gestione delle destinazioni. `type` è `local` (`path`), `rclone` (`remote`, `path?`), `restic` (`repo`, `password`), `gdrive` (`path?`) o `telegram` (`path?` = nome o id del canale). `dests-list` restituisce `{ok,dests:[...]}`, `dest-add` restituisce `{ok,saved,removable}` (`removable:true` = una scheda SD o unità USB non cifrata), `dest-test` restituisce `{ok,reachable}`, e `dest-del` rifiuta una destinazione locale che contiene ancora backup di app con `ERR_DEST_HAS_BACKUPS`, a meno di `force:true` |
| `remote-add` / `remote-list` / `remote-del` | `{name,backend,params:{...}}` | gestione dei remote rclone (crea la voce `rclone.conf` a cui punta una destinazione `type:"rclone"`), il `backend` può essere qualsiasi backend rclone, nessuna whitelist (`{ok,name,backend}` / `{ok,remotes:[{name,type}]}` / `{ok,deleted}`) |
| `remote-authorize` | `{backend,client_id?,client_secret?}` | `{ok:true,url}` (il motore ha già aperto il browser del telefono su quella URL di consenso tramite un intent VIEW di Android) oppure `{ok:false,code:"ERR_AUTHORIZE"}`. Esegue `rclone authorize <backend>` su un server di callback locale (`127.0.0.1:53682`) per l'OAuth sul dispositivo. |
| `remote-authorize-poll` | `{}` | `{ok:true,done:false,url}` durante l'attesa, `{ok:true,done:true,token}` una volta che l'utente ha dato il consenso (il `token` da passare a `remote-add`), oppure `{ok:false,code:"ERR_AUTHORIZE"}`. |
| `remote-authorize-cancel` | `{}` | `{ok:true,cancelled:true}`, interrompe un'autorizzazione in sospeso. |
| `cloud-status` | `{}` | `{ok,rclone,restic,fetchable,size}` (se i binari `rclone`/`restic` sono presenti, se questa edizione `lite` può scaricarli, dimensione del download in byte) |
| `cloud-fetch` | `{}` | `{ok,opid}` (staccato) scarica+verifica+installa l'addon `rclone`/`restic` su un'edizione `lite` |
| `schedule-set` / `schedule-list` / `schedule-delete` | vedi sotto | lavori pianificati (un backup o un ripristino, con bersaglio una singola app, un insieme, o tutte le app) (`{ok,job}` / `{ok,jobs:[...]}` / `{ok,deleted}`) |
| `scheduler-tick` | `{}` | `{ok,now,checked,ran,auto}` esegue i lavori dovuti + applica la ritenzione + l'osservatore di backup automatico (lo chiama il battito all'avvio). Restituisce `{ok,skipped:"ce_locked"}` prima del primo sblocco |
| `update-check` | `{timeout?}` | `{ok,current_version,current_code,latest_version,latest_code,update_available,zipUrl,changelog,notes}` (non distaccato, ritorna subito, `ERR_UPDATE_CHECK` in caso di errore, vedi sotto) |
| `backup-batch` | `{packages:[...], ...backup args}` | `{ok,opid}` (detached) esegue il backup di molte app in un'op distaccata, il progresso porta `n`/`of`. Un errore per app non ferma il lotto. |
| `restore-batch` | `{refs:[...],batch_password?,ssaid_pkgs?, ...restore args}` | `{ok,opid}` (staccato) ripristina molti backup in un'unica op staccata, l'avanzamento riporta `n`/`of`. Il fallimento di una app non ferma il lotto. `batch_password` viene provata sulle app la cui passphrase memorizzata non funziona, `ssaid_pkgs` elenca le sole app di cui viene ripristinato il SSAID. |
| `list-volumes` | `{}` | `{ok,volumes:[{path,removable,id?}]}` volumi di archiviazione per il selettore di cartelle: interno più SD/USB rimovibile. |
| `config-export` | `{password,dest?}` | `{ok,opid}` (staccato) esporta config, job, destinazioni, credenziali e chiavi in un unico file cifrato con passphrase, sotto `.export/` nella directory dei backup, o nella destinazione locale indicata in `dest` (una cloud viene rifiutata). L'accesso a Telegram non è incluso. |
| `config-import` | `{ref,password}` | `{ok,opid}` (staccato) unisce un file di config esportato in questo dispositivo. Le voci con lo stesso nome vengono sostituite da quelle importate, tutto il resto viene mantenuto. La chiave di cifratura di questo dispositivo resta, e quella importata le si aggiunge. |
| `config-exports` | `{dest?}` | `{ok,exports:[{ref,name,size}]}` elenca i file di config cifrati disponibili per l'importazione. |
| `wipe-credentials` | `{}` | `{ok,wiped}` rimuove ogni accesso memorizzato: password delle destinazioni, passphrase predefinite, i remote rclone, la sessione Telegram e la chiave di cifratura del dispositivo. Destinazioni, job e backup restano. |
| `reset-data` | `{config?,backups?}` | `{ok,reset}` ricomincia da zero, e non può essere annullato (la WebUI chiede una conferma esplicita). Elimina solo lo stato, le credenziali e le cartelle di backup locali del modulo stesso. Non tocca mai ciò che è archiviato in un remote cloud. `backups:true` elimina le cartelle di backup locali. `config:true` elimina config, destinazioni, job, chiavi e credenziali di questo modulo, inclusi gli accessi rclone e la sessione Telegram salvati su questo dispositivo. `reset` indica che cosa è stato cancellato |
| `pass-set-global` | `{password}` | `{ok,set}` memorizza (o, con un `password` vuoto, cancella) la passphrase di backup predefinita globale, solo-root e solo-scrittura, il valore non viene mai restituito, `set` indica se ora ne è memorizzata una |
| `pass-set-app` | `{package,password}` | `{ok,set}` memorizza o cancella una passphrase predefinita per-app (un `password` vuoto la cancella), usata per quel package quando non viene fornita una passphrase esplicita |
| `pass-status` | `{package?}` | `{ok,global,app}` se è memorizzata una passphrase predefinita globale e, quando viene fornito `package`, se quell'app ne ha una propria, solo booleani, mai la passphrase stessa |
| `log-prune` | `{}` | `{ok,pruned}` pota i log di op concluse da tempo, limita la traccia di audit e rimuove le icone obsolete (lo chiama il servizio di avvio). |
| `sanitize` | `{}` | `{ok,sanitized}` riafferma la visibilità (0755) delle cartelle di backup per ogni utente Android, così che un gestore di file possa aprire cartelle che una copia root grezza o un backup precedente a v1.03.2 hanno lasciato accessibili solo al proprietario, e tiene le cartelle fuori dalle gallerie. |
| `boot-sweep` | `{}` | `{ok,reaped}` ripulisce i resti di un backup interrotto o terminato forzatamente (lo chiama il servizio di avvio), un backup che fallisce o viene annullato è già ripulito dal proprio worker. |
| `sysrestore-sweep` / `keystore-vault-apply` | nessuno | hook di boot, non pensati per essere chiamati da un agente: il primo applica i dati di un ripristino-come-sistema in sospeso, il secondo mette in posizione un vault KeyStore armato da `keystore-restore` |

> I mount delle app di sistema risiedono nel modulo di flotta condiviso `/data/adb/modules/vdsysmount` (un modulo payload neutro, inizializzato in modo byte-identico dal primo modulo VD che monta). La provenienza di ogni mount è conservata sotto `vdsysmount/.vdmeta/<sub>/<pkg>` (fuori dall'albero `system/` sovrapposto), e il modulo si autodistrugge non appena non resta alcun mount, da uno qualsiasi degli strumenti.

### Campi di `progress`

Interrogare `progress` restituisce il `progress-<opid>.json` in tempo reale dell'operazione. Questi sono i
**campi di base** (`item` viene rimosso quando l'operazione è conclusa):

| Campo | Tipo | Significato |
|-------|------|-------------|
| `opid` | string | l'id dell'operazione |
| `percent` | int | avanzamento da 0 a 100 |
| `phase` | string | l'etichetta della fase corrente |
| `item` | string | il tipo di item attualmente in elaborazione |
| `done` | bool | true in una scrittura terminale (finish / dry-run / restore-test) |

Una scrittura terminale aggiunge `ok` (bool), `code` (`ERR_NONE` in caso di successo) e talvolta `warn`.

Un'operazione in corso può anche portare questi campi in tempo reale **opzionali**. Sono assenti o
vuoti quando sconosciuti, e vengono **omessi nelle scritture terminali** (un lotto concluso mantiene
`n` e `of`):

| Campo | Tipo | Significato |
|-------|------|-------------|
| `rate` | string | velocità di trasferimento, es. `"4.2 MiB/s"` (vuoto = sconosciuto) |
| `eta` | string | tempo rimanente stimato, es. `"1m12s"` (vuoto = sconosciuto) |
| `n` | int | indice dell'item corrente (0 = sconosciuto) |
| `of` | int | numero totale di item (0 = sconosciuto) |
| `cur` | string | nome dell'item corrente (vuoto = nessuno) |

I trasferimenti rclone riempiono `rate`/`eta` (il percent viene da rclone), i backup Full locali
riempiono `n`/`of`/`cur`, e un lotto riempie `eta` con la propria stima. Le etichette di fase includono la fase di sigillo checksum **`verified`**
e, per i trasferimenti cloud, **`transfer`** e **`mirror <item>`**.

### Args di `backup`

```json
{
  "package": "com.example.app",
  "user": 0,
  "mode": "full",                 // full | snapshot | mirror | differential
  "compression": "zstd:10",       // none | lz4 | zstd[:N] | gzip
  "items": ["apk","data","data_de","obb","external","media"],
  "encrypt_data": false,
  "encrypt_apk": false,
  "password": "...",              // necessaria quando encrypt_data o encrypt_apk è true,
                                  // a meno che non sia memorizzata una passphrase predefinita
  "dest": "local",                // local | <destination id>
  "verify": true,                 // ri-calcola l'hash di ogni archivio vs il manifesto (attivo per default per Full)
  "dry_run": false,               // true = riporta un piano di dimensioni, non scrive nulla
  "ssaid": false,                 // OPT-IN, vedi sotto
  "netpolicy": false,             // OPT-IN, la politica di rete per app
  "manual": false                 // true = singolo backup interattivo, mantiene esattamente questi elementi,
                                  // omesso/false lascia che config.app_items (una mappa di elementi per app)
                                  // sostituisca l'insieme nelle esecuzioni in blocco, automatiche e pianificate
}
```

Chiedere la cifratura senza una passphrase, e senza una predefinita memorizzata, fallisce con
`ERR_CRYPTO_PASS`. Nulla viene scritto in chiaro: una modalità che non può essere cifrata
rifiuta l'operazione, con `ERR_MIRROR_ENC` o `ERR_DIFF_ENC`.

`restore`/`import` prendono `{ref}` (una directory di backup / ref di scansione). `restore` accetta anche:
`"items"` (un sottoinsieme dei tipi di item del backup da ripristinare, omettilo per tutti, un
elenco vuoto viene rifiutato con `ERR_RESTORE`), `"test": true` (estrarre in una directory temporanea e
verificare, senza toccare l'app in uso), `"password"` per un backup cifrato, `"ssaid"` e `"netpolicy"` (entrambi
opt-in), e le opzioni di
origine di installazione `"spoof_installer"` (predefinito dalla config, imposta l'installer sul
Play Store al momento dell'installazione) e `"deep_spoof": true` (opt-in avanzato, forgia anche il
pacchetto e l'origine iniziatori modificando il database dei pacchetti, si applica dopo un riavvio), `"as_system": true` (monta l'APK (o gli APK) di cui si è fatto il backup come app di sistema invece di installarli, quindi l'app diventa un'app di sistema al riavvio successivo, quando un hook di boot applica i dati salvati come un ripristino solo-dati, con i dati cifrati non rimandati ma ripristinati a mano dopo il riavvio) e `"data_only": true` (ripristina solo i dati su un'app già presente, usato da quell'hook di boot). `sysrestore-sweep` è quell'hook di boot stesso (eseguito da service.sh al boot, applicando ogni ripristino-come-sistema in sospeso una volta che l'app ha un uid).
`import` prende `"from": "neo" | "databackup"` e, per un backup Neo cifrato, `"password"`.

Uno snapshot o un mirror si ripristina per destinazione e pacchetto, senza `ref`: invia
`{"mode":"snapshot","dest":"<id>","package":"com.example.app","snapshot":"<id>"}` (ometti
`snapshot` per il più recente di quel pacchetto) o
`{"mode":"mirror","dest":"<id>","package":"com.example.app"}`, più `"user"` quando non è il
proprietario. Un mirror rispetta anche `"items"`.
Su una destinazione condivisa ogni utente Android ha un proprio Mirror dell'app.
`"test": true` è per un backup con un `ref`, uno snapshot o un mirror lo rifiuta con `ERR_INVALID_ARGS`.
Un ripristino controlla tutto prima della sua prima modifica: se manca lo spazio fallisce con `ERR_RESTORE_SPACE`,
se il backup non contiene nessuno degli `items` richiesti fallisce con `ERR_NO_ITEMS`, e in entrambi i casi l'app
resta intatta.

### Args di `schedule-set`

Un lavoro pianificato sceglie **un** bersaglio e un'**action**:

```json
{
  "id": "nightly-games",
  "action": "backup",             // "backup" (predefinita) | "restore"
  "package": "com.example.app",   // una app   (OPPURE)
  "packages": ["com.a","com.b"],  // un insieme di app   (OPPURE)
  "all": true,                    // tutte le app installate dall'utente, meno la lista delle app escluse
  "user": 0,                      // un utente Android di cui fare backup (default 0, il proprietario)
  "users": "all",                 // OPPURE piu utenti: "all" (ogni utente al momento dell'esecuzione) | [0, 10]
  "cron": "daily",                // hourly | daily | weekly
  "at": "02:30",                  // HH:MM
  "mode": "full",
  "dest": "local",
  "keep": 5,
  "items": ["apk","data"],
  "require_wifi": false,          // gate: esegue solo in Wi-Fi
  "require_charging": false,      // gate: esegue solo mentre è in carica
  "min_battery": 0,               // gate: esegue solo con batteria >= questo % (0-100)
  "days": [1,2,3,4,5]             // gate: esegue solo in questi giorni (0=domenica)
}
```

Fornisci esattamente **uno** tra `package`, `packages` o `all` per il bersaglio. Un lavoro `backup` mantiene i
soliti `mode`/`dest`/`keep`/`items` (ometti `items` per tutto). Un'app con un proprio insieme nella mappa di
config `app_items` usa quello. `keep` pota solo l'archivio interno, quindi le copie che risiedono soltanto su
un'altra destinazione locale o su un remote non vengono potate. Un lavoro `restore` (`action: "restore"`)
ripristina il backup **più recente** di ogni app bersaglio (o una `ref` esplicita) e
**sovrascrive i dati attuali dell'app a ogni esecuzione**: è deliberato e opt-in, quindi impostalo solo su
richiesta diretta dell'utente.

"Più recente" viene cercato nell'archivio interno e nelle destinazioni locali configurate, e solo tra i backup
fatti dall'utente a cui è rivolto il lavoro. Con la cifratura attiva, un lavoro `mirror` viene rifiutato con
`ERR_MIRROR_ENC` a meno che contenga `encrypt_data: false` ed `encrypt_apk: false`, perché un Mirror è fatto di
file in chiaro. `schedule-list` segnala con `blocked` un lavoro salvato che verrebbe rifiutato.

Indirizza gli utenti con `user` (un singolo id utente Android, default 0, il proprietario) o `users`:
un array di id, oppure la stringa `"all"` per coprire ogni utente presente al momento dell'esecuzione,
così che un profilo di lavoro aggiunto in seguito venga comunque sottoposto a backup. Il lavoro esegue
un backup per utente. Non fornire nessuno dei due campi e userà il proprietario (utente 0).

### Gating dello scheduler

Un lavoro pianificato può portare **condizioni di gate opzionali**. Quando il gate di un lavoro
dovuto non è soddisfatto, viene **saltato e riprovato al tick successivo, senza far avanzare la sua
pianificazione** (il suo `last_run` non viene marcato, quindi scatta non appena la condizione è
soddisfatta):

| Campo | Tipo | Gate |
|-------|------|------|
| `require_wifi` | bool | esegue solo mentre è in Wi-Fi |
| `require_charging` | bool | esegue solo mentre è in carica |
| `min_battery` | int (0-100) | esegue solo con la batteria a questo livello o superiore |
| `days` | array di int (0-6, 0=domenica) | esegue solo in questi giorni della settimana |

Un controllo minimo di **sicurezza termica** è sempre applicato oltre a questi: una op pianificata
viene saltata mentre il dispositivo è criticamente caldo. Ogni salto di gate viene scritto nella
traccia di audit come `op:"scheduler-gated"` con un `reason` tra `wifi` / `charging` / `battery` /
`days` / `thermal`.

### Affidabilità del lotto

Un lotto (`backup-batch` con `packages`, `restore-batch` con `refs`) esegue ogni app nella propria subshell, così un'app non può compromettere le altre:

- **`batch_app_timeout`** (config, secondi, predefinito `1800`, `0` disattiva): se un'app impiega più tempo, il suo albero di processi viene terminato, viene registrata come `ERR_TIMEOUT` e il lotto continua, così un'app bloccata non congela mai l'intera esecuzione.
- **Risultato parziale**: la scrittura finale riporta `ok`, `n` di `of`, un conteggio `fails` `{code:count}` (es. `{"ERR_NO_SPACE":24}`), `failed` (`[{pkg,code}]`, quali app sono fallite e perché), `skipped` (quante sono state escluse di proposito, come il gestore root) e `free` (byte liberi nel filesystem dei backup). Un lotto parziale è `ERR_BATCH_PARTIAL`, mai un errore cieco.
- **Un nuovo tentativo**: un'app che fallisce per un motivo passeggero (una scrittura incompleta, un trasferimento interrotto) viene tentata ancora una volta prima di contare come fallita.
- **Ritmo termico** (config `thermal_throttle`, attivo per impostazione predefinita): tra le app il worker si mette in pausa per raffreddarsi quando il dispositivo è caldo, emettendo una fase di avanzamento `cooling`, così un'esecuzione lunga non surriscalda il dispositivo.
- **Stima dello spazio prima dell'esecuzione** (config `space_preflight`, attivo per impostazione predefinita): prima di un lotto verso una destinazione locale, vengono sommati i dati non compressi delle app selezionate, se superano già lo spazio libero della destinazione, il lotto si ferma subito con `ERR_NO_SPACE` (più un campo `need`) invece di riempire il disco a metà. Saltato per le destinazioni remote in streaming.

### Cartelle, cloud e modifica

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

`path-backup` con `paths` fa un backup per cartella, e `keep` elimina i più vecchi di ciascuna.
Una pianificazione con `kind` `files` o `adb` non prende app, e `files` rifiuta `/data/adb` con
`ERR_JOB_PATH`. `restore-batch` con `cloud` scarica ogni elemento, lo ripristina e rimuove la
copia scaricata. Gli elenchi del cloud mostrano i backup di cartelle e di `/data/adb` con
`kind` `path` o `adb` e `package` vuoto. `snapshot-delete` prende il `sid` completo da
`snapshot-list`, e avvisa con `WARN_SNAPSHOT_SPACE` quando lo spazio non è stato liberato.
`remote-info` non restituisce mai password, e `edit` cambia solo i parametri inviati.

Con la chiave di config `cloud_keep=true`, `keep` elimina anche le copie più vecchie nel cloud o nel
repository degli Snapshot. Conta solo ciò che questo dispositivo ha inviato, e termina con
`WARN_CLOUD_KEEP` quando qualcosa non è stato eliminato.

### Args di `remote-add`

Una destinazione cloud è una destinazione `type:"rclone"` che nomina un remote `rclone`, crea
prima quel remote con `remote-add`. Il `backend` può essere **qualsiasi backend rclone**: non
c'è nessuna whitelist. `remote-add` accetta qualsiasi nome di backend (`dropbox`, `onedrive`,
`box`, `pcloud`, `mega`, `b2`, `s3`, `sftp`, `smb`, `webdav`, `ftp`, `drive` e gli altri ~70
supportati da rclone), e i `params` vengono passati direttamente alla configurazione di `rclone`
come coppie `key=value`. I campi di password sono memorizzati offuscati, mai in chiaro. Backend
comuni e i loro `params`:

```
sftp   : host, port, user, pass           smb  : host, port, user, pass
ftp    : host, port, user, pass           webdav: url, vendor, user, pass
s3     : provider, access_key_id, secret_access_key, endpoint, region
drive  : token, scope                     (token = output di `rclone authorize "drive"`)
```

**OAuth sul dispositivo (nessun PC).** I backend che richiedono un accesso dal browser (Google
Drive, Dropbox, OneDrive, Box, pCloud) non richiedono un desktop né un token incollato a mano.
Chiama `remote-authorize` con `{backend}`: il motore esegue `rclone authorize <backend>` su un
server di callback locale (`127.0.0.1:53682`) e apre il browser del telefono sulla pagina di
consenso del provider tramite un intent VIEW di Android, restituendo `{ok:true,url}` (oppure
`{ok:false,code:"ERR_AUTHORIZE"}`). Interroga `remote-authorize-poll` (`{}`): restituisce
`{ok:true,done:false,url}` durante l'attesa e `{ok:true,done:true,token}` una volta che l'utente
approva, passa quel `token` a `remote-add`. `remote-authorize-cancel` (`{}`) interrompe
un'autorizzazione in sospeso (`{ok:true,cancelled:true}`). Incollare a mano l'output di
`rclone authorize "<backend>"` da qualsiasi computer è ancora supportato come fallback.

Google Drive ha due vie: questo remote `drive` o l'app companion facoltativa. rclone sta ritirando il suo client
OAuth condiviso, quindi usa quello dell'utente: passa `client_id` e `client_secret` a `remote-authorize`, e gli
stessi due nei `params` di `remote-add` insieme al token. Un token funziona solo con il client che lo ha
richiesto. Entrambe finiscono come destinazioni ordinarie.

### Politica di rete

Il campo di configurazione `network_policy` controlla quale connessione i trasferimenti cloud possono usare:
`any` (predefinito), `wifi`, `mobile`, o `off` (nessun trasferimento cloud). Impostalo con `config-set`. Quando è `wifi` o
`mobile`, ogni trasferimento cloud (caricamento Full `rclone`/Drive, sincronizzazione Mirror, backup/ripristino di
snapshot `restic` remoto, ripristino Mirror) verifica prima il trasporto attivo e
si interrompe con `ERR_NET_POLICY` se non corrisponde, sia per i lavori manuali che pianificati. Con
`off` si interrompono tutti con quel codice.
Le destinazioni locali non sono mai soggette a questo controllo.

### Integrità e quota cloud

- **Sigillo checksum (rclone, modalità Full).** Dopo una copia riuscita verso un remote `rclone`, con
  `verify` attivo, l'engine esegue un controllo di
  checksum remoto (`rclone check`), una discordanza fa fallire la op con `ERR_VERIFY`. I backend
  che non condividono alcun hash in comune con il lato locale vengono saltati (non è un errore).
- **Controllo di quota (cloud, modalità Full).** Prima di un caricamento in modalità Full verso un
  remote `rclone`, l'engine interroga lo spazio libero del remote (`rclone about --json`) e rifiuta
  con `ERR_QUOTA` se il backup non ci sta. I remote che non riportano informazioni di quota vengono
  saltati. La modalità Mirror è un delta sync ed è esente.

### Binari cloud (edizione `lite`)

Un'edizione `full` include tutti i binari e non ha mai bisogno della rete. L'edizione `lite`
omette i due più grandi, `rclone` e `restic`, e li scarica su richiesta la prima volta che esegui
un'azione cloud o snapshot. `cloud-status` riporta se sono già presenti, se questa edizione può
scaricarli, e la dimensione del download in byte. `cloud-fetch` gira **staccato** (interroga
`progress` con il suo `opid`): scarica l'addon `rclone`+`restic` specifico per architettura, lo
verifica rispetto allo SHA-256 impresso nel modulo, e lo installa nella cache di runtime. Le sue
fasi di progresso sono `downloading`, `verifying` e `installing`, il codice finale è `ERR_NONE` in
caso di successo, oppure `ERR_FETCH` (download fallito) / `ERR_FETCH_VERIFY` (checksum non
corrispondente, scartato) in caso di errore. Su un'edizione `full` è superfluo. Un
`backup`/`restore` verso una destinazione cloud o snapshot sull'edizione `lite`, prima che i
binari siano presenti, fallisce con `ERR_CLOUD_FETCHABLE`, il client dovrebbe proporre di eseguire
`cloud-fetch`, poi riprovare.

### Categorie di backup speciale

`special-categories` riporta quali categorie a livello di sistema un dispositivo possiede,
`special-backup` cattura quelle che passi in `categories` e `special-restore` le riapplica. Le
categorie sono:

| Categoria | Cos'è | Semantica di ripristino |
|----------|-----------|-------------------|
| `messages` | SMS/MMS | sostituzione del provider (cancella + estrai) |
| `rcs` | chat RCS (Google Messages, `bugle_db`), anche esportato in modo portabile su `rcs.json` | sostituzione dei dati dell'app (cancella + estrae), stesso dispositivo |
| `contacts` | contatti e registro chiamate | sostituzione del provider (cancella + estrai) |
| `wifi` | reti Wi-Fi salvate | sostituzione del provider (cancella + estrai) |
| `bluetooth` | abbinamenti Bluetooth | sostituzione del provider (cancella + estrai) |
| `calendar` | il provider del calendario (`com.android.providers.calendar`, app + dati), esportato anche in modo portabile in `calendar.json` | sostituzione del provider (cancella + estrai) |
| `wallpaper` | sfondo della home e di blocco più `wallpaper_info.xml`, memorizzati grezzi (binario) | file sostituiti |
| `dns` | la modalità DNS privata e il suo specificatore, letti dalle impostazioni | `settings put` idempotente |
| `system_settings` | il dump completo delle impostazioni system/global/secure | **opt-in**, `settings put` idempotente, sovrascrive le impostazioni del dispositivo |

**`system_settings` è rigorosamente opt-in e distruttivo al ripristino.** Come `ssaid`, esso
sovrascrive le impostazioni a livello di dispositivo quando viene ripristinato, quindi è protetto dal
consenso esplicito dell'utente e scritto nella traccia di audit. Elencare la categoria non
basta: la chiamata deve portare anche `"system_settings": true`, nel backup e nel ripristino, altrimenti viene
saltata. Non selezionarla mai per default, solo su una richiesta diretta e deliberata dell'utente.
Ciò che appartiene al dispositivo stesso non viene mai scritto: i suoi ID, il debug USB, la verifica delle app e lo stato della configurazione iniziale.

### Backup di percorso autonomo

`path-backup` / `path-restore` eseguono il backup e il ripristino di **qualsiasi percorso assoluto**:
una cartella o un singolo file, sull'archiviazione condivisa o sotto `/data`, al di fuori del modello
per-app. L'archivio è scritto come `tar.zst` più un `manifest.json` nel formato proprio di VDBackup
(sigillato in SHA-256, con un kit RECOVERY quando cifrato) sotto `.paths/` nella directory dei backup.

```json
// path-backup
{ "path": "/sdcard/DCIM/Camera", "compression": "zstd:10",
  "encrypt_data": true, "password": "..." }
// path-restore
{ "ref": "<.paths ref>", "confirm": true, "password": "..." }
```

- Il percorso sorgente deve essere **assoluto** e sotto una delle radici consentite:
  `/storage/emulated`, `/data/media`, `/sdcard`, `/data`, o una scheda SD o unità USB montata
  (`/storage/<id>`, `/mnt/media_rw/<id>`). Un percorso che non esiste fallisce con
  `ERR_NO_PATH`, un percorso al di fuori delle radici consentite, o che contiene `..`, fallisce con
  `ERR_BAD_PATH`.
- `path-restore` riscrive nella posizione originale, quindi è distruttivo e richiede
  `"confirm": true`, un gate ad alto attrito, come `special-restore`. Una `ref` che non è un backup
  di percorso valido fallisce con `ERR_BAD_REF`.
- La **cifratura** è attiva quando `encrypt_data` è true, nella chiamata o nella config, o quando la chiamata invia
  solo una `password`. La passphrase è `password`, o quella predefinita memorizzata. Se nessuna delle due è
  disponibile il backup fallisce con `ERR_CRYPTO_PASS`, non viene mai scritto in chiaro.
- Entrambi vengono eseguiti **staccati**, interroga `progress` con l'`opid` restituito.

### Backup del filesystem /data/adb

`adb-backup` / `adb-restore` eseguono il backup e il ripristino dell'ambiente root sotto /data/adb
(moduli, i loro dati e configurazioni), guidati da un selettore ad albero lazy (`adb-list` un livello
alla volta, `adb-du` per la dimensione di una cartella su richiesta).

- Totale o selettivo a entrambi gli estremi: ometti `paths` per tutto, oppure passa le sotto-path
  scelte (relative a /data/adb), il ripristino prende le stesse `paths`.
- **Fedeltà per file:** l'archivio conserva il contesto SELinux, il proprietario e gli xattrs di ogni
  file, e il ripristino ci si affida, non applica MAI un `chcon` generale, che appiattirebbe i
  contesti eterogenei di /data/adb e romperebbe root. `adb-restore` estrae SOPRA l'albero vivo, non lo
  cancella mai.
- **Reversibile:** prima di sovrascrivere qualcosa, `adb-restore` scatta uno snapshot di rollback
  esattamente delle path che sovrascriverà (con la stessa fedeltà per file) in `.adb_rollback/` fuori
  da /data/adb, mai rimosso automaticamente, così il ripristino può essere annullato, e se quello
  snapshot non può essere scattato si interrompe invece di sovrascrivere in modo irrecuperabile.
  Se il backup è cifrato, lo snapshot di ripristino è cifrato con la stessa passphrase.
- Auto-riferimento: l'output stesso del backup e lo staging del modulo sono esclusi, quindi un backup
  non contiene mai sé stesso.
- `adb-index` restituisce l'elenco file memorizzato di un backup affinché un ripristino possa mostrarne
  l'albero, la selezione della UI è espressa interamente tramite `paths` (una cartella interamente
  spuntata è una path, una spuntata parzialmente scende ai suoi figli spuntati, quindi non serve alcuna
  lista di esclusione).
- `adb-restore` richiede `"confirm": true` (gate ad alto attrito), entrambi vengono eseguiti staccati, interroga `progress`.

### `keystore-*` (vault KeyStore)

Le app conservano segreti (login, token) dietro chiavi Android KeyStore che vivono fuori dalla cartella
dati dell'app. Un backup Completo cifrato e uno Snapshot portano con sé le chiavi e gli account dell'app
(tipo di elemento `login`, disattivabile con la chiave di config `app_logins=false`), e un ripristino li
rimette al loro posto e prova ogni chiave. Il vault è per l'intero dispositivo: su un backend software
(TEESimulator, OhMyKeymint, TrickyStore) `keystore-backup` cattura uno snapshot di
`/data/misc/keystore` + la crittografia del backend attivo come un'unità e `keystore-restore` le rimette
sullo STESSO backend.

- **Sempre cifrato:** il vault è materiale di chiave grezzo, quindi `keystore-backup` rifiuta senza
  una passphrase e cifra con age.
- **Gate di backend:** `keystore-restore` rifiuta con `ERR_KS_BACKEND_MISMATCH` quando il backend attuale
  (vedi `keystore-info`) differisce da quello registrato al momento del backup, perché le chiavi non si
  decifrerebbero sotto una radice KeyMint diversa.
- **Blocco schermo:** il keystore contiene anche la chiave dietro il blocco schermo. Lo scambio completo
  avviene solo quando quella chiave è la stessa nel vault e sul dispositivo, cosa controllata alla
  chiamata e di nuovo al boot.
- **Reversibile + applicato al boot:** prima di qualsiasi modifica cattura uno snapshot del keystore attuale
  in `.keystore_rollback/` (mai rimosso automaticamente), verifica che il db preparato si apra
  (`PRAGMA integrity_check`) e arma uno scambio che `post-fs-data.sh` applica al boot successivo PRIMA che
  keystore2 apra il db (sovrascriverlo a caldo lo corromperebbe). L'operazione termina con `WARN_KS_REBOOT`.
  Riavvia per applicare. Se il backup è cifrato, lo snapshot di ripristino è cifrato con la stessa passphrase.
- **Salvaguardie proattive:** `keystore-safeguard` (eseguito al boot da `service.sh`, disattivabile con la
  config `keystore_safeguard=false`) mantiene uno snapshot locale, solo-root, keep-last-N e notoriamente
  valido, deduplicato per sha, così che un errore commesso FUORI da VDBackup (un cambio di backend) sia
  annullabile via `keystore-safeguard-restore` senza aver fatto prima un backup manuale del vault.
  Stessa dottrina delle copie di sicurezza `.bak` di `ssaid`/`packages.xml`, che `xml_edit` scrive già prima
  di ogni modifica di XML di sistema.

### `update-check`

`update-check` segnala se è stata pubblicata una versione più recente del modulo, così che un
agente (o la WebUI) possa mostrarla. È un **verbo di lettura che ritorna subito**: **non** è
distaccato, quindi non c'è alcun `opid` da interrogare. La WebUI lo chiama da **Controlla aggiornamenti** e da sola
quando si apre, al massimo una volta all'ora. Recupera il manifesto di aggiornamento pubblicato del modulo (l'URL
`updateJson` di `module.prop`) con il `curl` impacchettato, o con `rclone` quando quello fallisce, tramite una
richiesta HTTP lato root, questo gira fuori dal WebView, quindi non è soggetto alla CSP della WebUI, e confronta il
`versionCode` pubblicato con quello installato. L'unico argomento è un `timeout` opzionale in secondi (predefinito
20).

In caso di successo ritorna:

| Campo | Tipo | Significato |
|-------|------|-------------|
| `ok` | bool | `true` |
| `current_version` | string | il versionName installato |
| `current_code` | int | il versionCode installato |
| `latest_version` | string | il versionName pubblicato |
| `latest_code` | int | il versionCode pubblicato |
| `update_available` | bool | `true` quando `latest_code` è maggiore di `current_code` |
| `zipUrl` | string | l'URL dello zip pubblicato |
| `changelog` | string | l'URL del changelog pubblicato |
| `notes` | string | le note di rilascio |

Se non c'è una URL `updateJson`, se la richiesta di rete fallisce, o se il manifesto non può
essere analizzato, ritorna `{"ok":false,"code":"ERR_UPDATE_CHECK"}`.

`update-check` si limita a **segnalare** la disponibilità e le note di rilascio. L'aggiornamento vero e
proprio è eseguito dall'updater del modulo stesso (la scheda **Aggiornamenti**) o dal tuo gestore root (KernelSU /
APatch / Magisk) tramite l'`updateJson` del modulo, mai da questo verbo.

## Protezioni che il tuo agente deve rispettare

- **`ssaid` è rigorosamente opt-in (disattivato per default).** Esegue il backup / il ripristino dell'ANDROID_ID
  del dispositivo riscrivendo un file di sistema, un ripristino si applica solo dopo un riavvio, e
  il file precedente viene sempre salvato prima per consentire il rollback. Invia `"ssaid": true`
  solo su una richiesta diretta e deliberata dell'utente, mai per default.
- **Le azioni mutanti (restore, delete, import) sono distruttive** e vengono registrate in una
  traccia di audit locale (`logs/audit.jsonl`). Il ripristino è fedele (cancella-poi-estrai), quindi
  riporta l'app allo stato esatto del backup. Conferma l'intenzione prima di chiamarle.
- **`system_settings` è opt-in e distruttivo, esattamente come `ssaid`.** Il suo ripristino
  sovrascrive le impostazioni a livello di dispositivo, quindi invialo solo su una richiesta diretta
  dell'utente, è protetto dal consenso esplicito e registrato nella traccia di audit.
- **Il ripristino è idempotente.** I ripristini grezzi di provider (messages/contacts/wifi/bluetooth/
  calendar) **sostituiscono** invece di fondere, i dati del provider vengono cancellati e l'archivio
  viene estratto sopra, così ripristinare lo stesso backup non può duplicare le righe. `dns` e
  `system_settings` vengono riapplicati con un `settings put` idempotente.
- **L'estrazione degli archivi è protetta contro il path traversal.** Il ripristino viene eseguito
  come root, quindi ogni archivio (restore, import, special-restore, path-restore) viene controllato
  prima di essere estratto e prima che i dati che sostituisce vengano cancellati: uno i cui membri usano percorsi
  assoluti o contengono `..` viene rifiutato con `ERR_UNSAFE_ARCHIVE`. Un archivio manomesso non può mai sfuggire
  alla sua directory di destinazione.
- **Non indebolire mai** la preservazione (SELinux/uid/gid/modi/xattr) né la regola APK (gli APK
  sono sempre compressi, mai cifrati a meno che `encrypt_apk` non sia impostato).
- Tratta l'output JSON come la fonte di verità, controlla `ok`/`code`, interroga `progress`,
  e fai emergere i codici `ERR_*` invece di tirare a indovinare.

Vedi [ARCHITECTURE.md](ARCHITECTURE.md) e
[FILE-STRUCTURE.md](FILE-STRUCTURE.md) per i dettagli interni.

<!-- doc-footer -->

---

> _Questa documentazione è stata generata con Claude (Anthropic) ed è gestita da VD171. Correzioni e miglioramenti sono benvenuti, vedi [CONTRIBUTING.md](CONTRIBUTING.md)._
