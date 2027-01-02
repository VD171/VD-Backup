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

> **Languages:** [English](../FILE-STRUCTURE.md) · [العربية](../ar/FILE-STRUCTURE.md) · [Čeština](../cs/FILE-STRUCTURE.md) · [Deutsch](../de/FILE-STRUCTURE.md) · [Español](../es/FILE-STRUCTURE.md) · [فارسی](../fa/FILE-STRUCTURE.md) · [Français](../fr/FILE-STRUCTURE.md) · [हिन्दी](../hi/FILE-STRUCTURE.md) · [Bahasa Indonesia](../id/FILE-STRUCTURE.md) · [Italiano](../it/FILE-STRUCTURE.md) · [日本語](../ja/FILE-STRUCTURE.md) · [한국어](../ko/FILE-STRUCTURE.md) · [Nederlands](../nl/FILE-STRUCTURE.md) · [Polski](../pl/FILE-STRUCTURE.md) · [Português](../pt/FILE-STRUCTURE.md) · Русский · [Svenska](../sv/FILE-STRUCTURE.md) · [ไทย](../th/FILE-STRUCTURE.md) · [Türkçe](../tr/FILE-STRUCTURE.md) · [Українська](../uk/FILE-STRUCTURE.md) · [Tiếng Việt](../vi/FILE-STRUCTURE.md) · [中文](../zh/FILE-STRUCTURE.md)

---

# Структура файлов

Прокомментированная карта репозитория, чтобы вы знали, с чего начать.

```
VD-Backup/
├── module/                         # прошиваемый модуль (это И ЕСТЬ корень zip)
│   ├── module.prop                 # id, имя, версия (v1.29, v1.29.1...), versionCode, автор
│   ├── customize.sh                # установка: проверки, начальная config, настройка прав
│   ├── service.sh                  # хук загрузки: ждёт загрузку, запускает планировщик
│   ├── post-fs-data.sh             # ранний хук загрузки: применяет подготовленное восстановление хранилища KeyStore (+ SSAID)
│   ├── uninstall.sh                # сохраняет данные пользователя, удаляет только временное состояние
│   ├── sepolicy.rule               # правила SELinux (пока не требуются)
│   ├── update.json                 # манифест встроенного обновления
│   ├── update-*.json               # тот же манифест, по одному на редакцию
│   ├── vdlu/                       # движок VDLiveUpdate, его конфигурация по умолчанию и проверка подписи
│   ├── .vd/sha256-gate.sh          # проверка целостности поставляемых файлов при прошивке
│   ├── scripts/                    # shell-бэкенд (диспетчер + отсоединённый движок)
│   │   ├── common.sh               # общий SSOT бэкенда, подключается через helper + worker
│   │   ├── helper.sh               # диспетчер команд WebUI (verb -> JSON)
│   │   ├── login.sh                # ключи KeyStore и аккаунты приложения, проверка блокировки экрана для хранилища
│   │   └── worker.sh               # отсоединённый движок резервного копирования/восстановления (переживает закрытие UI)
│   ├── META-INF/.../update-binary  # стандартная заглушка установщика (Magisk/KernelSU/APatch)
│   ├── bin/<abi>/                  # статические бинарники по ABI (tar, zstd, rclone, ...)
│   │   ├── arm64-v8a/  armeabi-v7a/  x86/  x86_64/
│   ├── etc/                        # notify.sh, curl-ca.sh, authorize-landing.html (OAuth), RECOVERY.md, vdbackup_helper.dex, companion.apk
│   └── webroot/                    # WebUI
│       ├── index.html              # разметка (вкладки: Приложения, Копии, Назначения, Настройки, Расписание, Обновления, О программе)
│       ├── ns.js                   # первичная инициализация пространства имён WebUI (загружается первым)
│       ├── boot.js                 # первичная установка темы/масштаба против FOUC в <head>
│       ├── shell.js                # общая оболочка: тема, масштаб интерфейса, акцент, метка языка
│       ├── scripts.js              # логика приложения + root-мост (execCommand/helper)
│       ├── i18n.js                 # движок перевода (I18N.t / apply / init / set)
│       ├── cs-dropdown.js          # кастомные выпадающие списки с темой (общий компонент)
│       ├── cs-dropdown.css         # кастомные выпадающие списки с темой, стили
│       ├── vdlu.js                 # панель WebUI VDLiveUpdate (инкрементальное самообновление)
│       ├── vdlu.css                # стили панели VDLiveUpdate
│       ├── vdlu-i18n/              # переводы панели VDLiveUpdate, по языкам
│       ├── theme.css               # общие токены темы + 3 состояния (светлая / тёмная / авто) + масштаб
│       ├── fonts.css               # самостоятельно размещённые Poppins + Roboto Mono @font-face
│       ├── styles.css              # стили, специфичные для VDBackup (палитра + базовый body из theme.css)
│       ├── config.json             # манифест WebUI (заголовок, значок, строгий CSP)
│       ├── assets/                 # logo-icon.svg, logo-wordmark.svg, logo-wordmark.png
│       ├── fonts/                  # Poppins + Roboto Mono woff2
│       └── lang/                   # en.js (резервный) + en.json + ещё 21 <code>.json
├── companion/                      # необязательное приложение-компаньон для Google Drive (Gradle/Kotlin)
├── dex/                            # исходный код помощника фреймворка (Java) + скрипт сборки
├── README.md + README.<code>.md    # английский + 21 стандартный язык
├── CHANGELOG.md                    # только английский
├── CONTRIBUTING.md                 # как внести вклад
├── CODE_OF_CONDUCT.md              # кодекс поведения участника
├── SECURITY.md                     # политика безопасности + как сообщить
├── LICENSE                         # GNU AGPL-3.0-or-later
├── NOTICE.md                       # уведомления о сторонних компонентах
├── module.yaml                     # метаданные каталога модулей
├── docs/                           # вся публичная документация (раскрыта ниже)
├── tools/screenshots/              # инструмент разработчика: рендерит WebUI -> docs/screenshots (не входит в поставку)
└── .github/
    ├── workflows/ci.yml            # сборка/проверка на каждый push и PR
    ├── workflows/VD-Backup.yml     # ручной релиз (workflow_dispatch)
    ├── workflows/bin-refresh.yml   # еженедельная проверка: патч-релиз, если встроенный инструмент изменился
    ├── workflows/wiki-sync.yml     # зеркалирует docs/ в wiki
    ├── workflows/refresh-release-notes.yml  # повторная публикация заметок релиза (бот, без пересборки)
    ├── bin-versions.lock           # версии встроенных инструментов последней сборки
    ├── scripts/version.sh          # повышение версии (v1.29 -> v1.30 ...) + update.json
    ├── scripts/build_bin.sh        # сборка статических бинарников по ABI
    ├── scripts/package-variants.sh # упаковывает шесть zip релиза
    ├── scripts/gen_wiki.sh         # собирает страницы wiki из docs/
    ├── scripts/provenance-check.sh # проверяет манифест бинарников перед релизом
    ├── scripts/*-lint.sh           # проверки, которые запускает CI (доступность, workflows, staging)
    ├── scripts/release-notes-body.sh  # тело релиза: changelog + баннер @Priv8_VD
    ├── ISSUE_TEMPLATE/             # шаблоны bug / feature
    └── PULL_REQUEST_TEMPLATE.md
```

