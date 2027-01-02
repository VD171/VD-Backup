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

> **Languages:** [English](../AI-AGENTS.md) · [العربية](../ar/AI-AGENTS.md) · [Čeština](../cs/AI-AGENTS.md) · [Deutsch](../de/AI-AGENTS.md) · [Español](../es/AI-AGENTS.md) · [فارسی](../fa/AI-AGENTS.md) · [Français](../fr/AI-AGENTS.md) · [हिन्दी](../hi/AI-AGENTS.md) · [Bahasa Indonesia](../id/AI-AGENTS.md) · [Italiano](../it/AI-AGENTS.md) · [日本語](../ja/AI-AGENTS.md) · [한국어](../ko/AI-AGENTS.md) · [Nederlands](../nl/AI-AGENTS.md) · [Polski](../pl/AI-AGENTS.md) · [Português](../pt/AI-AGENTS.md) · [Русский](../ru/AI-AGENTS.md) · Svenska · [ไทย](../th/AI-AGENTS.md) · [Türkçe](../tr/AI-AGENTS.md) · [Українська](../uk/AI-AGENTS.md) · [Tiếng Việt](../vi/AI-AGENTS.md) · [中文](../zh/AI-AGENTS.md)

---

# Styra VDBackup från en AI-agent

VDBackup är byggt så att en AI-assistent eller agent kan administrera **varje** innehåll och
åtgärd i modulen utan gränssnitt, på samma sätt som en person gör via WebUI. WebUI
är bara en klient till ett litet JSON-API, din agent är en annan. Använd API:et,
skrapa inte WebUI.

## Kontraktet

Allt går genom en enda ingångspunkt, körd som root på enheten:

```
sh /data/adb/modules/vdbackup/scripts/helper.sh <verb> <base64(JSON-args)>
```

- Argumenten är ett enda JSON-objekt, **base64-kodat**, skickat som en argv-token.
- Kommandot skriver **ett JSON-objekt** till stdout: `{"ok":true,...}` eller
  `{"ok":false,"code":"ERR_...","message":"..."}`. Tolka det, skrapa aldrig text.
- Långa operationer (`backup`, `restore`, `import` och alla andra verb som enligt tabellen nedan
  returnerar `{ok,opid}`) svarar `{"ok":true,"opid":"..."}` omedelbart och körs **frikopplat** (de
  överlever att anroparen/WebUI försvinner). Polla deras förlopp, de är inte klara när anropet
  returnerar.
- `progress` och `cancel` tar **base64 av den råa opid-strängen**, inte ett JSON-objekt.
- En slutförd återställning kan bära ett icke-fatalt `warn` jämte `ok:true`: `WARN_KEYSTORE_SECRETS` (någon KeyStore-nyckel eller något konto för appen kunde inte tas tillbaka, användaren kan behöva logga in igen) eller `WARN_KEYSTORE_BACKEND_CHANGED` (KeyStore/KeyMint-backenden ändrades sedan säkerhetskopian, så dessa hemligheter är med säkerhet förlorade). Lyft fram det, behandla det inte som ett fel. `WARN_ACCESS_NOT_RESTORED` betyder att appen är tillbaka men att Android vägrade ge tillbaka dess åtkomst till aviseringar eller tillgänglighet, så användaren måste slå på den igen.
- Varje operation avslutas med ett resultat. En avbruten avslutas med `done:true`, `ok:false` och
  `ERR_CANCELLED`, och en vars worker dog (dödad av systemet, till exempel) avslutas med
  `ERR_WORKER_DIED`.

En liten hjälpfunktion för ditt skal:

```sh
b64() { printf '%s' "$1" | base64 -w0; }
H=/data/adb/modules/vdbackup/scripts/helper.sh
sh "$H" backup "$(b64 '{"package":"com.example.app","mode":"full"}')"
```

För att styra det från en arbetsstation, kör det över din vanliga root-kanal till enheten
(adb shell som root, eller en SSH-till-root-uppsättning). Modulen levereras med medföljande binärer, så
när den väl är installerad behöver den **inget internet** för lokal backup/återställning, endast moln-
destinationer (`rclone`/`restic`/ssh) kommunicerar med nätverket.

## Verb

