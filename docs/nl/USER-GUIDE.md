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

> **Languages:** [English](../USER-GUIDE.md) · [العربية](../ar/USER-GUIDE.md) · [Čeština](../cs/USER-GUIDE.md) · [Deutsch](../de/USER-GUIDE.md) · [Español](../es/USER-GUIDE.md) · [فارسی](../fa/USER-GUIDE.md) · [Français](../fr/USER-GUIDE.md) · [हिन्दी](../hi/USER-GUIDE.md) · [Bahasa Indonesia](../id/USER-GUIDE.md) · [Italiano](../it/USER-GUIDE.md) · [日本語](../ja/USER-GUIDE.md) · [한국어](../ko/USER-GUIDE.md) · Nederlands · [Polski](../pl/USER-GUIDE.md) · [Português](../pt/USER-GUIDE.md) · [Русский](../ru/USER-GUIDE.md) · [Svenska](../sv/USER-GUIDE.md) · [ไทย](../th/USER-GUIDE.md) · [Türkçe](../tr/USER-GUIDE.md) · [Українська](../uk/USER-GUIDE.md) · [Tiếng Việt](../vi/USER-GUIDE.md) · [中文](../zh/USER-GUIDE.md)

---

# VDBackup-gebruikershandleiding

Een complete, vriendelijke rondleiding door VDBackup, van het installeren van de module tot
het maken van je eerste back-up, het herstellen ervan, het naar de cloud sturen, het inplannen
en het jaren later openen op een pc. Als je eerder Swift Backup, Neo-Backup of
Android-DataBackup hebt gebruikt, zal dit vertrouwd aanvoelen, alleen gebeurt alles op één
plek, met niets om te "toestaan".

## Inhoudsopgave