## С чего начать

- **WebUI/UX или переводы:** `module/webroot/` (и `lang/`).
- **Логика резервного копирования/восстановления:** `module/scripts/helper.sh` и `module/scripts/worker.sh`.
- **Упаковка/CI:** `.github/`.

## Документация (docs/)

```
docs/                               # вся публичная документация
├── USER-GUIDE.md                   # руководство конечного пользователя
├── ARCHITECTURE.md                 # как VDBackup работает внутри
├── FILE-STRUCTURE.md               # этот файл
├── BINARIES.md                     # входящие бинарники: источник, версия, sha256
├── AI-AGENTS.md                    # заметки для ИИ-агентов, работающих с репозиторием
├── <code>/                         # 21 перевод (ar cs de es fa fr hi id it ja ko nl pl pt ru sv th tr uk vi zh)
│   ├── USER-GUIDE.md  ARCHITECTURE.md  FILE-STRUCTURE.md  BINARIES.md  AI-AGENTS.md
│   ├── SECURITY.md  CODE_OF_CONDUCT.md  CONTRIBUTING.md
│   └── RECOVERY.md  bug_report.md  feature_request.md  PULL_REQUEST_TEMPLATE.md
├── _tree-comments/                 # переведённые комментарии этого дерева, по языкам
└── screenshots/<code>/             # сгенерированные скриншоты WebUI, по языкам
```

<!-- doc-footer -->

---

> _Эта документация создана с помощью Claude (Anthropic) и поддерживается VD171. Исправления и улучшения приветствуются, см. [CONTRIBUTING.md](CONTRIBUTING.md)._
