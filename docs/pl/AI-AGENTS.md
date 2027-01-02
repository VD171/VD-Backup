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

> **Languages:** [English](../AI-AGENTS.md) · [العربية](../ar/AI-AGENTS.md) · [Čeština](../cs/AI-AGENTS.md) · [Deutsch](../de/AI-AGENTS.md) · [Español](../es/AI-AGENTS.md) · [فارسی](../fa/AI-AGENTS.md) · [Français](../fr/AI-AGENTS.md) · [हिन्दी](../hi/AI-AGENTS.md) · [Bahasa Indonesia](../id/AI-AGENTS.md) · [Italiano](../it/AI-AGENTS.md) · [日本語](../ja/AI-AGENTS.md) · [한국어](../ko/AI-AGENTS.md) · [Nederlands](../nl/AI-AGENTS.md) · Polski · [Português](../pt/AI-AGENTS.md) · [Русский](../ru/AI-AGENTS.md) · [Svenska](../sv/AI-AGENTS.md) · [ไทย](../th/AI-AGENTS.md) · [Türkçe](../tr/AI-AGENTS.md) · [Українська](../uk/AI-AGENTS.md) · [Tiếng Việt](../vi/AI-AGENTS.md) · [中文](../zh/AI-AGENTS.md)

---

# Sterowanie VDBackup z agenta AI

VDBackup jest zbudowany tak, aby asystent lub agent AI mógł administrować **każdą** treścią i
akcją modułu bezgłowo, tak samo jak robi to człowiek przez WebUI. WebUI jest tylko jednym
klientem małego API JSON, twój agent jest kolejnym. Używaj API,
nie scrapuj WebUI.

## Kontrakt

Wszystko przechodzi przez jeden punkt wejścia, uruchamiany jako root na urządzeniu:

```
sh /data/adb/modules/vdbackup/scripts/helper.sh <verb> <base64(JSON-args)>
```

- Argumenty to pojedynczy obiekt JSON, **zakodowany w base64**, przekazany jako jeden token argv.
- Polecenie wypisuje **jeden obiekt JSON** na stdout: `{"ok":true,...}` lub
  `{"ok":false,"code":"ERR_...","message":"..."}`. Parsuj to, nigdy nie scrapuj tekstu.
- Długie operacje (`backup`, `restore`, `import` i każdy inny czasownik, który według tabeli
  poniżej zwraca `{ok,opid}`) odpowiadają `{"ok":true,"opid":"..."}` natychmiast i działają
  **odłączone** (przeżywają zamknięcie wywołującego/WebUI). Odpytuj ich postęp, nie są zakończone,
  gdy wywołanie powraca.
- `progress` i `cancel` biorą **base64 surowego łańcucha opid**, nie obiekt JSON.
- Zakończone przywracanie może nieść niekrytyczne `warn` obok `ok:true`: `WARN_KEYSTORE_SECRETS`
  (nie udało się odtworzyć któregoś klucza KeyStore lub konta aplikacji, użytkownik może musieć
  zalogować się ponownie) lub `WARN_KEYSTORE_BACKEND_CHANGED` (backend KeyStore/KeyMint zmienił
  się od czasu kopii, więc te sekrety są na pewno utracone). Pokaż to, nie traktuj jako błędu.
  `WARN_ACCESS_NOT_RESTORED` oznacza, że aplikacja wróciła, ale Android odmówił przywrócenia jej dostępu do powiadomień lub ułatwień dostępu, więc użytkownik musi włączyć go ponownie.
- Każda operacja kończy się wynikiem. Anulowana kończy się z `done:true`, `ok:false` i
  `ERR_CANCELLED`, a taka, której worker zginął (na przykład zabity przez system), kończy się z
  `ERR_WORKER_DIED`.

Mały pomocnik dla twojego shella:

```sh
b64() { printf '%s' "$1" | base64 -w0; }
H=/data/adb/modules/vdbackup/scripts/helper.sh
sh "$H" backup "$(b64 '{"package":"com.example.app","mode":"full"}')"
```

Aby sterować tym z komputera roboczego, uruchom to przez swój zwykły kanał root do urządzenia
(adb shell jako root, lub konfiguracja SSH-to-root). Moduł dostarcza dołączone binaria, więc
po instalacji nie potrzebuje **żadnego internetu** dla lokalnej kopii/przywracania, tylko cele
chmurowe (`rclone`/`restic`/ssh) komunikują się z siecią.

## Czasowniki

