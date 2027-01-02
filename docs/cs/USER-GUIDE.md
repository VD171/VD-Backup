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

> **Languages:** [English](../USER-GUIDE.md) · [العربية](../ar/USER-GUIDE.md) · Čeština · [Deutsch](../de/USER-GUIDE.md) · [Español](../es/USER-GUIDE.md) · [فارسی](../fa/USER-GUIDE.md) · [Français](../fr/USER-GUIDE.md) · [हिन्दी](../hi/USER-GUIDE.md) · [Bahasa Indonesia](../id/USER-GUIDE.md) · [Italiano](../it/USER-GUIDE.md) · [日本語](../ja/USER-GUIDE.md) · [한국어](../ko/USER-GUIDE.md) · [Nederlands](../nl/USER-GUIDE.md) · [Polski](../pl/USER-GUIDE.md) · [Português](../pt/USER-GUIDE.md) · [Русский](../ru/USER-GUIDE.md) · [Svenska](../sv/USER-GUIDE.md) · [ไทย](../th/USER-GUIDE.md) · [Türkçe](../tr/USER-GUIDE.md) · [Українська](../uk/USER-GUIDE.md) · [Tiếng Việt](../vi/USER-GUIDE.md) · [中文](../zh/USER-GUIDE.md)

---

# Uživatelský průvodce VDBackup

Úplný, přívětivý průchod VDBackup, od instalace modulu přes vytvoření
vaší první zálohy, její obnovu, odeslání do cloudu, naplánování, až po její otevření
na PC o roky později. Pokud jste dříve používali Swift Backup, Neo-Backup nebo
Android-DataBackup, bude vám to povědomé, jen se vše odehrává na jednom
místě, bez čehokoli, co by bylo potřeba "povolit".

## Obsah

