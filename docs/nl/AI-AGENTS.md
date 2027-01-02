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

> **Languages:** [English](../AI-AGENTS.md) · [العربية](../ar/AI-AGENTS.md) · [Čeština](../cs/AI-AGENTS.md) · [Deutsch](../de/AI-AGENTS.md) · [Español](../es/AI-AGENTS.md) · [فارسی](../fa/AI-AGENTS.md) · [Français](../fr/AI-AGENTS.md) · [हिन्दी](../hi/AI-AGENTS.md) · [Bahasa Indonesia](../id/AI-AGENTS.md) · [Italiano](../it/AI-AGENTS.md) · [日本語](../ja/AI-AGENTS.md) · [한국어](../ko/AI-AGENTS.md) · Nederlands · [Polski](../pl/AI-AGENTS.md) · [Português](../pt/AI-AGENTS.md) · [Русский](../ru/AI-AGENTS.md) · [Svenska](../sv/AI-AGENTS.md) · [ไทย](../th/AI-AGENTS.md) · [Türkçe](../tr/AI-AGENTS.md) · [Українська](../uk/AI-AGENTS.md) · [Tiếng Việt](../vi/AI-AGENTS.md) · [中文](../zh/AI-AGENTS.md)

---

# VDBackup aansturen vanuit een AI-agent

VDBackup is zo gebouwd dat een AI-assistent of -agent **elke** inhoud en actie van de
module headless kan beheren, net zoals een persoon dat doet via de WebUI. De WebUI is
slechts één client van een kleine JSON-API, jouw agent is een andere. Gebruik de API,
scrape de WebUI niet.

## Het contract

Alles verloopt via één enkel toegangspunt, als root uitgevoerd op het apparaat:

```
sh /data/adb/modules/vdbackup/scripts/helper.sh <verb> <base64(JSON-args)>
```

- Argumenten vormen één enkel JSON-object, **base64-gecodeerd**, doorgegeven als één argv-token.
- Het commando print **één JSON-object** op stdout: `{"ok":true,...}` of
  `{"ok":false,"code":"ERR_...","message":"..."}`. Parse dat, scrape nooit tekst.
- Langdurige operaties (`backup`, `restore`, `import` en elk ander werkwoord dat volgens de tabel
  hieronder `{ok,opid}` teruggeeft) antwoorden onmiddellijk met `{"ok":true,"opid":"..."}` en
  draaien **losgekoppeld** (ze overleven het verdwijnen van de aanroeper/WebUI). Pol hun voortgang,
  ze zijn niet klaar wanneer de aanroep terugkeert.
- `progress` en `cancel` nemen **base64 van de ruwe opid-tekenreeks**, geen JSON-object.
- Een voltooide restore kan een niet-fatale `warn` naast `ok:true` meedragen:
  `WARN_KEYSTORE_SECRETS` (een KeyStore-sleutel of account van de app kon niet worden teruggehaald,
  de gebruiker moet zich mogelijk opnieuw aanmelden) of `WARN_KEYSTORE_BACKEND_CHANGED` (de
  KeyStore/KeyMint-backend is sinds de back-up veranderd, dus die geheimen zijn zeker verloren).
  Toon het, behandel het niet als een mislukking.
  `WARN_ACCESS_NOT_RESTORED` betekent dat de app terug is, maar dat Android de toegang tot meldingen of toegankelijkheid niet wilde teruggeven, dus de gebruiker moet die weer inschakelen.
- Elke operatie eindigt met een resultaat. Een geannuleerde eindigt met `done:true`, `ok:false` en
  `ERR_CANCELLED`, en een operatie waarvan de worker is gestopt (bijvoorbeeld beëindigd door het
  systeem) eindigt met `ERR_WORKER_DIED`.

Een piepkleine helper voor je shell:

```sh
b64() { printf '%s' "$1" | base64 -w0; }
H=/data/adb/modules/vdbackup/scripts/helper.sh
sh "$H" backup "$(b64 '{"package":"com.example.app","mode":"full"}')"
```

Om het vanaf een werkstation aan te sturen, voer je dat uit over je gebruikelijke root-kanaal
naar het apparaat (adb shell als root, of een SSH-naar-root-opstelling). De module levert
gebundelde binaries mee, dus na installatie heeft het **geen internet** nodig voor lokale
back-up/restore, alleen cloudbestemmingen (`rclone`/`restic`/ssh) praten met het netwerk.

## Verbs