| Czasownik | Args (JSON) | Zwraca |
|------|-------------|---------|
| `ping` | `{}` | `{ok,version,abi,crypto_ok}` (`crypto_ok` = narzędzia potrzebne do szyfrowania hasłem są obecne) |
| `overview` | `{user?}` | `{ok:true,apps,instances,path_backups,jobs,backups_size,free,total}` liczby (rozmiary w bajtach): aplikacje z kopiami, łączna liczba instancji kopii, samodzielne kopie ścieżek, zaplanowane zadania, łączny rozmiar kopii oraz wolne/całkowite systemu plików kopii. Nieodłączona, zwraca natychmiast, używana przez przegląd startowy WebUI. |
| `config-get` | `{}` | surowy obiekt konfiguracji, bez opakowania `ok` (`{}`, gdy nic jeszcze nie zapisano) |
| `config-set` | obiekt konfiguracji lub tylko klucze do zmiany | `{ok,saved}` scala z zapisaną konfiguracją, więc pominięte klucze są zachowywane. Listy oraz mapy per-aplikacja `app_items`, `app_tags` i `app_note` są zastępowane w całości, więc wysyłaj je kompletne: pominięty wpis zostaje usunięty |
| `keygen` | `{}` | `{ok,created,public}` lub `{ok,exists,public}` tworzy parę kluczy `age` urządzenia, która jedynie pieczętuje listowanie zaszyfrowanych kopii na urządzeniu. Same kopie są szyfrowane hasłem, a para kluczy powstaje sama, gdy jest po raz pierwszy potrzebna |
| `list-apps` | `{user?}` | `{ok,source,apps:[{package,label,system,versionCode}]}`. Gdy pomocnik frameworka jest niedostępny (`source:"shell"`), każdy wpis to tylko `{package,base}` |
| `installed-packages` | `{}` | `{ok,packages}` nazwy pakietów zainstalowanych u dowolnego użytkownika Androida, w jednym szybkim wywołaniu. Jeśli którejś listy nie da się odczytać, całe wywołanie kończy się błędem |
| `icon` | `{package,user?,vc?}` | `{ok,package,icon}` (base64 PNG, cachowane per package+`vc`) |
| `backup` | zobacz poniżej | `{ok,opid}` (odłączone) |
| `restore` | zobacz niżej | `{ok,opid}` (odłączone) |
| `import` | `{from,ref,password,salt,user}` | `{ok,opid}` (odłączone) |
| `import-scan` | `{from,path}` | `{ok,from,backups:[...]}` |
| `progress` | base64(opid) | żywy `progress-<opid>.json` |
| `cancel` | base64(opid) | `{ok,cancelled}` |
| `list-ops` | `{}` | `{ok,ops:[...]}` (ponowne podłączenie po przywróceniu połączenia) |
| `icons` | `{user?,items:[{package,vc}]}` | `{ok,icons:{<package>:<b64>}}` wsadowy `icon`, pakiety bez ikony są pomijane |
| `list-backups` | `{package?,user?}` | `{ok,backups:[{ref,package,label,versionName,versionCode,created_at,mode,note,tags,pinned,encrypted,locked,items}]}` (`encrypted` = metadane są zapieczętowane, `locked` = zaszyfrowana i to urządzenie nie może odczytać nawet skrawka listowania, np. kopia z innego urządzenia, nadal przywraca się z hasłem). Wpis Mirror niesie też `dest`. `keystore_secrets` i `keystore_backend` mówią, czy aplikacja trzyma sekrety KeyStore i na jakim backendzie |
| `backup-index` | `{user?}` | `{ok,index:{<package>:<versionCode>}}` szybka mapa najnowszego versionCode-na-pakiet dla plakietki i filtra karty Aplikacje, bez kosztu pełnego `list-backups`, kopia lustrzana (brak versionCode w nazwie jej katalogu) mapuje się na `0`, co UI traktuje jako posiadające kopię, nigdy jako nieaktualną wersję |
| `note-set` | `{ref,note?,tags?}` | `{ok}` ustawia lub kasuje własną nazwę kopii zapasowej (`note`) i swobodne `tags`, przechowywane w pliku towarzyszącym, który podróżuje z kopią, przeszukiwalne z `list-backups`. `ref` musi znajdować się w magazynie wewnętrznym lub w skonfigurowanym celu lokalnym |
| `pin-set` | `{ref,pinned}` | `{ok,pinned}` przypina lub odpina kopię, tak aby retencja (`prune`) nigdy jej nie usunęła, znacznik `.pinned` w katalogu kopii, który podróżuje z nią przy eksporcie/imporcie, te same reguły `ref` co `note-set` |
| `list-users` | `{}` | `{ok,users:[{id,name}]}` użytkownicy Androida na urządzeniu (wielu użytkowników). |
| `list-dirs` | `{path, files?}` | `{ok,path,parent,dirs:[...],files?:[...]}` podkatalogi ścieżki (wybór pliku/folderu), przekaż `files:true`, aby wylistować także pliki, dla wejść wybierających plik. |
| `make-dir` | `{path, name}` | `{ok,path}` tworzy podfolder w ścieżce magazynu (akcja Nowy folder w wyborze), ograniczony do magazynu, odrzuca nazwę zawierającą ukośnik. |
| `path-list` | `{user?}` | `{ok,backups:[{ref,source,created_at,encryption,compression,encrypted,locked}]}` samodzielne kopie folderów/plików. |
| `provenance` | `{}` | manifest audytu dołączonych plików binarnych (`PROVENANCE.json`). |
| `backup-info` | `{ref,password?}` | `{ok,...}` pełne szczegóły jednej kopii (wersja, źródło instalacji, stan, data, tryb, rozmiar, elementy, liczby uprawnień, urządzenie, `keystore_secrets`, `keystore_backend`). Dla zaszyfrowanej kopii zwraca `encrypted:true`, `unlocked:false` i tylko pola na poziomie skrawka. Przekaż hasło jako `password`, aby odczytać zapieczętowane szczegóły bez przywracania (`unlocked:true` lub `ERR_CRYPTO_PASS`, gdy jest błędne). `keystore_secrets` = aplikacja trzyma sekrety za kluczem Android KeyStore, którego żadna kopia nie może przenieść, `keystore_backend` = podpis backendu KeyStore/KeyMint w chwili wykonania kopii |
| `keystore-info` | `{}` | `{ok,backend}` podpis aktywnego backendu KeyStore/KeyMint (np. `teesim:77+trickystore`, lub `stock`). Zmiana backendu unieważnia każdy klucz utworzony pod starym, więc aplikacje z sekretami opartymi na KeyStore (logowania) zostają wylogowane, użyj tego, aby pokazać użytkownikowi, od czego zależą te sekrety. |
| `backup-icon` | `{ref}` | `{ok,icon}` PNG base64 z manifestu (działa, gdy aplikacja jest odinstalowana) |
| `backup-icons` | `{refs:[...]}` | `{ok,icons:{<ref>:<b64 or "">}}` wsadowe `backup-icon`, `""` = brak ikony, nieznane refs pominięte |
| `delete-backup` | `{ref,force?}` | `{ok,deleted}` (ref musi być pod katalogiem kopii). Odmawia z `ERR_BASE_IN_USE`, gdy opierają się na niej kopie różnicowe, `force:true` usuwa ją mimo to. |
| `prune` | `{package,user?,keep}` | `{ok,pruned:[...]}` zachowuje N najnowszych kopii pakietu. Działa tylko na magazynie wewnętrznym: kopie trzymane w innym celu lokalnym lub zdalnym nigdy nie są przycinane. Kopie przypięte oraz Full, której nadal potrzebuje Differential, są zawsze zachowywane |
| `integrity-sweep` | `{user?}` | `{ok,opid}` (odłączone) ponownie sprawdza każdą przechowywaną kopię aplikacji Full i Differential oraz kopie specjalne, folderów, /data/adb i sejfu KeyStore, w magazynie wewnętrznym i w celach lokalnych. Archiwa kopii jawnej są ponownie haszowane względem sum kontrolnych zapisanych w chwili zapisu, a jej APK, które nie mają zapisanej sumy kontrolnej, są sprawdzane pod kątem uszkodzeń. Zaszyfrowana (bez hasła) jest sprawdzana pod kątem pustych plików oraz brakujących archiwów danych, gdy powstała na tym urządzeniu. Kopie lustrzane nie są objęte. Tylko do odczytu, zawsze kończy się ok, podsumowanie trafia do `sweep_result.json`, odczytaj je przez `sweep-result` |
| `sweep-result` | `{}` | `{ok,result}` podsumowanie ostatniego przeglądu integralności (`{checked,ok,failed:[{package,backup,problem}]}`), lub `result:null`, jeśli żaden nie był uruchomiony |
| `log-read` | `{limit?}` | `{ok,entries:[...]}` dziennik audytu, od najnowszych |
| `log-export` | `{user?}` | `{ok:true,path}` (bezwzględna ścieżka zapisanego pliku `.txt` w katalogu kopii zapasowych) lub `{ok:false,code:"ERR_LOG_EXPORT"}`. Zapisuje nagłówek kompilacji/urządzenia, ostatnie 200 wpisów aktywności oraz najnowsze logi operacji i migawki postępu do jednego widocznego dla użytkownika pliku tekstowego na potrzeby zgłoszenia błędu. Nazwy aplikacji, cele i ścieżki są zamaskowane. Nieodłączona, zwraca natychmiast. |
| `log-clear` | `{}` | `{ok,cleared}` czyści dziennik aktywności (`audit.jsonl`), zachowując pojedynczy wpis, który odnotowuje czyszczenie i kiedy nastąpiło, tak aby samo czyszczenie było audytowalne |
| `special-categories` | `{user?}` | `{ok,categories:[{id,available}]}` (messages/rcs/contacts/wifi/bluetooth/calendar/wallpaper/dns/system_settings, ostatnia dodatkowo oznaczona `opt_in`) |
| `special-backup` | `{categories,compression?,encrypt_data?,password?,portable?,system_settings?,dest?,user?}` | `{ok,opid}` kopia ogólnosystemowa (odłączone). `dest` może być celem lokalnym, takim jak karta SD, cel chmurowy jest odrzucany z `ERR_DEST_INCOMPAT`, a niezamontowany wolumin wymienny z `ERR_DEST_AUTH`. Kategoria `system_settings` wymaga też `system_settings:true`, patrz poniżej |
| `special-restore` | `{ref,confirm:true,categories?,password?,system_settings?,user?}` | `{ok,opid}` (wymaga restartu, `confirm` to zabezpiecza). Przywraca użytkownikowi, dla którego wykonano kopię, `user` jest używane tylko wtedy, gdy kopia go nie zapisała |
| `special-list` | `{user?,dest?}` | `{ok,backups:[{ref,created_at,categories,encrypted,locked}]}` magazyn wewnętrzny lub cel lokalny wskazany w `dest` |
| `special-import` | `{ref,categories?,password?,user?}` | `{ok,opid}` (odłączone) międzyurządzeniowe SCALANIE plików towarzyszących `sms`/`calls`/`calendar` kopii specjalnej (wewnętrznej lub w celu lokalnym) z bieżącymi providerami przez `content insert`, addytywne, więc może zduplikować wiersze. Wiersz, którego tekst zawiera złamanie linii lub którego odmówi provider, jest pomijany i liczony. `contacts` wnosi tylko rejestr połączeń, wpisy kontaktów i `rcs` są nieobsługiwane i zgłaszane jako takie, podsumowanie per-kategoria trafia do `import_result.json`, odczytaj je przez `import-result` |
| `import-result` | `{}` | `{ok,result}` podsumowanie ostatniego międzyurządzeniowego importu specjalnego (`{imported:[{category,status,count,skipped}]}`, `status` to `imported`, `locked`, `unsupported` lub `no_calendar`) albo `result:null`, jeśli żaden nie był uruchomiony |
| `path-backup` | `{path,compression?,encrypt_data?,password?,dest?,user?}` | `{ok,opid}` tworzy kopię dowolnej ścieżki bezwzględnej jako `tar.zst`+`manifest.json` pod `.paths/` (odłączone). Jest szyfrowana, gdy `encrypt_data` ma wartość true lub przesłano `password` |
| `path-restore` | `{ref,confirm:true,password?}` | `{ok,opid}` przywraca kopię ścieżki do jej oryginalnej lokalizacji (`confirm` to zabezpiecza, odłączone) |
| `adb-list` | `{path?}` | `{ok,path,entries:[{name,type,size,has_children}]}` jeden leniwy poziom drzewa /data/adb (domyślnie `/data/adb`), dla selektora. |
| `adb-du` | `{path}` | `{ok,path,size}` rekurencyjny rozmiar w bajtach jednego poddrzewa /data/adb, na żądanie. |
| `adb-backup` | `{paths?,exclude?,compression?,encrypt_data?,password?,dest?}` | `{ok,opid}` tworzy kopię /data/adb, całość (pomiń `paths`) lub wybrane pod-ścieżki, z wiernością SELinux/właściciela per-plik, pod `.adb/` (odłączone) |
| `adb-restore` | `{ref,paths?,confirm:true,password?}` | `{ok,opid}` przywraca kopię /data/adb NA żywe drzewo, całość lub wybrane pod-ścieżki, zachowując kontekst każdego pliku (nigdy zbiorczy chcon), `confirm` to zabezpiecza (odłączone) |
| `adb-backups` | `{}` | `{ok,backups:[{ref,created_at,mode,paths,encryption,encrypted,locked}]}` kopie systemu plików /data/adb. |
| `adb-index` | `{ref,password?}` | `{ok,lines:[...]}` zapisany szczegółowy wykaz plików kopii, dla selektora drzewa przywracania. Zaszyfrowana kopia pieczętuje także tę listę, więc wymaga `password`. |
| `keystore-backup` | `{password}` | `{ok,opid}` robi migawkę KeyStore urządzenia (`/data/misc/keystore`) + kryptografii aktywnego backendu KeyMint jako jednej całości, ZAWSZE szyfrowane hasłem (surowy materiał klucza), pod `.keystore/` (odłączone). Materiał odzyskiwania urządzenia, aby loginy aplikacji powiązane z KeyStore przetrwały wyczyszczenie. |
| `keystore-restore` | `{ref,confirm:true,password}` | `{ok,opid}` przywraca sejf. Odmawia z `ERR_KS_BACKEND_MISMATCH`, jeśli backend się zmienił (klucze by się nie odszyfrowały), robi migawkę bieżącego keystore dla rollbacku i stosuje zamianę przy NASTĘPNYM rozruchu (post-fs-data, zanim keystore2 otworzy db). Kończy się `WARN_KS_REBOOT`. Przy innej blokadzie ekranu lub instalacji wracają tylko klucze zainstalowanych aplikacji, na żywo, i kończy się `WARN_KS_APPS` albo `ERR_KS_OTHER_LOCK`, gdy sejf nie potrafi rozróżnić aplikacji. `confirm` to zabezpiecza (odłączone). |
| `keystore-backups` | `{}` | `{ok,backend,backups:[{ref,created_at,keystore_backend,sha256}]}` lokalne kopie sejfu + backend działający teraz. |
| `keystore-safeguard` | `{}` | `{ok,saved\|skipped}` tworzy proaktywną, lokalną, tylko-root, keep-last-N znaną-dobrą migawkę keystore (+ kryptografia backendu), deduplikowaną po sha. Uruchamiana przy rozruchu przez `service.sh`, wyłączana przez config `keystore_safeguard=false`, głębokość przez `keystore_safeguard_keep` (domyślnie 3). |
| `keystore-safeguards` | `{}` | `{ok,backend,safeguards:[{ref,ts,backend,size}]}` proaktywne kopie zabezpieczające (od najnowszej). |
| `keystore-safeguard-restore` | `{ref,confirm:true}` | `{ok,opid}` przywraca kopię zabezpieczającą (ta sama bramka backendu + rollback + zastosowanie-przy-rozruchu co `keystore-restore`). Kończy się `WARN_KS_REBOOT` (odłączone). |
| `keystore-app-check` | `{package,user?}` | `{ok,keystore}` kontrola wstępna tylko do odczytu: czy zainstalowana aplikacja przechowuje sekrety oparte na KeyStore (znacznik `shared_prefs` lub klucz `keystore2` dla jej uid), aby okno dialogowe kopii mogło ostrzec przed kopią, a nie tylko w szczegółach kopii po jej wykonaniu. |
| `sysmount-status` | `{}` | `{ok,nomount,nm,ksu,live_capable,metamodule}` (`metamodule` = aktywny metamoduł montowania, puste, gdy żadnego nie znaleziono) |
| `sysmount-add` / `sysmount-del` / `sysmount-list` | `{package,priv?,force?}` | montuje zainstalowaną aplikację jako systemową (podmoduł systemless, na żywo przez NoMount, inaczej przy następnym rozruchu), `priv:true` serwuje ją z `/system/priv-app` i automatycznie zapisuje jej listę dozwolonych privapp-permissions. `sysmount-add` zwraca `{ok,package,location,live,reboot_needed,install_source,install_source_opid,privapp_perms,hide_hint}`, a także czyści zapisane źródło instalacji aplikacji. Zwraca `ERR_SYSMOUNT_BUSY`, gdy trwa inna zmiana montowania, oraz `ERR_ALREADY_MOUNTED` (z `by` i `sub`), gdy pakiet jest już zamontowany we współdzielonym kontenerze, przekaż `force:true`, aby go zastąpić. `sysmount-del` usuwa jeden montaż, a gdy był ostatni, pusty kontener montowania sam się niszczy (`container_removed:true`) (`sysmount-list`: `{ok,mounts:[{package,sub}]}`) |
| `sysmount-verify` | `{package?}` | `{ok,verifies:[{package,sub,ctx_ok,mounted_system,reboot_pending,healthy}]}` kondycja każdego montażu (wszystkich lub jednego): `ctx_ok` to etykieta SELinux `system_file`, której potrzebuje PMS, `mounted_system` to czy PMS już serwuje go z `/system`, `reboot_pending` to oczekiwanie na restart. Źródło instalacji (sygnał zdradzający) sprawdza `install-source-status` |
| `sysmount-gc` | `{}` | `{ok,container_removed}` samonaprawa: usuwa kontener montażu, jeśli nie pozostał żaden montaż (np. użytkownik ręcznie usunął zamontowane aplikacje). Uruchamia się przy rozruchu i można go wywołać z UI |
| `hma-status` | `{packages:[...]}` | `{ok,hma_installed,config,results:[{package,hidden}]}` tylko do odczytu: czy podane pakiety są skonfigurowane tak, aby były ukryte w HMA-OSS? Pakiet jest `hidden`, jeśli znajduje się w `appList` szablonu czarnej listy lub w dowolnym `extraAppList` per-cel bieżącej konfiguracji. Nigdy nie zmienia HMA-OSS (ukrywanie pozostaje zadaniem użytkownika), służy do weryfikowania i przypominania, nie do działania |
| `sysmount-migrate` | `{}` | `{ok,migrated}` jednorazowo, idempotentnie: przenosi montaże ze starego modułu per-narzędzie do współdzielonego modułu floty `vdsysmount` (oba moduły VD montują tutaj). Przejścia NoMount dzieją się na żywo, nakładkowy metamoduł przejmuje przy następnym restarcie (stary moduł jest oznaczany do usunięcia). Uruchamia się przy rozruchu |
| `sysmount-apk` | `{apk,splits?,priv?,package?,force?}` | montuje sideloadowany plik APK bezpośrednio jako aplikację systemową bez wcześniejszego instalowania go (`splits` to tablica ścieżek split-APK montowanych obok bazowego, `force:true` zastępuje istniejący montaż, w przeciwnym razie zwraca `ERR_ALREADY_MOUNTED` z `by` i `sub`) (bez pm-install, bez wpisu w /data), świeży montaż nie zapisuje żadnego źródła instalacji, więc wygląda jak wbudowany, `priv:true` serwuje go z `/system/priv-app`, ale NIE generuje automatycznie listy dozwolonych privapp-permissions (pakiet nie jest najpierw instalowany), folder montażu jest nazywany według `package`, jeśli podano, w przeciwnym razie według basename APK. Zwraca `{ok,folder,location,live,reboot_needed,privapp_autogen,hide_hint}`, `hide_hint` prosi UI, aby zasugerować ukrycie nowej aplikacji systemowej za pomocą HMA-OSS, a jej ścieżki montażu za pomocą SUSFS |
| `install-source-status` | `{package}` | `{ok,installer,initiating,originating,package_source,system,system_mounted,is_tell}` bieżące źródło instalacji aplikacji oraz czy jest sygnałem zdradzającym (aplikacja systemowa wciąż nosząca instalatora ze sklepu), tylko do odczytu, takie samo dla każdego użytkownika |
| `install-source` | `{package,mode:"clear"\|"store",installer?}` | `{ok,opid}` ustawia lub czyści zapisane źródło instalacji zainstalowanej aplikacji (detached). `clear` sprawia, że wygląda jak aplikacja systemowa, `store` ustawia instalatora i pakiet inicjujący na Sklep Play. Baza pakietów jest najpierw archiwizowana, stosuje się po restarcie |
| `verifier-health` | `{}` | `{ok,package_verifier_enable,user_consent,adb_installs,is_tell}` raport tylko do odczytu ustawień weryfikatora z czasu instalacji, `is_tell` jest prawdą, gdy stary przełącznik `package_verifier_enable` jest obecny i nie wynosi `1` (sygnał zdradzający wierności, który mogła zostawić starsza kompilacja), możliwy do wyczyszczenia do stanu stock-absent |
| `verifier-clean` | `{}` | `{ok,cleaned}` tylko uruchamiane przez użytkownika (nigdy automatycznie): usuwa szczątkowe stare ustawienie `package_verifier_enable`, aby wróciło do stock-absent, nowoczesne przełączniki pozostają nietknięte |
| `companion-status` / `companion-install` | `{}` | status aplikacji towarzyszącej Dysku Google `{ok,installed,bundled,versionCode}` / instalacja na żądanie `{ok,installed,hma}` |
| `telegram-check` | `{}` | `{ok,is_auth}` stan sesji Telegrama, a po zalogowaniu także konto i kanał. `is_auth:true` oznacza zalogowanie, samo `ok:true` nie |
| `telegram-send-code` / `telegram-sign-in` | `{phone}` / `{phone,code,password?}` | logowanie do Telegrama, `sign-in` zwraca `2FA_REQUIRED`, gdy konto ma 2FA i brakuje `password` |
| `telegram-logout` | `{}` | `{ok,loggedout}`, kończy sesję Telegrama |
| `telegram-list` | `{}` | `{ok,backups:[{message_id,name,size,date}]}`, kopie przechowywane w kanale Telegrama (nazwy to `<pkg>__<ts>_<vc>.vdb.tar`) |
| `telegram-pull` | `{message_id,name,user?}` | `{ok,opid}` pobiera kopię z Telegrama do pamięci lokalnej (odłączone), potem przywraca się ją normalnym przepływem `restore` |
| `telegram-delete` | `{message_id}` | `{ok,deleted:[...]}` usuwa kopię z kanału Telegram wg `message_id` (wsadowo: po przecinku) |
| `rclone-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,rref,package,tsvc,kind?,name?}]}`, kopie Full przechowywane tylko zdalnie w celu rclone (`dest` to id celu, `rref` to `<pkg>/<ts_vc>`). Znajdujący się tam Mirror ma `mode:"mirror"`, swojego `user` i pakiet jako `rref`. Cel bez żadnych kopii zwraca pustą listę, a taki, który zawodzi, zwraca `ERR_DEST_UNREACH`, `ERR_DEST_TIMEOUT`, `ERR_DEST_AUTH` (odmowa logowania), `ERR_DEST_DENIED` lub `ERR_DEST_PATH`. `timeout` podaje się w sekundach (domyślnie 30) |
| `rclone-pull` | `{dest,rref,user?}` | `{ok,opid}` pobiera kopię rclone przechowywaną tylko zdalnie do pamięci lokalnej (odłączone), potem przywraca się ją normalnym przepływem `restore` |
| `rclone-delete` | `{dest,rref}` | `{ok,deleted}` usuwa jedną kopię ze zdalnego rclone, `rref` musi być dokładnie `<pkg>/<ts_vc>`. Aby usunąć Mirror, wyślij `{dest,rref:"<pkg>",mode:"mirror",user?}` |
| `snapshot-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,snapshot,sid,package,tsvc,host,user,size}]}` migawki restic wykonane przez to narzędzie w celu restic (`dest` to id celu, `snapshot` to krótkie id restic, `package` pochodzi z tagu per-pakiet migawki). WebUI scala je z listami rclone i Dysku |
| `gdrive-list` | `{dest}` | `{ok,dest,backups:[{dest,rref,package,tsvc,folder}]}` kopie Full przechowywane w celu Dysku Google (przez aplikację towarzyszącą), `rref` to `<pkg>/<ts_vc>`, a `folder` to id folderu Dysku, który biorą `gdrive-pull`/`gdrive-delete`, lub `{ok:false,code:"ERR_DRIVE"}` |
| `gdrive-pull` | `{dest,rref,folder,user?}` | `{ok,opid}` (odłączone) pobiera kopię dostępną tylko zdalnie z Dysku do pamięci lokalnej (`rref` to `<pkg>/<ts_vc>`, `folder` to id folderu Dysku z `gdrive-list`), potem przywraca ją normalnym przepływem `restore` |
| `gdrive-delete` | `{dest,folder}` | `{ok,deleted}` usuwa jedną kopię z celu Dysku Google po jej id folderu Dysku `folder` |
| `dests-list` / `dest-add` / `dest-test` / `dest-del` | `{}` / `{id,type,...}` / `{id,timeout?}` / `{id,force?}` | zarządzanie celami. `type` to `local` (`path`), `rclone` (`remote`, `path?`), `restic` (`repo`, `password`), `gdrive` (`path?`) lub `telegram` (`path?` = nazwa lub id kanału). `dests-list` zwraca `{ok,dests:[...]}`, `dest-add` zwraca `{ok,saved,removable}` (`removable:true` = nieszyfrowana karta SD lub dysk USB), `dest-test` zwraca `{ok,reachable}`, a `dest-del` odmawia usunięcia celu lokalnego, który nadal zawiera kopie aplikacji, z `ERR_DEST_HAS_BACKUPS`, chyba że podano `force:true` |
| `remote-add` / `remote-list` / `remote-del` | `{name,backend,params:{...}}` | zarządzanie zdalnymi rclone (tworzy wpis `rclone.conf`, na który wskazuje cel `type:"rclone"`), `backend` może być dowolnym backendem rclone, bez listy dozwolonych (`{ok,name,backend}` / `{ok,remotes:[{name,type}]}` / `{ok,deleted}`) |
| `remote-authorize` | `{backend,client_id?,client_secret?}` | `{ok:true,url}` (silnik już otworzył przeglądarkę telefonu na tym URL zgody przez intencję VIEW systemu Android) lub `{ok:false,code:"ERR_AUTHORIZE"}`. Uruchamia `rclone authorize <backend>` na lokalnym serwerze zwrotnym (`127.0.0.1:53682`) dla OAuth na urządzeniu. |
| `remote-authorize-poll` | `{}` | `{ok:true,done:false,url}` podczas oczekiwania, `{ok:true,done:true,token}` gdy użytkownik wyrazi zgodę (`token` do przekazania do `remote-add`), lub `{ok:false,code:"ERR_AUTHORIZE"}`. |
| `remote-authorize-cancel` | `{}` | `{ok:true,cancelled:true}`, zatrzymuje oczekującą autoryzację. |
| `cloud-status` | `{}` | `{ok,rclone,restic,fetchable,size}` (czy binaria `rclone`/`restic` są obecne, czy ta edycja `lite` może je pobrać, rozmiar pobierania w bajtach) |
| `cloud-fetch` | `{}` | `{ok,opid}` (odłączone) pobiera+weryfikuje+instaluje dodatek `rclone`/`restic` w edycji `lite` |
| `schedule-set` / `schedule-list` / `schedule-delete` | zobacz poniżej | zaplanowane zadania (kopia lub przywracanie, cel to jedna aplikacja, zestaw lub wszystkie aplikacje) (`{ok,job}` / `{ok,jobs:[...]}` / `{ok,deleted}`) |
| `scheduler-tick` | `{}` | `{ok,now,checked,ran,auto}` uruchamia zadania, których pora nadeszła + stosuje retencję + obserwator automatycznej kopii (wywołuje to heartbeat rozruchowy). Zwraca `{ok,skipped:"ce_locked"}` przed pierwszym odblokowaniem |
| `update-check` | `{timeout?}` | `{ok,current_version,current_code,latest_version,latest_code,update_available,zipUrl,changelog,notes}` (nieodłączone, zwraca natychmiast, `ERR_UPDATE_CHECK` przy niepowodzeniu, patrz poniżej) |
| `backup-batch` | `{packages:[...], ...backup args}` | `{ok,opid}` (detached) tworzy kopię wielu aplikacji w jednej odłączonej operacji, postęp niesie `n`/`of`. Błąd jednej aplikacji nie zatrzymuje partii. |
| `restore-batch` | `{refs:[...],batch_password?,ssaid_pkgs?, ...restore args}` | `{ok,opid}` (odłączone) przywraca wiele kopii w jednej odłączonej operacji, postęp niesie `n`/`of`. Błąd jednej aplikacji nie zatrzymuje partii. `batch_password` jest próbowane dla aplikacji, których zapisane hasło nie działa, `ssaid_pkgs` wymienia jedyne aplikacje, których SSAID jest przywracany. |
| `list-volumes` | `{}` | `{ok,volumes:[{path,removable,id?}]}` woluminy pamięci dla selektora folderów: wewnętrzna plus wymienna karta SD / USB. |
| `config-export` | `{password,dest?}` | `{ok,opid}` (odłączone) eksportuje konfigurację, zadania, cele, dane logowania i klucze do jednego pliku zaszyfrowanego hasłem pod `.export/` w katalogu kopii albo w celu lokalnym wskazanym w `dest` (cel chmurowy jest odrzucany). Logowanie do Telegrama nie jest dołączane. |
| `config-import` | `{ref,password}` | `{ok,opid}` (odłączone) scala wyeksportowany plik konfiguracji z powrotem z tym urządzeniem. Wpisy o tej samej nazwie są zastępowane importowanymi, wszystko inne jest zachowywane. Własny klucz szyfrowania tego urządzenia zostaje, a importowany jest do niego dodawany. |
| `config-exports` | `{dest?}` | `{ok,exports:[{ref,name,size}]}` wypisuje zaszyfrowane pliki konfiguracji dostępne do importu. |
| `wipe-credentials` | `{}` | `{ok,wiped}` usuwa każdy zapisany login: hasła celów, domyślne hasła, zdalne rclone, sesję Telegrama i klucz szyfrowania urządzenia. Cele, zadania i kopie pozostają. |
| `reset-data` | `{config?,backups?}` | `{ok,reset}` zaczyna od nowa i nie można tego cofnąć (WebUI prosi o jawne potwierdzenie). Usuwa tylko własny stan modułu, jego dane logowania i lokalne foldery kopii. Nigdy nie dotyka tego, co jest przechowywane w zdalnym zasobie w chmurze. `backups:true` usuwa lokalne foldery kopii. `config:true` usuwa konfigurację tego modułu, cele, zadania, klucze i dane logowania, łącznie z loginami rclone i sesją Telegrama zapisanymi na tym urządzeniu. `reset` wymienia, co zostało wyczyszczone |
| `pass-set-global` | `{password}` | `{ok,set}` zapisuje (lub, z pustym `password`, czyści) globalne domyślne hasło kopii, tylko-root i tylko do zapisu, wartość nigdy nie jest zwracana, `set` mówi, czy jedno jest teraz zapisane |
| `pass-set-app` | `{package,password}` | `{ok,set}` zapisuje lub czyści domyślne hasło per-aplikacja (puste `password` czyści), używane dla tego pakietu, gdy nie podano jawnego hasła |
| `pass-status` | `{package?}` | `{ok,global,app}` czy globalne domyślne hasło jest zapisane oraz, gdy podano `package`, czy ta aplikacja ma własne, tylko wartości logiczne, nigdy samo hasło |
| `log-prune` | `{}` | `{ok,pruned}` przycina dawno zakończone logi operacji, ogranicza ślad audytu i usuwa nieaktualne ikony (wywołuje to usługa rozruchu). |
| `sanitize` | `{}` | `{ok,sanitized}` ponownie wymusza widoczność (0755) folderów kopii zapasowych dla każdego użytkownika Androida, aby menedżer plików mógł otworzyć foldery, które surowa kopia root lub kopia zapasowa sprzed v1.03.2 pozostawiły dostępne tylko dla właściciela, i trzyma te foldery z dala od galerii. |
| `boot-sweep` | `{}` | `{ok,reaped}` sprząta pozostałości po kopii zapasowej, która została przerwana lub wymuszenie zakończona (wywołuje to usługa rozruchu), kopia zapasowa, która zawiedzie lub zostanie anulowana, jest już sprzątana przez własny worker. |
| `sysrestore-sweep` / `keystore-vault-apply` | brak | hooki rozruchowe, nieprzeznaczone do wywoływania przez agenta: pierwszy stosuje dane oczekującego przywracania-jako-system, drugi podmienia sejf KeyStore uzbrojony przez `keystore-restore` |

