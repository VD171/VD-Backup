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
  <b>Volledige back-up en herstel van apps en gegevens als root, volledig aangestuurd vanuit een WebUI.</b><br>
  KernelSU- / APatch- / Magisk-module. Geen "su verlenen"-prompt, geen omschakelen van <code>sucompat</code>.
</p>

<p align="center">
  <a href="https://github.com/VD171/VD-Backup/releases">Releases</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/nl-Home">Wiki</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/nl-USER-GUIDE">Gebruikershandleiding</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/nl-AI-AGENTS">AI-agenten</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/nl-ARCHITECTURE">Architectuur</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/nl-BINARIES">Meegeleverde binaries</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/nl-CHANGELOG">Changelog</a> ·
  <a href="https://xdaforums.com/t/VD-Backup.4807267/">XDA thread</a>
</p>

> **Languages:** [English](README.md) · [العربية](README.ar.md) · [Čeština](README.cs.md) · [Deutsch](README.de.md) · [Español](README.es.md) · [فارسی](README.fa.md) · [Français](README.fr.md) · [हिन्दी](README.hi.md) · [Bahasa Indonesia](README.id.md) · [Italiano](README.it.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · Nederlands · [Polski](README.pl.md) · [Português](README.pt.md) · [Русский](README.ru.md) · [Svenska](README.sv.md) · [ไทย](README.th.md) · [Türkçe](README.tr.md) · [Українська](README.uk.md) · [Tiếng Việt](README.vi.md) · [中文](README.zh.md)

| Start | Apps | Planning |
|:---:|:---:|:---:|
| <img src="docs/screenshots/nl/home-dark.png" alt="Start" width="100%"> | <img src="docs/screenshots/nl/apps-dark.png" alt="Apps" width="100%"> | <img src="docs/screenshots/nl/schedule-dark.png" alt="Planning" width="100%"> |
| **Bestemmingen** | **Instellingen** | **Activiteitenlogboek** |
| <img src="docs/screenshots/nl/destinations-dark.png" alt="Bestemmingen" width="100%"> | <img src="docs/screenshots/nl/settings-dark.png" alt="Instellingen" width="100%"> | <img src="docs/screenshots/nl/activitylog-dark.png" alt="Activiteitenlogboek" width="100%"> |

---

## Waarom

VDBackup is een root-**WebUI-module** die je apps en hun gegevens back-upt en herstelt
**zonder begeleidende app voor de kernfuncties**: omdat de module al root is, valt er
niets te "toestaan". Het doel is om alles te dekken wat de populaire back-upapps doen, op
één plek, met een overzichtelijke WebUI.

Het is bedoeld als de open, root-native **opvolger van Swift Backup, Neo-Backup en
Android-DataBackup**: de vereniging van wat zij doen, onder AGPLv3, en het kan zelfs
bestaande back-ups van Neo-Backup en Android-DataBackup importeren zodat je kunt overstappen.

## Functies

- **Apps:** APK (basis + splits), app-gegevens (`/data/data`), apparaatbeveiligde gegevens
  (`/data/user_de`), externe gegevens (`Android/data`), OBB, media.
- **Systeem-/speciale gegevens:** machtigingen, AppOps en (optioneel) SSAID, waar root dit toelaat.
- **Back-upmodi:** **Volledig** (draagbare `tar.zst`), **Momentopname** (incrementeel +
  geversioneerd, via `restic`), **Spiegel** (1:1-synchronisatie, via `rclone`/`rsync`) en
  **Differentieel** (alleen wat er sinds de laatste Volledige is veranderd, als een standaard incrementele `tar`, gecomprimeerd zoals een Volledige).
- **Getrouw behoud:** SELinux-contexten, uid/gid, modi, xattr en capabilities.
- **Compressie:** geen / lz4 / zstd / gzip (gzip = "compatibiliteitsmodus", opent overal).
- **Versleuteling:** optioneel en draagbaar (`age` + wachtwoordzin), nooit
  gebonden aan de apparaathardware, zodat een back-up op een ander apparaat wordt hersteld of op een pc wordt geopend. Een versleutelde back-up verzegelt ook zijn metadata (machtigingen, app-label, de bestandslijst), zodat de bestanden alleen niets prijsgeven, terwijl de WebUI hem nog steeds meteen vermeldt.
- **Bestemmingen:** lokale opslag, SD-kaart of USB-station, SFTP, SMB, WebDAV, FTP, S3 en 70+ meer
  (`rclone`), plus `restic`-repository's. Optioneel Google Drive via een piepkleine optionele
  begeleider.
- **Telegram:** maak een back-up naar een privé-Telegram-kanaal als onbeperkte cloudopslag via
  MTProto, herstellen en verwijderen ook vanuit de WebUI.
- **Integriteit:** gegevensarchieven worden na elke back-up geverifieerd tegen het manifest, een
  controle op beschadiging leest de back-ups die je al hebt opnieuw, en droogloop (dry-run) en
  hersteltest laten je controleren zonder iets aan te raken.
- **Selectief herstel en herstel in batch:** herstel een willekeurige deelverzameling van de items van
  een back-up, of selecteer meerdere back-ups en herstel ze allemaal tegelijk, verwijder back-ups en
  houd een activiteiten-/auditlogboek bij van elke destructieve actie.
- **Speciale back-ups:** berichten (SMS/MMS/RCS), contacten en belgeschiedenis, Wi-Fi en Bluetooth,
  agenda, achtergrond, private DNS en (opt-in) de volledige systeeminstellingen, met een optionele
  draagbare JSON-export van berichten, belgeschiedenis, contacten en agenda die je op een pc kunt openen.
- **Systeembestanden (`/data/adb`):** maak een back-up van de root-omgeving zelf (modules, hun
  gegevens en configuraties) alles of een subboom die je kiest uit een bestandsboom, waarbij elk
  bestand wordt hersteld naar zijn oorspronkelijke eigenaar en SELinux-context zodat root blijft werken. Geavanceerd, alleen wat je kiest.
- **Op KeyStore gebaseerde geheimen:** detecteert apps waarvan de logins achter een Android
  KeyStore-sleutel leven (AndroidX EncryptedSharedPreferences, flutter_secure_storage, of elke app
  die een sleutel bezit) en neemt hun sleutels en hun Android-accounts mee in een versleutelde
  back-up of een Momentopname. Een herstel zet ze terug zonder herstart en probeert elke sleutel,
  zodat je weet of je je opnieuw moet aanmelden. Een geavanceerde **KeyStore-kluis** kan de hele
  keystore van het apparaat snapshotten en herstellen op **dezelfde software-KeyMint-backend**
  (TEESimulator, OhMyKeymint, TrickyStore), met automatische bekend-goede veiligheidskopieën bij het
  opstarten.
- **Planning + automatisering:** terugkerende **back-up- of hersteltaken** gericht op een app, een
  set, of alle apps die je zelf hebt geïnstalleerd, voor een of meer Android-gebruikers (een
  werkprofiel inbegrepen), met keep-N-opschoning, plus optionele automatische back-up bij
  installatie/update en een lijst met uitgesloten apps.
- **Installatiebron:** herstelde apps melden standaard de Play Store als hun installatiebron
  (in/uit te schakelen), een geavanceerde optionele instelling vervalst ook het initiërende pakket en de bron.
- **System-app-aankoppeling:** koppel een geïnstalleerde app, of herstel er een waarvan een back-up is
  gemaakt, als system-app aan zonder de echte `/system`-partitie aan te raken (systemless overlay-submodule,
  NoMount-bewust), met een suggestie en controle om hem met HMA-OSS en SUSFS te verbergen.
- **Achtergrond:** back-up/herstel draaien losgekoppeld en overleven het sluiten van de
  WebUI, met meldingen bij start/voltooiing.
- **Migreren:** importeert bestaande back-ups van Neo-Backup en Android-DataBackup,
  inclusief met wachtwoord versleutelde.

## AI-agents

VDBackup is gebouwd om AI-assistenten en -agenten welkom te heten, niet alleen mensen. De engine
spreekt JSON (elk `helper.sh`-werkwoord geeft één JSON-object terug), de code, documentatie en
bestandsstructuur zijn ingericht voor machinaal lezen, en bijdragen met AI-hulp worden net als alle
andere beoordeeld en geaccepteerd. Een agent kan **elke** actie van de module headless beheren via
dezelfde API die de WebUI gebruikt. Zie **[docs/AI-AGENTS.md](docs/AI-AGENTS.md)** voor het
volledige besturingsoppervlak, en [CONTRIBUTING.md](CONTRIBUTING.md#ai-contributors-welcome) om bij
te dragen.

## Installatie

1. Download de nieuwste `VD-Backup-<version>-<edition>.zip` van
   [Releases](https://github.com/VD171/VD-Backup/releases) (Android 8.0 of nieuwer, de edities
   worden hieronder uitgelegd).
2. Flash het in de KernelSU- / APatch- / Magisk-manager, meteen bruikbaar, geen herstart nodig.
3. Open de **WebUI** van de module om back-ups te configureren en uit te voeren. Dat is alles.

**Edities.** Zes zips per release. `universal-full`, elke architectuur en elke binary ingebouwd
(incl. `rclone` voor cloud-providers, `restic` voor snapshots), volledig offline, er wordt nooit
iets gedownload, elk apparaat, grootst. `universal-lite`, elke architectuur zonder de twee grootste
binaries (`rclone`, `restic`), de kleinste die op elk apparaat werkt, doet nog steeds lokale
back-ups en een lokale Spiegel zonder download, en de eerste keer dat je een cloud-bestemming
(`rclone`) of snapshot-modus (`restic`) gebruikt, biedt het aan die kleine architectuurspecifieke
add-on eenmalig te downloaden (geverifieerd met SHA-256) en te cachen, zodat die functies ook
werken. `<abi>-full` (`arm64-v8a`, `armeabi-v7a`, `x86`, `x86_64`), één architectuur met elke binary
ingebouwd, veel kleiner dan `universal-full`. Ken je je architectuur -> kies `<abi>-full`, wil je
één zip voor elk apparaat en vind je een eenmalige download voor cloud of snapshots geen bezwaar ->
`universal-lite`, wil je alles ingebouwd zonder downloads (offline / herstel) -> een full-editie.
Zie [Releases](https://github.com/VD171/VD-Backup/releases).

Nieuw hier? De [Gebruikershandleiding](docs/USER-GUIDE.md) leidt je van installatie tot herstel.

## Beveiliging

VDBackup draait als root en verwerkt je app-gegevens en, optioneel, je inloggegevens en
wachtwoordzinnen voor versleuteling, een back-up kan gevoelige gegevens bevatten, bescherm hem dus
met een wachtwoordzin en bewaar hem op een plek die je vertrouwt. Inloggegevens worden bewaard in
bestanden die alleen root kan lezen, op de credential-versleutelde opslag van Android, die na een
herstart vergrendeld blijft tot de eerste ontgrendeling. De versleuteling van back-ups is nooit
gebonden aan de hardware van het apparaat, dus de wachtwoordzin is wat een versleutelde back-up
beschermt. Meld een kwetsbaarheid volgens [SECURITY.md](SECURITY.md).

## Bouwen

De module is shell + WebUI plus statische binaries per ABI (`tar`, `zstd`, `lz4`,
`rclone`, `rsync`, ssh, `restic`) gebouwd voor `armeabi-v7a`, `arm64-v8a`, `x86`,
`x86_64`. Zie [CONTRIBUTING.md](CONTRIBUTING.md) en de CI-workflows.

## Overdraagbaarheid

Je back-ups zitten **niet vast aan deze module**. Alles gebruikt standaardformaten
(`tar`, `gzip`, `zstd`, `lz4`, `age`, `restic`) die op Windows, macOS en Linux openen met
gangbare hulpmiddelen of bestandsbeheerders. Elke versleutelde back-up wordt geleverd met
een **RECOVERY**-notitie met de exacte opdrachten om op een pc te ontsleutelen en uit te pakken.

## Incrementele updates (VDLU)

VDBackup bevat de **[VDLiveUpdate](https://github.com/VD171/VDLiveUpdate) (VDLU)**-engine
(ingebouwd in `vdlu/`): de module werkt zichzelf bij door alleen de bestanden op te halen die zijn
gewijzigd (inhoud-geadresseerde blobs + een ondertekende `manifest.json`), in plaats van de hele
`.zip` opnieuw te downloaden. **Hardened**-profiel: de ed25519-handtekening is verplicht en downgrades
worden geblokkeerd, de volledige `.zip` blijft geldig als terugval.

- **Live** (geen herstart voor bijna alles): updates worden toegepast wanneer de WebUI opent of op de
  achtergrond bij het opstarten via `service.sh`, een no-op wanneer er geen feed bereikbaar is.
  De paar bestanden die Android alleen bij het opstarten leest, wachten op de volgende herstart, en de WebUI meldt dat.
- **Status** in `/data/adb/vdbackup/vdlu/`, buiten de module, zodat het een herflash overleeft.
- **WebUI:** een paneel **Updates** met een voortgangstoast en annuleren. Automatische updates staan
  standaard aan, bij het opstarten en wanneer de WebUI opent, en kunnen daar worden uitgeschakeld.

## Documentatie

- **[Wiki](https://github.com/VD171/VD-Backup/wiki/nl-Home)**: de documentatie, online te doorbladeren.
- **[Gebruikershandleiding](https://github.com/VD171/VD-Backup/wiki/nl-USER-GUIDE)**: van begin tot eind, van installatie tot herstel.
- **[AI-agenten](https://github.com/VD171/VD-Backup/wiki/nl-AI-AGENTS)**: stuur elke actie headless aan via de JSON-API.
- **[Architectuur](https://github.com/VD171/VD-Backup/wiki/nl-ARCHITECTURE)** en **[Bestandsstructuur](https://github.com/VD171/VD-Backup/wiki/nl-FILE-STRUCTURE)**: hoe het werkt.
- **[Meegeleverde binaries](https://github.com/VD171/VD-Backup/wiki/nl-BINARIES)**: herkomst en SHA-256 van elke voorgecompileerde binary, voor een volledige audit.
- **[Herstel](https://github.com/VD171/VD-Backup/wiki/nl-RECOVERY)**: een back-up op een pc openen
  en ontsleutelen, zonder de module.
- **[Bijdragen](https://github.com/VD171/VD-Backup/wiki/nl-CONTRIBUTING)** en **[Beveiliging](https://github.com/VD171/VD-Backup/wiki/nl-SECURITY)**.
- **[Changelog](https://github.com/VD171/VD-Backup/wiki/nl-CHANGELOG)** en **[Gedragscode](https://github.com/VD171/VD-Backup/wiki/nl-CODE_OF_CONDUCT)**.

<!-- /vd-docs -->

## Zie ook

- **[COPG-VD](https://github.com/VD171/COPG-VD)**: globale spoofing van de apparaatvingerafdruk, voor het hele apparaat met bereik per app en een WebUI.
- **[VDdropbear](https://github.com/VD171/VD-dropbear)**: een zelfstandige SSH-daemon met root (Dropbear).
- **[VDGoogle](https://github.com/VD171/VD-Google)**: je Google-diensten (RCS, Wallet, Play Integrity-attestaties), op je apparaat gelezen via root.
- **[VDInstaller](https://github.com/VD171/VD-Installer)**: een moeiteloze root-sideload-installer voor losse, batch- en split-APK's, met een schakelaar voor de Play Protect-verifier en spoofing van de installatiebron.
- **[VDInfos](https://github.com/VD171/VD-Infos)**: een methode-debugger voor het apparaat die elk item leest via elke methode die het kan lezen en ze naast elkaar vergelijkt.
- **[VDLiveUpdate](https://github.com/VD171/VDLiveUpdate)**: een flashloze, incrementele zelfupdate-engine, ingebed in KernelSU-, APatch- en Magisk-modules.
- **[VDModules](https://github.com/VD171/VD-Modules)**: de thuisbasis en catalogus van het Android-ecosysteem van VD171.
- **[@VictorGabriel7Dev/build.prop](https://github.com/VictorGabriel7Dev/build.prop)**: een dataset met Pixel-`build.prop`-vingerafdrukken (fork van [@T3SL4](https://github.com/0x11DFE)).
- **[@VictorGabriel7Dev/mtproto-store](https://github.com/VictorGabriel7Dev/mtproto-store)**: gebruik Telegram als objectopslag vanuit een kleine Go-CLI.

## Contacten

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

## Licentie

[GNU AGPL-3.0-or-later](LICENSE). Netwerk-copyleft: als je een gewijzigde versie draait,
ook als dienst, moet je de broncode ervan aanbieden.

## Handelsmerken

VDBackup is een onafhankelijk, onofficieel project. Het is niet verbonden met, onderschreven door
of gesponsord door Google LLC of enige andere leverancier. "Google Drive", "Android" en verwante
namen en logo's zijn handelsmerken van hun respectieve eigenaren. VDBackup draait op je apparaat
en uploadt alleen naar de bestemmingen die je instelt.

## Labels

`android` `backup` `restore` `app-data` `migration` `neo-backup` `databackup` `kernelsu` `apatch` `magisk` `webui` `root` `tar` `zstd` `restic` `rclone` `age` `encryption` `ssaid` `appops` `on-device` `agpl` `ai-friendly` `telegram` `rcs` `vdbackup`

---

📣 **Word lid van het kanaal voor updates:** @Priv8_VD https://t.me/Priv8_VD
