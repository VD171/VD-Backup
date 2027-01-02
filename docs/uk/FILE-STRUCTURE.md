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

> **Languages:** [English](../FILE-STRUCTURE.md) · [العربية](../ar/FILE-STRUCTURE.md) · [Čeština](../cs/FILE-STRUCTURE.md) · [Deutsch](../de/FILE-STRUCTURE.md) · [Español](../es/FILE-STRUCTURE.md) · [فارسی](../fa/FILE-STRUCTURE.md) · [Français](../fr/FILE-STRUCTURE.md) · [हिन्दी](../hi/FILE-STRUCTURE.md) · [Bahasa Indonesia](../id/FILE-STRUCTURE.md) · [Italiano](../it/FILE-STRUCTURE.md) · [日本語](../ja/FILE-STRUCTURE.md) · [한국어](../ko/FILE-STRUCTURE.md) · [Nederlands](../nl/FILE-STRUCTURE.md) · [Polski](../pl/FILE-STRUCTURE.md) · [Português](../pt/FILE-STRUCTURE.md) · [Русский](../ru/FILE-STRUCTURE.md) · [Svenska](../sv/FILE-STRUCTURE.md) · [ไทย](../th/FILE-STRUCTURE.md) · [Türkçe](../tr/FILE-STRUCTURE.md) · Українська · [Tiếng Việt](../vi/FILE-STRUCTURE.md) · [中文](../zh/FILE-STRUCTURE.md)

---

# Структура файлів

Коментована карта репозиторію, щоб ви знали, з чого почати.

```
VD-Backup/
├── module/                         # прошиваний модуль (це І Є корінь zip)
│   ├── module.prop                 # id, назва, версія (v1.29, v1.29.1...), versionCode, автор
│   ├── customize.sh                # встановлення: перевірки, початкова config, налаштування прав
│   ├── service.sh                  # хук завантаження: чекає на завантаження, запускає планувальник
│   ├── post-fs-data.sh             # ранній хук завантаження: застосовує підготовлене відновлення сховища KeyStore (+ SSAID)
│   ├── uninstall.sh                # зберігає дані користувача, видаляє лише тимчасовий стан
│   ├── sepolicy.rule               # правила SELinux (поки не потрібні)
│   ├── update.json                 # маніфест вбудованого оновлення
│   ├── update-*.json               # той самий маніфест, по одному на видання
│   ├── vdlu/                       # рушій VDLiveUpdate, його типова конфігурація та перевірка підпису
│   ├── .vd/sha256-gate.sh          # перевірка цілісності постачених файлів під час прошивання
│   ├── scripts/                    # shell-бекенд (диспетчер + відокремлений рушій)
│   │   ├── common.sh               # спільний SSOT бекенда, підключається через helper + worker
│   │   ├── helper.sh               # диспетчер команд WebUI (verb -> JSON)
│   │   ├── login.sh                # ключі KeyStore та облікові записи застосунку, перевірка блокування екрана для сховища
│   │   └── worker.sh               # відокремлений рушій резервного копіювання/відновлення (переживає закриття UI)
│   ├── META-INF/.../update-binary  # стандартна заглушка інсталятора (Magisk/KernelSU/APatch)
│   ├── bin/<abi>/                  # статичні бінарники за ABI (tar, zstd, rclone, ...)
│   │   ├── arm64-v8a/  armeabi-v7a/  x86/  x86_64/
│   ├── etc/                        # notify.sh, curl-ca.sh, authorize-landing.html (OAuth), RECOVERY.md, vdbackup_helper.dex, companion.apk
│   └── webroot/                    # WebUI
│       ├── index.html              # розмітка (вкладки: Застосунки, Резервні копії, Призначення, Налаштування, Планування, Оновлення, Про застосунок)
│       ├── ns.js                   # первинна ініціалізація простору імен WebUI (завантажується першим)
│       ├── boot.js                 # первинне встановлення теми/масштабу проти FOUC у <head>
│       ├── shell.js                # спільна оболонка: тема, масштаб інтерфейсу, акцент, мітка мови
│       ├── scripts.js              # логіка застосунку + root-міст (execCommand/helper)
│       ├── i18n.js                 # рушій перекладу (I18N.t / apply / init / set)
│       ├── cs-dropdown.js          # кастомні випадні списки з темою (спільний компонент)
│       ├── cs-dropdown.css         # кастомні випадні списки з темою, стилі
│       ├── vdlu.js                 # панель WebUI VDLiveUpdate (інкрементне самооновлення)
│       ├── vdlu.css                # стилі панелі VDLiveUpdate
│       ├── vdlu-i18n/              # переклади панелі VDLiveUpdate, за мовами
│       ├── theme.css               # спільні токени теми + 3 стани (світла / темна / авто) + масштаб
│       ├── fonts.css               # самостійно розміщені Poppins + Roboto Mono @font-face
│       ├── styles.css              # стилі, специфічні для VDBackup (палітра + базовий body з theme.css)
│       ├── config.json             # маніфест WebUI (заголовок, піктограма, суворий CSP)
│       ├── assets/                 # logo-icon.svg, logo-wordmark.svg, logo-wordmark.png
│       ├── fonts/                  # Poppins + Roboto Mono woff2
│       └── lang/                   # en.js (резервний) + en.json + ще 21 <code>.json
├── companion/                      # необов'язковий застосунок-компаньйон для Google Drive (Gradle/Kotlin)
├── dex/                            # вихідний код помічника фреймворку (Java) + скрипт збірки
├── README.md + README.<code>.md    # англійська + 21 стандартна мова
├── CHANGELOG.md                    # лише англійська
├── CONTRIBUTING.md                 # як зробити внесок
├── CODE_OF_CONDUCT.md              # кодекс поведінки учасника
├── SECURITY.md                     # політика безпеки + як повідомити
├── LICENSE                         # GNU AGPL-3.0-or-later
├── NOTICE.md                       # повідомлення про сторонні компоненти
├── module.yaml                     # метадані каталогу модулів
├── docs/                           # вся публічна документація (розгорнута нижче)
├── tools/screenshots/              # інструмент розробника: рендерить WebUI -> docs/screenshots (не входить до постачання)
└── .github/
    ├── workflows/ci.yml            # збирання/перевірка на кожен push і PR
    ├── workflows/VD-Backup.yml     # ручний реліз (workflow_dispatch)
    ├── workflows/bin-refresh.yml   # щотижнева перевірка: патч-реліз, якщо вбудований інструмент змінився
    ├── workflows/wiki-sync.yml     # дзеркалить docs/ у wiki
    ├── workflows/refresh-release-notes.yml  # повторна публікація нотаток релізу (бот, без перезбирання)
    ├── bin-versions.lock           # версії вбудованих інструментів останньої збірки
    ├── scripts/version.sh          # підвищення версії (v1.29 -> v1.30 ...) + update.json
    ├── scripts/build_bin.sh        # збирання статичних бінарників за ABI
    ├── scripts/package-variants.sh # пакує шість zip релізу
    ├── scripts/gen_wiki.sh         # збирає сторінки wiki з docs/
    ├── scripts/provenance-check.sh # перевіряє маніфест бінарників перед релізом
    ├── scripts/*-lint.sh           # перевірки, які запускає CI (доступність, workflows, staging)
    ├── scripts/release-notes-body.sh  # тіло релізу: changelog + банер @Priv8_VD
    ├── ISSUE_TEMPLATE/             # шаблони bug / feature
    └── PULL_REQUEST_TEMPLATE.md
```