> Montaże aplikacji systemowych znajdują się we współdzielonym module floty
> `/data/adb/modules/vdsysmount` (neutralny moduł ładunku zasiany bajt-w-bajt identycznie przez
> ten moduł VD, który montuje pierwszy). Pochodzenie każdego montażu jest przechowywane pod
> `vdsysmount/.vdmeta/<sub>/<pkg>` (poza nałożonym drzewem `system/`), a moduł sam się niszczy,
> gdy nie pozostaje żaden montaż, z dowolnego z narzędzi.

### Pola `progress`

Odpytywanie `progress` zwraca bieżący `progress-<opid>.json` operacji. To są **pola podstawowe**
(`item` znika, gdy operacja jest zakończona):

| Pole | Typ | Znaczenie |
|------|-----|-----------|
| `opid` | string | identyfikator operacji |
| `percent` | int | ukończenie 0-100 |
| `phase` | string | etykieta bieżącej fazy |
| `item` | string | typ elementu aktualnie przetwarzanego |
| `done` | bool | true przy zapisie końcowym (finish / dry-run / restore-test) |

Zapis końcowy dodaje `ok` (bool), `code` (`ERR_NONE` przy powodzeniu) i czasami `warn`.

Trwająca operacja może też nieść te **opcjonalne** pola na żywo. Są nieobecne lub puste, gdy
nieznane, i są **pomijane przy zapisach końcowych** (zakończona partia zachowuje `n` i `of`):

