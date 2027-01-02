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

> **Languages:** [English](../BINARIES.md) · [العربية](../ar/BINARIES.md) · [Čeština](../cs/BINARIES.md) · [Deutsch](../de/BINARIES.md) · [Español](../es/BINARIES.md) · [فارسی](../fa/BINARIES.md) · [Français](../fr/BINARIES.md) · [हिन्दी](../hi/BINARIES.md) · [Bahasa Indonesia](../id/BINARIES.md) · [Italiano](../it/BINARIES.md) · [日本語](../ja/BINARIES.md) · [한국어](../ko/BINARIES.md) · [Nederlands](../nl/BINARIES.md) · [Polski](../pl/BINARIES.md) · [Português](../pt/BINARIES.md) · [Русский](../ru/BINARIES.md) · Svenska · [ไทย](../th/BINARIES.md) · [Türkçe](../tr/BINARIES.md) · [Українська](../uk/BINARIES.md) · [Tiếng Việt](../vi/BINARIES.md) · [中文](../zh/BINARIES.md)

---

# Medföljande binärer: ursprung och granskning

Integritet och säkerhet är inte valfria i VDBackup. Ett säkerhetskopieringsverktyg körs som root över
dina mest personliga data, så du måste kunna se exakt vad som ingår i det. Den här
sidan dokumenterar varje förbyggd binär och bibliotek som modulen bär med sig, varifrån var och en kommer,
och hur du verifierar att inget ogenomskinligt har smugits in.

## Principer

- **Inget ogenomskinligt.** Varje levererad binär och varje bibliotek kan spåras till en
  namngiven, publik uppström, med exakt version och SHA-256 registrerade. Ingen blob medföljer
  utan en post som du kan kontrollera.
- **Hämtas från uppströms, aldrig från en enhet.** Nativa verktyg kommer från Termux officiella
  paketförråd (de signerade `.deb`-filerna på `packages.termux.dev/apt`), aldrig kopierade ur en
  Termux installerad på någon telefon. Om ett av de verktygen saknas stoppas bygget.
  Undantaget är programmet `lz4`, som kompileras från sin officiella källkod.
- **Verifierbart.** Varje bygge tar de aktuella uppströmspaketen och registrerar exakt vilken
  version, adress och SHA-256 det använde. Hämta de registrerade källorna igen så stämmer värdena,
  så länge uppströms håller den versionen tillgänglig.
- **Granskningsspåret följer med modulen.** Det finns inte bara på webbplatsen, det följer
  med inuti den installerade modulen, på din enhet, så att du kan granska offline.

## Vad som levereras, och varifrån