| Verb | Args (JSON) | Returnerar |
|------|-------------|---------|
| `ping` | `{}` | `{ok,version,abi,crypto_ok}` (`crypto_ok` = verktygen som lösenfraskryptering behöver finns på plats) |
| `overview` | `{user?}` | `{ok:true,apps,instances,path_backups,jobs,backups_size,free,total}` antal (storlekar i byte): appar med säkerhetskopior, totalt antal säkerhetskopieinstanser, fristående sökvägssäkerhetskopior, schemalagda jobb, total säkerhetskopiestorlek, och ledigt/totalt för säkerhetskopiornas filsystem. Inte frikopplad, returnerar omedelbart, används av WebUI:s startöversikt. |
| `config-get` | `{}` | det råa konfigurationsobjektet, utan `ok`-omslag (`{}` när inget har sparats än) |
| `config-set` | konfigurationsobjektet, eller bara de nycklar som ska ändras | `{ok,saved}` slår samman med den sparade konfigurationen, så nycklar du utelämnar behålls. Listor och mapparna per app `app_items`, `app_tags` och `app_note` ersätts i sin helhet, så skicka dem kompletta: en post du utelämnar tas bort |
| `keygen` | `{}` | `{ok,created,public}` eller `{ok,exists,public}` skapar enhetens `age`-nyckelpar, som bara förseglar listningen av krypterade säkerhetskopior på enheten. Själva säkerhetskopiorna krypteras med en lösenfras, och nyckelparet skapas av sig självt när det först behövs |
| `list-apps` | `{user?}` | `{ok,source,apps:[{package,label,system,versionCode}]}`. När ramverkshjälparen inte är tillgänglig (`source:"shell"`) är varje post bara `{package,base}` |
| `installed-packages` | `{}` | `{ok,packages}` namnen på paket som är installerade för någon Android-användare, i ett enda snabbt anrop. Om en lista inte kan läsas misslyckas hela anropet |
| `icon` | `{package,user?,vc?}` | `{ok,package,icon}` (base64 PNG, cachad per paket+`vc`) |
| `backup` | se nedan | `{ok,opid}` (frikopplat) |
| `restore` | se nedan | `{ok,opid}` (frikopplat) |
| `import` | `{from,ref,password,salt,user}` | `{ok,opid}` (frikopplat) |
| `import-scan` | `{from,path}` | `{ok,from,backups:[...]}` |
| `progress` | base64(opid) | det aktuella `progress-<opid>.json` |
| `cancel` | base64(opid) | `{ok,cancelled}` |
| `list-ops` | `{}` | `{ok,ops:[...]}` (återanslut efter återanslutning) |
| `icons` | `{user?,items:[{package,vc}]}` | `{ok,icons:{<package>:<b64>}}` `icon` i batch, paket utan ikon utelämnas |
| `list-backups` | `{package?,user?}` | `{ok,backups:[{ref,package,label,versionName,versionCode,created_at,mode,note,tags,pinned,encrypted,locked,items}]}` (`encrypted` = metadatan är förseglad, `locked` = krypterad och den här enheten kan inte ens läsa listningsstubben, t.ex. en säkerhetskopia från en annan enhet, den återställs ändå med lösenfrasen). En Mirror-post bär även `dest`. `keystore_secrets` och `keystore_backend` anger om appen har KeyStore-hemligheter och på vilken backend |
| `backup-index` | `{user?}` | `{ok,index:{<package>:<versionCode>}}` en snabb karta över nyaste-versionCode-per-paket för märket på fliken Appar och filter, utan kostnaden för ett fullständigt `list-backups`, en mirror (ingen versionCode i katalognamnet) mappas till `0`, vilket UI:t behandlar som säkerhetskopierad, aldrig som en inaktuell version |
| `note-set` | `{ref,note?,tags?}` | `{ok}` anger eller rensar en säkerhetskopias egna namn (`note`) och fria `tags`, lagras i en följefil som följer med säkerhetskopian, sökbar från `list-backups`. `ref` måste ligga i det interna lagret eller på en konfigurerad lokal destination |
| `pin-set` | `{ref,pinned}` | `{ok,pinned}` fäst eller lossa en säkerhetskopia så att kvarhållning (`prune`) aldrig raderar den, en `.pinned`-markör i säkerhetskopians katalog som följer med den vid export/import, samma `ref`-regler som `note-set` |
| `list-users` | `{}` | `{ok,users:[{id,name}]}` enhetens Android-användare (fleranvändare). |
| `list-dirs` | `{path, files?}` | `{ok,path,parent,dirs:[...],files?:[...]}` underkataloger för en sökväg (fil-/mappväljaren), skicka `files:true` för att även lista filerna, för inmatningar som väljer en fil. |
| `make-dir` | `{path, name}` | `{ok,path}` skapar en undermapp i en lagringssökväg (väljarens Ny mapp-åtgärd), begränsad till lagring, avvisar ett namn med snedstreck. |
| `path-list` | `{user?}` | `{ok,backups:[{ref,source,created_at,encryption,compression,encrypted,locked}]}` fristående mapp-/filsäkerhetskopior. |
| `provenance` | `{}` | granskningsmanifest för medföljande binärer (`PROVENANCE.json`). |
| `backup-info` | `{ref,password?}` | `{ok,...}` en säkerhetskopias fullständiga detaljer (version, installationskälla, tillstånd, datum, läge, storlek, objekt, behörighetsantal, enhet, `keystore_secrets`, `keystore_backend`). För en krypterad säkerhetskopia returnerar den `encrypted:true`, `unlocked:false` och endast fälten på stubbnivå. Skicka lösenfrasen som `password` för att läsa de förseglade detaljerna utan att återställa (`unlocked:true`, eller `ERR_CRYPTO_PASS` när den är fel). `keystore_secrets` = appen har hemligheter bakom en Android KeyStore-nyckel som ingen säkerhetskopia kan bära, `keystore_backend` = KeyStore/KeyMint-backendens signatur vid tidpunkten för säkerhetskopieringen |
| `keystore-info` | `{}` | `{ok,backend}` den aktiva KeyStore/KeyMint-backendens signatur (t.ex. `teesim:77+trickystore`, eller `stock`). Att byta backend ogiltigförklarar varje nyckel som präglats under den gamla, så appar med KeyStore-baserade hemligheter (inloggningar) loggas ut, använd detta för att visa användaren vad dessa hemligheter beror på. |
| `backup-icon` | `{ref}` | `{ok,icon}` base64 PNG från manifestet (fungerar när appen är avinstallerad) |
| `backup-icons` | `{refs:[...]}` | `{ok,icons:{<ref>:<b64 or "">}}` `backup-icon` i batch, `""` = ingen ikon, okända refs utelämnas |
| `delete-backup` | `{ref,force?}` | `{ok,deleted}` (ref måste ligga under backup-katalogen). Vägrar med `ERR_BASE_IN_USE` om differentiella säkerhetskopior bygger på den, `force:true` raderar den ändå. |
| `prune` | `{package,user?,keep}` | `{ok,pruned:[...]}` behåller de N senaste av ett paket. Arbetar bara med det interna lagret: säkerhetskopior på en annan lokal destination eller en fjärr gallras aldrig. Fästa säkerhetskopior, och en Full som en Differential fortfarande behöver, behålls alltid |
| `integrity-sweep` | `{user?}` | `{ok,opid}` (frikopplat) kontrollerar på nytt varje lagrad Full- och Differential-säkerhetskopia av appar, samt de särskilda, mapp-, /data/adb- och KeyStore-valv-kopiorna, i det interna lagret och på lokala destinationer. En säkerhetskopia i klartext får sina arkiv omhashade mot de kontrollsummor som registrerades vid skrivtillfället, och sina APK:er, som inte har någon registrerad kontrollsumma, testade för skador. En krypterad (utan lösenfras) kontrolleras för tomma filer, och för saknade dataarkiv när den här enheten gjorde den. Speglar täcks inte. Skrivskyddad, avslutas alltid ok, summan hamnar i `sweep_result.json`, läs den med `sweep-result` |
| `sweep-result` | `{}` | `{ok,result}` den senaste integritetssvepningens summa (`{checked,ok,failed:[{package,backup,problem}]}`), eller `result:null` om ingen har körts |
| `log-read` | `{limit?}` | `{ok,entries:[...]}` revisionslogg, nyast först |
| `log-export` | `{user?}` | `{ok:true,path}` (absolut sökväg till en skriven `.txt` under säkerhetskopiekatalogen) eller `{ok:false,code:"ERR_LOG_EXPORT"}`. Skriver ett bygg-/enhetshuvud, de senaste 200 aktivitetsposterna och de senaste operationsloggarna och förloppsögonblicksbilderna till en enda användarsynlig textfil för en felrapport. Appnamn, destinationer och sökvägar maskeras. Inte frikopplad, returnerar omedelbart. |
| `log-clear` | `{}` | `{ok,cleared}` rensa aktivitetsloggen (`audit.jsonl`), men behåll en enda stämpel som registrerar rensningen och när den skedde, så att rensningen själv är granskningsbar |
| `special-categories` | `{user?}` | `{ok,categories:[{id,available}]}` (messages/rcs/contacts/wifi/bluetooth/calendar/wallpaper/dns/system_settings, den sista även märkt `opt_in`) |
| `special-backup` | `{categories,compression?,encrypt_data?,password?,portable?,system_settings?,dest?,user?}` | `{ok,opid}` systemomfattande säkerhetskopia (frikopplat). `dest` får vara en lokal destination, till exempel ett SD-kort, en molndestination avvisas med `ERR_DEST_INCOMPAT` och en flyttbar volym som inte är monterad med `ERR_DEST_AUTH`. Kategorin `system_settings` kräver också `system_settings:true`, se nedan |
| `special-restore` | `{ref,confirm:true,categories?,password?,system_settings?,user?}` | `{ok,opid}` (kräver omstart, `confirm` skyddar den). Återställer till den användare säkerhetskopian gjordes för, `user` används bara när säkerhetskopian inte anger någon |
| `special-list` | `{user?,dest?}` | `{ok,backups:[{ref,created_at,categories,encrypted,locked}]}` det interna lagret, eller den lokala destination som anges i `dest` |
| `special-import` | `{ref,categories?,password?,user?}` | `{ok,opid}` (frikopplat) SAMMANFOGNING mellan enheter av `sms`/`calls`/`calendar`-följefilerna i en särskild säkerhetskopia (intern eller på en lokal destination) in i de aktiva providrarna via `content insert`, additiv så den kan duplicera rader. En rad vars text bär en radbrytning, eller som providern vägrar ta emot, hoppas över och räknas. `contacts` tar bara in samtalsloggen, kontaktposter och `rcs` stöds inte och rapporteras som sådana, summan per kategori hamnar i `import_result.json`, läs den med `import-result` |
| `import-result` | `{}` | `{ok,result}` summan av den senaste särskilda importen mellan enheter (`{imported:[{category,status,count,skipped}]}`, `status` är `imported`, `locked`, `unsupported` eller `no_calendar`), eller `result:null` om ingen har körts |
| `path-backup` | `{path,compression?,encrypt_data?,password?,dest?,user?}` | `{ok,opid}` säkerhetskopierar valfri absolut sökväg som `tar.zst`+`manifest.json` under `.paths/` (frikopplat). Den krypteras när `encrypt_data` är true eller ett `password` skickas |
| `path-restore` | `{ref,confirm:true,password?}` | `{ok,opid}` återställ en sökvägs-säkerhetskopia till dess ursprungliga plats (`confirm` skyddar den, frikopplat) |
| `adb-list` | `{path?}` | `{ok,path,entries:[{name,type,size,has_children}]}` en lat nivå av /data/adb-trädet (standard `/data/adb`), för väljaren. |
| `adb-du` | `{path}` | `{ok,path,size}` rekursiv byte-storlek för ett /data/adb-delträd, vid behov. |
| `adb-backup` | `{paths?,exclude?,compression?,encrypt_data?,password?,dest?}` | `{ok,opid}` säkerhetskopierar /data/adb, helt (utelämna `paths`) eller de valda delsökvägarna, med per-fil SELinux-/ägar-trohet, under `.adb/` (frikopplat) |
| `adb-restore` | `{ref,paths?,confirm:true,password?}` | `{ok,opid}` återställer en /data/adb-säkerhetskopia ÖVER det levande trädet, helt eller valda delsökvägar, med varje fils kontext bevarad (aldrig ett svepande chcon), `confirm` skyddar den (frikopplat) |
| `adb-backups` | `{}` | `{ok,backups:[{ref,created_at,mode,paths,encryption,encrypted,locked}]}` säkerhetskopiorna av /data/adb-filsystemet. |
| `adb-index` | `{ref,password?}` | `{ok,lines:[...]}` en säkerhetskopias lagrade utförliga fillista, för återställningsträdets väljare. En krypterad säkerhetskopia förseglar även den listan, så den kräver `password`. |
| `keystore-backup` | `{password}` | `{ok,opid}` ögonblicksbild av enhetens KeyStore (`/data/misc/keystore`) + det aktiva KeyMint-backendens krypto som en enhet, ALLTID lösenfraskrypterad (rått nyckelmaterial), under `.keystore/` (frikopplat). Återställningsmaterial för enheten så att KeyStore-bundna appinloggningar kan överleva en rensning. |
| `keystore-restore` | `{ref,confirm:true,password}` | `{ok,opid}` återställ ett valv. Avvisar `ERR_KS_BACKEND_MISMATCH` om backenden ändrades (nycklarna skulle inte dekrypteras), tar en ögonblicksbild av nuvarande keystore för återställning, och tillämpar bytet vid NÄSTA omstart (post-fs-data, innan keystore2 öppnar databasen). Avslutas med `WARN_KS_REBOOT`. Med ett annat skärmlås eller en annan installation läggs bara de installerade apparnas nycklar tillbaka, live, och det avslutas med `WARN_KS_APPS`, eller `ERR_KS_OTHER_LOCK` när valvet inte kan skilja apparna åt. `confirm` spärrar det (frikopplat). |
| `keystore-backups` | `{}` | `{ok,backend,backups:[{ref,created_at,keystore_backend,sha256}]}` de lokala valvsäkerhetskopiorna + backenden som körs nu. |
| `keystore-safeguard` | `{}` | `{ok,saved\|skipped}` skapa en proaktiv, lokal, endast-root, behåll-senaste-N känt-god ögonblicksbild av keystore (+ backendkrypto), deduplicerad per sha. Körs vid start av `service.sh`, välj bort via config `keystore_safeguard=false`, djup via `keystore_safeguard_keep` (standard 3). |
| `keystore-safeguards` | `{}` | `{ok,backend,safeguards:[{ref,ts,backend,size}]}` de proaktiva skyddskopiorna (nyaste först). |
| `keystore-safeguard-restore` | `{ref,confirm:true}` | `{ok,opid}` återställ en skyddskopia (samma backendspärr + återställning + omstartstillämpning som `keystore-restore`). Avslutas med `WARN_KS_REBOOT` (frikopplat). |
| `keystore-app-check` | `{package,user?}` | `{ok,keystore}` skrivskyddad förkontroll: om en installerad app behåller KeyStore-baserade hemligheter (en `shared_prefs`-markör eller en `keystore2`-nyckel för dess uid), så att säkerhetskopieringsdialogen kan varna före säkerhetskopieringen, inte bara i säkerhetskopians detaljer efteråt. |
| `sysmount-status` | `{}` | `{ok,nomount,nm,ksu,live_capable,metamodule}` (`metamodule` = den aktiva monteringsmetamodulen, tomt när ingen hittades) |
| `sysmount-add` / `sysmount-del` / `sysmount-list` | `{package,priv?,force?}` | montera en installerad app som en systemapp (systemless undermodul, live via NoMount annars nästa uppstart), `priv:true` serverar den från `/system/priv-app` och skriver dess privapp-permissions-tillåtlista automatiskt. `sysmount-add` returnerar `{ok,package,location,live,reboot_needed,install_source,install_source_opid,privapp_perms,hide_hint}` och rensar även appens registrerade installationskälla. Returnerar `ERR_SYSMOUNT_BUSY` medan en annan monteringsändring körs, och `ERR_ALREADY_MOUNTED` (med `by` och `sub`) när paketet redan är monterat i den delade behållaren, skicka `force:true` för att ersätta det. `sysmount-del` tar bort en montering och, när det var den sista, självförstör den tomma monteringsbehållaren (`container_removed:true`) (`sysmount-list`: `{ok,mounts:[{package,sub}]}`) |
| `sysmount-verify` | `{package?}` | `{ok,verifies:[{package,sub,ctx_ok,mounted_system,reboot_pending,healthy}]}` hälsa för varje montering (alla, eller en): `ctx_ok` är SELinux-etiketten `system_file` som PMS behöver, `mounted_system` är om PMS redan serverar den från `/system`, `reboot_pending` är väntan på en omstart. Installationskällan (avslöjaren) kontrolleras av `install-source-status` |
| `sysmount-gc` | `{}` | `{ok,container_removed}` självläkning: ta bort monteringscontainern om inga monteringar återstår (t.ex. om användaren tog bort de monterade apparna för hand). Körs vid uppstart och är anropbar från UI:t |
| `hma-status` | `{packages:[...]}` | `{ok,hma_installed,config,results:[{package,hidden}]}` skrivskyddad: är de angivna paketen konfigurerade att döljas i HMA-OSS? Ett paket är `hidden` om det finns i en svartlistmalls `appList` eller någon per-mål `extraAppList` i den live konfigurationen. Ändrar aldrig HMA-OSS (döljandet förblir användarens jobb), används för att verifiera och tjata, inte för att agera |
| `sysmount-migrate` | `{}` | `{ok,migrated}` en gång, idempotent: flytta monteringar från den äldre per-verktygsmodulen till den delade flottmodulen `vdsysmount` (båda VD-modulerna monterar här). NoMount-övergångar sker live, en overlay-metamodul tar nästa omstart (den gamla modulen märks för borttagning). Körs vid uppstart |
| `sysmount-apk` | `{apk,splits?,priv?,package?,force?}` | montera en sidladdad APK-fil direkt som en systemapp utan att installera den först (`splits` är en array av split-APK-sökvägar som monteras bredvid basen, `force:true` ersätter en befintlig montering, annars returnerar den `ERR_ALREADY_MOUNTED` med `by` och `sub`) (ingen pm-install, ingen /data-post), en ny montering registrerar ingen installationskälla, så den ser inbyggd ut, `priv:true` serverar den från `/system/priv-app` men auto-genererar INTE en privapp-permissions-tillåtlista (paketet installeras inte först), monteringsmappen namnges av `package` när det anges, annars APK-basnamnet. Returnerar `{ok,folder,location,live,reboot_needed,privapp_autogen,hide_hint}`, `hide_hint` ber UI:t att föreslå att dölja den nya systemappen med HMA-OSS och dess monteringssökväg med SUSFS |
| `install-source-status` | `{package}` | `{ok,installer,initiating,originating,package_source,system,system_mounted,is_tell}` en apps live installationskälla och om den är en avslöjare (en systemapp som fortfarande bär en butiksinstallerare), skrivskyddad, samma för varje användare |
| `install-source` | `{package,mode:"clear"\|"store",installer?}` | `{ok,opid}` ställ in eller rensa en installerad apps registrerade installationskälla (detached). `clear` får den att se ut som en systemapp, `store` ställer in installeraren och det initierande paketet till Play Store. Paketdatabasen säkerhetskopieras först, tillämpas efter en omstart |
| `verifier-health` | `{}` | `{ok,package_verifier_enable,user_consent,adb_installs,is_tell}` skrivskyddad rapport om verifierarens inställningar vid installationstillfället, `is_tell` är true när den äldre `package_verifier_enable`-ratten finns och inte är `1` (en trohetsavslöjare som ett äldre bygge kunde lämna), kan rensas till det stock-frånvarande tillståndet |
| `verifier-clean` | `{}` | `{ok,cleaned}` endast användarutlöst (aldrig automatiskt): radera den kvarvarande äldre `package_verifier_enable`-inställningen så att den återgår till stock-frånvarande, de moderna rattarna lämnas orörda |
| `companion-status` / `companion-install` | `{}` | status för Google Drive-följeslagaren `{ok,installed,bundled,versionCode}` / installation på begäran `{ok,installed,hma}` |
| `telegram-check` | `{}` | `{ok,is_auth}` status för Telegram-sessionen, plus kontot och kanalen när du är inloggad. `is_auth:true` betyder inloggad, enbart `ok:true` gör det inte |
| `telegram-send-code` / `telegram-sign-in` | `{phone}` / `{phone,code,password?}` | Telegram-inloggning, `sign-in` returnerar `2FA_REQUIRED` om kontot har 2FA och `password` saknas |
| `telegram-logout` | `{}` | `{ok,loggedout}`, avslutar Telegram-sessionen |
| `telegram-list` | `{}` | `{ok,backups:[{message_id,name,size,date}]}`, säkerhetskopior lagrade i Telegram-kanalen (namnen är `<pkg>__<ts>_<vc>.vdb.tar`) |
| `telegram-pull` | `{message_id,name,user?}` | `{ok,opid}` hämtar en Telegram-kopia till lokal lagring (frikopplat), den återställs sedan via det vanliga `restore`-flödet |
| `telegram-delete` | `{message_id}` | `{ok,deleted:[...]}` tar bort en säkerhetskopia från Telegram-kanalen via `message_id` (batch: kommaseparerat) |
| `rclone-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,rref,package,tsvc,kind?,name?}]}`, Full-säkerhetskopior som lagras enbart på fjärrplats på en rclone-destination (`dest` är destinations-id, `rref` är `<pkg>/<ts_vc>`). En Mirror där har `mode:"mirror"`, sin `user` och paketet som `rref`. En destination utan säkerhetskopior än returnerar en tom lista, en som misslyckas returnerar `ERR_DEST_UNREACH`, `ERR_DEST_TIMEOUT`, `ERR_DEST_AUTH` (inloggningen nekades), `ERR_DEST_DENIED` eller `ERR_DEST_PATH`. `timeout` anges i sekunder (standard 30) |
| `rclone-pull` | `{dest,rref,user?}` | `{ok,opid}` hämtar en rclone-säkerhetskopia som lagras enbart på fjärrplats till lokal lagring (frikopplat), den återställs sedan via det vanliga `restore`-flödet |
| `rclone-delete` | `{dest,rref}` | `{ok,deleted}` tar bort en säkerhetskopia från en rclone-fjärrplats, `rref` måste vara exakt `<pkg>/<ts_vc>`. För att ta bort en Mirror, skicka `{dest,rref:"<pkg>",mode:"mirror",user?}` |
| `snapshot-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,snapshot,sid,package,tsvc,host,user,size}]}` restic-ögonblicksbilder som det här verktyget skapat på en restic-destination (`dest` är destinations-id, `snapshot` är restics korta id, `package` kommer från ögonblicksbildens tagg per paket). WebUI slår samman dessa med rclone- och Drive-listorna |
| `gdrive-list` | `{dest}` | `{ok,dest,backups:[{dest,rref,package,tsvc,folder}]}` Full-säkerhetskopior lagrade på en Google Drive-destination (via följeslagarappen), `rref` är `<pkg>/<ts_vc>` och `folder` är Drive-mappens id som `gdrive-pull`/`gdrive-delete` tar, eller `{ok:false,code:"ERR_DRIVE"}` |
| `gdrive-pull` | `{dest,rref,folder,user?}` | `{ok,opid}` (frikopplat) laddar ner en säkerhetskopia som bara finns på Drive till lokal lagring (`rref` är `<pkg>/<ts_vc>`, `folder` är Drive-mappens id från `gdrive-list`), den återställs sedan via det vanliga `restore`-flödet |
| `gdrive-delete` | `{dest,folder}` | `{ok,deleted}` tar bort en säkerhetskopia från en Google Drive-destination via dess Drive-`folder`-id |
| `dests-list` / `dest-add` / `dest-test` / `dest-del` | `{}` / `{id,type,...}` / `{id,timeout?}` / `{id,force?}` | destinationshantering. `type` är `local` (`path`), `rclone` (`remote`, `path?`), `restic` (`repo`, `password`), `gdrive` (`path?`) eller `telegram` (`path?` = kanalens namn eller id). `dests-list` returnerar `{ok,dests:[...]}`, `dest-add` returnerar `{ok,saved,removable}` (`removable:true` = ett okrypterat SD-kort eller USB-minne), `dest-test` returnerar `{ok,reachable}`, och `dest-del` vägrar ta bort en lokal destination som fortfarande innehåller app-säkerhetskopior med `ERR_DEST_HAS_BACKUPS` om inte `force:true` anges |
| `remote-add` / `remote-list` / `remote-del` | `{name,backend,params:{...}}` | hantering av rclone-fjärrplatser (skapar `rclone.conf`-posten som en `type:"rclone"`-destination pekar på), `backend` kan vara vilken rclone-backend som helst, ingen vitlista (`{ok,name,backend}` / `{ok,remotes:[{name,type}]}` / `{ok,deleted}`) |
| `remote-authorize` | `{backend,client_id?,client_secret?}` | `{ok:true,url}` (motorn har redan öppnat telefonens webbläsare på den samtyckes-URL:en via en Android VIEW-intent) eller `{ok:false,code:"ERR_AUTHORIZE"}`. Kör `rclone authorize <backend>` på en lokal callback-server (`127.0.0.1:53682`) för OAuth på enheten. |
| `remote-authorize-poll` | `{}` | `{ok:true,done:false,url}` medan den väntar, `{ok:true,done:true,token}` när användaren har samtyckt (`token` att skicka till `remote-add`), eller `{ok:false,code:"ERR_AUTHORIZE"}`. |
| `remote-authorize-cancel` | `{}` | `{ok:true,cancelled:true}`, stoppar en väntande auktorisering. |
| `cloud-status` | `{}` | `{ok,rclone,restic,fetchable,size}` (om binärerna `rclone`/`restic` finns, om denna `lite`-utgåva kan hämta dem, nedladdningsstorlek i byte) |
| `cloud-fetch` | `{}` | `{ok,opid}` (frikopplat) hämtar+verifierar+installerar `rclone`/`restic`-tillägget i en `lite`-utgåva |
| `schedule-set` / `schedule-list` / `schedule-delete` | se nedan | schemalagda jobb (en säkerhetskopiering eller en återställning, mot en app, en uppsättning, eller alla appar) (`{ok,job}` / `{ok,jobs:[...]}` / `{ok,deleted}`) |
| `scheduler-tick` | `{}` | `{ok,now,checked,ran,auto}` kör förfallna jobb + tillämpar kvarhållning + auto-backup-observatören (boot-hjärtslaget anropar detta). Returnerar `{ok,skipped:"ce_locked"}` före den första upplåsningen |
| `update-check` | `{timeout?}` | `{ok,current_version,current_code,latest_version,latest_code,update_available,zipUrl,changelog,notes}` (inte frikopplat, returnerar direkt, `ERR_UPDATE_CHECK` vid fel, se nedan) |
| `backup-batch` | `{packages:[...], ...backup args}` | `{ok,opid}` (detached) säkerhetskopierar många appar i en frånkopplad op, förloppet bär `n`/`of`. Ett fel per app stoppar inte satsen. |
| `restore-batch` | `{refs:[...],batch_password?,ssaid_pkgs?, ...restore args}` | `{ok,opid}` (frikopplat) återställer många säkerhetskopior i en frikopplad op, förloppet bär `n`/`of`. Ett fel per app stoppar inte batchen. `batch_password` provas på appar vars sparade lösenfras inte fungerar, `ssaid_pkgs` listar de enda appar vars SSAID återställs. |
| `list-volumes` | `{}` | `{ok,volumes:[{path,removable,id?}]}` lagringsvolymer för mappväljaren: internt plus flyttbart SD-kort / USB. |
| `config-export` | `{password,dest?}` | `{ok,opid}` (frikopplat) exporterar konfig, jobb, destinationer, inloggningsuppgifter och nycklar till en enda lösenfraskrypterad fil under `.export/` i säkerhetskopiekatalogen, eller på den lokala destination som anges i `dest` (en molndestination avvisas). Telegram-inloggningen ingår inte. |
| `config-import` | `{ref,password}` | `{ok,opid}` (frikopplat) slår samman en exporterad konfigfil med den här enheten. Poster med samma namn ersätts av de importerade, allt annat behålls. Enhetens egen krypteringsnyckel finns kvar, och den importerade läggs till. |
| `config-exports` | `{dest?}` | `{ok,exports:[{ref,name,size}]}` listar de krypterade konfigfiler som är tillgängliga att importera. |
| `wipe-credentials` | `{}` | `{ok,wiped}` tar bort varje sparad inloggning: destinationslösenord, standardlösenfraser, rclone-fjärrarna, Telegram-sessionen och enhetens krypteringsnyckel. Destinationer, jobb och säkerhetskopior blir kvar. |
| `reset-data` | `{config?,backups?}` | `{ok,reset}` börjar om från början och kan inte ångras (WebUI ber om en uttrycklig bekräftelse). Det raderar endast modulens eget tillstånd, dess inloggningsuppgifter och lokala säkerhetskopiemappar. Det rör aldrig det som lagras i en molnfjärr. `backups:true` raderar de lokala säkerhetskopiemapparna. `config:true` raderar modulens konfig, destinationer, jobb, nycklar och inloggningsuppgifter, inklusive rclone-inloggningarna och Telegram-sessionen som lagras på den här enheten. `reset` namnger vad som rensades |
| `pass-set-global` | `{password}` | `{ok,set}` lagra (eller, med ett tomt `password`, rensa) den globala standardlösenfrasen för säkerhetskopiering, endast-root och endast-skrivning, värdet returneras aldrig, `set` talar om huruvida en nu är lagrad |
| `pass-set-app` | `{package,password}` | `{ok,set}` lagra eller rensa en standardlösenfras per app (tomt `password` rensar), används för det paketet när ingen uttrycklig lösenfras anges |
| `pass-status` | `{package?}` | `{ok,global,app}` huruvida en global standardlösenfras är lagrad och, när `package` anges, huruvida den appen har en egen, endast booleska värden, aldrig lösenfrasen själv |
| `log-prune` | `{}` | `{ok,pruned}` beskär sedan länge avslutade op-loggar, begränsar granskningsspåret och rensar inaktuella ikoner (starttjänsten anropar detta). |
| `sanitize` | `{}` | `{ok,sanitized}` återställer synligheten (0755) för säkerhetskopiemappar för varje Android-användare, så att en filhanterare kan öppna mappar som en rå root-kopia eller en säkerhetskopia före v1.03.2 lämnade åtkomliga endast för ägaren, och håller mapparna borta från gallerier. |
| `boot-sweep` | `{}` | `{ok,reaped}` rensar rester från en backup som avbröts eller tvångsavslutades (startservicen anropar detta), en backup som misslyckas eller avbryts rensas redan av sin egen worker. |
| `sysrestore-sweep` / `keystore-vault-apply` | inga | boot-hooks, inte avsedda att anropas av en agent: den första tillämpar data från en väntande återställning-som-system, den andra byter in ett KeyStore-valv som förberetts av `keystore-restore` |

