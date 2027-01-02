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
  <b>Fullständig säkerhetskopiering och återställning av appar och data som root, helt styrd från ett WebUI.</b><br>
  KernelSU- / APatch- / Magisk-modul. Ingen "bevilja su"-fråga, ingen växling av <code>sucompat</code>.
</p>

<p align="center">
  <a href="https://github.com/VD171/VD-Backup/releases">Releases</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/sv-Home">Wiki</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/sv-USER-GUIDE">Användarguide</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/sv-AI-AGENTS">AI-agenter</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/sv-ARCHITECTURE">Arkitektur</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/sv-BINARIES">Medföljande binärer</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/sv-CHANGELOG">Ändringslogg</a> ·
  <a href="https://xdaforums.com/t/VD-Backup.4807267/">XDA thread</a>
</p>

> **Languages:** [English](README.md) · [العربية](README.ar.md) · [Čeština](README.cs.md) · [Deutsch](README.de.md) · [Español](README.es.md) · [فارسی](README.fa.md) · [Français](README.fr.md) · [हिन्दी](README.hi.md) · [Bahasa Indonesia](README.id.md) · [Italiano](README.it.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Nederlands](README.nl.md) · [Polski](README.pl.md) · [Português](README.pt.md) · [Русский](README.ru.md) · Svenska · [ไทย](README.th.md) · [Türkçe](README.tr.md) · [Українська](README.uk.md) · [Tiếng Việt](README.vi.md) · [中文](README.zh.md)

| Hem | Appar | Schema |
|:---:|:---:|:---:|
| <img src="docs/screenshots/sv/home-dark.png" alt="Hem" width="100%"> | <img src="docs/screenshots/sv/apps-dark.png" alt="Appar" width="100%"> | <img src="docs/screenshots/sv/schedule-dark.png" alt="Schema" width="100%"> |
| **Mål** | **Inställningar** | **Aktivitetslogg** |
| <img src="docs/screenshots/sv/destinations-dark.png" alt="Mål" width="100%"> | <img src="docs/screenshots/sv/settings-dark.png" alt="Inställningar" width="100%"> | <img src="docs/screenshots/sv/activitylog-dark.png" alt="Aktivitetslogg" width="100%"> |

---

## Varför

VDBackup är en root-**WebUI-modul** som säkerhetskopierar och återställer dina appar och
deras data **utan en följeslagarapp för kärnfunktionerna**: eftersom modulen redan är
root finns det inget att "tillåta". Målet är att täcka allt som de populära
säkerhetskopieringsapparna gör, på ett ställe, med ett rent WebUI.

Den är tänkt som den öppna, root-nativa **efterföljaren till Swift Backup, Neo-Backup och
Android-DataBackup**: föreningen av vad de gör, under AGPLv3, och den kan till och med
importera befintliga säkerhetskopior från Neo-Backup och Android-DataBackup så att du kan flytta över.

## Funktioner

- **Appar:** APK (bas + splits), appdata (`/data/data`), enhetsskyddad data
  (`/data/user_de`), extern data (`Android/data`), OBB, media.
- **System-/specialdata:** behörigheter, AppOps och (valfritt) SSAID, där root tillåter.
- **Säkerhetskopieringslägen:** **Fullständig** (portabel `tar.zst`), **Ögonblicksbild**
  (inkrementell + versionshanterad, via `restic`), **Spegel** (1:1-synkronisering, via
  `rclone`/`rsync`) och **Differentiell** (endast det som ändrats sedan den senaste Fullständiga,
  som en inkrementell `tar` i standardformat, komprimerad som en Fullständig).
- **Troget bevarande:** SELinux-kontexter, uid/gid, lägen, xattr och capabilities.
- **Komprimering:** ingen / lz4 / zstd / gzip (gzip = "kompatibilitetsläge", öppnas överallt).
- **Kryptering:** valfri och portabel (`age` + lösenfras), aldrig bunden
  till enhetens hårdvara, så att en säkerhetskopia återställs på en annan enhet eller öppnas på en dator.
  En krypterad säkerhetskopia förseglar även sin metadata (behörigheter, appens etikett, fillistan), så enbart filerna avslöjar ingenting, medan WebUI fortfarande listar den direkt.
- **Destinationer:** lokal lagring, SD-kort eller USB-minne, SFTP, SMB, WebDAV, FTP, S3 och 70+
  till (`rclone`), plus `restic`-förråd. Valfritt Google Drive via en pytteliten valfri
  följeslagare.
