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

> **Languages:** [English](../USER-GUIDE.md) · [العربية](../ar/USER-GUIDE.md) · [Čeština](../cs/USER-GUIDE.md) · [Deutsch](../de/USER-GUIDE.md) · Español · [فارسی](../fa/USER-GUIDE.md) · [Français](../fr/USER-GUIDE.md) · [हिन्दी](../hi/USER-GUIDE.md) · [Bahasa Indonesia](../id/USER-GUIDE.md) · [Italiano](../it/USER-GUIDE.md) · [日本語](../ja/USER-GUIDE.md) · [한국어](../ko/USER-GUIDE.md) · [Nederlands](../nl/USER-GUIDE.md) · [Polski](../pl/USER-GUIDE.md) · [Português](../pt/USER-GUIDE.md) · [Русский](../ru/USER-GUIDE.md) · [Svenska](../sv/USER-GUIDE.md) · [ไทย](../th/USER-GUIDE.md) · [Türkçe](../tr/USER-GUIDE.md) · [Українська](../uk/USER-GUIDE.md) · [Tiếng Việt](../vi/USER-GUIDE.md) · [中文](../zh/USER-GUIDE.md)

---

# Guía de usuario de VDBackup

Un recorrido completo y amigable por VDBackup, desde instalar el módulo hasta hacer
tu primer backup, restaurarlo, enviarlo a la nube, programarlo, y abrirlo
en un PC años después. Si has usado antes Swift Backup, Neo-Backup o
Android-DataBackup, esto te resultará familiar, solo que todo ocurre en un
único lugar, sin nada que "permitir".

## Tabla de contenidos