- [1. Co je VDBackup](#1-co-je-vdbackup)
- [2. Požadavky](#2-požadavky)
- [3. Instalace a první spuštění](#3-instalace-a-první-spuštění)
- [4. Prohlídka WebUI](#4-prohlídka-webui)
- [5. Vytvoření zálohy](#5-vytvoření-zálohy)
  - [5.1 Výběr toho, co zálohovat](#51-výběr-toho-co-zálohovat)
  - [5.2 Režimy zálohy: Úplná, Snímek, Zrcadlo, Rozdílová](#52-režimy-zálohy-úplná-snímek-zrcadlo-rozdílová)
  - [5.3 Komprese](#53-komprese)
  - [5.4 Šifrování](#54-šifrování)
  - [5.5 Ověřit po záloze a zkušební běh](#55-ověřit-po-záloze-a-zkušební-běh)
  - [5.6 Speciální zálohy (zprávy, seznam hovorů, Wi-Fi, Bluetooth, kalendář, tapeta, DNS, systémová nastavení)](#56-speciální-zálohy-zprávy-seznam-hovorů-wi-fi-bluetooth-kalendář-tapeta-dns-systémová-nastavení)
  - [5.7 Samostatné zálohy složek a souborů](#57-samostatné-zálohy-složek-a-souborů)
  - [5.8 Systémové soubory (/data/adb)](#58-systémové-soubory-dataadb)
  - [5.9 Tajemství aplikací vázaná na zařízení (KeyStore)](#59-tajemství-aplikací-vázaná-na-zařízení-keystore)
  - [5.10 Trezor KeyStore (pokročilé)](#510-trezor-keystore-pokročilé)
  - [5.11 Kontrola uložených záloh na poškození (kontrola integrity)](#511-kontrola-uložených-záloh-na-poškození-kontrola-integrity)
  - [5.12 Import speciálních dat do jiného zařízení](#512-import-speciálních-dat-do-jiného-zařízení)
- [6. Obnova zálohy](#6-obnova-zálohy)
- [7. Cíle: lokální a vzdálené](#7-cíle-lokální-a-vzdálené)
  - [7.1 Záloha vašich nastavení](#71-záloha-vašich-nastavení)
- [8. Plánování a retence](#8-plánování-a-retence)
- [9. Migrace dovnitř: import Neo-Backup a Android-DataBackup](#9-migrace-dovnitř-import-neo-backup-a-android-databackup)
- [10. SSAID (ANDROID_ID zařízení)](#10-ssaid-android_id-zařízení)
- [11. Přenositelnost: otevírání záloh na PC](#11-přenositelnost-otevírání-záloh-na-pc)
- [12. Ovládání VDBackup z AI asistenta](#12-ovládání-vdbackup-z-ai-asistenta)
- [13. Řešení problémů a FAQ](#13-řešení-problémů-a-faq)
- [14. Odinstalace](#14-odinstalace)

---

## 1. Co je VDBackup

VDBackup je root modul s vestavěným WebUI, který zálohuje a obnovuje vaše aplikace
a jejich data. Je navržen jako otevřený, root-native nástupce Swift Backup,
Neo-Backup a Android-DataBackup: jeho cílem je dělat sjednocení toho, co tyto nástroje dělají, na
jednom místě, a dokáže dokonce importovat vaše stávající zálohy Neo-Backup a
Android-DataBackup, takže se můžete přesunout bez ztráty čehokoli.

Klíčový rozdíl oproti běžné zálohovací aplikaci: VDBackup běží **zcela z WebUI vašeho
root manažera**, a modul už je root. Není žádná doprovodná aplikace k
instalaci pro základní funkce, žádná výzva "udělit su" ke schválení, a nic k zapnutí.
Otevřete WebUI, vyberete, co zálohovat, a spustíte to.

Vše, co VDBackup produkuje, používá **standardní formáty** (tar, gzip, zstd, lz4, age,
restic), takže vaše zálohy nikdy nejsou uzamčené do modulu a nikdy nejsou vázané na vaše
konkrétní zařízení. Viz [sekce 11](#11-přenositelnost-otevírání-záloh-na-pc).

## Snímky obrazovky

| Domů | Aplikace | Plán |
|:---:|:---:|:---:|
| ![Domů](../screenshots/cs/home-dark.png) | ![Aplikace](../screenshots/cs/apps-dark.png) | ![Plán](../screenshots/cs/schedule-dark.png) |
| **Cíle** | **Nastavení** | **Protokol aktivity** |
| ![Cíle](../screenshots/cs/destinations-dark.png) | ![Nastavení](../screenshots/cs/settings-dark.png) | ![Protokol aktivity](../screenshots/cs/activitylog-dark.png) |

## 2. Požadavky

- **Rootnuté Android zařízení** spravované pomocí **KernelSU**, **APatch** nebo **Magisk**.
  VDBackup se instaluje jako modul z toho manažera.
- **Android 8.0 nebo novější.**
- Dostatek volného úložiště pro vaše zálohy (lokální zálohy jsou v `/sdcard/VDBackup`, viz
  [sekce 3](#3-instalace-a-první-spuštění)).
- Nic dalšího. Modul přibaluje binárky, které potřebuje (tar, zstd, age, rclone, rsync, ssh,
  restic a několik dalších, edice **lite** stáhne rclone a restic při prvním použití), takže
  **lokální záloha a obnova fungují plně offline**.

Některé jemnozrnné extra funkce (AppOps, SSAID, pár privilegovaných systémových částí) spoléhají na
Android framework, modul je zpracovává interně, s plain-shell fallbackem,
a degradují elegantně, když nejsou na vašem zařízení dostupné.

## 3. Instalace a první spuštění

1. Stáhněte zip nejnovějšího vydání (`VD-Backup-<ver>-<edition>.zip`, který z nich, viz níže).
2. Ve svém manažeru KernelSU / APatch / Magisk flashněte zip modulu jako jakýkoli jiný
   modul.
3. Je použitelný okamžitě, **není potřeba restart**. (Restart vyžadují jen některé obnovy,
   například SSAID, speciální data a trezor KeyStore, a každá sekce na to upozorní.)
4. Otevřete **WebUI** modulu z manažera. To je celé rozhraní.

**Kterou edici stáhnout.** Každé vydání je dodáváno jako několik flashovatelných zip edic, takže si stáhnete jen to, co potřebujete. Vyberte jednu:

- **`VD-Backup-<ver>-universal-full.zip`**: každá architektura CPU a každá binárka zabudovaná, včetně `rclone` (cloudoví poskytovatelé: Google Drive, S3 a 70+ dalších rclone backendů) a `restic` (deduplikované snapshoty). Plně offline, nikdy se nic nestahuje. Funguje na jakémkoli zařízení. Největší stahování.
- **`VD-Backup-<ver>-universal-lite.zip`**: každá architektura, ale **bez** dvou největších binárek
  (`rclone` a `restic`). Nejmenší zip, který funguje na jakémkoli zařízení, stále zvládá lokální
  zálohy a lokální **Zrcadlo** bez jakéhokoli stahování, s přenositelným šifrováním `age`. Při
  prvním použití cloudového cíle (`rclone`) nebo režimu snapshotů (`restic`) nabídne WebUI
  jednorázové stažení onoho malého doplňku pro danou architekturu (ověřeného přes SHA-256) a uloží
  jej do mezipaměti. Poté fungují i tyto funkce.
- **`VD-Backup-<ver>-<abi>-full.zip`** (jedna z `arm64-v8a`, `armeabi-v7a`, `x86`, `x86_64`), jediná architektura s každou binárkou zabudovanou (stejné funkce jako `universal-full`, ale jen pro architekturu vašeho zařízení, takže mnohem menší). Na telefonu s procesorem ARM je to nejmenší stahování ze všech.

Pokud znáte architekturu svého zařízení a chcete vše zabudované, vyberte odpovídající **`<abi>-full`** (většina telefonů je **`arm64-v8a`**). Pokud chcete jeden zip, který funguje na jakémkoli zařízení, a nevadí vám jednorázové stažení ověřené přes SHA-256 při prvním použití cloudových poskytovatelů (`rclone`) nebo snapshotů (`restic`), vyberte **`universal-lite`**. Pokud chcete vše zabudované bez jakéhokoli stahování (offline / obnova) a nejste si jisti architekturou, vyberte edici **full**. Při instalaci si modul ponechá pouze architekturu vašeho zařízení bez ohledu na to, kterou edici flashnete.

Při prvním spuštění modul nasadí výchozí konfiguraci (pouze pokud ještě žádná neexistuje), takže
vaše nastavení jsou zachována napříč aktualizacemi modulu.

**Kde žije stav.** Pracovní data VDBackup (vaše konfigurace, naplánované úlohy, uložené cíle, logy
a auditní stopa a staging oblast) žijí pod:

```
/data/adb/vdbackup/
```

Hesla, cloudová přihlášení a klíč zařízení se uchovávají odděleně, v `/data/misc_ce/0/vdbackup`,
které zůstává zamčené, dokud zařízení po restartu poprvé neodemknete.

**Kde žijí zálohy.** Samotné zálohy jsou zapisovány do úložiště viditelného uživatelem, šifrovaného
přihlašovacími údaji (takže jsou čitelné až po odemčení zařízení, a
přežijí odinstalaci modulu), jedna složka na Android uživatele:

```
/sdcard/VDBackup/            (= /data/media/<user>/VDBackup)
```

Mějte to na paměti ze dvou důvodů: zálohy zabírají místo pod `/sdcard/VDBackup`, a
`/data/adb/vdbackup/logs/` je místo, kam se díváte, když se něco pokazí.

## 4. Prohlídka WebUI

WebUI je uspořádáno do několika záložek:

- **Aplikace**: otevře se přehledem vašich záloh (aplikace, zálohy, složky a naplánované úlohy) a
  pruhem úložiště, který ukazuje, kolik místa zabírají oproti volnému. Pod ním je seznam
  nainstalovaných aplikací (uživatelských a systémových), každá zobrazená se svým skutečným
  jménem, názvem balíčku a ikonou (ikony se načítají líně a jsou cachované, takže seznam zůstává
  responzivní). Tlačítko na řádku aplikaci zálohuje, klepnutí na řádek otevře historii záloh dané
  aplikace, kde můžete obnovit libovolnou předchozí zálohu. Seznam můžete filtrovat podle **stavu
  zálohy**, nezálohováno, zálohováno, nebo aktualizováno od poslední zálohy, a každý řádek nese
  malý odznak svého stavu, takže aplikace, které ještě potřebují zálohu, nebo čerstvou po
  aktualizaci, snadno najdete. **Vybrat** zálohuje několik aplikací najednou.
- **Zálohy**: zálohy, které už máte, každá zobrazující jméno aplikace na jednom řádku a balíček na
  dalším. Klepněte na zálohu, abyste viděli její úplné detaily (verze, datum, velikost, zahrnuté
  položky, počty oprávnění a zařízení, ze kterého pochází). Zde také obnovujete, spouštíte
  restore-test, mažete zálohu nebo importujete zálohy z Neo-Backup nebo Android-DataBackup. Záloze
  můžete také dát název a štítky a podle nich vyhledávat, a pomocí **Připnout** zajistit, že ji
  retence keep-N nikdy neodstraní.
- **Cíle**: spravujte, kam zálohy jdou: lokální úložiště plus jakékoli vzdálené
  cíle, které přidáte (viz [sekce 7](#7-cíle-lokální-a-vzdálené)). Cíl zde můžete
  otestovat, než se na něj spolehnete.
- **Nastavení**: výběr motivu (Systém, Tmavý nebo Světlý), selektor barvy zvýraznění (předvolby,
  vlastní barva nebo reset), selektor jazyka (rozhraní se vykresluje zprava doleva pro arabštinu a
  perštinu), posuvník měřítka rozhraní, kterým táhnutím přeškálujete celé rozhraní (záhlaví, obsah
  a spodní navigace společně) od 85% do 120% (100% je výchozí), pro obrazovky s různou hustotou
  pixelů, výchozí hodnoty pro nové úlohy (výchozí komprese, ověření zapnuto/vypnuto, výchozí
  šifrování), síťová politika pro cloudové přenosy (viz [sekce 7](#7-cíle-lokální-a-vzdálené)),
  automatická záloha a seznam vyloučených aplikací, volba zdroje instalace, výchozí heslo,
  předvolby, kontrola záloh na poškození, export nastavení a reset. Nastavení zapnuto/vypnuto
  používají přepínače ve stylu Androidu.
- **Plán**: vaše naplánované úlohy, formulář pro přidání nové a protokol aktivity (viz
  [sekce 8](#8-plánování-a-retence)).
- **Aktualizace**: vlastní aktualizátor modulu a jeho volby plus **Zkontrolovat aktualizace**,
  které hlásí, zda byla zveřejněna novější verze. Aktualizátor stahuje jen soubory, které se
  změnily, a použije je bez flashování. Spouští se sám při startu a při otevření WebUI a obojí zde
  můžete vypnout. Flashnutí novějšího zipu v root manažeru funguje také.
- **O aplikaci**: verze, odkazy, související moduly VD (See also) a auditní manifest přibalených
  binárních souborů.

Aplikace také sama při každém otevření zkontroluje novější verzi (nejvýše jednou za hodinu) a
banner aktualizace na kartě **Aktualizace** zobrazí, jen když nějaká je, mlčí, když je vše
aktuální nebo jste offline.

Potvrzení a zprávy používají dialogy v aplikaci (ne stará systémová vyskakovací okna), a
obnova nebo import vás požádá o potvrzení, že přepíše aktuální data aplikace, než
pokračuje.

Zálohy a obnovy běží **oddělené** jako root proces na pozadí. Můžete zavřít
WebUI, nebo dokonce zavřít root manažera, a operace pokračuje dál. Když se
vrátíte, WebUI se znovu připojí a ukáže živý průběh s lokalizovaným popiskem fáze. U běžící
úlohy karta průběhu také ukazuje živou rychlost přenosu a odhadovaný zbývající čas, plus
počítadlo položek (například "12 z 40") s názvem aktuální položky. Na
ROMech, které vynášejí shellové notifikace, také dostanete Android notifikaci, když úloha
začne a skončí, tak či tak je karta průběhu v aplikaci spolehlivým ukazatelem.

## 5. Vytvoření zálohy

Základní tok: otevřete **Aplikace**, vyberte aplikaci, zvolte, co zahrnout, vyberte režim,
nastavte kompresi a (volitelně) šifrování, poté spusťte. Průběh se objevuje živě a
notifikace vám řekne, až je hotovo.

Během běhu zálohy nebo obnovení má její karta průběhu tlačítko **Zrušit**. Zrušení zálohy ji
zastaví a odstraní jakoukoli částečnou kopii, kterou začala, takže nezůstane nic napůl zapsaného.
Zrušení obnovení ji také zastaví, ale aplikace může zůstat částečně obnovená, proto vás VDBackup
nejprve varuje, obnovení dokončíte tím, že je spustíte znovu. V obou případech se operace poté
ohlásí jako zrušená a nikdy nezůstane viset.

V dialogu zálohy můžete také zvolit **cíl** této zálohy, místní úložiště nebo libovolný přidaný cloudový/vzdálený cíl, bez předchozí změny výchozího cíle v Nastavení.

VDBackup během zálohy spouští dvě automatické pojistky, obě ve výchozím stavu zapnuté v Nastavení. **"Pozastavit kvůli ochlazení, když se zařízení zahřeje"** nechá dlouhou úlohu nadechnout a počká, až zařízení vychladne, pokud je opravdu horké, takže velká záloha telefon nikdy nepřehřeje, mění se jen tempo, nikdy ne věrnost. **"Před dávkovou zálohou zkontrolovat volné místo"** odhadne, co bude záloha více aplikací potřebovat, a zastaví se na začátku místo v půlce, pokud by se do úložiště nevešla.

Několik dalších přepínačů v Nastavení ladí, jak zálohy probíhají. **"Zahrnout mezipaměti aplikací
do záloh"** je ve výchozím stavu vypnuto, protože mezipaměti si aplikace vytvoří znovu a zálohu
jen zvětšují. **"Časový limit na aplikaci v dávce (sekundy)"** přeskočí aplikaci, která trvá
příliš dlouho, aby zbytek dávky pokračoval (výchozí je 1800, 0 jej vypne). **"Po záloze znovu
otevřít aplikace"** po jednotlivé záloze aplikaci znovu spustí, pokud předtím běžela.

### 5.1 Výběr toho, co zálohovat

Pro každou aplikaci můžete zahrnout libovolnou kombinaci těchto položek:

| Položka | Co to je |
|------|-----------|
| **APK** | Samotná nainstalovaná aplikace (base APK + jakékoli split APK). |
| **data** | Soukromá data aplikace (`/data/data`). To jsou obvyklá "data aplikace". |
| **device-protected data** | Direct-boot / device-protected úložiště (`/data/user_de`). Některé aplikace zde drží nastavení. |
| **external** | Externí data aplikace pod `Android/data`. |
| **OBB** | OBB expanzní soubory aplikace (`Android/obb`), používané některými hrami. |
| **media** | Média aplikace pod `Android/media`. |

Dobrým výchozím nastavením pro "zálohovat tuto aplikaci kompletně" je zahrnout všechny. Pokud
chcete jen data (například k přesunu uložené hry), můžete odznačit APK a
velké OBB/media položky.

VDBackup také zachovává věci, které činí obnovu věrnou: SELinux kontexty,
uid/gid vlastnictví, režimy souborů, rozšířené atributy (xattr) a capabilities.

Některé ROM umožňují zablokovat síť pro jednotlivou aplikaci. **Zahrnout zásady sítě pro
jednotlivé aplikace** v Nastavení tuto volbu zálohuje a při obnově ji znovu použije. Je to
volitelné a ve výchozím stavu vypnuté, stejně jako SSAID.

### 5.2 Režimy zálohy: Úplná, Snímek, Zrcadlo, Rozdílová

VDBackup nabízí čtyři režimy. WebUI předvybírá **Úplná**, což je správná volba
pro většinu lidí.

- **Úplná**: úplná, soběstačná, přenosná záloha zapsaná jako `tar.zst` (nebo
  vámi zvolená komprese). Každé spuštění vytvoří samostatnou zálohu, kterou můžete zkopírovat
  kamkoli a otevřít na PC. Nejlepší pro: čistý, přenosný snapshot aplikace, který můžete
  archivovat a přesouvat. Toto je výchozí a nejpřenositelnější volba.
- **Snímek**: inkrementální a verzovaná, podporovaná `restic`. Každé spuštění přidá nový
  bodový snapshot do repozitáře, ukládá pouze to, co se změnilo, a
  deduplikuje napříč snapshoty. Nejlepší pro: udržování běžící historie aplikace
  bez placení plnou velikostí při každém spuštění.
- **Zrcadlo**: 1:1 synchronizace živých dat do cíle, podporovaná `rclone`/`rsync`. Udržuje cíl
  identický s tím, co je na zařízení právě teď (změněné soubory jsou kopírovány, odebrané soubory
  jsou smazány v cíli). Nejlepší pro: rychlou, vždy aktuální kopii, například do cloudového remotu.
  Všimněte si, že APK je stále uloženo komprimované i v mirroru, nikdy surové. Zrcadlo **není
  šifrované**, jeho soubory zůstávají v cíli čitelné, takže se při zapnutém šifrování odmítne, místo
  aby se zapsalo.
- **Rozdílová**: jen to, co se změnilo od poslední místní zálohy **Úplná**, zapsané jako
  standardní přírůstkový `tar`, komprimovaný stejně jako Úplná, který se na PC otevře i bez restic. Obnova nejprve položí základní Úplnou
  a poté na ni aplikuje rozdíl. Nejlepší pro: rychlé, malé doplnění mezi Úplnými zálohami.
  K dispozici pro místní, nešifrované zálohy (potřebuje přítomnou základní Úplnou a její
  index změn).

### 5.3 Komprese

Pro Úplnou zálohu můžete vybrat kompresi:

- **žádná**: žádná komprese (nejrychlejší, největší).
- **lz4**: velmi rychlá, lehká komprese.
- **zstd**: výchozí, silná rovnováha rychlosti a poměru. Můžete také vybrat úroveň
  (například vyšší úroveň pro menší soubor).
- **gzip**: **"režim kompatibility"**. gzip se otevírá vestavěnými nástroji na
  prakticky jakémkoli počítači a ve většině správců souborů, bez čehokoli extra k instalaci.
  Zvolte toto, když vám nejvíce záleží na tom, abyste mohli archiv otevřít kdekoli.

Pokud nevyberete, VDBackup použije svůj nakonfigurovaný výchozí (zstd na rozumné úrovni).

### 5.4 Šifrování

Šifrování je **volitelné** a přenosné. VDBackup šifruje pomocí **age** s použitím
hesla (scrypt), což bylo zvoleno specificky pro přenositelnost: jakýkoli standardní
`age` nástroj na jakémkoli operačním systému dokáže dešifrovat vaši zálohu jen s heslem.
Šifrování **nikdy** není vázáno na hardwarové klíče vašeho zařízení, takže šifrovaná záloha
se obnoví na jiném zařízení a otevře se na PC.

Když je záloha šifrovaná, jsou **zapečetěná i její metadata**, oprávnění, název aplikace,
velikosti souborů i seznam souborů jsou všechny šifrované, takže kdokoli, kdo získá pouze
soubory (kopie v cloudu, vyjmutá SD karta), se z nich nic nedozví. WebUI přesto vaše šifrované
zálohy stále okamžitě vypíše, protože malý výpisový stub je uchováván šifrovaný klíčem jen pro
dané zařízení a záloha přesunutá na jiné zařízení tam zůstane vypsatelná, jakmile zadáte její
heslo. Ve jménu složky zůstává viditelný pouze název balíčku aplikace, takže zálohy
zůstávají přenositelné a snadno spravovatelné.

Chcete-li použít šifrování, zapněte v Nastavení **Šifrovat data** a při zálohování zadejte heslo.
Pokud je nechcete psát pokaždé, uložte si v Nastavení **Výchozí heslo šifrování**, přičemž aplikace
může mít místo něj vlastní heslo (**Položky a štítky podle aplikace**). Je-li šifrování zapnuté a
žádné heslo není k dispozici, nebo režim nelze šifrovat (Zrcadlo a Rozdílová), záloha se zastaví s
chybou. Nikdy se nezapíše nešifrovaná. Heslo je to, co chrání zálohu, takže zvolte silné, není žádný
hardwarový klíč a žádná zadní vrátka pro obnovu. Při vytváření zálohy ho zadáváte dvakrát, aby vám
překlep nezabránil zálohu otevřít.

**Pravidlo APK (důležité):**

- **APK je vždy uloženo komprimované**, nikdy surové, kvůli úspoře místa.
- **APK není ve výchozím stavu šifrováno**, protože APK aplikace je veřejný obsah.
- Šifrování APK a šifrování dat jsou **nezávislé přepínače**. Zapnutí šifrování dat
  **nešifruje** APK. Pokud specificky chcete šifrovat i APK,
  povolte přepínač šifrování APK explicitně.

### 5.5 Ověřit po záloze a zkušební běh

Dvě bezpečnostní volby vám pomáhají důvěřovat záloze, než se na ni spolehnete:

- **Ověřit po záloze**: po zápisu VDBackup znovu zahashuje každý datový archiv a zkontroluje jej vůči
  manifestu. Toto je **ve výchozím stavu zapnuto pro Úplné** zálohy. Pokud soubor neodpovídá, úloha
  selže s jasnou chybou místo toho, aby vám zanechala tiše poškozenou zálohu.
- **Zkušební běh (pouze odhad)**: naplánuje úlohu a nahlásí velikosti, které by vytvořila, **bez zápisu
  čehokoli**. Použijte to k odhadu místa nebo ke kontrole výběru položek před spuštěním
  skutečné věci.

Když Úplná záloha směřuje na **rclone** remote, VDBackup přidá dvě další pojistky. Provede finální
krok **checksum-verified**, který znovu zkontroluje nahranou kopii proti originálu na remotu a
úlohu nechá selhat (místo aby v cloudu zanechal poškozenou kopii), pokud se neshodují. A před
nahráváním Úplné zálohy zkontroluje **volné místo** remotu a zavčas se zastaví s jasnou chybou **"not
enough space"**, pokud by se záloha nevešla, místo aby remote zaplnil a selhal v půli cesty.
(Kontrola se přeskočí, když remote nehlásí své volné místo nebo nesdílí žádný typ kontrolního součtu.
Samotná záloha přesto proběhne.)

### 5.6 Speciální zálohy (zprávy, seznam hovorů, Wi-Fi, Bluetooth, kalendář, tapeta, DNS, systémová nastavení)

Pod seznamy aplikací v záložce **Zálohy** pokrývají **Speciální zálohy** celosystémová data, která
nejsou vázána na jednu aplikaci. Vyberte kategorie a zálohujte je, jsou archivovány se stejným
zachováním SELinux/xattr a volitelným šifrováním jako zálohy aplikací. Volič **Cíl** v tomto místě
určuje, kam se zapisují a které z nich seznam zobrazí: interní úložiště, nebo lokální složka
přidaná v záložce Cíle, například na SD kartě. Karta musí být vložená a cloudové cíle nejsou pro
speciální zálohy dostupné. Kategorie jsou:

| Kategorie | Co to je |
|----------|-----------|
| **Zprávy (SMS/MMS)** | Vaše textové zprávy. |
| **RCS chat (Google Messages)** | Tvoje RCS chaty z Google Messages, jako surová kopie (obnoví se na stejném zařízení) plus čitelný export. |
| **Kontakty a seznam hovorů** | Vaše kontakty a historie hovorů. |
| **Sítě Wi-Fi** | Vaše uložené Wi-Fi sítě. |
| **Bluetooth** | Vaše Bluetooth párování. |
| **Kalendář** | Provider kalendáře (aplikace a data). Zapíše se také **přenositelný `calendar.json`**, takže vaše události jsou čitelné na PC bez modulu. |
| **Tapeta** | Vaše tapeta domovské a zamykací obrazovky plus `wallpaper_info.xml`, uložená jako surový obrázek. |
| **DNS** | Váš režim a server privátního DNS. |
| **Systémová nastavení** | Úplný dump system, global a secure nastavení zařízení. |

Pro zprávy, seznam hovorů, kontakty a kalendář se zapíše také **přenosná kopie** (otevíratelný JSON),
takže máte kopii napříč zařízeními, kterou si přečtete na PC bez modulu.

**Systémová nastavení jsou opt-in a při obnově přepisují nastavení vašeho zařízení.** Stejně jako
SSAID (viz [sekce 10](#10-ssaid-android_id-zařízení)) je kategorie **Systémová nastavení** tou nejcitlivější: její obnova
přepíše celosystémová nastavení vašeho zařízení, takže je vypnutá, dokud ji záměrně nevyberete,
nejprve vás požádá o potvrzení a je zapsána do protokolu aktivity.
Co patří samotnému zařízení, se nikdy nezapisuje: jeho identifikátory, ladění přes USB, ověřování aplikací a stav prvotního nastavení.

Obnova speciální zálohy přepíše živá systémová data a vyžaduje restart, proto je chráněna výrazným
potvrzením a je spolehlivá na stejném zařízení a ROM. Obnovy jsou **idempotentní**: surové kategorie
(zprávy, kontakty, Wi-Fi, Bluetooth, kalendář) se obnovují **nahrazením** dat místo jejich slučování,
takže dvojí obnova téže zálohy nikdy nevytvoří duplikáty, a DNS a systémová nastavení se jednoduše
znovu aplikují.

### 5.7 Samostatné zálohy složek a souborů

Někdy chcete zálohovat prostou složku nebo soubor, který není aplikací, složku fotoaparátu,
adresář dokumentů, jednu databázi. VDBackup umí zálohovat **libovolnou absolutní cestu** na
sdíleném úložišti, na SD kartě nebo USB disku nebo pod `/data`, se stejným přenositelným formátem
jako záloha aplikace: archiv `tar.zst` plus `manifest.json`, zapečetěný SHA-256, s poznámkou
RECOVERY, když jej zašifrujete. Tyto zálohy cest jsou udržovány zvlášť, pod složkou `.paths` ve
vašem adresáři záloh.

- **Vyberte cestu a zazálohujte ji.** Zdroj musí být absolutní cesta pod jedním z povolených
  umístění (`/storage/emulated`, `/data/media`, `/sdcard`, `/data` nebo připojená SD karta či USB
  disk). Cesty, které se pokoušejí uniknout pomocí `..`, jsou odmítnuty. Stejně tak cesta, kterou by
  později nešlo obnovit: celý kořen úložiště nebo cokoli pod `/data/adb` (k tomu použijte
  [Systémové soubory](#58-systémové-soubory-dataadb)).
- **Obnova zapisuje zpět na původní umístění**, takže je, jako každá obnova, destruktivní a před
  přepsáním čehokoli vás požádá o **potvrzení**.
- Jako zálohy aplikací běží zálohy a obnovy cest **oddělené** s živým průběhem, používají vámi
  zvolenou kompresi a lze je zašifrovat heslem.

### 5.8 Systémové soubory (`/data/adb`)

`/data/adb` je místo, kde váš root manažer uchovává nainstalované moduly, jejich data a jejich
konfiguraci, samotné rootové prostředí. VDBackup to umí zazálohovat, celé nebo zčásti, takže si
svou root sestavu přenesete přes vymazání nebo změnu ROM.

- **Celé, nebo výběrově.** Zazálohujte celé `/data/adb`, nebo otevřete strom souborů a vyberte přesně
  ty složky a soubory, které chcete, napůl zaškrtnutá složka zahrne jen potomky, které jste zaškrtli.
- **Vše zůstává ve vašich rukou.** Strom je neutrální, nic není předvybrané ani skryté, kromě vlastních
  pracovních souborů VDBackupu, které by jinak zálohovaly jen samy sebe. Komprese a šifrování jsou tytéž
  přenositelné volby jako u kterékoli jiné zálohy.
- **Obnova udrží root funkční.** Každý soubor se zapisuje zpět s původním vlastníkem, skupinou, režimem
  a kontextem SELinux, po jednom souboru, přes živý strom (nikdy plošné vymazání), takže odlišné
  kontexty pod `/data/adb` zůstanou zachovány a váš root manažer stále nabootuje.
- **Pokročilé.** Toto se dotýká rootového prostředí přímo. Obnova je destruktivní a žádá vás o potvrzení,
  výběrová obnova zapíše zpět jen cesty, které jste zvolili. Než cokoli přepíše, VDBackup pořídí
  snapshot pro rollback přesně těch cest, kterých se dotkne, uchovaný mimo `/data/adb`, takže obnovu
  lze vrátit zpět, a pokud takový snapshot nelze pořídit, obnova se zastaví, místo aby nevratně přepsala.
  Pokud je záloha šifrovaná, je i záložní snímek šifrovaný stejným heslem.

### 5.9 Tajemství aplikací vázaná na zařízení (KeyStore)

Některé aplikace drží svá nejcitlivější data, přihlášení, tokeny, klíče relací, za klíčem **Android KeyStore** a některé mají **účet** ve vlastním seznamu Androidu. Obojí žije **mimo datovou složku aplikace**. **Šifrovaná záloha** a **Snímek** přenesou i je a obnova je vrátí zpět bez restartu. Každý klíč se pak jednou vyzkouší tak, jak by ho použila sama aplikace, takže výsledek, který vidíte, je ověřený, ne předpokládaný.

Co obnova vrátit nedokáže:

- **Klíče na jiném zařízení.** Klíč vytvořený zabezpečeným hardwarem zařízení funguje jen na zařízení, které ho vytvořilo. VDBackup odstraní ty, které nefungují, aby si aplikace vytvořila nové, a řekne vám, že **se možná budete muset znovu přihlásit**.
- **Klíče vázané na zámek obrazovky** poté, co bylo zařízení zformátováno.
- **Zálohy bez šifrování a Zrcadla.** Klíče a hesla účtů se nikdy nezapisují v čitelné podobě. Chcete-li je zahrnout, zapněte šifrování.
- **Vlastní služby Googlu.** Jejich klíče a účty patří k registraci zařízení.

VDBackup označí aplikaci, která drží tajemství v KeyStore, odznakem **Tajemství KeyStore** v detailech zálohy. Chcete-li klíče a účty vynechat z každé zálohy a obnovy, vypněte **Ukládat přihlášení aplikací (klíče a účty)** v Nastavení.

Na rootnutém zařízení může být backendem KeyStore modul jako TEESimulator, TrickyStore nebo OhMyKeymint. **Přepnutí mezi nimi zneplatní každý klíč vytvořený pod tím předchozím**, což odhlásí každou aplikaci s tajemstvími uloženými v KeyStore, nejen tu, kterou jste obnovili. Pokud se to od zálohy stalo, obnova to řekne jasně. Chcete-li si tato přihlášení udržet přes wipe nebo změnu ROM, **zafixujte jeden backend a nepřepínejte ho**.

### 5.10 Trezor KeyStore (pokročilé)

Klíče každé aplikace už jsou součástí její šifrované zálohy, jak vysvětluje oddíl 5.9. **Trezor
KeyStore** uloží najednou celý keystore zařízení. Je určen pro **softwarový** backend KeyMint
(root modul jako TEESimulator, OhMyKeymint nebo TrickyStore), kde je klíčový materiál na disku.
Najdete ho v pokročilé sekci spolu s /data/adb.

- **Zálohovat trezor.** Pořídí snapshot keystore zařízení (`/data/misc/keystore`) spolu s vlastním krypto
  aktivního backendu. Protože jde o surový klíčový materiál, je trezor **vždy šifrovaný** heslem, které
  si zvolíte. Panel zobrazuje **aktivní backend**, abyste věděli, na čem trezor závisí.
- **Obnovit trezor.** Funguje to jen na **stejném backendu**, pod kterým byl trezor vytvořen.
  Pokud se backend změnil, VDBackup to odmítne a řekne vám to, protože klíče by se už
  nedešifrovaly. Obnova **se uplatní při příštím restartu** (vymění se předtím, než systém otevře
  keystore, takže se databáze nikdy nepřepíše, když se používá), a aktuální keystore se **nejdřív
  uloží snapshotem**, aby šla obnova vrátit. Spolu s ním se vrátí i klíčový materiál backendu.
  Jeho nastavení a váš keybox zůstanou tak, jak jsou teď.
- **Jiný zámek obrazovky.** Keystore zařízení obsahuje i klíč, který stojí za vaším zámkem
  obrazovky. Pokud jste od té doby změnili PIN, gesto nebo heslo, nebo zařízení zformátovali,
  nahrazení všeho by vám mohlo **znemožnit přístup do zařízení**. VDBackup to kontroluje dvakrát,
  když o obnovu požádáte a znovu při startu. V takovém případě vrátí jen klíče nainstalovaných
  aplikací, hned a bez restartu. Trezor vytvořený před v1.31 neuvádí, ke které aplikaci který klíč
  patří, takže se odmítne.
- **Automatické pojistky.** Abyste byli krytí i bez ruční zálohy trezoru, VDBackup udržuje malý
  okruh **snapshotů v známém dobrém stavu** keystore, pořizovaných automaticky při startu (nový
  jen tehdy, když se změnil). Pokud chyba mimo VDBackup, jako přepnutí backendu KeyMint, odhlásí
  vaše aplikace, obnovte pojistku z doby **před** chybou, podle data. Je to lehké (deduplikované,
  keep-last-N). Chcete-li to vypnout, nastavte `keystore_safeguard` na `false` v
  `/data/adb/vdbackup/config.json`.

Je to stejná bezpečnostní doktrína, kterou VDBackup už uplatňuje na ostatní citlivé systémové soubory, jež
upravuje: bajtově přesná záložní kopie `settings_ssaid.xml` a `packages.xml` se zapíše **před** jakoukoli
změnou a uchová se, takže i tyto úpravy jsou vratné.

### 5.11 Kontrola uložených záloh na poškození (kontrola integrity)

Záloha pomůže jen tehdy, když je ve chvíli potřeby stále neporušená. **Zkontrolovat zálohy na
poškození** v Nastavení znovu prověří vaše uložené zálohy proti kontrolním součtům, jež si
VDBackup zaznamenal při zápisu každé z nich, takže tiché poškození, degradace bitů nebo disk,
který se během kopírování zaplnil, se odhalí teď, a ne ve chvíli, kdy se pokusíte obnovit.
Zahrnuje zálohy aplikací, speciální zálohy, zálohy složek, /data/adb a trezoru KeyStore, v interním
úložišti i ve vašich lokálních cílech. Zrcadla její součástí nejsou.

U nešifrované zálohy se každý datový archiv **znovu zahashuje** a každé APK se otestuje na
poškození. Šifrovanou zálohu nelze zahashovat bez jejího hesla, takže se u ní kontrolují prázdné
soubory, a pokud vznikla na tomto zařízení, i chybějící datové archivy. Kontrola běží na pozadí a
vždy doběhne, hlásí, kolik záloh bylo zkontrolováno, kolik prošlo, a vypisuje každou, která
selhala, se souborem, který nesouhlasil, abyste tu vadnou mohli smazat a vytvořit znovu.

### 5.12 Import speciálních dat do jiného zařízení

Speciální záloha (oddíl 5.6) zapisuje přenositelné průvodní soubory `sms`, `calls` a `calendar`,
které si můžete přenést do jiného telefonu, například na SD kartě. **Import (sloučení)** přidá
tyto průvodní soubory do stávajících zpráv, seznamu hovorů a kalendáře nového zařízení přes
providery Androidu, takže své zprávy, historii hovorů a události přesunete mezi zařízeními. Import
je **aditivní**: přidává řádky, místo aby je nahrazoval, takže jeho spuštění proti datům, která už
máte, může vytvořit duplicity, WebUI to řekne, než začnete. Řádek, jehož text obsahuje zalomení
řádku, tímto způsobem importovat nelze, a stejně tak ani řádek, který Android odmítne. Obojí se
přeskočí a započítá, nikdy se tiše nezahodí, a výsledek vám řekne, kolik položek každé kategorie
přišlo a kolik bylo přeskočeno. **Kontakty a RCS nejsou podporovány** importem mezi zařízeními
(kontakty potřebují propojené řádky raw-contact a data, RCS nemá importní API) a jsou hlášeny jako
nepodporované.

## 6. Obnova zálohy

Otevřete záložku **Zálohy**, vyberte zálohu, kterou chcete, a spusťte obnovu. Protože
obnova je destruktivní akce, VDBackup vás nejprve požádá o **potvrzení**, a
zaznamená akci do lokálního auditního logu.

Obnova je **věrná**: VDBackup vymaže aktuální stav aplikace a rozbalí
zálohu, takže je aplikace vrácena do **přesného stavu** zachyceného v té záloze
(včetně vlastnictví, režimů, SELinux kontextů a xattr). Není to sloučení, je to
pravá obnova do bodu v čase zálohy. Protože obnova běží jako root, VDBackup také zkontroluje
každý archiv, než cokoli rozbalí, a odmítne manipulovaný, který se pokouší zapisovat mimo svůj
cíl, takže upravená záloha nikdy nemůže přepsat zbytek vašeho systému.

Užitečné volby obnovy:

- **Restore-test**: rozbalí zálohu do dočasné staging oblasti a ověří ji
  **bez dotknutí se živé aplikace**. Toto je bezpečný způsob, jak potvrdit, že záloha je
  neporušená a obnovitelná, než cokoli přepíšete. Pokud test selže, dostanete
  jasnou chybu a vaše nainstalovaná aplikace zůstane nedotčená.
- **Částečná obnova**: obnovte jen některé z položek, které byly zálohovány. Například obnovte jen
  data aplikace bez přeinstalování APK, nebo obnovte uložené soubory bez velkých OBB/media.
  Vyberte položky, které chcete, na obrazovce obnovy, alespoň jedna musí být zaškrtnutá. Funguje
  to i pro **Zrcadlo**.
- Pro zálohy **Snímek** a **Zrcadlo** obnova čte z verzovaného
  repozitáře, respektive z mirrorované kopie.
- **Zdroj instalace**: ve výchozím nastavení obnovená aplikace hlásí jako svůj zdroj
  instalace **Play Store** (místo toho, aby vypadala jako sideloaded), což je to, co většina
  aplikací a kontrol aplikací očekává. Můžete to vypnout globálně v Nastavení nebo pro
  jednotlivou obnovu, a když je vypnuto, zachová se původní zdroj instalace. Pokročilý
  volitelný přepínač **"zfalšovat iniciující zdroj"** jde dál a také učiní iniciující balíček
  a zdroj balíčku aplikace vypadajícími jako instalované z Play, upravuje systémovou databázi
  balíčků (nejprve zálohovanou) a projeví se po restartu.
- **Obnovit jako systémovou aplikaci**: u aplikace, která byla systémová, zaškrtněte na obrazovce
  obnovy **Obnovit jako systémovou aplikaci**. Místo instalace do `/data` VDBackup připojí
  zálohované APK (a jeho splity) pod `/system`, takže ji systém při **příštím restartu** rozpozná
  jako skutečnou systémovou aplikaci a tehdy se použijí její data. Je potřeba jeden restart a data
  šifrované zálohy se po tomto restartu obnoví ručně. Stejně jako u každé aplikace připojené jako
  systémová zvažte její skrytí pomocí **HMA-OSS** a její přípojné cesty pomocí **SUSFS**.

**Dávková obnova.** Karta **Zálohy** má režim **Vybrat**, stejně jako jej karta Aplikace má pro
dávkové zálohování. Zapněte **Vybrat**, zaškrtněte zálohy, které chcete, pomocí jejich
zaškrtávacích políček a obnovte je všechny najednou. **Odinstalované** zaškrtne zálohy aplikací,
které už v zařízení nejsou. Jeden dialog voleb pokrývá celý výběr: potvrzení přepsání,
restore-test i volba zdroje instalace platí pro každou zálohu, kterou jste vybrali, a obnovují se
jedna po druhé. Pokud některé selžou, výsledek je vyjmenuje.
Každá aplikace se obnoví jen jednou, z nejnovější vybrané zálohy.

**Mazání zálohy.** Otevřete podrobnosti zálohy (nebo historii aplikace) a použijte **Smazat**.
Budete požádáni o potvrzení a smazání se zapíše do protokolu aktivity. Můžete také omezit, kolik
záloh na aplikaci zachovat (retence), aby se staré v interním úložišti automaticky prořezávaly.

**Připojení nainstalované aplikace jako systémové.** Z historie záloh aplikace
**Připojit jako systémovou** připraví APK aplikace do overlay podmodulu VDBackup, aby jej správce root podával
z `/system/app` (nebo `/system/priv-app`), skutečného oddílu `/system` se to nikdy nedotkne. Privilegovaná aplikace také automaticky dostane zapsán svůj seznam povolení privapp-permissions, takže její privilegovaná oprávnění jsou udělena na ROM, které je vynucují.
S **NoMount** na KernelSU se to projeví živě, jinak se to projeví po restartu. Toto nikdy
nezávisí na tom, zda je NoMount nainstalován. Seznam **Připojené systémové aplikace** na kartě Zálohy
ukazuje každou takto připojenou aplikaci, umožňuje jednu odpojit a kontroluje, zda je každá
skutečně skryta v **HMA-OSS**. Po připojení VDBackup navrhne skrýt aplikaci pomocí **HMA-OSS** a její
přípojnou cestu pomocí **SUSFS**, aby systémová aplikace, kterou jste přidali, neprozradila root.

**Nastavení nebo vymazání zdroje instalace nainstalované aplikace.** Z historie záloh aplikace **Zdroj instalace** otevře dialog, který ukazuje, co systém aktuálně eviduje jako instalátora aplikace, a upozorní vás, pokud je aplikace prozrazujícím znakem: systémová aplikace, která stále nese instalátor obchodu, což žádná skutečná systémová aplikace nemá. Zdroj můžete **vymazat** (aby vypadala jako skutečná systémová aplikace) nebo jej **nastavit na Play Store** (aby vypadala nainstalovaná z obchodu). Databáze balíčků se nejprve zálohuje a změna se projeví po restartu. Vymazání zdroje je přirozeným pokračováním připojení aplikace jako systémové.

## 7. Cíle: lokální a vzdálené

Ve výchozím stavu jsou zálohy zapisovány do **lokálního** úložiště, do `/sdcard/VDBackup`.
Vzdálené cíle můžete také přidat v záložce **Cíle**. U lokálního cíle **Procházet** otevře výběr
složky, takže můžete vybrat podsložku místo psaní cesty. Výběr zobrazuje zkratku ke každému
úložnému svazku, takže můžete zálohovat do interního úložiště nebo na vyjímatelnou **SD kartu či
USB disk**. Karta není šifrovaná, takže vám VDBackup připomene, abyste pro ni zapnuli šifrování
záloh. Systémové cesty jako `/data/adb`, které jsou čitelné před prvním odemknutím, jsou
odmítnuty. U **vzdáleného** cíle (cloud nebo rclone remote) je volitelné pole **cesta / podsložka** podsložka
na vzdáleném cíli, kam se zálohy ukládají, například `Backups/Phone`, místo jeho kořene. Nechte ho
prázdné, aby se použil kořen. Každá aplikace uvnitř stále dostane vlastní složku.

Vzdálený transport zpracovávají přibalené nástroje:

- **rclone**: hub pro obrovskou škálu remotů: **SFTP, SMB, WebDAV, FTP, S3,
  Google Drive** a 70+ dalších služeb.
- **rsync**: udržuje **Zrcadlo** synchronizované v lokálním úložišti.
- **restic**: šifrované, deduplikované repozitáře **Snímek** (lokální nebo vzdálené).
- **Telegram**: váš vlastní účet Telegram jako neomezené vzdálené úložiště. Vyberte cíl **Telegram**, přihlaste se jednou (telefon -> kód -> dvoufaktorové heslo, pokud ho máte), a zálohy se nahrají do soukromého kanálu. **Obnovit z Telegramu** na kartě Zálohy stáhne zálohu zpět do tohoto zařízení, kde se obnoví jako každá místní. Obnova na **stejném zařízení** je spolehlivý případ (relace zůstává na tom zařízení).

**Vytvoření cloudového remotu (není potřeba SSH).** V záložce Cíle vyberte
typ cíle **rclone** a použijte **Přidat vzdálené úložiště v cloudu**. Můžete připojit **libovolný rclone
backend**: rozbalovací nabídka nabízí ty oblíbené (**Google Drive, Dropbox, OneDrive,
Box, pCloud, Mega, Backblaze B2, S3, SFTP, WebDAV, FTP, SMB**) plus možnost
**Vlastní (pokročilé)**, kde zadáte jakýkoli jiný typ backendu a jeho parametry `key=value`.
Vyplňte pole (host/user/password, nebo například S3 klíče) a uložte. U poskytovatelů,
kteří vás přihlašují přes prohlížeč (Google Drive, Dropbox, OneDrive, Box, pCloud),
použijte tlačítko **Autorizovat v prohlížeči**: přihlásí vás přes prohlížeč samotného telefonu
a zachytí token automaticky, takže **není potřeba žádné PC** (ruční vložení tokenu stále
funguje jako záloha). Remote se pak objeví v seznamu remotů cíle. Hesla jsou uložena
zatemněná, nikdy v čistém textu. Své remoty můžete vypsat a smazat ze stejného místa.

Dvě pravidla udržují vzdálené použití bezpečné:

- **Přihlašovací údaje zůstávají na šifrovaném úložišti.** Jsou v souborech přístupných jen rootu
  pod `/data/misc_ce/0/vdbackup`, které Android drží zamčené až do prvního odemknutí po restartu.
  Výjimkou je přihlášení zapsané přímo v adrese repozitáře restic: ukládá se s cílem pod
  `/data/adb/vdbackup`.
- **Validujte před použitím.** Použijte test cíle v záložce Cíle k
  potvrzení, že cíl funguje, než na něj namíříte skutečnou zálohu.

**Síťová politika (Wi-Fi vs mobilní data).** V Nastavení vám "Přenosy do cloudu přes" umožňuje
omezit, které připojení smějí cloudové přenosy použít: **Wi-Fi a mobilní data** (výchozí), **Pouze
Wi-Fi**, **Pouze mobilní data** nebo **Vypnuto (bez sítě)**, což zastaví všechny cloudové přenosy.
Když to omezíte, každý cloudový přenos, ruční nebo naplánovaný, nahrávání nebo obnova, nejprve
zkontroluje aktivní připojení a odmítne běžet na nesprávném, takže politika "pouze Wi-Fi" nikdy
nespotřebuje mobilní data. Lokální zálohy nejsou nikdy ovlivněny.

**Ponechte si místní kopii, nebo jděte jen-vzdáleně.** Když záloha jde na vzdálený cíl, který si
VDBackup umí sám vylistovat a stáhnout zpět (Telegram nebo rclone remote), je **ve výchozím stavu
jen-vzdálená**: záloha se nahraje a na tomto zařízení nezůstane nic, což šetří místo a nezanechává
žádnou místní stopu. Záloha odeslaná do jiné místní složky, například na SD kartu, zůstává stejně
tak jen tam. Google Drive přes doprovodnou aplikaci si navíc vždy ponechá místní kopii. Zapněte v
Nastavení **"Ponechat místní kopii, když záloha míří do cíle"**, abyste kopii navíc ponechali i v
zařízení pro okamžitou místní obnovu. Tak či tak můžete vzdálenou zálohu dostat zpět pomocí
**Obnovit z cloudového úložiště** v záložce Zálohy, která vylistuje vaše vzdálené zálohy a stáhne
tu, kterou zvolíte.

**Několik najednou a úpravy.** V **Obnovit z cloudového úložiště** a **Obnovit z Telegramu**
můžete zaškrtnout několik záloh a společně je obnovit nebo smazat. Jsou tam i zálohy složek a
`/data/adb`: jednu stáhněte a pak ji obnovte z její vlastní sekce. Snímky ukazují svou
velikost a lze je smazat, čímž se uvolní i jejich místo v repozitáři. Cíle, cloudové vzdálené
servery a plány mají tlačítko **Upravit**. Heslo ponechané prázdné se nemění.

**Google Drive.** Máte dva způsoby, jak se dostat ke Google Drive:

1. **Přes rclone**: přidejte Drive jako rclone remote jako jakýkoli jiný cíl, bez extra
   aplikace. rclone ukončuje přístup ke Googlu, který sdílejí všichni jeho uživatelé, proto si
   vytvořte vlastní **ID klienta** (zdarma, [postup zde](https://rclone.org/drive/#making-your-own-client-id)) a zadejte ho i s tajným klíčem do
   formuláře remotu. Potom klepněte na **Autorizovat v prohlížeči**, nebo spusťte `rclone authorize "drive" ID SECRET` na počítači a
   vložte token, který vypíše. Bez ID klienta se použije sdílený přístup, dokud ještě funguje.
2. **Přes volitelnou doprovodnou aplikaci**: malá, opt-in aplikace, která zajišťuje přihlášení
   Google a nahrávání na Drive. Instaluje se **pouze když explicitně zvolíte cíl Google Drive s
   doprovodnou aplikací**, nikdy ve výchozím stavu, a jakmile ji přestanete používat, můžete ji
   odinstalovat jako každou jinou. Jednorázová obrazovka souhlasu Google je jediný krok, který se
   děje mimo WebUI. Když je doprovodná aplikace nainstalována, VDBackup vám připomíná, abyste ji
   **vždy skryli pomocí [HMA-OSS](https://github.com/frknkrc44/HMA-OSS)**, aby její přítomnost
   neprozradila root nebo odemčený bootloader, a nabídne, že ji do seznamu
   [HMA-OSS](https://github.com/frknkrc44/HMA-OSS) přidá za vás. VDBackup vám také, když máte
   místní zálohy, připomene skrýt složku se zálohami (/sdcard/VDBackup) pomocí SUSFS ze stejného
   důvodu.

### 7.1 Záloha vašich nastavení

Samotné nastavení VDBackup, tedy cíle, plány, předvolby a uložené přihlašovací údaje, lze zapsat do jednoho souboru a přenést na jiné zařízení nebo obnovit po čisté instalaci. V **Nastavení**, v části **Záloha nastavení**:

- **Exportovat nastavení** zapíše šifrovaný soubor do `VDBackup/.export`, nebo do lokálního cíle,
  který tam zvolíte, například na SD kartu. Vždy vyžaduje heslo, protože soubor obsahuje vaše
  vzdálená hesla.
- **Importovat nastavení** takový soubor načte zpět a sloučí jej s tímto zařízením. Položky se
  stejným názvem se nahradí importovanými, vše ostatní zůstává: vaše další cloudové remoty,
  předvolby a vyloučené aplikace i klíč, který otevírá zálohy vytvořené na tomto zařízení.
- **Vymazat uložené přihlašovací údaje** odstraní v jednom kroku každé uložené přihlášení:
  vzdálená hesla, výchozí hesla, cloudové remoty, relaci Telegramu a šifrovací klíč zařízení. Vaše
  cíle, plány a zálohy zůstanou na místě.

Přihlášení k Telegramu není součástí souboru, takže se na novém zařízení přihlaste znovu.

**Resetovat / začít znovu**, také v Nastavení, vymaže vlastní nastavení tohoto modulu, jeho místní
zálohy, nebo obojí, podle toho, co zaškrtnete. Nelze to vrátit zpět. Reset nastavení odstraní také
cloudová přihlášení uložená v tomto zařízení. Toho, co je uloženo v cloudu, se to nikdy nedotkne.

## 8. Plánování a retence

VDBackup může spouštět zálohy, i obnovy, automaticky podle rozvrhu. V plánovači
definujete úlohu s:

- **cílem úlohy**: jednou aplikací, sadou aplikací nebo **všemi aplikacemi**, které jste si nainstalovali (systémové aplikace nejsou zahrnuty a vyloučené aplikace se přeskočí), a položkami/režimem k použití,
- **uživateli k záloze**: na zařízení s více než jedním uživatelem vyberte konkrétní uživatele
  nebo **Všichni uživatelé** (což pokrývá i uživatele přidaného později, například pracovní
  profil) a úloha pak spustí jednu zálohu na uživatele,
- **akcí**: **Zálohovat** (výchozí) nebo **Obnovit nejnovější**, která obnoví nejnovější zálohu
  každé cílové aplikace v interním úložišti,
- cílem,
- **cron-like rozvrhem**: hodinově, denně nebo týdně, v čase, který zvolíte (HH:MM),
- nastavením **retence**: **ponechat N** nejnovějších záloh každé aplikace, starší jsou
  automaticky prořezávány (jen interní úložiště, viz níže),
- volitelnými **podmínkami spuštění**: jen na **Wi-Fi**, jen během **nabíjení**, jen při
  **minimální úrovni baterie** a jen ve zvolené **dny v týdnu**.

Naplánované úlohy jsou spouštěny bootovacím heartbeatem v modulu: když je úloha
splatná, spustí se, zaznamená čas posledního spuštění, aby se nevyvolala dvakrát, a aplikuje
retenci k prořezání starých záloh. Protože vše běží jako root na pozadí,
naplánované zálohy nepotřebují, aby bylo WebUI otevřené.

**Co retence zahrnuje.** Keep-N pracuje se zálohami v `/sdcard/VDBackup`. Zálohy, které existují
jen na SD kartě, na cloudovém remotu nebo v Telegramu, se neprořezávají, takže staré tam mažte
sami z WebUI, nebo zapněte **Použít "Ponechat posledních N" i na cloudy a snímky** v Nastavení.
Starší se pak mažou i tam a počítá se jen to, co toto zařízení odeslalo od v1.31. Připnuté zálohy
se vždy ponechávají a stejně tak Úplná záloha, kterou ještě potřebuje Rozdílová. Zálohy spuštěné
ručně se prořezávají, jen pokud zapnete **Použít "Ponechat posledních N" i na ruční zálohy**.

**Složky a `/data/adb`.** Úloha může místo aplikací zálohovat jednu nebo více složek, nebo
`/data/adb`. Keep-N pak počítá kopie každé složky, nebo `/data/adb`. Záloha složky spuštěná
ručně také přijme několik složek najednou.

**Podmínky spuštění (brány).** Naplánovaná úloha může nést podmínky, které musí být splněny, aby
se spustila: jen Wi-Fi, jen nabíjení, minimální úroveň baterie a konkrétní dny v týdnu. Když je
úloha splatná, ale podmínka není splněna, úloha se **přeskočí a zkusí znovu při další kontrole**.
Její rozvrh se neposune, takže se spustí, jakmile je podmínka splněna. Vestavěná kontrola tepelné
bezpečnosti také přeskočí naplánovanou úlohu, dokud je zařízení příliš horké. Každé takové
přeskočení se zaznamená do protokolu aktivity.

**Naplánovaná obnova přepisuje při každém běhu.** Úloha **Obnovit nejnovější** při každém
spuštění znovu obnoví nejnovější zálohu každé cílové aplikace a obnova je destruktivní: při
každém běhu **přepíše aktuální data aplikace** nejnovější zálohou. Je to záměrné a volitelné,
zvolte ji jen tehdy, když chcete cíle držet na jejich nejnovější záloze.

**Automatická záloha při instalaci/aktualizaci.** V Nastavení můžete zapnout **automatickou
zálohu**: stejný heartbeat na pozadí si všimne aplikací, které byly nově nainstalovány nebo
aktualizovány, a zálohuje je za vás (s retencí keep-N). První běh pouze zaznamená, co je
nainstalováno, takže její zapnutí nikdy nezálohuje celé zařízení najednou.

**Vyloučené aplikace (blocklist).** Rovněž v Nastavení můžete vyloučit aplikace, které nikdy
nechcete zálohovat automaticky nebo podle rozvrhu, můžete jich přidat několik najednou (vícenásobný výběr) a vyloučené aplikace jsou oběma přeskočeny.

**Předvolby zálohy.** Také v Nastavení si můžete uložit pojmenované předvolby, sady položek k zahrnutí, třeba jen APK nebo APK + OBB, a jednu vybrat v dialogu zálohy, aby se výběr položek vyplnil najednou.

**Položky zálohy pro aplikace.** Také v Nastavení můžete zvolit přesně, které položky každá aplikace zálohuje v hromadných, automatických a naplánovaných zálohách, například jen APK, nebo APK + OBB. Jednotlivá ruční záloha vám stále umožní výběr, počínaje sadou aplikace. Aplikace, které zde nenastavíte, zálohují vše.

**Štítky aplikací.** Klepnutím na aplikaci v Nastavení (Položky a štítky podle aplikace) jí
přidělíte volné popisky, například hry nebo práce. Nad seznamem aplikací se pak vaše štítky objeví
jako přepínatelné odznaky: klepnutím na jeden nebo více zobrazíte aplikace nesoucí kterýkoli z
nich a zálohujete celou skupinu najednou. Ke štítkům se dostanete i z karty Aplikace: klepněte na
aplikaci a pak na Položky a štítky. Na stejném místě je i **Poznámka** k aplikaci s volným textem.

**Protokol aktivity.** Záložka Plán má tlačítko **Zobrazit protokol aktivity**, které otevře celou
obrazovku (okamžitě) zobrazující lokální auditní stopu, zálohy, obnovy, mazání, naplánované
a automatické běhy a prořezávání, od nejnovějších. Akce **Exportovat protokol** uloží soubor
protokolu (ve složce záloh), který můžete přiložit ke zpětné vazbě nebo hlášení chyby.

## 9. Migrace dovnitř: import Neo-Backup a Android-DataBackup

Pokud přicházíte z Neo-Backup nebo Android-DataBackup, nemusíte začínat
znovu. Ze záložky **Zálohy** můžete **importovat** své stávající zálohy:

1. Nasměrujte VDBackup na umístění vašich stávajících záloh Neo-Backup nebo Android-DataBackup
   (import-scan vypíše, co tam najde).
2. Zvolte, které zálohy importovat.
3. Spusťte import. Jako jiné dlouhé operace běží oddělený s živým průběhem.

**Heslem šifrované zálohy Neo-Backup jsou podporovány.** AES-256 šifrované zálohy
Neo-Backup lze importovat, jste **vyzváni k zadání hesla**, když je
potřeba, a heslo je použito pouze k dešifrování, nikdy uloženo v příkazové řádce.

## 10. SSAID (ANDROID_ID zařízení)

SSAID je per-aplikační `ANDROID_ID`, identifikátor na úrovni zařízení, který některé aplikace čtou.
VDBackup jej dokáže zálohovat a obnovit, ale toto je ta nejcitlivější věc, které se
dotýká, takže je zpracována s extra péčí:

- **Je VOLITELNÉ a ve výchozím stavu VYPNUTÉ.** VDBackup **nikdy** nezachytí ani neobnoví
  SSAID, pokud to pro danou úlohu explicitně nezapnete. WebUI zobrazuje jasně
  označené, zvýrazněné oznámení "Optional" všude, kde se SSAID objevuje (backup a
  restore), a zůstává vypnuté, dokud se nepřihlásíte.
- **Při obnově se uplatní až po restartu.** Android settings provider cachuje
  tyto hodnoty, takže obnovené SSAID nabude účinnosti až po restartu zařízení.
  Před otevřením obnovené aplikace restartujte zařízení: otevřená dříve se zaregistruje s novým ID.
- **Předchozí hodnota je vždy nejprve zálohována.** Před přepsáním jakéhokoli SSAID
  VDBackup zkopíruje živý `settings_ssaid.xml` byte-za-bytem do zálohy s časovým razítkem
  (která není nikdy automaticky smazána). Pokud tuto bezpečnostní kopii nelze vytvořit, přepsání
  se neuskuteční. K rollbacku obnovte ten uložený soubor a restartujte.

**Doporučení:** nechte SSAID vypnuté, pokud specificky nevíte, že ho potřebujete (
například konkrétní aplikaci, která se klíčuje k ID zařízení a kterou migrujete
záměrně). Pro běžné zálohy aplikací a dat ho nepotřebujete.

## 11. Přenositelnost: otevírání záloh na PC

Vaše zálohy **nejsou uzamčené do tohoto modulu** a **nikdy nejsou vázané na hardware**.
Vše používá standardní formáty, takže zálohu můžete otevřít na Windows, macOS nebo Linux
bez nainstalovaného VDBackup.

Složka Úplné zálohy obsahuje `manifest.json` (zdroj pravdy popisující každý soubor, verzi aplikace
a původního vlastníka/kontext), APK jako `*.apk.zst`, a datové archivy jako `<item>.tar.zst` (nebo
`.tar.gz`, `.tar.lz4`, nebo prostý `.tar` bez komprese), volitelně s koncovým `.age`, když jsou
šifrované.

Jak otevřít jednu na PC, ve zkratce:

- **Dešifrujte** (pouze pokud soubor končí na `.age`) standardním nástrojem `age` a svým heslem.
- **Dekomprimujte a rozbalte**: `.tar.zst` pomocí `zstd` a poté `tar`, `.tar.gz` pomocí `tar`
  přímo, `.tar.lz4` nástrojem `lz4` (`lz4 -d`) a poté `tar`. APK je jen zstd-komprimované APK,
  takže dekomprese `base.apk.zst` vám dá normální instalovatelné `base.apk`.
- **Rozdílové** zálohy potřebují Úplnou, ze které vznikly, uvedenou v `base` uvnitř
  `manifest.json`. Nejprve rozbalte Úplnou a přes ni rozdílovou, obě pomocí GNU tar a
  `--listed-incremental=/dev/null`. Bez této volby se vrátí soubory smazané od Úplné zálohy.
- Zálohy z **Telegramu** se stahují jako jeden `<package>__<date>_<version>.vdb.tar`. Rozbalte jej
  pomocí `tar` a máte běžnou složku zálohy.
- Repozitáře **Snímek** se otevírají standardním nástrojem `restic` a heslem repozitáře.

Každá šifrovaná záloha se dodává s poznámkou **RECOVERY** obsahující přesné
copy-paste příkazy pro Windows, macOS a Linux. Viz
[`../module/etc/RECOVERY.md`](RECOVERY.md) pro úplnou sadu krok za krokem.

Všimněte si, že SELinux kontexty, uid/gid a režimy jsou uloženy uvnitř taru a jsou
správně znovu aplikovány, pouze když obnovujete na Androidu, na PC stále dostanete všechny své soubory,
jen bez vynucování Android-specifického vlastnictví.

## 12. Ovládání VDBackup z AI asistenta

VDBackup je postaven tak, aby byl přívětivý k AI asistentům a agentům, nejen k lidem. WebUI
je jen jedním klientem malého JSON API, agent dokáže spravovat **každou** akci
modulu bezhlavě přes to samé API (každý příkaz vrací jeden JSON
objekt, dlouhé operace běží oddělené a vy se dotazujete na jejich průběh, a platí stejné bezpečnostní
zábrany, SSAID zůstává opt-in, mutující akce zůstávají potvrzené a auditované).

Pokud chcete, aby asistent spouštěl vaše zálohy a obnovy za vás, nasměrujte jej na
[`AI-AGENTS.md`](AI-AGENTS.md), který dokumentuje úplnou řídicí plochu: command
kontrakt, každý verb s jeho argumenty a návratovou hodnotou, a bezpečnostní pravidla, která
agent musí respektovat.

## 13. Řešení problémů a FAQ

**Kde jsou logy?** Pod stavovým adresářem modulu,
`/data/adb/vdbackup/logs/`. Živý průběh běžící operace je v
`progress-<opid>.json`, a **auditní stopa** mutujících akcí (restore, delete,
import, změny SSAID) je v `audit.jsonl`.

**Záloha/obnova se zdá zaseknutá nebo jsem zavřel WebUI.** Operace běží oddělené, takže
zavření WebUI je nezastaví. Znovu otevřete WebUI a znovu se připojí k jakékoli
běžící operaci a ukáže aktuální průběh.

**Dostal jsem zprávu `ERR_...`.** Chyby jsou hlášeny s jasným kódem. Pár běžných:
- `ERR_VERIFY`, zapsaný archiv neodpovídal svému hashi v manifestu (verifikace
  zachytila špatnou zálohu). Spusťte zálohu znovu.
- `ERR_RESTORE_TEST`, restore-test selhal, záloha se nerozbalila/neověřila
  čistě a vaše živá aplikace zůstala nedotčená.
- `ERR_UNSAFE_ARCHIVE`, archiv byl odmítnut, protože se pokusil zapisovat mimo svůj cílový
  adresář (absolutní cesty nebo `..`). To vás chrání před manipulovanou zálohou, nic nebylo
  zapsáno.
- `ERR_QUOTA`, cloudový remote neměl dost volného místa pro nahrávání Úplné zálohy, záloha byla
  zastavena dřív, než se cokoli nahrálo.
- `ERR_CRYPTO_PASS`, šifrování je zapnuté, ale heslo nebylo zadáno ani uloženo, nebo je zadané heslo
  chybné.
- `ERR_DEST_AUTH`, cíl odmítl přihlášení. U SD karty nebo USB disku zkontrolujte, zda jsou vložené.
- `ERR_DEST_UNREACH` nebo `ERR_DEST_TIMEOUT`, cíl je nedostupný, nebo mu odpověď trvala příliš
  dlouho. Zkontrolujte síť a adresu.
- `ERR_DEST_DENIED` nebo `ERR_DEST_PATH`, přihlášení funguje, ale danou složku nelze použít: chybí
  oprávnění, nebo složka neexistuje.
- `ERR_RESTORE_SPACE`, pro obnovu není dost volného místa. Kontroluje se to jako první, takže se nic
  nezměnilo.
- `ERR_NO_ITEMS`, záloha neobsahuje žádnou z položek, které jste vybrali.
- `ERR_MIRROR_ENC`, Zrcadlo nelze šifrovat. Pro šifrovanou zálohu použijte režim Úplná nebo Snímek.
- `ERR_DEST_EXISTS` nebo `ERR_REMOTE_EXISTS`, tento název už používá jiný cíl nebo remote.
- `WARN_SNAPSHOT_PARTIAL`, snímek byl uložen bez některých souborů, které se nepodařilo přečíst.
- `ERR_CANCELLED`, operaci jste zrušili.
- `ERR_WORKER_DIED`, operace se zastavila dříve, než mohla doběhnout, často proto, že zařízení
  docházela paměť. Spusťte ji znovu.

**Můj vzdálený cíl selhává.** Použijte **test** cíle v záložce Cíle
k validaci přihlašovacích údajů a konektivity. Pamatujte, že pouze cloudové cíle potřebují
síť, lokální záloha/obnova je plně offline.

**Volá něco z tohoto domů nebo stahuje za běhu?** Nikomu nehlásí nic o vás ani o vašich zálohách.
Kromě cloudových cílů, které si nastavíte, používá síť ke dvěma věcem. Kontroluje aktualizace
modulu a instaluje je, přičemž automatickou instalaci lze vypnout v záložce **Aktualizace**. Jen v
edici **lite** jednorázově stáhne `rclone` a `restic`, poté co s tím souhlasíte.

**Obnoví se moje záloha na jiném telefonu?** Ano, zálohy jsou přenosné a nejsou
vázané na hardware zařízení. (SSAID je jediná výjimka specifická pro zařízení, a je opt-in
a uplatní se po restartu, viz [sekce 10](#10-ssaid-android_id-zařízení).)

**Moje šifrovaná záloha se neotevře, heslo je ztracené.** Není žádná zadní vrátka
pro obnovu, záměrně, heslo je to, co chrání zálohu. Uchovejte je v bezpečí.

## 14. Odinstalace

Odinstalujte VDBackup jako kterýkoli jiný modul ze správce KernelSU / APatch / Magisk. Odinstalace **zachová vaše nastavení** a odstraní jen přechodný stav, takže pozdější přeinstalace převezme vaši konfiguraci, cíle a plány. Ponechá vaše zálohy v `/sdcard/VDBackup` (standardní formáty, otevíratelné na PC bez modulu), vaši konfiguraci v `/data/adb/vdbackup` a vaše uložené přihlašovací údaje, rclone.conf a klíč age v úložišti šifrovaném přihlašovacími údaji `/data/misc_ce/0/vdbackup` (zamčeno až do prvního odemknutí). Chcete-li některý z nich také odstranit, smažte po odinstalaci příslušný adresář ručně.

<!-- doc-footer -->

---

> _Tato dokumentace byla vytvořena pomocí Claude (Anthropic) a spravuje ji VD171. Opravy a vylepšení jsou vítány, viz [CONTRIBUTING.md](CONTRIBUTING.md)._
