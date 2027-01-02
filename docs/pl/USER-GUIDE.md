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

> **Languages:** [English](../USER-GUIDE.md) · [العربية](../ar/USER-GUIDE.md) · [Čeština](../cs/USER-GUIDE.md) · [Deutsch](../de/USER-GUIDE.md) · [Español](../es/USER-GUIDE.md) · [فارسی](../fa/USER-GUIDE.md) · [Français](../fr/USER-GUIDE.md) · [हिन्दी](../hi/USER-GUIDE.md) · [Bahasa Indonesia](../id/USER-GUIDE.md) · [Italiano](../it/USER-GUIDE.md) · [日本語](../ja/USER-GUIDE.md) · [한국어](../ko/USER-GUIDE.md) · [Nederlands](../nl/USER-GUIDE.md) · Polski · [Português](../pt/USER-GUIDE.md) · [Русский](../ru/USER-GUIDE.md) · [Svenska](../sv/USER-GUIDE.md) · [ไทย](../th/USER-GUIDE.md) · [Türkçe](../tr/USER-GUIDE.md) · [Українська](../uk/USER-GUIDE.md) · [Tiếng Việt](../vi/USER-GUIDE.md) · [中文](../zh/USER-GUIDE.md)

---

# Przewodnik użytkownika VDBackup

Kompletne, przyjazne przejście przez VDBackup, od instalacji modułu po utworzenie
pierwszej kopii, jej przywrócenie, wysłanie do chmury, zaplanowanie i otwarcie
jej na PC lata później. Jeśli wcześniej używałeś Swift Backup, Neo-Backup lub
Android-DataBackup, będzie to znajome, tylko wszystko dzieje się w jednym
miejscu, bez niczego do "zezwolenia".

## Spis treści

