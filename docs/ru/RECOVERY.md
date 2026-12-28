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

> **Languages:** [English](../../module/etc/RECOVERY.md) · [العربية](../ar/RECOVERY.md) · [Čeština](../cs/RECOVERY.md) · [Deutsch](../de/RECOVERY.md) · [Español](../es/RECOVERY.md) · [فارسی](../fa/RECOVERY.md) · [Français](../fr/RECOVERY.md) · [हिन्दी](../hi/RECOVERY.md) · [Bahasa Indonesia](../id/RECOVERY.md) · [Italiano](../it/RECOVERY.md) · [日本語](../ja/RECOVERY.md) · [한국어](../ko/RECOVERY.md) · [Nederlands](../nl/RECOVERY.md) · [Polski](../pl/RECOVERY.md) · [Português](../pt/RECOVERY.md) · Русский · [Svenska](../sv/RECOVERY.md) · [ไทย](../th/RECOVERY.md) · [Türkçe](../tr/RECOVERY.md) · [Українська](../uk/RECOVERY.md) · [Tiếng Việt](../vi/RECOVERY.md) · [中文](../zh/RECOVERY.md)

---

# VDBackup, восстановление резервной копии на ПК (Windows / macOS / Linux)

Ваши резервные копии VDBackup используют **стандартные форматы**, поэтому вы можете открыть их где угодно,
без этого модуля. Папка резервной копии содержит `manifest.json`, APK
(`*.apk.zst`) и архивы данных (`<item>.tar.zst`, `.tar.gz`, `.tar.lz4` или простой `.tar`),
опционально зашифрованные с завершающим `.age`. Копии специальных данных, папок и `/data/adb`
представляют собой такие же папки, архивы в них названы по своему содержимому.

**Если данные зашифрованы**, метаданные тоже зашифрованы, поэтому ничто из них не утекает к
тому, у кого есть только файлы. В этом случае папка также содержит `manifest.full.age` (полный
манифест) и два небольших файла `stub.*.age`. `manifest.json` в этом случае лишь крошечный
нечувствительный маркер, а настоящие сведения находятся в `manifest.full.age`. Всё переносимое
(архивы данных и `manifest.full.age`) расшифровывается только вашей **парольной фразой**, см.
шаг 1. Файлы `stub.dev.age` / `stub.pass.age` служат лишь кэшем списка модуля на устройстве. На ПК
их можно игнорировать.

## Инструменты, которые вам могут понадобиться

- **zstd**: https://github.com/facebook/zstd/releases  (macOS: `brew install zstd`, Linux: `apt install zstd`)
- **age** (только для файлов `.age`): https://github.com/FiloSottile/age/releases
- `tar` встроен в macOS, Linux и современные Windows 10/11.
- `gzip` встроен везде, для `.tar.gz` вам ничего дополнительно не нужно.
- **lz4** (только для `.tar.lz4`): https://github.com/lz4/lz4/releases
- **GNU tar** (только для Дифференциальной копии, macOS: `brew install gnu-tar`, затем используйте `gtar`).
- **restic** (только для копии в режиме Снимок): https://github.com/restic/restic/releases

## 1. Расшифровка (только если файл заканчивается на `.age`)

Парольная фраза (переносимый способ, работает на любом ПК только с вашей парольной фразой):

```
age -d -o data.tar.zst  data.tar.zst.age      # age will prompt for the passphrase
```

Сделайте то же самое для каждого файла `*.age` (APK и архивы данных). Если резервная копия
зашифрована, расшифруйте `manifest.full.age` таким же образом, чтобы прочитать полный манифест:

```
age -d -o manifest.json  manifest.full.age    # полный читаемый манифест
```

## 2. Разжатие + извлечение

`.tar.zst`:

```
zstd -d data.tar.zst            # -> data.tar
tar  -xf data.tar               # extracts the files
```

`.tar.gz`:

```
tar -xzf data.tar.gz
```

`.tar.lz4`:

```
lz4 -d data.tar.lz4 data.tar
tar -xf data.tar
```

`.tar` (сжатие выключено):

```
tar -xf data.tar
```

Файлы APK просто сжаты zstd (сам APK это ZIP):

```
zstd -d base.apk.zst            # -> base.apk  (обычный устанавливаемый APK)
```

## 3. Дифференциальные копии

Дифференциальная копия содержит только то, что изменилось после Полной копии, от которой она сделана.
Сначала извлеките Полную, затем поверх неё Дифференциальную, в ту же папку и с помощью GNU tar.
Параметр ниже заставляет tar применить и удаления:

```
tar --listed-incremental=/dev/null -xf full/data.tar
tar --listed-incremental=/dev/null -xf differential/data.tar
```

## 4. Копии, которые не являются папкой

- **Telegram:** каждая копия представляет собой один файл `.vdb.tar`. Извлеките его с помощью `tar -xf`, и вы
  получите папку, описанную выше.
- **Снимок (restic):** выведите список содержимого репозитория, затем восстановите нужный снимок по его id:

```
restic -r <repository> snapshots --tag vdbackup
restic -r <repository> restore <id> --target restored
```

- **Зеркало:** обычные файлы, скопированные как есть. Сжаты только APK (`*.apk.zst`).
- **Экспорт настроек:** `vdbackup-config-<date>.tar.zst.age`, открывается по шагам 1 и 2. Он содержит
  ваши сохранённые учётные данные, поэтому обращайтесь с ним как с паролем.

## Замечания

- Извлечённые файлы сохраняют свои относительные пути, контекст SELinux, uid/gid и режимы
  находятся внутри tar (и повторно применяются должным образом только при восстановлении на Android).
- `manifest.json` описывает точно, что собой представляет каждый файл, версию приложения и
  исходного владельца/контекст. Это источник истины. Для зашифрованной резервной копии полный
  манифест находится в `manifest.full.age` (расшифруйте его, как в шаге 1), а незашифрованный
  `manifest.json` служит лишь небольшим маркером и не несёт чувствительных данных.
- Ничего здесь не привязано к конкретному устройству: та же парольная фраза работает на любой
  машине.

<!-- doc-footer -->

---

> _Эта документация создана с помощью Claude (Anthropic) и поддерживается VD171. Исправления и улучшения приветствуются, см. [CONTRIBUTING.md](CONTRIBUTING.md)._