| Verb | Args (JSON) | Geeft terug |
|------|-------------|---------|
| `ping` | `{}` | `{ok,version,abi,crypto_ok}` (`crypto_ok` = de tools die versleuteling met een wachtwoordzin nodig heeft zijn aanwezig) |
| `overview` | `{user?}` | `{ok:true,apps,instances,path_backups,jobs,backups_size,free,total}` aantallen (groottes in bytes): apps met back-ups, totaal aantal back-upinstanties, losstaande pad-back-ups, geplande taken, totale back-upgrootte, en vrij/totaal van het back-up-bestandssysteem. Niet losgekoppeld, keert meteen terug, gebruikt door het startoverzicht van de WebUI. |
| `config-get` | `{}` | het ruwe config-object, zonder `ok`-omhulsel (`{}` zolang er nog geen is opgeslagen) |
| `config-set` | het config-object, of alleen de te wijzigen sleutels | `{ok,saved}` voegt samen met de opgeslagen config, dus weggelaten sleutels blijven behouden. Lijsten en de maps per app `app_items`, `app_tags` en `app_note` worden als geheel vervangen, stuur ze dus volledig: een weggelaten item wordt verwijderd |
| `keygen` | `{}` | `{ok,created,public}` of `{ok,exists,public}` maakt het `age`-sleutelpaar van het apparaat, dat alleen de lijstweergave van versleutelde back-ups op het apparaat verzegelt. De back-ups zelf worden versleuteld met een wachtwoordzin, en het sleutelpaar wordt vanzelf aangemaakt zodra het voor het eerst nodig is |
| `list-apps` | `{user?}` | `{ok,source,apps:[{package,label,system,versionCode}]}`. Wanneer de framework-helper niet beschikbaar is (`source:"shell"`), bestaat elke vermelding alleen uit `{package,base}` |
| `installed-packages` | `{}` | `{ok,packages}` namen van de pakketten die voor een willekeurige Android-gebruiker zijn geïnstalleerd, in één snelle aanroep. Als een lijst niet kan worden gelezen, mislukt de hele aanroep |
| `icon` | `{package,user?,vc?}` | `{ok,package,icon}` (base64-PNG, gecachet per package+`vc`) |
| `backup` | zie hieronder | `{ok,opid}` (losgekoppeld) |
| `restore` | zie hieronder | `{ok,opid}` (losgekoppeld) |
| `import` | `{from,ref,password,salt,user}` | `{ok,opid}` (losgekoppeld) |
| `import-scan` | `{from,path}` | `{ok,from,backups:[...]}` |
| `progress` | base64(opid) | de live `progress-<opid>.json` |
| `cancel` | base64(opid) | `{ok,cancelled}` |
| `list-ops` | `{}` | `{ok,ops:[...]}` (opnieuw aanhaken na herverbinden) |
| `icons` | `{user?,items:[{package,vc}]}` | `{ok,icons:{<package>:<b64>}}` gebundelde `icon`, pakketten zonder pictogram worden weggelaten |
| `list-backups` | `{package?,user?}` | `{ok,backups:[{ref,package,label,versionName,versionCode,created_at,mode,note,tags,pinned,encrypted,locked,items}]}` (`encrypted` = de metadata is verzegeld, `locked` = versleuteld en dit apparaat kan zelfs de listing-stub niet lezen, bv. een back-up van een ander apparaat, die kan nog steeds worden hersteld met de wachtwoordzin). Een Mirror-vermelding bevat ook `dest`. `keystore_secrets` en `keystore_backend` geven aan of de app KeyStore-geheimen bewaart en op welke backend |
| `backup-index` | `{user?}` | `{ok,index:{<package>:<versionCode>}}` een snelle nieuwste-versionCode-per-pakket-map voor de badge en het filter van het tabblad Apps, zonder de kosten van een volledige `list-backups`, een mirror (geen versionCode in de mapnaam) wordt afgebeeld op `0`, wat de UI als geback-upt behandelt, nooit als een verouderde versie |
| `note-set` | `{ref,note?,tags?}` | `{ok}` stelt de eigen naam van een back-up (`note`) en vrije `tags` in of wist ze, opgeslagen in een begeleidend bestand dat met de back-up meereist, doorzoekbaar vanuit `list-backups`. De `ref` moet in de interne opslag of in een geconfigureerde lokale bestemming staan |
| `pin-set` | `{ref,pinned}` | `{ok,pinned}` zet een back-up vast of maakt die los zodat retentie (`prune`) hem nooit verwijdert, een `.pinned`-markering in de back-upmap die met hem meereist bij export/import, dezelfde `ref`-regels als `note-set` |
| `list-users` | `{}` | `{ok,users:[{id,name}]}` Android-gebruikers van het apparaat (multi-user). |
| `list-dirs` | `{path, files?}` | `{ok,path,parent,dirs:[...],files?:[...]}` submappen van een pad (de bestands-/mapkiezer), geef `files:true` door om ook de bestanden op te sommen, voor invoer die een bestand selecteert. |
| `make-dir` | `{path, name}` | `{ok,path}` maakt een submap in een opslagpad (de actie Nieuwe map van de kiezer), beperkt tot opslag, weigert een naam met een schuine streep. |
| `path-list` | `{user?}` | `{ok,backups:[{ref,source,created_at,encryption,compression,encrypted,locked}]}` losse map-/bestandsback-ups. |
| `provenance` | `{}` | audit-manifest van de meegeleverde binaries (`PROVENANCE.json`). |
| `backup-info` | `{ref,password?}` | `{ok,...}` alle details van één back-up (versie, installatiebron, staat, datum, modus, grootte, items, machtigingstellingen, apparaat, `keystore_secrets`, `keystore_backend`). Voor een versleutelde back-up geeft het `encrypted:true`, `unlocked:false` en alleen de velden op stub-niveau terug. Geef de wachtwoordzin door als `password` om de verzegelde details te lezen zonder te herstellen (`unlocked:true`, of `ERR_CRYPTO_PASS` wanneer die onjuist is). `keystore_secrets` = de app bewaart geheimen achter een Android KeyStore-sleutel die geen enkele back-up kan meenemen, `keystore_backend` = de handtekening van de KeyStore/KeyMint-backend op het moment van de back-up |
| `keystore-info` | `{}` | `{ok,backend}` de handtekening van de actieve KeyStore/KeyMint-backend (bijv. `teesim:77+trickystore`, of `stock`). Van backend wisselen maakt elke sleutel die onder de oude is aangemaakt ongeldig, dus apps met op KeyStore gebaseerde geheimen (logins) worden uitgelogd, gebruik dit om de gebruiker te tonen waar die geheimen van afhangen. |
| `backup-icon` | `{ref}` | `{ok,icon}` base64-PNG uit het manifest (werkt wanneer de app is verwijderd) |
| `backup-icons` | `{refs:[...]}` | `{ok,icons:{<ref>:<b64 or "">}}` gebundelde `backup-icon`, `""` = geen icoon, onbekende refs weggelaten |
| `delete-backup` | `{ref,force?}` | `{ok,deleted}` (ref moet onder de back-upmap liggen). Weigert met `ERR_BASE_IN_USE` als differentiële back-ups erop gebaseerd zijn, `force:true` verwijdert hem toch. |
| `prune` | `{package,user?,keep}` | `{ok,pruned:[...]}` bewaar nieuwste N van een pakket. Werkt alleen op de interne opslag: back-ups op een andere lokale bestemming of een remote worden nooit gesnoeid. Vastgemaakte back-ups, en een Full die een Differential nog nodig heeft, blijven altijd behouden |
| `integrity-sweep` | `{user?}` | `{ok,opid}` (losgekoppeld) controleert elke opgeslagen Full- en Differential-app-back-up opnieuw, en ook de speciale, map-, /data/adb- en KeyStore-kluis-back-ups, in de interne opslag en in lokale bestemmingen. Van een plaintext-back-up worden de archieven opnieuw gehasht tegen de checksums die bij het schrijven zijn vastgelegd, en de APK's, waarvoor geen checksum is vastgelegd, getest op schade. Een versleutelde (zonder wachtwoordzin) wordt gecontroleerd op lege bestanden, en op ontbrekende gegevensarchieven wanneer dit apparaat hem heeft gemaakt. Mirrors vallen hier niet onder. Alleen-lezen, eindigt altijd ok, de telling belandt in `sweep_result.json`, lees die met `sweep-result` |
| `sweep-result` | `{}` | `{ok,result}` de telling van de laatste integriteitssweep (`{checked,ok,failed:[{package,backup,problem}]}`), of `result:null` als er nog geen is uitgevoerd |
| `log-read` | `{limit?}` | `{ok,entries:[...]}` auditlogboek, nieuwste eerst |
| `log-export` | `{user?}` | `{ok:true,path}` (absoluut pad van een weggeschreven `.txt` onder de back-upmap) of `{ok:false,code:"ERR_LOG_EXPORT"}`. Schrijft een build/apparaat-header, de laatste 200 activiteitsvermeldingen en de meest recente operatielogs en voortgangsmomentopnamen naar één voor de gebruiker zichtbaar tekstbestand voor een bugrapport. App-namen, bestemmingen en paden worden onleesbaar gemaakt. Niet losgekoppeld, keert meteen terug. |
| `log-clear` | `{}` | `{ok,cleared}` wist het activiteitenlogboek (`audit.jsonl`), met behoud van één enkele stempel die de wissing en het tijdstip registreert, zodat de wissing zelf controleerbaar is |
| `special-categories` | `{user?}` | `{ok,categories:[{id,available}]}` (messages/rcs/contacts/wifi/bluetooth/calendar/wallpaper/dns/system_settings, de laatste ook gemarkeerd met `opt_in`) |
| `special-backup` | `{categories,compression?,encrypt_data?,password?,portable?,system_settings?,dest?,user?}` | `{ok,opid}` systeembrede back-up (losgekoppeld). `dest` mag een lokale bestemming zijn, zoals een SD-kaart, een cloudbestemming wordt geweigerd met `ERR_DEST_INCOMPAT` en een verwisselbaar volume dat niet is aangekoppeld met `ERR_DEST_AUTH`. De categorie `system_settings` vereist ook `system_settings:true`, zie hieronder |
| `special-restore` | `{ref,confirm:true,categories?,password?,system_settings?,user?}` | `{ok,opid}` (herstart vereist, `confirm` schermt het af). Herstelt naar de gebruiker voor wie de back-up is gemaakt, `user` wordt alleen gebruikt wanneer de back-up er geen vastlegt |
| `special-list` | `{user?,dest?}` | `{ok,backups:[{ref,created_at,categories,encrypted,locked}]}` de interne opslag, of de lokale bestemming die in `dest` staat |
| `special-import` | `{ref,categories?,password?,user?}` | `{ok,opid}` (losgekoppeld) cross-device MERGE van de `sms`/`calls`/`calendar`-begeleidende bestanden van een speciale back-up (intern of op een lokale bestemming) in de live providers via `content insert`, additief zodat het rijen kan dupliceren. Een rij waarvan de tekst een regeleinde bevat, of die de provider weigert, wordt overgeslagen en geteld. `contacts` brengt alleen het oproeplogboek over, contactgegevens en `rcs` worden niet ondersteund en als zodanig gemeld, de telling per categorie belandt in `import_result.json`, lees die met `import-result` |
| `import-result` | `{}` | `{ok,result}` de telling van de laatste cross-device special-import (`{imported:[{category,status,count,skipped}]}`, `status` is `imported`, `locked`, `unsupported` of `no_calendar`), of `result:null` als er nog geen is uitgevoerd |
| `path-backup` | `{path,compression?,encrypt_data?,password?,dest?,user?}` | `{ok,opid}` maak een back-up van elk absoluut pad als `tar.zst`+`manifest.json` onder `.paths/` (losgekoppeld). Hij wordt versleuteld wanneer `encrypt_data` true is of er een `password` wordt meegestuurd |
| `path-restore` | `{ref,confirm:true,password?}` | `{ok,opid}` herstel een pad-back-up naar zijn oorspronkelijke locatie (`confirm` schermt het af, losgekoppeld) |
| `adb-list` | `{path?}` | `{ok,path,entries:[{name,type,size,has_children}]}` een luie laag van de /data/adb-boom (standaard `/data/adb`), voor de kiezer. |
| `adb-du` | `{path}` | `{ok,path,size}` recursieve byte-grootte van een /data/adb-deelboom, op aanvraag. |
| `adb-backup` | `{paths?,exclude?,compression?,encrypt_data?,password?,dest?}` | `{ok,opid}` maakt een back-up van /data/adb, volledig (laat `paths` weg) of de gekozen sub-paden, met per-bestand SELinux-/eigenaar-trouw, onder `.adb/` (losgekoppeld) |
| `adb-restore` | `{ref,paths?,confirm:true,password?}` | `{ok,opid}` herstelt een /data/adb-back-up OVER de live boom, volledig of gekozen sub-paden, met behoud van de context van elk bestand (nooit een algemene chcon), `confirm` schermt het af (losgekoppeld) |
| `adb-backups` | `{}` | `{ok,backups:[{ref,created_at,mode,paths,encryption,encrypted,locked}]}` de /data/adb-bestandssysteem-back-ups. |
| `adb-index` | `{ref,password?}` | `{ok,lines:[...]}` de opgeslagen uitgebreide bestandslijst van een back-up, voor de herstel-boomkiezer. Een versleutelde back-up verzegelt ook deze lijst, dus dan is het `password` nodig. |
| `keystore-backup` | `{password}` | `{ok,opid}` maakt een momentopname van de KeyStore van het apparaat (`/data/misc/keystore`) + de crypto van de actieve KeyMint-backend als een geheel, ALTIJD met wachtwoordzin versleuteld (ruw sleutelmateriaal), onder `.keystore/` (losgekoppeld). Herstelmateriaal van het apparaat zodat aan KeyStore gebonden app-logins een wipe kunnen overleven. |
| `keystore-restore` | `{ref,confirm:true,password}` | `{ok,opid}` herstelt een kluis. Weigert met `ERR_KS_BACKEND_MISMATCH` als de backend veranderde (de sleutels zouden niet ontcijferen), maakt een momentopname van de huidige keystore voor rollback, en past de wissel toe bij de VOLGENDE herstart (post-fs-data, voordat keystore2 de db opent). Eindigt met `WARN_KS_REBOOT`. Bij een andere schermvergrendeling of installatie gaan alleen de sleutels van de geïnstalleerde apps terug, live, en eindigt het met `WARN_KS_APPS`, of met `ERR_KS_OTHER_LOCK` als de kluis niet weet bij welke app elke sleutel hoort. `confirm` schermt het af (losgekoppeld). |
| `keystore-backups` | `{}` | `{ok,backend,backups:[{ref,created_at,keystore_backend,sha256}]}` de lokale kluis-back-ups + de backend die nu draait. |
| `keystore-safeguard` | `{}` | `{ok,saved\|skipped}` maakt een proactieve, lokale, alleen-root, keep-last-N bekend-goede momentopname van de keystore (+ backend-crypto), ontdubbeld per sha. Bij het opstarten uitgevoerd door `service.sh`, uit te schakelen via config `keystore_safeguard=false`, diepte via `keystore_safeguard_keep` (standaard 3). |
| `keystore-safeguards` | `{}` | `{ok,backend,safeguards:[{ref,ts,backend,size}]}` de proactieve veiligheidskopieën (nieuwste eerst). |
| `keystore-safeguard-restore` | `{ref,confirm:true}` | `{ok,opid}` herstelt een veiligheidskopie (zelfde backend-poort + rollback + herstart-toepassing als `keystore-restore`). Eindigt met `WARN_KS_REBOOT` (losgekoppeld). |
| `keystore-app-check` | `{package,user?}` | `{ok,keystore}` alleen-lezen voorcontrole: of een geïnstalleerde app op KeyStore gebaseerde geheimen bewaart (een `shared_prefs`-markering of een `keystore2`-sleutel voor zijn uid), zodat de back-updialoog kan waarschuwen vóór de back-up, niet alleen achteraf in de details van de back-up. |
| `sysmount-status` | `{}` | `{ok,nomount,nm,ksu,live_capable,metamodule}` (`metamodule` = de actieve mount-metamodule, leeg wanneer er geen is gevonden) |
| `sysmount-add` / `sysmount-del` / `sysmount-list` | `{package,priv?,force?}` | koppel een geïnstalleerde app als system-app aan (systemless submodule, live via NoMount anders volgende boot), `priv:true` serveert hem vanuit `/system/priv-app` en schrijft zijn privapp-permissions-allowlist automatisch weg. `sysmount-add` geeft `{ok,package,location,live,reboot_needed,install_source,install_source_opid,privapp_perms,hide_hint}` terug en wist ook de vastgelegde installatiebron van de app. Geeft `ERR_SYSMOUNT_BUSY` terug terwijl er een andere koppelwijziging loopt, en `ERR_ALREADY_MOUNTED` (met `by` en `sub`) wanneer het pakket al in de gedeelde container is gekoppeld, geef `force:true` door om het te vervangen. `sysmount-del` verwijdert één koppeling en ruimt, als het de laatste was, de lege koppelcontainer zelf op (`container_removed:true`) (`sysmount-list`: `{ok,mounts:[{package,sub}]}`) |
| `sysmount-verify` | `{package?}` | `{ok,verifies:[{package,sub,ctx_ok,mounted_system,reboot_pending,healthy}]}` gezondheid van elke mount (alle, of één): `ctx_ok` is het SELinux `system_file`-label dat PMS nodig heeft, `mounted_system` geeft aan of PMS hem al vanuit `/system` serveert, `reboot_pending` is wachten op een herstart. De installatiebron (verrader) wordt gecontroleerd door `install-source-status` |
| `sysmount-gc` | `{}` | `{ok,container_removed}` zelfherstel: verwijdert de mount-container als er geen mounts meer over zijn (bijv. de gebruiker heeft de gekoppelde apps met de hand verwijderd). Draait bij het booten en is vanuit de UI aanroepbaar |
| `hma-status` | `{packages:[...]}` | `{ok,hma_installed,config,results:[{package,hidden}]}` alleen-lezen: zijn de opgegeven pakketten geconfigureerd om in HMA-OSS verborgen te worden? Een pakket is `hidden` als het in de `appList` van een blacklist-template of in een willekeurige per-doel `extraAppList` van de live configuratie staat. Verandert HMA-OSS nooit (verbergen blijft de taak van de gebruiker), gebruikt om te verifiëren en te porren, niet om te handelen |
| `sysmount-migrate` | `{}` | `{ok,migrated}` eenmalig, idempotent: verplaatst mounts van de oude per-tool module naar de gedeelde vloot-module `vdsysmount` (beide VD-modules mounten hier). NoMount-overgangen gebeuren live, een overlay-metamodule neemt het bij de volgende herstart over (de oude module wordt gemarkeerd voor verwijdering). Draait bij het booten |
| `sysmount-apk` | `{apk,splits?,priv?,package?,force?}` | koppelt een gesideload APK-bestand rechtstreeks als system-app aan zonder het eerst te installeren (`splits` is een array van split-APK-paden die naast de base worden gekoppeld, `force:true` vervangt een bestaande mount, anders geeft het `ERR_ALREADY_MOUNTED` terug met `by` en `sub`) (geen pm-install, geen /data-vermelding), een verse mount registreert geen installatiebron, dus hij lijkt ingebouwd, `priv:true` serveert hem vanuit `/system/priv-app` maar genereert NIET automatisch een privapp-permissions-allowlist (het pakket wordt niet eerst geïnstalleerd), de mount-map wordt vernoemd naar `package` indien opgegeven, anders naar de APK-basename. Geeft `{ok,folder,location,live,reboot_needed,privapp_autogen,hide_hint}` terug, `hide_hint` vraagt de UI om voor te stellen de nieuwe system-app met HMA-OSS en zijn mount-pad met SUSFS te verbergen |
| `install-source-status` | `{package}` | `{ok,installer,initiating,originating,package_source,system,system_mounted,is_tell}` de live installatiebron van een app en of het een verrader is (een system-app die nog steeds een store-installer draagt), alleen-lezen, voor elke gebruiker gelijk |
| `install-source` | `{package,mode:"clear"\|"store",installer?}` | `{ok,opid}` stelt de geregistreerde installatiebron van een geïnstalleerde app in of wist deze (losgekoppeld). `clear` laat hem op een system-app lijken, `store` stelt het installatieprogramma en het initiërende pakket in op de Play Store. De pakketdatabase wordt eerst geback-upt, van kracht na een herstart |
| `verifier-health` | `{}` | `{ok,package_verifier_enable,user_consent,adb_installs,is_tell}` alleen-lezen rapport van de verifier-instellingen tijdens installatie, `is_tell` is true wanneer de verouderde `package_verifier_enable`-knop aanwezig is en niet `1` (een getrouwheidsverrader die een oudere build kan achterlaten), op te schonen naar de stock-afwezige staat |
| `verifier-clean` | `{}` | `{ok,cleaned}` alleen door de gebruiker geactiveerd (nooit automatisch): verwijdert de resterende verouderde `package_verifier_enable`-instelling zodat die terugkeert naar stock-afwezig, de moderne knoppen blijven onaangeroerd |
| `companion-status` / `companion-install` | `{}` | status van de Google Drive-begeleider `{ok,installed,bundled,versionCode}` / installatie op aanvraag `{ok,installed,hma}` |
| `telegram-check` | `{}` | `{ok,is_auth}` status van de Telegram-sessie, plus het account en het kanaal zodra je bent ingelogd. `is_auth:true` betekent ingelogd, `ok:true` alleen niet |
| `telegram-send-code` / `telegram-sign-in` | `{phone}` / `{phone,code,password?}` | Telegram-login, `sign-in` geeft `2FA_REQUIRED` als het account 2FA heeft en `password` ontbreekt |
| `telegram-logout` | `{}` | `{ok,loggedout}`, sluit de Telegram-sessie |
| `telegram-list` | `{}` | `{ok,backups:[{message_id,name,size,date}]}`, back-ups die in het Telegram-kanaal zijn opgeslagen (namen zijn `<pkg>__<ts>_<vc>.vdb.tar`) |
| `telegram-pull` | `{message_id,name,user?}` | `{ok,opid}` haalt een Telegram-back-up naar lokale opslag (losgekoppeld), die wordt dan via de normale `restore`-stroom teruggezet |
| `telegram-delete` | `{message_id}` | `{ok,deleted:[...]}` verwijdert een back-up uit het Telegram-kanaal via `message_id` (batch: kommagescheiden) |
| `rclone-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,rref,package,tsvc,kind?,name?}]}` Full-back-ups die alleen-remote op een rclone-bestemming staan (`dest` is de bestemmings-id, `rref` is `<pkg>/<ts_vc>`). Een Mirror daar krijgt `mode:"mirror"`, zijn `user` en het pakket als `rref`. Een bestemming zonder back-ups geeft een lege lijst terug, een die mislukt geeft `ERR_DEST_UNREACH`, `ERR_DEST_TIMEOUT`, `ERR_DEST_AUTH` (login geweigerd), `ERR_DEST_DENIED` of `ERR_DEST_PATH` terug. `timeout` is in seconden (standaard 30) |
| `rclone-pull` | `{dest,rref,user?}` | `{ok,opid}` haalt een alleen-remote rclone-back-up naar lokale opslag (losgekoppeld), die wordt dan via de normale `restore`-stroom teruggezet |
| `rclone-delete` | `{dest,rref}` | `{ok,deleted}` verwijdert één back-up uit een rclone-remote, `rref` moet exact `<pkg>/<ts_vc>` zijn. Om een Mirror te verwijderen, stuur je `{dest,rref:"<pkg>",mode:"mirror",user?}` |
| `snapshot-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,snapshot,sid,package,tsvc,host,user,size}]}` restic-snapshots die deze tool op een restic-bestemming heeft gemaakt (`dest` is de bestemmings-id, `snapshot` is de korte restic-id, `package` komt van de per-pakket-tag van de snapshot). De WebUI voegt deze samen met de rclone- en Drive-lijsten |
| `gdrive-list` | `{dest}` | `{ok,dest,backups:[{dest,rref,package,tsvc,folder}]}` Full-back-ups opgeslagen op een Google Drive-bestemming (via de begeleidingsapp), `rref` is `<pkg>/<ts_vc>` en `folder` is de Drive-map-id die `gdrive-pull`/`gdrive-delete` nemen, of `{ok:false,code:"ERR_DRIVE"}` |
| `gdrive-pull` | `{dest,rref,folder,user?}` | `{ok,opid}` (losgekoppeld) downloadt een alleen-remote Drive-back-up naar lokale opslag (`rref` is `<pkg>/<ts_vc>`, `folder` is de Drive-map-id uit `gdrive-list`), die wordt dan via de normale `restore`-stroom teruggezet |
| `gdrive-delete` | `{dest,folder}` | `{ok,deleted}` verwijdert één back-up uit een Google Drive-bestemming op basis van zijn Drive-`folder`-id |
| `dests-list` / `dest-add` / `dest-test` / `dest-del` | `{}` / `{id,type,...}` / `{id,timeout?}` / `{id,force?}` | beheer van bestemmingen. `type` is `local` (`path`), `rclone` (`remote`, `path?`), `restic` (`repo`, `password`), `gdrive` (`path?`) of `telegram` (`path?` = kanaalnaam of -id). `dests-list` geeft `{ok,dests:[...]}` terug, `dest-add` geeft `{ok,saved,removable}` terug (`removable:true` = een niet-versleutelde SD-kaart of USB-station), `dest-test` geeft `{ok,reachable}` terug, en `dest-del` weigert een lokale bestemming die nog app-back-ups bevat met `ERR_DEST_HAS_BACKUPS`, tenzij `force:true` |
| `remote-add` / `remote-list` / `remote-del` | `{name,backend,params:{...}}` | rclone-remote-beheer (maakt het `rclone.conf`-item waarnaar een `type:"rclone"`-bestemming verwijst), `backend` mag elke rclone-backend zijn, geen whitelist (`{ok,name,backend}` / `{ok,remotes:[{name,type}]}` / `{ok,deleted}`) |
| `remote-authorize` | `{backend,client_id?,client_secret?}` | `{ok:true,url}` (de engine heeft de browser van de telefoon al via een Android-VIEW-intent op die toestemmings-URL geopend) of `{ok:false,code:"ERR_AUTHORIZE"}`. Draait `rclone authorize <backend>` op een lokale callbackserver (`127.0.0.1:53682`) voor OAuth op het apparaat. |
| `remote-authorize-poll` | `{}` | `{ok:true,done:false,url}` tijdens het wachten, `{ok:true,done:true,token}` zodra de gebruiker toestemming heeft gegeven (de `token` om aan `remote-add` door te geven), of `{ok:false,code:"ERR_AUTHORIZE"}`. |
| `remote-authorize-cancel` | `{}` | `{ok:true,cancelled:true}`, stopt een lopende autorisatie. |
| `cloud-status` | `{}` | `{ok,rclone,restic,fetchable,size}` (of de binaries `rclone`/`restic` aanwezig zijn, of deze `lite`-editie ze kan ophalen, downloadgrootte in bytes) |
| `cloud-fetch` | `{}` | `{ok,opid}` (losgekoppeld) downloadt+verifieert+installeert de `rclone`/`restic`-addon op een `lite`-editie |
| `schedule-set` / `schedule-list` / `schedule-delete` | zie hieronder | geplande taken (een back-up of een herstel, gericht op een app, een set, of alle apps) (`{ok,job}` / `{ok,jobs:[...]}` / `{ok,deleted}`) |
| `scheduler-tick` | `{}` | `{ok,now,checked,ran,auto}` voert vervallen taken uit + past retentie toe + de auto-back-up-observer (de boot-heartbeat roept dit aan). Geeft vóór de eerste ontgrendeling `{ok,skipped:"ce_locked"}` terug |
| `update-check` | `{timeout?}` | `{ok,current_version,current_code,latest_version,latest_code,update_available,zipUrl,changelog,notes}` (niet losgekoppeld, keert meteen terug, `ERR_UPDATE_CHECK` bij mislukking, zie hieronder) |
| `backup-batch` | `{packages:[...], ...backup args}` | `{ok,opid}` (losgekoppeld) maakt een back-up van veel apps in één losgekoppelde op, voortgang bevat `n`/`of`. Een fout per app stopt de batch niet. |
| `restore-batch` | `{refs:[...],batch_password?,ssaid_pkgs?, ...restore args}` | `{ok,opid}` (losgekoppeld) herstelt veel back-ups in één losgekoppelde op, voortgang bevat `n`/`of`. Een fout per app stopt de batch niet. `batch_password` wordt geprobeerd bij apps waarvan de opgeslagen wachtwoordzin niet werkt, `ssaid_pkgs` noemt de enige apps waarvan de SSAID wordt hersteld. |
| `list-volumes` | `{}` | `{ok,volumes:[{path,removable,id?}]}` opslagvolumes voor de mappenkiezer: intern plus verwisselbare SD-kaart / USB. |
| `config-export` | `{password,dest?}` | `{ok,opid}` (losgekoppeld) exporteert config, taken, bestemmingen, inloggegevens en sleutels naar één met wachtwoordzin versleuteld bestand onder `.export/` in de back-upmap, of in de lokale bestemming die in `dest` staat (een cloudbestemming wordt geweigerd). De Telegram-login zit er niet bij. |
| `config-import` | `{ref,password}` | `{ok,opid}` (losgekoppeld) voegt een geëxporteerd configbestand samen met dit apparaat. Vermeldingen met dezelfde naam worden vervangen door de geïmporteerde, al het andere blijft behouden. De eigen versleutelingssleutel van dit apparaat blijft, en de geïmporteerde wordt eraan toegevoegd. |
| `config-exports` | `{dest?}` | `{ok,exports:[{ref,name,size}]}` somt de versleutelde configbestanden op die beschikbaar zijn om te importeren. |
| `wipe-credentials` | `{}` | `{ok,wiped}` verwijdert elke opgeslagen login: wachtwoorden van bestemmingen, standaardwachtwoordzinnen, de rclone-remotes, de Telegram-sessie en de versleutelingssleutel van het apparaat. Bestemmingen, taken en back-ups blijven. |
| `reset-data` | `{config?,backups?}` | `{ok,reset}` begint opnieuw en kan niet ongedaan worden gemaakt (de WebUI vraagt om een expliciete bevestiging). Het verwijdert alleen de eigen staat, inloggegevens en lokale back-upmappen van de module. Wat in een cloud-remote is opgeslagen, wordt nooit aangeraakt. `backups:true` verwijdert de lokale back-upmappen. `config:true` verwijdert de config, bestemmingen, taken, sleutels en inloggegevens van deze module, inclusief de rclone-logins en de Telegram-sessie die op dit apparaat zijn opgeslagen. `reset` benoemt wat is gewist |
| `pass-set-global` | `{password}` | `{ok,set}` slaat de globale standaard-back-upwachtwoordzin op (of wist die met een leeg `password`), alleen-root en alleen-schrijven, de waarde wordt nooit teruggegeven, `set` zegt of er nu een is opgeslagen |
| `pass-set-app` | `{package,password}` | `{ok,set}` slaat een standaard-wachtwoordzin per app op of wist die (een leeg `password` wist), gebruikt voor dat pakket wanneer er geen expliciete wachtwoordzin wordt opgegeven |
| `pass-status` | `{package?}` | `{ok,global,app}` of er een globale standaard-wachtwoordzin is opgeslagen en, wanneer `package` wordt opgegeven, of die app een eigen heeft, alleen booleans, nooit de wachtwoordzin zelf |
| `log-prune` | `{}` | `{ok,pruned}` snoeit allang voltooide op-logs, beperkt het auditspoor en verwijdert verouderde iconen (de opstartservice roept dit aan). |
| `sanitize` | `{}` | `{ok,sanitized}` herbevestigt de zichtbaarheid (0755) van back-upmappen voor elke Android-gebruiker, zodat een bestandsbeheerder mappen kan openen die een rauwe root-kopie of een back-up van vóór v1.03.2 alleen voor de eigenaar toegankelijk liet, en houdt de mappen buiten galerijen. |
| `boot-sweep` | `{}` | `{ok,reaped}` ruimt restanten op van een back-up die werd onderbroken of geforceerd afgebroken (de opstartservice roept dit aan), een back-up die mislukt of wordt geannuleerd wordt al opgeruimd door zijn eigen worker. |
| `sysrestore-sweep` / `keystore-vault-apply` | geen | boot-hooks, niet bedoeld om door een agent te worden aangeroepen: de eerste past de data van een wachtend herstel-als-systeem toe, de tweede plaatst een KeyStore-kluis die door `keystore-restore` is klaargezet |