> Monteringar av systemappar bor i den delade flottmodulen `/data/adb/modules/vdsysmount` (en
> neutral nyttolastmodul som sås byte-identiskt av vilken VD-modul som än monterar först). Varje
> monterings härkomst hålls under `vdsysmount/.vdmeta/<sub>/<pkg>` (utanför det överlagrade
> `system/`-trädet), och modulen självförstörs så snart ingen montering återstår, från endera
> verktyget.

### `progress`-fält

Att polla `progress` returnerar den aktuella `progress-<opid>.json` för operationen. Detta är
**basfälten** (`item` utgår när operationen är klar):

| Fält | Typ | Betydelse |
|------|-----|-----------|
| `opid` | string | operationens id |
| `percent` | int | slutförande 0-100 |
| `phase` | string | etikett för aktuell fas |
| `item` | string | objekttypen som bearbetas just nu |
| `done` | bool | true vid en avslutande skrivning (finish / dry-run / restore-test) |

En avslutande skrivning lägger till `ok` (bool), `code` (`ERR_NONE` vid framgång) och ibland `warn`.

En pågående operation kan också bära dessa **valfria** live-fält. De saknas eller är tomma när de
är okända, och **utelämnas vid avslutande skrivningar** (en avslutad batch behåller `n` och `of`):