- [1. Czym jest VDBackup](#1-czym-jest-vdbackup)
- [2. Wymagania](#2-wymagania)
- [3. Instalacja i pierwsze uruchomienie](#3-instalacja-i-pierwsze-uruchomienie)
- [4. Przewodnik po WebUI](#4-przewodnik-po-webui)
- [5. Tworzenie kopii](#5-tworzenie-kopii)
  - [5.1 Wybór tego, co kopiować](#51-wybór-tego-co-kopiować)
  - [5.2 Tryby kopii: Pełna, Migawka, Kopia lustrzana, Różnicowa](#52-tryby-kopii-pełna-migawka-kopia-lustrzana-różnicowa)
  - [5.3 Kompresja](#53-kompresja)
  - [5.4 Szyfrowanie](#54-szyfrowanie)
  - [5.5 Zweryfikuj po kopii i próbny przebieg](#55-zweryfikuj-po-kopii-i-próbny-przebieg)
  - [5.6 Kopie specjalne (wiadomości, rejestr połączeń, Wi-Fi, Bluetooth, kalendarz, tapeta, DNS, ustawienia systemowe)](#56-kopie-specjalne-wiadomości-rejestr-połączeń-wi-fi-bluetooth-kalendarz-tapeta-dns-ustawienia-systemowe)
  - [5.7 Samodzielne kopie folderów i plików](#57-samodzielne-kopie-folderów-i-plików)
  - [5.8 Pliki systemowe (/data/adb)](#58-pliki-systemowe-dataadb)
  - [5.9 Sekrety aplikacji powiązane z urządzeniem (KeyStore)](#59-sekrety-aplikacji-powiązane-z-urządzeniem-keystore)
  - [5.10 Sejf KeyStore (zaawansowane)](#510-sejf-keystore-zaawansowane)
  - [5.11 Sprawdzanie przechowywanych kopii pod kątem uszkodzeń (przegląd integralności)](#511-sprawdzanie-przechowywanych-kopii-pod-kątem-uszkodzeń-przegląd-integralności)
  - [5.12 Importowanie danych specjalnych na inne urządzenie](#512-importowanie-danych-specjalnych-na-inne-urządzenie)
- [6. Przywracanie kopii](#6-przywracanie-kopii)
- [7. Cele: lokalne i zdalne](#7-cele-lokalne-i-zdalne)
  - [7.1 Kopia twoich ustawień](#71-kopia-twoich-ustawień)
- [8. Planowanie i retencja](#8-planowanie-i-retencja)
- [9. Migracja do środka: import Neo-Backup i Android-DataBackup](#9-migracja-do-środka-import-neo-backup-i-android-databackup)
- [10. SSAID (ANDROID_ID urządzenia)](#10-ssaid-android_id-urządzenia)
- [11. Przenośność: otwieranie kopii na PC](#11-przenośność-otwieranie-kopii-na-pc)
- [12. Sterowanie VDBackup z asystenta AI](#12-sterowanie-vdbackup-z-asystenta-ai)
- [13. Rozwiązywanie problemów i FAQ](#13-rozwiązywanie-problemów-i-faq)
- [14. Odinstalowanie](#14-odinstalowanie)

---

## 1. Czym jest VDBackup

VDBackup to moduł root z wbudowanym WebUI, który tworzy kopie i przywraca twoje aplikacje
oraz ich dane. Jest zaprojektowany jako otwarty, root-native następca Swift Backup,
Neo-Backup i Android-DataBackup: dąży do tego, by robić sumę tego, co robią te narzędzia, w
jednym miejscu, i potrafi nawet importować twoje istniejące kopie Neo-Backup i
Android-DataBackup, więc możesz się przenieść bez utraty czegokolwiek.

Kluczowa różnica względem zwykłej aplikacji do kopii: VDBackup działa **całkowicie z WebUI twojego
menedżera root**, a moduł jest już rootem. Nie ma aplikacji towarzyszącej do
instalacji dla podstawowych funkcji, żadnego monitu "przyznaj su" do zatwierdzenia i niczego do włączenia.
Otwierasz WebUI, wybierasz, co skopiować, i uruchamiasz.

Wszystko, co produkuje VDBackup, używa **standardowych formatów** (tar, gzip, zstd, lz4, age,
restic), więc twoje kopie nigdy nie są zamknięte w module i nigdy nie są związane z twoim
konkretnym urządzeniem. Zobacz [sekcja 11](#11-przenośność-otwieranie-kopii-na-pc).

## Zrzuty ekranu

| Ekran główny | Aplikacje | Harmonogram |
|:---:|:---:|:---:|
| ![Ekran główny](../screenshots/pl/home-dark.png) | ![Aplikacje](../screenshots/pl/apps-dark.png) | ![Harmonogram](../screenshots/pl/schedule-dark.png) |
| **Cele** | **Ustawienia** | **Dziennik aktywności** |
| ![Cele](../screenshots/pl/destinations-dark.png) | ![Ustawienia](../screenshots/pl/settings-dark.png) | ![Dziennik aktywności](../screenshots/pl/activitylog-dark.png) |

## 2. Wymagania

- **Urządzenie z Androidem z rootem** zarządzane przez **KernelSU**, **APatch** lub **Magisk**.
  VDBackup instaluje się jako moduł z tego menedżera.
- **Android 8.0 lub nowszy.**
- Wystarczająco wolnego miejsca na twoje kopie (kopie lokalne znajdują się w `/sdcard/VDBackup`,
  zobacz [sekcja 3](#3-instalacja-i-pierwsze-uruchomienie)).
- Nic więcej. Moduł dołącza binaria, których potrzebuje (tar, zstd, age, rclone, rsync, ssh,
  restic i kilka innych, edycja **lite** pobiera rclone i restic przy pierwszym użyciu), więc
  **lokalna kopia i przywracanie działają w pełni offline**.

Niektóre drobnoziarniste dodatki (AppOps, SSAID, kilka uprzywilejowanych fragmentów systemu) polegają na
frameworku Androida, moduł obsługuje je wewnętrznie, z fallbackiem plain-shell,
i degradują się elegancko, gdy nie są dostępne na twoim urządzeniu.

## 3. Instalacja i pierwsze uruchomienie

1. Pobierz plik zip najnowszego wydania (`VD-Backup-<ver>-<edition>.zip`, który wybrać, zobacz
   poniżej).
2. W swoim menedżerze KernelSU / APatch / Magisk flashnij zip modułu jak każdy inny
   moduł.
3. Jest używalny natychmiast, **restart nie jest potrzebny**. (Wymagają go tylko niektóre przywrócenia,
   na przykład SSAID, dane specjalne i sejf KeyStore, a każda sekcja o tym informuje.)
4. Otwórz **WebUI** modułu z menedżera. To jest cały interfejs.

**Którą edycję pobrać.** Każde wydanie jest dostarczane jako kilka flashowalnych edycji zip, więc
pobierasz tylko to, czego potrzebujesz. Wybierz jedną:

- **`VD-Backup-<ver>-universal-full.zip`**: każda architektura CPU i każdy plik binarny wbudowany, w tym
  `rclone` (dostawcy chmury: Google Drive, S3 i 70+ innych backendów rclone) i `restic`
  (zdeduplikowane migawki). W pełni offline, nic nigdy nie jest pobierane. Działa na każdym
  urządzeniu. Największy plik do pobrania.
- **`VD-Backup-<ver>-universal-lite.zip`**: każda architektura, ale **bez** dwóch największych
  plików binarnych (`rclone` i `restic`). Najmniejszy zip działający na każdym urządzeniu, nadal
  wykonuje kopie lokalne i lokalną **Kopię lustrzaną** bez pobierania, z przenośnym szyfrowaniem
  `age`. Przy pierwszym użyciu miejsca docelowego w chmurze (`rclone`) lub trybu migawek (`restic`)
  WebUI proponuje jednorazowe pobranie tego małego dodatku dla danej architektury (zweryfikowanego
  przez SHA-256) i zapisuje go w pamięci podręcznej. Potem te funkcje też działają.
- **`VD-Backup-<ver>-<abi>-full.zip`** (jedna z `arm64-v8a`, `armeabi-v7a`, `x86`, `x86_64`),
  pojedyncza architektura z każdym plikiem binarnym wbudowanym (te same funkcje co `universal-full`,
  ale tylko dla architektury twojego urządzenia, więc znacznie mniejszy). Na telefonie z procesorem
  ARM to najmniejszy plik do pobrania ze wszystkich.

Jeśli znasz architekturę swojego urządzenia i chcesz wszystko wbudowane, wybierz pasującą
**`<abi>-full`** (większość telefonów to **`arm64-v8a`**). Jeśli chcesz jeden zip działający na
każdym urządzeniu i nie przeszkadza ci jednorazowe, zweryfikowane przez SHA-256 pobranie przy
pierwszym użyciu dostawców chmury (`rclone`) lub migawek (`restic`), wybierz **`universal-lite`**.
Jeśli chcesz wszystko wbudowane bez pobierania (offline / odzyskiwanie) i nie masz pewności co do
architektury, wybierz edycję **full**. Podczas instalacji moduł zachowuje tylko architekturę twojego
urządzenia, niezależnie od tego, którą edycję flashujesz.

Przy pierwszym uruchomieniu moduł zasiewa domyślną konfigurację (tylko jeśli żadna jeszcze nie istnieje), więc
twoje ustawienia są zachowane przez aktualizacje modułu.

**Gdzie żyje stan.** Dane robocze VDBackup (twoja konfiguracja, zaplanowane zadania, zapisane
cele, logi i ścieżka audytu oraz obszar staging) żyją pod:

```
/data/adb/vdbackup/
```

Hasła, loginy do chmury i klucz urządzenia są trzymane osobno, w `/data/misc_ce/0/vdbackup`, które
pozostaje zablokowane, dopóki nie odblokujesz urządzenia po raz pierwszy po restarcie.

**Gdzie żyją kopie.** Same kopie są zapisywane do widocznego dla użytkownika, szyfrowanego
poświadczeniami magazynu (więc są czytelne dopiero po odblokowaniu urządzenia i
przeżywają odinstalowanie modułu), jeden folder na użytkownika Androida:

```
/sdcard/VDBackup/            (= /data/media/<user>/VDBackup)
```

Miej to na uwadze z dwóch powodów: kopie zajmują miejsce pod `/sdcard/VDBackup`, a
`/data/adb/vdbackup/logs/` to miejsce, gdzie zaglądasz, gdy coś pójdzie nie tak.

## 4. Przewodnik po WebUI

WebUI jest zorganizowane w kilka zakładek:

- **Aplikacje**: otwiera się przeglądem twoich kopii (aplikacje, kopie, foldery i zaplanowane
  zadania) oraz paskiem pamięci pokazującym, ile miejsca zajmują w stosunku do wolnego. Poniżej
  jest lista zainstalowanych aplikacji (użytkownika i systemowych), każda pokazana ze swoją
  prawdziwą nazwą, nazwą pakietu i ikoną (ikony ładują się leniwie i są cachowane, więc lista
  pozostaje responsywna). Przycisk w wierszu tworzy kopię aplikacji, dotknięcie wiersza otwiera
  historię kopii tej aplikacji, gdzie możesz przywrócić dowolną wcześniejszą kopię. Listę możesz
  filtrować według **stanu kopii**, bez kopii, z kopią lub zaktualizowane od ostatniej kopii, a
  każdy wiersz ma małą odznakę dla swojego stanu, dzięki czemu aplikacje, które wciąż potrzebują
  kopii, albo świeżej po aktualizacji, łatwo znaleźć. **Wybierz** tworzy kopie kilku aplikacji
  naraz.
- **Kopie**: kopie, które już masz, każda pokazująca nazwę aplikacji w jednej linii i pakiet w
  następnej. Dotknij kopii, aby zobaczyć jej pełne szczegóły (wersja, data, rozmiar, dołączone
  elementy, liczby uprawnień oraz urządzenie, z którego pochodzi). Tu również przywracasz,
  uruchamiasz restore-test, usuwasz kopię lub importujesz kopie z Neo-Backup lub
  Android-DataBackup. Możesz też nadać kopii nazwę i tagi i po nich wyszukiwać, a także użyć
  **Przypnij**, aby retencja keep-N nigdy jej nie usunęła.
- **Cele**: zarządzaj, dokąd trafiają kopie: magazyn lokalny plus dowolne zdalne
  cele, które dodasz (zobacz [sekcja 7](#7-cele-lokalne-i-zdalne)). Możesz tu
  przetestować cel, zanim na nim polegniesz.
- **Ustawienia**: selektor motywu (Systemowy, Ciemny lub Jasny), selektor koloru akcentu (gotowe
  ustawienia, własny kolor lub reset), selektor języka (interfejs jest renderowany od prawej do
  lewej dla języka arabskiego i perskiego), suwak skali interfejsu, który przeciągasz, aby
  przeskalować cały interfejs (nagłówek, treść i dolna nawigacja razem) od 85% do 120% (100% jest
  domyślne), do ekranów o różnej gęstości pikseli, domyślne wartości dla nowych zadań (domyślna
  kompresja, weryfikacja wł/wył, domyślne szyfrowanie), polityka sieciowa dla przesyłów chmurowych
  (zobacz [sekcja 7](#7-cele-lokalne-i-zdalne)), automatyczna kopia i lista wykluczonych
  aplikacji, opcja źródła instalacji, domyślne hasło, ustawienia predefiniowane, sprawdzanie kopii
  pod kątem uszkodzeń, eksport ustawień i reset. Ustawienia wł/wył używają przełączników w stylu
  Androida.
- **Harmonogram**: twoje zaplanowane zadania, formularz do dodania nowego oraz dziennik aktywności
  (zobacz [sekcja 8](#8-planowanie-i-retencja)).
- **Aktualizacje**: własny aktualizator modułu i jego opcje oraz **Sprawdź aktualizacje**, które
  zgłasza, czy opublikowano nowszą wersję. Aktualizator pobiera tylko pliki, które się zmieniły, i
  stosuje je bez flashowania. Uruchamia się sam przy rozruchu i przy otwarciu WebUI, a jedno i
  drugie możesz tu wyłączyć. Sflashowanie nowszego zipa w menedżerze roota też działa.
- **O aplikacji**: wersja, linki, powiązane moduły VD (See also) oraz manifest audytu dołączonych
  plików binarnych.

Aplikacja sama też sprawdza nowszą wersję przy każdym otwarciu (najwyżej raz na godzinę) i
pokazuje baner aktualizacji na zakładce **Aktualizacje** tylko wtedy, gdy taka istnieje, milczy,
gdy wszystko jest aktualne lub jesteś offline.

Potwierdzenia i komunikaty używają dialogów w aplikacji (nie starych systemowych wyskakujących okien), a
przywracanie lub import prosi cię o potwierdzenie, że nadpisuje bieżące dane aplikacji, zanim
kontynuuje.

Kopie i przywracania działają **odłączone** jako proces root w tle. Możesz zamknąć
WebUI, a nawet zamknąć menedżer root, a operacja trwa dalej. Gdy
wrócisz, WebUI podłącza się ponownie i pokazuje żywy postęp ze zlokalizowaną etykietą fazy. Dla
trwającego zadania karta postępu pokazuje też na żywo prędkość transferu i szacowany pozostały
czas oraz licznik elementów (na przykład "12 z 40") z nazwą bieżącego elementu. Na
ROM-ach, które wynoszą powiadomienia shellowe, otrzymasz również powiadomienie Androida, gdy zadanie
się rozpocznie i zakończy, tak czy inaczej karta postępu w aplikacji jest niezawodnym wskaźnikiem.

## 5. Tworzenie kopii

Podstawowy przepływ: otwórz **Aplikacje**, wybierz aplikację, zaznacz, co dołączyć, wybierz tryb,
ustaw kompresję i (opcjonalnie) szyfrowanie, a następnie uruchom. Postęp pojawia się na żywo, a
powiadomienie mówi ci, kiedy jest gotowe.

Gdy trwa tworzenie kopii lub przywracanie, jego karta postępu ma przycisk **Anuluj**. Anulowanie
kopii zatrzymuje ją i usuwa każdą częściową kopię, którą już rozpoczęto, więc nie zostaje nic
zapisanego w połowie. Anulowanie przywracania również je zatrzymuje, ale aplikacja może pozostać
częściowo przywrócona, dlatego VDBackup najpierw cię ostrzega, uruchom przywracanie ponownie, aby
je dokończyć. W obu przypadkach operacja jest potem zgłaszana jako anulowana i nigdy nie zostaje
zawieszona.

W oknie kopii zapasowej możesz też wybrać **miejsce docelowe** tej kopii, pamięć lokalną lub dowolne dodane miejsce w chmurze/zdalne, bez wcześniejszej zmiany domyślnego miejsca w Ustawieniach.

VDBackup uruchamia podczas kopii dwa automatyczne zabezpieczenia, oba domyślnie włączone w Ustawieniach. **"Wstrzymaj w celu schłodzenia, gdy urządzenie się nagrzewa"** pozwala długiemu zadaniu złapać oddech i czeka, aż urządzenie ostygnie, jeśli naprawdę jest gorące, więc duża kopia nigdy nie przegrzewa telefonu, zmienia się tylko tempo, nigdy wierność. **"Sprawdź wolne miejsce przed kopią wsadową"** szacuje, ile będzie potrzebować kopia wielu aplikacji, i zatrzymuje się na początku, a nie w połowie, jeśli pamięć by jej nie pomieściła.

Kilka dalszych przełączników w Ustawieniach dostraja przebieg kopii. **"Dołącz pamięci podręczne
aplikacji do kopii"** jest domyślnie wyłączone, ponieważ aplikacja odbudowuje pamięć podręczną
sama, a ta tylko powiększa kopię. **"Limit czasu na aplikację w partii (sekundy)"** pomija
aplikację, która trwa zbyt długo, aby reszta partii szła dalej (domyślnie 1800, 0 go wyłącza).
**"Ponownie otwieraj aplikacje po kopii zapasowej"** uruchamia aplikację ponownie po pojedynczej
kopii, jeśli wcześniej działała.

### 5.1 Wybór tego, co kopiować

Dla każdej aplikacji możesz dołączyć dowolną kombinację tych elementów:

| Element | Czym jest |
|------|-----------|
| **APK** | Sama zainstalowana aplikacja (base APK + dowolne split APK). |
| **data** | Prywatne dane aplikacji (`/data/data`). To są zwykłe "dane aplikacji". |
| **device-protected data** | Magazyn direct-boot / device-protected (`/data/user_de`). Niektóre aplikacje trzymają tu ustawienia. |
| **external** | Zewnętrzne dane aplikacji pod `Android/data`. |
| **OBB** | Pliki rozszerzeń OBB aplikacji (`Android/obb`), używane przez niektóre gry. |
| **media** | Media aplikacji pod `Android/media`. |

Dobrym domyślnym ustawieniem dla "skopiuj tę aplikację kompletnie" jest dołączenie wszystkich. Jeśli
chcesz tylko dane (na przykład by przenieść zapis gry), możesz odznaczyć APK i
duże elementy OBB/media.

VDBackup zachowuje też rzeczy, które czynią przywracanie wiernym: konteksty SELinux,
własność uid/gid, tryby plików, atrybuty rozszerzone (xattr) i capabilities.

Niektóre ROM-y pozwalają zablokować sieć dla pojedynczej aplikacji. **Uwzględnij zasady sieci dla
poszczególnych aplikacji** w Ustawieniach zapisuje ten wybór w kopii i stosuje go ponownie przy
przywracaniu. Jest to opcjonalne i domyślnie wyłączone, tak jak SSAID.

### 5.2 Tryby kopii: Pełna, Migawka, Kopia lustrzana, Różnicowa

VDBackup oferuje cztery tryby. WebUI wstępnie wybiera **Pełna**, co jest właściwym wyborem
dla większości osób.

- **Pełna**: kompletna, samowystarczalna, przenośna kopia zapisana jako `tar.zst` (lub
  wybrana przez ciebie kompresja). Każde uruchomienie tworzy samodzielną kopię, którą możesz skopiować
  gdziekolwiek i otworzyć na PC. Najlepsze dla: czystego, przenośnego snapshota aplikacji, który możesz
  zarchiwizować i przenosić. To domyślna i najbardziej przenośna opcja.
- **Migawka**: przyrostowa i wersjonowana, oparta na `restic`. Każde uruchomienie dodaje nowy
  snapshot w punkcie czasu do repozytorium, przechowując tylko to, co się zmieniło, i
  deduplikując między snapshotami. Najlepsze dla: utrzymywania bieżącej historii aplikacji
  bez płacenia pełnym rozmiarem przy każdym uruchomieniu.
- **Kopia lustrzana**: synchronizacja 1:1 żywych danych do celu, oparta na `rclone`/`rsync`.
  Utrzymuje cel identyczny z tym, co jest na urządzeniu teraz (zmienione pliki są kopiowane,
  usunięte pliki są kasowane w celu). Najlepsze dla: szybkiej, zawsze aktualnej kopii, na przykład
  do zdalnego chmurowego. Zauważ, że APK nadal jest przechowywane skompresowane nawet w mirrorze,
  nigdy surowe. Kopia lustrzana **nie jest szyfrowana**, jej pliki pozostają czytelne w miejscu
  docelowym, więc przy włączonym szyfrowaniu jest odrzucana, a nie zapisywana.
- **Różnicowa**: tylko to, co zmieniło się od ostatniej lokalnej kopii **Pełnej**, zapisane
  jako standardowy przyrostowy `tar`, skompresowany tak jak Pełna, który otwiera się na PC bez restic. Przywracanie najpierw kładzie bazową
  Pełną, a potem nakłada na wierzch kopię różnicową. Najlepsze dla: szybkiego, niewielkiego
  uzupełnienia między kopiami Pełnymi. Dostępne dla lokalnych, niezaszyfrowanych kopii (wymaga
  obecnej bazowej Pełnej i jej indeksu zmian).

### 5.3 Kompresja

Możesz wybrać kompresję dla kopii Pełnej:

- **brak**: brak kompresji (najszybsze, największe).
- **lz4**: bardzo szybka, lekka kompresja.
- **zstd**: domyślna, mocna równowaga szybkości i współczynnika. Możesz też wybrać poziom
  (na przykład wyższy poziom dla mniejszego pliku).
- **gzip**: **"tryb zgodności"**. gzip otwiera się wbudowanymi narzędziami na
  praktycznie każdym komputerze i w większości menedżerów plików, bez niczego dodatkowego do instalacji.
  Wybierz to, gdy najbardziej zależy ci na możliwości otwarcia archiwum gdziekolwiek.

Jeśli nie wybierzesz, VDBackup użyje swojego skonfigurowanego domyślnego (zstd na rozsądnym poziomie).

### 5.4 Szyfrowanie

Szyfrowanie jest **opcjonalne** i przenośne. VDBackup szyfruje za pomocą **age** używając
hasła (scrypt), co zostało wybrane specjalnie pod kątem przenośności: dowolne standardowe
narzędzie `age` na dowolnym systemie operacyjnym potrafi odszyfrować twoją kopię za pomocą samego hasła.
Szyfrowanie **nigdy** nie jest związane z kluczami sprzętowymi twojego urządzenia, więc zaszyfrowana kopia
przywraca się na innym urządzeniu i otwiera na PC.

Gdy kopia jest zaszyfrowana, jej **metadane również są zapieczętowane**, uprawnienia, etykieta
aplikacji, rozmiary plików i lista plików są w całości zaszyfrowane, więc ktokolwiek zdobędzie
same pliki (kopię z chmury, wyjętą kartę SD), niczego się z nich nie dowie. WebUI nadal
wyświetla twoje zaszyfrowane kopie natychmiast, ponieważ mały skrawek listowania jest
przechowywany zaszyfrowany kluczem tylko dla tego urządzenia, a kopia przeniesiona na inne
urządzenie pozostaje tam możliwa do wylistowania, gdy wpiszesz jej hasło. Tylko nazwa
pakietu aplikacji pozostaje widoczna w nazwie folderu, więc kopie pozostają przenośne i łatwe w
zarządzaniu.

Aby użyć szyfrowania, włącz **Szyfruj dane** w Ustawieniach i wpisz hasło przy tworzeniu kopii.
Jeśli wolisz nie wpisywać go za każdym razem, zapisz **Domyślne hasło szyfrowania** w Ustawieniach,
a aplikacja może mieć zamiast tego własne hasło (**Elementy i tagi dla aplikacji**). Jeśli
szyfrowanie jest włączone, a żadne hasło nie jest dostępne albo trybu nie da się zaszyfrować (Kopia
lustrzana i Różnicowa), tworzenie kopii zatrzymuje się z błędem. Kopia nigdy nie jest zapisywana bez
szyfrowania. Hasło jest tym, co chroni kopię, więc wybierz silne, nie ma klucza sprzętowego ani
tylnej furtki do odzyskiwania. Przy tworzeniu kopii wpisuje się je dwa razy, aby literówka nie
uniemożliwiła jej otwarcia.

**Reguła APK (ważne):**

- **APK jest zawsze przechowywane skompresowane**, nigdy surowe, by oszczędzić miejsce.
- **APK nie jest domyślnie szyfrowane**, ponieważ APK aplikacji to treść publiczna.
- Szyfrowanie APK i szyfrowanie danych to **niezależne przełączniki**. Włączenie szyfrowania
  danych **nie** szyfruje APK. Jeśli konkretnie chcesz zaszyfrować też APK,
  włącz przełącznik szyfrowania APK jawnie.

### 5.5 Zweryfikuj po kopii i próbny przebieg

Dwie opcje bezpieczeństwa pomagają ci zaufać kopii, zanim na niej polegniesz:

- **Zweryfikuj po kopii**: po zapisie VDBackup ponownie hashuje każde archiwum danych i sprawdza je względem
  manifestu. To jest **domyślnie włączone dla kopii Pełnych**. Jeśli plik się nie zgadza, zadanie
  kończy się niepowodzeniem z czytelnym błędem, zamiast zostawiać cię z cicho uszkodzoną kopią.
- **Próbny przebieg (tylko szacowanie)**: planuje zadanie i raportuje rozmiary, które by wyprodukowało, **bez zapisywania
  czegokolwiek**. Użyj tego, by oszacować miejsce lub sprawdzić swój wybór elementów przed uruchomieniem
  prawdziwej rzeczy.

Gdy kopia Pełna trafia do zdalnego celu **rclone**, VDBackup dodaje dwa dodatkowe zabezpieczenia.
Uruchamia końcowy krok **checksum-verified**, który ponownie porównuje przesłaną kopię z
oryginałem na zdalnym celu, i kończy zadanie niepowodzeniem (zamiast zostawiać uszkodzoną kopię w
chmurze), jeśli się nie zgadzają. A przed wysyłką kopii Pełnej sprawdza **wolne miejsce** zdalnego celu i
zatrzymuje się wcześnie z czytelnym błędem **"not enough space"**, jeśli kopia by się nie
zmieściła, zamiast zapełniać zdalny cel i zawieść w połowie. (Sprawdzenie jest pomijane, gdy zdalny cel
nie zgłasza wolnego miejsca lub nie ma wspólnego typu sumy kontrolnej. Sama kopia i tak zostanie wykonana.)

### 5.6 Kopie specjalne (wiadomości, rejestr połączeń, Wi-Fi, Bluetooth, kalendarz, tapeta, DNS, ustawienia systemowe)

Pod listami aplikacji na zakładce **Kopie** sekcja **Kopie specjalne** obejmuje dane
ogólnosystemowe, które nie są powiązane z pojedynczą aplikacją. Wybierz kategorie i wykonaj ich
kopię, są one archiwizowane z tym samym zachowaniem SELinux/xattr i opcjonalnym szyfrowaniem co
kopie aplikacji. Selektor **Cel** w tym miejscu decyduje, gdzie są zapisywane i które z nich
pokazuje lista: pamięć wewnętrzna albo lokalny folder dodany w zakładce Cele, na przykład na
karcie SD. Karta musi być włożona, a cele chmurowe nie są dostępne dla kopii specjalnych.
Kategorie to:

| Kategoria | Czym jest |
|-----------|-----------|
| **Wiadomości (SMS/MMS)** | Twoje wiadomości tekstowe. |
| **Czat RCS (Google Messages)** | Twoje czaty RCS z Google Messages, jako surowa kopia (przywracana na tym samym urządzeniu) plus czytelny eksport. |
| **Kontakty i rejestr połączeń** | Twoje kontakty i historia połączeń. |
| **Sieci Wi-Fi** | Twoje zapisane sieci Wi-Fi. |
| **Bluetooth** | Twoje sparowania Bluetooth. |
| **Kalendarz** | Provider kalendarza (aplikacja i dane). Zapisywany jest też **przenośny `calendar.json`**, więc twoje wydarzenia są czytelne na PC bez modułu. |
| **Tapeta** | Twoja tapeta ekranu głównego i blokady oraz `wallpaper_info.xml`, przechowywana jako surowy obraz. |
| **DNS** | Twój tryb i serwer prywatnego DNS. |
| **Ustawienia systemowe** | Pełny zrzut ustawień system, global i secure urządzenia. |

Dla wiadomości, rejestru połączeń, kontaktów i kalendarza zapisywana jest też **przenośna kopia** (otwieralny
JSON), więc masz kopię międzyurządzeniową, którą możesz odczytać na komputerze bez modułu.

**Ustawienia systemowe są opt-in i nadpisują ustawienia twojego urządzenia przy przywracaniu.**
Tak jak SSAID (zobacz [sekcja 10](#10-ssaid-android_id-urządzenia)), kategoria **Ustawienia systemowe** jest
najwrażliwsza: jej przywrócenie nadpisuje ustawienia całego urządzenia, więc jest wyłączona,
chyba że wybierzesz ją celowo, najpierw prosi cię o potwierdzenie i jest zapisywana w dzienniku
aktywności.
To, co należy do samego urządzenia, nigdy nie jest zapisywane: jego identyfikatory, debugowanie USB, weryfikacja aplikacji i stan wstępnej konfiguracji.

Przywracanie kopii specjalnej nadpisuje żywe dane systemowe i wymaga restartu, więc jest
zabezpieczone wyraźnym potwierdzeniem i jest niezawodne na tym samym urządzeniu i tej samej ROM.
Przywracania są **idempotentne**: surowe kategorie (wiadomości, kontakty, Wi-Fi, Bluetooth,
kalendarz) są przywracane przez **zastąpienie** danych zamiast ich scalania, więc dwukrotne
przywrócenie tej samej kopii nigdy nie tworzy duplikatów, a DNS i ustawienia systemowe są po
prostu ponownie stosowane.

### 5.7 Samodzielne kopie folderów i plików

Czasami chcesz zrobić kopię zwykłego folderu lub pliku, który nie jest aplikacją, folderu aparatu,
katalogu dokumentów, pojedynczej bazy danych. VDBackup potrafi zrobić kopię **dowolnej ścieżki
bezwzględnej** w pamięci współdzielonej, na karcie SD lub dysku USB albo pod `/data`, w tym samym
przenośnym formacie co kopia aplikacji: archiwum `tar.zst` plus `manifest.json`, zapieczętowane
SHA-256, z notatką RECOVERY, gdy je zaszyfrujesz. Te kopie ścieżek są trzymane osobno, pod
folderem `.paths` w twoim katalogu kopii.

- **Wybierz ścieżkę i wykonaj jej kopię.** Źródło musi być ścieżką bezwzględną pod jedną z
  dozwolonych lokalizacji (`/storage/emulated`, `/data/media`, `/sdcard`, `/data` albo zamontowana
  karta SD lub dysk USB). Ścieżki, które próbują wyjść na zewnątrz za pomocą `..`, są odrzucane. Tak
  samo ścieżka, której nie dałoby się później przywrócić: cały katalog główny pamięci albo cokolwiek
  pod `/data/adb` (do tego służą [Pliki systemowe](#58-pliki-systemowe-dataadb)).
- **Przywracanie zapisuje z powrotem do oryginalnej lokalizacji**, więc, jak każde przywracanie,
  jest destrukcyjne i prosi cię o **potwierdzenie**, zanim cokolwiek nadpisze.
- Jak kopie aplikacji, kopie i przywracania ścieżek działają **odłączone** z żywym postępem,
  używają wybranej przez ciebie kompresji i mogą być zaszyfrowane hasłem.

### 5.8 Pliki systemowe (`/data/adb`)

`/data/adb` to miejsce, w którym twój menedżer root przechowuje zainstalowane moduły, ich dane i
konfigurację, samo środowisko root. VDBackup potrafi zrobić jego kopię, w całości lub w części,
abyś mógł przenieść swoją konfigurację root przez wyczyszczenie lub zmianę ROM-u.

- **Całość lub wybiórczo.** Zrób kopię całego `/data/adb` albo otwórz drzewo plików i wybierz
  dokładnie te foldery i pliki, które chcesz, folder zaznaczony w połowie obejmuje tylko zaznaczone
  dzieci.
- **Wszystko pozostaje w twoich rękach.** Drzewo jest neutralne, nic nie jest wstępnie wybrane ani
  ukryte, poza własnymi plikami roboczymi VDBackup, które w przeciwnym razie po prostu zrobiłyby
  kopię samego siebie. Kompresja i szyfrowanie to te same przenośne opcje co w każdej innej kopii.
- **Przywracanie utrzymuje root w działaniu.** Każdy plik jest zapisywany z powrotem ze swoim
  pierwotnym właścicielem, grupą, trybem i kontekstem SELinux, jeden plik na raz, na żywym drzewie
  (nigdy nie ma zbiorczego czyszczenia), dzięki czemu różniące się konteksty pod `/data/adb` są
  zachowane, a twój menedżer root nadal się uruchamia.
- **Zaawansowane.** To dotyka środowiska root bezpośrednio. Przywracanie jest destrukcyjne i prosi
  o potwierdzenie, wybiórcze przywracanie zapisuje z powrotem tylko wybrane przez ciebie ścieżki. Zanim
  cokolwiek nadpisze, VDBackup robi migawkę rollbacku dokładnie tych ścieżek, których dotknie,
  przechowywaną poza `/data/adb`, więc przywracanie można cofnąć, a jeśli tej migawki nie da się zrobić,
  przywracanie zatrzymuje się, zamiast nadpisać w sposób nieodwracalny.
  Jeśli kopia jest zaszyfrowana, migawka wycofania jest szyfrowana tym samym hasłem.

### 5.9 Sekrety aplikacji powiązane z urządzeniem (KeyStore)

Niektóre aplikacje trzymają swoje najbardziej wrażliwe dane, logowania, tokeny, klucze sesji, za
kluczem **Android KeyStore**, a niektóre mają **konto** na własnej liście Androida. Jedno i drugie
znajduje się **poza folderem danych aplikacji**. **Zaszyfrowana kopia** i **Migawka** przenoszą
także je, a przywracanie wgrywa je z powrotem bez ponownego uruchamiania. Każdy klucz jest potem
raz wypróbowywany, tak jak użyłaby go sama aplikacja, więc wynik, który widzisz, jest sprawdzony,
a nie założony.

Czego przywracanie nie może odzyskać:

- **Klucze na innym urządzeniu.** Klucz utworzony przez bezpieczny sprzęt urządzenia działa tylko
  na urządzeniu, które go utworzyło. VDBackup usuwa te, które nie działają, aby aplikacja
  utworzyła nowe, i informuje, że **możesz musieć zalogować się ponownie**.
- **Klucze powiązane z blokadą ekranu**, po sformatowaniu urządzenia.
- **Kopie bez szyfrowania i Kopie lustrzane.** Klucze i hasła kont nigdy nie są zapisywane jawnym
  tekstem. Włącz szyfrowanie, aby je dołączyć.
- **Własne usługi Google.** Ich klucze i konta należą do rejestracji urządzenia.

VDBackup oznacza aplikację, która trzyma sekrety w KeyStore, plakietką **Sekrety KeyStore** w
szczegółach kopii. Aby pominąć klucze i konta w każdej kopii i każdym przywracaniu, wyłącz
**Zapisuj logowania aplikacji (klucze i konta)** w Ustawieniach.

Na urządzeniu z rootem backendem KeyStore może być moduł taki jak TEESimulator, TrickyStore lub
OhMyKeymint. **Przełączanie się między nimi unieważnia każdy klucz utworzony pod poprzednim**, co
wylogowuje każdą aplikację z sekretami opartymi na KeyStore, nie tylko tę, którą przywróciłeś.
Jeśli to się stało od czasu kopii, przywracanie mówi o tym wprost. Aby zachować te logowania przez
wyczyszczenie lub zmianę ROM-u, **ustal jeden backend i nie zmieniaj go**.

### 5.10 Sejf KeyStore (zaawansowane)

Klucze każdej aplikacji są już zawarte w jej zaszyfrowanej kopii, jak wyjaśnia sekcja 5.9. **Sejf
KeyStore** zapisuje cały keystore urządzenia naraz. Jest przeznaczony dla **programowego**
backendu KeyMint (moduł root taki jak TEESimulator, OhMyKeymint lub TrickyStore), w którym
materiał klucza jest na dysku. Znajduje się w sekcji zaawansowanej razem z /data/adb.

- **Zrób kopię sejfu.** Robi migawkę keystore urządzenia (`/data/misc/keystore`) razem z własną kryptografią
  aktywnego backendu. Ponieważ to surowy materiał klucza, sejf jest **zawsze szyfrowany** hasłem, które
  wybierasz. Panel pokazuje **aktywny backend**, więc wiesz, od czego sejf zależy.
- **Przywróć sejf.** Działa tylko na **tym samym backendzie**, pod którym sejf powstał. Jeśli
  backend się zmienił, VDBackup odmawia i ci to mówi, ponieważ klucze już by się nie odszyfrowały.
  Przywracanie **stosuje się przy następnym rozruchu** (jest podmieniane, zanim system otworzy
  keystore, więc baza danych nigdy nie jest nadpisywana podczas używania), a bieżący keystore jest
  **najpierw zrzucany do migawki**, aby przywracanie dało się cofnąć. Wraz z nim wraca materiał
  klucza backendu. Jego ustawienia i twój keybox pozostają takie, jakie są teraz.
- **Inna blokada ekranu.** Keystore urządzenia zawiera też klucz stojący za twoją blokadą ekranu.
  Jeśli od tego czasu zmienił się PIN, wzór lub hasło albo urządzenie zostało sformatowane,
  zastąpienie wszystkiego mogłoby **zablokować ci dostęp**. VDBackup sprawdza to dwa razy, przy
  twoim żądaniu i ponownie przy rozruchu. W takim przypadku wgrywa z powrotem tylko klucze
  zainstalowanych aplikacji, od razu i bez ponownego uruchamiania. Sejf utworzony przed v1.31 nie
  zawiera informacji, do której aplikacji należy każdy klucz, więc jest odrzucany.
- **Automatyczne kopie zabezpieczające.** Aby chronić cię nawet bez ręcznej kopii sejfu, VDBackup
  utrzymuje mały pierścień **znanych-dobrych migawek** keystore, robionych automatycznie przy
  rozruchu (nowa tylko, gdy się zmienił). Jeśli błąd poza VDBackup, taki jak zamiana backendu
  KeyMint, wyloguje twoje aplikacje, przywróć kopię zabezpieczającą **sprzed** błędu, po dacie.
  Jest to lekkie (deduplikowane, keep-last-N). Aby to wyłączyć, ustaw `keystore_safeguard` na
  `false` w `/data/adb/vdbackup/config.json`.

To ta sama doktryna bezpieczeństwa, którą VDBackup już stosuje do innych wrażliwych plików systemowych, które
edytuje: dokładna co do bajtu kopia zapasowa `settings_ssaid.xml` i `packages.xml` jest zapisywana **przed**
każdą zmianą i zachowywana, aby te edycje też były odwracalne.

### 5.11 Sprawdzanie przechowywanych kopii pod kątem uszkodzeń (przegląd integralności)

Kopia pomaga tylko wtedy, gdy nadal jest nienaruszona, kiedy jej potrzebujesz. **Sprawdź kopie pod
kątem uszkodzeń** w Ustawieniach ponownie sprawdza twoje przechowywane kopie względem sum
kontrolnych zapisanych przez VDBackup przy tworzeniu każdej z nich, tak aby ciche uszkodzenie,
degradacja bitów lub dysk zapełniony w połowie kopiowania, zostało wykryte teraz, a nie w chwili,
gdy spróbujesz przywracać. Obejmuje kopie aplikacji, kopie specjalne, kopie folderów, /data/adb
i sejfu KeyStore, w pamięci wewnętrznej i w twoich celach lokalnych. Kopie lustrzane nie są nim
objęte.

W kopii jawnej każde archiwum danych jest **ponownie haszowane**, a każdy APK sprawdzany pod kątem
uszkodzeń. Zaszyfrowanej kopii nie da się zahaszować bez jej hasła, więc sprawdzana jest pod kątem
pustych plików oraz brakujących archiwów danych, jeśli powstała na tym urządzeniu. Przegląd działa
w tle i zawsze się kończy, zgłasza, ile kopii sprawdzono, ile przeszło, i wypisuje te, które
zawiodły, wraz z plikiem, który się nie zgadzał, dzięki czemu możesz usunąć i odtworzyć
uszkodzoną.

### 5.12 Importowanie danych specjalnych na inne urządzenie

Kopia specjalna (sekcja 5.6) zapisuje przenośne pliki towarzyszące `sms`, `calls` i `calendar`,
które możesz przenieść na inny telefon, na przykład na karcie SD. **Importuj (scal)** dodaje te
pliki towarzyszące do bieżących wiadomości, rejestru połączeń i kalendarza nowego urządzenia przez
providerów Androida, więc przenosisz swoje SMS-y, historię połączeń i wydarzenia między
urządzeniami. Import jest **addytywny**: dodaje wiersze, zamiast je zastępować, więc uruchomienie
go na danych, które już masz, może utworzyć duplikaty, WebUI mówi o tym, zanim zaczniesz. Wiersza,
którego tekst zawiera złamanie linii, nie da się zaimportować tą drogą, podobnie jak takiego,
którego odmówi Android. Jedne i drugie są pomijane i liczone, nigdy po cichu porzucane, a wynik
mówi ci, ile z każdej kategorii weszło i ile zostało pominiętych. **Kontakty i RCS nie są
obsługiwane** przez import międzyurządzeniowy (kontakty wymagają powiązanych wierszy raw-contact i
data, RCS nie ma API importu) i są zgłaszane jako nieobsługiwane.

## 6. Przywracanie kopii

Otwórz zakładkę **Kopie**, wybierz kopię, którą chcesz, i rozpocznij przywracanie. Ponieważ
przywracanie jest akcją destrukcyjną, VDBackup najpierw prosi cię o **potwierdzenie**, i
zapisuje akcję w lokalnym logu audytu.

Przywracanie jest **wierne**: VDBackup wymazuje bieżący stan aplikacji i rozpakowuje
kopię, więc aplikacja jest przywracana do **dokładnego stanu** uchwyconego w tej kopii
(wraz z własnością, trybami, kontekstami SELinux i xattr). To nie jest scalenie, to
prawdziwe przywrócenie do punktu w czasie kopii. Ponieważ przywracanie działa jako root,
VDBackup sprawdza też każde archiwum, zanim cokolwiek rozpakuje, i odrzuca zmanipulowane, które
próbuje zapisać poza swoim celem, więc zmodyfikowana kopia nigdy nie może nadpisać reszty twojego
systemu.

Przydatne opcje przywracania:

- **Restore-test**: rozpakowuje kopię do tymczasowego obszaru staging i weryfikuje ją
  **bez dotykania żywej aplikacji**. To bezpieczny sposób na potwierdzenie, że kopia jest
  nienaruszona i możliwa do przywrócenia, zanim cokolwiek nadpiszesz. Jeśli test się nie powiedzie, otrzymasz
  czytelny błąd, a twoja zainstalowana aplikacja pozostaje nietknięta.
- **Częściowe przywracanie**: przywróć tylko niektóre z elementów, które zostały skopiowane. Na
  przykład przywróć same dane aplikacji bez reinstalacji APK, lub przywróć pliki zapisu bez dużych
  OBB/media. Wybierz elementy, które chcesz, na ekranie przywracania, co najmniej jeden musi być
  zaznaczony. Działa to także dla **Kopii lustrzanej**.
- Dla kopii **Migawka** i **Kopia lustrzana** przywracanie pobiera odpowiednio z wersjonowanego
  repozytorium lub z mirrorowanej kopii.
- **Źródło instalacji**: domyślnie przywrócona aplikacja zgłasza **Sklep Play** jako swoje
  źródło instalacji (zamiast wyglądać na sideloaded), czego oczekuje większość aplikacji i
  kontroli aplikacji. Możesz to wyłączyć globalnie w Ustawieniach lub dla pojedynczego przywracania,
  a po wyłączeniu zachowywane jest oryginalne źródło instalacji. Zaawansowany, opcjonalny
  przełącznik **"sfałszuj źródło inicjujące"** idzie dalej i sprawia też, że pakiet inicjujący i
  źródło pakietu aplikacji wyglądają na zainstalowane z Play, edytuje on systemową bazę pakietów
  (wcześniej zarchiwizowaną) i wchodzi w życie po restarcie.
- **Przywróć jako aplikację systemową**: dla aplikacji, która była aplikacją systemową, zaznacz **Przywróć
  jako aplikację systemową** na ekranie przywracania. Zamiast instalować ją do `/data`, VDBackup montuje
  zarchiwizowany APK (i jego splity) pod `/system`, więc system rozpoznaje ją jako prawdziwą aplikację
  systemową przy **następnym restarcie**, i wtedy stosowane są jej dane. Potrzebny jest jeden restart, a dane
  z zaszyfrowanej kopii przywraca się ręcznie po tym restarcie. Jak przy każdej aplikacji zamontowanej jako
  systemowa, rozważ ukrycie jej za pomocą **HMA-OSS**, a jej ścieżki montowania za pomocą **SUSFS**.

**Przywracanie wsadowe.** Zakładka **Kopie** ma tryb **Wybierz**, tak samo jak zakładka Aplikacje
ma go do wsadowego tworzenia kopii. Włącz **Wybierz**, zaznacz polami wyboru kopie, które chcesz,
i przywróć je wszystkie naraz. **Odinstalowane** zaznacza kopie aplikacji, których nie ma już na
urządzeniu. Jedno okno opcji obejmuje cały wybór: potwierdzenie nadpisania, restore-test oraz
wybór źródła instalacji dotyczą każdej wybranej przez ciebie kopii, a są one przywracane jedna po
drugiej. Jeśli niektóre się nie powiodą, wynik je wymienia.
Każda aplikacja jest przywracana raz, z najnowszej zaznaczonej kopii.

**Usuwanie kopii.** Otwórz szczegóły kopii (lub historię aplikacji) i użyj **Usuń**. Pojawi się
prośba o potwierdzenie, a usunięcie jest zapisywane w dzienniku aktywności. Możesz też ograniczyć,
ile kopii zachować na aplikację (retencja), aby stare w pamięci wewnętrznej były przycinane
automatycznie.

**Zamontuj zainstalowaną aplikację jako systemową.** Z historii kopii aplikacji
**Zamontuj jako systemową** przygotowuje APK aplikacji w podmodule overlay VDBackup, aby menedżer root serwował ją
z `/system/app` (lub `/system/priv-app`), rzeczywista partycja `/system` nigdy nie jest
naruszana. Uprzywilejowana aplikacja otrzymuje też automatycznie zapisaną swoją listę dozwolonych privapp-permissions, więc jej uprzywilejowane uprawnienia są przyznawane na ROM-ach, które je egzekwują. Z **NoMount** na KernelSU stosuje się na żywo, w przeciwnym razie stosuje się po
restarcie. Nigdy nie zależy to od tego, czy NoMount jest zainstalowany. Lista **Zamontowane aplikacje systemowe** na
zakładce **Kopie** pokazuje każdą aplikację zamontowaną w ten sposób, pozwala odmontować wybraną
i sprawdza, czy każda jest faktycznie ukryta w **HMA-OSS**. Po zamontowaniu VDBackup sugeruje
ukrycie aplikacji za pomocą **HMA-OSS**, a jej ścieżki montowania za pomocą **SUSFS**, aby dodana przez
ciebie aplikacja systemowa nie ujawniała roota.

**Ustaw lub wyczyść źródło instalacji zainstalowanej aplikacji.** Z historii kopii aplikacji
**Źródło instalacji** otwiera okno dialogowe pokazujące, co system obecnie rejestruje jako
instalatora aplikacji, i ostrzega, jeśli aplikacja jest sygnałem zdradzającym: aplikacja
systemowa, która wciąż nosi instalatora ze sklepu, czego nie ma żadna prawdziwa aplikacja
systemowa. Możesz **wyczyścić** źródło (tak, aby wyglądała jak prawdziwa aplikacja systemowa) lub
**ustawić je na Sklep Play** (tak, aby wyglądała na zainstalowaną ze sklepu). Baza pakietów jest
najpierw archiwizowana, a zmiana wchodzi w życie po restarcie. Wyczyszczenie źródła to naturalny
kolejny krok po zamontowaniu aplikacji jako systemowej.

## 7. Cele: lokalne i zdalne

Domyślnie kopie są zapisywane do magazynu **lokalnego**, w `/sdcard/VDBackup`. Możesz też dodać
cele zdalne w zakładce **Cele**. Dla celu lokalnego **Przeglądaj** otwiera selektor folderów,
dzięki czemu możesz wybrać podfolder zamiast wpisywać ścieżkę. Selektor pokazuje skrót do każdego
woluminu pamięci, więc możesz robić kopię na pamięć wewnętrzną lub na wyjmowaną **kartę SD lub
dysk USB**. Karta nie jest zaszyfrowana, więc VDBackup przypomina, aby włączyć dla niej
szyfrowanie kopii. Ścieżki systemowe takie jak `/data/adb`, które są czytelne przed pierwszym
odblokowaniem, są odrzucane. Dla celu **zdalnego** (chmura lub remote rclone) opcjonalne pole
**ścieżka / podfolder** to podfolder na remote, w którym przechowywane są kopie, na przykład `Backups/Phone`,
zamiast jego katalogu głównego. Zostaw puste, aby użyć katalogu głównego. Każda aplikacja nadal
otrzymuje w nim własny folder.

Transport zdalny jest obsługiwany przez dołączone narzędzia:

- **rclone**: hub dla ogromnego zakresu zdalnych: **SFTP, SMB, WebDAV, FTP, S3,
  Google Drive** i 70+ innych usług.
- **rsync**: utrzymuje **Kopię lustrzaną** zsynchronizowaną w pamięci lokalnej.
- **restic**: zaszyfrowane, deduplikowane repozytoria **Migawka** (lokalne lub zdalne).
- **Telegram**: twoje własne konto Telegram jako nielimitowana pamięć zdalna. Wybierz cel **Telegram**, zaloguj się raz (telefon -> kod -> hasło dwuskładnikowe, jeśli je masz), a kopie trafiają do prywatnego kanału. **Przywróć z Telegrama** w zakładce Kopie pobiera kopię z powrotem na to urządzenie, gdzie przywraca się jak każda lokalna. Przywracanie na **tym samym urządzeniu** to niezawodny przypadek (sesja zostaje na tym urządzeniu).

**Tworzenie zdalnego chmurowego (SSH niepotrzebne).** W zakładce Cele wybierz
typ celu **rclone** i użyj **Dodaj zdalne w chmurze**. Możesz połączyć **dowolny backend rclone**:
lista rozwijana oferuje popularne (**Google Drive, Dropbox, OneDrive, Box, pCloud, Mega,
Backblaze B2, S3, SFTP, WebDAV, FTP, SMB**) oraz opcję **Niestandardowy (zaawansowane)**, w której wpisujesz
dowolny inny typ backendu i jego parametry `key=value`. Wypełnij pola (host/user/password, lub
na przykład klucze S3) i zapisz. Dla dostawców, którzy logują cię przez przeglądarkę (Google
Drive, Dropbox, OneDrive, Box, pCloud), użyj przycisku **Autoryzuj w przeglądarce**: loguje cię przez
własną przeglądarkę telefonu i automatycznie przechwytuje token, więc **nie jest potrzebny PC**
(ręczne wklejenie tokena nadal działa jako rozwiązanie zapasowe). Zdalny pojawia się wtedy na
liście zdalnych celu. Hasła są przechowywane zaciemnione, nigdy w postaci jawnej. Możesz
wylistować i usunąć swoje zdalne z tego samego miejsca.

Dwie reguły utrzymują użycie zdalnych bezpiecznym:

- **Poświadczenia pozostają w szyfrowanej pamięci.** Są trzymane w plikach dostępnych tylko dla
  roota pod `/data/misc_ce/0/vdbackup`, które Android utrzymuje zablokowane do pierwszego
  odblokowania po restarcie. Wyjątkiem jest login wpisany w adresie repozytorium restic: jest on
  zapisywany razem z celem pod `/data/adb/vdbackup`.
- **Waliduj przed użyciem.** Użyj testu celu w zakładce Cele, by
  potwierdzić, że cel działa, zanim wymierzysz w niego prawdziwą kopię.

**Polityka sieciowa (Wi-Fi vs dane mobilne).** W Ustawieniach "Transfery do chmury przez" pozwala
ci ograniczyć, którego połączenia mogą używać przesyły chmurowe: **Wi-Fi i dane mobilne**
(domyślne), **Tylko Wi-Fi**, **Tylko dane mobilne** lub **Wyłączone (bez sieci)**, co zatrzymuje
wszystkie transfery chmurowe. Gdy to ograniczysz, każdy przesył chmurowy, ręczny lub zaplanowany,
wysyłanie lub przywracanie, najpierw sprawdza aktywne połączenie i odmawia działania na
niewłaściwym, więc polityka "tylko Wi-Fi" nigdy nie zużyje danych mobilnych. Kopii lokalnych to
nigdy nie dotyczy.

**Zachowaj kopię lokalną albo działaj tylko zdalnie.** Gdy kopia trafia do zdalnego miejsca, które
VDBackup potrafi sam wylistować i pobrać z powrotem (Telegram lub zdalne rclone), domyślnie jest
**tylko zdalna**: kopia jest wysyłana i nic nie zostaje na tym urządzeniu, co oszczędza miejsce i
nie zostawia lokalnego śladu. Kopia wysłana do innego folderu lokalnego, na przykład na kartę SD,
tak samo pozostaje tylko tam. Dysk Google przez aplikację towarzyszącą zawsze zachowuje też kopię
lokalną. Włącz **"Zachowaj kopię lokalną, gdy kopia trafia do celu"** w Ustawieniach, aby zachować
kopię także na urządzeniu dla natychmiastowego lokalnego przywracania. Tak czy inaczej możesz
odzyskać zdalną kopię za pomocą **Przywróć ze zdalnego zasobu w chmurze** na zakładce Kopie, która
wylistuje twoje zdalne kopie i pobierze tę, którą wybierzesz.

**Kilka naraz i edycja.** W **Przywróć ze zdalnego zasobu w chmurze** i **Przywróć z
Telegrama** możesz zaznaczyć kilka kopii i razem je przywrócić lub usunąć. Kopie folderów i
`/data/adb` też są tam widoczne: pobierz jedną, a potem przywróć ją z jej własnej sekcji.
Migawki pokazują swój rozmiar i można je usuwać, co zwalnia też ich miejsce w repozytorium.
Miejsca docelowe, zdalne chmury i harmonogramy mają przycisk **Edytuj**. Hasło pozostawione
puste się nie zmienia.

**Google Drive.** Masz dwa sposoby, by dotrzeć do Google Drive:

1. **Przez rclone**: dodaj Drive jako zdalny rclone jak każdy inny cel, bez dodatkowej aplikacji.
   rclone wycofuje dostęp do Google współdzielony przez wszystkich użytkowników, więc utwórz własny
   **identyfikator klienta** (bezpłatnie, [instrukcja tutaj](https://rclone.org/drive/#making-your-own-client-id)) i wpisz go razem z tajnym kluczem
   w formularzu zdalnego. Potem dotknij **Autoryzuj w przeglądarce** albo uruchom `rclone authorize "drive" ID SECRET` na komputerze i
   wklej wypisany token. Bez identyfikatora klienta używany jest dostęp współdzielony, dopóki działa.
2. **Przez opcjonalną aplikację towarzyszącą**: niewielka, opt-in aplikacja, która obsługuje
   logowanie Google i wysyłanie na Dysk. Instaluje się **tylko gdy jawnie wybierzesz cel Google
   Drive z aplikacją towarzyszącą**, nigdy domyślnie, i możesz ją odinstalować jak każdą inną
   aplikację, gdy już jej nie używasz. Jednorazowy ekran zgody Google to jedyny krok, który dzieje
   się poza WebUI. Gdy aplikacja towarzysząca jest zainstalowana, VDBackup przypomina ci, by
   **zawsze ukrywać ją za pomocą [HMA-OSS](https://github.com/frknkrc44/HMA-OSS)**, aby jej
   obecność nie ujawniała roota lub odblokowanego bootloadera, i oferuje dodanie jej do listy
   [HMA-OSS](https://github.com/frknkrc44/HMA-OSS) za ciebie. VDBackup przypomina też, gdy masz
   lokalne kopie, aby z tego samego powodu ukryć folder kopii (/sdcard/VDBackup) za pomocą SUSFS.

### 7.1 Kopia twoich ustawień

Samą konfigurację VDBackup, czyli miejsca docelowe, harmonogramy, ustawienia wstępne i zapisane dane logowania, można zapisać do jednego pliku i przenieść na inne urządzenie lub przywrócić po czystej instalacji. W **Ustawieniach**, w sekcji **Kopia ustawień**:

- **Eksportuj ustawienia** zapisuje zaszyfrowany plik do `VDBackup/.export` albo do lokalnego
  celu, który tam wybierzesz, na przykład na kartę SD. Zawsze prosi o hasło, ponieważ plik zawiera
  twoje hasła zdalne.
- **Importuj ustawienia** wczytuje taki plik z powrotem i scala go z tym urządzeniem. Wpisy o tej
  samej nazwie są zastępowane importowanymi, wszystko inne zostaje: twoje pozostałe zdalne zasoby w
  chmurze, ustawienia wstępne i wykluczone aplikacje oraz klucz, który otwiera kopie wykonane na tym
  urządzeniu.
- **Usuń zapisane dane logowania** usuwa każdy zapisany login w jednym kroku: hasła zdalne,
  domyślne hasła, zdalne zasoby w chmurze, sesję Telegrama i klucz szyfrowania urządzenia. Twoje
  miejsca docelowe, harmonogramy i kopie pozostają na miejscu.

Logowanie do Telegrama nie jest częścią pliku, więc na nowym urządzeniu zaloguj się ponownie.

**Resetowanie / zacznij od nowa**, również w Ustawieniach, czyści własne ustawienia tego modułu,
jego lokalne kopie albo jedno i drugie, zależnie od tego, co zaznaczysz. Nie można tego cofnąć.
Zresetowanie ustawień usuwa też loginy do chmury zapisane na tym urządzeniu. To, co jest przechowywane w chmurze, nigdy nie jest ruszane.

## 8. Planowanie i retencja

VDBackup potrafi uruchamiać kopie, oraz przywracanie, automatycznie według harmonogramu. W planerze
definiujesz zadanie z:

- **celem**: pojedyncza aplikacja, zestaw aplikacji lub **wszystkie aplikacje** zainstalowane przez ciebie (bez aplikacji systemowych, a wykluczone aplikacje są pomijane), oraz elementami/trybem do użycia,
- **użytkownikami do skopiowania**: na urządzeniu z więcej niż jednym użytkownikiem wybierz konkretnych
  użytkowników lub **Wszyscy użytkownicy** (co obejmuje też użytkownika dodanego później, na przykład profil
  służbowy), a zadanie wykonuje wtedy jedną kopię na użytkownika,
- **akcją**: **Utwórz kopię** (domyślna) lub **Przywróć najnowszą**, która przywraca najnowszą
  kopię każdej aplikacji docelowej z pamięci wewnętrznej,
- celem (miejscem docelowym),
- **harmonogramem w stylu cron**: co godzinę, codziennie lub co tydzień, o wybranej przez ciebie porze (HH:MM),
- ustawieniem **retencji**: **zachowaj N** najnowszych kopii każdej aplikacji, starsze są
  przycinane automatycznie (tylko pamięć wewnętrzna, zobacz poniżej),
- opcjonalnymi **warunkami uruchomienia**: tylko przez **Wi-Fi**, tylko podczas **ładowania**, tylko
  przy **minimalnym poziomie baterii** lub wyższym, i tylko w wybrane **dni tygodnia**.

Zaplanowane zadania są wyzwalane przez heartbeat rozruchowy w module: gdy zadanie jest
należne, uruchamia się, zapisuje czas ostatniego uruchomienia, by nie wystrzelić dwa razy, i stosuje
retencję, by przyciąć stare kopie. Ponieważ wszystko działa jako root w tle,
zaplanowane kopie nie potrzebują otwartego WebUI.

**Co obejmuje retencja.** Keep-N działa na kopiach w `/sdcard/VDBackup`. Kopie, które istnieją
tylko na karcie SD, w zdalnym zasobie w chmurze lub w Telegramie, nie są przycinane, więc stare
usuwaj tam samodzielnie z WebUI albo włącz **Zastosuj "Zachowaj ostatnie N" także do chmur i
migawek** w Ustawieniach. Wtedy starsze są usuwane także tam, a liczy się tylko to, co to
urządzenie wysłało od wersji v1.31. Przypięte kopie są zawsze zachowywane, podobnie jak kopia
Pełna, której nadal potrzebuje Różnicowa. Kopie uruchamiane ręcznie są przycinane tylko wtedy, gdy
włączysz **Zastosuj "Zachowaj ostatnie N" także do ręcznych kopii**.

**Foldery i `/data/adb`.** Zadanie może zamiast aplikacji kopiować jeden lub więcej folderów
albo `/data/adb`. Keep-N liczy wtedy kopie każdego folderu albo `/data/adb`. Kopia folderu
uruchomiona ręcznie też przyjmuje kilka folderów naraz.

**Warunki uruchomienia (bramki).** Zaplanowane zadanie może nieść warunki, które muszą być
spełnione, aby się uruchomiło: tylko Wi-Fi, tylko ładowanie, minimalny poziom baterii oraz
określone dni tygodnia. Gdy nadchodzi pora zadania, ale warunek nie jest spełniony, jest ono
**pomijane i ponawiane przy następnym sprawdzeniu**. Jego harmonogram się nie przesuwa, więc
uruchamia się, gdy tylko warunek zostanie spełniony. Wbudowane zabezpieczenie termiczne również
pomija zaplanowane zadanie, gdy urządzenie jest zbyt gorące. Każde takie pominięcie jest
zapisywane w dzienniku aktywności.

**Zaplanowane przywracanie nadpisuje przy każdym uruchomieniu.** Zadanie **Przywróć najnowszą** ponownie
przywraca najnowszą kopię każdej aplikacji docelowej za każdym razem, gdy się uruchamia, a przywracanie
jest destrukcyjne: przy każdym uruchomieniu **nadpisuje bieżące dane aplikacji** najnowszą kopią. Jest to
zamierzone i opcjonalne (opt-in), wybieraj to tylko wtedy, gdy chcesz utrzymywać cele na ich najnowszej
kopii.

**Automatyczna kopia przy instalacji/aktualizacji.** W Ustawieniach możesz włączyć **automatyczną
kopię zapasową**: ten sam heartbeat w tle zauważa aplikacje, które zostały właśnie zainstalowane
lub zaktualizowane, i wykonuje ich kopię za ciebie (z retencją keep-N). Pierwsze uruchomienie
jedynie rejestruje, co jest zainstalowane, więc jej włączenie nigdy nie tworzy kopii całego
urządzenia naraz.

**Wykluczone aplikacje (blocklist).** Również w Ustawieniach możesz wykluczyć aplikacje, których
nigdy nie chcesz kopiować automatycznie ani według harmonogramu, możesz dodać kilka naraz
(wielokrotny wybór), a wykluczone aplikacje są pomijane przez oba mechanizmy.

**Ustawienia predefiniowane kopii.** Również w Ustawieniach możesz zapisać nazwane ustawienia, zestawy elementów do uwzględnienia, np. tylko APK lub APK + OBB, i wybrać jedno w oknie kopii, aby wypełnić wybór elementów naraz.

**Elementy kopii dla aplikacji.** Również w Ustawieniach możesz wybrać dokładnie, które elementy każda aplikacja kopiuje w kopiach zbiorczych, automatycznych i zaplanowanych, na przykład tylko APK lub APK + OBB. Pojedyncza ręczna kopia nadal pozwala wybrać na miejscu, zaczynając od zestawu aplikacji. Aplikacje, których tu nie ustawisz, kopiują wszystko.

**Tagi aplikacji.** Dotknij aplikacji w Ustawieniach (Elementy i tagi dla aplikacji), aby nadać
jej swobodne etykiety, na przykład gry lub praca. Twoje etykiety pojawią się wtedy jako
przełączane dotknięciem chipy nad listą aplikacji: dotknij jednej lub kilku, aby pokazać aplikacje
mające którąkolwiek z nich, i utwórz kopię całej grupy naraz. Do etykiet dojdziesz też z zakładki
Aplikacje: dotknij aplikacji, a potem Elementy i tagi. W tym samym miejscu jest **Notatka** z
dowolnym tekstem dla aplikacji.

**Dziennik aktywności.** Zakładka Harmonogram ma przycisk **Pokaż dziennik aktywności**, który otwiera pełny
ekran (natychmiast) pokazujący lokalny ślad audytu, kopie, przywracania, usunięcia, zaplanowane i
automatyczne uruchomienia oraz przycięcia, od najnowszych. Akcja **Eksportuj dziennik** zapisuje plik
dziennika (w folderze kopii zapasowych), który możesz dołączyć do zgłoszenia opinii lub błędu.

## 9. Migracja do środka: import Neo-Backup i Android-DataBackup

Jeśli przychodzisz z Neo-Backup lub Android-DataBackup, nie musisz zaczynać
od nowa. Z zakładki **Kopie** możesz **zaimportować** swoje istniejące kopie:

1. Wskaż VDBackup lokalizację swoich istniejących kopii Neo-Backup lub Android-DataBackup
   (import-scan wylistuje, co tam znajdzie).
2. Wybierz, które kopie zaimportować.
3. Rozpocznij import. Jak inne długie operacje działa odłączony z żywym postępem.

**Kopie Neo-Backup zaszyfrowane hasłem są obsługiwane.** Zaszyfrowane AES-256 kopie
Neo-Backup można zaimportować, jesteś **proszony o hasło**, gdy jest
potrzebne, a hasło jest używane tylko do odszyfrowania, nigdy nie jest przechowywane w linii poleceń.

## 10. SSAID (ANDROID_ID urządzenia)

SSAID to per-aplikacyjny `ANDROID_ID`, identyfikator na poziomie urządzenia, który niektóre aplikacje odczytują.
VDBackup potrafi go skopiować i przywrócić, ale to najwrażliwsza rzecz, jakiej
dotyka, więc jest obsługiwana z dodatkową ostrożnością:

- **Jest OPCJONALNE i domyślnie WYŁĄCZONE.** VDBackup **nigdy** nie przechwyci ani nie przywróci
  SSAID, chyba że włączysz to jawnie dla tego zadania. WebUI pokazuje wyraźnie
  oznaczone, podświetlone powiadomienie "Optional" wszędzie, gdzie pojawia się SSAID (backup i
  restore), i pozostaje wyłączone, dopóki się nie zapiszesz.
- **Stosuje się dopiero po restarcie przy przywracaniu.** Dostawca ustawień Androida cachuje
  te wartości, więc przywrócone SSAID zaczyna działać dopiero po ponownym uruchomieniu urządzenia.
  Uruchom urządzenie ponownie przed otwarciem przywróconej aplikacji: otwarta wcześniej zarejestruje się z nowym ID.
- **Poprzednia wartość jest zawsze najpierw kopiowana.** Przed nadpisaniem jakiegokolwiek SSAID
  VDBackup kopiuje żywy `settings_ssaid.xml` bajt w bajt do kopii ze znacznikiem czasu
  (która nigdy nie jest automatycznie usuwana). Jeśli tej kopii bezpieczeństwa nie można wykonać, nadpisanie
  się nie dzieje. Aby cofnąć, przywróć ten zapisany plik i zrestartuj.

**Zalecenie:** zostaw SSAID wyłączone, chyba że konkretnie wiesz, że go potrzebujesz (
na przykład konkretna aplikacja, która kluczuje się do ID urządzenia i którą migrujesz
celowo). Dla zwykłych kopii aplikacji i danych go nie potrzebujesz.

## 11. Przenośność: otwieranie kopii na PC

Twoje kopie **nie są zamknięte w tym module** i **nigdy nie są związane ze sprzętem**.
Wszystko używa standardowych formatów, więc możesz otworzyć kopię na Windows, macOS lub Linux
bez zainstalowanego VDBackup.

Folder kopii Pełnej zawiera `manifest.json` (źródło prawdy opisujące każdy plik, wersję aplikacji i
oryginalnego właściciela/kontekst), APK jako `*.apk.zst`, oraz archiwa danych jako
`<item>.tar.zst` (lub `.tar.gz`, `.tar.lz4` albo zwykły `.tar` bez kompresji), opcjonalnie z
końcowym `.age`, gdy zaszyfrowane.

Jak otworzyć jedną na PC, w skrócie:

- **Odszyfruj** (tylko jeśli plik kończy się na `.age`) standardowym narzędziem `age` i swoim
  hasłem.
- **Zdekompresuj i rozpakuj**: `.tar.zst` za pomocą `zstd`, następnie `tar`, `.tar.gz` za pomocą
  `tar` bezpośrednio, `.tar.lz4` narzędziem `lz4` (`lz4 -d`), następnie `tar`. APK to po prostu
  skompresowane zstd APK, więc dekompresja `base.apk.zst` daje ci normalne instalowalne
  `base.apk`.
- Kopie **Różnicowe** potrzebują kopii Pełnej, z której powstały, wskazanej w `base` wewnątrz
  `manifest.json`. Najpierw rozpakuj Pełną, a na nią różnicową, obie za pomocą GNU tar i
  `--listed-incremental=/dev/null`. Bez tej opcji wracają pliki usunięte od czasu Pełnej.
- Kopie z **Telegrama** pobierają się jako jeden `<package>__<date>_<version>.vdb.tar`. Rozpakuj
  go za pomocą `tar`, a otrzymasz zwykły folder kopii.
- Repozytoria **Migawka** otwierają się standardowym narzędziem `restic` i hasłem repozytorium.

Każda zaszyfrowana kopia jest dostarczana z notatką **RECOVERY** zawierającą dokładne
polecenia copy-paste dla Windows, macOS i Linux. Zobacz
[`../module/etc/RECOVERY.md`](RECOVERY.md) dla pełnego zestawu krok po kroku.

Zauważ, że konteksty SELinux, uid/gid i tryby są przechowywane wewnątrz tar i są
poprawnie ponownie zastosowane tylko wtedy, gdy przywracasz na Androidzie, na PC nadal dostajesz wszystkie swoje pliki,
tylko bez egzekwowania własności specyficznej dla Androida.

## 12. Sterowanie VDBackup z asystenta AI

VDBackup jest zbudowany tak, by być przyjaznym asystentom i agentom AI, nie tylko ludziom. WebUI
jest tylko jednym klientem małego API JSON, agent może administrować **każdą** akcją
modułu bezgłowo przez to samo API (każde polecenie zwraca pojedynczy obiekt
JSON, długie operacje działają odłączone i odpytujesz ich postęp, i obowiązują te same bariery
bezpieczeństwa, SSAID pozostaje opt-in, akcje modyfikujące pozostają potwierdzone i audytowane).

Jeśli chcesz, by asystent uruchamiał twoje kopie i przywracania za ciebie, wskaż mu
[`AI-AGENTS.md`](AI-AGENTS.md), który dokumentuje pełną powierzchnię sterowania: kontrakt
poleceń, każdy czasownik z jego argumentami i wartością zwracaną, oraz reguły bezpieczeństwa, których
agent musi przestrzegać.

## 13. Rozwiązywanie problemów i FAQ

**Gdzie są logi?** Pod katalogiem stanu modułu,
`/data/adb/vdbackup/logs/`. Żywy postęp działającej operacji jest w
`progress-<opid>.json`, a **ścieżka audytu** akcji modyfikujących (restore, delete,
import, zmiany SSAID) jest w `audit.jsonl`.

**Kopia/przywracanie wydaje się zacięte lub zamknąłem WebUI.** Operacje działają odłączone, więc
zamknięcie WebUI ich nie zatrzymuje. Otwórz WebUI ponownie, a podłączy się do dowolnej
działającej operacji i pokaże bieżący postęp.

**Dostałem komunikat `ERR_...`.** Błędy są zgłaszane z czytelnym kodem. Kilka częstych:
- `ERR_VERIFY`, zapisane archiwum nie zgadzało się ze swoim hashem w manifeście (weryfikacja
  wychwyciła złą kopię). Uruchom kopię ponownie.
- `ERR_RESTORE_TEST`, restore-test się nie powiódł, kopia nie rozpakowała/zweryfikowała się
  czysto, a twoja żywa aplikacja pozostała nietknięta.
- `ERR_UNSAFE_ARCHIVE`, archiwum zostało odrzucone, ponieważ próbowało zapisać poza swoim
  katalogiem docelowym (ścieżki bezwzględne lub z `..`). To chroni cię przed zmanipulowaną kopią.
  Nic nie zostało zapisane.
- `ERR_QUOTA`, zdalny cel w chmurze nie miał dość wolnego miejsca na wysyłkę kopii Pełnej, kopia została
  zatrzymana, zanim cokolwiek wysłano.
- `ERR_CRYPTO_PASS`, szyfrowanie jest włączone, ale nie podano ani nie zapisano hasła, albo podane
  jest błędne.
- `ERR_DEST_AUTH`, cel odmówił logowania. W przypadku karty SD lub dysku USB sprawdź, czy są
  włożone.
- `ERR_DEST_UNREACH` lub `ERR_DEST_TIMEOUT`, nie udało się połączyć z celem albo zbyt długo nie
  odpowiadał. Sprawdź sieć i adres.
- `ERR_DEST_DENIED` lub `ERR_DEST_PATH`, logowanie działa, ale tego folderu nie można użyć: brak
  uprawnień albo folder nie istnieje.
- `ERR_RESTORE_SPACE`, brakuje wolnego miejsca, aby przywrócić kopię. Jest to sprawdzane na
  początku, więc nic nie zostało zmienione.
- `ERR_NO_ITEMS`, kopia nie zawiera żadnego z wybranych przez ciebie elementów.
- `ERR_MIRROR_ENC`, Kopii lustrzanej nie można zaszyfrować. Aby mieć zaszyfrowaną kopię, użyj trybu
  Pełna lub Migawka.
- `ERR_DEST_EXISTS` lub `ERR_REMOTE_EXISTS`, ta nazwa jest już używana przez inny cel lub zdalny
  zasób.
- `WARN_SNAPSHOT_PARTIAL`, migawka została zapisana bez niektórych plików, których nie udało się
  odczytać.
- `ERR_CANCELLED`, operacja została przez ciebie anulowana.
- `ERR_WORKER_DIED`, operacja zatrzymała się przed ukończeniem, często dlatego, że urządzeniu
  zabrakło pamięci. Uruchom ją ponownie.

**Mój zdalny cel zawodzi.** Użyj **testu** celu w zakładce Cele,
by zwalidować poświadczenia i łączność. Pamiętaj, że tylko cele chmurowe potrzebują
sieci, lokalna kopia/przywracanie jest w pełni offline.

**Czy coś z tego dzwoni do domu lub pobiera w czasie działania?** Nikomu nie zgłasza niczego o
tobie ani o twoich kopiach. Poza celami chmurowymi, które skonfigurujesz, używa sieci do dwóch
rzeczy. Sprawdza aktualizacje modułu i je instaluje, a automatyczną instalację można wyłączyć w
zakładce **Aktualizacje**. Tylko w edycji **lite** pobiera jednorazowo `rclone` i `restic`, za
twoją zgodą.

**Czy moja kopia przywróci się na innym telefonie?** Tak, kopie są przenośne i nie są
związane ze sprzętem urządzenia. (SSAID to jedyny wyjątek specyficzny dla urządzenia, i jest opt-in
oraz stosowany po restarcie, zobacz [sekcja 10](#10-ssaid-android_id-urządzenia).)

**Moja zaszyfrowana kopia się nie otworzy, hasło przepadło.** Nie ma tylnej furtki
do odzyskiwania z założenia, hasło jest tym, co chroni kopię. Trzymaj je w bezpiecznym miejscu.

## 14. Odinstalowanie

Odinstaluj VDBackup jak każdy inny moduł z menedżera KernelSU / APatch / Magisk. Odinstalowanie **zachowuje twoją konfigurację** i usuwa tylko stan przejściowy, więc późniejsza ponowna instalacja przejmuje twoją konfigurację, miejsca docelowe i harmonogramy. Zachowuje twoje kopie w `/sdcard/VDBackup` (standardowe formaty, otwieralne na PC bez modułu), twoją konfigurację w `/data/adb/vdbackup` oraz zapisane poświadczenia, rclone.conf i klucz age w szyfrowanym poświadczeniami `/data/misc_ce/0/vdbackup` (zablokowane do pierwszego odblokowania). Aby usunąć też którekolwiek z nich, usuń ten katalog ręcznie po odinstalowaniu.

<!-- doc-footer -->

---

> _Ta dokumentacja została wygenerowana za pomocą Claude (Anthropic) i jest utrzymywana przez VD171. Poprawki i ulepszenia są mile widziane, zobacz [CONTRIBUTING.md](CONTRIBUTING.md)._