> System-app-mounts bevinden zich in de gedeelde vloot-module `/data/adb/modules/vdsysmount` (een neutrale payload-module die byte-identiek wordt geseed door welke VD-module ook als eerste mount). De herkomst van elke mount wordt bijgehouden onder `vdsysmount/.vdmeta/<sub>/<pkg>` (buiten de overlaid `system/`-boom), en de module vernietigt zichzelf zodra er geen mount meer over is, vanuit beide tools.

### `progress`-velden

Het pollen van `progress` geeft de live `progress-<opid>.json` van de operatie terug. Dit zijn de
**basisvelden** (`item` vervalt zodra de operatie klaar is):

| Veld | Type | Betekenis |
|------|------|-----------|
| `opid` | string | de operatie-id |
| `percent` | int | voltooiing 0-100 |
| `phase` | string | label van de huidige fase |
| `item` | string | het itemtype dat momenteel wordt verwerkt |
| `done` | bool | true bij een afsluitende schrijfactie (finish / dry-run / restore-test) |

Een afsluitende schrijfactie voegt `ok` (bool), `code` (`ERR_NONE` bij succes) en soms `warn` toe.

Een lopende operatie kan ook deze **optionele** live velden dragen. Ze ontbreken of zijn leeg
wanneer onbekend, en worden **weggelaten bij afsluitende schrijfacties** (een voltooide batch
behoudt `n` en `of`):