- **Telegram:** säkerhetskopiera till en privat Telegram-kanal som obegränsad molnlagring via MTProto, återställ och ta bort även från WebUI.
- **Integritet:** dataarkiven verifieras mot manifestet efter varje säkerhetskopiering, en
  skadekontroll läser om de säkerhetskopior du redan har, och torrkörning (dry-run) och
  återställningstest låter dig kontrollera utan att röra något.
- **Selektiv återställning och batchåterställning:** återställ valfri delmängd av en säkerhetskopias
  objekt, eller markera flera säkerhetskopior och återställ dem alla på en gång, radera säkerhetskopior
  och för en aktivitets-/revisionslogg över varje destruktiv åtgärd.
- **Särskilda säkerhetskopior:** meddelanden (SMS/MMS/RCS), kontakter och samtalslogg, Wi-Fi och
  Bluetooth, kalender, bakgrundsbild, privat DNS och (valfritt) alla systeminställningar, med en valfri
  portabel JSON-export av meddelanden, samtalslogg, kontakter och kalender som du kan öppna på en PC.
- **Systemfiler (`/data/adb`):** säkerhetskopiera själva root-miljön (moduler, deras data och
  konfigurationer) allt eller ett delträd som du väljer i ett filträd, där varje fil återställs
  med sin ursprungliga ägare och SELinux-kontext så att root fortsätter att fungera. Avancerat,
  bara det du väljer.
- **KeyStore-baserade hemligheter:** upptäcker appar vars inloggningar ligger bakom en Android
  KeyStore-nyckel (AndroidX EncryptedSharedPreferences, flutter_secure_storage, eller vilken app
  som helst som äger en nyckel), och tar med deras nycklar och Android-konton i en krypterad
  säkerhetskopia eller en ögonblicksbild. En återställning lägger tillbaka dem utan omstart och
  provar varje nyckel, så du vet om du behöver logga in igen. Ett avancerat **KeyStore-valv** kan
  ta en ögonblicksbild av och återställa enhetens hela keystore på **samma KeyMint-backend i
  mjukvara** (TEESimulator, OhMyKeymint, TrickyStore), med automatiska kända-goda skyddsåtgärder
  vid start.
- **Schemaläggning + automatisering:** återkommande jobb för **säkerhetskopiering eller
  återställning** mot en app, en uppsättning, eller alla appar du själv har installerat, för en
  eller flera Android-användare (inklusive en arbetsprofil), med keep-N-gallring, plus valfri
  auto-säkerhetskopiering vid installation/uppdatering och en lista över uteslutna appar.
- **Installationskälla:** återställda appar anger som standard Play Store som sin
  installationskälla (växlingsbart), ett avancerat tillval förfalskar även det initierande paketet och källan.
- **Montering som systemapp:** montera en installerad app, eller återställ en säkerhetskopierad, som en
  systemapp utan att röra den riktiga `/system`-partitionen (systemless overlay-undermodul, NoMount-medvetet),
  med ett förslag och en kontroll för att dölja den med HMA-OSS och SUSFS.
- **Bakgrund:** säkerhetskopiering/återställning körs frikopplat och överlever att WebUI
  stängs, med aviseringar vid start/slut.
- **Migrera in:** importerar befintliga säkerhetskopior från Neo-Backup och
  Android-DataBackup, inklusive lösenordskrypterade.

## AI-agenter