## З чого почати

- **WebUI/UX або переклади:** `module/webroot/` (і `lang/`).
- **Логіка резервного копіювання/відновлення:** `module/scripts/helper.sh` і `module/scripts/worker.sh`.
- **Пакування/CI:** `.github/`.

## Документація (docs/)

```
docs/                               # вся публічна документація
├── USER-GUIDE.md                   # посібник для кінцевого користувача
├── ARCHITECTURE.md                 # як VDBackup працює всередині
├── FILE-STRUCTURE.md               # цей файл
├── BINARIES.md                     # вхідні бінарники: джерело, версія, sha256
├── AI-AGENTS.md                    # нотатки для ШІ-агентів, що працюють з репозиторієм
├── <code>/                         # 21 переклад (ar cs de es fa fr hi id it ja ko nl pl pt ru sv th tr uk vi zh)
│   ├── USER-GUIDE.md  ARCHITECTURE.md  FILE-STRUCTURE.md  BINARIES.md  AI-AGENTS.md
│   ├── SECURITY.md  CODE_OF_CONDUCT.md  CONTRIBUTING.md
│   └── RECOVERY.md  bug_report.md  feature_request.md  PULL_REQUEST_TEMPLATE.md
├── _tree-comments/                 # перекладені коментарі цього дерева, за мовами
└── screenshots/<code>/             # згенеровані скриншоти WebUI, за мовами
```

<!-- doc-footer -->

---

> _Ця документація створена за допомогою Claude (Anthropic) і підтримується VD171. Виправлення та покращення вітаються, див. [CONTRIBUTING.md](CONTRIBUTING.md)._
