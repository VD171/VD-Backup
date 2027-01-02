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

> **Languages:** [English](../FILE-STRUCTURE.md) · [العربية](../ar/FILE-STRUCTURE.md) · [Čeština](../cs/FILE-STRUCTURE.md) · [Deutsch](../de/FILE-STRUCTURE.md) · [Español](../es/FILE-STRUCTURE.md) · [فارسی](../fa/FILE-STRUCTURE.md) · [Français](../fr/FILE-STRUCTURE.md) · [हिन्दी](../hi/FILE-STRUCTURE.md) · [Bahasa Indonesia](../id/FILE-STRUCTURE.md) · [Italiano](../it/FILE-STRUCTURE.md) · [日本語](../ja/FILE-STRUCTURE.md) · [한국어](../ko/FILE-STRUCTURE.md) · [Nederlands](../nl/FILE-STRUCTURE.md) · Polski · [Português](../pt/FILE-STRUCTURE.md) · [Русский](../ru/FILE-STRUCTURE.md) · [Svenska](../sv/FILE-STRUCTURE.md) · [ไทย](../th/FILE-STRUCTURE.md) · [Türkçe](../tr/FILE-STRUCTURE.md) · [Українська](../uk/FILE-STRUCTURE.md) · [Tiếng Việt](../vi/FILE-STRUCTURE.md) · [中文](../zh/FILE-STRUCTURE.md)

---

# Struktura plików

Skomentowana mapa repozytorium, abyś wiedział, od czego zacząć.

```
VD-Backup/
├── module/                         # moduł do flashowania (TO jest katalog główny zipa)
│   ├── module.prop                 # id, nazwa, wersja (v1.29, v1.29.1...), versionCode, autor
│   ├── customize.sh                # instalacja: zabezpieczenia, wstępna konfiguracja, ustawienie uprawnień
│   ├── service.sh                  # hook rozruchu: czeka na uruchomienie systemu, uruchamia harmonogram
│   ├── post-fs-data.sh             # wczesny hook rozruchu: stosuje przygotowane przywracanie sejfu KeyStore (+ SSAID)
│   ├── uninstall.sh                # zachowuje dane użytkownika, usuwa tylko stan przejściowy
│   ├── sepolicy.rule               # reguły SELinux (na razie żadne nie są potrzebne)
│   ├── update.json                 # manifest aktualizatora w aplikacji
│   ├── update-*.json               # ten sam manifest, po jednym na edycję
│   ├── vdlu/                       # silnik VDLiveUpdate, jego domyślna konfiguracja i weryfikator podpisu
│   ├── .vd/sha256-gate.sh          # kontrola integralności dostarczonych plików podczas flashowania
│   ├── scripts/                    # backend powłoki (dispatcher + odłączony silnik)
│   │   ├── common.sh               # współdzielony SSOT backendu, dołączany przez helper + worker
│   │   ├── helper.sh               # dyspozytor poleceń WebUI (czasownik -> JSON)
│   │   ├── login.sh                # klucze KeyStore i konta aplikacji, kontrola blokady ekranu sejfu
│   │   └── worker.sh               # odłączony silnik kopii/przywracania (przeżywa zamknięcie UI)
│   ├── META-INF/.../update-binary  # standardowy stub instalatora (Magisk/KernelSU/APatch)
│   ├── bin/<abi>/                  # statyczne pliki binarne na ABI (tar, zstd, rclone, ...)
│   │   ├── arm64-v8a/  armeabi-v7a/  x86/  x86_64/
│   ├── etc/                        # notify.sh, curl-ca.sh, authorize-landing.html (OAuth), RECOVERY.md, vdbackup_helper.dex, companion.apk
│   └── webroot/                    # WebUI
│       ├── index.html              # układ (karty: Aplikacje, Kopie, Cele, Ustawienia, Harmonogram, Aktualizacje, O aplikacji)
│       ├── ns.js                   # prime przestrzeni nazw WebUI (ładuje się pierwszy)
│       ├── boot.js                 # prime motywu/skali anti-FOUC w <head>
│       ├── shell.js                # współdzielona powłoka: motyw, skala interfejsu, akcent, etykieta języka
│       ├── scripts.js              # logika aplikacji + mostek root (execCommand/helper)
│       ├── i18n.js                 # silnik tłumaczeń (I18N.t / apply / init / set)
│       ├── cs-dropdown.js          # niestandardowe listy rozwijane z motywem (współdzielony komponent)
│       ├── cs-dropdown.css         # niestandardowe listy rozwijane z motywem, style
│       ├── vdlu.js                 # panel WebUI VDLiveUpdate (przyrostowa samoaktualizacja)
│       ├── vdlu.css                # style panelu VDLiveUpdate
│       ├── vdlu-i18n/              # tłumaczenia panelu VDLiveUpdate, na język
│       ├── theme.css               # współdzielone tokeny motywu + 3 stany (jasny / ciemny / auto) + skala
│       ├── fonts.css               # self-hosted @font-face dla Poppins + Roboto Mono
│       ├── styles.css              # style specyficzne dla VDBackup (paleta + baza body z theme.css)
│       ├── config.json             # manifest WebUI (tytuł, ikona, rygorystyczne CSP)
│       ├── assets/                 # logo-icon.svg, logo-wordmark.svg, logo-wordmark.png
│       ├── fonts/                  # Poppins + Roboto Mono woff2
│       └── lang/                   # en.js (fallback) + en.json + 21 kolejnych <code>.json
├── companion/                      # opcjonalna aplikacja towarzysząca Google Drive (Gradle/Kotlin)
├── dex/                            # źródła pomocnika frameworka (Java) + skrypt budowania
├── README.md + README.<code>.md    # angielski + 21 standardowych języków
├── CHANGELOG.md                    # tylko angielski
├── CONTRIBUTING.md                 # jak współtworzyć
├── CODE_OF_CONDUCT.md              # kodeks postępowania współtwórcy
├── SECURITY.md                     # polityka bezpieczeństwa + jak zgłaszać
├── LICENSE                         # GNU AGPL-3.0-or-later
├── NOTICE.md                       # informacje o oprogramowaniu innych firm
├── module.yaml                     # metadane katalogu modułów
├── docs/                           # cała publiczna dokumentacja (rozwinięta poniżej)
├── tools/screenshots/              # harness deweloperski: renderuje WebUI -> docs/screenshots (nie trafia do pakietu)
└── .github/
    ├── workflows/ci.yml            # build/kontrola przy każdym push i PR
    ├── workflows/VD-Backup.yml     # ręczne wydanie (workflow_dispatch)
    ├── workflows/bin-refresh.yml   # cotygodniowa kontrola: wydanie poprawkowe, gdy zmieniło się dołączone narzędzie
    ├── workflows/wiki-sync.yml     # kopiuje docs/ do wiki
    ├── workflows/refresh-release-notes.yml  # ponowna publikacja notatek wydania (bot, bez rebuildu)
    ├── bin-versions.lock           # wersje dołączonych narzędzi z ostatniego builda
    ├── scripts/version.sh          # podbicie wersji (v1.29 -> v1.30 ...) + update.json
    ├── scripts/build_bin.sh        # zbuduj statyczne pliki binarne na ABI
    ├── scripts/package-variants.sh # pakuje sześć plików zip wydania
    ├── scripts/gen_wiki.sh         # buduje strony wiki z docs/
    ├── scripts/provenance-check.sh # sprawdza manifest plików binarnych przed wydaniem
    ├── scripts/*-lint.sh           # kontrole uruchamiane przez CI (dostępność, workflowy, staging)
    ├── scripts/release-notes-body.sh  # treść wydania: changelog + baner @Priv8_VD
    ├── ISSUE_TEMPLATE/             # szablony bug / feature
    └── PULL_REQUEST_TEMPLATE.md
```