- [1. Wat VDBackup is](#1-wat-vdbackup-is)
- [2. Vereisten](#2-vereisten)
- [3. Installeren en eerste keer draaien](#3-installeren-en-eerste-keer-draaien)
- [4. De WebUI-rondleiding](#4-de-webui-rondleiding)
- [5. Een back-up maken](#5-een-back-up-maken)
  - [5.1 Kiezen wat je back-upt](#51-kiezen-wat-je-back-upt)
- [5.2 Back-upmodi: Volledig, Momentopname, Spiegel,
  Differentieel](#52-back-upmodi-volledig-momentopname-spiegel-differentieel)
  - [5.3 Compressie](#53-compressie)
  - [5.4 Versleuteling](#54-versleuteling)
  - [5.5 Verifiëren na back-up en proefrun](#55-verifiëren-na-back-up-en-proefrun)
  - [5.6 Speciale back-ups (berichten, belgeschiedenis, Wi-Fi, Bluetooth, agenda, achtergrond, DNS, systeeminstellingen)](#56-speciale-back-ups-berichten-belgeschiedenis-wi-fi-bluetooth-agenda-achtergrond-dns-systeeminstellingen)
  - [5.7 Zelfstandige back-ups van mappen en bestanden](#57-zelfstandige-back-ups-van-mappen-en-bestanden)
  - [5.8 Systeembestanden (/data/adb)](#58-systeembestanden-dataadb)
  - [5.9 App-geheimen gebonden aan het apparaat (KeyStore)](#59-app-geheimen-gebonden-aan-het-apparaat-keystore)
  - [5.10 KeyStore-kluis (geavanceerd)](#510-keystore-kluis-geavanceerd)
  - [5.11 Opgeslagen back-ups op corruptie controleren (integriteitssweep)](#511-opgeslagen-back-ups-op-corruptie-controleren-integriteitssweep)
  - [5.12 Speciale gegevens naar een ander apparaat importeren](#512-speciale-gegevens-naar-een-ander-apparaat-importeren)
- [6. Een back-up herstellen](#6-een-back-up-herstellen)
- [7. Bestemmingen: lokaal en op afstand](#7-bestemmingen-lokaal-en-op-afstand)
  - [7.1 Je instellingen back-uppen](#71-je-instellingen-back-uppen)
- [8. Inplannen en retentie](#8-inplannen-en-retentie)
- [9. Inmigreren: Neo-Backup en Android-DataBackup importeren](#9-inmigreren-neo-backup-en-android-databackup-importeren)
- [10. SSAID (apparaat-ANDROID_ID)](#10-ssaid-apparaat-android_id)
- [11. Overdraagbaarheid: back-ups openen op een pc](#11-overdraagbaarheid-back-ups-openen-op-een-pc)
- [12. VDBackup aansturen vanuit een AI-assistent](#12-vdbackup-aansturen-vanuit-een-ai-assistent)
- [13. Problemen oplossen en FAQ](#13-problemen-oplossen-en-faq)
- [14. Verwijderen](#14-verwijderen)

---

## 1. Wat VDBackup is

VDBackup is een root-module met een ingebouwde WebUI die je apps en hun gegevens back-upt en
herstelt. Het is ontworpen als de open, root-native opvolger van Swift Backup, Neo-Backup en
Android-DataBackup: het beoogt de vereniging te doen van wat die tools doen, op één enkele
plek, en het kan zelfs je bestaande Neo-Backup- en Android-DataBackup-back-ups importeren,
zodat je kunt overstappen zonder iets te verliezen.

Het belangrijkste verschil met een gewone back-up-app: VDBackup draait **volledig vanuit de
WebUI van je root-beheerder**, en de module is al root. Er is geen begeleidingsapp te
installeren voor de kernfuncties, geen "su verlenen"-prompt om goed te keuren en niets om in
te schakelen. Je opent de WebUI, kiest wat je back-upt en voert het uit.

Alles wat VDBackup produceert gebruikt **standaardformaten** (tar, gzip, zstd, lz4, age,
restic), zodat je back-ups nooit vastzitten aan de module en nooit gebonden zijn aan jouw
specifieke apparaat. Zie [sectie 11](#11-overdraagbaarheid-back-ups-openen-op-een-pc).

## Schermafbeeldingen

| Start | Apps | Planning |
|:---:|:---:|:---:|
| ![Start](../screenshots/nl/home-dark.png) | ![Apps](../screenshots/nl/apps-dark.png) | ![Planning](../screenshots/nl/schedule-dark.png) |
| **Bestemmingen** | **Instellingen** | **Activiteitenlogboek** |
| ![Bestemmingen](../screenshots/nl/destinations-dark.png) | ![Instellingen](../screenshots/nl/settings-dark.png) | ![Activiteitenlogboek](../screenshots/nl/activitylog-dark.png) |

## 2. Vereisten

- **Een geroot Android-apparaat** beheerd door **KernelSU**, **APatch** of **Magisk**.
  VDBackup wordt als module geïnstalleerd vanuit die beheerder.
- **Android 8.0 of nieuwer.**
- Voldoende vrije opslag voor je back-ups (lokale back-ups staan in `/sdcard/VDBackup`, zie [sectie
  3](#3-installeren-en-eerste-keer-draaien)).
- Niets anders. De module bundelt de binaries die ze nodig heeft (tar, zstd, age, rclone, rsync,
  ssh, restic en nog een paar, de **lite**-editie haalt rclone en restic op bij het eerste gebruik),
  zodat **lokale back-up en herstel volledig offline werken**.

Enkele fijnmazige extra's (AppOps, SSAID, een paar bevoorrechte systeemonderdelen) steunen op
het Android-framework, de module behandelt deze intern, met een pure-shell-fallback, en ze
degraderen gracieus wanneer ze op jouw apparaat niet beschikbaar zijn.

## 3. Installeren en eerste keer draaien

1. Download de nieuwste release-zip (`VD-Backup-<ver>-<edition>.zip`, zie hieronder welke).
2. Flash in je KernelSU-/APatch-/Magisk-beheerder de module-zip zoals elke andere module.
3. Het is onmiddellijk bruikbaar, **geen herstart nodig**. (Alleen sommige herstelacties vragen erom,
   zoals SSAID, speciale gegevens en de KeyStore-kluis, en elke sectie vermeldt dat.)
4. Open de **WebUI** van de module vanuit de beheerder. Dat is de volledige interface.

**Welke editie je downloadt.** Elke release wordt geleverd als meerdere flashbare zip-edities,
zodat je alleen downloadt wat je nodig hebt. Kies er een:

- **`VD-Backup-<ver>-universal-full.zip`**: elke CPU-architectuur en elke binary ingebouwd,
  inclusief `rclone` (cloudproviders: Google Drive, S3 en 70+ andere rclone-backends) en
  `restic` (gededupliceerde snapshots). Volledig offline, er wordt nooit iets gedownload.
  Werkt op elk apparaat. Grootste download.
- **`VD-Backup-<ver>-universal-lite.zip`**: elke architectuur, maar **zonder** de twee grootste
  binaries (`rclone` en `restic`). De kleinste zip die op elk apparaat werkt, doet nog steeds lokale
  back-ups en een lokale **Spiegel** zonder download, met overdraagbare `age`-versleuteling. De
  eerste keer dat je een cloud-bestemming (`rclone`) of snapshot-modus (`restic`) gebruikt, biedt de
  WebUI aan die kleine architectuurspecifieke add-on eenmalig te downloaden (geverifieerd met
  SHA-256) en te cachen. Daarna werken die functies ook.
- **`VD-Backup-<ver>-<abi>-full.zip`** (een van `arm64-v8a`, `armeabi-v7a`, `x86`, `x86_64`), één
  enkele architectuur met elke binary ingebouwd (dezelfde functies als `universal-full` maar alleen
  voor de architectuur van jouw apparaat, dus veel kleiner). Op een ARM-telefoon is dit de kleinste
  download van allemaal.

Als je de architectuur van je apparaat kent en alles ingebouwd wilt, kies dan de bijpassende
**`<abi>-full`** (de meeste telefoons zijn **`arm64-v8a`**). Als je één zip wilt die op elk apparaat
werkt en een eenmalige, met SHA-256 geverifieerde download bij het eerste gebruik van cloudproviders
(`rclone`) of snapshots (`restic`) geen bezwaar vindt, kies dan **`universal-lite`**. Als je alles
ingebouwd wilt zonder downloads (offline / herstel) en niet zeker bent van de architectuur, kies dan
een **full**-editie. Bij installatie houdt de module alleen de architectuur van jouw apparaat over,
ongeacht de editie die je flasht.

Bij de eerste keer draaien zet de module een standaardconfiguratie neer (alleen als er nog
geen bestaat), zodat je instellingen behouden blijven over module-updates heen.

**Waar de status leeft.** VDBackups werkgegevens (je configuratie, geplande taken, opgeslagen
bestemmingen, logboeken en auditspoor, en het staging-gebied) bevinden zich onder:

```
/data/adb/vdbackup/
```

Wachtwoorden, wachtwoordzinnen, cloudlogins en de apparaatsleutel worden apart bewaard, in
`/data/misc_ce/0/vdbackup`, dat vergrendeld blijft tot je het apparaat na een herstart voor het
eerst ontgrendelt.

**Waar back-ups leven.** De back-ups zelf worden geschreven naar gebruikerszichtbare,
inloggegevens-versleutelde opslag (zodat ze pas leesbaar zijn nadat je het apparaat hebt
ontgrendeld, en ze het verwijderen van de module overleven), één map per Android-gebruiker:

```
/sdcard/VDBackup/            (= /data/media/<user>/VDBackup)
```

Houd dit om twee redenen in gedachten: back-ups nemen ruimte in onder `/sdcard/VDBackup`, en
`/data/adb/vdbackup/logs/` is waar je kijkt als er iets misgaat.

## 4. De WebUI-rondleiding

De WebUI is georganiseerd in enkele tabbladen:

- **Apps**: opent met een overzicht van je back-ups (apps, back-ups, mappen en geplande taken) en
  een opslagbalk die toont hoeveel ruimte ze innemen ten opzichte van de vrije ruimte. Daaronder
  staat de lijst met geïnstalleerde apps (gebruiker en systeem), elk getoond met zijn echte naam,
  zijn pakketnaam en zijn pictogram (pictogrammen laden lui en worden gecachet, zodat de lijst
  responsief blijft). De knop op een rij back-upt de app, op de rij tikken opent de
  back-upgeschiedenis van die app, waar je elke eerdere back-up kunt herstellen. Je kunt de lijst
  filteren op **back-upstatus**, niet geback-upt, geback-upt, of bijgewerkt sinds de laatste
  back-up, en elke rij draagt een klein badge voor zijn status, zodat de apps die nog een back-up
  nodig hebben, of een verse na een update, gemakkelijk te vinden zijn. **Selecteren** maakt van
  meerdere apps tegelijk een back-up.
- **Back-ups**: de back-ups die je al hebt, elk toont de app-naam op één regel en het pakket op de
  volgende. Tik op een back-up om de volledige details te zien (versie, datum, grootte, opgenomen
  items, machtigingstellingen en het apparaat waar het vandaan kwam). Hier herstel je ook, voer je
  een restore-test uit, verwijder je een back-up of importeer je back-ups uit Neo-Backup of
  Android-DataBackup. Je kunt een back-up ook een naam en tags geven en daarop zoeken, en er een
  **Vastmaken** zodat keep-N-retentie hem nooit verwijdert.
- **Bestemmingen**: beheer waar back-ups naartoe gaan: lokale opslag plus eventuele
  remote-bestemmingen die je toevoegt (zie [sectie 7](#7-bestemmingen-lokaal-en-op-afstand)). Je
  kunt een bestemming hier testen voordat je erop vertrouwt.
- **Instellingen**: een themakiezer (Systeem, Donker of Licht), een accentkleurkiezer (presets, een
  aangepaste kleur, of resetten), een taalkiezer (de interface wordt rechts-naar-links weergegeven
  voor Arabisch en Perzisch), een interfaceschaal-schuifregelaar die je sleept om de hele interface
  (header, inhoud en onderste navigatie samen) te herschalen van 85% tot 120% (100% is de
  standaard), voor schermen met verschillende pixeldichtheden, standaardwaarden voor nieuwe taken
  (standaardcompressie, verify aan/uit, standaardversleuteling), het netwerkbeleid voor
  cloudoverdrachten (zie [sectie 7](#7-bestemmingen-lokaal-en-op-afstand)), automatische back-up en
  de lijst met uitgesloten apps, de installatiebron-optie, een standaardwachtwoordzin,
  voorinstellingen, de controle van back-ups op beschadiging, de export van instellingen en een
  reset. Aan/uit-instellingen gebruiken schakelaars in Android-stijl.
- **Planning**: je geplande taken, het formulier om er een toe te voegen en het activiteitenlogboek
  (zie [sectie 8](#8-inplannen-en-retentie)).
- **Updates**: de eigen updater van de module en zijn opties, plus **Controleren op updates**, dat
  meldt of er een nieuwere versie is gepubliceerd. De updater downloadt alleen de gewijzigde
  bestanden en past ze toe zonder te flashen. Hij draait vanzelf bij het opstarten en wanneer de
  WebUI opent, en je kunt beide hier uitschakelen. Een nieuwere zip flashen in je root-manager werkt
  ook.
- **Over**: versie, links, de gerelateerde VD-modules (Zie ook) en het auditmanifest van de
  gebundelde binaries.

De app controleert ook zelf op een nieuwere versie telkens als je hem opent (hooguit eens per uur)
en toont de updatebanner op het tabblad **Updates** alleen als er een is, hij blijft stil wanneer je
up-to-date of offline bent.

Bevestigingen en meldingen gebruiken in-app-dialogen (niet de oude systeem-pop-ups), en een
herstel of import vraagt je te erkennen dat het de huidige app-gegevens overschrijft voordat
het doorgaat.

Back-ups en herstelbewerkingen draaien **losgekoppeld** als een root-achtergrondproces. Je kunt
de WebUI sluiten, of zelfs de root-beheerder sluiten, en de operatie gaat door. Wanneer je
terugkomt, haakt de WebUI opnieuw aan en toont live voortgang met een gelokaliseerd faselabel.
Voor een lopende taak toont de voortgangskaart ook de live overdrachtssnelheid en de geschatte
resterende tijd, plus een itemteller (bijvoorbeeld "12 van 40") met de naam van het huidige item.
Op ROM's die shell-meldingen doorgeven krijg je ook een Android-melding wanneer een taak start
en eindigt, hoe dan ook is de in-app-voortgangskaart de betrouwbare indicator.

## 5. Een back-up maken

De basisstroom: open **Apps**, kies een app, selecteer wat je wilt opnemen, kies een modus,
stel compressie en (optioneel) versleuteling in, voer dan uit. De voortgang verschijnt live en
een melding vertelt je wanneer het klaar is.

Terwijl een back-up of herstel loopt, heeft de voortgangskaart een knop **Annuleren**. Een back-up
annuleren stopt hem en verwijdert elke gedeeltelijke kopie die al was begonnen, zodat er niets half
geschreven achterblijft. Een herstel annuleren stopt het ook, maar de app kan gedeeltelijk hersteld
achterblijven, dus VDBackup waarschuwt je eerst, voer het herstel opnieuw uit om het af te maken. In
beide gevallen wordt de operatie daarna als geannuleerd gemeld en blijft ze nooit hangen.

In het back-updialoogvenster kun je ook de **bestemming** voor deze back-up kiezen, lokale opslag of een toegevoegde cloud-/externe bestemming, zonder eerst de standaardbestemming in Instellingen te wijzigen.

VDBackup voert tijdens een back-up twee automatische beveiligingen uit, beide standaard aan in
Instellingen. **"Pauzeren om af te koelen wanneer het apparaat heet wordt"** laat een lange taak op
adem komen en wacht tot het apparaat is afgekoeld als het echt heet is, zodat een grote back-up de
telefoon nooit oververhit, alleen het tempo verandert, nooit de getrouwheid. **"Vrije ruimte
controleren vóór een batchback-up"** schat in wat een back-up van meerdere apps nodig heeft en stopt
aan het begin, in plaats van halverwege, als de opslag het niet zou kunnen bevatten.

Nog enkele schakelaars in Instellingen bepalen hoe back-ups verlopen. **"App-caches in back-ups
opnemen"** staat standaard uit, omdat de app caches opnieuw opbouwt en ze de back-up alleen maar
groter maken. **"Tijdslimiet per app in een batch (seconden)"** slaat een app over die te lang
duurt, zodat de rest van de batch doorgaat (standaard 1800, 0 schakelt het uit). **"Apps opnieuw
openen na een back-up"** start de app na een enkele back-up opnieuw als hij daarvoor actief was.

### 5.1 Kiezen wat je back-upt

Voor elke app kun je elke combinatie van deze items opnemen:

| Item | Wat het is |
|------|-----------|
| **APK** | De geïnstalleerde app zelf (basis-APK + eventuele split-APK's). |
| **data** | De privégegevens van de app (`/data/data`). Dit zijn de gebruikelijke "app-gegevens". |
| **device-protected data** | Direct-boot-/apparaatbeschermde opslag (`/data/user_de`). Sommige apps bewaren hier instellingen. |
| **external** | De externe gegevens van de app onder `Android/data`. |
| **OBB** | De OBB-uitbreidingsbestanden van de app (`Android/obb`), gebruikt door sommige games. |
| **media** | De media van de app onder `Android/media`. |

Een goede standaard voor "back-up deze app volledig" is om ze allemaal op te nemen. Als je
alleen de gegevens wilt (bijvoorbeeld om een game-save te verplaatsen), kun je het APK en de
grote OBB-/media-items uitvinken.

VDBackup behoudt ook de dingen die een herstel getrouw maken: SELinux-contexten,
uid/gid-eigendom, bestandsmodi, uitgebreide attributen (xattr) en capabilities.

Sommige ROM's laten je het netwerk voor één app blokkeren. **Netwerkbeleid per app opnemen** in
Instellingen maakt een back-up van die keuze en past haar bij herstel opnieuw toe. Het is optioneel
en staat standaard uit, net als SSAID.

### 5.2 Back-upmodi: Volledig, Momentopname, Spiegel, Differentieel

VDBackup biedt vier modi. De WebUI selecteert **Volledig** vooraf, wat voor de meeste mensen de
juiste keuze is.

- **Volledig**: een complete, op zichzelf staande, overdraagbare back-up geschreven als `tar.zst`
  (of je gekozen compressie). Elke keer dat je het draait levert een alleenstaande back-up op
  die je overal naartoe kunt kopiëren en op een pc kunt openen. Het best voor: een schone,
  overdraagbare snapshot van een app die je kunt archiveren en verplaatsen. Dit is de standaard
  en de meest overdraagbare optie.
- **Momentopname**: incrementeel en geversioneerd, ondersteund door `restic`. Elke keer dat je het
  draait voegt een nieuwe moment-in-tijd-snapshot toe aan een repository, slaat alleen op wat
  veranderd is en dedupliceert over snapshots heen. Het best voor: een lopende geschiedenis van
  een app bijhouden zonder bij elke keer de volle grootte te betalen.
- **Spiegel**: een 1:1-synchronisatie van de live-gegevens naar de bestemming, ondersteund door
  `rclone`/`rsync`. Het houdt de bestemming identiek aan wat er op dit moment op het apparaat staat
  (gewijzigde bestanden worden gekopieerd, verwijderde bestanden worden op de bestemming
  verwijderd). Het best voor: een snelle, altijd actuele kopie, bijvoorbeeld naar een cloud-remote.
  Merk op dat het APK ook in een mirror gecomprimeerd wordt opgeslagen, nooit ruw. Een Spiegel is
  **niet versleuteld**, de bestanden blijven leesbaar op de bestemming, dus met versleuteling aan
  wordt hij geweigerd in plaats van geschreven.
- **Differentieel**: alleen wat er sinds de laatste **Volledige** lokale back-up is veranderd,
  geschreven als een standaard incrementele `tar`, gecomprimeerd zoals een Volledige, die op een pc opent zonder restic. Een herstel legt eerst de
  basis-Volledige neer en past daarna het differentieel eroverheen toe. Het best voor: een snelle,
  kleine aanvulling tussen Volledige back-ups. Beschikbaar voor lokale, onversleutelde back-ups
  (het heeft de basis-Volledige en de bijbehorende wijzigingsindex nodig).

### 5.3 Compressie

Je kunt de compressie voor een Volledige back-up kiezen:

- **geen**: geen compressie (snelst, grootst).
- **lz4**: zeer snel, lichte compressie.
- **zstd**: de standaard, een sterke balans tussen snelheid en verhouding. Je kunt ook een
  niveau kiezen (bijvoorbeeld een hoger niveau voor een kleiner bestand).
- **gzip**: de **"compatibiliteitsmodus"**. gzip opent met ingebouwde tools op praktisch elke
  computer en in de meeste bestandsbeheerders, zonder iets extra's te installeren. Kies dit
  wanneer je er het meest om geeft het archief overal te kunnen openen.

Als je niet kiest, gebruikt VDBackup zijn geconfigureerde standaard (zstd op een verstandig
niveau).

### 5.4 Versleuteling

Versleuteling is **optioneel** en overdraagbaar. VDBackup versleutelt met **age** met behulp
van een wachtwoordzin (scrypt), die specifiek is gekozen voor overdraagbaarheid: elk standaard
`age`-gereedschap op elk besturingssysteem kan je back-up ontsleutelen met alleen de
wachtwoordzin. Versleuteling is **nooit** gebonden aan de hardwaresleutels van je apparaat,
zodat een versleutelde back-up op een ander apparaat herstelt en op een pc opent.

Wanneer een back-up is versleuteld, wordt ook zijn **metadata verzegeld**, de machtigingen,
het app-label, de bestandsgroottes en de bestandslijst zijn allemaal versleuteld, zodat iemand
die alleen de bestanden in handen krijgt (een cloudkopie, een verwijderde SD-kaart) er niets
uit leert. De WebUI vermeldt je versleutelde back-ups nog steeds meteen, omdat een kleine
listing-stub versleuteld wordt bewaard met een sleutel die alleen op dit apparaat bestaat, en een
back-up die naar een ander apparaat is verplaatst blijft daar vermeldbaar zodra je de
wachtwoordzin invoert. Alleen de pakketnaam van de app blijft zichtbaar in de mapnaam, zodat de
back-ups draagbaar en makkelijk te beheren blijven.

Om versleuteling te gebruiken, zet je **Gegevens versleutelen** aan in Instellingen en voer je een
wachtwoordzin in wanneer je een back-up maakt. Wil je die niet elke keer typen, sla dan een
**Standaardwachtwoordzin** op in Instellingen, en een app kan in plaats daarvan een eigen
wachtwoordzin hebben (**Items en tags per app**). Staat versleuteling aan en is er geen
wachtwoordzin beschikbaar, of kan de modus niet versleuteld worden (Spiegel en Differentieel), dan
stopt de back-up met een fout. Hij wordt nooit onversleuteld geschreven. De wachtwoordzin is wat de
back-up beschermt, kies er dus een sterke, er is geen hardwaresleutel en geen herstelachterdeur. Bij
het maken van een back-up typ je hem twee keer, zodat een typefout je niet buitensluit.

**De APK-regel (belangrijk):**

- Het **APK wordt altijd gecomprimeerd opgeslagen**, nooit ruw, om ruimte te besparen.
- Het **APK wordt standaard niet versleuteld**, omdat het APK van een app openbare inhoud is.
- APK-versleuteling en gegevensversleuteling zijn **onafhankelijke schakelaars**. Het
  inschakelen van gegevensversleuteling versleutelt het APK **niet**. Als je specifiek wilt dat
  het APK ook versleuteld wordt, schakel dan de APK-versleutelingsschakelaar expliciet in.

### 5.5 Verifiëren na back-up en proefrun

Twee veiligheidsopties helpen je een back-up te vertrouwen voordat je erop vertrouwt:

- **Verifiëren na back-up**: na het schrijven re-hasht VDBackup elk gegevensarchief en controleert het tegen het
  manifest. Dit staat **standaard aan voor Volledige** back-ups. Als een bestand niet overeenkomt,
  mislukt de taak met een duidelijke fout in plaats van je met een stilzwijgend beschadigde back-up
  achter te laten.
- **Proefrun (alleen schatting)**: plant de taak en rapporteert de groottes die het zou produceren **zonder iets
  te schrijven**. Gebruik het om ruimte in te schatten of je itemselectie te controleren
  voordat je het echte ding draait.

Wanneer een Volledige back-up naar een **rclone**-remote gaat, voegt VDBackup twee extra beveiligingen
toe. Het voert een afsluitende **met checksum geverifieerde** stap uit die de geüploade kopie
opnieuw vergelijkt met het origineel op de remote, en laat de taak mislukken (in plaats van een
beschadigde kopie in de cloud achter te laten) als ze niet overeenkomen. En voor een Volledige upload
controleert het de **vrije ruimte** van de remote en stopt het vroegtijdig met een duidelijke
**"onvoldoende ruimte"**-fout als de back-up niet zou passen, in plaats van de remote te vullen en
halverwege te mislukken. (Een controle wordt overgeslagen als de remote zijn vrije ruimte niet
meldt of geen gemeenschappelijk checksumtype heeft. De back-up zelf wordt gewoon uitgevoerd.)

### 5.6 Speciale back-ups (berichten, belgeschiedenis, Wi-Fi, Bluetooth, agenda, achtergrond, DNS, systeeminstellingen)

Onder de app-lijsten op het **Back-ups**-tabblad dekken **Speciale back-ups** systeembrede gegevens
die niet aan één enkele app gebonden zijn. Kies de categorieën en back-up ze, ze worden gearchiveerd
met hetzelfde behoud van SELinux/xattr en optionele versleuteling als app-back-ups. De keuzelijst
**Bestemming** daar bepaalt waar ze worden geschreven en welke de lijst toont: de interne opslag, of
een lokale map die je in Bestemmingen hebt toegevoegd, zoals een op een SD-kaart. De kaart moet
geplaatst zijn, en cloudbestemmingen zijn niet beschikbaar voor speciale back-ups. De categorieën
zijn:

| Categorie | Wat het is |
|-----------|-----------|
| **Berichten (SMS/MMS)** | Je tekstberichten. |
| **RCS-chat (Google Messages)** | Je RCS-chats uit Google Messages, als ruwe kopie (wordt op hetzelfde apparaat teruggezet) plus een leesbare export. |
| **Contacten en oproeplog** | Je contacten en belgeschiedenis. |
| **Wi-Fi-netwerken** | Je opgeslagen Wi-Fi-netwerken. |
| **Bluetooth** | Je Bluetooth-koppelingen. |
| **Agenda** | De agenda-provider (app en gegevens). Er wordt ook een **overdraagbare `calendar.json`** geschreven, zodat je afspraken zonder de module op een pc leesbaar zijn. |
| **Achtergrond** | Je start- en vergrendelscherm-achtergrond plus `wallpaper_info.xml`, opgeslagen als de ruwe afbeelding. |
| **DNS** | Je private DNS-modus en -server. |
| **Systeeminstellingen** | Een volledige dump van de system-, global- en secure-instellingen van het apparaat. |

Voor berichten, belgeschiedenis, contacten en agenda wordt ook een **overdraagbare kopie** (te openen
JSON) geschreven, zodat je een apparaatoverschrijdende kopie hebt die je zonder de module op een
pc kunt lezen.

**Systeeminstellingen is opt-in en overschrijft bij herstel je apparaatinstellingen.** Net als
SSAID (zie [sectie 10](#10-ssaid-apparaat-android_id)) is de categorie **Systeeminstellingen** de gevoeligste: het
herstellen ervan overschrijft je apparaatbrede instellingen, dus het staat uit tenzij je het
bewust selecteert, vraagt je eerst om erkenning en wordt naar het activiteitenlogboek geschreven.
Wat bij het apparaat zelf hoort, wordt nooit geschreven: de ID's, USB-foutopsporing, de appverificatie en de status van de eerste installatie.

Het herstellen van een speciale back-up overschrijft live systeemgegevens en vereist een
herstart, dus het is afgeschermd achter een prominente erkenning en is betrouwbaar op hetzelfde
apparaat en dezelfde ROM. Herstelbewerkingen zijn **idempotent**: de ruwe categorieën
(berichten, contacten, Wi-Fi, Bluetooth, agenda) worden hersteld door de gegevens te
**vervangen** in plaats van samen te voegen, zodat dezelfde back-up tweemaal herstellen nooit
duplicaten maakt, en DNS en systeeminstellingen worden eenvoudigweg opnieuw toegepast.

### 5.7 Zelfstandige back-ups van mappen en bestanden

Soms wil je een gewone map of een gewoon bestand back-uppen dat geen app is, een cameramap, een
documentenmap, een enkele database. VDBackup kan **elk absoluut pad** op gedeelde opslag, op een
SD-kaart of USB-station, of onder `/data` back-uppen, met hetzelfde overdraagbare formaat als een
app-back-up: een `tar.zst`-archief plus een `manifest.json`, SHA-256-verzegeld, met een
RECOVERY-notitie wanneer je het versleutelt. Deze pad-back-ups worden apart bewaard, onder een
`.paths`-map in je back-upmap.

- **Kies een pad en back-up het.** De bron moet een absoluut pad zijn onder een van de toegestane
  locaties (`/storage/emulated`, `/data/media`, `/sdcard`, `/data`, of een aangekoppelde SD-kaart of
  USB-station). Paden die met `..` naar buiten proberen te klimmen worden geweigerd. Dat geldt ook
  voor een pad dat later niet hersteld zou kunnen worden: de volledige hoofdmap van een
  opslagruimte, of alles onder `/data/adb` (gebruik daarvoor
  [Systeembestanden](#58-systeembestanden-dataadb)).
- **Herstellen schrijft terug naar de oorspronkelijke locatie**, dus, zoals elk herstel, is het
  destructief en vraagt het je om **bevestiging** voordat het iets overschrijft.
- Net als app-back-ups draaien pad-back-ups en -herstelbewerkingen **losgekoppeld** met live
  voortgang, gebruiken ze de door jou gekozen compressie en kunnen ze met een wachtwoordzin
  worden versleuteld.

### 5.8 Systeembestanden (`/data/adb`)

`/data/adb` is waar je root-manager de geïnstalleerde modules, hun gegevens en hun configuratie
bewaart, de root-omgeving zelf. VDBackup kan hiervan een back-up maken, geheel of gedeeltelijk,
zodat je je root-setup kunt meenemen over een wipe of een ROM-wissel heen.

- **Totaal of selectief.** Maak een back-up van heel `/data/adb`, of open de bestandsboom en kies
  precies de mappen en bestanden die je wilt, een half aangevinkte map bevat alleen de kinderen die
  je hebt aangevinkt.
- **Alles blijft in jouw handen.** De boom is neutraal, niets is vooraf geselecteerd of verborgen,
  behalve de eigen werkbestanden van VDBackup, die anders gewoon zichzelf zouden back-uppen.
  Compressie en versleuteling zijn dezelfde draagbare opties als bij elke andere back-up.
- **Herstellen houdt root werkend.** Elk bestand wordt teruggeschreven met zijn oorspronkelijke
  eigenaar, groep, modus en SELinux-context, één bestand per keer, over de levende boom (nooit een
  totale wipe), zodat de verschillende contexten onder `/data/adb` behouden blijven en je
  root-manager nog steeds opstart.
- **Geavanceerd.** Dit raakt de root-omgeving rechtstreeks. Herstellen is destructief en vraagt je
  om te bevestigen, een selectief herstel schrijft alleen de paden terug die je hebt gekozen. Voordat
  het iets overschrijft, maakt VDBackup een rollback-momentopname van precies de paden die het zal
  aanraken, bewaard buiten `/data/adb`, zodat het herstel ongedaan kan worden gemaakt, en als die
  momentopname niet gemaakt kan worden stopt het herstel in plaats van onherstelbaar te overschrijven.
  Als de back-up versleuteld is, wordt de rollback-snapshot met dezelfde wachtwoordzin versleuteld.

### 5.9 App-geheimen gebonden aan het apparaat (KeyStore)

Sommige apps bewaren hun meest gevoelige gegevens, logins, tokens, sessiesleutels, achter een
**Android KeyStore**-sleutel, en sommige hebben een **account** in de lijst van Android zelf. Beide
staan **buiten de datamap van de app**. Een **versleutelde back-up** en een **Momentopname** nemen
ze ook mee, en een herstel zet ze terug zonder herstart. Daarna wordt elke sleutel één keer
geprobeerd, zoals de app die zelf zou gebruiken, dus het resultaat dat je ziet is bewezen, niet
aangenomen.

Wat een herstel niet kan terughalen:

- **Sleutels op een ander apparaat.** Een sleutel die door de beveiligde hardware van het apparaat
  is gemaakt, werkt alleen op het apparaat dat hem heeft gemaakt. VDBackup verwijdert de sleutels
  die niet werken, zodat de app nieuwe maakt, en vertelt je dat **je je misschien opnieuw moet
  aanmelden**.
- **Sleutels die aan de schermvergrendeling gebonden zijn**, nadat het apparaat is geformatteerd.
- **Back-ups zonder versleuteling, en Spiegels.** Sleutels en accountwachtwoorden worden nooit
  onversleuteld weggeschreven. Zet versleuteling aan om ze mee te nemen.
- **De eigen diensten van Google.** Hun sleutels en accounts horen bij de registratie van het
  apparaat.

VDBackup markeert een app die geheimen in de KeyStore bewaart met een **KeyStore-geheimen**-badge in
de details van de back-up. Wil je sleutels en accounts buiten elke back-up en elk herstel houden,
zet dan **App-aanmeldingen bewaren (sleutels en accounts)** uit in Instellingen.

Op een geroot apparaat kan de KeyStore-backend een module zijn zoals TEESimulator, TrickyStore of
OhMyKeymint. **Tussen deze wisselen maakt elke sleutel die onder de vorige is gemaakt ongeldig**,
wat elke app met op KeyStore gebaseerde geheimen uitlogt, niet alleen degene die je hebt hersteld.
Als dat sinds de back-up is gebeurd, zegt de restore dat ronduit. Om deze logins te behouden over
een wipe of ROM-wissel heen, **leg één backend vast en wissel niet**.

### 5.10 KeyStore-kluis (geavanceerd)

De sleutels van elke app gaan al mee met de versleutelde back-up ervan, zoals sectie 5.9 uitlegt. De
**KeyStore-kluis** bewaart de hele keystore van het apparaat in één keer. Hij is bedoeld voor een
**software**-KeyMint-backend (een root-module zoals TEESimulator, OhMyKeymint of TrickyStore), waar
het sleutelmateriaal op schijf staat. Je vindt hem onder de geavanceerde sectie bij /data/adb.

- **Back-up van de kluis maken.** Het maakt een momentopname van de keystore van het apparaat
  (`/data/misc/keystore`) samen met de eigen crypto van de actieve backend. Omdat dit ruw sleutelmateriaal is,
  is de kluis **altijd versleuteld** met een wachtwoordzin die jij kiest. Het paneel toont de **actieve
  backend** zodat je weet waar de kluis van afhangt.
- **De kluis herstellen.** Het werkt alleen op **dezelfde backend** waaronder de kluis is gemaakt. Als de
  backend veranderde, weigert VDBackup en vertelt het je, omdat de sleutels niet meer zouden ontcijferen. Het
  herstel **wordt bij de volgende herstart toegepast** (het wordt ingewisseld voordat het systeem de keystore
  opent, zodat de live database er nooit onder wordt overschreven), en van de huidige keystore wordt **eerst
  een momentopname gemaakt** zodat het herstel ongedaan kan worden gemaakt. Het sleutelmateriaal van
  de backend gaat mee terug. De instellingen ervan en je keybox blijven zoals ze nu zijn.
- **Een andere schermvergrendeling.** De keystore van het apparaat bevat ook de sleutel achter je
  schermvergrendeling. Als je sindsdien de pincode, het patroon of het wachtwoord hebt gewijzigd, of
  het apparaat hebt geformatteerd, kan alles vervangen **je buitensluiten**. VDBackup controleert
  dit twee keer, wanneer je erom vraagt en opnieuw bij het opstarten. In dat geval zet het alleen de
  sleutels van de geïnstalleerde apps terug, meteen en zonder herstart. Een kluis van vóór v1.31
  vermeldt niet bij welke app elke sleutel hoort en wordt daarom geweigerd.
- **Automatische veiligheidskopieën.** Zodat je gedekt bent zelfs zonder een handmatige
  kluis-back-up, bewaart VDBackup een kleine ring van **bekend-goede momentopnamen** van de
  keystore, automatisch genomen bij het opstarten (een nieuwe alleen wanneer hij veranderde). Als
  een fout buiten VDBackup, zoals het wisselen van de KeyMint-backend, je apps uitlogt, herstel dan
  de veiligheidskopie van **vóór** de fout, op datum. Het is licht (ontdubbeld, keep-last-N). Om het
  uit te schakelen, zet je `keystore_safeguard` op `false` in `/data/adb/vdbackup/config.json`.

Dit is dezelfde veiligheidsdoctrine die VDBackup al toepast op de andere gevoelige systeembestanden die het
bewerkt: een byte-exacte back-upkopie van `settings_ssaid.xml` en van `packages.xml` wordt **voor** elke
wijziging geschreven, en bewaard, zodat die bewerkingen ook omkeerbaar zijn.

### 5.11 Opgeslagen back-ups op corruptie controleren (integriteitssweep)

Een back-up helpt alleen als hij nog intact is wanneer je hem nodig hebt. **Back-ups op beschadiging
controleren** in Instellingen controleert je opgeslagen back-ups opnieuw tegen de checksums die
VDBackup vastlegde toen elke back-up werd geschreven, zodat stille corruptie, bitrot of een schijf
die halverwege het kopiëren vol liep, nu wordt opgemerkt in plaats van op het moment dat je probeert
te herstellen. Het omvat app-, speciale, map-, /data/adb- en KeyStore-kluis-back-ups, in de interne
opslag en in je lokale bestemmingen. Mirrors horen er niet bij.

Van een plaintext-back-up wordt elk gegevensarchief **opnieuw gehasht** en elke APK getest op
schade. Een versleutelde back-up kan niet worden gehasht zonder zijn wachtwoordzin, dus wordt hij
gecontroleerd op lege bestanden, en op ontbrekende gegevensarchieven als hij op dit apparaat is
gemaakt. De sweep draait op de achtergrond en eindigt altijd, hij meldt hoeveel back-ups werden
gecontroleerd, hoeveel er slaagden, en somt de mislukte op met het bestand dat niet overeenkwam,
zodat je een slechte kunt verwijderen en opnieuw kunt maken.

### 5.12 Speciale gegevens naar een ander apparaat importeren

Een speciale back-up (sectie 5.6) schrijft overdraagbare `sms`-, `calls`- en `calendar`-begeleidende
bestanden die je naar een andere telefoon kunt meenemen, bijvoorbeeld op een SD-kaart. **Importeren
(samenvoegen)** voegt die begeleidende bestanden via de Android-providers toe aan de huidige
berichten, belgeschiedenis en agenda van het nieuwe apparaat, zodat je je sms'jes, belgeschiedenis
en afspraken tussen apparaten verplaatst. De import is **additief**: hij voegt rijen toe in plaats
van ze te vervangen, dus hem uitvoeren tegen gegevens die je al hebt kan duplicaten maken, de WebUI
zegt dat voordat je begint. Een rij waarvan de tekst een regeleinde bevat kan op deze manier niet
worden geïmporteerd, en een rij die Android weigert evenmin. Beide worden overgeslagen en geteld,
nooit stil weggelaten, en het resultaat vertelt je hoeveel van elke categorie binnenkwamen en
hoeveel er werden overgeslagen. **Contacten en RCS worden niet ondersteund** door de cross-device
import (contacten hebben gekoppelde raw-contact- en data-rijen nodig, RCS heeft geen import-API), en
worden als niet-ondersteund gemeld.

## 6. Een back-up herstellen

Open het **Back-ups**-tabblad, kies de back-up die je wilt en start het herstel. Omdat herstel
een destructieve actie is, vraagt VDBackup je eerst om **bevestiging**, en het legt de actie
vast in een lokaal auditlogboek.

Een herstel is **getrouw**: VDBackup wist de huidige staat van de app en pakt de back-up uit,
zodat de app wordt teruggezet naar de **exacte staat** die in die back-up is vastgelegd
(inclusief eigendom, modi, SELinux-contexten en xattr). Het is geen samenvoeging, het is een
echt herstel naar het moment in de tijd van de back-up. Omdat een herstel als root draait,
controleert VDBackup ook elk archief voordat het iets uitpakt en weigert het een gemanipuleerd
archief dat buiten zijn doel probeert te schrijven, zodat een aangepaste back-up nooit de rest
van je systeem kan overschrijven.

Nuttige herstelopties:

- **Restore-test**: pakt de back-up uit naar een tijdelijk staging-gebied en verifieert het
  **zonder de live-app aan te raken**. Dit is de veilige manier om te bevestigen dat een back-up
  intact en herstelbaar is voordat je iets overschrijft. Als de test mislukt, krijg je een
  duidelijke fout en blijft je geïnstalleerde app onaangeraakt.
- **Gedeeltelijk herstel**: herstel alleen enkele van de items die geback-upt zijn. Bijvoorbeeld
  alleen de app-gegevens herstellen zonder het APK opnieuw te installeren, of de save-bestanden
  herstellen zonder de grote OBB/media. Kies de gewenste items op het herstelscherm, er moet er
  minstens één zijn aangevinkt. Dit werkt ook voor een **Spiegel**.
- Voor **Momentopname**- en **Spiegel**-back-ups haalt het herstel respectievelijk uit de
  geversioneerde repository of de gespiegelde kopie.
- **Installatiebron**: standaard meldt een herstelde app de **Play Store** als zijn
  installatiebron (in plaats van er sideloaded uit te zien), wat de meeste apps en app-controles
  verwachten. Je kunt dit globaal uitschakelen in Instellingen of per herstel, en wanneer het uit
  staat wordt de oorspronkelijke installatiebron behouden. Een geavanceerde, optionele
  **"vervals de initiërende bron"**-schakelaar gaat verder en laat ook het initiërende pakket en
  de pakketbron van de app Play-geïnstalleerd lijken, het bewerkt de systeempakketdatabase (eerst
  geback-upt) en wordt na een herstart van kracht.
- **Als system-app herstellen**: vink voor een app die een system-app was **Als system-app herstellen** aan
  op het herstelscherm. In plaats van hem op `/data` te installeren, koppelt VDBackup de geback-upte APK (en
  zijn splits) aan onder `/system`, zodat het systeem hem bij de **volgende herstart** als een echte
  system-app herkent, en zijn gegevens dan worden toegepast. Eén herstart is nodig, en de gegevens van een
  versleutelde back-up worden daarna met de hand hersteld. Zoals bij elke als systeem aangekoppelde app,
  overweeg hem met **HMA-OSS** te verbergen en zijn aankoppelpad met **SUSFS**.

**Herstel in batch.** Het **Back-ups**-tabblad heeft een **Selecteren**-modus, net zoals het
Apps-tabblad die heeft voor back-up in batch. Zet **Selecteren** aan, vink met de selectievakjes de
back-ups aan die je wilt, en herstel ze allemaal tegelijk. **Gedeïnstalleerd** vinkt de back-ups aan
van apps die niet meer op het apparaat staan. Eén optiedialoog dekt de hele selectie: de bevestiging
van overschrijven, de restore-test en de keuze voor de installatiebron gelden voor elke back-up die
je koos, en ze worden de een na de ander hersteld. Als er een paar mislukken, noemt het resultaat
ze.
Elke app wordt één keer hersteld, vanuit de nieuwste geselecteerde back-up.

**Een back-up verwijderen.** Open de details van een back-up (of de geschiedenis van een app) en
gebruik **Verwijderen**. Je wordt om bevestiging gevraagd en de verwijdering wordt naar het
activiteitenlogboek geschreven. Je kunt ook begrenzen hoeveel back-ups per app bewaard blijven
(retentie), zodat oude in de interne opslag automatisch worden gesnoeid.

**Een geïnstalleerde app als system-app aankoppelen.** Vanuit de back-upgeschiedenis van een app
stageert **Als systeem aankoppelen** de APK('s) van de app in een VDBackup-overlay-submodule, zodat
de root-beheerder hem vanuit `/system/app` (of `/system/priv-app`) serveert, de echte
`/system`-partitie wordt nooit aangeraakt. Een bevoorrechte app krijgt ook automatisch zijn
privapp-permissions-allowlist weggeschreven, zodat zijn bevoorrechte permissies worden verleend op
ROM's die ze afdwingen. Met **NoMount** op KernelSU wordt het live toegepast, anders wordt het na
een herstart toegepast. Dit hangt nooit af van of NoMount geïnstalleerd is. De lijst **Aangekoppelde
system-apps** op het **Back-ups**-tabblad toont elke app die op deze manier is aangekoppeld, laat je
er een **ontkoppelen**, en controleert of elke daadwerkelijk in HMA-OSS verborgen is. Na een
aankoppeling stelt VDBackup voor om de app met **HMA-OSS** en zijn aankoppelpad met **SUSFS** te
verbergen, zodat een system-app die je hebt toegevoegd geen root onthult.

**De installatiebron van een geïnstalleerde app instellen of wissen.** Vanuit de
back-upgeschiedenis van een app opent **Installatiebron** een dialoogvenster dat toont wat het
systeem momenteel registreert als de installateur van de app, en waarschuwt het je als de app een
verrader is: een system-app die nog steeds een store-installer draagt, wat geen enkele echte
system-app heeft. Je kunt de bron **wissen** (zodat hij op een echte system-app lijkt) of **op de
Play Store instellen** (zodat hij store-geïnstalleerd lijkt). De pakketdatabase wordt eerst
geback-upt en de wijziging wordt na een herstart van kracht. De bron wissen is de natuurlijke
vervolgstap op het aankoppelen van een app als system-app.

## 7. Bestemmingen: lokaal en op afstand

Standaard worden back-ups geschreven naar **lokale** opslag, in `/sdcard/VDBackup`. Je kunt ook
remote-bestemmingen toevoegen in het **Bestemmingen**-tabblad. Voor een lokale bestemming opent
**Bladeren** een mapkiezer zodat je een submap kunt kiezen in plaats van het pad te typen. De kiezer
toont een snelkoppeling naar elk opslagvolume, zodat je een back-up kunt maken naar de interne
opslag of naar een verwisselbare **SD-kaart of USB-station**. De kaart is niet versleuteld, dus
VDBackup herinnert je eraan om er back-upversleuteling voor aan te zetten. Systeempaden zoals
`/data/adb`, die leesbaar zijn vóór de eerste ontgrendeling, worden geweigerd. Voor een **remote**
bestemming (een cloud- of rclone-remote) is het optionele veld **pad / submap** een submap op de remote om
back-ups in te bewaren, bijvoorbeeld `Backups/Phone`, in plaats van de root. Laat het leeg om de
root te gebruiken. Elke app krijgt daarin nog steeds zijn eigen map.

Remote-transport wordt afgehandeld door de gebundelde tools:

- **rclone**: de hub voor een enorm scala aan remotes: **SFTP, SMB, WebDAV, FTP, S3, Google
  Drive** en 70+ meer diensten.
- **rsync**: houdt een **Spiegel** gesynchroniseerd op lokale opslag.
- **restic**: versleutelde, gededupliceerde **Momentopname**-repositories (lokaal of op afstand).
- **Telegram**: je eigen Telegram-account als onbeperkte offsite-opslag. Kies de bestemming
  **Telegram**, log één keer in (telefoon -> code -> tweefactorwachtwoord als je dat hebt), en
  back-ups worden naar een privékanaal geüpload. **Herstellen uit Telegram** op het tabblad
  **Back-ups** haalt een back-up terug naar dit apparaat, waar hij als elke lokale back-up wordt
  teruggezet. Terugzetten op **hetzelfde apparaat** is het betrouwbare geval (de sessie blijft op
  dat apparaat).

**Een cloud-remote aanmaken (geen SSH nodig).** Kies in het Bestemmingen-tabblad het
**rclone**-bestemmingstype en gebruik **Cloud-remote toevoegen**. Je kunt **elke rclone-backend**
verbinden: de keuzelijst biedt de populaire (**Google Drive, Dropbox, OneDrive, Box, pCloud,
Mega, Backblaze B2, S3, SFTP, WebDAV, FTP, SMB**) plus een optie **Aangepast (geavanceerd)** waar
je elk ander backendtype en de bijbehorende `key=value`-parameters typt. Vul de velden in
(host/gebruiker/wachtwoord, of de S3-sleutels, bijvoorbeeld) en sla op. Voor providers die je met
een browser laten aanmelden (Google Drive, Dropbox, OneDrive, Box, pCloud) gebruik je de knop
**Autoriseren in browser**: die meldt je aan via de eigen browser van de telefoon en legt de
token automatisch vast, dus **er is geen pc nodig** (een token handmatig plakken werkt nog steeds
als fallback). De remote verschijnt dan in de remote-lijst van de bestemming. Wachtwoorden worden
versluierd opgeslagen, nooit in klare tekst. Je kunt je remotes vanaf dezelfde plek opsommen en
verwijderen.

Twee regels houden remote-gebruik veilig:

- **Inloggegevens blijven op versleutelde opslag.** Ze worden bewaard in bestanden die alleen root
  kan lezen onder `/data/misc_ce/0/vdbackup`, dat Android na een herstart vergrendeld houdt tot de
  eerste ontgrendeling. Een login die in het adres van een restic-repository is getypt, is de
  uitzondering: die wordt met de bestemming opgeslagen onder `/data/adb/vdbackup`.
- **Valideer voordat je het gebruikt.** Gebruik de bestemmingstest in het Bestemmingen-tabblad
  om te bevestigen dat een bestemming werkt voordat je er een echte back-up op richt.

**Netwerkbeleid (wifi versus mobiele data).** In Instellingen laat "Cloudoverdrachten via" je
beperken welke verbinding cloudoverdrachten mogen gebruiken: **Wi-Fi en mobiele data** (de
standaard), **Alleen Wi-Fi**, **Alleen mobiele data** of **Uit (geen netwerk)**, wat alle
cloudoverdrachten stopt. Wanneer je het beperkt, controleert elke cloudoverdracht, handmatig of
gepland, upload of herstel, eerst de actieve verbinding en weigert op de verkeerde te draaien, zodat
een alleen-wifi-beleid nooit mobiele data verbruikt. Lokale back-ups worden nooit beïnvloed.

**Houd een lokale kopie, of ga alleen-op-afstand.** Wanneer een back-up naar een externe bestemming
gaat die VDBackup zelf kan opsommen en terughalen (Telegram of een rclone-remote), is die
**standaard alleen-op-afstand**: de back-up wordt geüpload en er blijft niets op dit apparaat staan,
wat ruimte bespaart en geen lokaal spoor achterlaat. Een back-up die naar een andere lokale map
gaat, zoals een SD-kaart, wordt eveneens alleen daar bewaard. Google Drive via de begeleider bewaart
altijd ook een lokale kopie. Zet **"Een lokale kopie bewaren wanneer een back-up naar een bestemming
gaat"** aan in Instellingen om de kopie ook op het apparaat te houden voor een onmiddellijk lokaal
herstel. Hoe dan ook kun je een externe back-up terugkrijgen met **Herstellen van cloud-remote** op
het tabblad **Back-ups**, dat je externe back-ups opsomt en de door jou gekozen back-up terughaalt.

**Meerdere tegelijk, en bewerken.** In **Herstellen van cloud-remote** en **Herstellen uit
Telegram** kun je meerdere back-ups aanvinken en ze samen herstellen of verwijderen. Back-ups
van mappen en van `/data/adb` staan er ook: haal er een op en herstel die daarna vanuit zijn
eigen sectie. Momentopnamen tonen hun grootte en kunnen worden verwijderd, wat ook hun ruimte in de
repository vrijmaakt. Bestemmingen, cloudremotes en schema's hebben een knop **Bewerken**. Een
leeg gelaten wachtwoord blijft zoals het is.

**Google Drive.** Je hebt twee manieren om Google Drive te bereiken:

1. **Via rclone**: voeg Drive toe als een rclone-remote zoals elke andere bestemming, zonder extra
   app. rclone stopt met de Google-toegang die al zijn gebruikers delen, dus maak je eigen
   **client-ID** (gratis, [stappen hier](https://rclone.org/drive/#making-your-own-client-id)) en vul die met het geheim in het formulier van de
   remote in. Tik daarna op **Autoriseren in browser**, of voer `rclone authorize "drive" ID SECRET` uit op een computer en plak de
   token die het afdrukt. Zonder client-ID wordt de gedeelde toegang gebruikt, zolang die nog werkt.
2. **Via de optionele begeleider**: een piepkleine, opt-in-begeleidingsapp die de Google-aanmelding
   en de Drive-upload afhandelt. Het wordt **alleen geïnstalleerd wanneer je expliciet de Google
   Drive-begeleidingsbestemming kiest**, nooit standaard, en je kunt het net als elke andere app
   verwijderen zodra je het niet meer gebruikt. Het eenmalige Google-toestemmingsscherm is de enige
   stap die buiten de WebUI gebeurt. Wanneer de begeleider is geïnstalleerd, herinnert VDBackup je
   eraan hem **altijd te verbergen met [HMA-OSS](https://github.com/frknkrc44/HMA-OSS)** zodat zijn
   aanwezigheid geen root of een ontgrendelde bootloader verraadt, en het biedt aan hem voor je aan
   de [HMA-OSS](https://github.com/frknkrc44/HMA-OSS)-lijst toe te voegen. VDBackup herinnert je er
   ook aan, wanneer je lokale back-ups hebt, om de back-upmap (/sdcard/VDBackup) om dezelfde reden
   met SUSFS te verbergen.

### 7.1 Je instellingen back-uppen

Je VDBackup-configuratie zelf, de bestemmingen, planningen, voorinstellingen en opgeslagen inloggegevens, kan naar één bestand worden geschreven en naar een ander apparaat worden meegenomen of na een schone installatie worden hersteld. In **Instellingen**, onder **Instellingen back-up**:

- **Instellingen exporteren** schrijft een versleuteld bestand naar `VDBackup/.export`, of naar de
  lokale bestemming die je daar kiest, zoals een SD-kaart. Het vraagt altijd om een wachtwoordzin,
  omdat het bestand de wachtwoorden van je remotes bevat.
- **Instellingen importeren** leest zo'n bestand terug en voegt het samen met dit apparaat.
  Vermeldingen met dezelfde naam worden vervangen door de geïmporteerde, al het andere blijft: je
  andere cloud-remotes, voorinstellingen en uitgesloten apps, en de sleutel die de op dit apparaat
  gemaakte back-ups opent.
- **Opgeslagen inloggegevens wissen** verwijdert elke opgeslagen login in één stap: externe
  wachtwoorden, standaardwachtwoordzinnen, de cloud-remotes, de Telegram-sessie en de
  versleutelingssleutel van het apparaat. Je bestemmingen, planningen en back-ups blijven op hun
  plaats.

De Telegram-login maakt geen deel uit van het bestand, meld je dus opnieuw aan op het nieuwe
apparaat.

**Resetten / opnieuw beginnen**, ook in Instellingen, wist de eigen instellingen van deze module, de
lokale back-ups, of beide, afhankelijk van wat je aanvinkt. Het kan niet ongedaan worden gemaakt. Het
resetten van de instellingen verwijdert ook de cloud-aanmeldingen die op dit apparaat zijn opgeslagen. Wat in de cloud is opgeslagen, wordt nooit aangeraakt.

## 8. Inplannen en retentie

VDBackup kan back-ups, en herstelbewerkingen, automatisch volgens een schema uitvoeren. In de
planner definieer je een taak met:

- een **doel**: een enkele app, een set apps, of **alle apps** die je zelf hebt geïnstalleerd (systeem-apps vallen erbuiten en uitgesloten apps worden overgeslagen), en de te gebruiken items/modus,
- de **gebruikers om te back-uppen**: op een apparaat met meer dan één gebruiker kies je specifieke
  gebruikers of **Alle gebruikers** (wat ook een later toegevoegde gebruiker dekt, zoals een werkprofiel),
  en de taak draait dan één back-up per gebruiker,
- een **actie**: **Back-up maken** (de standaard) of **Nieuwste herstellen**, die de meest recente
  back-up van elke doel-app in de interne opslag herstelt,
- een bestemming,
- een **cron-achtig schema**: elk uur, dagelijks of wekelijks, op een tijd die je kiest (HH:MM),
- een **retentie**-instelling: **bewaar N** meest recente back-ups van elke app, oudere worden
  automatisch gesnoeid (alleen interne opslag, zie hieronder),
- optionele **uitvoeringsvoorwaarden**: alleen op **Wi-Fi**, alleen tijdens **opladen**, alleen
  op of boven een **minimum accuniveau**, en alleen op gekozen **weekdagen**.

Geplande taken worden geactiveerd door een boot-tijd-heartbeat in de module: wanneer een taak
verschuldigd is draait het, legt zijn laatste-looptijd vast zodat het niet twee keer afgaat, en
past retentie toe om oude back-ups te snoeien. Omdat alles als root op de achtergrond draait,
hebben geplande back-ups niet nodig dat de WebUI open is.

**Wat retentie omvat.** Keep-N werkt op de back-ups in `/sdcard/VDBackup`. Back-ups die alleen op een
SD-kaart, een cloud-remote of Telegram staan worden niet gesnoeid, verwijder oude daar dus zelf via de
WebUI, of zet **Pas "Laatste N behouden" ook toe op clouds en Momentopnamen** aan in Instellingen. De
oudere worden dan ook daar verwijderd, waarbij alleen meetelt wat dit apparaat vanaf v1.31 heeft
verstuurd. Vastgemaakte back-ups blijven altijd behouden, en ook een Volledige back-up die een
Differentiële nog nodig heeft. Back-ups die je met de hand start worden alleen gesnoeid als je **Pas
"Laatste N behouden" ook toe op handmatige back-ups** aanzet.

**Mappen en `/data/adb`.** Een taak kan in plaats van apps een of meer mappen, of `/data/adb`,
back-uppen. Keep-N telt dan de kopieën van elke map, of van `/data/adb`. Een mapback-up die je
zelf start, accepteert ook meerdere mappen tegelijk.

**Uitvoeringsvoorwaarden (gates).** Een geplande taak kan voorwaarden dragen waaraan voldaan moet
zijn voordat hij draait: alleen Wi-Fi, alleen opladen, een minimum accuniveau en specifieke
weekdagen. Wanneer een taak verschuldigd is maar aan een voorwaarde niet is voldaan, wordt hij
**overgeslagen en bij de volgende controle opnieuw geprobeerd**. Zijn schema rukt niet op, zodat hij
draait zodra de voorwaarde is vervuld. Een ingebouwde thermische veiligheidscontrole slaat een
geplande taak ook over terwijl het apparaat te heet is. Elke dergelijke overslag wordt vastgelegd in
het activiteitenlogboek.

**Gepland herstel overschrijft bij elke run.** Een **Nieuwste herstellen**-taak herstelt bij elke keer dat
hij afgaat opnieuw de meest recente back-up van elke doel-app, en herstel is destructief: bij elke run
**overschrijft het de huidige gegevens van de app** met de meest recente back-up. Dit is bewust en
opt-in, kies het alleen wanneer je de doelen op hun meest recente back-up wilt houden.

**Automatische back-up bij installatie/update.** In Instellingen kun je **automatische back-up**
inschakelen: dezelfde achtergrond-heartbeat merkt apps op die nieuw geïnstalleerd of bijgewerkt
zijn en back-upt ze voor je (met keep-N-retentie). De eerste keer draaien registreert alleen wat
er geïnstalleerd is, zodat het inschakelen nooit je hele apparaat in één keer back-upt.

**Uitgesloten apps (blocklist).** Ook in Instellingen kun je apps uitsluiten waarvan je nooit
wilt dat ze automatisch of volgens een schema geback-upt worden, je kunt er meerdere tegelijk
toevoegen (multiselectie), en uitgesloten apps worden door beide overgeslagen.

**Back-upvoorinstellingen.** Ook in Instellingen kun je benoemde voorinstellingen opslaan, sets van op te nemen items, zoals alleen APK of APK + OBB, en er een kiezen in het back-updialoog om de itemkeuzes in één keer te vullen.

**Back-upitems per app.** Ook in Instellingen kun je precies kiezen welke items elke app back-upt in bulk-, automatische en geplande back-ups, bijvoorbeeld alleen APK, of APK + OBB. Bij een losse handmatige back-up kun je nog steeds kiezen, uitgaand van de set van de app. Apps die je hier niet instelt, back-uppen alles.

**App-tags.** Tik op een app in Instellingen (Items en tags per app) om deze vrije labels te geven,
bijvoorbeeld games of work. Je labels verschijnen dan als tik-om-te-schakelen chips boven de
app-lijst: tik er een of meer aan om de apps te tonen die een ervan dragen, en back-up de hele groep
in één keer. Je kunt het ook openen via het tabblad Apps: tik op een app en dan op Items en tags. Op
dezelfde plek staat een **Notitie** in vrije tekst voor de app.

**Activiteitenlogboek.** Het Schema-tabblad heeft een knop **Activiteitenlogboek bekijken** die
een volledig scherm (direct) opent met het lokale auditspoor, back-ups, herstelbewerkingen,
verwijderingen, geplande en automatische runs, en snoeiingen, nieuwste eerst. Een actie
**Logboek exporteren** slaat een logbestand (onder de back-upmap) op dat je aan een feedback- of
bugrapport kunt toevoegen.

## 9. Inmigreren: Neo-Backup en Android-DataBackup importeren

Als je van Neo-Backup of Android-DataBackup komt, hoef je niet opnieuw te beginnen. Vanuit het
**Back-ups**-tabblad kun je je bestaande back-ups **importeren**:

1. Wijs VDBackup naar je bestaande Neo-Backup- of Android-DataBackup-back-uplocatie (import-scan
   somt op wat het daar vindt).
2. Kies welke back-ups je wilt importeren.
3. Start de import. Zoals andere langdurige operaties draait het losgekoppeld met live voortgang.

**Wachtwoordversleutelde Neo-Backup-back-ups worden ondersteund.** De AES-256-versleutelde
back-ups van Neo-Backup kunnen worden geïmporteerd, je wordt **om het wachtwoord gevraagd**
wanneer het nodig is, en het wachtwoord wordt alleen gebruikt om te ontsleutelen, nooit
opgeslagen in de opdrachtregel.

## 10. SSAID (apparaat-ANDROID_ID)

SSAID is de per-app-`ANDROID_ID`, een identificatie op apparaatniveau die sommige apps lezen.
VDBackup kan er een back-up van maken en het herstellen, maar dit is het gevoeligste wat het
aanraakt, dus het wordt met extra zorg behandeld:

- **Het is OPTIONEEL en standaard UIT.** VDBackup zal **nooit** SSAID vastleggen of herstellen
  tenzij je het expliciet inschakelt voor die taak. De WebUI toont een duidelijk gemarkeerde,
  gemarkeerde "Optioneel"-kennisgeving overal waar SSAID verschijnt (back-up en restore),
  en het blijft uit totdat je je ervoor aanmeldt.
- **Het wordt bij herstel pas na een herstart toegepast.** De Android-instellingenprovider
  cachet deze waarden, zodat een hersteld SSAID pas van kracht wordt nadat je het apparaat
  herstart.
  Herstart voordat je de herstelde app opent: eerder geopend registreert hij zich met een nieuwe ID.
- **De vorige waarde wordt altijd eerst geback-upt.** Voordat een SSAID wordt overschreven,
  kopieert VDBackup de live `settings_ssaid.xml` byte-voor-byte naar een back-up met tijdstempel
  (die nooit automatisch wordt verwijderd). Als die veiligheidskopie niet kan worden gemaakt,
  gebeurt het overschrijven niet. Om terug te rollen, herstel je dat opgeslagen bestand en
  herstart je.

**Aanbeveling:** laat SSAID uit tenzij je specifiek weet dat je het nodig hebt (bijvoorbeeld
een bepaalde app die zich aan de apparaat-ID koppelt en die je bewust migreert). Voor gewone
app- en gegevensback-ups heb je het niet nodig.

## 11. Overdraagbaarheid: back-ups openen op een pc

Je back-ups zitten **niet vast aan deze module** en zijn **nooit hardwaregebonden**. Alles
gebruikt standaardformaten, zodat je een back-up op Windows, macOS of Linux kunt openen zonder
VDBackup geïnstalleerd.

De map van een Volledige back-up bevat een `manifest.json` (de bron van waarheid die elk bestand, de app-versie
en de oorspronkelijke eigenaar/context beschrijft), de APK's als `*.apk.zst` en de gegevensarchieven
als `<item>.tar.zst` (of `.tar.gz`, `.tar.lz4`, of gewone `.tar` zonder compressie), optioneel met
een achterliggende `.age` wanneer versleuteld.

Om er een op een pc te openen, kort gezegd:

- **Ontsleutelen** (alleen als het bestand eindigt op `.age`) met het standaard `age`-gereedschap en
  je wachtwoordzin.
- **Decomprimeren en uitpakken**: `.tar.zst` met `zstd` dan `tar`, `.tar.gz` met `tar` direct,
  `.tar.lz4` met de tool `lz4` (`lz4 -d`) dan `tar`. Een APK is gewoon een zstd-gecomprimeerd APK,
  dus het decomprimeren van `base.apk.zst` geeft je een normaal installeerbaar `base.apk`.
- **Differentiële** back-ups hebben de Volledige nodig waaruit ze zijn gemaakt, genoemd in `base` binnen
  `manifest.json`. Pak eerst de Volledige uit en de differentiële eroverheen, beide met GNU tar en
  `--listed-incremental=/dev/null`. Zonder die optie komen bestanden terug die sinds de Volledige zijn
  verwijderd.
- **Telegram**-back-ups worden gedownload als één `<package>__<date>_<version>.vdb.tar`. Pak die uit
  met `tar` en je hebt de normale back-upmap.
- **Momentopname**-repository's open je met de standaardtool `restic` en het wachtwoord van de
  repository.

Elke versleutelde back-up wordt geleverd met een **RECOVERY**-notitie die de exacte
kopieer-plak-commando's voor Windows, macOS en Linux bevat. Zie
[`../module/etc/RECOVERY.md`](RECOVERY.md) voor de volledige, stap-voor-stap-kit.

Merk op dat SELinux-contexten, uid/gid en modi binnen de tar worden opgeslagen en alleen
correct opnieuw worden toegepast wanneer je op Android herstelt, op een pc krijg je nog steeds
al je bestanden, alleen zonder dat het Android-specifieke eigendom wordt afgedwongen.

## 12. VDBackup aansturen vanuit een AI-assistent

VDBackup is gebouwd om vriendelijk te zijn voor AI-assistenten en -agenten, niet alleen voor
mensen. De WebUI is slechts één client van een kleine JSON-API, een agent kan **elke** actie
van de module headless beheren via diezelfde API (elk commando geeft een enkel JSON-object
terug, langdurige operaties draaien losgekoppeld en je polt hun voortgang, en dezelfde
veiligheidsrails gelden, SSAID blijft opt-in, muterende acties blijven bevestigd en
geaudit).

Als je wilt dat een assistent je back-ups en herstelbewerkingen voor je uitvoert, wijs hem dan
naar [`AI-AGENTS.md`](AI-AGENTS.md), dat het volledige besturingsoppervlak documenteert: het
commandocontract, elk verb met zijn argumenten en retourwaarde, en de veiligheidsregels die
een agent moet respecteren.

## 13. Problemen oplossen en FAQ

**Waar zijn de logboeken?** Onder de module-statusmap, `/data/adb/vdbackup/logs/`. Live
voortgang voor een lopende operatie staat in `progress-<opid>.json`, en het **auditspoor** van
muterende acties (restore, delete, import, SSAID-wijzigingen) staat in `audit.jsonl`.

**Een back-up/restore lijkt vast te zitten of ik heb de WebUI gesloten.** Operaties draaien
losgekoppeld, dus het sluiten van de WebUI stopt ze niet. Heropen de WebUI en het haakt
opnieuw aan bij elke lopende operatie en toont de huidige voortgang.

**Ik kreeg een `ERR_...`-bericht.** Fouten worden gemeld met een duidelijke code. Een paar
veelvoorkomende:
- `ERR_VERIFY`, een geschreven archief kwam niet overeen met zijn manifest-hash (de
  verificatie ving een slechte back-up op). Draai de back-up opnieuw.
- `ERR_RESTORE_TEST`, een restore-test is mislukt, de back-up pakte niet schoon uit/verifieerde
  niet schoon en je live-app bleef onaangeraakt.
- `ERR_UNSAFE_ARCHIVE`, een archief werd geweigerd omdat het buiten zijn doelmap probeerde te
  schrijven (absolute of `..`-paden). Dit beschermt je tegen een gemanipuleerde back-up, er werd
  niets geschreven.
- `ERR_QUOTA`, een cloud-remote had niet genoeg vrije ruimte voor een Volledige upload, de back-up
  werd gestopt voordat er iets werd geüpload.
- `ERR_CRYPTO_PASS`, versleuteling staat aan maar er is geen wachtwoordzin opgegeven of opgeslagen,
  of de opgegeven wachtwoordzin is onjuist.
- `ERR_DEST_AUTH`, de bestemming weigerde de login. Controleer bij een SD-kaart of USB-station of
  die is geplaatst.
- `ERR_DEST_UNREACH` of `ERR_DEST_TIMEOUT`, de bestemming was niet bereikbaar of deed er te lang
  over om te antwoorden. Controleer het netwerk en het adres.
- `ERR_DEST_DENIED` of `ERR_DEST_PATH`, de login werkt, maar die map is niet bruikbaar: geen
  toestemming, of ze bestaat niet.
- `ERR_RESTORE_SPACE`, er is niet genoeg vrije ruimte om te herstellen. Dit wordt als eerste
  gecontroleerd, dus er is niets gewijzigd.
- `ERR_NO_ITEMS`, de back-up bevat geen van de items die je hebt geselecteerd.
- `ERR_MIRROR_ENC`, een Spiegel kan niet versleuteld worden. Gebruik Volledig of Momentopname voor
  een versleutelde back-up.
- `ERR_DEST_EXISTS` of `ERR_REMOTE_EXISTS`, de naam is al in gebruik door een andere bestemming of
  remote.
- `WARN_SNAPSHOT_PARTIAL`, de momentopname is opgeslagen zonder enkele bestanden die niet gelezen
  konden worden.
- `ERR_CANCELLED`, je hebt de operatie geannuleerd.
- `ERR_WORKER_DIED`, de operatie stopte voordat ze klaar kon zijn, vaak omdat het apparaat weinig
  geheugen had. Voer haar opnieuw uit.

**Mijn remote-bestemming mislukt.** Gebruik de bestemmings-**test** in het Bestemmingen-tabblad
om inloggegevens en connectiviteit te valideren. Onthoud dat alleen cloudbestemmingen het
netwerk nodig hebben, lokale back-up/restore is volledig offline.

**Belt iets hiervan naar huis of downloadt het tijdens runtime?** Het meldt niemand iets over jou of
je back-ups. Afgezien van de cloudbestemmingen die je instelt, gebruikt het het netwerk voor twee
dingen. Het controleert op module-updates en installeert ze, en de automatische installatie kan
worden uitgeschakeld op het tabblad **Updates**. Alleen in de **lite**-editie downloadt het `rclone`
en `restic` één keer, nadat je akkoord bent gegaan.

**Herstelt mijn back-up op een andere telefoon?** Ja, back-ups zijn overdraagbaar en niet
gebonden aan apparaathardware. (SSAID is de enige apparaatspecifieke uitzondering, en het is
opt-in en wordt bij herstart toegepast, zie [sectie 10](#10-ssaid-apparaat-android_id).)

**Mijn versleutelde back-up wil niet openen, ik ben de wachtwoordzin kwijt.** Er is door het
ontwerp geen herstelachterdeur, de wachtwoordzin is wat de back-up beschermt. Bewaar hem veilig.

## 14. Verwijderen

Verwijder VDBackup zoals elke andere module via je KernelSU- / APatch- / Magisk-manager. Verwijderen **behoudt je opzet** en wist alleen tijdelijke status, dus later opnieuw installeren pakt je configuratie, bestemmingen en planningen weer op. Het behoudt je back-ups onder `/sdcard/VDBackup` (standaardformaten, op een pc te openen zonder de module), je configuratie onder `/data/adb/vdbackup`, en je opgeslagen inloggegevens, de rclone.conf en de age-sleutel onder credential-versleutelde `/data/misc_ce/0/vdbackup` (vergrendeld tot de eerste ontgrendeling). Om een hiervan ook te verwijderen, verwijder die map na het verwijderen handmatig.

<!-- doc-footer -->

---

> _Deze documentatie is gegenereerd met Claude (Anthropic) en wordt onderhouden door VD171. Correcties en verbeteringen zijn welkom, zie [CONTRIBUTING.md](CONTRIBUTING.md)._
