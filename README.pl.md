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
  <b>Pełna kopia zapasowa i przywracanie aplikacji oraz danych jako root, w całości sterowane przez WebUI.</b><br>
  Moduł KernelSU / APatch / Magisk. Bez monitu "przyznaj su", bez przełączania <code>sucompat</code>.
</p>

<p align="center">
  <a href="https://github.com/VD171/VD-Backup/releases">Releases</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/pl-Home">Wiki</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/pl-USER-GUIDE">Przewodnik użytkownika</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/pl-AI-AGENTS">Agenci AI</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/pl-ARCHITECTURE">Architektura</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/pl-BINARIES">Dołączone pliki binarne</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/pl-CHANGELOG">Dziennik zmian</a> ·
  <a href="https://xdaforums.com/t/VD-Backup.4807267/">XDA thread</a>
</p>

> **Languages:** [English](README.md) · [العربية](README.ar.md) · [Čeština](README.cs.md) · [Deutsch](README.de.md) · [Español](README.es.md) · [فارسی](README.fa.md) · [Français](README.fr.md) · [हिन्दी](README.hi.md) · [Bahasa Indonesia](README.id.md) · [Italiano](README.it.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Nederlands](README.nl.md) · Polski · [Português](README.pt.md) · [Русский](README.ru.md) · [Svenska](README.sv.md) · [ไทย](README.th.md) · [Türkçe](README.tr.md) · [Українська](README.uk.md) · [Tiếng Việt](README.vi.md) · [中文](README.zh.md)

| Start | Aplikacje | Harmonogram |
|:---:|:---:|:---:|
| <img src="docs/screenshots/pl/home-dark.png" alt="Start" width="100%"> | <img src="docs/screenshots/pl/apps-dark.png" alt="Aplikacje" width="100%"> | <img src="docs/screenshots/pl/schedule-dark.png" alt="Harmonogram" width="100%"> |
| **Cele** | **Ustawienia** | **Dziennik aktywności** |
| <img src="docs/screenshots/pl/destinations-dark.png" alt="Cele" width="100%"> | <img src="docs/screenshots/pl/settings-dark.png" alt="Ustawienia" width="100%"> | <img src="docs/screenshots/pl/activitylog-dark.png" alt="Dziennik aktywności" width="100%"> |

---

## Dlaczego

VDBackup to root-**moduł WebUI**, który tworzy kopie zapasowe i przywraca Twoje
aplikacje oraz ich dane **bez aplikacji towarzyszącej dla podstawowych funkcji**,
ponieważ moduł już działa jako root, nie ma niczego, na co trzeba by "zezwalać". Ma na
celu objąć wszystko, co robią popularne aplikacje do kopii zapasowych, w jednym miejscu
i z przejrzystym WebUI.

Jest pomyślany jako otwarty, natywnie-rootowy **następca Swift Backup, Neo-Backup i
Android-DataBackup**: suma tego, co one robią, na licencji AGPLv3, a nawet potrafi
importować istniejące kopie zapasowe Neo-Backup i Android-DataBackup, abyś mógł się przenieść.

## Funkcje

- **Aplikacje:** APK (podstawa + splity), dane aplikacji (`/data/data`), dane chronione
  przez urządzenie (`/data/user_de`), dane zewnętrzne (`Android/data`), OBB, multimedia.
- **Dane systemowe/specjalne:** uprawnienia, AppOps oraz (opcjonalnie) SSAID, tam gdzie pozwala na to root.
- **Tryby kopii zapasowej:** **Pełna** (przenośny `tar.zst`), **Migawka** (przyrostowa +
  wersjonowana, przez `restic`), **Kopia lustrzana** (synchronizacja 1:1, przez `rclone`/`rsync`)
  i **Różnicowa** (tylko to, co zmieniło się od ostatniej Pełnej, jako standardowy przyrostowy `tar`, skompresowany tak jak Pełna).
- **Wierne zachowanie:** konteksty SELinux, uid/gid, tryby, xattr i capabilities.
- **Kompresja:** brak / lz4 / zstd / gzip (gzip = "tryb zgodności", otwiera się wszędzie).
- **Szyfrowanie:** opcjonalne i przenośne (`age` + hasło), nigdy nie
  powiązane ze sprzętem urządzenia, więc kopia przywraca się na innym urządzeniu lub otwiera na komputerze.
  Zaszyfrowana kopia pieczętuje też swoje metadane (uprawnienia, etykietę aplikacji, listę plików), więc same pliki niczego nie zdradzają, a WebUI nadal wyświetla ją natychmiast.
- **Miejsca docelowe:** pamięć lokalna, karta SD lub dysk USB, SFTP, SMB, WebDAV, FTP, S3 i ponad
  70 innych (`rclone`), a także repozytoria `restic`. Opcjonalnie Dysk Google przez malutki
  opcjonalny komponent towarzyszący.
