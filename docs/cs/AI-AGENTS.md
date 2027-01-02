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

> **Languages:** [English](../AI-AGENTS.md) · [العربية](../ar/AI-AGENTS.md) · Čeština · [Deutsch](../de/AI-AGENTS.md) · [Español](../es/AI-AGENTS.md) · [فارسی](../fa/AI-AGENTS.md) · [Français](../fr/AI-AGENTS.md) · [हिन्दी](../hi/AI-AGENTS.md) · [Bahasa Indonesia](../id/AI-AGENTS.md) · [Italiano](../it/AI-AGENTS.md) · [日本語](../ja/AI-AGENTS.md) · [한국어](../ko/AI-AGENTS.md) · [Nederlands](../nl/AI-AGENTS.md) · [Polski](../pl/AI-AGENTS.md) · [Português](../pt/AI-AGENTS.md) · [Русский](../ru/AI-AGENTS.md) · [Svenska](../sv/AI-AGENTS.md) · [ไทย](../th/AI-AGENTS.md) · [Türkçe](../tr/AI-AGENTS.md) · [Українська](../uk/AI-AGENTS.md) · [Tiếng Việt](../vi/AI-AGENTS.md) · [中文](../zh/AI-AGENTS.md)

---

# Ovládání VDBackup z AI agenta

VDBackup je navržen tak, aby AI asistent nebo agent mohl spravovat **veškerý** obsah a
akce modulu bezhlavě, stejně jako to člověk dělá přes WebUI. WebUI je jen jedním
klientem malého JSON API, váš agent je dalším. Používejte API,
nescrapujte WebUI.

## Kontrakt

Vše prochází jedním vstupním bodem, spuštěným jako root na zařízení:

```
sh /data/adb/modules/vdbackup/scripts/helper.sh <verb> <base64(JSON-args)>
```

- Argumenty jsou jeden JSON objekt, **zakódovaný v base64**, předaný jako jeden argv token.
- Příkaz vytiskne **jeden JSON objekt** na stdout: `{"ok":true,...}` nebo
  `{"ok":false,"code":"ERR_...","message":"..."}`. Ten parsujte, nikdy nescrapujte text.
- Dlouhé operace (`backup`, `restore`, `import` a každé další sloveso, u kterého tabulka níže
  uvádí, že vrací `{ok,opid}`) odpoví `{"ok":true,"opid":"..."}` okamžitě a běží **oddělené**
  (přežijí odchod volajícího/WebUI). Dotazujte se na jejich průběh, nejsou dokončené, když se
  volání vrátí.
- `progress` a `cancel` berou **base64 surového řetězce opid**, ne JSON objekt.
- Dokončená obnova může nést nefatální `warn` vedle `ok:true`: `WARN_KEYSTORE_SECRETS` (některý klíč KeyStore nebo účet aplikace se nepodařilo vrátit, uživatel se možná bude muset znovu přihlásit) nebo `WARN_KEYSTORE_BACKEND_CHANGED` (backend KeyStore/KeyMint se od zálohy změnil, takže tato tajemství jsou s jistotou ztracena). Zobrazte to, neberte to jako selhání. `WARN_ACCESS_NOT_RESTORED` znamená, že se aplikace vrátila, ale Android jí odmítl vrátit přístup k oznámením nebo k usnadnění, takže ho uživatel musí znovu zapnout.
- Každá operace končí výsledkem. Zrušená skončí s `done:true`, `ok:false` a `ERR_CANCELLED` a ta,
  jejíž worker zemřel (například ukončen systémem), skončí s `ERR_WORKER_DIED`.

Malý pomocník pro váš shell:

```sh
b64() { printf '%s' "$1" | base64 -w0; }
H=/data/adb/modules/vdbackup/scripts/helper.sh
sh "$H" backup "$(b64 '{"package":"com.example.app","mode":"full"}')"
```

Pro ovládání z pracovní stanice spusťte to přes svůj obvyklý root kanál na zařízení
(adb shell jako root, nebo nastavení SSH-to-root). Modul dodává přibalené binárky, takže
po instalaci nepotřebuje **žádný internet** pro lokální zálohu/obnovu, pouze cloudové
cíle (`rclone`/`restic`/ssh) komunikují se sítí.

## Verby

