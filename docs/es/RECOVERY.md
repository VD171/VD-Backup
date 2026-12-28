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

> **Languages:** [English](../../module/etc/RECOVERY.md) · [العربية](../ar/RECOVERY.md) · [Čeština](../cs/RECOVERY.md) · [Deutsch](../de/RECOVERY.md) · Español · [فارسی](../fa/RECOVERY.md) · [Français](../fr/RECOVERY.md) · [हिन्दी](../hi/RECOVERY.md) · [Bahasa Indonesia](../id/RECOVERY.md) · [Italiano](../it/RECOVERY.md) · [日本語](../ja/RECOVERY.md) · [한국어](../ko/RECOVERY.md) · [Nederlands](../nl/RECOVERY.md) · [Polski](../pl/RECOVERY.md) · [Português](../pt/RECOVERY.md) · [Русский](../ru/RECOVERY.md) · [Svenska](../sv/RECOVERY.md) · [ไทย](../th/RECOVERY.md) · [Türkçe](../tr/RECOVERY.md) · [Українська](../uk/RECOVERY.md) · [Tiếng Việt](../vi/RECOVERY.md) · [中文](../zh/RECOVERY.md)

---

# VDBackup, recuperar un backup en un PC (Windows / macOS / Linux)

Tus backups de VDBackup usan **formatos estándar**, así que puedes abrirlos en cualquier parte,
sin este módulo. Una carpeta de backup contiene un `manifest.json`, los APK
(`*.apk.zst`) y los archivos de datos (`<item>.tar.zst`, `.tar.gz`, `.tar.lz4` o
`.tar` plano), opcionalmente cifrados con una `.age` al final. Las copias especiales, de carpeta y de
`/data/adb` son el mismo tipo de carpeta, con archivos nombrados según lo que contienen.

**Si los datos están cifrados**, los metadatos también lo están, así que nada de ellos se
filtra a quien solo tenga los archivos. La carpeta entonces contiene además `manifest.full.age`
(el manifest completo) y dos pequeños archivos `stub.*.age`. En ese caso `manifest.json` es solo
un marcador diminuto no sensible, y los detalles reales están en `manifest.full.age`. Todo lo
portable (los archivos de datos y `manifest.full.age`) se descifra con solo tu **frase de
contraseña**, ver el paso 1. Los archivos `stub.dev.age` / `stub.pass.age` son solo la caché de
listado en el dispositivo del módulo. Puedes ignorarlos en un PC.

## Herramientas que podrías necesitar

- **zstd**: https://github.com/facebook/zstd/releases  (macOS: `brew install zstd`, Linux: `apt install zstd`)
- **age** (solo para archivos `.age`): https://github.com/FiloSottile/age/releases
- `tar` está integrado en macOS, Linux y Windows 10/11 modernos.
- `gzip` está integrado en todas partes, para `.tar.gz` no necesitas nada extra.
- **lz4** (solo para `.tar.lz4`): https://github.com/lz4/lz4/releases
- **GNU tar** (solo para una copia Diferencial, macOS: `brew install gnu-tar`, luego usa `gtar`).
- **restic** (solo para una copia Snapshot): https://github.com/restic/restic/releases

## 1. Descifrar (solo si el archivo termina en `.age`)

Frase de contraseña (la vía portable, funciona en cualquier PC con solo tu frase de contraseña):

```
age -d -o data.tar.zst  data.tar.zst.age      # age will prompt for the passphrase
```

Haz lo mismo para cada archivo `*.age` (APK y archivos de datos). Si el backup está cifrado,
descifra `manifest.full.age` de la misma forma para leer el manifest completo:

```
age -d -o manifest.json  manifest.full.age    # the full, readable manifest
```

## 2. Descomprimir + extraer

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

`.tar` (compresión desactivada):

```
tar -xf data.tar
```

Los APK son solo archivos APK (ZIP) comprimidos con zstd:

```
zstd -d base.apk.zst            # -> base.apk  (a normal installable APK)
```

## 3. Copias Diferenciales

Una Diferencial contiene solo lo que cambió desde la copia Completa a partir de la que se hizo. Extrae
primero la Completa y luego la Diferencial encima, en la misma carpeta y con GNU tar. La opción de abajo
hace que tar aplique también los borrados:

```
tar --listed-incremental=/dev/null -xf full/data.tar
tar --listed-incremental=/dev/null -xf differential/data.tar
```

## 4. Copias que no son una carpeta

- **Telegram:** cada copia es un único archivo `.vdb.tar`. Extráelo con `tar -xf` y obtienes la carpeta
  descrita arriba.
- **Snapshot (restic):** lista lo que contiene el repositorio y luego restaura una por su id:

```
restic -r <repository> snapshots --tag vdbackup
restic -r <repository> restore <id> --target restored
```

- **Espejo:** archivos normales, copiados tal cual. Solo los APK están comprimidos (`*.apk.zst`).
- **Exportación de la configuración:** `vdbackup-config-<date>.tar.zst.age`, se abre con los pasos 1 y 2.
  Contiene tus credenciales guardadas, así que trátalo como una contraseña.

## Notas

- Los archivos extraídos conservan sus rutas relativas, el contexto SELinux, uid/gid y modos
  están dentro del tar (y se reaplican correctamente solo cuando restauras en Android).
- `manifest.json` describe exactamente qué es cada archivo, la versión de la app y el
  propietario/contexto original. Es la fuente de verdad. Para un backup cifrado, el manifest
  completo es `manifest.full.age` (descífralo como en el paso 1), y el `manifest.json` en texto
  claro es solo un marcador pequeño y no contiene datos sensibles.
- Nada aquí está atado a un dispositivo específico: la misma frase de contraseña funciona en cualquier
  máquina.

<!-- doc-footer -->

---

> _Esta documentación se generó con Claude (Anthropic) y la mantiene VD171. Las correcciones y mejoras son bienvenidas, consulta [CONTRIBUTING.md](CONTRIBUTING.md)._