- **Telegram:** twórz kopie na prywatnym kanale Telegrama jako nieograniczony magazyn w chmurze przez MTProto, przywracanie i usuwanie także z WebUI.
- **Integralność:** archiwa danych są weryfikowane względem manifestu po każdej kopii, sprawdzanie
  pod kątem uszkodzeń ponownie odczytuje kopie, które już masz, a próbny przebieg (dry-run) i test
  przywracania pozwalają sprawdzić kopię, niczego nie naruszając.
- **Przywracanie selektywne i wsadowe:** przywróć dowolny podzbiór elementów kopii albo zaznacz wiele
  kopii i przywróć je wszystkie naraz, usuwaj kopie i prowadź dziennik aktywności/audytu każdej
  destrukcyjnej akcji.
- **Kopie specjalne:** wiadomości (SMS/MMS/RCS), kontakty i rejestr połączeń, Wi-Fi i Bluetooth,
  kalendarz, tapeta, prywatny DNS oraz (opcjonalnie) pełne ustawienia systemowe, z opcjonalnym
  przenośnym eksportem do JSON wiadomości, rejestru połączeń, kontaktów i kalendarza, który otworzysz na komputerze.
- **Pliki systemowe (`/data/adb`):** zrób kopię samego środowiska root (modułów, ich danych i
  konfiguracji) całości albo poddrzewa, które wybierzesz z drzewa plików, przy czym każdy plik jest
  przywracany do swojego pierwotnego właściciela i kontekstu SELinux, tak aby root dalej działał. Zaawansowane, tylko to, co wybierzesz.
- **Sekrety oparte na KeyStore:** wykrywa aplikacje, których dane logowania są chronione kluczem
  Android KeyStore (AndroidX EncryptedSharedPreferences, flutter_secure_storage lub dowolna
  aplikacja posiadająca własny klucz), i przenosi ich klucze oraz konta Androida w zaszyfrowanej
  kopii lub migawce. Przywracanie wgrywa je z powrotem bez ponownego uruchamiania i sprawdza każdy
  klucz, więc wiesz, czy musisz zalogować się ponownie. Zaawansowany **sejf KeyStore** potrafi
  wykonać migawkę i przywrócić cały keystore urządzenia na **tym samym programowym backendzie
  KeyMint** (TEESimulator, OhMyKeymint, TrickyStore), z automatycznymi kopiami zabezpieczającymi
  (znany dobry stan) przy rozruchu.
- **Harmonogram + automatyzacja:** cykliczne zadania **kopii lub przywracania** wymierzone w jedną
  aplikację, zestaw lub wszystkie zainstalowane przez ciebie aplikacje, dla jednego lub więcej
  użytkowników Androida (z profilem służbowym włącznie), z przycinaniem keep-N, a także opcjonalna
  automatyczna kopia przy instalacji/aktualizacji i lista wykluczonych aplikacji.
- **Źródło instalacji:** przywrócone aplikacje domyślnie zgłaszają Sklep Play jako swoje źródło
  instalacji (przełączalne), zaawansowana opcja fałszuje też pakiet inicjujący i źródło.
- **Montowanie jako aplikacja systemowa:** zamontuj zainstalowaną aplikację lub przywróć aplikację z kopii
  zapasowej jako systemową bez naruszania rzeczywistej partycji `/system` (podmoduł overlay systemless,
  świadomy NoMount), wraz z sugestią i sprawdzeniem jej ukrycia za pomocą HMA-OSS i SUSFS.
- **W tle:** kopia zapasowa/przywracanie działają odłączone i przetrwają zamknięcie WebUI,
  z powiadomieniami o rozpoczęciu/zakończeniu.
- **Migracja:** importuje istniejące kopie zapasowe Neo-Backup i Android-DataBackup,
  w tym zaszyfrowane hasłem.

## Agenci AI