| Fält | Typ | Betydelse |
|------|-----|-----------|
| `rate` | string | överföringshastighet, t.ex. `"4.2 MiB/s"` (tom = okänd) |
| `eta` | string | uppskattad återstående tid, t.ex. `"1m12s"` (tom = okänd) |
| `n` | int | aktuellt objektindex (0 = okänt) |
| `of` | int | totalt antal objekt (0 = okänt) |
| `cur` | string | namn på aktuellt objekt (tom = inget) |

rclone-överföringar fyller `rate`/`eta` (percent-värdet kommer från rclone), lokala
Full-säkerhetskopior fyller `n`/`of`/`cur`, och en batch fyller `eta` med sin egen uppskattning.
Fasetiketter inkluderar kontrollsummeförseglingsfasen **`verified`** och, för molnöverföringar,
**`transfer`** och **`mirror <item>`**.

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
  "password": "...",              // krävs när encrypt_data eller encrypt_apk är true,
                                  // om ingen standardlösenfras är sparad
  "dest": "local",                // local | <destination id>
  "verify": true,                 // hasha om varje arkiv mot manifestet (på som standard för Full)
  "dry_run": false,               // true = rapportera en storleksplan, skriv inget
  "ssaid": false,                 // TILLVAL, se nedan
  "netpolicy": false,             // TILLVAL, appens egen nätverkspolicy
  "manual": false                 // true = enskild interaktiv säkerhetskopia, behåller exakt dessa objekt.
                                  // utelämnad/false låter config.app_items (en objektkarta per app) ersätta
                                  // uppsättningen vid bulk-, automatiska och schemalagda körningar
}
```

Att begära kryptering utan en lösenfras, och utan att någon standardlösenfras är sparad, misslyckas
med `ERR_CRYPTO_PASS`. Inget skrivs i klartext: ett läge som inte kan krypteras avvisar jobbet med
`ERR_MIRROR_ENC` eller `ERR_DIFF_ENC`.

`restore`/`import` tar `{ref}` (en säkerhetskopiekatalog / skanningsreferens). `restore`
accepterar också: `"items"` (en delmängd av säkerhetskopians objekttyper att återställa, utelämna
för alla, en tom lista avvisas med `ERR_RESTORE`), `"test": true` (extrahera till en tillfällig
katalog och verifiera, utan att röra den aktiva appen), `"password"` för en krypterad
säkerhetskopia, `"ssaid"` och `"netpolicy"` (båda tillval), och installationskälle-alternativen
`"spoof_installer"` (standard från config, sätter installeraren till Play Store vid
installationstillfället) och `"deep_spoof": true` (avancerat tillval, förfalskar även det
initierande paketet och paketkällan genom att redigera paketdatabasen, tillämpas efter en
omstart), `"as_system": true` (montera de säkerhetskopierade APK-filerna som en systemapp i
stället för att installera dem, så att appen blir en systemapp vid nästa omstart, när en boot-hook
tillämpar den säkerhetskopierade datan som en data-only-återställning, krypterad data skjuts inte
upp utan återställs för hand efter omstarten), och `"data_only": true` (återställer bara datan
till en app som redan finns, används av den boot-hooken). `sysrestore-sweep` är själva den
boot-hooken (körs från service.sh vid uppstart och tillämpar varje väntande
återställning-som-system så snart appen har ett uid). `import` tar `"from": "neo" | "databackup"`
och, för en krypterad Neo-backup, `"password"`.

En snapshot eller en mirror återställs via destination och paket, utan `ref`: skicka
`{"mode":"snapshot","dest":"<id>","package":"com.example.app","snapshot":"<id>"}` (utelämna
`snapshot` för den senaste av det paketet) eller
`{"mode":"mirror","dest":"<id>","package":"com.example.app"}`, plus `"user"` när det inte är ägaren.
En mirror respekterar också `"items"`. På en delad destination har varje Android-användare en egen
Mirror av appen. `"test": true` gäller en säkerhetskopia med en `ref`, en ögonblicksbild eller
mirror avvisar det med `ERR_INVALID_ARGS`. En återställning kontrollerar allt före sin första
ändring: för lite utrymme ger `ERR_RESTORE_SPACE`, inget av de begärda `items` i säkerhetskopian ger
`ERR_NO_ITEMS`, och i båda fallen är appen orörd.

### `schedule-set`-args

Ett schemajobb väljer **ett** mål och en **åtgärd**:

```json
{
  "id": "nightly-games",
  "action": "backup",             // "backup" (standard) | "restore"
  "package": "com.example.app",   // en app   (ELLER)
  "packages": ["com.a","com.b"],  // en uppsättning appar   (ELLER)
  "all": true,                    // alla användarinstallerade appar, minus listan över uteslutna appar
  "user": 0,                      // en Android-användare att säkerhetskopiera (standard 0, ägaren)
  "users": "all",                 // ELLER flera användare: "all" (alla användare vid körning) | [0, 10]
  "cron": "daily",                // hourly | daily | weekly
  "at": "02:30",                  // HH:MM
  "mode": "full",
  "dest": "local",
  "keep": 5,
  "items": ["apk","data"],
  "require_wifi": false,          // gate: kör bara på Wi-Fi
  "require_charging": false,      // gate: kör bara under laddning
  "min_battery": 0,               // gate: kör bara vid/över denna batterinivå % (0-100)
  "days": [1,2,3,4,5]             // gate: kör bara dessa veckodagar (0=söndag)
}
```

Ange exakt **ett** av `package`, `packages` eller `all` för målet. Ett `backup`-jobb behåller de
vanliga `mode`/`dest`/`keep`/`items` (utelämna `items` för allt). En app med en egen uppsättning i
konfigkartan `app_items` använder den i stället. `keep` gallrar bara det interna lagret, så kopior
som bara finns på en annan lokal destination eller en fjärr gallras inte. Ett `restore`-jobb
(`action: "restore"`) återställer varje målapps **senaste** säkerhetskopia
(eller en uttrycklig `ref`) och **skriver över appens nuvarande data vid varje körning**: det är
avsiktligt och ett tillval, så ställ in det bara på en direkt begäran från användaren.

"Senaste" söks i det interna lagret och på de inställda lokala destinationerna, och bara bland
säkerhetskopior från den användare jobbet gäller. Med kryptering på nekas ett `mirror`-jobb med
`ERR_MIRROR_ENC` om det inte innehåller `encrypt_data: false` och `encrypt_apk: false`, eftersom en
Mirror är okrypterade filer. `schedule-list` märker ett sparat jobb som skulle nekas med `blocked`.

Rikta in dig på **användare** med antingen `user` (ett enda Android-användar-id, standard 0, ägaren) eller `users`: en array av id:n, eller strängen `"all"` för att täcka varje användare som finns vid körning, så att en arbetsprofil som läggs till senare fortfarande säkerhetskopieras. Jobbet kör en säkerhetskopia per användare. Anger du inget av fälten används ägaren (användare 0).

### Schemaläggningsgrindar

Ett schemalagt jobb kan bära **valfria grindvillkor**. När grinden för ett förfallet jobb inte är
uppfylld **hoppas det över och försöks igen vid nästa tick, utan att dess schema flyttas fram**
(dess `last_run` stämplas inte, så det utlöses så snart villkoret är uppfyllt):

| Fält | Typ | Grind |
|------|-----|-------|
| `require_wifi` | bool | kör bara på Wi-Fi |
| `require_charging` | bool | kör bara under laddning |
| `min_battery` | int (0-100) | kör bara vid eller över denna batterinivå |
| `days` | array of int (0-6, 0=söndag) | kör bara dessa veckodagar |

Utöver detta tillämpas alltid en minimal **termisk säkerhetskontroll**: en schemalagd operation
hoppas över medan enheten är kritiskt varm. Varje grindöverhoppning skrivs till granskningsspåret
som `op:"scheduler-gated"` med ett `reason` av `wifi` / `charging` / `battery` / `days` /
`thermal`.

### Batchens tillförlitlighet

En batch (`backup-batch` med `packages`, `restore-batch` med `refs`) kör varje app i sitt eget
subshell, så att en app inte kan förstöra för de andra:

- **`batch_app_timeout`** (konfig, sekunder, standard `1800`, `0` inaktiverar): om en app tar längre tid avslutas dess processträd, den registreras som `ERR_TIMEOUT` och batchen fortsätter, så att en fastnad app aldrig fryser hela körningen.
- **Delresultat**: den avslutande skrivningen innehåller `ok`, `n` av `of`, en `fails`-räkning
  `{code:count}` (t.ex. `{"ERR_NO_SPACE":24}`), `failed` (`[{pkg,code}]`, vilka appar som
  misslyckades och varför), `skipped` (hur många som medvetet utelämnades, till exempel
  root-hanteraren), och `free` (lediga byte i säkerhetskopiornas filsystem). En delvis batch är
  `ERR_BATCH_PARTIAL`, aldrig ett blint fel.
- **Ett nytt försök**: en app som misslyckas av en övergående orsak (en ofullständig skrivning, en
  bruten överföring) provas en gång till innan den räknas som misslyckad.
- **Termisk takt** (konfig `thermal_throttle`, på som standard): mellan appar pausar worker för att svalna när enheten är varm och sänder en `cooling`-förloppsfas, så att en lång körning inte överhettar enheten.
- **Utrymmesuppskattning före körning** (konfig `space_preflight`, på som standard): före en batch
  till en lokal destination summeras de okomprimerade appdata för de valda apparna, om summan
  redan överstiger destinationens lediga utrymme stannar batchen i förväg med `ERR_NO_SPACE` (plus
  ett `need`-fält) i stället för att fylla disken halvvägs. Hoppas över för strömmande fjärrar.

### Mappar, moln och redigering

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

`path-backup` med `paths` gör en säkerhetskopia per mapp, och `keep` gallrar de äldre för var
och en. Ett schema med `kind` `files` eller `adb` tar ingen app, och `files` nekar `/data/adb`
med `ERR_JOB_PATH`. `restore-batch` med `cloud` laddar ned varje objekt, återställer det och
tar bort den nedladdade kopian. Molnlistor visar säkerhetskopior av mappar och av `/data/adb`
med `kind` `path` eller `adb` och tomt `package`. `snapshot-delete` tar hela `sid` från
`snapshot-list` och varnar med `WARN_SNAPSHOT_SPACE` när utrymmet inte kunde frigöras.
`remote-info` returnerar aldrig lösenord, och `edit` ändrar bara de parametrar du skickar.

Med konfigurationsnyckeln `cloud_keep=true` tar `keep` också bort de äldre kopiorna i molnet eller
i arkivet med ögonblicksbilder. Den räknar bara det som den här enheten har skickat, och avslutas
med `WARN_CLOUD_KEEP` när något inte kunde tas bort.

### `remote-add`-args

En molndestination är en `type:"rclone"`-destination som namnger en `rclone`-fjärrplats, skapa
den fjärrplatsen först med `remote-add`. `backend` kan vara **vilken rclone-backend som helst**,
det finns ingen vitlista. `remote-add` accepterar vilket backend-namn som helst (`dropbox`,
`onedrive`, `box`, `pcloud`, `mega`, `b2`, `s3`, `sftp`, `smb`, `webdav`, `ftp`, `drive` och de
~70 andra som rclone stöder), och `params` skickas rakt igenom till `rclone`-konfigurationen som
`key=value`-par. Lösenordsfält lagras dolda, aldrig i klartext. Vanliga backends och deras
`params`:

```
sftp   : host, port, user, pass           smb  : host, port, user, pass
ftp    : host, port, user, pass           webdav: url, vendor, user, pass
s3     : provider, access_key_id, secret_access_key, endpoint, region
drive  : token, scope                     (token = output of `rclone authorize "drive"`)
```

**OAuth på enheten (ingen PC).** Backends som behöver en webbläsarinloggning (Google Drive,
Dropbox, OneDrive, Box, pCloud) kräver ingen dator eller ett manuellt inklistrat token. Anropa
`remote-authorize` med `{backend}`: motorn kör `rclone authorize <backend>` mot en lokal
callback-server (`127.0.0.1:53682`) och öppnar telefonens egen webbläsare på leverantörens
samtyckessida via en Android VIEW-intent, och returnerar `{ok:true,url}` (eller
`{ok:false,code:"ERR_AUTHORIZE"}`). Polla `remote-authorize-poll` (`{}`): den returnerar
`{ok:true,done:false,url}` medan den väntar och `{ok:true,done:true,token}` när användaren
godkänner, skicka det `token`:et till `remote-add`. `remote-authorize-cancel` (`{}`) stoppar en
väntande auktorisering (`{ok:true,cancelled:true}`). Att manuellt klistra in utdata från
`rclone authorize "<backend>"` från valfri dator stöds fortfarande som reservlösning.

Google Drive har två vägar: denna `drive`-fjärrplats eller den valfria följeslagarappen. rclone avvecklar sin delade
OAuth-klient, så använd användarens egen: skicka `client_id` och `client_secret` till `remote-authorize`, och samma
två i `params` för `remote-add` tillsammans med token. En token fungerar bara med den klient som begärde den.
Båda hamnar som vanliga destinationer.

### Nätverkspolicy

Konfigurationsfältet `network_policy` styr vilken anslutning molnöverföringar får använda: `any`
(standard), `wifi`, `mobile`, eller `off` (ingen molnöverföring alls). Ställ in det med
`config-set`. När det är `wifi` eller `mobile` kontrollerar varje molnöverföring (Full
`rclone`/Drive-uppladdning, Mirror-synk, säkerhetskopiering/återställning av `restic`-snapshot på
fjärr, Mirror-återställning) den aktiva transporten först och avbryter med `ERR_NET_POLICY` om den
inte matchar, för både manuella och schemalagda jobb. Med `off` avbryts de alla med den koden.
Lokala destinationer är aldrig begränsade.

### Molnintegritet och kvot

- **Kontrollsummeförsegling (rclone, Full-läge).** Efter en lyckad kopiering till en
  `rclone`-fjärr, med `verify` på, kör motorn en fjärrkontroll av kontrollsummorna
  (`rclone check`), en avvikelse får operationen att misslyckas med `ERR_VERIFY`. Backends som
  inte delar någon gemensam hash med den lokala sidan hoppas över (inte ett misslyckande).
- **Kvotkontroll (moln, Full-läge).** Före en uppladdning i Full-läge till en `rclone`-fjärr
  frågar motorn efter fjärrens lediga utrymme (`rclone about --json`) och vägrar med `ERR_QUOTA`
  om säkerhetskopian inte skulle få plats. Fjärrar som inte rapporterar någon kvotinformation
  hoppas över. Mirror-läge är en delta-synk och är undantaget.

### Molnbinärer (`lite`-utgåva)

En `full`-utgåva buntar alla binärer och behöver aldrig nätverket. `lite`-utgåvan utelämnar de två
största, `rclone` och `restic`, och hämtar dem på begäran första gången du kör en moln- eller
snapshot-åtgärd. `cloud-status` rapporterar om de redan finns, om denna utgåva kan hämta dem, och
nedladdningsstorleken i byte. `cloud-fetch` körs **frikopplat** (polla `progress` med dess
`opid`): den laddar ner `rclone`+`restic`-tillägget per arkitektur, verifierar det mot den SHA-256
som är inbränd i modulen, och installerar det i runtime-cachen. Dess förloppsfaser är
`downloading`, `verifying` och `installing`, slutkoden är `ERR_NONE` vid framgång, eller
`ERR_FETCH` (nedladdningen misslyckades) / `ERR_FETCH_VERIFY` (checksumman stämmer inte, förkastad)
vid fel. På en `full`-utgåva är den onödig. En `backup`/`restore` till en moln- eller
snapshot-destination i `lite`-utgåvan misslyckas, innan binärerna finns, med
`ERR_CLOUD_FETCHABLE`, klienten bör erbjuda att köra `cloud-fetch` och sedan försöka igen.

### Särskilda backup-kategorier

`special-categories` rapporterar vilka systemomfattande kategorier en enhet har, `special-backup`
fångar dem du skickar i `categories` och `special-restore` återapplicerar dem. Kategorierna är:

| Kategori | Vad det är | Återställningssemantik |
|----------|-----------|-------------------|
| `messages` | SMS/MMS | ersättning via provider (radera + extrahera) |
| `rcs` | RCS-chatt (Google Messages, `bugle_db`), exporteras även portabelt till `rcs.json` | ersätt appdata (rensa + extrahera), samma enhet |
| `contacts` | kontakter och samtalslogg | ersättning via provider (radera + extrahera) |
| `wifi` | sparade Wi-Fi-nätverk | ersättning via provider (radera + extrahera) |
| `bluetooth` | Bluetooth-parkopplingar | ersättning via provider (radera + extrahera) |
| `calendar` | kalender-providern (`com.android.providers.calendar`, app + data), exporteras även portabelt till `calendar.json` | ersättning via provider (radera + extrahera) |
| `wallpaper` | hem- och låsskärmsbakgrund plus `wallpaper_info.xml`, lagrad rå (binär) | filer ersätts |
| `dns` | privat DNS-läge och specificerare, läst från inställningarna | idempotent `settings put` |
| `system_settings` | den fullständiga dumpen av system/global/secure-inställningar | **opt-in**, idempotent `settings put`, skriver över enhetens inställningar |

**`system_settings` är strikt opt-in och destruktiv vid återställning.** Liksom `ssaid` skriver
den över enhetsomfattande inställningar när den återställs, så den skyddas bakom uttryckligt
användarsamtycke och skrivs till granskningsspåret. Att lista kategorin räcker inte: anropet måste
också bära `"system_settings": true`, både vid säkerhetskopiering och vid återställning, annars
hoppas den över. Välj den aldrig som standard, endast på en direkt, avsiktlig användarbegäran.
Det som hör till själva enheten skrivs aldrig: dess ID:n, USB-felsökning, appverifieringen och status för den första konfigurationen.

### Fristående sökvägs-säkerhetskopia

`path-backup` / `path-restore` säkerhetskopierar och återställer **valfri absolut sökväg**: en mapp
eller en enskild fil, på delad lagring eller under `/data`, utanför per-app-modellen. Arkivet skrivs
som `tar.zst` plus en `manifest.json` i VDBackups eget format (SHA-256-förseglat, med ett
RECOVERY-kit när det är krypterat) under `.paths/` i backup-katalogen.

```json
// path-backup
{ "path": "/sdcard/DCIM/Camera", "compression": "zstd:10",
  "encrypt_data": true, "password": "..." }