| Verb | Args (JSON) | Vrací |
|------|-------------|---------|
| `ping` | `{}` | `{ok,version,abi,crypto_ok}` (`crypto_ok` = nástroje potřebné pro šifrování heslem jsou přítomny) |
| `overview` | `{user?}` | `{ok:true,apps,instances,path_backups,jobs,backups_size,free,total}` počty (velikosti v bajtech): aplikace se zálohami, celkový počet instancí záloh, samostatné zálohy cest, naplánované úlohy, celková velikost záloh a volné/celkové místo souborového systému záloh. Neoddělená, vrací okamžitě, používaná úvodním přehledem WebUI. |
| `config-get` | `{}` | surový konfigurační objekt, bez obalu `ok` (`{}`, když ještě nic není uloženo) |
| `config-set` | konfigurační objekt, nebo jen klíče ke změně | `{ok,saved}` sloučí s uloženou konfigurací, takže vynechané klíče zůstanou zachovány. Seznamy a mapy pro aplikace `app_items`, `app_tags` a `app_note` se nahrazují jako celek, takže je posílejte úplné: položka, kterou vynecháte, se odstraní |
| `keygen` | `{}` | `{ok,created,public}` nebo `{ok,exists,public}` vytvoří klíčový pár `age` zařízení, který pouze pečetí výpis šifrovaných záloh v zařízení. Samotné zálohy se šifrují heslem a klíčový pár vznikne sám, když je poprvé potřeba |
| `list-apps` | `{user?}` | `{ok,source,apps:[{package,label,system,versionCode}]}`. Když pomocník frameworku není dostupný (`source:"shell"`), je každá položka jen `{package,base}` |
| `installed-packages` | `{}` | `{ok,packages}` názvy balíčků nainstalovaných u kteréhokoli uživatele Androidu, v jednom rychlém volání. Pokud některý seznam nelze přečíst, selže celé volání |
| `icon` | `{package,user?,vc?}` | `{ok,package,icon}` (base64 PNG, cachováno per package+`vc`) |
| `backup` | viz níže | `{ok,opid}` (oddělené) |
| `restore` | viz níže | `{ok,opid}` (oddělené) |
| `import` | `{from,ref,password,salt,user}` | `{ok,opid}` (oddělené) |
| `import-scan` | `{from,path}` | `{ok,from,backups:[...]}` |
| `progress` | base64(opid) | živý `progress-<opid>.json` |
| `cancel` | base64(opid) | `{ok,cancelled}` |
| `list-ops` | `{}` | `{ok,ops:[...]}` (znovupřipojení po opětovném připojení) |
| `icons` | `{user?,items:[{package,vc}]}` | `{ok,icons:{<package>:<b64>}}` dávkové `icon`, balíčky bez ikony se vynechají |
| `list-backups` | `{package?,user?}` | `{ok,backups:[{ref,package,label,versionName,versionCode,created_at,mode,note,tags,pinned,encrypted,locked,items}]}` (`encrypted` = metadata jsou zapečetěná, `locked` = šifrovaná a toto zařízení nedokáže přečíst ani výpisový stub, např. záloha z jiného zařízení, stále se obnoví s heslem). Položka Mirror nese také `dest`. `keystore_secrets` a `keystore_backend` říkají, zda aplikace drží tajemství KeyStore a na jakém backendu |
| `backup-index` | `{user?}` | `{ok,index:{<package>:<versionCode>}}` rychlá mapa nejnovějšího versionCode na balíček pro odznak a filtr karty Aplikace, bez nákladů úplného `list-backups`, zrcadlo (bez versionCode v názvu adresáře) se mapuje na `0`, což UI považuje za zálohované, nikdy za zastaralou verzi |
| `note-set` | `{ref,note?,tags?}` | `{ok}` nastaví nebo zruší vlastní název zálohy (`note`) a volné `tags`, uloženo v průvodním souboru, který cestuje se zálohou, prohledatelné z `list-backups`. `ref` musí ležet v interním úložišti nebo v nakonfigurovaném místním cíli |
| `pin-set` | `{ref,pinned}` | `{ok,pinned}` připne nebo odepne zálohu, aby ji retence (`prune`) nikdy nesmazala, značka `.pinned` v adresáři zálohy, která s ní cestuje při exportu/importu, stejná pravidla `ref` jako u `note-set` |
| `list-users` | `{}` | `{ok,users:[{id,name}]}` uživatelé Androidu v zařízení (více uživatelů). |
| `list-dirs` | `{path, files?}` | `{ok,path,parent,dirs:[...],files?:[...]}` podadresáře cesty (výběr souboru/složky), předejte `files:true` pro výpis i souborů, pro vstupy, které vybírají soubor. |
| `make-dir` | `{path, name}` | `{ok,path}` vytvoří podsložku v úložišti (akce Nová složka ve výběru), omezeno na úložiště, odmítne název obsahující lomítko. |
| `path-list` | `{user?}` | `{ok,backups:[{ref,source,created_at,encryption,compression,encrypted,locked}]}` samostatné zálohy složky/souboru. |
| `provenance` | `{}` | auditní manifest přibalených binárek (`PROVENANCE.json`). |
| `backup-info` | `{ref,password?}` | `{ok,...}` úplné detaily jedné zálohy (verze, zdroj instalace, stav, datum, režim, velikost, položky, počty oprávnění, zařízení, `keystore_secrets`, `keystore_backend`). U šifrované zálohy vrací `encrypted:true`, `unlocked:false` a jen pole na úrovni stubu. Předejte heslo jako `password`, abyste zapečetěné detaily přečetli bez obnovy (`unlocked:true`, nebo `ERR_CRYPTO_PASS`, když je chybné). `keystore_secrets` = aplikace drží tajemství za klíčem Android KeyStore, který žádná záloha nedokáže přenést, `keystore_backend` = podpis backendu KeyStore/KeyMint v době zálohy |
| `keystore-info` | `{}` | `{ok,backend}` podpis aktivního backendu KeyStore/KeyMint (např. `teesim:77+trickystore`, nebo `stock`). Přepnutí backendu zneplatní každý klíč vytvořený pod tím starým, takže aplikace s tajemstvími uloženými v KeyStore (přihlášení) se odhlásí, použijte to k tomu, abyste uživateli ukázali, na čem tato tajemství závisejí. |
| `backup-icon` | `{ref}` | `{ok,icon}` base64 PNG z manifestu (funguje, když je aplikace odinstalována) |
| `backup-icons` | `{refs:[...]}` | `{ok,icons:{<ref>:<b64 or "">}}` dávkové `backup-icon`, `""` = bez ikony, neznámé refs vynechány |
| `delete-backup` | `{ref,force?}` | `{ok,deleted}` (ref musí být pod adresářem záloh). Odmítne s `ERR_BASE_IN_USE`, pokud na ní stojí rozdílové zálohy, `force:true` ji přesto smaže. |
| `prune` | `{package,user?,keep}` | `{ok,pruned:[...]}` ponechá N nejnovějších záloh balíčku. Pracuje jen s interním úložištěm: zálohy v jiném místním cíli nebo na remotu se nikdy neprořezávají. Připnuté zálohy a záloha Full, kterou ještě potřebuje Differential, se vždy ponechávají |
| `integrity-sweep` | `{user?}` | `{ok,opid}` (oddělené) znovu zkontroluje každou uloženou zálohu aplikace Full a Differential a také speciální zálohy, zálohy složek, /data/adb a trezoru KeyStore, v interním úložišti i v místních cílech. U nešifrované zálohy se archivy znovu zahashují proti kontrolním součtům zaznamenaným v době zápisu a její APK, která zaznamenaný kontrolní součet nemají, se otestují na poškození. U šifrované (bez hesla) se kontrolují prázdné soubory, a pokud vznikla na tomto zařízení, i chybějící datové archivy. Zrcadla zahrnuta nejsou. Jen pro čtení, vždy skončí ok, součet přistane v `sweep_result.json`, přečtěte jej pomocí `sweep-result` |
| `sweep-result` | `{}` | `{ok,result}` součet posledního kontrolního průchodu integrity (`{checked,ok,failed:[{package,backup,problem}]}`), nebo `result:null`, pokud žádný neproběhl |
| `log-read` | `{limit?}` | `{ok,entries:[...]}` auditní log, od nejnovějších |
| `log-export` | `{user?}` | `{ok:true,path}` (absolutní cesta k zapsanému souboru `.txt` v adresáři záloh) nebo `{ok:false,code:"ERR_LOG_EXPORT"}`. Zapíše hlavičku sestavení/zařízení, posledních 200 záznamů aktivity a nejnovější protokoly operací a snímky průběhu do jednoho uživatelsky viditelného textového souboru pro hlášení chyby. Názvy aplikací, cíle a cesty jsou skryty. Neoddělená, vrací okamžitě. |
| `log-clear` | `{}` | `{ok,cleared}` vymaže protokol aktivity (`audit.jsonl`), ponechá jediné razítko, které zaznamená vymazání a kdy, takže je samo vymazání auditovatelné |
| `special-categories` | `{user?}` | `{ok,categories:[{id,available}]}` (messages/rcs/contacts/wifi/bluetooth/calendar/wallpaper/dns/system_settings, poslední je navíc označena `opt_in`) |
| `special-backup` | `{categories,compression?,encrypt_data?,password?,portable?,system_settings?,dest?,user?}` | `{ok,opid}` celosystémová záloha (oddělené). `dest` může být místní cíl, například SD karta, cloudový se odmítne s `ERR_DEST_INCOMPAT` a nepřipojený vyjímatelný svazek s `ERR_DEST_AUTH`. Kategorie `system_settings` vyžaduje také `system_settings:true`, viz níže |
| `special-restore` | `{ref,confirm:true,categories?,password?,system_settings?,user?}` | `{ok,opid}` (vyžaduje restart, `confirm` to chrání). Obnovuje uživateli, pro kterého byla záloha vytvořena, `user` se použije, jen když to záloha nezaznamenává |
| `special-list` | `{user?,dest?}` | `{ok,backups:[{ref,created_at,categories,encrypted,locked}]}` interní úložiště, nebo místní cíl uvedený v `dest` |
| `special-import` | `{ref,categories?,password?,user?}` | `{ok,opid}` (oddělené) SLOUČENÍ průvodních souborů `sms`/`calls`/`calendar` speciální zálohy (interní nebo v místním cíli) napříč zařízeními do aktuálních providerů přes `content insert`, aditivní, takže může duplikovat řádky. Řádek, jehož text nese zalomení řádku nebo který provider odmítne, se přeskočí a započítá. `contacts` přenese jen seznam hovorů, záznamy kontaktů a `rcs` nejsou podporovány a jsou tak hlášeny, součet po kategoriích přistane v `import_result.json`, přečtěte jej pomocí `import-result` |
| `import-result` | `{}` | `{ok,result}` součet posledního importu speciální zálohy napříč zařízeními (`{imported:[{category,status,count,skipped}]}`, `status` je `imported`, `locked`, `unsupported` nebo `no_calendar`), nebo `result:null`, pokud žádný neproběhl |
| `path-backup` | `{path,compression?,encrypt_data?,password?,dest?,user?}` | `{ok,opid}` zálohuje libovolnou absolutní cestu jako `tar.zst`+`manifest.json` pod `.paths/` (oddělené). Šifruje se, když je `encrypt_data` true nebo je odesláno `password` |
| `path-restore` | `{ref,confirm:true,password?}` | `{ok,opid}` obnoví zálohu cesty na její původní umístění (`confirm` to chrání, oddělené) |
| `adb-list` | `{path?}` | `{ok,path,entries:[{name,type,size,has_children}]}` jedna líná úroveň stromu /data/adb (výchozí `/data/adb`), pro výběr. |
| `adb-du` | `{path}` | `{ok,path,size}` rekurzivní velikost v bajtech jednoho podstromu /data/adb, na vyžádání. |
| `adb-backup` | `{paths?,exclude?,compression?,encrypt_data?,password?,dest?}` | `{ok,opid}` zálohuje /data/adb, celé (vynechte `paths`) nebo zvolené pod-cesty, s věrností SELinux/vlastníka po souborech, pod `.adb/` (oddělené) |
| `adb-restore` | `{ref,paths?,confirm:true,password?}` | `{ok,opid}` obnoví zálohu /data/adb PŘES živý strom, celý nebo zvolené pod-cesty, se zachováním kontextu každého souboru (nikdy plošný chcon), `confirm` to chrání (oddělené) |
| `adb-backups` | `{}` | `{ok,backups:[{ref,created_at,mode,paths,encryption,encrypted,locked}]}` zálohy souborového systému /data/adb. |
| `adb-index` | `{ref,password?}` | `{ok,lines:[...]}` uložený podrobný výpis souborů zálohy, pro výběr stromu obnovy. Šifrovaná záloha pečetí i tento seznam, takže potřebuje `password`. |
| `keystore-backup` | `{password}` | `{ok,opid}` pořídí snapshot KeyStore zařízení (`/data/misc/keystore`) + krypto aktivního backendu KeyMint jako jeden celek, VŽDY šifrovaný heslem (surový klíčový materiál), pod `.keystore/` (oddělené). Materiál pro obnovu zařízení, aby přihlášení aplikací vázaná na KeyStore přežila wipe. |
| `keystore-restore` | `{ref,confirm:true,password}` | `{ok,opid}` obnoví trezor. Odmítne s `ERR_KS_BACKEND_MISMATCH`, pokud se backend změnil (klíče by se nedešifrovaly), pořídí snapshot aktuálního keystore pro rollback a provede výměnu až při PŘÍŠTÍM restartu (post-fs-data, než keystore2 otevře db). Končí s `WARN_KS_REBOOT`. Při jiném zámku obrazovky nebo jiné instalaci se vrátí jen klíče nainstalovaných aplikací, za běhu, a skončí s `WARN_KS_APPS`, nebo s `ERR_KS_OTHER_LOCK`, když trezor nedokáže aplikace rozlišit. `confirm` to chrání (oddělené). |
| `keystore-backups` | `{}` | `{ok,backend,backups:[{ref,created_at,keystore_backend,sha256}]}` místní zálohy trezoru + backend běžící nyní. |
| `keystore-safeguard` | `{}` | `{ok,saved\|skipped}` pořídí proaktivní, místní, pouze-root, keep-last-N snapshot keystore v známém dobrém stavu (+ krypto backendu), deduplikovaný podle sha. Spouští se při startu přes `service.sh`, vypnutelné přes konfiguraci `keystore_safeguard=false`, hloubka přes `keystore_safeguard_keep` (výchozí 3). |
| `keystore-safeguards` | `{}` | `{ok,backend,safeguards:[{ref,ts,backend,size}]}` proaktivní pojistky (nejnovější první). |
| `keystore-safeguard-restore` | `{ref,confirm:true}` | `{ok,opid}` obnoví pojistku (stejná zábrana backendu + rollback + aplikace při startu jako `keystore-restore`). Končí s `WARN_KS_REBOOT` (oddělené). |
| `keystore-app-check` | `{package,user?}` | `{ok,keystore}` kontrola jen pro čtení předem: zda si nainstalovaná aplikace drží tajemství založená na KeyStore (značka `shared_prefs` nebo klíč `keystore2` pro její uid), aby mohl dialog zálohy varovat před zálohou, ne až v detailech zálohy poté. |
| `sysmount-status` | `{}` | `{ok,nomount,nm,ksu,live_capable,metamodule}` (`metamodule` = aktivní připojovací metamodul, prázdné, když žádný nebyl nalezen) |
| `sysmount-add` / `sysmount-del` / `sysmount-list` | `{package,priv?,force?}` | připojí nainstalovanou aplikaci jako systémovou (podmodul systemless, živě přes NoMount, jinak při příštím bootu), `priv:true` ji podává z `/system/priv-app` a automaticky zapíše její seznam povolení privapp-permissions. `sysmount-add` vrací `{ok,package,location,live,reboot_needed,install_source,install_source_opid,privapp_perms,hide_hint}` a také vymaže zaznamenaný zdroj instalace aplikace. Vrací `ERR_SYSMOUNT_BUSY`, dokud běží jiná změna připojení, a `ERR_ALREADY_MOUNTED` (s `by` a `sub`), když je balíček již připojen ve sdíleném kontejneru, předejte `force:true` pro jeho nahrazení. `sysmount-del` odebere jedno připojení, a když bylo poslední, prázdný kontejner připojení se sám zničí (`container_removed:true`) (`sysmount-list`: `{ok,mounts:[{package,sub}]}`) |
| `sysmount-verify` | `{package?}` | `{ok,verifies:[{package,sub,ctx_ok,mounted_system,reboot_pending,healthy}]}` zdraví každého připojení (všech, nebo jednoho): `ctx_ok` je SELinux popisek `system_file`, který PMS potřebuje, `mounted_system` je, zda jej PMS již podává z `/system`, `reboot_pending` je čekání na restart. Zdroj instalace (prozrazující znak) se kontroluje přes `install-source-status` |
| `sysmount-gc` | `{}` | `{ok,container_removed}` samoléčba: odstraní kontejner připojení, pokud nezůstalo žádné připojení (např. uživatel smazal připojené aplikace ručně). Běží při bootu a lze jej volat z UI |
| `hma-status` | `{packages:[...]}` | `{ok,hma_installed,config,results:[{package,hidden}]}` jen pro čtení: jsou dané balíčky nastaveny tak, aby byly skryty v HMA-OSS? Balíček je `hidden`, pokud je v `appList` šablony černé listiny nebo v jakémkoli `extraAppList` pro cíl v živé konfiguraci. Nikdy nemění HMA-OSS (skrývání zůstává úkolem uživatele), slouží k ověření a upozorňování, ne k jednání |
| `sysmount-migrate` | `{}` | `{ok,migrated}` jednorázové, idempotentní: přesune připojení ze staršího modulu pro jeden nástroj do sdíleného flotilového modulu `vdsysmount` (oba VD moduly připojují sem). Přechody NoMount jsou živé, overlay metamodul se ujme při příštím restartu (starý modul je označen k odstranění). Běží při bootu |
| `sysmount-apk` | `{apk,splits?,priv?,package?,force?}` | připojí sideloadovaný soubor APK přímo jako systémovou aplikaci bez jeho předchozí instalace (`splits` je pole cest ke split-APK připojeným vedle základu, `force:true` nahradí existující připojení, jinak vrátí `ERR_ALREADY_MOUNTED` s `by` a `sub`) (žádné pm-install, žádný záznam v /data), čerstvé připojení nezaznamená žádný zdroj instalace, takže vypadá vestavěně, `priv:true` jej podává z `/system/priv-app`, ale NEgeneruje automaticky seznam povolení privapp-permissions (balíček není nejdřív nainstalován), složka připojení se jmenuje podle `package`, pokud je zadán, jinak podle názvu základního APK. Vrací `{ok,folder,location,live,reboot_needed,privapp_autogen,hide_hint}`, `hide_hint` žádá UI, aby navrhlo skrytí nové systémové aplikace pomocí HMA-OSS a cesty jejího připojení pomocí SUSFS |
| `install-source-status` | `{package}` | `{ok,installer,initiating,originating,package_source,system,system_mounted,is_tell}` živý zdroj instalace aplikace a zda je prozrazujícím znakem (systémová aplikace stále nesoucí instalátor obchodu), jen pro čtení, stejné pro každého uživatele |
| `install-source` | `{package,mode:"clear"\|"store",installer?}` | `{ok,opid}` nastaví nebo vymaže zaznamenaný zdroj instalace nainstalované aplikace (detached). `clear` způsobí, že vypadá jako systémová aplikace, `store` nastaví instalátor a iniciující balíček na Play Store. Databáze balíčků se nejprve zálohuje, projeví se po restartu |
| `verifier-health` | `{}` | `{ok,package_verifier_enable,user_consent,adb_installs,is_tell}` zpráva jen pro čtení o nastavení ověřovače v době instalace, `is_tell` je true, když je starší přepínač `package_verifier_enable` přítomen a není `1` (prozrazující znak věrnosti, který starší sestavení mohlo zanechat), vyčistitelné do stavu jako ve stocku, kde chybí |
| `verifier-clean` | `{}` | `{ok,cleaned}` pouze na popud uživatele (nikdy automaticky): smaže zbytkové starší nastavení `package_verifier_enable`, aby se vrátilo do stavu jako ve stocku, kde chybí, moderní přepínače zůstanou nedotčeny |
| `companion-status` / `companion-install` | `{}` | stav doprovodné aplikace Google Drive `{ok,installed,bundled,versionCode}` / instalace na vyžádání `{ok,installed,hma}` |
| `telegram-check` | `{}` | `{ok,is_auth}` stav relace Telegramu, po přihlášení také účet a kanál. `is_auth:true` znamená přihlášeno, samotné `ok:true` ne |
| `telegram-send-code` / `telegram-sign-in` | `{phone}` / `{phone,code,password?}` | přihlášení k Telegramu, `sign-in` vrací `2FA_REQUIRED`, pokud účet má 2FA a chybí `password` |
| `telegram-logout` | `{}` | `{ok,loggedout}`, ukončí relaci Telegramu |
| `telegram-list` | `{}` | `{ok,backups:[{message_id,name,size,date}]}`, zálohy uložené v kanálu Telegramu (názvy jsou `<pkg>__<ts>_<vc>.vdb.tar`) |
| `telegram-pull` | `{message_id,name,user?}` | `{ok,opid}` stáhne zálohu z Telegramu do místního úložiště (oddělené), pak se obnoví normálním tokem `restore` |
| `telegram-delete` | `{message_id}` | `{ok,deleted:[...]}` smaže zálohu z kanálu Telegram podle `message_id` (dávka: oddělené čárkou) |
| `rclone-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,rref,package,tsvc,kind?,name?}]}`, zálohy Full uložené pouze vzdáleně v cíli rclone (`dest` je id cíle, `rref` je `<pkg>/<ts_vc>`). Mirror v něm má `mode:"mirror"`, svého `user` a balíček jako `rref`. Cíl zatím bez záloh vrací prázdný seznam, cíl, který selže, vrací `ERR_DEST_UNREACH`, `ERR_DEST_TIMEOUT`, `ERR_DEST_AUTH` (přihlášení odmítnuto), `ERR_DEST_DENIED` nebo `ERR_DEST_PATH`. `timeout` je v sekundách (výchozí 30) |
| `rclone-pull` | `{dest,rref,user?}` | `{ok,opid}` stáhne pouze vzdáleně uloženou zálohu rclone do místního úložiště (oddělené), pak se obnoví normálním tokem `restore` |
| `rclone-delete` | `{dest,rref}` | `{ok,deleted}` smaže jednu zálohu z rclone remotu, `rref` musí být přesně `<pkg>/<ts_vc>`. Chcete-li smazat Mirror, pošlete `{dest,rref:"<pkg>",mode:"mirror",user?}` |
| `snapshot-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,snapshot,sid,package,tsvc,host,user,size}]}` snímky restic, které tento nástroj vytvořil v cíli restic (`dest` je id cíle, `snapshot` je krátké id restic, `package` pochází ze značky snímku pro balíček). WebUI je sloučí se seznamy rclone a Drive |
| `gdrive-list` | `{dest}` | `{ok,dest,backups:[{dest,rref,package,tsvc,folder}]}` zálohy Full uložené v cíli Google Drive (přes doprovodnou aplikaci), `rref` je `<pkg>/<ts_vc>` a `folder` je id složky Drive, které berou `gdrive-pull`/`gdrive-delete`, nebo `{ok:false,code:"ERR_DRIVE"}` |
| `gdrive-pull` | `{dest,rref,folder,user?}` | `{ok,opid}` (oddělené) stáhne pouze vzdáleně uloženou zálohu Drive do místního úložiště (`rref` je `<pkg>/<ts_vc>`, `folder` je id složky Drive z `gdrive-list`), pak se obnoví normálním tokem `restore` |
| `gdrive-delete` | `{dest,folder}` | `{ok,deleted}` smaže jednu zálohu z cíle Google Drive podle jejího id složky `folder` na Drive |
| `dests-list` / `dest-add` / `dest-test` / `dest-del` | `{}` / `{id,type,...}` / `{id,timeout?}` / `{id,force?}` | správa cílů. `type` je `local` (`path`), `rclone` (`remote`, `path?`), `restic` (`repo`, `password`), `gdrive` (`path?`) nebo `telegram` (`path?` = název nebo id kanálu). `dests-list` vrací `{ok,dests:[...]}`, `dest-add` vrací `{ok,saved,removable}` (`removable:true` = nešifrovaná SD karta nebo USB disk), `dest-test` vrací `{ok,reachable}` a `dest-del` odmítne místní cíl, který ještě obsahuje zálohy aplikací, s `ERR_DEST_HAS_BACKUPS`, pokud není zadáno `force:true` |
| `remote-add` / `remote-list` / `remote-del` | `{name,backend,params:{...}}` | správa rclone remotů (vytvoří záznam v `rclone.conf`, na který cíl `type:"rclone"` ukazuje), `backend` může být libovolný rclone backend, bez whitelistu (`{ok,name,backend}` / `{ok,remotes:[{name,type}]}` / `{ok,deleted}`) |
| `remote-authorize` | `{backend,client_id?,client_secret?}` | `{ok:true,url}` (engine už otevřel prohlížeč telefonu na této URL souhlasu přes Android VIEW intent) nebo `{ok:false,code:"ERR_AUTHORIZE"}`. Spustí `rclone authorize <backend>` na místním callback serveru (`127.0.0.1:53682`) pro OAuth na zařízení. |
| `remote-authorize-poll` | `{}` | `{ok:true,done:false,url}` během čekání, `{ok:true,done:true,token}` jakmile uživatel udělí souhlas (`token` k předání do `remote-add`), nebo `{ok:false,code:"ERR_AUTHORIZE"}`. |
| `remote-authorize-cancel` | `{}` | `{ok:true,cancelled:true}`, zastaví probíhající autorizaci. |
| `cloud-status` | `{}` | `{ok,rclone,restic,fetchable,size}` (zda jsou binárky `rclone`/`restic` přítomny, zda je tato edice `lite` umí stáhnout, velikost stažení v bytech) |
| `cloud-fetch` | `{}` | `{ok,opid}` (oddělené) stáhne+ověří+nainstaluje `rclone`/`restic` doplněk v edici `lite` |
| `schedule-set` / `schedule-list` / `schedule-delete` | viz níže | naplánované úlohy (záloha nebo obnova, cílí na jednu aplikaci, sadu nebo všechny aplikace) (`{ok,job}` / `{ok,jobs:[...]}` / `{ok,deleted}`) |
| `scheduler-tick` | `{}` | `{ok,now,checked,ran,auto}` spustí splatné úlohy + aplikuje retenci + pozorovatel automatické zálohy (volá to bootovací heartbeat). Před prvním odemknutím vrací `{ok,skipped:"ce_locked"}` |
| `update-check` | `{timeout?}` | `{ok,current_version,current_code,latest_version,latest_code,update_available,zipUrl,changelog,notes}` (neoddělené, vrací se okamžitě, `ERR_UPDATE_CHECK` při selhání, viz níže) |
| `backup-batch` | `{packages:[...], ...backup args}` | `{ok,opid}` (detached) zálohuje mnoho aplikací v jedné oddělené operaci, průběh nese `n`/`of`. Selhání jedné aplikace dávku nezastaví. |
| `restore-batch` | `{refs:[...],batch_password?,ssaid_pkgs?, ...restore args}` | `{ok,opid}` (oddělené) obnoví mnoho záloh v jedné oddělené operaci, průběh nese `n`/`of`. Selhání jedné aplikace dávku nezastaví. `batch_password` se zkusí u aplikací, jejichž uložené heslo nefunguje, `ssaid_pkgs` uvádí jediné aplikace, jejichž SSAID se obnoví. |
| `list-volumes` | `{}` | `{ok,volumes:[{path,removable,id?}]}` svazky úložiště pro výběr složky: vnitřní plus vyměnitelná SD karta / USB. |
| `config-export` | `{password,dest?}` | `{ok,opid}` (oddělené) exportuje konfiguraci, úlohy, cíle, přihlašovací údaje a klíče do jednoho souboru šifrovaného heslem pod `.export/` v adresáři záloh, nebo v místním cíli uvedeném v `dest` (cloudový se odmítne). Přihlášení k Telegramu zahrnuto není. |
| `config-import` | `{ref,password}` | `{ok,opid}` (oddělené) sloučí exportovaný konfigurační soubor zpět do tohoto zařízení. Položky se stejným názvem se nahradí importovanými, vše ostatní se zachová. Vlastní šifrovací klíč tohoto zařízení zůstane a importovaný se k němu přidá. |
| `config-exports` | `{dest?}` | `{ok,exports:[{ref,name,size}]}` vypíše šifrované konfigurační soubory dostupné k importu. |
| `wipe-credentials` | `{}` | `{ok,wiped}` odstraní každé uložené přihlášení: hesla cílů, výchozí hesla, remoty rclone, relaci Telegramu a šifrovací klíč zařízení. Cíle, úlohy a zálohy zůstávají. |
| `reset-data` | `{config?,backups?}` | `{ok,reset}` začne od nuly a nelze to vrátit zpět (WebUI žádá o výslovné potvrzení). Maže pouze vlastní stav modulu, jeho přihlašovací údaje a místní složky záloh. Toho, co je uloženo v cloudovém remotu, se nikdy nedotkne. `backups:true` smaže místní složky záloh. `config:true` smaže konfiguraci tohoto modulu, cíle, úlohy, klíče a přihlašovací údaje, včetně přihlášení k rclone a relace Telegramu uložených v tomto zařízení. `reset` uvádí, co bylo vymazáno |
| `pass-set-global` | `{password}` | `{ok,set}` uloží (nebo, s prázdným `password`, vymaže) globální výchozí heslo zálohy, pouze-root a pouze pro zápis, hodnota se nikdy nevrací, `set` říká, zda je nějaké nyní uloženo |
| `pass-set-app` | `{package,password}` | `{ok,set}` uloží nebo vymaže výchozí heslo pro aplikaci (prázdné `password` vymaže), použije se pro ten balíček, když není zadáno výslovné heslo |
| `pass-status` | `{package?}` | `{ok,global,app}` zda je uloženo globální výchozí heslo a, když je zadán `package`, zda má ta aplikace vlastní, pouze booleany, nikdy samotné heslo |
| `log-prune` | `{}` | `{ok,pruned}` prořeže dávno dokončené protokoly operací, omezí auditní stopu a odstraní zastaralé ikony (volá to spouštěcí služba). |
| `sanitize` | `{}` | `{ok,sanitized}` znovu prosadí viditelnost (0755) složek záloh pro každého uživatele Androidu, aby správce souborů mohl otevřít složky, které syrová kopie root nebo záloha před v1.03.2 ponechaly přístupné jen vlastníkovi, a drží tyto složky mimo galerie. |
| `boot-sweep` | `{}` | `{ok,reaped}` uklidí zbytky po záloze, která byla přerušena nebo násilně ukončena (volá to spouštěcí služba), záloha, která selže nebo je zrušena, je už uklizena vlastním workerem. |
| `sysrestore-sweep` / `keystore-vault-apply` | žádné | spouštěcí háky, nejsou určeny k volání agentem: první aplikuje data čekající obnovy-jako-systém, druhý vymění trezor KeyStore připravený pomocí `keystore-restore` |

