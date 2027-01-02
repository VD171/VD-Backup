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

> **Languages:** [English](../BINARIES.md) · [العربية](../ar/BINARIES.md) · [Čeština](../cs/BINARIES.md) · [Deutsch](../de/BINARIES.md) · Español · [فارسی](../fa/BINARIES.md) · [Français](../fr/BINARIES.md) · [हिन्दी](../hi/BINARIES.md) · [Bahasa Indonesia](../id/BINARIES.md) · [Italiano](../it/BINARIES.md) · [日本語](../ja/BINARIES.md) · [한국어](../ko/BINARIES.md) · [Nederlands](../nl/BINARIES.md) · [Polski](../pl/BINARIES.md) · [Português](../pt/BINARIES.md) · [Русский](../ru/BINARIES.md) · [Svenska](../sv/BINARIES.md) · [ไทย](../th/BINARIES.md) · [Türkçe](../tr/BINARIES.md) · [Українська](../uk/BINARIES.md) · [Tiếng Việt](../vi/BINARIES.md) · [中文](../zh/BINARIES.md)

---

# Binarios incluidos: procedencia y auditoría

La privacidad y la seguridad no son opcionales en VDBackup. Una herramienta de copia de
seguridad se ejecuta como root sobre tus datos más personales, así que debes poder ver
exactamente qué se incluye dentro. Esta página documenta cada binario y biblioteca
precompilados que lleva el módulo, de dónde proviene cada uno y cómo verificar que no se coló
nada opaco.

## Principios

- **Nada opaco.** Cada binario y biblioteca incluidos son rastreables hasta un upstream público
   y con nombre, con la versión exacta y el SHA-256 registrados. Ningún blob se incluye sin una
  entrada que puedas comprobar.
- **Obtenido del upstream, nunca de un dispositivo.** Las herramientas nativas provienen del
  repositorio de paquetes oficial de Termux (los archivos `.deb` firmados en
  `packages.termux.dev/apt`), nunca copiadas de un Termux instalado en algún teléfono. Si falta una de esas
  herramientas, la compilación se detiene.
  La excepción es el programa `lz4`, que se compila desde su código fuente oficial.
- **Verificable.** Cada compilación toma los paquetes actuales del upstream y registra la versión exacta, la
   dirección y el SHA-256 que usó. Vuelve a obtener esas fuentes registradas y los valores coinciden,
   mientras el upstream mantenga disponible esa versión.
- **El rastro de auditoría se incluye con el módulo.** No está solo en el sitio web, viaja
  dentro del módulo instalado, en tu dispositivo, para que puedas auditar sin conexión.

## Qué se incluye, y de dónde

