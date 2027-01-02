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
  <b>Повне резервне копіювання та відновлення застосунків і даних із правами root, кероване повністю через WebUI.</b><br>
  Модуль KernelSU / APatch / Magisk. Без запиту "надати su", без перемикання <code>sucompat</code>.
</p>

<p align="center">
  <a href="https://github.com/VD171/VD-Backup/releases">Releases</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/uk-Home">Wiki</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/uk-USER-GUIDE">Посібник користувача</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/uk-AI-AGENTS">Агенти ШІ</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/uk-ARCHITECTURE">Архітектура</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/uk-BINARIES">Вбудовані бінарники</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/uk-CHANGELOG">Changelog</a> ·
  <a href="https://xdaforums.com/t/VD-Backup.4807267/">XDA thread</a>
</p>

> **Languages:** [English](README.md) · [العربية](README.ar.md) · [Čeština](README.cs.md) · [Deutsch](README.de.md) · [Español](README.es.md) · [فارسی](README.fa.md) · [Français](README.fr.md) · [हिन्दी](README.hi.md) · [Bahasa Indonesia](README.id.md) · [Italiano](README.it.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Nederlands](README.nl.md) · [Polski](README.pl.md) · [Português](README.pt.md) · [Русский](README.ru.md) · [Svenska](README.sv.md) · [ไทย](README.th.md) · [Türkçe](README.tr.md) · Українська · [Tiếng Việt](README.vi.md) · [中文](README.zh.md)

| Головна | Застосунки | Планування |
|:---:|:---:|:---:|
| <img src="docs/screenshots/uk/home-dark.png" alt="Головна" width="100%"> | <img src="docs/screenshots/uk/apps-dark.png" alt="Застосунки" width="100%"> | <img src="docs/screenshots/uk/schedule-dark.png" alt="Планування" width="100%"> |
| **Призначення** | **Налаштування** | **Журнал активності** |
| <img src="docs/screenshots/uk/destinations-dark.png" alt="Призначення" width="100%"> | <img src="docs/screenshots/uk/settings-dark.png" alt="Налаштування" width="100%"> | <img src="docs/screenshots/uk/activitylog-dark.png" alt="Журнал активності" width="100%"> |

---

## Навіщо

VDBackup це root **WebUI-модуль**, який робить резервні копії та відновлює ваші застосунки й
їхні дані **без застосунку-компаньйона для основних функцій**, бо модуль уже має root, і нема чого
"дозволяти". Він має на меті охопити все, що роблять популярні застосунки резервного копіювання,
в одному місці, з чистим WebUI.

Він задуманий як відкритий, root-native **наступник Swift Backup, Neo-Backup та
Android-DataBackup**: об'єднання того, що вони роблять, під ліцензією AGPLv3, і він навіть може
імпортувати наявні резервні копії Neo-Backup та Android-DataBackup, щоб ви могли перейти.

## Можливості

- **Застосунки:** APK (base + splits), дані застосунку (`/data/data`), дані під захистом пристрою
  (`/data/user_de`), зовнішні дані (`Android/data`), OBB, медіа.
- **Системні/спеціальні дані:** дозволи, AppOps та (за згодою) SSAID, де це дозволяє root.
- **Режими резервного копіювання:** **Повний** (портативний `tar.zst`), **Знімок** (інкрементний +
  версіонований, через `restic`), **Дзеркало** (синхронізація 1:1, через `rclone`/`rsync`) і **Диференціальний**
  (лише те, що змінилося від останнього Повного, у вигляді стандартного інкрементного `tar`, стисненого так само, як Повний).
- **Точне збереження:** контексти SELinux, uid/gid, режими, xattr і capabilities.
- **Стиснення:** none / lz4 / zstd / gzip (gzip = "режим сумісності", відкривається будь-де).
- **Шифрування:** опційне й портативне (`age` + парольна фраза), ніколи не
  прив'язане до апаратного забезпечення пристрою, тож резервна копія відновлюється на іншому пристрої або відкривається на ПК.
  Зашифрована резервна копія також запечатує свої метадані (дозволи, назву застосунку, список файлів), тож самі лише файли нічого не виказують, а WebUI все одно миттєво показує її у списку.
- **Призначення:** локальне сховище, SD-картка або USB-накопичувач, SFTP, SMB, WebDAV, FTP, S3 і понад 70
  інших (`rclone`), а також репозиторії `restic`. Опційно Google Drive через крихітний компаньйон за згодою.