> Připojení systémových aplikací žijí ve sdíleném flotilovém modulu `/data/adb/modules/vdsysmount`
> (neutrální modul s obsahem, který první připojující VD modul naseje bajtově shodně). Původ
> každého připojení se uchovává pod `vdsysmount/.vdmeta/<sub>/<pkg>` (mimo překrytý strom
> `system/`) a modul se sám zničí, jakmile nezůstane žádné připojení, z kteréhokoli nástroje.

### Pole `progress`

Dotazování `progress` vrací aktuální `progress-<opid>.json` operace. Toto jsou **základní pole**
(`item` odpadne, jakmile operace skončí):

| Pole | Typ | Význam |
|------|-----|--------|
| `opid` | string | id operace |
| `percent` | int | dokončení 0-100 |
| `phase` | string | popisek aktuální fáze |
| `item` | string | typ aktuálně zpracovávané položky |
| `done` | bool | true při koncovém zápisu (finish / dry-run / restore-test) |

Koncový zápis přidá `ok` (bool), `code` (`ERR_NONE` při úspěchu) a někdy `warn`.

Běžící operace může nést také tato **volitelná** aktuální pole. Jsou nepřítomná nebo prázdná, když
nejsou známa, a jsou **vynechána u koncových zápisů** (dokončená dávka si ponechá `n` a `of`):