VDBackup jest zbudowany tak, aby być przyjaznym dla asystentów i agentów AI, a nie tylko dla
ludzi. Silnik mówi w JSON (każdy czasownik `helper.sh` zwraca pojedynczy obiekt JSON), kod,
dokumentacja i struktura plików są ułożone pod kątem odczytu maszynowego, a wkład wspomagany przez
AI jest recenzowany i przyjmowany jak każdy inny. Agent może administrować **każdym** działaniem
modułu bezgłowo przez to samo API, którego używa WebUI. Pełną powierzchnię sterowania znajdziesz w
**[docs/AI-AGENTS.md](docs/AI-AGENTS.md)**, a informacje o tym, jak współtworzyć, w
[CONTRIBUTING.md](CONTRIBUTING.md#ai-contributors-welcome).

## Instalacja

1. Pobierz najnowszy `VD-Backup-<version>-<edition>.zip` z
   [Wydań](https://github.com/VD171/VD-Backup/releases) (Android 8.0 lub nowszy, edycje są
   wyjaśnione poniżej).
2. Zainstaluj go w menedżerze KernelSU / APatch / Magisk, gotowy do użycia od razu, bez ponownego uruchamiania.
3. Otwórz **WebUI** modułu, aby skonfigurować i uruchamiać kopie zapasowe. To wszystko.

**Edycje.** Sześć plików zip na wydanie. `universal-full`: każda architektura i każdy plik binarny
wbudowany (w tym `rclone` dla dostawców chmury i `restic` dla migawek), w pełni offline, nic nigdy
nie jest pobierane, dowolne urządzenie, największy. `universal-lite`: każda architektura bez dwóch
największych plików binarnych (`rclone`, `restic`), najmniejszy z działających na każdym urządzeniu,
nadal obsługuje kopie lokalne i lokalną Kopię lustrzaną bez pobierania, a przy pierwszym użyciu
miejsca docelowego w chmurze (`rclone`) lub trybu migawek (`restic`) proponuje jednorazowe pobranie
tego małego dodatku dla danej architektury (zweryfikowanego przez SHA-256) i zapisuje go w pamięci
podręcznej, więc te funkcje też działają. `<abi>-full` (`arm64-v8a`, `armeabi-v7a`, `x86`,
`x86_64`): pojedyncza architektura z każdym plikiem binarnym wbudowanym, znacznie mniejszy niż
`universal-full`. Znasz swoją architekturę -> wybierz `<abi>-full`, chcesz jeden zip na każde
urządzenie i nie przeszkadza ci jednorazowe pobranie dla chmury lub migawek -> `universal-lite`,
chcesz wszystko wbudowane bez pobierania (offline / odzyskiwanie) -> edycja full. Zobacz
[Wydania](https://github.com/VD171/VD-Backup/releases).

Jesteś tu nowy? [Przewodnik użytkownika](docs/USER-GUIDE.md) przeprowadzi Cię od instalacji do przywracania.

## Bezpieczeństwo

VDBackup działa jako root i obsługuje dane twoich aplikacji oraz, opcjonalnie, twoje poświadczenia
i hasła szyfrujące, kopia zapasowa może zawierać dane wrażliwe, więc chroń ją hasłem i przechowuj
w zaufanym miejscu. Poświadczenia są trzymane w plikach dostępnych tylko dla roota, w pamięci
Androida szyfrowanej poświadczeniami, zablokowanej do pierwszego odblokowania po ponownym
uruchomieniu. Szyfrowanie kopii nigdy nie jest powiązane ze sprzętem urządzenia, więc to hasło
chroni zaszyfrowaną kopię. Zgłoś lukę w zabezpieczeniach zgodnie z [SECURITY.md](SECURITY.md).

## Budowanie

Moduł to shell + WebUI oraz statyczne pliki binarne dla każdej ABI (`tar`, `zstd`, `lz4`,
`rclone`, `rsync`, ssh, `restic`) zbudowane dla `armeabi-v7a`, `arm64-v8a`, `x86`,
`x86_64`. Zobacz [CONTRIBUTING.md](CONTRIBUTING.md) oraz przepływy pracy CI.

## Przenośność

Twoje kopie zapasowe **nie są uwięzione w tym module**. Wszystko korzysta ze standardowych
formatów (`tar`, `gzip`, `zstd`, `lz4`, `age`, `restic`), które otwierają się w systemach
Windows, macOS i Linux za pomocą popularnych narzędzi lub menedżerów plików. Każda
zaszyfrowana kopia zawiera notatkę **RECOVERY** z dokładnymi poleceniami do odszyfrowania i rozpakowania na komputerze.

## Aktualizacje przyrostowe (VDLU)

VDBackup zawiera silnik **[VDLiveUpdate](https://github.com/VD171/VDLiveUpdate) (VDLU)** (wbudowany w `vdlu/`): moduł aktualizuje się, pobierając tylko te
pliki, które się zmieniły (bloby adresowane treścią + podpisany `manifest.json`), zamiast ponownie pobierać
cały `.zip`. Profil **Hardened**: podpis ed25519 jest obowiązkowy, a downgrade'y są blokowane, pełny
`.zip` pozostaje ważny jako rozwiązanie zapasowe.

- **Live** (bez restartu dla prawie wszystkiego): aktualizacje są stosowane przy otwarciu WebUI albo w
  tle przy rozruchu przez `service.sh`, bez efektu, gdy żaden feed nie jest osiągalny. Nieliczne
  pliki, które Android czyta tylko przy rozruchu, czekają na następny restart, a WebUI o tym informuje.
- **Stan** w `/data/adb/vdbackup/vdlu/`, poza modułem, aby przetrwał ponowne flashowanie.
- **WebUI:** panel **Aktualizacje** z toastem postępu i anulowaniem. Automatyczne aktualizacje są
  domyślnie włączone, przy rozruchu i przy otwarciu WebUI, i można je tam wyłączyć.

## Dokumentacja

- **[Wiki](https://github.com/VD171/VD-Backup/wiki/pl-Home)**: dokumentacja do przeglądania online.
- **[Przewodnik użytkownika](https://github.com/VD171/VD-Backup/wiki/pl-USER-GUIDE)**: od początku do końca, od instalacji do przywracania.
- **[Agenci AI](https://github.com/VD171/VD-Backup/wiki/pl-AI-AGENTS)**: steruj każdym działaniem bezgłowo przez API JSON.
- **[Architektura](https://github.com/VD171/VD-Backup/wiki/pl-ARCHITECTURE)** i **[Struktura plików](https://github.com/VD171/VD-Backup/wiki/pl-FILE-STRUCTURE)**: jak to działa.
- **[Dołączone pliki binarne](https://github.com/VD171/VD-Backup/wiki/pl-BINARIES)**: pochodzenie i SHA-256 każdego prekompilowanego pliku binarnego, do pełnego audytu.
- **[Odzyskiwanie](https://github.com/VD171/VD-Backup/wiki/pl-RECOVERY)**: otwórz i odszyfruj kopię zapasową na komputerze, bez modułu.
- **[Współtworzenie](https://github.com/VD171/VD-Backup/wiki/pl-CONTRIBUTING)** i **[Bezpieczeństwo](https://github.com/VD171/VD-Backup/wiki/pl-SECURITY)**.
- **[Dziennik zmian](https://github.com/VD171/VD-Backup/wiki/pl-CHANGELOG)** i **[Kodeks postępowania](https://github.com/VD171/VD-Backup/wiki/pl-CODE_OF_CONDUCT)**.

<!-- /vd-docs -->

## Zobacz także

- **[COPG-VD](https://github.com/VD171/COPG-VD)**: globalne fałszowanie odcisku urządzenia, dla całego urządzenia z zakresem dla poszczególnych aplikacji i z WebUI.
- **[VDdropbear](https://github.com/VD171/VD-dropbear)**: samodzielny demon SSH z uprawnieniami root (Dropbear).
- **[VDGoogle](https://github.com/VD171/VD-Google)**: twoje usługi Google (RCS, Wallet, atestacje Play Integrity), odczytywane na urządzeniu przez root.
- **[VDInstaller](https://github.com/VD171/VD-Installer)**: bezproblemowy instalator sideload z uprawnieniami root dla pojedynczych, wsadowych i dzielonych APK, z przełącznikiem weryfikatora Play Protect i fałszowaniem źródła instalacji.
- **[VDInfos](https://github.com/VD171/VD-Infos)**: debuger metod urządzenia, który odczytuje każdą pozycję wszystkimi metodami zdolnymi ją odczytać i porównuje je obok siebie.
- **[VDLiveUpdate](https://github.com/VD171/VDLiveUpdate)**: przyrostowy silnik samoaktualizacji bez flashowania, wbudowany w moduły KernelSU, APatch i Magisk.
- **[VDModules](https://github.com/VD171/VD-Modules)**: dom i katalog ekosystemu Androida VD171.
- **[@VictorGabriel7Dev/build.prop](https://github.com/VictorGabriel7Dev/build.prop)**: zbiór danych odcisków `build.prop` urządzeń Pixel (fork od [@T3SL4](https://github.com/0x11DFE)).
- **[@VictorGabriel7Dev/mtproto-store](https://github.com/VictorGabriel7Dev/mtproto-store)**: używaj Telegrama jako magazynu obiektów z małego Go CLI.

## Kontakty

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

## Licencja

[GNU AGPL-3.0-or-later](LICENSE). Copyleft sieciowy: jeśli uruchamiasz zmodyfikowaną wersję,
nawet jako usługę, musisz udostępnić jej kod źródłowy.

## Znaki towarowe

VDBackup to niezależny, nieoficjalny projekt. Nie jest powiązany z firmą Google LLC ani żadnym innym dostawcą, nie jest przez nich wspierany ani sponsorowany. "Google Drive", "Android" oraz powiązane nazwy i logotypy są znakami towarowymi odpowiednich właścicieli. VDBackup działa na Twoim urządzeniu i wysyła dane wyłącznie do miejsc docelowych, które skonfigurujesz.

## Tagi

`android` `backup` `restore` `app-data` `migration` `neo-backup` `databackup` `kernelsu` `apatch` `magisk` `webui` `root` `tar` `zstd` `restic` `rclone` `age` `encryption` `ssaid` `appops` `on-device` `agpl` `ai-friendly` `telegram` `rcs` `vdbackup`

---

📣 **Dołącz do kanału po aktualizacje:** @Priv8_VD https://t.me/Priv8_VD