- **Telegram:** робіть копії в приватному каналі Telegram як безлімітне хмарне сховище через MTProto, відновлення та видалення теж з WebUI.
- **Цілісність:** архіви даних перевіряються за маніфестом після кожного резервного копіювання, перевірка
  на пошкодження перечитує копії, які у вас уже є, а пробний запуск (dry-run) і тест відновлення дають
  змогу все перевірити, нічого не зачіпаючи.
- **Вибіркове та пакетне відновлення:** відновлюйте будь-яку підмножину елементів резервної копії,
  або оберіть кілька резервних копій і відновіть їх усі одразу, видаляйте резервні копії й ведіть
  журнал активності/аудиту кожної руйнівної дії.
- **Спеціальні резервні копії:** повідомлення (SMS/MMS/RCS), контакти й журнал дзвінків, Wi-Fi і Bluetooth,
  календар, шпалери, приватний DNS і (за згодою) повні системні налаштування, з опційним портативним
  експортом повідомлень, журналу дзвінків, контактів і календаря у JSON, який можна відкрити на ПК.
- **Системні файли (`/data/adb`):** резервне копіювання самого середовища root (модулів, їхніх
  даних і конфігурацій) усього цілком чи піддерева, яке ви обираєте в дереві файлів, причому
  кожен файл відновлюється з його початковим власником і контекстом SELinux, щоб root працював
  далі. Для досвідчених, лише те, що ви оберете.
- **Секрети на основі KeyStore:** виявляє застосунки, чиї логіни зберігаються за ключем Android
  KeyStore (AndroidX EncryptedSharedPreferences, flutter_secure_storage або будь-який
  застосунок, що володіє ключем), і переносить їхні ключі та облікові записи Android у
  зашифрованій копії або знімку. Відновлення повертає їх без перезавантаження й перевіряє кожен
  ключ, тож ви знаєте, чи потрібно входити знову. Розширене **сховище KeyStore** може зробити
  знімок усього keystore пристрою й відновити його на **тому самому програмному бекенді
  KeyMint** (TEESimulator, OhMyKeymint, TrickyStore), з автоматичними запобіжними знімками під
  час завантаження, завідомо робочими.
- **Планування + автоматизація:** повторювані завдання **резервного копіювання або відновлення**,
  націлені на один застосунок, набір чи всі встановлені вами застосунки, для одного чи кількох користувачів Android (включно з робочим профілем), з обрізанням за правилом keep-N, а також
  авторезервування за згодою під час встановлення/оновлення та список виключених застосунків.
- **Джерело встановлення:** відновлені застосунки за замовчуванням повідомляють Play Store як своє
  джерело встановлення (можна перемкнути), розширена опція за згодою також підробляє пакет-ініціатор і джерело.
- **Монтування системного застосунку:** монтуйте встановлений застосунок або відновіть збережений у
  резервній копії як системний без зачіпання справжнього розділу `/system` (systemless overlay-підмодуль,
  обізнаний з NoMount), з пропозицією та перевіркою приховати його за допомогою HMA-OSS і SUSFS.
- **Фоновий режим:** резервне копіювання/відновлення працюють відокремлено й переживають закриття
  WebUI, зі сповіщеннями про початок і завершення.
- **Міграція всередину:** імпортує наявні резервні копії Neo-Backup та Android-DataBackup,
  зокрема зашифровані паролем.

## Агенти ШІ