| Pole | Typ | Význam |
|------|-----|--------|
| `rate` | string | rychlost přenosu, např. `"4.2 MiB/s"` (prázdné = neznámé) |
| `eta` | string | odhadovaný zbývající čas, např. `"1m12s"` (prázdné = neznámé) |
| `n` | int | index aktuální položky (0 = neznámé) |
| `of` | int | celkový počet položek (0 = neznámé) |
| `cur` | string | název aktuální položky (prázdné = žádná) |

Přenosy rclone plní `rate`/`eta` (percent pochází z rclone), lokální zálohy Full plní
`n`/`of`/`cur` a dávka plní `eta` vlastním odhadem. Popisky fází zahrnují fázi zapečetění
kontrolního součtu **`verified`** a, u cloudových přenosů, **`transfer`** a **`mirror <item>`**.

### Argumenty `backup`

```json
{
  "package": "com.example.app",
  "user": 0,
  "mode": "full",                 // full | snapshot | mirror | differential
  "compression": "zstd:10",       // none | lz4 | zstd[:N] | gzip
  "items": ["apk","data","data_de","obb","external","media"],
  "encrypt_data": false,
  "encrypt_apk": false,
  "password": "...",              // nutné, když je encrypt_data nebo encrypt_apk true,
                                  // pokud není uloženo výchozí heslo
  "dest": "local",                // local | <destination id>
  "verify": true,                 // znovu zahashuje každý archiv proti manifestu (výchozí zapnuto pro Full)
  "dry_run": false,               // true = vypíše plán velikosti, nic nezapíše
  "ssaid": false,                 // OPT-IN, viz níže
  "netpolicy": false,             // OPT-IN, zásady sítě dané aplikace
  "manual": false                 // true = jednotlivá interaktivní záloha, ponechá přesně tyto položky.
                                  // vynechání/false dovolí config.app_items (mapa položek pro aplikace) nahradit
                                  // tuto sadu u hromadných, automatických a naplánovaných běhů
}
```