| Pole | Typ | Znaczenie |
|------|-----|-----------|
| `rate` | string | prędkość transferu, np. `"4.2 MiB/s"` (puste = nieznane) |
| `eta` | string | szacowany pozostały czas, np. `"1m12s"` (puste = nieznane) |
| `n` | int | indeks bieżącego elementu (0 = nieznany) |
| `of` | int | łączna liczba elementów (0 = nieznana) |
| `cur` | string | nazwa bieżącego elementu (puste = brak) |

Transfery rclone wypełniają `rate`/`eta` (wartość percent pochodzi z rclone), lokalne kopie Full
wypełniają `n`/`of`/`cur`, a partia wypełnia `eta` własnym oszacowaniem. Etykiety faz obejmują
fazę pieczętowania sumą kontrolną **`verified`** oraz, dla transferów chmurowych, **`transfer`** i
**`mirror <item>`**.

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
  "password": "...",              // wymagane, gdy encrypt_data lub encrypt_apk ma wartość true,
                                  // chyba że zapisano domyślne hasło
  "dest": "local",                // local | <destination id>
  "verify": true,                 // ponownie haszuje każde archiwum względem manifestu (domyślnie wł. dla Full)
  "dry_run": false,               // true = podaje plan rozmiaru, niczego nie zapisuje
  "ssaid": false,                 // OPT-IN, patrz poniżej
  "netpolicy": false,             // OPT-IN, zasady sieci danej aplikacji
  "manual": false                 // true = pojedyncza kopia interaktywna, zachowuje dokładnie te elementy.
                                  // pominięte/false pozwala config.app_items (mapa elementów per-aplikacja)
                                  // zastąpić ten zestaw w uruchomieniach zbiorczych, automatycznych i zaplanowanych
}
```

Żądanie szyfrowania bez hasła, gdy nie zapisano też domyślnego, kończy się błędem `ERR_CRYPTO_PASS`.
Nic nie jest zapisywane jawnie: tryb, którego nie da się zaszyfrować, odrzuca zadanie z błędem
`ERR_MIRROR_ENC` lub `ERR_DIFF_ENC`.

`restore`/`import` biorą `{ref}` (katalog kopii / scan ref). `restore` przyjmuje również:
`"items"` (podzbiór typów elementów kopii do przywrócenia, pomiń, by przywrócić wszystkie, pusta
lista jest odrzucana z `ERR_RESTORE`), `"test": true` (rozpakowuje do katalogu tymczasowego i
weryfikuje, bez dotykania działającej aplikacji), `"password"` dla zaszyfrowanej kopii, `"ssaid"`
i `"netpolicy"` (oba opt-in) oraz opcje źródła instalacji `"spoof_installer"` (domyślnie z config,
ustawia instalatora na Sklep Play w czasie instalacji) i `"deep_spoof": true` (zaawansowany
opt-in, fałszuje też pakiet inicjujący i źródło pakietu, edytując bazę pakietów, stosuje się po
restarcie), `"as_system": true` (montuje zarchiwizowany APK (lub APK-i) jako aplikację systemową
zamiast je instalować, więc aplikacja staje się systemową przy następnym restarcie, gdy hak
rozruchowy stosuje zarchiwizowane dane jako przywracanie tylko-danych, przy czym zaszyfrowane dane
nie są odraczane, lecz przywracane ręcznie po restarcie) oraz `"data_only": true` (przywraca tylko
dane do już obecnej aplikacji, używane przez ten hak rozruchowy). `sysrestore-sweep` to właśnie
ten hak rozruchowy (uruchamiany z service.sh przy rozruchu, stosując każde oczekujące
przywracanie-jako-system, gdy aplikacja uzyska uid). `import` bierze
`"from": "neo" | "databackup"` oraz, dla zaszyfrowanej kopii Neo, `"password"`.

Snapshot lub mirror przywraca się według celu i pakietu, bez `ref`: wyślij
`{"mode":"snapshot","dest":"<id>","package":"com.example.app","snapshot":"<id>"}` (pomiń `snapshot`,
aby użyć najnowszego dla tego pakietu) lub
`{"mode":"mirror","dest":"<id>","package":"com.example.app"}`, plus `"user"`, gdy nie chodzi o
właściciela. Mirror honoruje też `"items"`. We wspólnym miejscu docelowym każdy użytkownik Androida
ma osobny Mirror aplikacji. `"test": true` dotyczy kopii z `ref`, migawka lub mirror odrzuca je z
`ERR_INVALID_ARGS`. Przywracanie sprawdza wszystko przed pierwszą zmianą: brak miejsca kończy się
błędem `ERR_RESTORE_SPACE`, a gdy kopia nie zawiera żadnego z żądanych `items`, błędem
`ERR_NO_ITEMS`, i w obu przypadkach aplikacja pozostaje nietknięta.

### Argumenty `schedule-set`

Zadanie harmonogramu wybiera **jeden** cel i **akcję**:

```json
{
  "id": "nightly-games",
  "action": "backup",             // "backup" (domyślnie) | "restore"
  "package": "com.example.app",   // jedna aplikacja   (LUB)
  "packages": ["com.a","com.b"],  // zestaw aplikacji   (LUB)
  "all": true,                    // wszystkie aplikacje zainstalowane przez użytkownika, minus lista wykluczonych aplikacji
  "user": 0,                      // jeden użytkownik Androida do kopii (domyślnie 0, właściciel)
  "users": "all",                 // LUB kilku użytkowników: "all" (każdy obecny w czasie uruchomienia) | [0, 10]
  "cron": "daily",                // hourly | daily | weekly
  "at": "02:30",                  // HH:MM
  "mode": "full",
  "dest": "local",
  "keep": 5,
  "items": ["apk","data"],
  "require_wifi": false,          // gate: uruchamiaj tylko przez Wi-Fi
  "require_charging": false,      // gate: uruchamiaj tylko podczas ładowania
  "min_battery": 0,               // gate: uruchamiaj tylko przy/powyżej tego poziomu baterii % (0-100)
  "days": [1,2,3,4,5]             // gate: tylko w te dni tygodnia (0=niedziela)
}
```

Podaj dokładnie **jeden** z `package`, `packages` lub `all` jako cel. Zadanie `backup` zachowuje
zwykłe `mode`/`dest`/`keep`/`items` (pomiń `items`, aby objąć wszystko). Aplikacja z własnym
zestawem w mapie konfiguracji `app_items` używa zamiast tego tego zestawu. `keep` przycina tylko
magazyn wewnętrzny, więc kopie istniejące wyłącznie w innym celu lokalnym lub zdalnym nie są
przycinane. Zadanie `restore` (`action: "restore"`) przywraca **najnowszą** kopię każdej aplikacji
docelowej (lub jawny `ref`) i **nadpisuje bieżące dane aplikacji przy
każdym uruchomieniu**: jest to zamierzone i opcjonalne (opt-in), więc ustawiaj je tylko na
bezpośrednie żądanie użytkownika.

„Najnowsza” jest szukana w magazynie wewnętrznym i w skonfigurowanych celach lokalnych, i tylko wśród
kopii użytkownika, którego dotyczy zadanie. Przy włączonym szyfrowaniu zadanie `mirror` jest odrzucane
z `ERR_MIRROR_ENC`, chyba że zawiera `encrypt_data: false` i `encrypt_apk: false`, bo Mirror to
niezaszyfrowane pliki. `schedule-list` oznacza zapisane zadanie, które zostałoby odrzucone, polem
`blocked`.

**Użytkowników** wskazujesz albo przez `user` (pojedynczy identyfikator użytkownika Androida, domyślnie 0,
właściciel), albo przez `users`: tablicę identyfikatorów lub ciąg `"all"`, aby objąć każdego użytkownika
obecnego w czasie uruchomienia, dzięki czemu profil służbowy dodany później również jest objęty kopią.
Zadanie wykonuje jedną kopię na użytkownika. Nie podaj żadnego z tych pól, a użyje właściciela (użytkownik 0).

### Bramkowanie harmonogramu

Zaplanowane zadanie może nieść **opcjonalne warunki bramkowe**. Gdy bramka należnego zadania nie
jest spełniona, zadanie jest **pomijane i ponawiane przy następnym ticku, bez przesuwania jego
harmonogramu** (jego `last_run` nie jest stemplowane, więc wyzwala się, gdy tylko warunek zostanie
spełniony):

| Pole | Typ | Bramka |
|------|-----|--------|
| `require_wifi` | bool | uruchamiaj tylko przez Wi-Fi |
| `require_charging` | bool | uruchamiaj tylko podczas ładowania |
| `min_battery` | int (0-100) | uruchamiaj tylko przy tym poziomie baterii lub wyższym |
| `days` | array of int (0-6, 0=niedziela) | tylko w te dni tygodnia |

Oprócz tego zawsze stosowane jest minimalne **zabezpieczenie termiczne**: zaplanowana operacja jest
pomijana, gdy urządzenie jest krytycznie gorące. Każde pominięcie bramkowe jest zapisywane w śladzie
audytu jako `op:"scheduler-gated"` z `reason` o wartości `wifi` / `charging` / `battery` / `days` /
`thermal`.

### Niezawodność partii

Partia (`backup-batch` z `packages`, `restore-batch` z `refs`) uruchamia każdą aplikację we
własnej podpowłoce, aby jedna aplikacja nie mogła zepsuć pozostałych:

- **`batch_app_timeout`** (konfiguracja, sekundy, domyślnie `1800`, `0` wyłącza): jeśli aplikacja trwa dłużej, jej drzewo procesów zostaje zakończone, jest zapisywana jako `ERR_TIMEOUT`, a partia jest kontynuowana, aby jedna zawieszona aplikacja nigdy nie zamroziła całego przebiegu.
- **Wynik częściowy**: zapis końcowy zawiera `ok`, `n` z `of`, zestawienie `fails` `{code:count}`
  (np. `{"ERR_NO_SPACE":24}`), `failed` (`[{pkg,code}]`, które aplikacje zawiodły i dlaczego),
  `skipped` (ile celowo pominięto, na przykład menedżera roota) oraz `free` (wolne bajty w
  systemie plików kopii). Częściowa partia to `ERR_BATCH_PARTIAL`, nigdy ślepy błąd.
- **Jedna ponowna próba**: aplikacja, która zawodzi z przejściowego powodu (niepełny zapis,
  zerwany transfer), jest próbowana jeszcze raz, zanim zostanie uznana za nieudaną.
- **Regulacja termiczna** (konfiguracja `thermal_throttle`, domyślnie włączona): między aplikacjami worker wstrzymuje się, aby ostygnąć, gdy urządzenie jest gorące, emitując fazę postępu `cooling`, aby długi przebieg nie przegrzał urządzenia.
- **Szacowanie miejsca przed uruchomieniem** (konfiguracja `space_preflight`, domyślnie włączona):
  przed partią do celu lokalnego sumowane są nieskompresowane dane wybranych aplikacji, jeśli już
  przekraczają wolne miejsce w celu, partia zatrzymuje się z góry z `ERR_NO_SPACE` (oraz polem
  `need`) zamiast zapełniać dysk do połowy. Pomijane dla strumieniowych celów zdalnych.

### Foldery, chmury i edycja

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

`path-backup` z `paths` robi jedną kopię na folder, a `keep` usuwa starsze kopie każdego z
nich. Harmonogram z `kind` `files` lub `adb` nie przyjmuje aplikacji, a `files` odrzuca
`/data/adb` z `ERR_JOB_PATH`. `restore-batch` z `cloud` pobiera każdy element, przywraca go i
usuwa pobraną kopię. Listy chmury pokazują kopie folderów i `/data/adb` z `kind` `path` lub
`adb` i pustym `package`. `snapshot-delete` przyjmuje pełne `sid` z `snapshot-list` i ostrzega
przez `WARN_SNAPSHOT_SPACE`, gdy miejsca nie udało się zwolnić. `remote-info` nigdy nie zwraca
haseł, a `edit` zmienia tylko wysłane parametry.

Z kluczem konfiguracji `cloud_keep=true` czasownik `keep` usuwa też starsze kopie w chmurze lub w
repozytorium migawek. Liczy tylko to, co wysłało to urządzenie, i kończy się `WARN_CLOUD_KEEP`,
gdy czegoś nie udało się usunąć.

### Argumenty `remote-add`

Cel chmurowy to cel `type:"rclone"`, który nazywa zdalny `rclone`, utwórz
najpierw ten zdalny za pomocą `remote-add`. `backend` może być **dowolnym backendem rclone**,
nie ma listy dozwolonych. `remote-add` akceptuje dowolną nazwę backendu (`dropbox`, `onedrive`,
`box`, `pcloud`, `mega`, `b2`, `s3`, `sftp`, `smb`, `webdav`, `ftp`, `drive` i ~70 innych
obsługiwanych przez rclone), a `params` są przekazywane bezpośrednio do konfiguracji `rclone`
jako pary `key=value`. Pola haseł są przechowywane zaciemnione, nigdy w postaci jawnej.
Popularne backendy i ich `params`:

```
sftp   : host, port, user, pass           smb  : host, port, user, pass
ftp    : host, port, user, pass           webdav: url, vendor, user, pass
s3     : provider, access_key_id, secret_access_key, endpoint, region
drive  : token, scope                     (token = output of `rclone authorize "drive"`)
```

**OAuth na urządzeniu (bez PC).** Backendy wymagające logowania w przeglądarce (Google Drive,
Dropbox, OneDrive, Box, pCloud) nie wymagają komputera ani ręcznie wklejanego tokena. Wywołaj
`remote-authorize` z `{backend}`: silnik uruchamia `rclone authorize <backend>` wobec lokalnego
serwera zwrotnego (`127.0.0.1:53682`) i otwiera własną przeglądarkę telefonu na stronie zgody
dostawcy przez intencję VIEW systemu Android, zwracając `{ok:true,url}` (lub
`{ok:false,code:"ERR_AUTHORIZE"}`). Odpytuj `remote-authorize-poll` (`{}`): zwraca
`{ok:true,done:false,url}` podczas oczekiwania i `{ok:true,done:true,token}` gdy użytkownik
zatwierdzi, przekaż ten `token` do `remote-add`. `remote-authorize-cancel` (`{}`) zatrzymuje
oczekującą autoryzację (`{ok:true,cancelled:true}`). Ręczne wklejenie wyniku
`rclone authorize "<backend>"` z dowolnego komputera jest nadal obsługiwane jako rozwiązanie
zapasowe.

Google Drive ma dwie ścieżki: ten zdalny `drive` albo opcjonalna aplikacja towarzysząca. rclone wycofuje swojego
współdzielonego klienta OAuth, więc użyj klienta samego użytkownika: przekaż `client_id` i `client_secret` do
`remote-authorize`, a te same dwa także w `params` polecenia `remote-add` razem z tokenem. Token działa tylko z
klientem, który o niego poprosił. Oba kończą jako zwykłe cele.

### Polityka sieciowa

Pole konfiguracji `network_policy` kontroluje, którego połączenia mogą używać przesyły chmurowe:
`any` (domyślnie), `wifi`, `mobile` lub `off` (żadnych transferów chmurowych). Ustaw je za pomocą
`config-set`. Gdy jest to `wifi` lub `mobile`, każdy przesył chmurowy (wysyłka Full
`rclone`/Drive, synchronizacja Mirror, kopia/przywracanie zdalnej migawki `restic`, przywracanie
Mirror) najpierw sprawdza aktywny transport i przerywa z `ERR_NET_POLICY`, jeśli nie pasuje,
zarówno dla zadań ręcznych, jak i zaplanowanych. Przy `off` wszystkie przerywają z tym kodem. Cele
lokalne nigdy nie są ograniczane.

### Integralność i limit miejsca w chmurze

- **Pieczęć sumy kontrolnej (rclone, tryb Full).** Po udanym skopiowaniu do zdalnego `rclone`,
  przy włączonym `verify`, silnik uruchamia zdalną kontrolę sum kontrolnych (`rclone check`),
  niezgodność kończy operację błędem `ERR_VERIFY`. Backendy, które nie dzielą wspólnego skrótu ze
  stroną lokalną, są pomijane (nie jest to błąd).
- **Kontrola limitu (chmura, tryb Full).** Przed wysyłką w trybie Full do zdalnego `rclone` silnik
  odpytuje wolne miejsce zdalnego celu (`rclone about --json`) i odmawia z `ERR_QUOTA`, jeśli kopia
  by się nie zmieściła. Zdalne cele, które nie zgłaszają informacji o limicie, są pomijane. Tryb
  Mirror jest synchronizacją delta i jest z tego wyłączony.

### Binaria chmurowe (edycja `lite`)

Edycja `full` dołącza wszystkie binaria i nigdy nie potrzebuje sieci. Edycja `lite` pomija dwa
największe, `rclone` i `restic`, i pobiera je na żądanie przy pierwszym uruchomieniu akcji
chmurowej lub snapshot. `cloud-status` zgłasza, czy są już obecne, czy ta edycja może je pobrać,
oraz rozmiar pobierania w bajtach. `cloud-fetch` działa **odłączone** (odpytuj `progress` z jego
`opid`): pobiera dodatek `rclone`+`restic` dla danej architektury, weryfikuje go względem SHA-256
wypalonego w module, i instaluje go w pamięci podręcznej środowiska uruchomieniowego. Jego fazy
postępu to `downloading`, `verifying` i `installing`, kod końcowy to `ERR_NONE` przy powodzeniu
lub `ERR_FETCH` (pobieranie nie powiodło się) / `ERR_FETCH_VERIFY` (niezgodność sumy kontrolnej,
odrzucono) przy niepowodzeniu. W edycji `full` jest zbędne. `backup`/`restore` do celu chmurowego
lub snapshot w edycji `lite`, zanim binaria będą obecne, kończy się błędem `ERR_CLOUD_FETCHABLE`,
klient powinien zaproponować uruchomienie `cloud-fetch`, a następnie ponowić próbę.

### Kategorie kopii specjalnej

`special-categories` zgłasza, które kategorie ogólnosystemowe ma urządzenie, `special-backup`
przechwytuje te, które przekażesz w `categories`, a `special-restore` je ponownie stosuje.
Kategorie to:

| Kategoria | Czym jest | Semantyka przywracania |
|-----------|-----------|------------------------|
| `messages` | SMS/MMS | zastąpienie w providerze (wyczyszczenie + rozpakowanie) |
| `rcs` | czat RCS (Google Messages, `bugle_db`), także eksportowany przenośnie do `rcs.json` | zastąpienie danych aplikacji (kasuje + wypakowuje), to samo urządzenie |
| `contacts` | kontakty i rejestr połączeń | zastąpienie w providerze (wyczyszczenie + rozpakowanie) |
| `wifi` | zapisane sieci Wi-Fi | zastąpienie w providerze (wyczyszczenie + rozpakowanie) |
| `bluetooth` | sparowania Bluetooth | zastąpienie w providerze (wyczyszczenie + rozpakowanie) |
| `calendar` | provider kalendarza (`com.android.providers.calendar`, aplikacja + dane), eksportowany też przenośnie do `calendar.json` | zastąpienie w providerze (wyczyszczenie + rozpakowanie) |
| `wallpaper` | tapeta ekranu głównego i blokady oraz `wallpaper_info.xml`, przechowywana surowo (binarnie) | pliki zastąpione |
| `dns` | tryb i specyfikator prywatnego DNS, odczytane z settings | idempotentne `settings put` |
| `system_settings` | pełny zrzut ustawień system/global/secure | **opt-in**, idempotentne `settings put`, nadpisuje ustawienia urządzenia |

**`system_settings` jest ściśle opt-in i destrukcyjne przy przywracaniu.** Jak `ssaid`, nadpisuje
ono ustawienia całego urządzenia, gdy jest przywracane, więc jest zabezpieczone jawną zgodą
użytkownika i zapisywane w śladzie audytu. Samo wymienienie kategorii nie wystarczy: wywołanie
musi też zawierać `"system_settings": true`, przy kopii i przy przywracaniu, inaczej jest ona
pomijana. Nigdy nie wybieraj jej domyślnie, tylko na bezpośrednie, zamierzone żądanie użytkownika.
To, co należy do samego urządzenia, nigdy nie jest zapisywane: jego identyfikatory, debugowanie USB, weryfikacja aplikacji i stan wstępnej konfiguracji.

### Samodzielna kopia ścieżki

`path-backup` / `path-restore` tworzą kopię i przywracają **dowolną ścieżkę bezwzględną**,
folder lub pojedynczy plik, w pamięci współdzielonej lub pod `/data`, poza modelem per-aplikacja.
Archiwum jest zapisywane jako `tar.zst` plus `manifest.json` we własnym formacie VDBackup
(zapieczętowane SHA-256, z zestawem RECOVERY przy szyfrowaniu) pod `.paths/` w katalogu kopii.

```json
// path-backup
{ "path": "/sdcard/DCIM/Camera", "compression": "zstd:10",
  "encrypt_data": true, "password": "..." }