// path-restore
{ "ref": "<.paths ref>", "confirm": true, "password": "..." }
```

- Källsökvägen måste vara **absolut** och under en av de tillåtna rötterna: `/storage/emulated`,
  `/data/media`, `/sdcard`, `/data`, eller ett monterat SD-kort eller USB-minne (`/storage/<id>`,
  `/mnt/media_rw/<id>`). En sökväg som inte finns misslyckas med `ERR_NO_PATH`, en sökväg utanför
  de tillåtna rötterna, eller en som innehåller `..`, misslyckas med `ERR_BAD_PATH`.
- `path-restore` skriver tillbaka till den ursprungliga platsen, så den är destruktiv och kräver
  `"confirm": true`, en spärr med hög friktion, likt `special-restore`. En `ref` som inte är en
  giltig sökvägs-säkerhetskopia misslyckas med `ERR_BAD_REF`.
- **Kryptering** är på när `encrypt_data` är true, i anropet eller i konfigurationen, eller när
  anropet bara skickar ett `password`. Lösenfrasen är `password`, eller den sparade
  standardlösenfrasen. Om ingen av dem finns misslyckas säkerhetskopieringen med
  `ERR_CRYPTO_PASS`, den skrivs aldrig i klartext.
- Båda körs **frikopplat**, polla `progress` med det returnerade `opid`.

### Säkerhetskopia av /data/adb-filsystemet

`adb-backup` / `adb-restore` säkerhetskopierar och återställer root-miljön under /data/adb (moduler,
deras data och konfigurationer), styrda av en lat trädväljare (`adb-list` en nivå i taget, `adb-du`
för storleken på en mapp vid behov).

- Helt eller selektivt i båda ändar: utelämna `paths` för allt, eller skicka de valda delsökvägarna
  (relativa till /data/adb), återställningen tar samma `paths`.
- **Per-fil-trohet:** arkivet behåller varje fils SELinux-kontext, ägare och xattrs, och återställningen
  förlitar sig på det, den tillämpar ALDRIG ett svepande `chcon`, vilket skulle platta till /data/adb:s
  heterogena kontexter och bryta root. `adb-restore` extraherar ÖVER det levande trädet, den raderar det
  aldrig.
- **Reversibelt:** innan den skriver över något tar `adb-restore` en rollback-ögonblicksbild av
  exakt de sökvägar den kommer att skriva över (samma per-fil-trohet) till `.adb_rollback/` utanför
  /data/adb, som aldrig tas bort automatiskt, så att återställningen kan ångras, och om den
  ögonblicksbilden inte kan tas avbryter den istället för att skriva över oåterkalleligt.
  Om säkerhetskopian är krypterad krypteras återställningsbilden med samma lösenfras.
- Självreferens: säkerhetskopians egen utdata och modulens staging exkluderas, så en säkerhetskopia
  innehåller aldrig sig själv.
- `adb-index` returnerar en säkerhetskopias lagrade fillista så att en återställning kan visa sitt träd,
  UI-valet uttrycks helt genom `paths` (en helt ikryssad mapp är en sökväg, en delvis ikryssad stiger
  ner till sina ikryssade barn, så ingen exkluderingslista behövs).
- `adb-restore` kräver `"confirm": true` (spärr med hög friktion), båda körs frikopplat, polla `progress`.

### `keystore-*` (KeyStore-valv)

Appar håller hemligheter (inloggningar, tokens) bakom Android KeyStore-nycklar som finns utanför appens datakatalog. En krypterad Fullständig säkerhetskopia och en Ögonblicksbild innehåller appens nycklar och konton (posttypen `login`, stängs av med konfigurationsnyckeln `app_logins=false`), och en återställning lägger tillbaka dem och provar varje nyckel. Valvet gäller hela enheten: på en mjukvarubackend (TEESimulator, OhMyKeymint, TrickyStore) tar `keystore-backup` en ögonblicksbild av `/data/misc/keystore` + den aktiva backendens krypto som en enhet och `keystore-restore` lägger tillbaka dem på SAMMA backend.

- **Alltid krypterad:** valvet är rått nyckelmaterial, så `keystore-backup` vägrar utan en lösenfras och krypterar med age.
- **Backendspärr:** `keystore-restore` avvisar `ERR_KS_BACKEND_MISMATCH` när den nuvarande backenden (se `keystore-info`) skiljer sig från den som registrerades vid säkerhetskopieringen, eftersom nycklarna inte skulle dekrypteras under en annan KeyMint-rot.
- **Skärmlås:** keystore innehåller också nyckeln bakom skärmlåset. Hela bytet sker bara när den nyckeln är densamma i valvet och på enheten, vilket kontrolleras vid anropet och igen vid start.
- **Reversibel + tillämpas vid start:** innan något ändras tar den en ögonblicksbild av nuvarande keystore till `.keystore_rollback/` (tas aldrig bort automatiskt), verifierar att den förberedda databasen öppnas (`PRAGMA integrity_check`), och förbereder ett byte som `post-fs-data.sh` tillämpar vid nästa start INNAN keystore2 öppnar databasen (att skriva över den live skulle korrumpera den). Operationen avslutas med `WARN_KS_REBOOT`. Starta om för att tillämpa.
  Om säkerhetskopian är krypterad krypteras återställningsbilden med samma lösenfras.
- **Proaktiva skyddskopior:** `keystore-safeguard` (körs vid start av `service.sh`, välj bort via config `keystore_safeguard=false`) behåller en lokal, endast-root, behåll-senaste-N känt-god ögonblicksbild, deduplicerad per sha, så att ett misstag som görs UTANFÖR VDBackup (ett backendbyte) går att ångra via `keystore-safeguard-restore` utan att först ha gjort en manuell valvsäkerhetskopia. Samma doktrin som `.bak`-säkerhetskopiorna för `ssaid`/`packages.xml`, som `xml_edit` redan skriver före varje system-XML-redigering.

### `update-check`

`update-check` rapporterar om en nyare version av modulen har publicerats, så att en agent (eller
WebUI:t) kan visa den. Det är ett **läsverb som returnerar direkt**: det är **inte** frikopplat,
så det finns ingen `opid` att polla. WebUI anropar det från **Sök efter uppdateringar** och på
eget initiativ när det öppnas, högst en gång i timmen. Det hämtar modulens publicerade
uppdateringsmanifest (`updateJson`-URL:en från `module.prop`) med den medföljande `curl`, eller
`rclone` när det misslyckas, via en HTTP-begäran på root-sidan, detta körs utanför WebView och
omfattas därför inte av WebUI:ts CSP, och jämför den publicerade `versionCode` med den
installerade. Det enda argumentet är en valfri `timeout` i sekunder (standard 20).

Vid framgång returnerar det:

| Fält | Typ | Betydelse |
|------|-----|-----------|
| `ok` | bool | `true` |
| `current_version` | string | den installerade versionName |
| `current_code` | int | den installerade versionCode |
| `latest_version` | string | den publicerade versionName |
| `latest_code` | int | den publicerade versionCode |
| `update_available` | bool | `true` när `latest_code` är större än `current_code` |
| `zipUrl` | string | URL:en till den publicerade zip-filen |
| `changelog` | string | URL:en till den publicerade changelog-filen |
| `notes` | string | versionsanteckningarna |

Om det inte finns någon `updateJson`-URL, om nätverksbegäran misslyckas, eller om manifestet inte
kan parsas, returnerar det `{"ok":false,"code":"ERR_UPDATE_CHECK"}`.

`update-check` **rapporterar** bara tillgänglighet och versionsanteckningar. Själva uppdateringen
utförs av modulens egen uppdaterare (fliken **Uppdateringar**) eller av din root-hanterare
(KernelSU / APatch / Magisk) via modulens `updateJson`, aldrig av detta verb.

## Säkerhetsräcken som din agent måste respektera

- **`ssaid` är strikt opt-in (standard av).** Det säkerhetskopierar / återställer enhetens
  ANDROID_ID genom att skriva om en systemfil, en återställning tillämpas först efter en omstart, och
  den tidigare filen sparas alltid först för återställning. Skicka endast `"ssaid": true`
  på en direkt, avsiktlig användarbegäran, aldrig som standard.
- **Muterande åtgärder (restore, delete, import) är destruktiva** och loggas till ett
  lokalt granskningsspår (`logs/audit.jsonl`). Återställning är trogen (radera-sedan-extrahera), så
  den återför appen till säkerhetskopians exakta tillstånd. Bekräfta avsikten innan du anropar dem.
- **`system_settings` är opt-in och destruktiv, precis som `ssaid`.** Att återställa den skriver över
  enhetsomfattande inställningar, så skicka den endast på en direkt användarbegäran, den skyddas av
  uttryckligt samtycke och registreras i granskningsspåret.
- **Återställning är idempotent.** Råa provider-återställningar (messages/contacts/wifi/bluetooth/
  calendar) **ersätter** i stället för att slå samman, provider-datan raderas och arkivet extraheras
  över den, så att återställa samma säkerhetskopia igen kan inte duplicera rader. `dns` och
  `system_settings` återappliceras med idempotent `settings put`.
- **Arkivextraktion är skyddad mot sökvägstraversering.** Återställning körs som root, så varje
  arkiv (restore, import, special-restore, path-restore) kontrolleras innan det packas upp och
  innan de data det ersätter raderas: ett vars medlemmar använder absoluta sökvägar eller
  innehåller `..` avvisas med `ERR_UNSAFE_ARCHIVE`. Ett manipulerat arkiv kan aldrig ta sig ut ur
  sin målkatalog.
- **Försvaga aldrig** bevarandet (SELinux/uid/gid/lägen/xattr) eller APK-regeln (APK:er
  komprimeras alltid, krypteras aldrig om inte `encrypt_apk` är satt).
- Behandla JSON-utdata som sanningskällan, kontrollera `ok`/`code`, polla `progress`,
  och lyft fram `ERR_*`-koder i stället för att gissa.

Se [ARCHITECTURE.md](ARCHITECTURE.md) och
[FILE-STRUCTURE.md](FILE-STRUCTURE.md) för interna detaljer.

<!-- doc-footer -->

---

> _Denna dokumentation genererades med Claude (Anthropic) och underhålls av VD171. Rättelser och förbättringar välkomnas, se [CONTRIBUTING.md](CONTRIBUTING.md)._