Žádost o šifrování bez hesla, když není uloženo ani výchozí, selže s `ERR_CRYPTO_PASS`. Nic se nezapíše v čistém textu: režim, který nelze šifrovat, úlohu odmítne s `ERR_MIRROR_ENC` nebo `ERR_DIFF_ENC`.

`restore`/`import` berou `{ref}` (adresář zálohy / scan ref). `restore` také přijímá: `"items"`
(podmnožinu typů položek zálohy k obnově, vynechte pro všechny, prázdný seznam se odmítne s
`ERR_RESTORE`), `"test": true` (rozbalí do dočasného adresáře a ověří, bez dotknutí se používané
aplikace), `"password"` pro šifrovanou zálohu, `"ssaid"` a `"netpolicy"` (obojí opt-in) a volby
zdroje instalace `"spoof_installer"` (výchozí z config, nastaví instalátor na Play Store v době
instalace) a `"deep_spoof": true` (pokročilý opt-in, také zfalšuje iniciující balíček a zdroj
balíčku úpravou databáze balíčků, projeví se po restartu), `"as_system": true` (připojí zálohované
APK jako systémovou aplikaci místo jejich instalace, takže se aplikace stane systémovou při
příštím restartu, kdy spouštěcí hák aplikuje zálohovaná data jako obnovu pouze dat, přičemž
šifrovaná data se neodkládají a obnoví se ručně po restartu) a `"data_only": true` (obnoví pouze
data do již přítomné aplikace, používá to onen spouštěcí hák). `sysrestore-sweep` je ten spouštěcí
hák sám (spouštěný ze service.sh při bootu a aplikuje každou čekající obnovu-jako-systém, jakmile
aplikace má uid). `import` bere `"from": "neo" | "databackup"` a, pro šifrovanou Neo zálohu,
`"password"`.

Snapshot nebo mirror se obnovuje podle cíle a balíčku, bez `ref`: pošlete
`{"mode":"snapshot","dest":"<id>","package":"com.example.app","snapshot":"<id>"}` (vynechte
`snapshot` pro nejnovější daného balíčku) nebo
`{"mode":"mirror","dest":"<id>","package":"com.example.app"}`, plus `"user"`, pokud nejde o
vlastníka. Mirror respektuje také `"items"`. Ve sdíleném cíli má každý uživatel Androidu vlastní
Mirror aplikace. `"test": true` je určeno pro zálohu s `ref`, snímek nebo mirror ho odmítne s
`ERR_INVALID_ARGS`. Obnova vše zkontroluje před první změnou: nedostatek místa skončí chybou
`ERR_RESTORE_SPACE`, pokud záloha neobsahuje žádnou z požadovaných `items`, skončí chybou
`ERR_NO_ITEMS`, a v obou případech zůstane aplikace nedotčená.

### Argumenty `schedule-set`

Naplánovaná úloha volí **jeden** cíl a jednu **akci**:

```json
{
  "id": "nightly-games",
  "action": "backup",             // "backup" (výchozí) | "restore"
  "package": "com.example.app",   // jedna aplikace   (NEBO)
  "packages": ["com.a","com.b"],  // sada aplikací   (NEBO)
  "all": true,                    // všechny aplikace nainstalované uživatelem, bez seznamu vyloučených aplikací
  "user": 0,                      // jeden uživatel Androidu k záloze (výchozí 0, vlastník)
  "users": "all",                 // NEBO více uživatelů: "all" (každý uživatel v době běhu) | [0, 10]
  "cron": "daily",                // hourly | daily | weekly
  "at": "02:30",                  // HH:MM
  "mode": "full",
  "dest": "local",
  "keep": 5,
  "items": ["apk","data"],
  "require_wifi": false,          // brána: spouštět jen na Wi-Fi
  "require_charging": false,      // brána: spouštět jen během nabíjení
  "min_battery": 0,               // brána: spouštět jen při baterii >= toto % (0-100)
  "days": [1,2,3,4,5]             // brána: spouštět jen v tyto dny v týdnu (0=neděle)
}
```

Jako cíl zadejte přesně **jeden** z `package`, `packages` nebo `all`. Úloha `backup` si ponechává
obvyklé `mode`/`dest`/`keep`/`items` (vynechte `items` pro vše). Aplikace s vlastní sadou v
konfigurační mapě `app_items` použije místo toho ji. `keep` prořezává jen interní úložiště, takže
kopie, které existují jen v jiném místním cíli nebo na remotu, se neprořezávají. Úloha `restore`
(`action: "restore"`) obnoví **nejnovější** zálohu každé cílové aplikace (nebo
explicitní `ref`) a **přepíše aktuální data aplikace při každém běhu**: je záměrná a volitelná,
takže ji nastavte jen na přímou žádost uživatele.

„Nejnovější“ se hledá v interním úložišti a v nastavených místních cílech, a to jen mezi zálohami
uživatele, pro kterého úloha je. Při zapnutém šifrování je úloha `mirror` odmítnuta s
`ERR_MIRROR_ENC`, pokud neobsahuje `encrypt_data: false` a `encrypt_apk: false`, protože zrcadlo jsou
nešifrované soubory. `schedule-list` označí uloženou úlohu, která by byla odmítnuta, polem `blocked`.

Cílové **uživatele** zadejte buď přes `user` (jedno ID uživatele Androidu, výchozí 0, vlastník)
nebo `users`: pole ID, případně řetězec `"all"` pro pokrytí každého uživatele přítomného
v době běhu, takže pracovní profil přidaný později se stále zálohuje. Úloha spustí jednu
zálohu na uživatele. Nezadáte-li ani jedno pole, použije se vlastník (uživatel 0).

### Brány plánovače

Naplánovaná úloha může nést **volitelné podmínky bran**. Když brána splatné úlohy není
splněna, úloha se **přeskočí a zopakuje při dalším ticku, aniž by se posunul její rozvrh**
(její `last_run` se neorazítkuje, takže se spustí, jakmile je podmínka splněna):

| Pole | Typ | Brána |
|------|-----|-------|
| `require_wifi` | bool | spouštět jen při připojení k Wi-Fi |
| `require_charging` | bool | spouštět jen během nabíjení |
| `min_battery` | int (0-100) | spouštět jen při baterii na této úrovni nebo vyšší |
| `days` | array of int (0-6, 0=neděle) | spouštět jen v tyto dny v týdnu |

Nad rámec toho se vždy uplatní minimální kontrola **tepelné bezpečnosti**: naplánovaná operace
se přeskočí, dokud je zařízení kriticky horké. Každé přeskočení kvůli bráně se zapíše do
auditní stopy jako `op:"scheduler-gated"` s `reason` rovným `wifi` / `charging` / `battery` /
`days` / `thermal`.

### Spolehlivost dávky

Dávka (`backup-batch` s `packages`, `restore-batch` s `refs`) spouští každou aplikaci ve vlastním
subshellu, takže jedna aplikace nemůže poškodit ostatní:

- **`batch_app_timeout`** (konfigurace, sekundy, výchozí `1800`, `0` vypíná): pokud aplikace trvá déle, její strom procesů je ukončen, zaznamená se jako `ERR_TIMEOUT` a dávka pokračuje, takže jedna zaseknutá aplikace nikdy nezmrazí celý běh.
- **Částečný výsledek**: závěrečný zápis obsahuje `ok`, `n` z `of`, přehled `fails` `{code:count}`
  (např. `{"ERR_NO_SPACE":24}`), `failed` (`[{pkg,code}]`, které aplikace selhaly a proč),
  `skipped` (kolik jich bylo vynecháno záměrně, například root manažer) a `free` (volné bajty v
  souborovém systému záloh). Částečná dávka je `ERR_BATCH_PARTIAL`, nikdy slepá chyba.
- **Jeden opakovaný pokus**: aplikace, která selže z přechodného důvodu (neúplný zápis, přerušený
  přenos), se zkusí ještě jednou, než se započítá jako neúspěšná.
- **Tepelné tempo** (konfigurace `thermal_throttle`, ve výchozím stavu zapnuto): mezi aplikacemi se worker pozastaví, aby vychladl, když je zařízení horké, a vydá fázi průběhu `cooling`, takže dlouhý běh zařízení nepřehřeje.
- **Odhad místa před během** (konfigurace `space_preflight`, ve výchozím stavu zapnuto): před
  dávkou do místního cíle se sečtou nekomprimovaná data vybraných aplikací, pokud už překračují
  volné místo v cíli, dávka se předem zastaví s `ERR_NO_SPACE` (plus pole `need`) místo toho, aby
  disk zaplnila v půli cesty. Přeskočeno u streamovaných vzdálených cílů.

### Složky, cloudy a úpravy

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

`path-backup` s `paths` udělá jednu zálohu na složku a `keep` odstraní starší zálohy každé z
nich. Plán s `kind` `files` nebo `adb` nebere aplikaci a `files` odmítne `/data/adb` s
`ERR_JOB_PATH`. `restore-batch` s `cloud` každou položku stáhne, obnoví a staženou kopii
odstraní. Cloudové seznamy ukazují zálohy složek a `/data/adb` s `kind` `path` nebo `adb` a
prázdným `package`. `snapshot-delete` bere úplné `sid` ze `snapshot-list` a varuje pomocí
`WARN_SNAPSHOT_SPACE`, když se místo nepodařilo uvolnit. `remote-info` nikdy nevrací hesla a
`edit` mění jen parametry, které pošlete.

S konfiguračním klíčem `cloud_keep=true` maže `keep` i starší kopie v cloudu nebo v úložišti
snímků. Počítá jen to, co odeslalo toto zařízení, a skončí s `WARN_CLOUD_KEEP`, když se něco
nepodařilo smazat.

### Argumenty `remote-add`

Cloudový cíl je `type:"rclone"` cíl, který pojmenovává `rclone` remote, vytvořte
ten remote nejprve pomocí `remote-add`. `backend` může být **libovolný rclone backend**,
žádný whitelist neexistuje. `remote-add` přijme libovolný název backendu (`dropbox`,
`onedrive`, `box`, `pcloud`, `mega`, `b2`, `s3`, `sftp`, `smb`, `webdav`, `ftp`, `drive`
a ~70 dalších, které rclone podporuje) a `params` se předávají přímo do konfigurace
`rclone` jako dvojice `key=value`. Pole s heslem jsou uložena zatemněná, nikdy v čistém
textu. Běžné backendy a jejich `params`:

```
sftp   : host, port, user, pass           smb  : host, port, user, pass
ftp    : host, port, user, pass           webdav: url, vendor, user, pass
s3     : provider, access_key_id, secret_access_key, endpoint, region
drive  : token, scope                     (token = output of `rclone authorize "drive"`)
```

**OAuth na zařízení (bez PC).** Backendy, které vyžadují přihlášení přes prohlížeč
(Google Drive, Dropbox, OneDrive, Box, pCloud), nepotřebují desktop ani ručně vložený
token. Zavolejte `remote-authorize` s `{backend}`: engine spustí `rclone authorize <backend>`
proti místnímu callback serveru (`127.0.0.1:53682`) a otevře prohlížeč samotného telefonu
na stránce souhlasu poskytovatele přes Android VIEW intent, přičemž vrátí `{ok:true,url}`
(nebo `{ok:false,code:"ERR_AUTHORIZE"}`). Dotazujte `remote-authorize-poll` (`{}`): vrací
`{ok:true,done:false,url}` během čekání a `{ok:true,done:true,token}` jakmile uživatel
potvrdí, tento `token` předejte do `remote-add`. `remote-authorize-cancel` (`{}`) zastaví
probíhající autorizaci (`{ok:true,cancelled:true}`). Ruční vložení výstupu
`rclone authorize "<backend>"` z libovolného počítače je stále podporováno jako záložní řešení.

