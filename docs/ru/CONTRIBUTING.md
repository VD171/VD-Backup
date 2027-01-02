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

> **Languages:** [English](../../CONTRIBUTING.md) · [العربية](../ar/CONTRIBUTING.md) · [Čeština](../cs/CONTRIBUTING.md) · [Deutsch](../de/CONTRIBUTING.md) · [Español](../es/CONTRIBUTING.md) · [فارسی](../fa/CONTRIBUTING.md) · [Français](../fr/CONTRIBUTING.md) · [हिन्दी](../hi/CONTRIBUTING.md) · [Bahasa Indonesia](../id/CONTRIBUTING.md) · [Italiano](../it/CONTRIBUTING.md) · [日本語](../ja/CONTRIBUTING.md) · [한국어](../ko/CONTRIBUTING.md) · [Nederlands](../nl/CONTRIBUTING.md) · [Polski](../pl/CONTRIBUTING.md) · [Português](../pt/CONTRIBUTING.md) · Русский · [Svenska](../sv/CONTRIBUTING.md) · [ไทย](../th/CONTRIBUTING.md) · [Türkçe](../tr/CONTRIBUTING.md) · [Українська](../uk/CONTRIBUTING.md) · [Tiếng Việt](../vi/CONTRIBUTING.md) · [中文](../zh/CONTRIBUTING.md)

---

# Вклад в VDBackup

Спасибо за помощь! VDBackup задуман так, чтобы в него было легко вносить вклад. Это руководство
подскажет, где что находится, и немногочисленные соглашения, которых мы придерживаемся.

## Проект с высоты птичьего полёта

VDBackup это **WebUI-модуль KernelSU/APatch/Magisk**: shell-скрипты, WebUI на vanilla-JS
и статические бинарники для каждого ABI. Для основных функций приложение не требуется. См.
[ARCHITECTURE.md](ARCHITECTURE.md) и [docs/FILE-STRUCTURE.md](FILE-STRUCTURE.md).

Это открытый, root-нативный **преемник Swift Backup, Neo-Backup и
Android-DataBackup**: объединение их функций под AGPLv3, с импортом существующих
резервных копий Neo-Backup и Android-DataBackup, чтобы люди могли мигрировать.

## Участники-ИИ приветствуются

ИИ-ассистенты и агенты здесь полноправные участники, а не что-то второстепенное.

- Проект создан машиночитаемым: каждый глагол `helper.sh` печатает единственный
  JSON-объект, движок написан на обычном POSIX shell, а раскладка файлов задокументирована в
  [docs/FILE-STRUCTURE.md](FILE-STRUCTURE.md).
- Агент может администрировать **любой** контент и действие модуля headless через
  этот JSON API, вся поверхность управления, глаголы и правила безопасности описаны в
  [docs/AI-AGENTS.md](AI-AGENTS.md).
- Патчи, созданные с помощью ИИ, рассматриваются и принимаются на тех же условиях, что и любые другие, по
  корректности, ясности и соглашениям ниже, а не по тому, кто (или что) их написал.
- Если вы управляете VDBackup из агента, используйте JSON-вывод `helper.sh` как
  контракт, не парсите WebUI.
- Планка одинакова для всех: реальные функции никогда не ослабляются, секреты и данные устройства
  никогда не попадают в репозиторий (см. строгий [.gitignore](../../.gitignore)), а изменяющие
  действия остаются подтверждёнными и запротоколированными.

## Настройка окружения разработки

- Для тестирования вам нужно устройство/эмулятор с root (KernelSU, APatch или Magisk).
- Соберите прошиваемый zip: один раз запустите `.github/scripts/build_bin.sh` (нативные инструменты,
  нужен Android NDK 29.0.14206865 и переменная `NDK` с путём к его папке) и
  `dex/build.sh` (помощник фреймворка), затем `cd module && zip -r9 ../VD-Backup-dev.zip .`
  и прошейте его.
- WebUI находится в `module/webroot/` (откройте его из root-менеджера). Бэкенд состоит из
  `module/scripts/helper.sh` (диспетчер) и `module/scripts/worker.sh` (отсоединённый движок),
  общий код лежит в `module/scripts/common.sh`.
- Нативные бинарники находятся в `module/bin/<abi>/` и производятся CI
  (`.github/scripts/build_bin.sh`), обычно вы не пересобираете их вручную.

## Соглашения

- **Каждый исходный файл** (`.sh`, `.js`, `.css`, `.html`, `.svg`, `.yml`) начинается с
  баннера-заголовка проекта (скопируйте его из любого существующего файла). Без исключений.
- **Код и комментарии на английском.** Комментарии держите минимальными и только там, где нужно.
- **Никаких em-dash или en-dash**, всегда используйте обычный дефис `-`.
- WebUI написан на **vanilla JS** (логика приложения в `scripts.js`), без фреймворков. Обращайтесь к root только через
  обёртку `helper(verb, args)` и экранируйте каждое интерполируемое значение.
- **Никогда не ослабляйте** реальную функцию (например, сохранение SELinux/uid/gid/режимов).
- Изменяющие действия (восстановление, удаление) должны запрашивать подтверждение и писать журнал аудита.

## Интернационализация (i18n)

- UI-строки находятся в `module/webroot/lang/`. Английский служит каноническим запасным вариантом
  (`en.js` + `en.json`), остальные 21 язык лежат в `<code>.json`.
- Чтобы добавить или изменить строку: отредактируйте `en.js` **и** `en.json`, затем обновите каждый
  `<code>.json`. Правка видимой надписи означает обновление **всех** языковых файлов и
  **всех** `README.<code>.md`.
- Переводы хранятся в обычном JSON, это отличный первый вклад. См. список языков в
  `module/webroot/i18n.js`.

## Коммиты и PR

- Держите PR сфокусированными. Описывайте что и зачем.
- Подписывайте свои коммиты (DCO): `git commit -s` (добавляет `Signed-off-by:`).
- CI должен оставаться зелёным. Будьте доброжелательны в ревью, см. [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).

## Хорошие первые задачи

Ищите метки `good first issue` и `help wanted`. Переводы, документация, новые
пресеты назначений `rclone` и полировка WebUI, всё это отличные отправные точки.

<!-- doc-footer -->

---

> _Эта документация создана с помощью Claude (Anthropic) и поддерживается VD171. Исправления и улучшения приветствуются, см. [CONTRIBUTING.md](CONTRIBUTING.md)._