| Artefacto | Fuente | Cómo se compila |
|---|---|---|
| `bin/<abi>/` herramientas nativas (`tar`, `zstd`, `gzip`, `jq`, `rclone`, `restic`, `rsync`, `ssh`/`sftp`, `age`, `age-keygen`, `script`, `sqlite3`, `curl`, `openssl`) + su closure `lib/` | Repo apt oficial de **Termux** (`packages.termux.dev/apt`), paquetes `.deb` oficiales | `.github/scripts/build_bin.sh` descarga los archivos `.deb` + sus dependencias transitivas, los extrae y copia los binarios más solo las bibliotecas compartidas que cada uno necesita |
| `bin/<abi>/abx2xml`, `bin/<abi>/xml2abx` (alternativa del convertidor ABX) | Release de GitHub de **rhythmcache/android-xml-converter** (`ABX_RELEASE`, ELF estático) | descargado desde la release fijada por `build_bin.sh` |
| `bin/<abi>/mtproto-store` (CLI de almacén de objetos de Telegram) | Release de GitHub de **VictorGabriel7Dev/mtproto-store** (binario Go estático, asset por ABI) | descargado desde la release más reciente (alternativa fijada `MTPROTO_FALLBACK` cuando la API no es accesible) por `build_bin.sh`, con su propia entrada en `PROVENANCE.json` |
| `bin/<abi>/lz4` (herramienta de compresión lz4) | Archivo de código fuente oficial de **lz4/lz4** (<https://github.com/lz4/lz4>), release 1.12.0, fijado por SHA-256. El programa es GPL-2.0-or-later y su biblioteca es BSD-2-Clause | compilado desde el código fuente oficial con el Android NDK en el workflow de release, un ejecutable por ABI con su propia biblioteca enlazada estáticamente, con la URL de la fuente y el SHA-256 del archivo registrados en `PROVENANCE.json` |
| `companion.apk` (compañero opcional de Google Drive) | **Este repositorio**, `companion/` (Gradle/Kotlin) | compilado desde el código fuente por la CI y firmado con la clave del proyecto, no es un blob precompilado |
| `vdbackup_helper.dex` (ayudante de framework) | **Este repositorio**, `dex/src/` (Java) | compilado desde el código fuente por la CI con `javac` + `d8` |

Las tres primeras filas son binarios de terceros precompilados, las dos últimas se compilan
desde código fuente que vive en este repositorio y puede leerse y recompilarse.
La fila de `lz4` es código de terceros compilado desde su fuente oficial, no un binario precompilado.

> **Ediciones Full vs lite.** Las ediciones lite omiten solo `rclone` y `restic` (los dos binarios más grandes) para mantenerse pequeñas y los descargan bajo demanda (verificados por SHA-256) la primera vez que usas un destino en la nube o el modo de instantáneas, `rsync` y `ssh`/`sftp` siguen presentes, y cualquier otro binario listado arriba también está presente. Las ediciones Full traen `rclone` (proveedores de nube) y `restic` (instantáneas) integrados, así que nunca se descarga nada.

## El manifiesto en el dispositivo: `PROVENANCE.json`

`build_bin.sh` escribe un `bin/<abi>/PROVENANCE.json` por ABI. Al instalar, el módulo conserva
solo la ABI de tu dispositivo, de modo que ese archivo permanece en el dispositivo en
`/data/adb/modules/vdbackup/bin/<abi>/PROVENANCE.json`. Registra:

- `sources`: cada `.deb` de upstream (paquete, versión, URL completa, SHA-256 del `.deb`) y la
   release ABX (URL, SHA-256 del archivo).
   También se registra el archivo de código fuente de `lz4` (URL, SHA-256 del archivo).
- `files`: cada archivo realmente incluido bajo `bin/<abi>/` (ruta, tamaño, SHA-256).

Puedes leerlo en la WebUI (la pestaña **Acerca de** enlaza a él) o mediante la API de agente:

```sh
sh /data/adb/modules/vdbackup/scripts/helper.sh provenance
```

## Cómo verificar (paso a paso)

1. **Comprueba los archivos incluidos.** Calcula el hash de cada archivo bajo `bin/<abi>/` en tu
   dispositivo y compáralo con `files[].sha256` en `PROVENANCE.json`:
   ```sh
   cd /data/adb/modules/vdbackup/bin/<abi>
   sha256sum tar zstd jq rclone ... lib/*
   ```
2. **Comprueba los archivos frente al upstream.** Para cada entrada `sources[]`, descarga el `.deb`
   registrado desde su URL, confirma que su SHA-256 coincide con `deb_sha256`, extráelo y confirma que
   los binarios/bibliotecas que contiene producen los mismos valores incluidos. Los archivos `.deb`
   del repo de Termux se sirven, a su vez, desde el repositorio apt firmado de Termux.
   En el caso de `lz4`, la entrada apunta al archivo de código fuente, así que comprueba el SHA-256 de ese archivo y compílalo como en el paso 3.
3. **Recompila desde cero.** Ejecuta tú mismo `.github/scripts/build_bin.sh` (solo necesita `curl`,
   `ar`, `tar`, `xz`, `zstd`, `readelf`, además del Android NDK para compilar `lz4`) y compara la salida con lo que se incluyó.
   Los archivos cuyo upstream haya pasado a una versión más nueva desde ese release serán distintos.
4. **Compañero y dex.** Recompila `companion/` y `dex/` desde el código fuente, la firma del
   compañero es la clave del proyecto (SHA-256
   `F3:F8:2B:B9:2F:2C:69:A1:75:90:1D:40:BD:65:DD:A6:8F:2B:B5:88:69:77:F5:EA:8B:BA:AA:51:40:E5:25:2B`).

## Informar

Si algún archivo incluido no coincide con su fuente registrada, trátalo como un problema de
seguridad e infórmalo (consulta [SECURITY.md](SECURITY.md)). Esta es exactamente la clase de
discrepancia que este manifiesto existe para hacer visible.

<!-- doc-footer -->

---

> _Esta documentación se generó con Claude (Anthropic) y la mantiene VD171. Las correcciones y mejoras son bienvenidas, consulta [CONTRIBUTING.md](CONTRIBUTING.md)._