Google Drive má dvě cesty: tento `drive` remote, nebo volitelnou doprovodnou aplikaci. rclone ukončuje svého
sdíleného klienta OAuth, proto použijte klienta samotného uživatele: předejte `client_id` a `client_secret` do
`remote-authorize` a tytéž dva i v `params` u `remote-add` spolu s tokenem. Token funguje jen s klientem,
který o něj požádal. Obě cesty skončí jako obyčejné cíle.

### Síťová politika

Konfigurační pole `network_policy` řídí, které připojení smějí cloudové přenosy použít: `any`
(výchozí), `wifi`, `mobile` nebo `off` (žádný cloudový přenos). Nastavte je pomocí `config-set`.
Když je `wifi` nebo `mobile`, každý cloudový přenos (nahrávání Full přes `rclone`/Drive,
synchronizace Mirror, záloha/obnova vzdáleného snapshotu `restic`, obnova Mirror) nejprve
zkontroluje aktivní transport a přeruší s `ERR_NET_POLICY`, pokud neodpovídá, jak pro ruční, tak
pro naplánované úlohy. Při `off` se všechny přeruší s tímto kódem. Lokální cíle nejsou nikdy
omezeny.

### Cloudová integrita a kvóta

- **Zapečetění kontrolním součtem (rclone, režim Full).** Po úspěšném kopírování na `rclone`
  remote, se zapnutým `verify`, provede engine vzdálenou kontrolu kontrolních součtů
  (`rclone check`), neshoda ukončí operaci s `ERR_VERIFY`. Backendy, které nesdílejí žádný
  společný hash s lokální stranou, se přeskočí (není to selhání).
- **Kontrola kvóty (cloud, režim Full).** Před nahráváním v režimu Full na remote `rclone`
  engine dotáže volné místo remotu (`rclone about --json`) a odmítne s `ERR_QUOTA`, pokud by se
  záloha nevešla. Remoty, které nehlásí informace o kvótě, se přeskočí. Režim Mirror je delta
  synchronizace a je výjimkou.

### Cloudové binárky (edice `lite`)

Edice `full` má všechny binárky přibalené a nikdy nepotřebuje síť. Edice `lite` vynechává dvě
největší, `rclone` a `restic`, a stáhne je na vyžádání při prvním spuštění cloudové nebo
snapshot akce. `cloud-status` hlásí, zda už jsou přítomny, zda je tato edice umí stáhnout, a
velikost stažení v bytech. `cloud-fetch` běží **odděleně** (dotazujte se na `progress` s jeho
`opid`): stáhne doplněk `rclone`+`restic` pro danou architekturu, ověří jej proti SHA-256
zapečenému v modulu, a nainstaluje jej do runtime cache. Jeho fáze průběhu jsou `downloading`,
`verifying` a `installing`, finální kód je `ERR_NONE` při úspěchu, nebo `ERR_FETCH` (stažení
selhalo) / `ERR_FETCH_VERIFY` (nesouhlasí kontrolní součet, zahozeno) při selhání. V edici
`full` je zbytečný. `backup`/`restore` na cloudový nebo snapshot cíl v edici `lite`, dříve než
jsou binárky přítomny, selže s `ERR_CLOUD_FETCHABLE`, klient by měl nabídnout spuštění
`cloud-fetch` a poté opakovat.

### Kategorie speciálních záloh

`special-categories` hlásí, které celosystémové kategorie zařízení má, `special-backup`
zachytí ty, které předáte v `categories`, a `special-restore` je znovu aplikuje. Kategorie
jsou:

| Kategorie | Co to je | Sémantika obnovy |
|----------|-----------|-------------------|
| `messages` | SMS/MMS | nahrazení provideru (vymazání + extrakce) |
| `rcs` | RCS chat (Google Messages, `bugle_db`), také přenositelně exportován do `rcs.json` | nahrazení dat aplikace (smaže + rozbalí), stejné zařízení |
| `contacts` | kontakty a seznam hovorů | nahrazení provideru (vymazání + extrakce) |
| `wifi` | uložené Wi-Fi sítě | nahrazení provideru (vymazání + extrakce) |
| `bluetooth` | Bluetooth párování | nahrazení provideru (vymazání + extrakce) |
| `calendar` | provider kalendáře (`com.android.providers.calendar`, aplikace + data), také přenositelně exportováno do `calendar.json` | nahrazení provideru (vymazání + extrakce) |
| `wallpaper` | tapeta domovské a zamykací obrazovky plus `wallpaper_info.xml`, uložená surová (binární) | soubory nahrazeny |
| `dns` | režim a specifikátor privátního DNS, načtený z nastavení | idempotentní `settings put` |
| `system_settings` | úplný dump system/global/secure nastavení | **opt-in**, idempotentní `settings put`, přepíše nastavení zařízení |

**`system_settings` je striktně opt-in a při obnově destruktivní.** Stejně jako `ssaid` přepisuje
při obnově celosystémová nastavení, takže je chráněn výslovným souhlasem uživatele a zapsán do
auditní stopy. Uvést kategorii nestačí: volání musí nést také `"system_settings": true`, při
záloze i při obnově, jinak se přeskočí. Nikdy ji nevybírejte ve výchozím stavu, pouze na přímou,
záměrnou žádost uživatele.
Co patří samotnému zařízení, se nikdy nezapisuje: jeho identifikátory, ladění přes USB, ověřování aplikací a stav prvotního nastavení.

### Samostatná záloha cesty

`path-backup` / `path-restore` zálohují a obnovují **libovolnou absolutní cestu**: složku nebo
jeden soubor, na sdíleném úložišti nebo pod `/data`, mimo per-aplikační model. Archiv je zapsán
jako `tar.zst` plus `manifest.json` ve vlastním formátu VDBackup (zapečetěný SHA-256, s RECOVERY
sadou při šifrování) pod `.paths/` v adresáři záloh.

```json
// path-backup
{ "path": "/sdcard/DCIM/Camera", "compression": "zstd:10",
  "encrypt_data": true, "password": "..." }
// path-restore
{ "ref": "<.paths ref>", "confirm": true, "password": "..." }
```

- Zdrojová cesta musí být **absolutní** a pod jedním z povolených kořenů: `/storage/emulated`,
  `/data/media`, `/sdcard`, `/data`, nebo na připojené SD kartě či USB disku (`/storage/<id>`,
  `/mnt/media_rw/<id>`). Cesta, která neexistuje, selže s `ERR_NO_PATH`, cesta mimo povolené
  kořeny nebo cesta obsahující `..` selže s `ERR_BAD_PATH`.
- `path-restore` zapisuje zpět na původní umístění, je tedy destruktivní a vyžaduje
  `"confirm": true`, silně frikční zábrana, jako `special-restore`. `ref`, který není platná
  záloha cesty, selže s `ERR_BAD_REF`.
- **Šifrování** je zapnuté, když je `encrypt_data` true, ve volání nebo v konfiguraci, nebo když
  volání pošle jen `password`. Heslem je `password`, nebo uložené výchozí. Není-li k dispozici ani
  jedno, záloha selže s `ERR_CRYPTO_PASS`, nikdy se nezapíše v čistém textu.
- Oba běží **oddělené**, dotazujte se na `progress` s vráceným `opid`.

### Záloha souborového systému /data/adb

`adb-backup` / `adb-restore` zálohují a obnovují root prostředí pod /data/adb (moduly,
jejich data a konfigurace), řízené línym výběrem stromu (`adb-list` po jedné úrovni, `adb-du`
pro velikost složky na vyžádání).

- Celé nebo výběrové na obou koncích: vynechte `paths` pro vše, nebo předejte zvolené pod-cesty
  (relativní k /data/adb), obnova bere stejné `paths`.
- **Věrnost po souborech:** archiv zachovává kontext SELinux, vlastníka a xattrs každého souboru a
  obnova se na to spoléhá, NIKDY neaplikuje plošný `chcon`, který by zploštil heterogenní
  kontexty /data/adb a rozbil root. `adb-restore` rozbaluje PŘES živý strom, nikdy jej nemaže.