| Artefakt | Källa | Hur det byggs |
|---|---|---|
| nativa verktyg i `bin/<abi>/` (`tar`, `zstd`, `gzip`, `jq`, `rclone`, `restic`, `rsync`, `ssh`/`sftp`, `age`, `age-keygen`, `script`, `sqlite3`, `curl`, `openssl`) + deras `lib/`-slutenhet | **Termux** officiella apt-förråd (`packages.termux.dev/apt`), officiella `.deb`-paket | `.github/scripts/build_bin.sh` laddar ner `.deb`-filerna + deras transitiva beroenden, extraherar dem och kopierar binärerna plus endast de delade bibliotek som var och en behöver |
| `bin/<abi>/abx2xml`, `bin/<abi>/xml2abx` (ABX-konverterare, reserv) | **rhythmcache/android-xml-converter** GitHub-utgåva (`ABX_RELEASE`, statisk ELF) | laddas ner från den fastnålade utgåvan av `build_bin.sh` |
| `bin/<abi>/mtproto-store` (Telegram-objektlager-CLI) | **VictorGabriel7Dev/mtproto-store** GitHub-utgåva (statisk Go-binär, resurs per ABI) | laddas ner från den senaste utgåvan (fastnålad reserv `MTPROTO_FALLBACK` när API:et inte går att nå) av `build_bin.sh`, med en egen post i `PROVENANCE.json` |
| `bin/<abi>/lz4` (komprimeringsverktyget lz4) | Officiellt källkodsarkiv för **lz4/lz4** (<https://github.com/lz4/lz4>), utgåva 1.12.0, låst med SHA-256. Programmet har licensen GPL-2.0-or-later, dess bibliotek BSD-2-Clause | kompileras från den officiella källkoden med Android NDK i arbetsflödet för utgåvor, en körbar fil per ABI med det egna biblioteket statiskt länkat, med källans URL och arkivets SHA-256 registrerade i `PROVENANCE.json` |
| `companion.apk` (valfri Google Drive-companion) | **Detta repository**, `companion/` (Gradle/Kotlin) | byggd från källkod av CI och signerad med projektnyckeln, inte en förbyggd blob |
| `vdbackup_helper.dex` (framework-hjälpare) | **Detta repository**, `dex/src/` (Java) | kompilerad från källkod av CI med `javac` + `d8` |

De tre första raderna är förbyggda tredjepartsbinärer, de två sista byggs från
källkod som finns i detta repository och kan läsas och byggas om.
Raden `lz4` är tredjepartskod som kompileras från sin officiella källkod, inte en förbyggd binär.

> **Full- kontra lite-utgåvor.** Lite-utgåvorna utelämnar endast `rclone` och `restic` (de två
> största binärerna) för att hålla sig små och hämtar dem vid behov (verifierat med SHA-256)
> första gången du använder en molndestination eller ögonblicksbildsläge, `rsync` och `ssh`/`sftp`
> finns fortfarande med, och alla andra binärer som listas ovan finns också med. Full-utgåvorna
> levererar `rclone` (molnleverantörer) och `restic` (ögonblicksbilder) inbäddade, så ingenting
> laddas någonsin ner.

## Manifestet på enheten: `PROVENANCE.json`

`build_bin.sh` skriver en `bin/<abi>/PROVENANCE.json` per ABI. Vid installation behåller modulen
endast din enhets ABI, så att filen stannar på enheten på
`/data/adb/modules/vdbackup/bin/<abi>/PROVENANCE.json`. Den registrerar:

- `sources`: varje uppströms `.deb` (paket, version, fullständig URL, SHA-256 för `.deb`-filen) och
   ABX-utgåvan (URL, SHA-256 för arkivet).
   Även källkodsarkivet för `lz4` registreras (URL, SHA-256 för arkivet).
- `files`: varje fil som faktiskt levereras under `bin/<abi>/` (sökväg, storlek, SHA-256).

Du kan läsa den i WebUI (fliken **Om** länkar till den) eller via agent-API:et:

```sh
sh /data/adb/modules/vdbackup/scripts/helper.sh provenance
```

## Hur du verifierar (steg för steg)

1. **Kontrollera de levererade filerna.** Hasha varje fil under `bin/<abi>/` på din enhet och
   jämför med `files[].sha256` i `PROVENANCE.json`:
   ```sh
   cd /data/adb/modules/vdbackup/bin/<abi>
   sha256sum tar zstd jq rclone ... lib/*
   ```
2. **Kontrollera filerna mot uppströms.** För varje `sources[]`-post, ladda ner den registrerade
   `.deb`-filen från dess URL, bekräfta att dess SHA-256 matchar `deb_sha256`, extrahera den och
   bekräfta att binärerna/biblioteken den innehåller hashas till samma värden som levererades.
   `.deb`-filerna i Termux-förrådet serveras själva från Termux signerade apt-förråd.
   För `lz4` pekar posten på källkodsarkivet, så kontrollera arkivets SHA-256 och kompilera det som i steg 3.
3. **Bygg om från grunden.** Kör `.github/scripts/build_bin.sh` själv (behöver bara `curl`, `ar`,
   `tar`, `xz`, `zstd`, `readelf`, samt Android NDK för att kompilera `lz4`) och jämför utdata med det som levererades. Filer vars uppström
   har gått vidare till en nyare version sedan den releasen kommer att skilja sig.
4. **Companion och dex.** Bygg om `companion/` och `dex/` från källkod, companionens
   signatur är projektnyckeln (SHA-256
   `F3:F8:2B:B9:2F:2C:69:A1:75:90:1D:40:BD:65:DD:A6:8F:2B:B5:88:69:77:F5:EA:8B:BA:AA:51:40:E5:25:2B`).

## Rapportering

Om någon levererad fil inte matchar sin registrerade källa, behandla det som ett säkerhetsproblem och
rapportera det (se [SECURITY.md](SECURITY.md)). Det är precis den sorts avvikelse som detta
manifest finns till för att göra synlig.

<!-- doc-footer -->

---

> _Denna dokumentation genererades med Claude (Anthropic) och underhålls av VD171. Rättelser och förbättringar välkomnas, se [CONTRIBUTING.md](CONTRIBUTING.md)._