| Veld | Type | Betekenis |
|------|------|-----------|
| `rate` | string | overdrachtssnelheid, bv. `"4.2 MiB/s"` (leeg = onbekend) |
| `eta` | string | geschatte resterende tijd, bv. `"1m12s"` (leeg = onbekend) |
| `n` | int | huidige itemindex (0 = onbekend) |
| `of` | int | totaal aantal items (0 = onbekend) |
| `cur` | string | naam van het huidige item (leeg = geen) |

rclone-overdrachten vullen `rate`/`eta` (de percent-waarde komt van rclone), lokale Full-back-ups
vullen `n`/`of`/`cur`, en een batch vult `eta` met zijn eigen schatting. Faselabels omvatten de
checksum-verzegelfase **`verified`** en, voor cloud-overdrachten, **`transfer`** en
**`mirror <item>`**.

### `backup`-args

```json
{
  "package": "com.example.app",
  "user": 0,
  "mode": "full",                 // full | snapshot | mirror | differential
  "compression": "zstd:10",       // none | lz4 | zstd[:N] | gzip
  "items": ["apk","data","data_de","obb","external","media"],
  "encrypt_data": false,
  "encrypt_apk": false,
  "password": "...",              // nodig wanneer encrypt_data of encrypt_apk true is,
                                  // tenzij er een standaardwachtwoordzin is opgeslagen
  "dest": "local",                // local | <destination id>
  "verify": true,                 // elk archief opnieuw hashen en met het manifest vergelijken (standaard aan bij Full)
  "dry_run": false,               // true = alleen een grootteplan melden, niets schrijven
  "ssaid": false,                 // OPT-IN, zie hieronder
  "netpolicy": false,             // OPT-IN, het netwerkbeleid van de app
  "manual": false                 // true = één interactieve back-up, behoudt precies deze items,
                                  // weglaten/false laat config.app_items (items per app) de selectie
                                  // vervangen bij bulk-, automatische en geplande runs
}
```