VDBackup створений так, щоб бути привітним до AI-асистентів та агентів, а не лише до людей.
Рушій говорить JSON (кожне дієслово `helper.sh` повертає єдиний об'єкт JSON), код, документація й
структура файлів викладені для машинного читання, а внески, зроблені за допомогою AI, розглядаються
й приймаються як будь-які інші. Агент може адмініструвати **кожну** дію модуля без інтерфейсу через
той самий API, який використовує WebUI. Див. **[docs/AI-AGENTS.md](docs/AI-AGENTS.md)** щодо повної
поверхні керування, і [CONTRIBUTING.md](CONTRIBUTING.md#ai-contributors-welcome), щоб зробити внесок.

## Встановлення

1. Завантажте найновіший `VD-Backup-<version>-<edition>.zip` із розділу [Releases](https://github.com/VD171/VD-Backup/releases) (Android 8.0 або новіший, видання описано нижче).
2. Прошийте його в менеджері KernelSU / APatch / Magisk, придатний до використання одразу, без перезавантаження.
3. Відкрийте **WebUI** модуля, щоб налаштувати й запустити резервне копіювання. Ось і все.

**Видання.** Шість zip на реліз. `universal-full`: усі архітектури й кожен бінарник вбудовано
(зокрема `rclone` для хмарних провайдерів, `restic` для знімків), повністю офлайн, нічого ніколи
не завантажується, будь-який пристрій, найбільший. `universal-lite`: усі архітектури без двох
найбільших бінарників (`rclone`, `restic`), найменший з тих, що працюють на будь-якому пристрої, усе одно робить локальні копії та локальне
Дзеркало без завантаження, і коли ви вперше використовуєте хмарне призначення (`rclone`) або режим
знімків (`restic`), він пропонує одноразово завантажити цей невеликий додаток під архітектуру
(перевірений за SHA-256) і кешує його, тож ці функції теж працюють. `<abi>-full`
(`arm64-v8a`, `armeabi-v7a`, `x86`, `x86_64`): одна архітектура з кожним вбудованим бінарником,
набагато менший за `universal-full`. Знаєте свою архітектуру -> оберіть `<abi>-full`, хочете один zip для будь-якого пристрою і не
проти одноразового завантаження для хмари чи знімків -> `universal-lite`, хочете все вбудоване з
нульовим завантаженням (офлайн / відновлення) -> повне видання. Див. [Releases](https://github.com/VD171/VD-Backup/releases).

Уперше тут? [Посібник користувача](docs/USER-GUIDE.md) проведе вас від встановлення до відновлення.

## Безпека

VDBackup працює з правами root і обробляє дані ваших застосунків і, за бажанням, ваші облікові дані та парольні фрази шифрування, резервна копія може містити конфіденційні дані, тож захистіть її парольною фразою та зберігайте в надійному місці. Облікові дані зберігаються у файлах, доступних лише root, у сховищі Android, зашифрованому обліковими даними й заблокованому до першого розблокування після перезавантаження. Шифрування резервних копій ніколи не прив'язане до апаратного забезпечення пристрою, тож саме парольна фраза захищає зашифровану копію. Повідомляйте про вразливість згідно з [SECURITY.md](SECURITY.md).

## Збирання

Модуль це shell + WebUI плюс статичні бінарники під кожну ABI (`tar`, `zstd`, `lz4`,
`rclone`, `rsync`, ssh, `restic`), зібрані для `armeabi-v7a`, `arm64-v8a`, `x86`,
`x86_64`. Див. [CONTRIBUTING.md](CONTRIBUTING.md) і робочі процеси CI.

## Портативність

Ваші резервні копії **не прив'язані до цього модуля**. Усе використовує стандартні формати
(`tar`, `gzip`, `zstd`, `lz4`, `age`, `restic`), які відкриваються на Windows, macOS і Linux
звичайними інструментами чи файловими менеджерами. Кожна зашифрована резервна копія постачається з
нотаткою **RECOVERY**, що містить точні команди для розшифрування й розпакування на ПК.

## Інкрементні оновлення (VDLU)

VDBackup постачається з рушієм **[VDLiveUpdate](https://github.com/VD171/VDLiveUpdate) (VDLU)** (вбудований у `vdlu/`): модуль оновлює себе, завантажуючи лише ті
файли, що змінилися (адресовані за вмістом блоби + підписаний `manifest.json`), замість повторного
завантаження всього `.zip`. Профіль **Hardened**: підпис ed25519 обов'язковий, а пониження версії
блокуються, повний `.zip` залишається дійсним як запасний варіант.

- **Live** (без перезавантаження майже для всього): оновлення застосовуються під час відкриття WebUI або у фоні під час завантаження через `service.sh`, і нічого не роблять, коли жоден feed недоступний. Ті кілька файлів, які Android читає лише під час завантаження, чекають наступного перезавантаження, і WebUI про це повідомляє.
- **Стан** у `/data/adb/vdbackup/vdlu/`, поза модулем, тож він переживає перепрошивку.
- **WebUI:** панель **Оновлення** зі спливним сповіщенням про прогрес і скасуванням. Автоматичні оновлення типово увімкнено, під час завантаження та відкриття WebUI, і їх можна вимкнути там само.

## Документація

- **[Wiki](https://github.com/VD171/VD-Backup/wiki/uk-Home)**: документація для перегляду онлайн.
- **[Посібник користувача](https://github.com/VD171/VD-Backup/wiki/uk-USER-GUIDE)**: від початку до кінця, від встановлення до відновлення.
- **[Агенти ШІ](https://github.com/VD171/VD-Backup/wiki/uk-AI-AGENTS)**: керуйте кожною дією без інтерфейсу через JSON API.
- **[Архітектура](https://github.com/VD171/VD-Backup/wiki/uk-ARCHITECTURE)** та **[Структура файлів](https://github.com/VD171/VD-Backup/wiki/uk-FILE-STRUCTURE)**: як це працює.
- **[Вбудовані бінарники](https://github.com/VD171/VD-Backup/wiki/uk-BINARIES)**: походження та SHA-256 кожного попередньо зібраного бінарника, для повного аудиту.
- **[Відновлення](https://github.com/VD171/VD-Backup/wiki/uk-RECOVERY)**: відкрийте та розшифруйте резервну копію на ПК, без модуля.
- **[Внесок](https://github.com/VD171/VD-Backup/wiki/uk-CONTRIBUTING)** та **[Безпека](https://github.com/VD171/VD-Backup/wiki/uk-SECURITY)**.
- **[Changelog](https://github.com/VD171/VD-Backup/wiki/uk-CHANGELOG)** та **[Кодекс поведінки](https://github.com/VD171/VD-Backup/wiki/uk-CODE_OF_CONDUCT)**.

<!-- /vd-docs -->

## Дивіться також

- **[COPG-VD](https://github.com/VD171/COPG-VD)**: глобальна підміна відбитка пристрою, для всього пристрою з охопленням за застосунками і з WebUI.
- **[VDdropbear](https://github.com/VD171/VD-dropbear)**: автономний демон SSH з root-правами (Dropbear).
- **[VDGoogle](https://github.com/VD171/VD-Google)**: ваші сервіси Google (RCS, Wallet, атестації Play Integrity) зчитуються на пристрої через root.
- **[VDInstaller](https://github.com/VD171/VD-Installer)**: безпроблемний інсталятор з root-правами для окремих, пакетних і розділених APK в обхід магазину, з перемикачем перевірки Play Protect і підміною джерела встановлення.
- **[VDInfos](https://github.com/VD171/VD-Infos)**: налагоджувач методів пристрою, який зчитує кожен елемент усіма методами, здатними його зчитати, і порівнює їх поряд.
- **[VDLiveUpdate](https://github.com/VD171/VDLiveUpdate)**: інкрементний рушій самооновлення без прошивки, вбудований у модулі KernelSU, APatch і Magisk.
- **[VDModules](https://github.com/VD171/VD-Modules)**: дім і каталог Android-екосистеми VD171.
- **[@VictorGabriel7Dev/build.prop](https://github.com/VictorGabriel7Dev/build.prop)**: набір даних відбитків `build.prop` пристроїв Pixel (форк [@T3SL4](https://github.com/0x11DFE)).
- **[@VictorGabriel7Dev/mtproto-store](https://github.com/VictorGabriel7Dev/mtproto-store)**: використовуйте Telegram як сховище об'єктів із крихітного Go CLI.

## Контакти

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

## Ліцензія

[GNU AGPL-3.0-or-later](LICENSE). Мережевий copyleft: якщо ви запускаєте змінену версію, навіть як
сервіс, ви мусите надати її вихідний код.

## Торгові марки

VDBackup: незалежний, неофіційний проєкт. Він не пов'язаний із Google LLC чи будь-яким іншим виробником, не схвалений і не спонсорований ними. "Google Drive", "Android" та пов'язані назви й логотипи є торговими марками їхніх відповідних власників. VDBackup працює на вашому пристрої й вивантажує лише до призначень, які ви налаштуєте.

## Теги

`android` `backup` `restore` `app-data` `migration` `neo-backup` `databackup` `kernelsu` `apatch` `magisk` `webui` `root` `tar` `zstd` `restic` `rclone` `age` `encryption` `ssaid` `appops` `on-device` `agpl` `ai-friendly` `telegram` `rcs` `vdbackup`

---

📣 **Приєднуйтесь до каналу для оновлень:** @Priv8_VD https://t.me/Priv8_VD