VDBackup är byggt för att välkomna AI-assistenter och -agenter, inte bara människor. Motorn talar
JSON (varje `helper.sh`-verb returnerar ett enda JSON-objekt), koden, dokumentationen och
filstrukturen är upplagda för maskinläsning, och AI-stödda bidrag granskas och accepteras som alla
andra. En agent kan administrera **varje** åtgärd i modulen huvudlöst via samma API som WebUI
använder. Se **[docs/AI-AGENTS.md](docs/AI-AGENTS.md)** för hela styrytan, och
[CONTRIBUTING.md](CONTRIBUTING.md#ai-contributors-welcome) för att bidra.

## Installation

1. Ladda ner den senaste `VD-Backup-<version>-<edition>.zip` från
   [Utgåvor](https://github.com/VD171/VD-Backup/releases) (Android 8.0 eller senare, utgåvorna
   förklaras nedan).
2. Flasha den i KernelSU- / APatch- / Magisk-hanteraren, användbar direkt, ingen omstart behövs.
3. Öppna modulens **WebUI** för att konfigurera och köra säkerhetskopior. Det är allt.

**Utgåvor.** Sex zip-filer per release. `universal-full`: alla arkitekturer och alla binärer
inbäddade (inkl. `rclone` för molnleverantörer, `restic` för ögonblicksbilder), helt offline, inget
laddas någonsin ner, alla enheter, störst. `universal-lite`: alla arkitekturer utan de två största
binärerna (`rclone`, `restic`), den minsta som fungerar på alla enheter, klarar fortfarande lokala
säkerhetskopior och en lokal Spegel utan nedladdning, och första gången du använder en
molndestination (`rclone`) eller ögonblicksbildsläge (`restic`) erbjuder den sig att ladda ner det
lilla arkitekturspecifika tillägget en gång (verifierat med SHA-256) och cachar det, så att även de
funktionerna fungerar. `<abi>-full` (`arm64-v8a`, `armeabi-v7a`, `x86`, `x86_64`): en enda
arkitektur med alla binärer inbäddade, mycket mindre än `universal-full`. Vet du din arkitektur ->
välj `<abi>-full`, vill du ha en enda zip för alla enheter och har inget emot en engångsnedladdning
för moln eller ögonblicksbilder -> `universal-lite`, vill du ha allt inbäddat utan några
nedladdningar (offline / återställning) -> en full-utgåva. Se
[Utgåvor](https://github.com/VD171/VD-Backup/releases).

Ny här? [Användarguiden](docs/USER-GUIDE.md) tar dig från installation till återställning.

## Säkerhet

VDBackup körs som root och hanterar dina appdata och, valfritt, dina autentiseringsuppgifter och
krypteringslösenfraser, en säkerhetskopia kan innehålla känsliga data, så skydda den med en
lösenfras och förvara den på en plats du litar på. Autentiseringsuppgifterna ligger i filer som
bara root kommer åt, på Androids autentiseringskrypterade lagring, låsta fram till den första
upplåsningen efter en omstart. Krypteringen av säkerhetskopior är aldrig bunden till enhetens
hårdvara, så det är lösenfrasen som skyddar en krypterad säkerhetskopia. Rapportera en sårbarhet
enligt [SECURITY.md](SECURITY.md).

## Bygga

Modulen är shell + WebUI plus statiska binärer per ABI (`tar`, `zstd`, `lz4`,
`rclone`, `rsync`, ssh, `restic`) byggda för `armeabi-v7a`, `arm64-v8a`, `x86`,
`x86_64`. Se [CONTRIBUTING.md](CONTRIBUTING.md) och CI-arbetsflödena.

## Portabilitet

Dina säkerhetskopior **är inte låsta till den här modulen**. Allt använder standardformat
(`tar`, `gzip`, `zstd`, `lz4`, `age`, `restic`) som öppnas på Windows, macOS och Linux med
vanliga verktyg eller filhanterare. Varje krypterad säkerhetskopia levereras med en
**RECOVERY**-anteckning som innehåller de exakta kommandona för att dekryptera och packa upp på en dator.

## Inkrementella uppdateringar (VDLU)

VDBackup levereras med **[VDLiveUpdate](https://github.com/VD171/VDLiveUpdate) (VDLU)**-motorn (inbäddad i `vdlu/`): modulen uppdaterar sig själv genom att bara
hämta de filer som har ändrats (innehållsadresserade blobbar + en signerad `manifest.json`), i stället för att
ladda ner hela `.zip`-filen igen. **Hardened**-profil: ed25519-signaturen är obligatorisk och nedgraderingar
blockeras, den fullständiga `.zip`-filen förblir giltig som reservalternativ.

- **Live** (ingen omstart för nästan allt): uppdateringar tillämpas när WebUI öppnas eller i
  bakgrunden vid start via `service.sh`, och inget händer när ingen feed går att nå. De få
  filer som Android bara läser vid start väntar till nästa omstart, och WebUI talar om det.
- **Tillstånd** i `/data/adb/vdbackup/vdlu/`, utanför modulen, så att det överlever en omflashning.
- **WebUI:** en **Uppdateringar**-panel med en förloppstoast och avbryt. Automatiska uppdateringar
  är på som standard, vid start och när WebUI öppnas, och kan stängas av där.

## Dokumentation

- **[Wiki](https://github.com/VD171/VD-Backup/wiki/sv-Home)**: dokumentationen, att bläddra i online.
- **[Användarguide](https://github.com/VD171/VD-Backup/wiki/sv-USER-GUIDE)**: från början till slut, från installation till återställning.
- **[AI-agenter](https://github.com/VD171/VD-Backup/wiki/sv-AI-AGENTS)**: styr varje åtgärd huvudlöst via JSON-API:et.
- **[Arkitektur](https://github.com/VD171/VD-Backup/wiki/sv-ARCHITECTURE)** och **[Filstruktur](https://github.com/VD171/VD-Backup/wiki/sv-FILE-STRUCTURE)**: hur det fungerar.
- **[Medföljande binärer](https://github.com/VD171/VD-Backup/wiki/sv-BINARIES)**: ursprung och SHA-256 för varje förkompilerad binär, för en fullständig granskning.
- **[Återställning](https://github.com/VD171/VD-Backup/wiki/sv-RECOVERY)**: öppna och dekryptera en säkerhetskopia på en dator, utan modulen.
- **[Bidra](https://github.com/VD171/VD-Backup/wiki/sv-CONTRIBUTING)** och **[Säkerhet](https://github.com/VD171/VD-Backup/wiki/sv-SECURITY)**.
- **[Ändringslogg](https://github.com/VD171/VD-Backup/wiki/sv-CHANGELOG)** och **[Uppförandekod](https://github.com/VD171/VD-Backup/wiki/sv-CODE_OF_CONDUCT)**.

<!-- /vd-docs -->

## Se även

- **[COPG-VD](https://github.com/VD171/COPG-VD)**: global spoofing av enhetens fingeravtryck, för hela enheten med omfattning per app och ett WebUI.
- **[VDdropbear](https://github.com/VD171/VD-dropbear)**: en fristående SSH-daemon med root (Dropbear).
- **[VDGoogle](https://github.com/VD171/VD-Google)**: dina Google-tjänster (RCS, Wallet, Play Integrity-intyg), lästa på din enhet via root.
- **[VDInstaller](https://github.com/VD171/VD-Installer)**: en friktionsfri root-sideload-installerare för enstaka, batch- och delade APK:er, med en växel för Play Protect-verifieraren och spoofing av installationskällan.
- **[VDInfos](https://github.com/VD171/VD-Infos)**: en metoddebugger för enheten som läser varje post genom varje metod som kan läsa den och jämför dem sida vid sida.
- **[VDLiveUpdate](https://github.com/VD171/VDLiveUpdate)**: en flashlös, inkrementell självuppdateringsmotor inbäddad i KernelSU-, APatch- och Magisk-moduler.
- **[VDModules](https://github.com/VD171/VD-Modules)**: hemmet och katalogen för VD171:s Android-ekosystem.
- **[@VictorGabriel7Dev/build.prop](https://github.com/VictorGabriel7Dev/build.prop)**: en datauppsättning med Pixel-`build.prop`-fingeravtryck (fork av [@T3SL4](https://github.com/0x11DFE)).
- **[@VictorGabriel7Dev/mtproto-store](https://github.com/VictorGabriel7Dev/mtproto-store)**: använd Telegram som ett objektlager från ett litet Go-CLI.

## Kontakter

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

## Licens

[GNU AGPL-3.0-or-later](LICENSE). Nätverkscopyleft: om du kör en modifierad version,
även som en tjänst, måste du erbjuda dess källkod.

## Varumärken

VDBackup är ett oberoende, inofficiellt projekt. Det är inte anslutet till, rekommenderat av eller sponsrat av Google LLC eller någon annan leverantör. "Google Drive", "Android" och relaterade namn och logotyper är varumärken som tillhör sina respektive ägare. VDBackup körs på din enhet och laddar bara upp till de destinationer du konfigurerar.

## Taggar

`android` `backup` `restore` `app-data` `migration` `neo-backup` `databackup` `kernelsu` `apatch` `magisk` `webui` `root` `tar` `zstd` `restic` `rclone` `age` `encryption` `ssaid` `appops` `on-device` `agpl` `ai-friendly` `telegram` `rcs` `vdbackup`

---

📣 **Gå med i kanalen för uppdateringar:** @Priv8_VD https://t.me/Priv8_VD