- [1. Qué es VDBackup](#1-qué-es-vdbackup)
- [2. Requisitos](#2-requisitos)
- [3. Instalación y primera ejecución](#3-instalación-y-primera-ejecución)
- [4. Recorrido por la WebUI](#4-recorrido-por-la-webui)
- [5. Hacer un backup](#5-hacer-un-backup)
  - [5.1 Elegir qué respaldar](#51-elegir-qué-respaldar)
  - [5.2 Modos de backup: Completa, Snapshot, Espejo, Diferencial](#52-modos-de-backup-completa-snapshot-espejo-diferencial)
  - [5.3 Compresión](#53-compresión)
  - [5.4 Cifrado](#54-cifrado)
  - [5.5 Verificar tras la copia y simulación](#55-verificar-tras-la-copia-y-simulación)
  - [5.6 Copias especiales (mensajes, registro de llamadas, Wi-Fi, Bluetooth, calendario, fondo de pantalla, DNS, ajustes del sistema)](#56-copias-especiales-mensajes-registro-de-llamadas-wi-fi-bluetooth-calendario-fondo-de-pantalla-dns-ajustes-del-sistema)
  - [5.7 Copias independientes de carpetas y archivos](#57-copias-independientes-de-carpetas-y-archivos)
  - [5.8 Archivos de sistema (/data/adb)](#58-archivos-de-sistema-dataadb)
  - [5.9 Secretos de la app ligados al dispositivo (KeyStore)](#59-secretos-de-la-app-ligados-al-dispositivo-keystore)
  - [5.10 Bóveda KeyStore (avanzado)](#510-bóveda-keystore-avanzado)
  - [5.11 Comprobar si los backups guardados están corruptos (revisión de integridad)](#511-comprobar-si-los-backups-guardados-están-corruptos-revisión-de-integridad)
  - [5.12 Importar datos especiales a otro dispositivo](#512-importar-datos-especiales-a-otro-dispositivo)
- [6. Restaurar un backup](#6-restaurar-un-backup)
- [7. Destinos: local y remoto](#7-destinos-local-y-remoto)
  - [7.1 Copia de tu configuración](#71-copia-de-tu-configuración)
- [8. Programación y retención](#8-programación-y-retención)
- [9. Migrar a VDBackup: importar Neo-Backup y Android-DataBackup](#9-migrar-a-vdbackup-importar-neo-backup-y-android-databackup)
- [10. SSAID (ANDROID_ID del dispositivo)](#10-ssaid-android_id-del-dispositivo)
- [11. Portabilidad: abrir backups en un PC](#11-portabilidad-abrir-backups-en-un-pc)
- [12. Manejar VDBackup desde un asistente de IA](#12-manejar-vdbackup-desde-un-asistente-de-ia)
- [13. Resolución de problemas y FAQ](#13-resolución-de-problemas-y-faq)
- [14. Desinstalar](#14-desinstalar)

---

## 1. Qué es VDBackup

VDBackup es un módulo root con una WebUI integrada que respalda y restaura tus apps
y sus datos. Está diseñado como el sucesor abierto y root-native de Swift Backup,
Neo-Backup y Android-DataBackup: busca hacer la unión de lo que esas herramientas hacen, en
un único lugar, e incluso puede importar tus backups existentes de Neo-Backup y de
Android-DataBackup para que puedas migrar sin perder nada.

La diferencia clave respecto a una app de backup común: VDBackup corre **enteramente desde la
WebUI de tu gestor de root**, y el módulo ya es root. No hay app compañera que
instalar para las funciones principales, ningún prompt de "conceder su" que aprobar, y nada
que activar. Abres la WebUI, eliges qué respaldar, y lo ejecutas.

Todo lo que VDBackup produce usa **formatos estándar** (tar, gzip, zstd, lz4, age,
restic), así que tus backups nunca quedan atados al módulo y nunca quedan ligados a tu
dispositivo específico. Ve la [sección 11](#11-portabilidad-abrir-backups-en-un-pc).

## Capturas de pantalla

| Inicio | Apps | Programación |
|:---:|:---:|:---:|
| ![Inicio](../screenshots/es/home-dark.png) | ![Apps](../screenshots/es/apps-dark.png) | ![Programación](../screenshots/es/schedule-dark.png) |
| **Destinos** | **Ajustes** | **Registro de actividad** |
| ![Destinos](../screenshots/es/destinations-dark.png) | ![Ajustes](../screenshots/es/settings-dark.png) | ![Registro de actividad](../screenshots/es/activitylog-dark.png) |

## 2. Requisitos

- **Un dispositivo Android rooteado** gestionado por **KernelSU**, **APatch** o **Magisk**.
  VDBackup se instala como un módulo desde ese gestor.
- **Android 8.0 o posterior.**
- Suficiente almacenamiento libre para tus backups (los backups locales viven en `/sdcard/VDBackup`, ve la
  [sección 3](#3-instalación-y-primera-ejecución)).
- Nada más. El módulo empaqueta los binarios que necesita (tar, zstd, age, rclone, rsync, ssh, restic y
  algunos más, la edición **lite** descarga rclone y restic en el primer uso), así que **el backup y la
  restauración locales funcionan totalmente offline**.

Algunos extras finos (AppOps, SSAID, algunos bits privilegiados de sistema) dependen del
framework de Android, el módulo los maneja internamente, con un fallback en shell puro, y
degradan sin fallar cuando no están disponibles en tu dispositivo.

## 3. Instalación y primera ejecución

1. Descarga el zip del release más reciente (`VD-Backup-<ver>-<edition>.zip`, mira abajo cuál).
2. En tu gestor KernelSU / APatch / Magisk, flashea el zip del módulo como cualquier otro
   módulo.
3. Es usable de inmediato, **sin necesidad de reboot**. (Solo algunas restauraciones piden uno,
   como SSAID, los datos especiales y la bóveda KeyStore, y cada sección lo indica.)
4. Abre la **WebUI** del módulo desde el gestor. Esa es la interfaz entera.

**Qué edición descargar.** Cada release viene como varias ediciones de zip flasheables, así que descargas solo lo que necesitas. Elige una:

- **`VD-Backup-<ver>-universal-full.zip`**: todas las arquitecturas de CPU y todos los binarios integrados, incluidos `rclone` (proveedores de nube: Google Drive, S3 y más de 70 backends de rclone) y `restic` (snapshots deduplicados). Totalmente sin conexión, nunca se descarga nada. Funciona en cualquier dispositivo. La descarga más grande.
- **`VD-Backup-<ver>-universal-lite.zip`**: todas las arquitecturas, pero **sin** los dos binarios más grandes (`rclone` y `restic`). El zip más pequeño que funciona en cualquier dispositivo, sigue haciendo copias locales y un **Espejo** local sin ninguna descarga, con cifrado `age` portable. La primera vez que uses un destino en la nube (`rclone`) o el modo de snapshots (`restic`), la WebUI ofrece descargar ese pequeño complemento específico de la arquitectura una sola vez (verificado por SHA-256) y lo guarda en caché, después esas funciones también funcionan.
- **`VD-Backup-<ver>-<abi>-full.zip`** (una de `arm64-v8a`, `armeabi-v7a`, `x86`, `x86_64`), una sola arquitectura con todos los binarios integrados (las mismas funciones que `universal-full` pero solo para la arquitectura de tu dispositivo, así que mucho más pequeña). En un teléfono ARM es la descarga más pequeña de todas.

Si conoces la arquitectura de tu dispositivo y quieres todo integrado, elige la **`<abi>-full`** que corresponda (la mayoría de los teléfonos son **`arm64-v8a`**). Si quieres un solo zip que funcione en cualquier dispositivo y no te importa una descarga única, verificada por SHA-256, la primera vez que uses proveedores de nube (`rclone`) o snapshots (`restic`), elige **`universal-lite`**. Si quieres todo integrado sin ninguna descarga (sin conexión / recuperación) y no estás seguro de la arquitectura, elige una edición **full**. Al instalar, el módulo conserva solo la arquitectura de tu dispositivo, sin importar la edición que flashees.

En la primera ejecución el módulo siembra una configuración por defecto (solo si aún no existe
ninguna), así que tus ajustes se preservan a través de las actualizaciones del módulo.

**Dónde vive el estado.** Los datos de trabajo de VDBackup (tu configuración, trabajos agendados,
destinos guardados, logs y traza de auditoría, y área de staging) viven bajo:

```
/data/adb/vdbackup/
```

Las contraseñas, las frases de contraseña, los inicios de sesión de nube y la clave del dispositivo se guardan
aparte, en `/data/misc_ce/0/vdbackup`, que permanece bloqueado hasta que desbloqueas el dispositivo por primera
vez tras reiniciar.

**Dónde viven los backups.** Los backups en sí se escriben en almacenamiento visible al usuario y
cifrado por credencial (así que solo son legibles tras desbloquear el dispositivo, y
sobreviven a la desinstalación del módulo), una carpeta por usuario de Android:

```
/sdcard/VDBackup/            (= /data/media/<user>/VDBackup)
```

Ten esto en mente por dos razones: los backups ocupan espacio bajo `/sdcard/VDBackup`, y
`/data/adb/vdbackup/logs/` es donde miras si algo sale mal.

## 4. Recorrido por la WebUI

La WebUI está organizada en unas cuantas pestañas:

- **Apps**: se abre con un resumen de tus backups (apps, backups, carpetas y trabajos programados) y una barra
  de almacenamiento de cuánto espacio usan frente al libre. Debajo está la lista de apps instaladas (de usuario
  y de sistema), cada una mostrada con su nombre
  real, su nombre de paquete, y su ícono (los íconos cargan bajo demanda y se cachean, así que la
  lista se mantiene responsiva). El botón en una fila respalda la app, tocar la fila abre el
  historial de backups de esa app, donde puedes restaurar cualquier backup anterior. Puedes
  filtrar la lista por **estado de backup**, sin backup, con backup, o actualizada desde su
  último backup, y cada fila lleva una pequeña insignia de su estado, así que las apps que
  todavía necesitan un backup, o uno fresco tras una actualización, son fáciles de encontrar.
  **Seleccionar** respalda varias apps a la vez.
- **Copias**: los backups que ya tienes, cada uno mostrando el nombre de la app en una línea y el
  paquete en la siguiente. Toca un backup para ver sus detalles completos (versión, fecha, tamaño,
  items incluidos, conteos de permisos, y el dispositivo del que vino). Aquí también es donde
  restauras, corres un restore-test, borras un backup, o importas backups de Neo-Backup o de
  Android-DataBackup. También puedes dar a un backup un nombre y etiquetas y buscar por ellos, y **Fijar** uno
  para que la retención keep-N nunca lo elimine.
- **Destinos**: gestiona a dónde van los backups: almacenamiento local más cualquier
  destino remoto que agregues (ve la [sección 7](#7-destinos-local-y-remoto)). Puedes
  probar un destino aquí antes de depender de él.
- **Ajustes**: un selector de tema (Sistema, Oscuro o Claro), un selector de color de acento (preajustes, un color
  personalizado, o restablecer) y un selector de idioma (la interfaz se muestra de derecha a izquierda para árabe y persa), un control deslizante de escala de la interfaz que arrastras para
  reescalar toda la interfaz (encabezado, contenido y navegación inferior juntos) de 85% a 120% (100% es el valor predeterminado),
  para pantallas de diferentes densidades de píxeles, valores por defecto para nuevos
  trabajos (compresión por defecto, verify activado/desactivado, cifrado por defecto), la política de red para
  transferencias de nube (ve la [sección 7](#7-destinos-local-y-remoto)), la copia automática y la lista de apps excluidas,
  la opción de origen de instalación, una frase de contraseña predeterminada, ajustes predefinidos, la comprobación de
  corrupción de las copias, la exportación de la configuración y un restablecimiento. Los ajustes de
  activado/desactivado usan interruptores de estilo Android.
- **Programación**: tus trabajos agendados, el formulario para añadir uno, y el registro de actividad (ve la
  [sección 8](#8-programación-y-retención)).
- **Actualizaciones**: el actualizador propio del módulo y sus opciones, más **Buscar actualizaciones**, que
  informa si se ha publicado una versión más nueva. El actualizador descarga solo los archivos que cambiaron y
  los aplica sin flashear. Se ejecuta por sí solo al arrancar y al abrir la WebUI, y puedes desactivar ambas
  cosas aquí. Flashear un zip más nuevo en tu gestor de root también funciona.
- **Acerca de**: versión, enlaces, los módulos VD relacionados (Ver también) y el manifiesto de auditoría de los
  binarios empaquetados.

La app también busca por su cuenta una versión más nueva cada vez que la abres (como máximo una vez por hora) y muestra el aviso de actualización en la pestaña **Actualizaciones** solo cuando hay una, permanece en silencio si está al día o sin conexión.

Las confirmaciones y los mensajes usan diálogos en la app (no los viejos pop-ups del sistema), y un
restore o import te pide que reconozcas que sobrescribe los datos actuales de la app antes
de proceder.

Los backups y restauraciones corren **desacoplados** como un proceso root en segundo plano. Puedes cerrar
la WebUI, o incluso cerrar el gestor de root, y la operación sigue. Cuando vuelves,
la WebUI se reacopla y muestra el progreso en vivo con un label de fase localizado. Para un
trabajo en curso el card de progreso también muestra la velocidad de transferencia en vivo y el
tiempo restante estimado, más un contador de ítems (por ejemplo "12 de 40") con el nombre del
ítem actual. En
ROMs que exponen notificaciones de shell también recibes una notificación de Android cuando un trabajo
empieza y termina, de cualquier forma el card de progreso en la app es el indicador fiable.

## 5. Hacer un backup

El flujo básico: abre **Apps**, elige una app, selecciona qué incluir, elige un modo,
fija la compresión y (opcionalmente) el cifrado, luego ejecuta. El progreso aparece en vivo y una
notificación te avisa cuando termina.

Mientras se ejecuta un backup o una restauración, su tarjeta de progreso tiene un botón **Cancelar**. Cancelar un backup lo detiene y elimina cualquier copia parcial que hubiera empezado, de modo que no queda nada escrito a medias. Cancelar una restauración también la detiene, pero la app puede quedar parcialmente restaurada, así que VDBackup te avisa primero, ejecuta la restauración de nuevo para terminarla. En ambos casos la operación se informa después como cancelada, nunca se queda colgada.

En el diálogo de copia también puedes elegir el **destino** de esta copia, almacenamiento local o cualquier destino en la nube/remoto que hayas añadido, sin cambiar antes el destino predeterminado en Ajustes.

VDBackup ejecuta dos salvaguardas automáticas durante una copia, ambas activadas por defecto en Ajustes. **"Pausar para enfriar cuando el dispositivo se calienta"** deja respirar a un trabajo largo y espera a que el dispositivo se enfríe si está realmente caliente, así una copia grande nunca sobrecalienta el teléfono, solo cambia el ritmo, nunca la fidelidad. **"Comprobar el espacio libre antes de una copia por lotes"** estima lo que necesitará una copia de varias apps y se detiene al inicio, en vez de a medio camino, si el almacenamiento no la aguantara.

Algunos interruptores más en Ajustes afinan cómo se ejecutan las copias. **"Incluir las cachés de las apps en las copias"** está desactivado por defecto, porque la app reconstruye sus cachés y solo hacen la copia más grande. **"Límite de tiempo por app en un lote (segundos)"** omite una app que tarda demasiado para que el resto del lote continúe (1800 por defecto, 0 lo desactiva). **"Reabrir las apps tras una copia"** vuelve a abrir la app después de una copia individual si estaba en ejecución antes.

### 5.1 Elegir qué respaldar

Para cada app puedes incluir cualquier combinación de estos items:

| Item | Qué es |
|------|-----------|
| **APK** | La app instalada en sí (APK base + cualquier split APK). |
| **data** | Los datos privados de la app (`/data/data`). Estos son los "datos de la app" habituales. |
| **device-protected data** | Almacenamiento direct-boot / device-protected (`/data/user_de`). Algunas apps guardan ajustes aquí. |
| **external** | Los datos externos de la app bajo `Android/data`. |
| **OBB** | Los archivos de expansión OBB de la app (`Android/obb`), usados por algunos juegos. |
| **media** | El media de la app bajo `Android/media`. |

Un buen valor por defecto para "respaldar esta app por completo" es incluirlos todos. Si
solo quieres los datos (por ejemplo para mover un save de un juego), puedes deseleccionar el APK y los
grandes items OBB/media.

VDBackup también preserva las cosas que hacen fiel a una restauración: contextos SELinux,
ownership uid/gid, modos de archivo, atributos extendidos (xattr) y capabilities.

Algunas ROM permiten bloquear la red a una sola app. **Incluir la política de red por aplicación** en Ajustes
respalda esa elección y la aplica de nuevo al restaurar. Es opcional y está desactivado por defecto, como el
SSAID.

### 5.2 Modos de backup: Completa, Snapshot, Espejo, Diferencial

VDBackup ofrece cuatro modos. La WebUI preselecciona **Completa**, que es la elección correcta
para la mayoría de la gente.

- **Completa**: un backup completo, autocontenido y portable escrito como `tar.zst` (o
  la compresión que elijas). Cada ejecución produce un backup standalone que puedes copiar
  a cualquier lugar y abrir en un PC. Mejor para: un snapshot limpio y portable de una app que puedes
  archivar y mover por ahí. Este es el valor por defecto y la opción más portable.
- **Snapshot**: incremental y versionado, respaldado por `restic`. Cada ejecución agrega un nuevo
  snapshot point-in-time a un repositorio, guardando solo lo que cambió y
  de-duplicando entre snapshots. Mejor para: mantener un historial corriente de una app
  sin pagar el tamaño completo en cada ejecución.
- **Espejo**: un sync 1:1 de los datos vivos al destino, respaldado por
  `rclone`/`rsync`. Mantiene el destino idéntico a lo que está en el dispositivo ahora mismo
  (los archivos cambiados se copian, los archivos removidos se borran en el destino). Mejor
  para: una copia rápida y siempre actual, por ejemplo a un remoto de nube. Nota que el APK
  aún se guarda comprimido incluso en un mirror, nunca crudo. Un Espejo **no está cifrado**, sus archivos
  siguen siendo legibles en el destino, así que con el cifrado activado se rechaza en lugar de escribirse.
- **Diferencial**: solo lo que cambió desde la última copia **Completa** local, escrito
  como un `tar` incremental estándar, comprimido igual que una Completa, que se abre en un PC sin restic. Una restauración coloca primero la
  Completa base y luego aplica el diferencial encima. Mejor para: un complemento rápido y
  pequeño entre copias Completa. Disponible para backups locales sin cifrar (necesita la
  Completa base y su índice de cambios presentes).

### 5.3 Compresión

Puedes elegir la compresión para una copia Completa:

- **ninguna**: sin compresión (más rápido, más grande).
- **lz4**: compresión muy rápida y ligera.
- **zstd**: el valor por defecto, un fuerte equilibrio entre velocidad y ratio. También puedes elegir un
  nivel (por ejemplo un nivel más alto para un archivo más pequeño).
- **gzip**: el **"modo de compatibilidad"**. gzip abre con herramientas integradas en
  prácticamente cualquier computadora y en la mayoría de los gestores de archivos, sin nada extra que instalar.
  Elige esto cuando lo que más te importa es poder abrir el archive en cualquier lugar.

Si no eliges, VDBackup usa su valor por defecto configurado (zstd en un nivel sensato).

### 5.4 Cifrado

El cifrado es **opcional** y portable. VDBackup cifra con **age** usando una
frase de contraseña (scrypt), que fue elegida específicamente por portabilidad: cualquier herramienta
`age` estándar en cualquier sistema operativo puede descifrar tu backup con solo la frase de contraseña.
El cifrado **nunca** queda atado a las claves de hardware de tu dispositivo, así que un backup cifrado
se restaura en otro dispositivo y abre en un PC.

Cuando un backup está cifrado, sus **metadatos también quedan sellados**, los permisos, la
etiqueta de la app, los tamaños de los archivos y la lista de archivos están todos cifrados, así
que cualquiera que solo consiga los archivos (una copia en la nube, una tarjeta SD extraída) no
aprende nada de ellos. La WebUI sigue listando tus backups cifrados al instante, porque se guarda
un pequeño stub de listado cifrado con una clave solo del dispositivo, y un backup movido a otro
dispositivo sigue siendo listable allí una vez que introduces su frase de contraseña. Solo el nombre de
paquete de la app queda visible en el nombre de la carpeta, así que los backups siguen siendo
portables y fáciles de gestionar.

Para usar cifrado, activa **Cifrar datos** en Ajustes e introduce una frase de contraseña al hacer la copia. Si
prefieres no escribirla cada vez, guarda una **Frase de contraseña predeterminada** en Ajustes, y una app puede tener la
suya propia en su lugar (**Elementos y etiquetas por app**). Si el cifrado está activado y no hay ninguna frase
de contraseña disponible, o el modo no se puede cifrar (Espejo y Diferencial), la copia se detiene con un error. Nunca se escribe sin cifrar. La frase de contraseña
es lo que protege el backup, así que elige una fuerte, no hay clave de hardware ni backdoor de recuperación.
Al crear una copia se escribe dos veces, para que una errata no te impida abrirla.

**La regla del APK (importante):**

- El **APK siempre se guarda comprimido**, nunca crudo, para ahorrar espacio.
- El **APK no se cifra por defecto**, porque el APK de una app es contenido público.
- El cifrado de APK y el cifrado de datos son **toggles independientes**. Activar el
  cifrado de datos **no** cifra el APK. Si específicamente quieres el APK cifrado
  también, habilita el toggle de cifrado de APK explícitamente.

### 5.5 Verificar tras la copia y simulación

Dos opciones de seguridad te ayudan a confiar en un backup antes de depender de él:

- **Verificar tras la copia**: tras escribir, VDBackup re-hashea cada archivo de datos y lo comprueba contra
  el manifest. Esto está **activado por defecto para copias Completa**. Si un archivo no coincide,
  el trabajo falla con un error claro en vez de dejarte con un backup silenciosamente corrupto.
- **Simulación (solo estimación)**: planea el trabajo y reporta los tamaños que produciría **sin escribir
  nada**. Úsalo para estimar espacio o para comprobar tu selección de items antes de correr
  la cosa real.

Cuando una copia Completa va a un remoto **rclone**, VDBackup añade dos salvaguardas más. Corre un paso
final **verificado por checksum** que vuelve a comprobar la copia subida contra el original en el
remoto, y falla el trabajo (en vez de dejar una copia corrupta en la nube) si no coinciden. Y
antes de un upload de una copia Completa comprueba el **espacio libre** del remoto y se detiene pronto con un error
claro de **"espacio insuficiente"** si el backup no cabe, en vez de llenar el remoto y fallar a
medio camino. (Una comprobación se omite cuando el remoto no informa su espacio libre o no comparte
ningún tipo de checksum. El backup en sí se ejecuta igualmente.)

### 5.6 Copias especiales (mensajes, registro de llamadas, Wi-Fi, Bluetooth, calendario, fondo de pantalla, DNS, ajustes del sistema)

Debajo de las listas de apps en la pestaña **Copias**, las **Copias especiales** cubren datos
a nivel de todo el sistema que no están atados a una sola app. Elige las categorías y respáldalas, se
archivan con la misma preservación de SELinux/xattr y el mismo cifrado opcional que las copias de app.
El selector de **Destino** de ahí define dónde se escriben y cuáles muestra la lista: el almacenamiento interno,
o una carpeta local que añadiste en Destinos, como una en una tarjeta SD. La tarjeta tiene que estar insertada, y
los destinos de nube no están disponibles para las copias especiales. Las categorías son:

| Categoría | Qué es |
|----------|-----------|
| **Mensajes (SMS/MMS)** | Tus mensajes de texto. |
| **Chat RCS (Google Messages)** | Tus chats RCS de Google Messages, como copia en bruto (se restaura en el mismo dispositivo) y una exportación legible. |
| **Contactos y registro de llamadas** | Tus contactos y tu historial de llamadas. |
| **Redes Wi-Fi** | Tus redes Wi-Fi guardadas. |
| **Bluetooth** | Tus emparejamientos Bluetooth. |
| **Calendario** | El proveedor de calendario (app y datos). También se escribe un **`calendar.json` portátil**, así tus eventos son legibles en un PC sin el módulo. |
| **Fondo de pantalla** | El fondo de pantalla de inicio y de bloqueo más `wallpaper_info.xml`, guardado como la imagen en crudo. |
| **DNS** | Tu modo y servidor de DNS privado. |
| **Ajustes del sistema** | Un volcado completo de los ajustes system, global y secure del dispositivo. |

Para mensajes, registro de llamadas, contactos y calendario, también se escribe una **copia portátil** (JSON abrible),
así tienes una copia multidispositivo que puedes leer en un PC sin el módulo.

**Los ajustes del sistema son opt-in y sobrescriben los ajustes de tu dispositivo en el restore.** Igual
que SSAID (ve la [sección 10](#10-ssaid-android_id-del-dispositivo)), la categoría **Ajustes del sistema** es la más sensible:
restaurarla sobrescribe los ajustes de todo tu dispositivo, así que está apagada salvo que la selecciones
deliberadamente, te pide reconocerla primero, y se escribe en el registro de actividad.
Lo que pertenece al propio dispositivo nunca se escribe: sus identificadores, la depuración USB, el verificador de apps y el estado de la configuración inicial.

Restaurar una copia especial sobrescribe datos vivos del sistema y necesita un reboot, así que está
protegida tras un reconocimiento prominente y es fiable en el mismo dispositivo y la misma ROM. Las
restauraciones son **idempotentes**: las categorías crudas (mensajes, contactos, Wi-Fi, Bluetooth,
calendario) se restauran **reemplazando** los datos en vez de fusionarlos, así que restaurar la misma
copia dos veces nunca crea duplicados, y el DNS y los ajustes del sistema simplemente se re-aplican.

### 5.7 Copias independientes de carpetas y archivos

A veces quieres respaldar una carpeta o un archivo común que no es una app, una carpeta de
cámara, un directorio de documentos, una sola base de datos. VDBackup puede respaldar **cualquier
ruta absoluta** en el almacenamiento compartido, en una tarjeta SD o unidad USB, o bajo `/data`, con el mismo formato portable que una
copia de app: un archive `tar.zst` más un `manifest.json`, sellado con SHA-256, con una nota RECOVERY
cuando lo cifras. Estas copias de ruta se mantienen aparte, bajo una carpeta `.paths` en tu directorio
de backups.

- **Elige una ruta y respáldala.** El origen debe ser una ruta absoluta bajo una de las ubicaciones
  permitidas (`/storage/emulated`, `/data/media`, `/sdcard`, `/data`, o una tarjeta SD o unidad
  USB montada). Las rutas que intentan salir con
  `..` se rechazan. También se rechaza una ruta que después no se podría restaurar: la raíz completa de un
  almacenamiento, o cualquier cosa bajo `/data/adb` (para eso usa
  [Archivos de sistema](#58-archivos-de-sistema-dataadb)).
- **Restaurar escribe de vuelta en la ubicación original**, así que, como cualquier restauración, es
  destructiva y te pide **confirmar** antes de sobrescribir nada.
- Como las copias de app, las copias y restauraciones de ruta corren **desacopladas** con progreso en
  vivo, usan la compresión que elijas, y pueden cifrarse con una frase de contraseña.

### 5.8 Archivos de sistema (`/data/adb`)

`/data/adb` es donde tu gestor root guarda los módulos instalados, sus datos y su configuración, el
propio entorno root. VDBackup puede respaldarlo, entero o en parte, para que lleves tu configuración
root a través de un borrado o un cambio de ROM.

- **Total o selectivo.** Respalda todo `/data/adb`, o abre el árbol de archivos y elige exactamente las
  carpetas y archivos que quieras, una carpeta a medio marcar incluye solo los hijos que marcaste.
- **Todo queda en tus manos.** El árbol es neutral, nada está preseleccionado ni oculto, salvo los
  propios archivos de trabajo de VDBackup, que de otro modo se respaldarían a sí mismos. La compresión y
  el cifrado son las mismas opciones portables que en cualquier otra copia.
- **Restaurar mantiene root funcionando.** Cada archivo se escribe de vuelta con su propietario, grupo,
  modo y contexto SELinux originales, un archivo a la vez, sobre el árbol vivo (nunca un borrado general),
  así que los distintos contextos bajo `/data/adb` se preservan y tu gestor root sigue arrancando.
- **Avanzado.** Esto toca el entorno root directamente. Restaurar es destructivo y te pide confirmar, una
  restauración selectiva escribe de vuelta solo las rutas que elegiste. Antes de sobrescribir nada,
  VDBackup toma un snapshot de rollback exactamente de las rutas que va a tocar, guardado fuera de
  `/data/adb`, así que la restauración puede deshacerse, y si ese snapshot no se puede tomar, la
  restauración se detiene en lugar de sobrescribir de forma irrecuperable.
  Si la copia está cifrada, la instantánea de reversión se cifra con la misma frase de contraseña.

### 5.9 Secretos de la app ligados al dispositivo (KeyStore)

Algunas apps guardan sus datos más sensibles, inicios de sesión, tokens, claves de sesión, tras una clave de **Android KeyStore**, y algunas mantienen una **cuenta** en la lista del propio Android. Ambas cosas viven **fuera de la carpeta de datos de la app**. Un **backup cifrado** y un **Snapshot** también las llevan, y la restauración las devuelve sin reiniciar. Después, cada clave se prueba una vez, tal como la usaría la propia app, así que el resultado que ves está comprobado, no supuesto.

Lo que una restauración no puede recuperar:

- **Claves en otro dispositivo.** Una clave creada por el hardware seguro del dispositivo solo funciona en el dispositivo que la creó. VDBackup elimina las que no funcionan, para que la app cree otras nuevas, y te avisa de que **puede que tengas que iniciar sesión de nuevo**.
- **Claves ligadas al bloqueo de pantalla**, después de formatear el dispositivo.
- **Backups sin cifrado y Espejos.** Las claves y las contraseñas de las cuentas nunca se escriben sin cifrar. Activa el cifrado para incluirlas.
- **Los servicios del propio Google.** Sus claves y cuentas pertenecen al registro del dispositivo.

VDBackup marca una app que guarda secretos en el KeyStore con una insignia **Secretos de KeyStore** en los detalles del backup. Para dejar las claves y las cuentas fuera de todos los backups y restauraciones, desactiva **Guardar los inicios de sesión de las apps (claves y cuentas)** en Ajustes.

En un dispositivo con root el backend de KeyStore puede ser un módulo como TEESimulator, TrickyStore u OhMyKeymint. **Cambiar entre ellos invalida cada clave hecha bajo el anterior**, lo que cierra la sesión de cada app con secretos respaldados por KeyStore, no solo la que restauraste. Si eso ocurrió desde el backup, la restauración lo dice con claridad. Para conservar estos inicios de sesión a través de un wipe o un cambio de ROM, **fija un backend y no lo cambies**.

### 5.10 Bóveda KeyStore (avanzado)

Las claves de cada app ya van con su backup cifrado, como explica la sección 5.9. La **bóveda KeyStore**
guarda de una vez el keystore completo del dispositivo. Está pensada para un backend KeyMint de
**software** (un módulo root como TEESimulator, OhMyKeymint o TrickyStore), donde el material de clave
está en disco. Está en la sección avanzada junto con /data/adb.

- **Respaldar la bóveda.** Toma una instantánea del keystore del dispositivo (`/data/misc/keystore`) junto con
  la propia cripto del backend activo. Como esto es material de clave crudo, la bóveda está **siempre cifrada**
  con una frase de contraseña que tú eliges. El panel muestra el **backend activo** para que sepas de qué
  depende la bóveda.
- **Restaurar la bóveda.** Solo funciona sobre el **mismo backend** bajo el que se hizo la bóveda. Si el
  backend cambió, VDBackup rechaza y te lo dice, porque las claves ya no se descifrarían. La restauración **se
  aplica en el próximo reinicio** (se intercambia antes de que el sistema abra el keystore, de modo que la base
  de datos en vivo nunca se sobrescribe por debajo), y el keystore actual **se captura primero en una instantánea** para que
  la restauración pueda deshacerse. El material de clave del backend vuelve con él. Sus ajustes y tu
  keybox se quedan como están ahora.
- **Un bloqueo de pantalla distinto.** El keystore del dispositivo también guarda la clave que hay detrás
  de tu bloqueo de pantalla. Si desde entonces cambiaste el PIN, el patrón o la contraseña, o formateaste
  el dispositivo, reemplazarlo todo podría **dejarte sin acceso al dispositivo**. VDBackup lo comprueba
  dos veces, cuando lo pides y de nuevo en el arranque. En ese caso devuelve solo las claves de las apps
  instaladas, al momento y sin reiniciar. Una bóveda hecha antes de la v1.31 no indica a qué app
  pertenece cada clave, así que se rechaza.
- **Salvaguardas automáticas.** Para que estés cubierto incluso sin un backup manual de bóveda, VDBackup
  mantiene un pequeño anillo de **instantáneas de buen estado conocido** del keystore, tomadas automáticamente
  en el arranque (una nueva solo cuando cambió). Si un error fuera de VDBackup, como cambiar el backend KeyMint,
  cierra la sesión de tus apps, restaura la salvaguarda de **antes** del error, por fecha. Es ligero
  (deduplicado, keep-last-N). Para desactivarlo, pon `keystore_safeguard` en `false` en
  `/data/adb/vdbackup/config.json`.

Esta es la misma doctrina de seguridad que VDBackup ya aplica a los otros archivos de sistema sensibles que
edita: una copia de seguridad byte a byte de `settings_ssaid.xml` y de `packages.xml` se escribe **antes** de
cualquier cambio, y se conserva, de modo que esas ediciones también son reversibles.

### 5.11 Comprobar si los backups guardados están corruptos (revisión de integridad)

Un backup solo sirve si sigue intacto cuando lo necesitas. **Comprobar las copias en busca de
corrupción**, en Ajustes, vuelve a comprobar tus copias guardadas contra los checksums que VDBackup registró
cuando se escribió cada una, así que la corrupción silenciosa, la degradación de bits o un disco que se llenó a
mitad de la copia se detecta ahora en vez de en el momento en que intentas restaurar. Cubre las copias de apps,
especiales, de carpetas, de /data/adb y de la bóveda KeyStore, en el almacenamiento interno y en tus destinos
locales. Los espejos no forman parte de ella.

En un backup en texto plano se vuelve a **hashear** cada archivo de datos y se prueba si cada APK está dañado. Un
backup cifrado no se puede hashear sin su frase de contraseña, así que se buscan archivos vacíos, y archivos de
datos ausentes si se hizo en este dispositivo. La revisión corre en segundo plano y siempre termina, informa cuántos backups se comprobaron, cuántos pasaron, y
lista los que fallaron con el archivo que no coincidió, para que puedas borrar y rehacer uno defectuoso.

### 5.12 Importar datos especiales a otro dispositivo

Una copia especial (sección 5.6) escribe sidecars portables de `sms`, `calls` y `calendar` que puedes
llevar a otro teléfono, en una tarjeta SD por ejemplo. **Importar (combinar)** añade esos sidecars a los mensajes,
el registro de llamadas y el calendario actuales del nuevo dispositivo a través de los proveedores de Android, así que trasladas tus
mensajes de texto, tu historial de llamadas y tus eventos entre dispositivos. La importación es
**aditiva**: agrega filas en vez de reemplazarlas, así que ejecutarla contra datos que ya tienes puede
crear duplicados, la WebUI te lo avisa antes de empezar. Una fila cuyo texto contiene un salto de línea
no se puede importar de esta forma, ni tampoco una que Android rechace. Ambas se omiten y se cuentan, nunca se
descartan en silencio, y el resultado
te dice cuántos de cada categoría entraron y cuántos se omitieron. **Contactos y RCS no se admiten** en
la importación entre dispositivos (los contactos necesitan filas de raw-contact y de datos enlazadas,
RCS no tiene API de importación), y se reportan como no admitidos.

## 6. Restaurar un backup

Abre la pestaña **Copias**, elige el backup que quieres, y empieza la restauración. Como la
restauración es una acción destructiva, VDBackup te pide **confirmar** primero, y
registra la acción en un log de auditoría local.

Una restauración es **fiel**: VDBackup borra el estado actual de la app y extrae el
backup, así que la app es revertida al **estado exacto** capturado en ese backup
(incluyendo ownership, modos, contextos SELinux y xattr). No es un merge, es una
restauración verdadera al punto en el tiempo del backup. Como una restauración corre como
root, VDBackup también comprueba cada archive antes de extraer nada y rechaza uno manipulado
que intente escribir fuera de su objetivo, así que una copia modificada nunca puede
sobrescribir el resto de tu sistema.

Opciones útiles de restauración:

- **Restore-test**: extrae el backup a un área de staging temporal y lo verifica
  **sin tocar la app viva**. Esta es la forma segura de confirmar que un backup está
  íntegro y es restaurable antes de que sobrescribas nada. Si el test falla recibes un
  error claro y tu app instalada queda intacta.
- **Restauración parcial**: restaura solo algunos de los items que fueron respaldados. Por
  ejemplo, restaura solo los datos de la app sin reinstalar el APK, o restaura los archivos de
  save sin los grandes OBB/media. Elige los ítems que quieres en la pantalla de restauración,
  al menos uno tiene que estar marcado. Esto también funciona con un **Espejo**.
- Para backups **Snapshot** y **Espejo**, la restauración jala del repositorio versionado
  o de la copia espejada respectivamente.
- **Fuente de instalación**: por defecto una app restaurada indica la **Play Store** como su
  origen de instalación (en vez de parecer sideloaded), que es lo que la mayoría de apps y comprobaciones
  de apps esperan. Puedes desactivarlo globalmente en Ajustes o por restauración, y cuando está
  desactivado se conserva el origen de instalación original. Un toggle avanzado y opt-in **"Falsificar
  también la fuente iniciadora"** va más allá y además hace que el paquete iniciador y el origen del paquete de la app
  parezcan instalados por Play, edita la base de datos de paquetes del sistema (respaldada primero) y surte
  efecto tras un reboot.
- **Restaurar como app del sistema**: para una app que era una app de sistema, marca **Restaurar
  como app del sistema** en la pantalla de restauración. En vez de instalarla en `/data`, VDBackup
  monta el APK respaldado (y sus splits) bajo `/system`, de modo que el sistema la reconoce como una
  app de sistema real en el **siguiente reboot**, y entonces se aplican sus datos. Se necesita un
  reboot, y los datos de un backup cifrado se restauran a mano tras ese reboot. Como con cualquier app
  montada como sistema, considera ocultarla con **HMA-OSS** y su ruta de montaje con **SUSFS**.

**Restauración por lotes.** La pestaña **Copias** tiene un modo **Seleccionar**, igual que la
pestaña Apps lo tiene para el backup por lotes. Activa **Seleccionar**, marca los backups que
quieras con sus casillas, y restáuralos todos de una vez. **Desinstaladas** marca los backups de las apps que
ya no están en el dispositivo. Un único diálogo de opciones cubre toda la selección: el reconocimiento de
sobrescritura, el restore-test y la opción de origen de instalación se aplican a cada backup que elegiste, y se
restauran uno tras otro. Si alguno falla, el resultado dice cuáles.
Cada aplicación se restaura una sola vez, desde su copia seleccionada más reciente.

**Borrar un backup.** Abre los detalles de un backup (o el historial de una app) y usa **Eliminar**.
Se te pide confirmar, y el borrado se escribe en el registro de actividad. También puedes
limitar cuántos backups mantener por app (retención) para que los viejos del almacenamiento interno se poden
automáticamente.

**Montar una app instalada como app de sistema.** Desde el historial de backups de una app, **Montar
como sistema** prepara el APK de la app en un submódulo de superposición de VDBackup para que el gestor de root
lo sirva desde `/system/app` (o `/system/priv-app`), la partición `/system` real nunca se toca. Una app privilegiada también obtiene su lista de permitidos privapp-permissions escrita automáticamente, de modo que sus permisos privilegiados se conceden en ROMs que los exigen. Con
**NoMount** en KernelSU se aplica en vivo, de lo contrario se aplica tras un reboot. Esto nunca depende de
que NoMount esté instalado. La lista **Apps del sistema montadas** en la pestaña **Copias** muestra cada app
montada de esta forma, te deja **desmontar** una y comprueba si cada una está realmente oculta en
HMA-OSS. Tras un montaje, VDBackup sugiere ocultar la app con **HMA-OSS** y su ruta de montaje con
**SUSFS**, para que una app de sistema que añadiste no revele root.

**Establecer o borrar el origen de instalación de una app instalada.** Desde el historial de backups de una app, **Fuente de instalación** abre un diálogo que muestra lo que el sistema registra actualmente como instalador de la app, y te advierte si la app es una señal delatora: una app de sistema que aún lleva un instalador de tienda, algo que ninguna app de sistema real tiene. Puedes **borrar** el origen (para que parezca una app de sistema real) o **establecerlo en la Play Store** (para que parezca instalada desde la tienda). La base de datos de paquetes se respalda primero y el cambio surte efecto tras un reboot. Borrar el origen es el seguimiento natural de montar una app como app de sistema.

## 7. Destinos: local y remoto

Por defecto, los backups se escriben en almacenamiento **local**, en `/sdcard/VDBackup`. También puedes agregar destinos remotos en la pestaña **Destinos**. Para un destino local,
**Explorar** abre un selector de carpetas para que puedas elegir una subcarpeta en vez de escribir la ruta.
El selector muestra un acceso directo a cada volumen de almacenamiento, de modo que puedes respaldar en el
almacenamiento interno o en una **tarjeta SD o unidad USB** extraíble. La tarjeta no está
cifrada, así que VDBackup te recuerda activar el cifrado de las copias para ella. Las rutas del sistema como
`/data/adb`, que son legibles antes del primer desbloqueo, se rechazan. Para un destino **remoto** (una nube o un remote
de rclone), el campo opcional **ruta / subcarpeta** es una subcarpeta en el remoto donde guardar los backups, por
ejemplo `Backups/Phone`, en vez de su raíz. Déjalo vacío para usar la raíz. Cada app sigue teniendo su
propia carpeta dentro.

El transporte remoto lo manejan las herramientas empaquetadas:

- **rclone**: el hub para un enorme rango de remotos: **SFTP, SMB, WebDAV, FTP, S3,
  Google Drive** y más de 70 servicios más.
- **rsync**: mantiene un **Espejo** sincronizado en el almacenamiento local.
- **restic**: repositorios **Snapshot** cifrados y de-duplicados (locales o remotos).
- **Telegram**: tu propia cuenta de Telegram como almacenamiento externo ilimitado. Elige el destino **Telegram**, inicia sesión una vez (teléfono -> código -> contraseña de dos factores si la tienes), y las copias se suben a un canal privado. **Restaurar desde Telegram** en la pestaña Copias trae una copia de vuelta al dispositivo, donde se restaura como cualquier copia local. Restaurar en el **mismo dispositivo** es el caso fiable (la sesión queda en ese dispositivo).

**Crear un remoto de nube (sin SSH necesario).** En la pestaña Destinos, elige el
tipo de destino **rclone** y usa **Añadir remoto en la nube**. Puedes conectar **cualquier backend
de rclone**: el desplegable ofrece los populares (**Google Drive, Dropbox, OneDrive, Box,
pCloud, Mega, Backblaze B2, S3, SFTP, WebDAV, FTP, SMB**) más una opción **Personalizado (avanzado)**
donde escribes cualquier otro tipo de backend y sus parámetros `key=value`. Llena los campos
(host/user/password, o las claves S3, por ejemplo) y guarda. Para los proveedores que te
inician sesión con un navegador (Google Drive, Dropbox, OneDrive, Box, pCloud) usa el botón
**Autorizar en el navegador**: te inicia sesión a través del propio navegador del teléfono y captura
el token automáticamente, así que **no se necesita ningún PC** (pegar un token a mano sigue funcionando
como alternativa). El remoto entonces aparece en la lista de remotos del destino. Las
contraseñas se guardan ofuscadas, nunca en texto claro. Puedes listar y borrar tus remotos
desde el mismo lugar.

Dos reglas mantienen seguro el uso remoto:

- **Las credenciales permanecen en almacenamiento cifrado.** Se guardan en archivos de solo root bajo
  `/data/misc_ce/0/vdbackup`, que Android mantiene bloqueado hasta el primer desbloqueo tras reiniciar. Un inicio
  de sesión escrito dentro de la dirección de un repositorio restic es la excepción: se guarda con el destino bajo
  `/data/adb/vdbackup`.
- **Valida antes de usar.** Usa el test de destino en la pestaña Destinos para
  confirmar que un destino funciona antes de apuntar un backup real a él.

**Política de red (Wi-Fi vs datos móviles).** En Ajustes, "Transferencias a la nube por" te permite
restringir qué conexión pueden usar las transferencias de nube: **Wi-Fi y datos móviles** (el
valor por defecto), **Solo Wi-Fi**, **Solo datos móviles**, o **Desactivado (sin red)**, que detiene
todas las transferencias de nube. Cuando la restringes, cada transferencia de nube,
manual o agendada, upload o restauración, revisa la conexión activa primero
y se niega a correr en la equivocada, así que una política solo-Wi-Fi nunca gasta datos móviles.
Los backups locales nunca se ven afectados.

**Conserva una copia local, o ve solo-remoto.** Cuando una copia va a un remoto que VDBackup puede listar y recuperar por sí solo (Telegram o un remoto rclone), es **solo-remoto por defecto**: la copia se sube y no se guarda nada en este dispositivo, lo que ahorra espacio y no deja rastro local. Una copia enviada a otra carpeta local, como una tarjeta SD, también se guarda solo allí. Google Drive mediante el compañero también conserva siempre una copia local. Activa en Ajustes **"Conservar una copia local cuando una copia va a un destino"** para conservar también la copia en el dispositivo y hacer una restauración local instantánea. En cualquier caso puedes recuperar una copia remota con **Restaurar desde un remoto en la nube** en la pestaña Copias, que lista tus copias remotas y descarga la que elijas.

**Varios a la vez, y edición.** En **Restaurar desde un remoto en la nube** y **Restaurar desde
Telegram** puedes marcar varias copias y restaurarlas o eliminarlas juntas. Las copias de
carpetas y de `/data/adb` también aparecen ahí: descarga una y luego restáurala desde su propia
sección. Los Snapshots muestran su tamaño y se pueden eliminar, lo que también libera su
espacio en el repositorio. Los destinos, los remotos en la nube y las programaciones tienen un
botón **Editar**. Una contraseña que dejes vacía se queda como está.

**Google Drive.** Tienes dos maneras de llegar a Google Drive:

1. **Vía rclone**: agrega Drive como un remoto rclone como cualquier otro destino, sin app
   extra. rclone está retirando el acceso a Google que comparten todos sus usuarios, así que crea
   tu propio **ID de cliente** (gratis, [pasos aquí](https://rclone.org/drive/#making-your-own-client-id)) e introdúcelo con su secreto en el
   formulario del remoto. Luego toca **Autorizar en el navegador**, o ejecuta `rclone authorize "drive" ID SECRET` en una computadora y
   pega el token que imprime. Sin un ID de cliente se usa el acceso compartido, mientras siga
   funcionando.
2. **Vía el compañero opcional**: una app compañera minúscula y opt-in que maneja el
   inicio de sesión de Google y el upload a Drive. Se instala **solo cuando eliges explícitamente
   el destino compañero de Google Drive**, nunca por defecto, y puedes desinstalarlo
   como cualquier otra app cuando ya no lo uses. La pantalla de consentimiento de Google de una sola vez es el único paso que ocurre
   fuera de la WebUI. Cuando el compañero está instalado, VDBackup te recuerda
   **ocultarlo siempre con [HMA-OSS](https://github.com/frknkrc44/HMA-OSS)** para que su presencia no revele root o
   un bootloader desbloqueado, y se ofrece a agregarlo a la lista de [HMA-OSS](https://github.com/frknkrc44/HMA-OSS) por ti. VDBackup también te recuerda, cuando tienes copias locales, ocultar la carpeta de copias (/sdcard/VDBackup) con SUSFS por la misma razón.

### 7.1 Copia de tu configuración

Tu propia configuración de VDBackup, los destinos, programaciones, ajustes predefinidos y credenciales guardadas, puede guardarse en un único archivo y llevarse a otro dispositivo o restaurarse tras una instalación limpia. En **Ajustes**, en **Copia de la configuración**:

- **Exportar configuración** escribe un archivo cifrado en `VDBackup/.export`, o en el destino local que elijas ahí, como una tarjeta SD. Siempre pide una frase de contraseña, porque el archivo contiene tus contraseñas remotas.
- **Importar configuración** vuelve a leer ese archivo y lo combina en este dispositivo. Las entradas con el mismo nombre se reemplazan por las importadas, todo lo demás se queda: tus otros remotos de nube, los presets y las apps excluidas, y la clave que abre las copias hechas en este dispositivo.
- **Borrar credenciales guardadas** elimina todos los inicios de sesión guardados en un solo paso: contraseñas remotas, frases de contraseña predeterminadas, los remotos en la nube, la sesión de Telegram y la clave de cifrado del dispositivo. Tus destinos, programaciones y copias se mantienen en su lugar.

El inicio de sesión de Telegram no forma parte del archivo, así que vuelve a iniciar sesión en el dispositivo nuevo.

**Restablecer / empezar de cero**, también en Ajustes, borra los ajustes propios de este módulo, sus copias locales, o ambos, según lo que marques. No se puede deshacer. Restablecer los ajustes también elimina los inicios de sesión de la nube guardados en este dispositivo. Lo que está almacenado en la nube nunca se toca.

## 8. Programación y retención

VDBackup puede correr backups, y restauraciones, automáticamente según una programación. En el
programador defines un trabajo con:

- un **objetivo**: una sola app, un conjunto de apps o **todas las apps** que instalaste
  (las apps del sistema no se incluyen, y las apps excluidas se omiten), y los items/modo a usar,
- los **usuarios a respaldar**: en un dispositivo con más de un usuario, elige usuarios
  específicos o **Todos los usuarios** (que también cubre un usuario añadido después, como un
  perfil de trabajo), y el trabajo ejecuta entonces un backup por usuario,
- una **acción**: **Hacer copia** (por defecto) o **Restaurar la más reciente**, que restaura el backup más
  reciente de cada app objetivo en el almacenamiento interno,
- un destino,
- una **programación tipo cron**: cada hora, diaria o semanal, a una hora que elijas (HH:MM),
- un ajuste de **retención**: **mantener N** backups más recientes de cada app, los más viejos se
  podan automáticamente (solo en el almacenamiento interno, ver abajo),
- **condiciones de ejecución** opcionales: solo en **Wi-Fi**, solo mientras **carga**, solo con un
  **nivel mínimo de batería**, y solo en **días de la semana** elegidos.

Los trabajos agendados son disparados por un heartbeat de arranque en el módulo: cuando un trabajo está
vencido corre, registra su hora de última ejecución para no dispararse dos veces, y aplica
retención para podar backups viejos. Como todo corre como root en segundo plano, los
backups agendados no necesitan que la WebUI esté abierta.

**Qué cubre la retención.** Keep-N actúa sobre los backups en `/sdcard/VDBackup`. Los backups que viven solo
en una tarjeta SD, un remoto en la nube o Telegram no se podan, así que borra tú mismo los viejos desde la
WebUI, o activa **Aplicar "Conservar las últimas N" también a las nubes y a los Snapshots** en Ajustes.
Entonces los más antiguos también se borran allí, contando solo lo que este dispositivo envió a partir de la
v1.31. Los backups fijados se conservan siempre, igual que una copia Completa que una Diferencial todavía
necesita. Los backups que inicias a mano se podan solo si activas **Aplicar "Conservar las últimas N" también
a las copias manuales**.

**Carpetas y `/data/adb`.** Una tarea puede copiar una o más carpetas, o `/data/adb`, en lugar
de apps. Keep-N cuenta entonces las copias de cada carpeta, o de `/data/adb`. Una copia de
carpeta que inicies a mano también acepta varias carpetas a la vez.

**Condiciones de ejecución (gates).** Un trabajo agendado puede llevar condiciones que deben
cumplirse para que corra: solo Wi-Fi, solo cargando, un nivel mínimo de batería, y días
específicos de la semana. Cuando un trabajo está vencido pero una condición no se cumple, se
**omite y se reintenta en la siguiente comprobación**. Su programación no avanza, así que corre
en cuanto la condición se satisface. Una comprobación térmica integrada también omite un trabajo
agendado mientras el dispositivo está demasiado caliente. Cada una de esas omisiones queda
registrada en el registro de actividad.

**La restauración agendada sobrescribe en cada ejecución.** Un trabajo **Restaurar la más reciente**
vuelve a restaurar el backup más reciente de cada app objetivo cada vez que se dispara, y la
restauración es destructiva: en cada ejecución **sobrescribe los datos actuales de la app** con
el backup más reciente. Esto es deliberado y opcional, elígelo solo cuando quieras mantener los
objetivos en su backup más reciente.

**Copia automática al instalar/actualizar.** En Ajustes puedes activar la **copia automática**: el
mismo heartbeat de segundo plano detecta apps recién instaladas o actualizadas y las respalda por
ti (con retención keep-N). La primera ejecución solo registra lo que está instalado, así que
activarlo nunca respalda todo tu dispositivo de una vez.

**Apps excluidas (lista de bloqueo).** También en Ajustes, puedes excluir apps que nunca quieres
respaldar automáticamente o según una programación, puedes añadir varias a la vez (selección múltiple), y las apps excluidas son omitidas por ambos.

**Ajustes de copia predefinidos.** También en Ajustes puedes guardar presets con nombre, conjuntos de elementos a incluir, como solo APK o APK + OBB, y elegir uno en el diálogo de copia para rellenar los elementos de una vez.

**Elementos de copia por app.** También en Ajustes puedes elegir exactamente qué elementos respalda cada app en copias masivas, automáticas y programadas, por ejemplo solo APK, o APK + OBB. Una copia manual individual te sigue dejando elegir, partiendo del conjunto de la app. Las apps que no configures aquí respaldan todo.

**Etiquetas de apps.** Toca una app en Ajustes (Elementos y etiquetas por app) para darle nombres libres, por ejemplo games o work. Tus etiquetas aparecen entonces como chips que se activan con un toque encima de la lista de apps: toca una o varias para mostrar las apps que lleven cualquiera de ellas, y respalda todo el grupo a la vez. También puedes acceder desde la pestaña Apps: toca una app y luego Elementos y etiquetas. El mismo lugar guarda una **Nota** de texto libre para la app.

**Registro de actividad.** La pestaña Programación tiene un botón **Ver registro de actividad** que abre una
pantalla completa (al instante) que muestra la traza de auditoría local, backups, restauraciones,
borrados, ejecuciones agendadas y automáticas, y podas, del más reciente primero. Una acción
**Exportar registros** guarda un archivo de registro (en la carpeta de copias) que puedes adjuntar a un
informe de comentarios o de error.

## 9. Migrar a VDBackup: importar Neo-Backup y Android-DataBackup

Si vienes de Neo-Backup o de Android-DataBackup, no tienes que empezar
de cero. Desde la pestaña **Copias** puedes **importar** tus backups existentes:

1. Apunta VDBackup a la ubicación de tus backups existentes de Neo-Backup o de Android-DataBackup
   (el import-scan lista lo que encuentra ahí).
2. Elige cuáles backups importar.
3. Empieza el import. Como otras operaciones largas corre desacoplado con progreso en vivo.

**Los backups de Neo-Backup cifrados por contraseña están soportados.** Los backups cifrados
AES-256 de Neo-Backup pueden importarse, se te **solicita la contraseña** cuando es
necesaria, y la contraseña se usa solo para descifrar, nunca se guarda en la línea de comandos.

## 10. SSAID (ANDROID_ID del dispositivo)

SSAID es el `ANDROID_ID` por-app, un identificador a nivel de dispositivo que algunas apps leen.
VDBackup puede respaldarlo y restaurarlo, pero esta es la cosa más sensible que
toca, así que se maneja con cuidado extra:

- **Es OPCIONAL y está APAGADO por defecto.** VDBackup **nunca** capturará ni restaurará
  SSAID a menos que lo actives explícitamente para ese trabajo. La WebUI muestra un aviso
  "Opcional" claramente marcado y resaltado donde sea que aparezca SSAID (backup y
  restore), y se mantiene apagado hasta que hagas opt-in.
- **Se aplica solo tras un reboot en el restore.** El settings provider de Android cachea
  estos valores, así que un SSAID restaurado entra en efecto solo tras reiniciar el dispositivo.
  Reinicia antes de abrir la app restaurada: si se abre antes, se registra con un ID nuevo.
- **El valor anterior siempre se respalda primero.** Antes de sobrescribir cualquier SSAID,
  VDBackup copia el `settings_ssaid.xml` vivo byte-a-byte a un backup con timestamp
  (que nunca se auto-borra). Si esa copia de seguridad no puede hacerse, la sobrescritura
  no ocurre. Para revertir, restaura ese archivo guardado y reinicia.

**Recomendación:** deja SSAID apagado a menos que sepas específicamente que lo necesitas (por
ejemplo, una app particular que se atan al ID del dispositivo y que estás migrando
deliberadamente). Para backups comunes de app y datos no lo necesitas.

## 11. Portabilidad: abrir backups en un PC

Tus backups **no quedan atados a este módulo** y **nunca son hardware-bound**.
Todo usa formatos estándar, así que puedes abrir un backup en Windows, macOS o Linux
sin VDBackup instalado.

Una carpeta de copia Completa contiene un `manifest.json` (la fuente de la verdad que describe cada
archivo, la versión de la app y el owner/contexto original), los APKs como `*.apk.zst`, y
los archives de datos como `<item>.tar.zst` (o `.tar.gz`, `.tar.lz4`, o `.tar` plano sin compresión), opcionalmente con un
`.age` al final cuando están cifrados.

Para abrir uno en un PC, en resumen:

- **Descifra** (solo si el archivo termina en `.age`) con la herramienta `age` estándar y tu
  frase de contraseña.
- **Descomprime y extrae**: `.tar.zst` con `zstd` luego `tar`, `.tar.gz` con `tar`
  directamente, `.tar.lz4` con la herramienta `lz4` (`lz4 -d`) luego `tar`. Un APK es solo un APK comprimido con zstd,
  así que descomprimir `base.apk.zst` te da un `base.apk` normal e instalable.
- Las copias **Diferenciales** necesitan la Completa a partir de la que se hicieron, indicada en `base` dentro de
  `manifest.json`. Extrae primero la Completa y la diferencial encima, ambas con GNU tar y
  `--listed-incremental=/dev/null`. Sin esa opción, los archivos borrados desde la Completa reaparecen.
- Las copias de **Telegram** se descargan como un único `<package>__<date>_<version>.vdb.tar`. Extráelo con `tar` y
  tienes la carpeta de backup normal.
- Los repositorios **Snapshot** se abren con la herramienta `restic` estándar y la contraseña del repositorio.

Cada backup cifrado viene con una nota **RECOVERY** que contiene los comandos exactos
de copiar-pegar para Windows, macOS y Linux. Ve
[`../module/etc/RECOVERY.md`](RECOVERY.md) para el kit completo, paso a paso.

Nota que los contextos SELinux, uid/gid y modos se guardan dentro del tar y solo se
reaplican correctamente cuando restauras en Android, en un PC aún obtienes todos tus
archivos, solo sin que el ownership específico de Android sea impuesto.

## 12. Manejar VDBackup desde un asistente de IA

VDBackup está construido para ser amigable con asistentes y agentes de IA, no solo con personas. La
WebUI es solo un cliente de una pequeña API JSON, un agente puede administrar **toda** acción
del módulo de forma headless a través de esa misma API (cada comando devuelve un único objeto JSON,
las operaciones largas corren desacopladas y haces poll de su progreso, y aplican las mismas barandillas
de seguridad, SSAID se mantiene opt-in, las acciones mutables se mantienen confirmadas y auditadas).

Si quieres que un asistente corra tus backups y restauraciones por ti, apúntalo a
[`AI-AGENTS.md`](AI-AGENTS.md), que documenta toda la superficie de control: el contrato
de comando, cada verbo con sus argumentos y valor de retorno, y las reglas de seguridad que un
agente debe respetar.

## 13. Resolución de problemas y FAQ

**¿Dónde están los logs?** Bajo el directorio de estado del módulo,
`/data/adb/vdbackup/logs/`. El progreso en vivo de una operación en curso está en
`progress-<opid>.json`, y la **traza de auditoría** de acciones mutables (restore, delete,
import, cambios de SSAID) está en `audit.jsonl`.

**Un backup/restore parece atascado o cerré la WebUI.** Las operaciones corren desacopladas, así que
cerrar la WebUI no las detiene. Reabre la WebUI y se reacopla a cualquier operación en
curso y muestra el progreso actual.

**Recibí un mensaje `ERR_...`.** Los errores se reportan con un código claro. Algunos comunes:
- `ERR_VERIFY`, un archive escrito no coincidió con el hash de su manifest (la verificación
  atrapó un backup malo). Vuelve a correr el backup.
- `ERR_RESTORE_TEST`, un restore-test falló, el backup no extrajo/verificó
  limpiamente y tu app viva quedó intacta.
- `ERR_UNSAFE_ARCHIVE`, un archive fue rechazado porque intentó escribir fuera de su
  directorio objetivo (rutas absolutas o con `..`). Esto te protege de una copia manipulada.
  No se escribió nada.
- `ERR_QUOTA`, un remoto de nube no tenía suficiente espacio libre para un upload de una copia Completa, el backup
  se detuvo antes de subir nada.
- `ERR_CRYPTO_PASS`, el cifrado está activado pero no se dio ni hay guardada ninguna frase de contraseña, o la
  que se dio es incorrecta.
- `ERR_DEST_AUTH`, el destino rechazó el inicio de sesión. Con una tarjeta SD o unidad USB, comprueba que esté
  insertada.
- `ERR_DEST_UNREACH` o `ERR_DEST_TIMEOUT`, no se pudo acceder al destino, o tardó demasiado en responder.
  Comprueba la red y la dirección.
- `ERR_DEST_DENIED` o `ERR_DEST_PATH`, el inicio de sesión funciona, pero esa carpeta no se puede usar: falta
  permiso, o no existe.
- `ERR_RESTORE_SPACE`, no hay espacio libre suficiente para restaurar. Se comprueba antes de empezar, así que no
  se cambió nada.
- `ERR_NO_ITEMS`, la copia no tiene ninguno de los elementos que seleccionaste.
- `ERR_MIRROR_ENC`, un Espejo no se puede cifrar. Usa Completa o Snapshot para una copia cifrada.
- `ERR_DEST_EXISTS` o `ERR_REMOTE_EXISTS`, otro destino o remoto ya usa ese nombre.
- `WARN_SNAPSHOT_PARTIAL`, el snapshot se guardó sin algunos archivos que no se pudieron leer.
- `ERR_CANCELLED`, cancelaste la operación.
- `ERR_WORKER_DIED`, la operación se detuvo antes de poder terminar, a menudo porque el dispositivo se quedó con
  poca memoria. Ejecútala de nuevo.

**Mi destino remoto falla.** Usa el **test** de destino en la pestaña Destinos para
validar credenciales y conectividad. Recuerda que solo los destinos de nube necesitan
la red, el backup/restauración local es totalmente offline.

**¿Algo de esto envía datos a algún servidor o descarga en runtime?** No informa nada sobre ti ni sobre tus backups
a nadie. Aparte de los destinos de nube que configuras, usa la red para dos cosas. Busca actualizaciones del módulo
y las instala, y la instalación automática se puede desactivar en la pestaña **Actualizaciones**. Solo en la edición
**lite**, descarga `rclone` y `restic` una vez, después de que lo aceptes.

**¿Mi backup se restaurará en un teléfono diferente?** Sí, los backups son portables y no
están atados al hardware del dispositivo. (SSAID es la única excepción específica de dispositivo, y es opt-in
y aplicado-en-el-reboot, ve la [sección 10](#10-ssaid-android_id-del-dispositivo).)

**Mi backup cifrado no abre, perdí la frase de contraseña.** No hay backdoor de recuperación
por diseño, la frase de contraseña es lo que protege el backup. Mantenla a salvo.

## 14. Desinstalar

Desinstala VDBackup como cualquier otro módulo desde tu gestor KernelSU / APatch / Magisk. La desinstalación **conserva tu configuración** y elimina solo el estado transitorio, así que reinstalar luego retoma tu configuración, destinos y programaciones. Mantiene tus copias en `/sdcard/VDBackup` (formatos estándar, abribles en un PC sin el módulo), tu configuración en `/data/adb/vdbackup`, y tus credenciales guardadas, el rclone.conf y la clave age en `/data/misc_ce/0/vdbackup` (cifrado por credencial, bloqueado hasta el primer desbloqueo). Para eliminar alguno de ellos también, borra ese directorio manualmente tras desinstalar.

<!-- doc-footer -->

---

> _Esta documentación se generó con Claude (Anthropic) y la mantiene VD171. Las correcciones y mejoras son bienvenidas, consulta [CONTRIBUTING.md](CONTRIBUTING.md)._