## Od czego zacząć

- **WebUI/UX lub tłumaczenia:** `module/webroot/` (oraz `lang/`).
- **Logika backupu/restore:** `module/scripts/helper.sh` i `module/scripts/worker.sh`.
- **Pakowanie/CI:** `.github/`.

## Dokumentacja (docs/)

```
docs/                               # cała publiczna dokumentacja
├── USER-GUIDE.md                   # przewodnik użytkownika końcowego
├── ARCHITECTURE.md                 # jak VDBackup działa wewnętrznie
├── FILE-STRUCTURE.md               # ten plik
├── BINARIES.md                     # dołączone pliki binarne: pochodzenie, wersja, sha256
├── AI-AGENTS.md                    # notatki dla agentów AI pracujących nad repozytorium
├── <code>/                         # 21 tłumaczeń (ar cs de es fa fr hi id it ja ko nl pl pt ru sv th tr uk vi zh)
│   ├── USER-GUIDE.md  ARCHITECTURE.md  FILE-STRUCTURE.md  BINARIES.md  AI-AGENTS.md
│   ├── SECURITY.md  CODE_OF_CONDUCT.md  CONTRIBUTING.md
│   └── RECOVERY.md  bug_report.md  feature_request.md  PULL_REQUEST_TEMPLATE.md
├── _tree-comments/                 # przetłumaczone komentarze tego drzewa, dla każdego języka
└── screenshots/<code>/             # wygenerowane zrzuty ekranu WebUI, na język
```

<!-- doc-footer -->

---

> _Ta dokumentacja została wygenerowana za pomocą Claude (Anthropic) i jest utrzymywana przez VD171. Poprawki i ulepszenia są mile widziane, zobacz [CONTRIBUTING.md](CONTRIBUTING.md)._