Vragen om versleuteling zonder wachtwoordzin, en zonder opgeslagen standaardwachtwoordzin, mislukt
met `ERR_CRYPTO_PASS`. Er wordt niets in platte tekst geschreven: een modus die niet versleuteld kan
worden, weigert de taak met `ERR_MIRROR_ENC` of `ERR_DIFF_ENC`.

`restore`/`import` nemen `{ref}` (een back-upmap / scan-ref). `restore` accepteert ook: `"items"`
(een deelverzameling van de itemtypen van de back-up om te herstellen, weglaten voor alle, een lege
lijst wordt geweigerd met `ERR_RESTORE`), `"test": true` (uitpakken naar een tijdelijke map en
verifiëren, zonder de live-app aan te raken), `"password"` voor een versleutelde back-up, `"ssaid"`
en `"netpolicy"` (beide opt-in) en de installatiebron-opties `"spoof_installer"` (standaard uit
config, zet het installatieprogramma bij installatie op de Play Store) en `"deep_spoof": true`
(geavanceerd opt-in, vervalst ook het initiërende pakket en de pakketbron door de pakketdatabase te
bewerken, wordt na een herstart toegepast), `"as_system": true` (koppelt de geback-upte APK('s) als
een system-app aan in plaats van ze te installeren, zodat de app een system-app wordt bij de
volgende herstart, wanneer een boot-hook de geback-upte data toepast als een data-only-herstel,
waarbij versleutelde data niet wordt uitgesteld maar na de herstart met de hand wordt hersteld) en
`"data_only": true` (herstelt alleen de data naar een al aanwezige app, gebruikt door die
boot-hook). `sysrestore-sweep` is die boot-hook zelf (uitgevoerd vanuit service.sh bij boot, waarbij
het elk hangend herstel-als-systeem toepast zodra de app een uid heeft). `import` neemt
`"from": "neo" | "databackup"` en, voor een versleutelde Neo-backup, `"password"`.

Een snapshot of een mirror wordt hersteld op bestemming en pakket, zonder `ref`: stuur
`{"mode":"snapshot","dest":"<id>","package":"com.example.app","snapshot":"<id>"}` (laat `snapshot`
weg voor de nieuwste van dat pakket) of
`{"mode":"mirror","dest":"<id>","package":"com.example.app"}`, plus `"user"` wanneer het niet de
eigenaar is. Een mirror houdt ook rekening met `"items"`. Op een gedeelde bestemming heeft elke
Android-gebruiker een eigen Mirror van de app. `"test": true` is bedoeld voor een back-up met een
`ref`, een snapshot of mirror weigert het met `ERR_INVALID_ARGS`. Een herstel controleert alles vóór
de eerste wijziging: te weinig ruimte mislukt met `ERR_RESTORE_SPACE`, geen van de gevraagde `items`
in de back-up met `ERR_NO_ITEMS`, en in beide gevallen blijft de app onaangeroerd.

### `schedule-set`-args

Een geplande taak kiest **één** doel en een **actie**:

```json
{
  "id": "nightly-games",
  "action": "backup",             // "backup" (standaard) | "restore"
  "package": "com.example.app",   // één app   (OF)
  "packages": ["com.a","com.b"],  // een set apps   (OF)
  "all": true,                    // alle door de gebruiker geïnstalleerde apps, minus de uitgesloten-apps-lijst
  "user": 0,                      // één Android-gebruiker om te back-uppen (standaard 0, de eigenaar)
  "users": "all",                 // OF meerdere gebruikers: "all" (elke gebruiker op het moment van uitvoeren) | [0, 10]
  "cron": "daily",                // hourly | daily | weekly
  "at": "02:30",                  // HH:MM
  "mode": "full",
  "dest": "local",
  "keep": 5,
  "items": ["apk","data"],
  "require_wifi": false,          // gate: alleen uitvoeren op wifi
  "require_charging": false,      // gate: alleen uitvoeren tijdens opladen
  "min_battery": 0,               // gate: alleen uitvoeren op/boven dit accuniveau % (0-100)
  "days": [1,2,3,4,5]             // gate: alleen op deze weekdagen (0=zondag)
}
```

Geef precies **één** van `package`, `packages` of `all` op voor het doel. Een `backup`-taak behoudt
de gebruikelijke `mode`/`dest`/`keep`/`items` (laat `items` weg voor alles). Een app met een eigen
set in de config-map `app_items` gebruikt in plaats daarvan die set. `keep` snoeit alleen de interne
opslag, dus kopieën die alleen op een andere lokale bestemming of een remote staan worden niet
gesnoeid. Een `restore`-taak (`action: "restore"`) herstelt de **meest recente** back-up van elke
doel-app (of een expliciete `ref`) en **overschrijft bij elke run de huidige
gegevens van de app**: het is bewust en opt-in, dus stel het alleen in op een direct verzoek van de
gebruiker.

"Meest recente" wordt gezocht in de interne opslag en in de ingestelde lokale bestemmingen, en alleen
tussen de back-ups van de gebruiker voor wie de taak is. Met versleuteling aan wordt een `mirror`-taak
geweigerd met `ERR_MIRROR_ENC`, tenzij die `encrypt_data: false` en `encrypt_apk: false` bevat, want
een Mirror bestaat uit onversleutelde bestanden. `schedule-list` markeert een opgeslagen taak die
geweigerd zou worden met `blocked`.

Richt je op **gebruikers** met ofwel `user` (één Android-gebruikers-id, standaard 0, de eigenaar) of
`users`: een array van id's, of de tekenreeks `"all"` om elke gebruiker te dekken die op het moment
van uitvoeren aanwezig is, zodat een later toegevoegd werkprofiel nog steeds wordt geback-upt. De
taak draait één back-up per gebruiker. Geef geen van beide velden en hij gebruikt de eigenaar
(gebruiker 0).

### Scheduler-gating

Een geplande taak kan **optionele gate-voorwaarden** dragen. Wanneer de gate van een vervallen taak
niet is voldaan, wordt deze **overgeslagen en bij de volgende tick opnieuw geprobeerd, zonder zijn
schema vooruit te zetten** (zijn `last_run` wordt niet gestempeld, zodat hij afgaat zodra de
voorwaarde geldt):

| Veld | Type | Gate |
|------|------|------|
| `require_wifi` | bool | alleen uitvoeren op wifi |
| `require_charging` | bool | alleen uitvoeren tijdens opladen |
| `min_battery` | int (0-100) | alleen uitvoeren op of boven dit accuniveau |
| `days` | array of int (0-6, 0=zondag) | alleen op deze weekdagen |

Daarbovenop wordt altijd een minimale **thermische veiligheidscontrole** toegepast: een geplande
operatie wordt overgeslagen terwijl het apparaat kritiek heet is. Elke gate-overslag wordt naar het
auditspoor geschreven als `op:"scheduler-gated"` met een `reason` van `wifi` / `charging` /
`battery` / `days` / `thermal`.

### Betrouwbaarheid van de batch

Een batch (`backup-batch` met `packages`, `restore-batch` met `refs`) voert elke app in zijn eigen
subshell uit, zodat één app de rest niet kan breken:

- **`batch_app_timeout`** (config, seconden, standaard `1800`, `0` schakelt uit): duurt een app langer, dan wordt zijn procesboom beëindigd, wordt hij als `ERR_TIMEOUT` geregistreerd en gaat de batch door, zodat één vastgelopen app nooit de hele run bevriest.
- **Gedeeltelijk resultaat**: de afsluitende schrijfactie bevat `ok`, `n` van `of`, een
  `fails`-telling `{code:count}` (bijv. `{"ERR_NO_SPACE":24}`), `failed` (`[{pkg,code}]`, welke apps
  zijn mislukt en waarom), `skipped` (hoeveel er bewust zijn overgeslagen, zoals de root-manager) en
  `free` (resterende bytes op het back-upbestandssysteem). Een gedeeltelijke batch is
  `ERR_BATCH_PARTIAL`, nooit een blinde fout.
- **Eén nieuwe poging**: een app die om een tijdelijke reden mislukt (een onvolledige schrijfactie,
  een afgebroken overdracht) wordt nog één keer geprobeerd voordat hij als mislukt telt.
- **Thermische tempering** (config `thermal_throttle`, standaard aan): tussen apps pauzeert de worker om af te koelen wanneer het apparaat heet is, met een `cooling`-voortgangsfase, zodat een lange run het apparaat niet oververhit.
- **Ruimteschatting vooraf** (config `space_preflight`, standaard aan): vóór een batch naar een
  lokale bestemming wordt de ongecomprimeerde omvang van de app-gegevens van de geselecteerde apps
  opgeteld, overschrijdt die al de vrije ruimte van de bestemming, dan stopt de batch vooraf met
  `ERR_NO_SPACE` (plus een `need`-veld) in plaats van de schijf halverwege te vullen. Overgeslagen
  voor streamende externe bestemmingen.

### Mappen, clouds en bewerken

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

`path-backup` met `paths` maakt één back-up per map, en `keep` ruimt de oudere van elke map op.
Een schema met `kind` `files` of `adb` neemt geen app, en `files` weigert `/data/adb` met
`ERR_JOB_PATH`. `restore-batch` met `cloud` downloadt elk item, herstelt het en verwijdert de
gedownloade kopie. Cloudlijsten tonen back-ups van mappen en van `/data/adb` met `kind` `path`
of `adb` en een lege `package`. `snapshot-delete` neemt de volledige `sid` uit `snapshot-list`,
en waarschuwt met `WARN_SNAPSHOT_SPACE` als de ruimte niet kon worden vrijgemaakt.
`remote-info` geeft nooit wachtwoorden terug, en `edit` wijzigt alleen de parameters die je
stuurt.

Met de configsleutel `cloud_keep=true` verwijdert `keep` ook de oudere kopieën in de cloud of de
Momentopname-repository. Het telt alleen wat dit apparaat heeft verstuurd, en eindigt met
`WARN_CLOUD_KEEP` als iets niet kon worden verwijderd.

### `remote-add`-args

Een cloudbestemming is een `type:"rclone"`-bestemming die een `rclone`-remote benoemt, maak
die remote eerst aan met `remote-add`. De `backend` mag **elke rclone-backend** zijn, er is
geen whitelist. `remote-add` accepteert elke backendnaam (`dropbox`, `onedrive`, `box`,
`pcloud`, `mega`, `b2`, `s3`, `sftp`, `smb`, `webdav`, `ftp`, `drive` en de ~70 andere die
rclone ondersteunt), en de `params` worden rechtstreeks als `key=value`-paren aan de
`rclone`-configuratie doorgegeven. Wachtwoordvelden worden versluierd opgeslagen, nooit in
klare tekst. Veelgebruikte backends en hun `params`:

```
sftp   : host, port, user, pass           smb  : host, port, user, pass
ftp    : host, port, user, pass           webdav: url, vendor, user, pass
s3     : provider, access_key_id, secret_access_key, endpoint, region
drive  : token, scope                     (token = output of `rclone authorize "drive"`)
```

**OAuth op het apparaat (geen pc).** Backends die een browseraanmelding vereisen (Google Drive,
Dropbox, OneDrive, Box, pCloud) hebben geen desktop of handmatig geplakte token nodig. Roep
`remote-authorize` aan met `{backend}`: de engine draait `rclone authorize <backend>` tegen een
lokale callbackserver (`127.0.0.1:53682`) en opent de eigen browser van de telefoon op de
toestemmingspagina van de provider via een Android-VIEW-intent, en geeft `{ok:true,url}` terug
(of `{ok:false,code:"ERR_AUTHORIZE"}`). Pol `remote-authorize-poll` (`{}`): die geeft
`{ok:true,done:false,url}` tijdens het wachten en `{ok:true,done:true,token}` zodra de gebruiker
goedkeurt, geef die `token` door aan `remote-add`. `remote-authorize-cancel` (`{}`) stopt een
lopende autorisatie (`{ok:true,cancelled:true}`). De uitvoer van `rclone authorize "<backend>"`
vanaf een willekeurige computer handmatig plakken wordt nog steeds als fallback ondersteund.

Google Drive heeft twee paden: deze `drive`-remote of de optionele companion-app. rclone stopt met zijn gedeelde
OAuth-client, gebruik dus die van de gebruiker zelf: geef `client_id` en `client_secret` aan
`remote-authorize`, en dezelfde twee in de `params` van `remote-add` samen met de token. Een token werkt
alleen met de client die erom vroeg. Beide eindigen als gewone bestemmingen.

### Netwerkbeleid

Het config-veld `network_policy` bepaalt welke verbinding cloudoverdrachten mogen gebruiken: `any`
(standaard), `wifi`, `mobile` of `off` (helemaal geen cloudoverdracht). Stel het in met
`config-set`. Wanneer het `wifi` of `mobile` is, controleert elke cloudoverdracht
(Full-`rclone`/Drive-upload, Mirror-sync, `restic`-remote-snapshot-back-up/-restore, Mirror-restore)
eerst het actieve transport en breekt af met `ERR_NET_POLICY` als het niet overeenkomt, voor zowel
handmatige als geplande taken. Met `off` breken ze allemaal af met die code. Lokale bestemmingen
worden nooit beperkt.

### Cloud-integriteit en quota

- **Checksum-verzegeling (rclone, Full-modus).** Na een geslaagde kopie naar een `rclone`-remote,
  met `verify` aan, voert de engine een remote-checksumcontrole (`rclone check`) uit, een verschil
  laat de operatie mislukken met `ERR_VERIFY`. Backends die geen gemeenschappelijke hash met de
  lokale kant delen, worden overgeslagen (geen mislukking).
- **Quotacontrole (cloud, Full-modus).** Voor een upload in Full-modus naar een `rclone`-remote
  vraagt de engine de vrije ruimte van de remote op (`rclone about --json`) en weigert met
  `ERR_QUOTA` als de back-up niet zou passen. Remotes die geen quota-informatie melden, worden
  overgeslagen. Mirror-modus is een delta-sync en is vrijgesteld.

### Cloud-binaries (`lite`-editie)

Een `full`-editie bundelt alle binaries en heeft nooit het netwerk nodig. De `lite`-editie laat
de twee grootste weg, `rclone` en `restic`, en haalt ze op aanvraag op de eerste keer dat je een
cloud- of snapshot-actie uitvoert. `cloud-status` meldt of ze al aanwezig zijn, of deze editie ze
kan ophalen, en de downloadgrootte in bytes. `cloud-fetch` draait **losgekoppeld** (poll
`progress` met zijn `opid`): het downloadt de per-architectuur `rclone`+`restic`-addon, verifieert
die tegen de in de module gebakken SHA-256, en installeert die in de runtime-cache. De
voortgangsfasen zijn `downloading`, `verifying` en `installing`, de eindcode is `ERR_NONE` bij
succes, of `ERR_FETCH` (download mislukt) / `ERR_FETCH_VERIFY` (checksum komt niet overeen,
weggegooid) bij mislukking. Op een `full`-editie is het overbodig. Een `backup`/`restore` naar een
cloud- of snapshot-bestemming op de `lite`-editie mislukt, voordat de binaries aanwezig zijn, met
`ERR_CLOUD_FETCHABLE`, de client zou moeten aanbieden om `cloud-fetch` uit te voeren, en het dan
opnieuw proberen.

### Speciale back-upcategorieën

`special-categories` meldt welke systeembrede categorieën een apparaat heeft, `special-backup`
legt die vast die je in `categories` doorgeeft en `special-restore` past ze opnieuw toe. De
categorieën zijn:

| Categorie | Wat het is | Herstelsemantiek |
|-----------|-----------|------------------|
| `messages` | SMS/MMS | provider vervangen (wissen + uitpakken) |
| `rcs` | RCS-chat (Google Messages, `bugle_db`), ook portabel geëxporteerd naar `rcs.json` | app-gegevens vervangen (wissen + uitpakken), zelfde apparaat |
| `contacts` | contacten en belgeschiedenis | provider vervangen (wissen + uitpakken) |
| `wifi` | opgeslagen Wi-Fi-netwerken | provider vervangen (wissen + uitpakken) |
| `bluetooth` | Bluetooth-koppelingen | provider vervangen (wissen + uitpakken) |
| `calendar` | de agenda-provider (`com.android.providers.calendar`, app + gegevens), ook overdraagbaar geëxporteerd naar `calendar.json` | provider vervangen (wissen + uitpakken) |
| `wallpaper` | start- en vergrendelscherm-achtergrond plus `wallpaper_info.xml`, ruw (binair) opgeslagen | bestanden vervangen |
| `dns` | de private DNS-modus en -specificatie, gelezen uit settings | idempotente `settings put` |
| `system_settings` | de volledige system/global/secure settings-dump | **opt-in**, idempotente `settings put`, overschrijft apparaatinstellingen |

**`system_settings` is strikt opt-in en destructief bij herstel.** Net als `ssaid` overschrijft het
bij herstel apparaatbrede instellingen, dus het is afgeschermd achter expliciete
gebruikerstoestemming en wordt naar het auditspoor geschreven. De categorie opsommen is niet genoeg:
de aanroep moet ook `"system_settings": true` bevatten, bij back-up en bij herstel, anders wordt ze
overgeslagen. Selecteer ze nooit standaard, alleen op een direct, bewust gebruikersverzoek.
Wat bij het apparaat zelf hoort, wordt nooit geschreven: de ID's, USB-foutopsporing, de appverificatie en de status van de eerste installatie.

### Zelfstandige pad-back-up

`path-backup` / `path-restore` maken een back-up van en herstellen **elk absoluut pad**: een
map of een enkel bestand, op gedeelde opslag of onder `/data`, buiten het per-app-model. Het
archief wordt geschreven als `tar.zst` plus een `manifest.json` in VDBackups eigen formaat
(SHA-256-verzegeld, met een RECOVERY-kit bij versleuteling) onder `.paths/` in de back-upmap.

```json
// path-backup
{ "path": "/sdcard/DCIM/Camera", "compression": "zstd:10",
  "encrypt_data": true, "password": "..." }
// path-restore
{ "ref": "<.paths ref>", "confirm": true, "password": "..." }
```

- Het bronpad moet **absoluut** zijn en onder een van de toegestane roots liggen:
  `/storage/emulated`, `/data/media`, `/sdcard`, `/data`, of een aangekoppelde SD-kaart of
  USB-station (`/storage/<id>`, `/mnt/media_rw/<id>`). Een pad dat niet bestaat mislukt met
  `ERR_NO_PATH`, een pad buiten de toegestane roots, of een dat `..` bevat, mislukt met
  `ERR_BAD_PATH`.
- `path-restore` schrijft terug naar de oorspronkelijke locatie, dus het is destructief en
  vereist `"confirm": true`, een zware-frictie-afscherming, zoals `special-restore`. Een `ref`
  die geen geldige pad-back-up is mislukt met `ERR_BAD_REF`.
- **Versleuteling** staat aan wanneer `encrypt_data` true is, in de aanroep of in de config, of
  wanneer de aanroep alleen een `password` meestuurt. De wachtwoordzin is `password`, of de
  opgeslagen standaardwachtwoordzin. Is geen van beide beschikbaar, dan mislukt de back-up met
  `ERR_CRYPTO_PASS`, hij wordt nooit in platte tekst geschreven.
- Beide draaien **losgekoppeld**, pol `progress` met de teruggegeven `opid`.

### /data/adb-bestandssysteem-back-up

`adb-backup` / `adb-restore` maken een back-up van en herstellen de root-omgeving onder /data/adb
(modules, hun data en configuraties), aangestuurd door een luie boomkiezer (`adb-list` één laag per
keer, `adb-du` voor de grootte van een map op aanvraag).

- Volledig of selectief aan beide kanten: laat `paths` weg voor alles, of geef de gekozen sub-paden
  (relatief aan /data/adb), het herstel neemt dezelfde `paths`.
- **Per-bestand-trouw:** het archief behoudt de SELinux-context, eigenaar en xattrs van elk bestand, en
  het herstel vertrouwt daarop, het past NOOIT een algemene `chcon` toe, die de heterogene contexten
  van /data/adb zou platslaan en root zou breken. `adb-restore` extraheert OVER de live boom, het wist
  die nooit.
- **Omkeerbaar:** voordat het iets overschrijft, maakt `adb-restore` een rollback-momentopname van
  precies de paden die het zal overschrijven (met dezelfde per-bestand-trouw) naar `.adb_rollback/`
  buiten /data/adb, nooit automatisch verwijderd, zodat het herstel ongedaan kan worden gemaakt, en als
  die momentopname niet gemaakt kan worden breekt het af in plaats van onherstelbaar te overschrijven.
  Als de back-up versleuteld is, wordt de rollback-snapshot met dezelfde wachtwoordzin versleuteld.
- Zelfreferentie: de eigen uitvoer van de back-up en de staging van de module worden uitgesloten, zodat
  een back-up nooit zichzelf bevat.
- `adb-index` geeft de opgeslagen bestandslijst van een back-up terug zodat een herstel zijn boom kan
  tonen, de UI-selectie wordt volledig uitgedrukt via `paths` (een volledig aangevinkte map is één pad,
  een deels aangevinkte daalt af naar zijn aangevinkte kinderen, dus er is geen exclude-lijst nodig).
- `adb-restore` vereist `"confirm": true` (zware-frictie-afscherming), beide draaien losgekoppeld, pol `progress`.

### `keystore-*` (KeyStore-kluis)

Apps bewaren geheimen (logins, tokens) achter Android KeyStore-sleutels die buiten de datamap van de
app leven. Een versleutelde Volledige back-up en een Momentopname nemen de sleutels en de accounts
van de app mee (itemtype `login`, uit te schakelen met de configsleutel `app_logins=false`), en een
herstel zet ze terug en probeert elke sleutel. De kluis is voor het hele apparaat: op een
software-backend (TEESimulator, OhMyKeymint, TrickyStore) maakt `keystore-backup` een momentopname
van `/data/misc/keystore` + de crypto van de actieve backend als een geheel en zet
`keystore-restore` ze terug op DEZELFDE backend.

- **Altijd versleuteld:** de kluis is ruw sleutelmateriaal, dus `keystore-backup` weigert zonder een
  wachtwoordzin en versleutelt met age.
- **Backend-poort:** `keystore-restore` weigert met `ERR_KS_BACKEND_MISMATCH` wanneer de huidige backend
  (zie `keystore-info`) verschilt van die vastgelegd op het moment van de back-up, omdat de sleutels niet
  zouden ontcijferen onder een andere KeyMint-root.
- **Schermvergrendeling:** de keystore bevat ook de sleutel achter de schermvergrendeling. De
  volledige wissel gebeurt alleen als die sleutel in de kluis en op het apparaat dezelfde is, wat
  bij de aanroep en opnieuw bij het opstarten wordt gecontroleerd.
- **Omkeerbaar + bij opstart toegepast:** voordat er iets verandert maakt het een momentopname van de huidige
  keystore naar `.keystore_rollback/` (nooit automatisch verwijderd), controleert dat de klaargezette db opent
  (`PRAGMA integrity_check`), en wapent een wissel die `post-fs-data.sh` bij de volgende opstart toepast
  VOORDAT keystore2 de db opent (hem live overschrijven zou hem beschadigen). De operatie eindigt met
  `WARN_KS_REBOOT`. Herstart om toe te passen.
  Als de back-up versleuteld is, wordt de rollback-snapshot met dezelfde wachtwoordzin versleuteld.
- **Proactieve veiligheidskopieën:** `keystore-safeguard` (bij het opstarten uitgevoerd door
  `service.sh`, uit te schakelen via config `keystore_safeguard=false`) bewaart een lokale,
  alleen-root, keep-last-N bekend-goede momentopname, ontdubbeld per sha, zodat een fout gemaakt
  BUITEN VDBackup (een backend-wissel) ongedaan te maken is via `keystore-safeguard-restore` zonder
  eerst een handmatige kluis-back-up te hebben gemaakt. Zelfde doctrine als de
  `.bak`-veiligheidskopieën van `ssaid`/`packages.xml`, die `xml_edit` al schrijft vóór elke
  systeem-XML-bewerking.

### `update-check`

`update-check` meldt of er een nieuwere versie van de module is gepubliceerd, zodat een agent (of de
WebUI) die kan tonen. Het is een **leeswerkwoord dat meteen terugkeert**: het is **niet**
losgekoppeld, dus er is geen `opid` om te pollen. De WebUI roept het aan via **Controleren op
updates** en vanzelf bij het openen, hooguit eens per uur. Het haalt het gepubliceerde
update-manifest van de module op (de `updateJson`-URL uit `module.prop`) met de meegeleverde `curl`,
of met `rclone` wanneer dat mislukt, via een root-zijdig HTTP-verzoek, dit draait buiten de WebView
en valt dus niet onder de CSP van de WebUI, en vergelijkt de gepubliceerde `versionCode` met de
geïnstalleerde. Het enige argument is een optionele `timeout` in seconden (standaard 20).

Bij succes geeft het terug:

| Veld | Type | Betekenis |
|------|------|-----------|
| `ok` | bool | `true` |
| `current_version` | string | de geïnstalleerde versionName |
| `current_code` | int | de geïnstalleerde versionCode |
| `latest_version` | string | de gepubliceerde versionName |
| `latest_code` | int | de gepubliceerde versionCode |
| `update_available` | bool | `true` wanneer `latest_code` groter is dan `current_code` |
| `zipUrl` | string | de URL van de gepubliceerde zip |
| `changelog` | string | de URL van de gepubliceerde changelog |
| `notes` | string | de release-notes |

Als er geen `updateJson`-URL is, het netwerkverzoek mislukt, of het manifest niet geparseerd kan
worden, geeft het `{"ok":false,"code":"ERR_UPDATE_CHECK"}` terug.

`update-check` **meldt** alleen de beschikbaarheid en de release-notes. De update zelf wordt
uitgevoerd door de eigen updater van de module (het tabblad **Updates**) of door je root-manager
(KernelSU / APatch / Magisk) via de `updateJson` van de module, nooit door dit werkwoord.

## Veiligheidsrails die je agent moet respecteren

- **`ssaid` is strikt opt-in (standaard uit).** Het maakt een back-up van / herstelt de
  ANDROID_ID van het apparaat door een systeembestand te herschrijven, een herstel wordt pas
  na een herstart toegepast, en het vorige bestand wordt altijd eerst opgeslagen voor rollback.
  Stuur `"ssaid": true` alleen op een directe, bewuste gebruikersaanvraag, nooit standaard.
- **Muterende acties (restore, delete, import) zijn destructief** en worden vastgelegd in een
  lokaal auditspoor (`logs/audit.jsonl`). Restore is getrouw (wissen-dan-uitpakken), dus het
  zet de app terug naar de exacte staat van de back-up. Bevestig de intentie voordat je ze aanroept.
- **`system_settings` is opt-in en destructief, net als `ssaid`.** Het herstellen ervan
  overschrijft apparaatbrede instellingen, dus stuur het alleen op een direct gebruikersverzoek,
  het is afgeschermd door expliciete toestemming en vastgelegd in het auditspoor.
- **Herstel is idempotent.** Ruwe provider-herstelbewerkingen (messages/contacts/wifi/bluetooth/
  calendar) **vervangen** in plaats van samen te voegen, de provider-gegevens worden gewist en
  het archief wordt eroverheen uitgepakt, zodat het opnieuw herstellen van dezelfde back-up geen
  rijen kan dupliceren. `dns` en `system_settings` worden opnieuw toegepast met idempotente
  `settings put`.
- **Het uitpakken van archieven is beschermd tegen path traversal.** Herstel draait als root, dus
  elk archief (restore, import, special-restore, path-restore) wordt gecontroleerd voordat het wordt
  uitgepakt en voordat de gegevens die het vervangt worden gewist: een archief waarvan de leden
  absolute paden gebruiken of `..` bevatten wordt geweigerd met `ERR_UNSAFE_ARCHIVE`. Een
  gemanipuleerd archief kan nooit ontsnappen aan zijn doelmap.
- **Verzwak nooit** het behoud (SELinux/uid/gid/modi/xattr) of de APK-regel (APK's worden
  altijd gecomprimeerd, nooit versleuteld tenzij `encrypt_apk` is ingesteld).
- Behandel de JSON-uitvoer als de bron van waarheid, controleer `ok`/`code`, pol `progress` en
  toon `ERR_*`-codes in plaats van te gokken.

Zie [ARCHITECTURE.md](ARCHITECTURE.md) en
[FILE-STRUCTURE.md](FILE-STRUCTURE.md) voor de interne werking.

<!-- doc-footer -->

---

> _Deze documentatie is gegenereerd met Claude (Anthropic) en wordt onderhouden door VD171. Correcties en verbeteringen zijn welkom, zie [CONTRIBUTING.md](CONTRIBUTING.md)._