// path-restore
{ "ref": "<.paths ref>", "confirm": true, "password": "..." }
```

- Ścieżka źródłowa musi być **bezwzględna** i znajdować się pod jednym z dozwolonych katalogów
  głównych: `/storage/emulated`, `/data/media`, `/sdcard`, `/data` albo na zamontowanej karcie SD
  lub dysku USB (`/storage/<id>`, `/mnt/media_rw/<id>`). Ścieżka, która nie istnieje, kończy się
  błędem `ERR_NO_PATH`, ścieżka poza dozwolonymi katalogami głównymi lub zawierająca `..` kończy
  się błędem `ERR_BAD_PATH`.
- `path-restore` zapisuje z powrotem do oryginalnej lokalizacji, więc jest destrukcyjne i
  wymaga `"confirm": true`, bramki o dużym tarciu, jak `special-restore`. `ref`, który nie jest
  prawidłową kopią ścieżki, kończy się błędem `ERR_BAD_REF`.
- **Szyfrowanie** jest włączone, gdy `encrypt_data` ma wartość true, w wywołaniu lub w
  konfiguracji, albo gdy wywołanie przesyła tylko `password`. Hasłem jest `password` lub zapisane
  domyślne. Gdy żadne nie jest dostępne, kopia kończy się błędem `ERR_CRYPTO_PASS`, nigdy nie jest
  zapisywana jawnie.
- Oba działają **odłączone**, odpytuj `progress` zwróconym `opid`.

### Kopia systemu plików /data/adb

`adb-backup` / `adb-restore` tworzą kopię i przywracają środowisko root pod /data/adb (moduły,
ich dane i konfiguracje), sterowane leniwym selektorem drzewa (`adb-list` po jednym poziomie, `adb-du`
dla rozmiaru folderu na żądanie).

- Całość lub wybiórczo na obu końcach: pomiń `paths` dla wszystkiego, albo przekaż wybrane pod-ścieżki
  (względne do /data/adb), przywracanie bierze te same `paths`.
- **Wierność per-plik:** archiwum zachowuje kontekst SELinux, właściciela i xattrs każdego pliku, a
  przywracanie na tym polega, NIGDY nie stosuje zbiorczego `chcon`, który spłaszczyłby heterogeniczne
  konteksty /data/adb i zepsuł root. `adb-restore` wypakowuje NA żywe drzewo, nigdy go nie kasuje.
- **Odwracalne:** zanim cokolwiek nadpisze, `adb-restore` robi migawkę rollbacku dokładnie tych
  ścieżek, które nadpisze (z tą samą wiernością per-plik), do `.adb_rollback/` poza /data/adb, nigdy
  nie usuwaną automatycznie, więc przywracanie można cofnąć, a jeśli tej migawki nie da się zrobić,
  przerywa, zamiast nadpisać w sposób nieodwracalny.
  Jeśli kopia jest zaszyfrowana, migawka wycofania jest szyfrowana tym samym hasłem.
- Samoodniesienie: własne wyjście kopii i staging modułu są wykluczone, więc kopia nigdy nie zawiera
  samej siebie.
- `adb-index` zwraca zapisany wykaz plików kopii, aby przywracanie mogło pokazać jej drzewo, wybór w UI
  jest wyrażony w całości przez `paths` (w pełni zaznaczony folder to jedna ścieżka, częściowo
  zaznaczony schodzi do swoich zaznaczonych dzieci, więc lista wykluczeń nie jest potrzebna).
- `adb-restore` wymaga `"confirm": true` (bramka o dużym tarciu), oba działają odłączone, odpytuj `progress`.

### `keystore-*` (sejf KeyStore)

Aplikacje trzymają sekrety (loginy, tokeny) za kluczami Android KeyStore, które żyją poza
katalogiem danych aplikacji. Zaszyfrowana kopia Pełna i Migawka zawierają klucze i konta aplikacji
(typ elementu `login`, wyłączany kluczem konfiguracji `app_logins=false`), a przywracanie wkłada
je z powrotem i sprawdza każdy klucz. Sejf dotyczy całego urządzenia: na backendzie programowym
(TEESimulator, OhMyKeymint, TrickyStore) `keystore-backup` robi migawkę `/data/misc/keystore` oraz
kryptografii aktywnego backendu jako jednej całości, a `keystore-restore` wkłada je z powrotem na
TEN SAM backend.

- **Zawsze szyfrowane:** sejf to surowy materiał klucza, więc `keystore-backup` odmawia bez hasła i szyfruje
  za pomocą age.
- **Bramka backendu:** `keystore-restore` odmawia z `ERR_KS_BACKEND_MISMATCH`, gdy bieżący backend
  (zobacz `keystore-info`) różni się od zapisanego w chwili kopii, ponieważ klucze nie odszyfrowałyby się pod
  innym korzeniem KeyMint.
- **Blokada ekranu:** keystore zawiera też klucz stojący za blokadą ekranu. Pełna zamiana
  następuje tylko wtedy, gdy ten klucz jest taki sam w sejfie i na urządzeniu, co jest sprawdzane
  przy wywołaniu i ponownie przy rozruchu.
- **Odwracalne + stosowane przy rozruchu:** zanim cokolwiek się zmieni, robi migawkę bieżącego keystore do
  `.keystore_rollback/` (nigdy nie usuwana automatycznie), sprawdza, że przygotowany db się otwiera
  (`PRAGMA integrity_check`), i uzbraja zamianę, którą `post-fs-data.sh` stosuje przy następnym rozruchu
  ZANIM keystore2 otworzy db (nadpisanie go na żywo uszkodziłoby go). Operacja kończy się `WARN_KS_REBOOT`.
  Uruchom ponownie, aby zastosować.
  Jeśli kopia jest zaszyfrowana, migawka wycofania jest szyfrowana tym samym hasłem.
- **Proaktywne kopie zabezpieczające:** `keystore-safeguard` (uruchamiany przy rozruchu przez `service.sh`,
  wyłączany przez config `keystore_safeguard=false`) utrzymuje lokalną, tylko-root, keep-last-N znaną-dobrą
  migawkę, deduplikowaną po sha, tak że błąd popełniony POZA VDBackup (zamiana backendu) da się cofnąć przez
  `keystore-safeguard-restore` bez uprzedniego wykonania ręcznej kopii sejfu. Ta sama doktryna co kopie
  bezpieczeństwa `.bak` `ssaid`/`packages.xml`, które `xml_edit` już zapisuje przed każdą edycją systemowego
  XML.

### `update-check`

`update-check` zgłasza, czy opublikowano nowszą wersję modułu, aby agent (lub WebUI) mógł ją
pokazać. To **czasownik odczytu, który zwraca natychmiast**: **nie** jest odłączony, więc nie ma
`opid` do odpytywania. WebUI wywołuje go z **Sprawdź aktualizacje** oraz samo przy otwarciu,
najwyżej raz na godzinę. Pobiera opublikowany manifest aktualizacji modułu (adres URL `updateJson`
z `module.prop`) za pomocą dołączonego `curl` lub `rclone`, gdy tamten zawiedzie, przez żądanie
HTTP po stronie roota, działa to poza WebView, więc nie podlega CSP WebUI, i porównuje
opublikowany `versionCode` z zainstalowanym. Jedynym argumentem jest opcjonalny `timeout` w
sekundach (domyślnie 20).

W razie powodzenia zwraca:

| Pole | Typ | Znaczenie |
|------|-----|-----------|
| `ok` | bool | `true` |
| `current_version` | string | zainstalowany versionName |
| `current_code` | int | zainstalowany versionCode |
| `latest_version` | string | opublikowany versionName |
| `latest_code` | int | opublikowany versionCode |
| `update_available` | bool | `true`, gdy `latest_code` jest większy niż `current_code` |
| `zipUrl` | string | adres URL opublikowanego zipa |
| `changelog` | string | adres URL opublikowanego changeloga |
| `notes` | string | informacje o wydaniu |

Jeśli nie ma adresu URL `updateJson`, żądanie sieciowe się nie powiedzie, lub manifestu nie da się
sparsować, zwraca `{"ok":false,"code":"ERR_UPDATE_CHECK"}`.

`update-check` tylko **zgłasza** dostępność i informacje o wydaniu. Samą aktualizację wykonuje
własny aktualizator modułu (zakładka **Aktualizacje**) lub twój menedżer roota (KernelSU / APatch
/ Magisk) poprzez `updateJson` modułu, nigdy ten czasownik.

## Bariery bezpieczeństwa, których twój agent musi przestrzegać

- **`ssaid` jest ściśle opt-in (domyślnie wyłączone).** Tworzy kopię / przywraca
  ANDROID_ID urządzenia przez przepisanie pliku systemowego, przywracanie stosuje się dopiero po restarcie, a
  poprzedni plik jest zawsze najpierw zapisywany dla rollbacku. Wysyłaj `"ssaid": true`
  tylko na bezpośrednie, zamierzone żądanie użytkownika, nigdy domyślnie.
- **Akcje modyfikujące (restore, delete, import) są destrukcyjne** i są logowane do
  lokalnej ścieżki audytu (`logs/audit.jsonl`). Przywracanie jest wierne (wipe-then-extract), więc
  przywraca aplikację do dokładnego stanu kopii. Potwierdź zamiar, zanim je wywołasz.
- **`system_settings` jest opt-in i destrukcyjne, dokładnie jak `ssaid`.** Jego przywrócenie
  nadpisuje ustawienia całego urządzenia, więc wysyłaj je tylko na bezpośrednie żądanie
  użytkownika, jest zabezpieczone jawną zgodą i zapisywane w ścieżce audytu.
- **Przywracanie jest idempotentne.** Surowe przywracania providera (messages/contacts/wifi/
  bluetooth/calendar) **zastępują** zamiast scalać, dane providera są czyszczone, a archiwum
  jest rozpakowywane na wierzch, więc ponowne przywrócenie tej samej kopii nie może zduplikować
  wierszy. `dns` i `system_settings` są ponownie stosowane idempotentnym `settings put`.
- **Rozpakowywanie archiwów jest zabezpieczone przed path traversal.** Przywracanie działa jako
  root, więc każde archiwum (restore, import, special-restore, path-restore) jest sprawdzane,
  zanim zostanie rozpakowane i zanim zostaną wyczyszczone dane, które zastępuje: takie, którego
  elementy używają ścieżek bezwzględnych lub zawierają `..`, jest odrzucane z
  `ERR_UNSAFE_ARCHIVE`. Zmanipulowane archiwum nigdy nie może wyjść poza swój katalog docelowy.
- **Nigdy nie osłabiaj** zachowania (SELinux/uid/gid/tryby/xattr) ani reguły APK (APK
  są zawsze skompresowane, nigdy zaszyfrowane, chyba że ustawiono `encrypt_apk`).
- Traktuj wyjście JSON jako źródło prawdy, sprawdzaj `ok`/`code`, odpytuj `progress`,
  i uwidaczniaj kody `ERR_*` zamiast zgadywać.

Zobacz [ARCHITECTURE.md](ARCHITECTURE.md) i
[FILE-STRUCTURE.md](FILE-STRUCTURE.md) dla wewnętrznych szczegółów.

<!-- doc-footer -->

---

> _Ta dokumentacja została wygenerowana za pomocą Claude (Anthropic) i jest utrzymywana przez VD171. Poprawki i ulepszenia są mile widziane, zobacz [CONTRIBUTING.md](CONTRIBUTING.md)._