- **Vratné:** než cokoli přepíše, `adb-restore` pořídí snapshot pro rollback přesně těch cest, které
  přepíše (stejná věrnost po souborech), do `.adb_rollback/` mimo /data/adb, nikdy automaticky
  neodstraněný, takže obnovu lze vrátit zpět, a pokud takový snapshot nelze pořídit, raději skončí
  chybou, místo aby nevratně přepsal. Pokud je záloha šifrovaná, je i záložní snímek šifrovaný stejným heslem.
- Sebereference: vlastní výstup zálohy a staging modulu jsou vyloučeny, takže záloha nikdy
  neobsahuje sebe sama.
- `adb-index` vrací uložený výpis souborů zálohy, aby obnova mohla ukázat svůj strom, výběr v UI
  je vyjádřen zcela přes `paths` (plně zaškrtnutá složka je jedna cesta, částečně zaškrtnutá
  sestupuje ke svým zaškrtnutým potomkům, takže seznam vyloučení není potřeba).
- `adb-restore` vyžaduje `"confirm": true` (silně frikční zábrana), oba běží odděleně, dotazujte se na `progress`.

### `keystore-*` (trezor KeyStore)

Aplikace drží tajemství (přihlášení, tokeny) za klíči Android KeyStore, které žijí mimo datovou
složku aplikace. Šifrovaná Úplná záloha a Snímek obsahují klíče a účty aplikace (typ položky
`login`, vypíná se konfiguračním klíčem `app_logins=false`) a obnova je vrátí zpět a každý klíč
vyzkouší. Trezor je pro celé zařízení: na softwarovém backendu (TEESimulator, OhMyKeymint,
TrickyStore) pořídí `keystore-backup` snapshot `/data/misc/keystore` a krypto aktivního backendu
jako jeden celek a `keystore-restore` je vrátí zpět na STEJNÝ backend.

- **Vždy šifrováno:** trezor je surový klíčový materiál, takže `keystore-backup` bez hesla odmítne a
  šifruje pomocí age.
- **Zábrana backendu:** `keystore-restore` odmítne s `ERR_KS_BACKEND_MISMATCH`, když se aktuální backend
  (viz `keystore-info`) liší od toho zaznamenaného v čase zálohy, protože klíče by se pod jiným kořenem KeyMint
  nedešifrovaly.
- **Zámek obrazovky:** keystore obsahuje i klíč, který stojí za zámkem obrazovky. Celá výměna
  proběhne jen tehdy, když je tento klíč v trezoru a v zařízení stejný, což se kontroluje při
  volání a znovu při startu.
- **Vratné + aplikované při startu:** než se cokoli změní, pořídí snapshot aktuálního keystore do
  `.keystore_rollback/` (nikdy automaticky neodstraněný), ověří, že se připravená db otevře
  (`PRAGMA integrity_check`), a nastaví výměnu, kterou `post-fs-data.sh` provede při příštím startu PŘED tím,
  než keystore2 otevře db (přepsání za běhu by ji poškodilo). Operace končí s `WARN_KS_REBOOT`. Pro aplikaci
  restartujte. Pokud je záloha šifrovaná, je i záložní snímek šifrovaný stejným heslem.
- **Proaktivní pojistky:** `keystore-safeguard` (spouštěné při startu přes `service.sh`, vypnutí konfigurací
  `keystore_safeguard=false`) udržuje místní, pouze-root, keep-last-N snapshot v známém dobrém stavu,
  deduplikovaný podle sha, takže chyba udělaná MIMO VDBackup (přepnutí backendu) je vratná přes
  `keystore-safeguard-restore`, aniž byste nejdřív udělali ruční zálohu trezoru. Stejná doktrína jako
  bezpečnostní kopie `.bak` souborů `ssaid`/`packages.xml`, které `xml_edit` už zapisuje před každou úpravou
  systémového XML.

### `update-check`

`update-check` hlásí, zda byla zveřejněna novější verze modulu, aby ji agent (nebo WebUI) mohl
zobrazit. Je to **čtecí sloveso, které se vrací okamžitě**: **není** oddělené, takže není žádné
`opid` k dotazování. WebUI je volá z **Zkontrolovat aktualizace** a samo při otevření, nejvýše
jednou za hodinu. Stahuje zveřejněný manifest aktualizace modulu (URL `updateJson` z
`module.prop`) pomocí přibaleného `curl`, nebo `rclone`, když ten selže, přes HTTP požadavek na
straně root, to běží mimo WebView, a nepodléhá tedy CSP WebUI, a porovnává zveřejněný
`versionCode` s nainstalovaným. Jediným argumentem je volitelný `timeout` v sekundách (výchozí
20).

Při úspěchu vrací:

| Pole | Typ | Význam |
|------|-----|--------|
| `ok` | bool | `true` |
| `current_version` | string | nainstalovaný versionName |
| `current_code` | int | nainstalovaný versionCode |
| `latest_version` | string | zveřejněný versionName |
| `latest_code` | int | zveřejněný versionCode |
| `update_available` | bool | `true`, když je `latest_code` větší než `current_code` |
| `zipUrl` | string | URL zveřejněného zipu |
| `changelog` | string | URL zveřejněného changelogu |
| `notes` | string | poznámky k vydání |

Pokud neexistuje URL `updateJson`, síťový požadavek selže, nebo manifest nelze naparsovat, vrací
`{"ok":false,"code":"ERR_UPDATE_CHECK"}`.

`update-check` pouze **hlásí** dostupnost a poznámky k vydání. Samotnou aktualizaci provádí
vlastní aktualizátor modulu (karta **Aktualizace**) nebo váš root manažer (KernelSU / APatch /
Magisk) přes `updateJson` modulu, nikdy toto sloveso.

## Bezpečnostní zábrany, které váš agent musí respektovat

- **`ssaid` je striktně opt-in (výchozí vypnuto).** Zálohuje / obnovuje
  ANDROID_ID zařízení přepsáním systémového souboru, obnova se uplatní až po restartu, a
  předchozí soubor je vždy nejprve uložen pro rollback. Posílejte `"ssaid": true`
  pouze na přímý, záměrný požadavek uživatele, nikdy ve výchozím stavu.
- **Mutující akce (restore, delete, import) jsou destruktivní** a jsou zalogovány do
  lokální auditní stopy (`logs/audit.jsonl`). Obnova je věrná (wipe-then-extract), takže
  vrátí aplikaci do přesného stavu zálohy. Potvrďte záměr, než je zavoláte.
- **`system_settings` je opt-in a destruktivní, přesně jako `ssaid`.** Jeho obnova
  přepíše celosystémová nastavení, takže jej posílejte jen na přímou žádost uživatele, je chráněn
  výslovným souhlasem a zaznamenán do auditní stopy.
- **Obnova je idempotentní.** Surové obnovy provideru (messages/contacts/wifi/bluetooth/calendar)
  data **nahrazují** místo slučování, data provideru jsou vymazána a archiv je přes ně extrahován,
  takže opakovaná obnova téže zálohy nemůže duplikovat řádky. `dns` a `system_settings` jsou znovu
  aplikovány idempotentním `settings put`.
- **Extrakce archivu je chráněna proti path traversal.** Obnova běží jako root, takže každý archiv
  (restore, import, special-restore, path-restore) je zkontrolován dříve, než se rozbalí a než se
  vymažou data, která nahrazuje: archiv, jehož členové používají absolutní cesty nebo obsahují
  `..`, je odmítnut s `ERR_UNSAFE_ARCHIVE`. Manipulovaný archiv nikdy nemůže uniknout ze svého
  cílového adresáře.
- **Nikdy neoslabujte** zachování (SELinux/uid/gid/režimy/xattr) ani pravidlo APK (APK
  jsou vždy komprimované, nikdy šifrované, pokud není nastaveno `encrypt_apk`).
- Považujte JSON výstup za zdroj pravdy, kontrolujte `ok`/`code`, dotazujte se na `progress`,
  a vynášejte `ERR_*` kódy místo hádání.

Viz [ARCHITECTURE.md](ARCHITECTURE.md) a
[FILE-STRUCTURE.md](FILE-STRUCTURE.md) pro vnitřnosti.

<!-- doc-footer -->

---

> _Tato dokumentace byla vytvořena pomocí Claude (Anthropic) a spravuje ji VD171. Opravy a vylepšení jsou vítány, viz [CONTRIBUTING.md](CONTRIBUTING.md)._
