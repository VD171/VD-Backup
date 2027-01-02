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

> **Languages:** [English](../AI-AGENTS.md) · [العربية](../ar/AI-AGENTS.md) · [Čeština](../cs/AI-AGENTS.md) · [Deutsch](../de/AI-AGENTS.md) · Español · [فارسی](../fa/AI-AGENTS.md) · [Français](../fr/AI-AGENTS.md) · [हिन्दी](../hi/AI-AGENTS.md) · [Bahasa Indonesia](../id/AI-AGENTS.md) · [Italiano](../it/AI-AGENTS.md) · [日本語](../ja/AI-AGENTS.md) · [한국어](../ko/AI-AGENTS.md) · [Nederlands](../nl/AI-AGENTS.md) · [Polski](../pl/AI-AGENTS.md) · [Português](../pt/AI-AGENTS.md) · [Русский](../ru/AI-AGENTS.md) · [Svenska](../sv/AI-AGENTS.md) · [ไทย](../th/AI-AGENTS.md) · [Türkçe](../tr/AI-AGENTS.md) · [Українська](../uk/AI-AGENTS.md) · [Tiếng Việt](../vi/AI-AGENTS.md) · [中文](../zh/AI-AGENTS.md)

---

# Controlar VDBackup desde un agente de IA

VDBackup está construido para que un asistente o agente de IA pueda administrar **toda**
acción y contenido del módulo de forma headless, igual que una persona lo hace por la WebUI. La
WebUI es solo un cliente de una pequeña API JSON, tu agente es otro. Usa la API,
no raspes la WebUI.

## El contrato

Todo pasa por un único punto de entrada, ejecutado como root en el dispositivo:

```
sh /data/adb/modules/vdbackup/scripts/helper.sh <verb> <base64(JSON-args)>
```

- Los argumentos son un único objeto JSON, **codificado en base64**, pasado como un único token argv.
- El comando imprime **un objeto JSON** en stdout: `{"ok":true,...}` o
  `{"ok":false,"code":"ERR_...","message":"..."}`. Parsea eso, nunca raspes texto.
- Las operaciones largas (`backup`, `restore`, `import` y cualquier otro verbo que la tabla de abajo muestre
  devolviendo `{ok,opid}`) responden `{"ok":true,"opid":"..."}` inmediatamente y corren **desacopladas**
  (sobreviven a que el llamador/WebUI desaparezca). Haz poll de su progreso, no están terminadas cuando la
  llamada retorna.
- `progress` y `cancel` reciben **el base64 de la cadena opid cruda**, no un objeto JSON.
- Una restauración terminada puede llevar un `warn` no fatal junto a `ok:true`: `WARN_KEYSTORE_SECRETS` (alguna clave de KeyStore o cuenta de la app no se pudo recuperar, puede que el usuario tenga que iniciar sesión de nuevo) o `WARN_KEYSTORE_BACKEND_CHANGED` (el backend de KeyStore/KeyMint cambió desde el backup, así que esos secretos están seguramente perdidos). Muéstralo, no lo trates como un fallo. `WARN_ACCESS_NOT_RESTORED` significa que la aplicación volvió, pero Android se negó a devolverle el acceso a las notificaciones o a la accesibilidad, así que el usuario tiene que activarlo de nuevo.
- Cada operación termina con un resultado. Una cancelada acaba con `done:true`, `ok:false` y
  `ERR_CANCELLED`, y una cuyo worker murió (terminado por el sistema, por ejemplo) acaba con
  `ERR_WORKER_DIED`.

Un pequeño helper para tu shell:

```sh
b64() { printf '%s' "$1" | base64 -w0; }
H=/data/adb/modules/vdbackup/scripts/helper.sh
sh "$H" backup "$(b64 '{"package":"com.example.app","mode":"full"}')"
```

Para controlarlo desde una estación de trabajo, ejecuta eso por tu canal root habitual hacia el dispositivo
(adb shell como root, o un setup de SSH-a-root). El módulo trae binarios empaquetados, así que
una vez instalado no necesita **nada de internet** para backup/restauración local, solo los destinos
de nube (`rclone`/`restic`/ssh) hablan con la red.

## Verbos

| Verbo | Args (JSON) | Devuelve |
|------|-------------|---------|
| `ping` | `{}` | `{ok,version,abi,crypto_ok}` (`crypto_ok` = están presentes las herramientas que necesita el cifrado por frase de contraseña) |
| `overview` | `{user?}` | `{ok:true,apps,instances,path_backups,jobs,backups_size,free,total}` conteos (tamaños en bytes): apps con backups, total de instancias de backup, backups de ruta independientes, trabajos programados, tamaño total de los backups, y el libre/total del sistema de archivos de los backups. No desacoplada, retorna de inmediato, usada por el resumen inicial de la WebUI. |
| `config-get` | `{}` | el objeto de config en bruto, sin el envoltorio `ok` (`{}` cuando aún no hay ninguno guardado) |
| `config-set` | el objeto de config, o solo las claves a cambiar | `{ok,saved}` se combina con la config guardada, así que las claves que omites se conservan. Las listas y los mapas por app `app_items`, `app_tags` y `app_note` se reemplazan enteros, así que envíalos completos: una entrada que omites se elimina |
| `keygen` | `{}` | `{ok,created,public}` o `{ok,exists,public}` crea el par de claves `age` del dispositivo, que solo sella el listado en el dispositivo de los backups cifrados. Los backups en sí se cifran con una frase de contraseña, y el par de claves se crea solo la primera vez que hace falta |
| `list-apps` | `{user?}` | `{ok,source,apps:[{package,label,system,versionCode}]}`. Cuando el helper de framework no está disponible (`source:"shell"`), cada entrada es solo `{package,base}` |
| `installed-packages` | `{}` | `{ok,packages}` nombres de los paquetes instalados para cualquier usuario de Android, en una sola llamada rápida. Si alguna lista no se puede leer, falla la llamada completa |
| `icon` | `{package,user?,vc?}` | `{ok,package,icon}` (PNG base64, cacheado por package+`vc`) |
| `backup` | ver abajo | `{ok,opid}` (desacoplada) |
| `restore` | ver abajo | `{ok,opid}` (desacoplada) |
| `import` | `{from,ref,password,salt,user}` | `{ok,opid}` (desacoplada) |
| `import-scan` | `{from,path}` | `{ok,from,backups:[...]}` |
| `progress` | base64(opid) | el `progress-<opid>.json` en vivo |
| `cancel` | base64(opid) | `{ok,cancelled}` |
| `list-ops` | `{}` | `{ok,ops:[...]}` (reacoplar tras reconectar) |
| `icons` | `{user?,items:[{package,vc}]}` | `{ok,icons:{<package>:<b64>}}` el `icon` por lotes, los paquetes sin icono se omiten |
| `list-backups` | `{package?,user?}` | `{ok,backups:[{ref,package,label,versionName,versionCode,created_at,mode,note,tags,pinned,encrypted,locked,items}]}` (`encrypted` = los metadatos están sellados, `locked` = cifrado y este dispositivo no puede leer ni siquiera el stub de listado, por ejemplo un backup de otro dispositivo, aun así se restaura con la frase de contraseña). Una entrada Mirror también lleva `dest`. `keystore_secrets` y `keystore_backend` indican si la app guarda secretos en KeyStore y en qué backend |
| `backup-index` | `{user?}` | `{ok,index:{<package>:<versionCode>}}` un mapa rápido del versionCode más reciente por paquete para el badge y el filtro de la pestaña Apps, sin el coste de un `list-backups` completo, un mirror (sin versionCode en el nombre de su directorio) se mapea a `0`, que la UI trata como respaldado, nunca como una versión obsoleta |
| `note-set` | `{ref,note?,tags?}` | `{ok}` establece o borra el nombre personalizado de una copia (`note`) y las `tags` libres, se guarda en un archivo adjunto que viaja con la copia, buscable desde `list-backups`. El `ref` debe estar en el almacén interno o en un destino local configurado |
| `pin-set` | `{ref,pinned}` | `{ok,pinned}` fija o desfija una copia para que la retención (`prune`) nunca la elimine, un marcador `.pinned` en el directorio del backup que viaja con él al exportar/importar, las mismas reglas de `ref` que `note-set` |
| `list-users` | `{}` | `{ok,users:[{id,name}]}` usuarios de Android del dispositivo (multiusuario). |
| `list-dirs` | `{path, files?}` | `{ok,path,parent,dirs:[...],files?:[...]}` subdirectorios de una ruta (el selector de archivo/carpeta), pasa `files:true` para listar también los archivos, para entradas que seleccionan un archivo. |
| `make-dir` | `{path, name}` | `{ok,path}` crea una subcarpeta en una ruta de almacenamiento (la acción Nueva carpeta del selector), confinado al almacenamiento, rechaza un nombre con una barra. |
| `path-list` | `{user?}` | `{ok,backups:[{ref,source,created_at,encryption,compression,encrypted,locked}]}` copias de carpeta/archivo independientes. |
| `provenance` | `{}` | manifiesto de auditoría de los binarios incluidos (`PROVENANCE.json`). |
| `backup-info` | `{ref,password?}` | `{ok,...}` todos los detalles de un backup (versión, origen de instalación, estado, fecha, modo, tamaño, ítems, conteos de permisos, dispositivo, `keystore_secrets`, `keystore_backend`). Para un backup cifrado devuelve `encrypted:true`, `unlocked:false` y solo los campos a nivel de stub. Pasa la frase de contraseña como `password` para leer los detalles sellados sin restaurar (`unlocked:true`, o `ERR_CRYPTO_PASS` cuando es incorrecta). `keystore_secrets` = la app guarda secretos tras una clave de Android KeyStore que ningún backup puede llevar, `keystore_backend` = la firma del backend KeyStore/KeyMint en el momento del backup |
| `keystore-info` | `{}` | `{ok,backend}` la firma del backend activo de KeyStore/KeyMint (p. ej. `teesim:77+trickystore`, o `stock`). Cambiar el backend invalida cada clave acuñada bajo el anterior, así que las apps con secretos respaldados por KeyStore (inicios de sesión) se cierran, úsalo para mostrar al usuario de qué dependen esos secretos. |
| `backup-icon` | `{ref}` | `{ok,icon}` PNG base64 desde el manifest (funciona cuando la app está desinstalada) |
| `backup-icons` | `{refs:[...]}` | `{ok,icons:{<ref>:<b64 or "">}}` `backup-icon` por lotes, `""` = sin icono, refs desconocidas omitidas |
| `delete-backup` | `{ref,force?}` | `{ok,deleted}` (ref debe estar bajo el directorio de backups). Se niega con `ERR_BASE_IN_USE` si hay copias diferenciales basadas en ella, `force:true` la elimina igualmente. |
| `prune` | `{package,user?,keep}` | `{ok,pruned:[...]}` conserva los N más recientes de un paquete. Actúa solo sobre el almacén interno: los backups guardados en otro destino local o en un remoto nunca se podan. Los backups fijados, y un Full que un Differential todavía necesita, se conservan siempre |
| `integrity-sweep` | `{user?}` | `{ok,opid}` (desacoplada) vuelve a comprobar cada backup Full y Differential de apps guardado, y los especiales, de carpeta, de /data/adb y de la bóveda KeyStore, en el almacén interno y en los destinos locales. En un backup en texto plano se vuelven a hashear sus archivos contra los checksums registrados al escribirlo, y se prueba si están dañados sus APK, que no tienen checksum registrado. En uno cifrado (sin frase de contraseña) se buscan archivos vacíos, y archivos de datos ausentes cuando lo hizo este dispositivo. Los Mirror no están cubiertos. Solo lectura, siempre termina ok, el recuento queda en `sweep_result.json`, léelo con `sweep-result` |
| `sweep-result` | `{}` | `{ok,result}` el recuento de la última revisión de integridad (`{checked,ok,failed:[{package,backup,problem}]}`), o `result:null` si no se ha ejecutado ninguna |
| `log-read` | `{limit?}` | `{ok,entries:[...]}` registro de auditoría, del más reciente primero |
| `log-export` | `{user?}` | `{ok:true,path}` (ruta absoluta de un `.txt` escrito bajo el directorio de backups) o `{ok:false,code:"ERR_LOG_EXPORT"}`. Escribe una cabecera de compilación/dispositivo, las últimas 200 entradas de actividad y los registros de operaciones e instantáneas de progreso más recientes en un único archivo de texto visible para el usuario, para un informe de error. Los nombres de apps, los destinos y las rutas se ocultan. No desacoplada, retorna de inmediato. |
| `log-clear` | `{}` | `{ok,cleared}` borra el registro de actividad (`audit.jsonl`), conservando un único sello que registra el borrado y cuándo, de modo que el borrado sea en sí mismo auditable |
| `special-categories` | `{user?}` | `{ok,categories:[{id,available}]}` (messages/rcs/contacts/wifi/bluetooth/calendar/wallpaper/dns/system_settings, la última también marcada como `opt_in`) |
| `special-backup` | `{categories,compression?,encrypt_data?,password?,portable?,system_settings?,dest?,user?}` | `{ok,opid}` copia de todo el sistema (desacoplada). `dest` puede ser un destino local, como una tarjeta SD, uno de nube se rechaza con `ERR_DEST_INCOMPAT` y un volumen extraíble que no está montado con `ERR_DEST_AUTH`. La categoría `system_settings` también necesita `system_settings:true`, ver abajo |
| `special-restore` | `{ref,confirm:true,categories?,password?,system_settings?,user?}` | `{ok,opid}` (requiere reinicio, `confirm` la protege). Restaura al usuario del que se hizo el backup, `user` solo se usa cuando el backup no registra ninguno |
| `special-list` | `{user?,dest?}` | `{ok,backups:[{ref,created_at,categories,encrypted,locked}]}` el almacén interno, o el destino local indicado en `dest` |
| `special-import` | `{ref,categories?,password?,user?}` | `{ok,opid}` (desacoplada) FUSIÓN entre dispositivos de los sidecars `sms`/`calls`/`calendar` de una copia especial (interna o en un destino local) en los providers actuales vía `content insert`, aditiva, así que puede duplicar filas. Una fila cuyo texto lleva un salto de línea, o que el provider rechaza, se omite y se cuenta. `contacts` trae solo el registro de llamadas, los contactos en sí y `rcs` no se admiten y se reportan como tales, el recuento por categoría queda en `import_result.json`, léelo con `import-result` |
| `import-result` | `{}` | `{ok,result}` el recuento de la última special-import entre dispositivos (`{imported:[{category,status,count,skipped}]}`, `status` es `imported`, `locked`, `unsupported` o `no_calendar`), o `result:null` si no se ha ejecutado ninguna |
| `path-backup` | `{path,compression?,encrypt_data?,password?,dest?,user?}` | `{ok,opid}` respalda cualquier ruta absoluta como `tar.zst`+`manifest.json` bajo `.paths/` (desacoplada). Se cifra cuando `encrypt_data` es true o se envía un `password` |
| `path-restore` | `{ref,confirm:true,password?}` | `{ok,opid}` restaura un backup de ruta a su ubicación original (`confirm` la protege, desacoplada) |
| `adb-list` | `{path?}` | `{ok,path,entries:[{name,type,size,has_children}]}` un nivel perezoso del árbol de /data/adb (por defecto `/data/adb`), para el selector. |
| `adb-du` | `{path}` | `{ok,path,size}` tamaño recursivo en bytes de un subárbol de /data/adb, a demanda. |
| `adb-backup` | `{paths?,exclude?,compression?,encrypt_data?,password?,dest?}` | `{ok,opid}` respalda /data/adb, total (omite `paths`) o las sub-rutas elegidas, con fidelidad SELinux/propietario por archivo, bajo `.adb/` (desacoplada) |
| `adb-restore` | `{ref,paths?,confirm:true,password?}` | `{ok,opid}` restaura un backup de /data/adb SOBRE el árbol vivo, total o sub-rutas elegidas, conservando el contexto de cada archivo (nunca un chcon general), `confirm` la protege (desacoplada) |
| `adb-backups` | `{}` | `{ok,backups:[{ref,created_at,mode,paths,encryption,encrypted,locked}]}` los backups del sistema de archivos /data/adb. |
| `adb-index` | `{ref,password?}` | `{ok,lines:[...]}` el listado de archivos detallado almacenado de un backup, para el selector de árbol de restauración. Un backup cifrado sella también esta lista, así que necesita el `password`. |
| `keystore-backup` | `{password}` | `{ok,opid}` toma una instantánea del KeyStore del dispositivo (`/data/misc/keystore`) + la cripto del backend KeyMint activo como una unidad, SIEMPRE cifrada con frase de contraseña (material de clave crudo), bajo `.keystore/` (desacoplado). Material de recuperación del dispositivo para que los inicios de sesión de apps ligados a KeyStore sobrevivan a un wipe. |
| `keystore-restore` | `{ref,confirm:true,password}` | `{ok,opid}` restaura una bóveda. Rechaza con `ERR_KS_BACKEND_MISMATCH` si el backend cambió (las claves no se descifrarían), toma una instantánea del keystore actual para rollback, y aplica el intercambio en el PRÓXIMO reinicio (post-fs-data, antes de que keystore2 abra la db). Termina con `WARN_KS_REBOOT`. Con otro bloqueo de pantalla u otra instalación, solo vuelven las claves de las apps instaladas, en vivo, y termina con `WARN_KS_APPS`, o con `ERR_KS_OTHER_LOCK` cuando la bóveda no sabe de qué app es cada clave. `confirm` la protege (desacoplado). |
| `keystore-backups` | `{}` | `{ok,backend,backups:[{ref,created_at,keystore_backend,sha256}]}` los backups de bóveda locales + el backend en ejecución ahora. |
| `keystore-safeguard` | `{}` | `{ok,saved\|skipped}` crea una instantánea proactiva, local, solo-root, keep-last-N de buen estado conocido del keystore (+ cripto del backend), deduplicada por sha. Se ejecuta en el arranque mediante `service.sh`, desactivable vía config `keystore_safeguard=false`, profundidad vía `keystore_safeguard_keep` (por defecto 3). |
| `keystore-safeguards` | `{}` | `{ok,backend,safeguards:[{ref,ts,backend,size}]}` las salvaguardas proactivas (la más nueva primero). |
| `keystore-safeguard-restore` | `{ref,confirm:true}` | `{ok,opid}` restaura una salvaguarda (mismo gate de backend + rollback + aplicación en el arranque que `keystore-restore`). Termina con `WARN_KS_REBOOT` (desacoplado). |
| `keystore-app-check` | `{package,user?}` | `{ok,keystore}` comprobación previa de solo lectura: si una app instalada conserva secretos respaldados por KeyStore (un marcador `shared_prefs` o una clave `keystore2` para su uid), para que el diálogo de backup pueda avisar antes del backup, no solo en los detalles del backup después. |
| `sysmount-status` | `{}` | `{ok,nomount,nm,ksu,live_capable,metamodule}` (`metamodule` = el metamódulo de montaje activo, vacío cuando no se encontró ninguno) |
| `sysmount-add` / `sysmount-del` / `sysmount-list` | `{package,priv?,force?}` | monta una app instalada como app de sistema (submódulo systemless, en vivo vía NoMount, si no al próximo arranque), `priv:true` la sirve desde `/system/priv-app` y escribe automáticamente su lista de permitidos privapp-permissions. `sysmount-add` devuelve `{ok,package,location,live,reboot_needed,install_source,install_source_opid,privapp_perms,hide_hint}` y además borra el origen de instalación registrado de la app. Devuelve `ERR_SYSMOUNT_BUSY` mientras otro cambio de montaje está en curso, y `ERR_ALREADY_MOUNTED` (con `by` y `sub`) cuando el paquete ya está montado en el contenedor compartido, pasa `force:true` para reemplazarlo. `sysmount-del` quita un montaje y, cuando era el último, autodestruye el contenedor de montaje vacío (`container_removed:true`) (`sysmount-list`: `{ok,mounts:[{package,sub}]}`) |
| `sysmount-verify` | `{package?}` | `{ok,verifies:[{package,sub,ctx_ok,mounted_system,reboot_pending,healthy}]}` salud de cada montaje (todos, o uno): `ctx_ok` es la etiqueta SELinux `system_file` que PMS necesita, `mounted_system` es si PMS ya lo sirve desde `/system`, `reboot_pending` es esperar un reinicio. El origen de instalación (señal delatora) se verifica con `install-source-status` |
| `sysmount-gc` | `{}` | `{ok,container_removed}` autorreparación: elimina el contenedor de montaje si no queda ningún montaje (p. ej. el usuario borró las apps montadas a mano). Se ejecuta al arranque y es invocable desde la UI |
| `hma-status` | `{packages:[...]}` | `{ok,hma_installed,config,results:[{package,hidden}]}` solo lectura: ¿están los paquetes dados configurados para ocultarse en HMA-OSS? Un paquete está `hidden` si está en el `appList` de una plantilla de lista negra o en cualquier `extraAppList` por destino de la configuración en vivo. Nunca cambia HMA-OSS (ocultar sigue siendo tarea del usuario), se usa para verificar y avisar, no para actuar |
| `sysmount-migrate` | `{}` | `{ok,migrated}` única vez, idempotente: mueve los montajes del módulo heredado por herramienta al módulo de flota compartido `vdsysmount` (ambos módulos VD montan aquí). Las transiciones NoMount son en vivo, un metamódulo de superposición toma el siguiente reinicio (el módulo antiguo queda marcado para eliminación). Se ejecuta al arranque |
| `sysmount-apk` | `{apk,splits?,priv?,package?,force?}` | monta un archivo APK cargado de lado directamente como app de sistema sin instalarlo primero (`splits` es un array de rutas de APK divididos montados junto a la base, `force:true` reemplaza un montaje existente, si no devuelve `ERR_ALREADY_MOUNTED` con `by` y `sub`) (sin pm-install, sin entrada en /data), un montaje nuevo no registra ningún origen de instalación, así que parece de fábrica, `priv:true` la sirve desde `/system/priv-app` pero NO genera automáticamente una lista de permitidos privapp-permissions (el paquete no se instala primero), la carpeta de montaje se nombra por `package` cuando se da, si no por el nombre base del APK. Devuelve `{ok,folder,location,live,reboot_needed,privapp_autogen,hide_hint}`, `hide_hint` pide a la UI que sugiera ocultar la nueva app de sistema con HMA-OSS y su ruta de montaje con SUSFS |
| `install-source-status` | `{package}` | `{ok,installer,initiating,originating,package_source,system,system_mounted,is_tell}` el origen de instalación en vivo de una app y si es una señal delatora (una app de sistema que aún lleva un instalador de tienda), solo lectura, igual para cada usuario |
| `install-source` | `{package,mode:"clear"\|"store",installer?}` | `{ok,opid}` establece o borra el origen de instalación registrado de una app instalada (desacoplado). `clear` hace que parezca una app de sistema, `store` establece el instalador y el paquete iniciador en la Play Store. La base de datos de paquetes se respalda primero, surte efecto tras un reboot |
| `verifier-health` | `{}` | `{ok,package_verifier_enable,user_consent,adb_installs,is_tell}` informe de solo lectura de los ajustes del verificador en tiempo de instalación, `is_tell` es true cuando el ajuste heredado `package_verifier_enable` está presente y no es `1` (una señal delatora de fidelidad que una compilación más antigua pudo dejar), limpiable al estado ausente de fábrica |
| `verifier-clean` | `{}` | `{ok,cleaned}` solo disparado por el usuario (nunca automático): elimina el ajuste heredado residual `package_verifier_enable` para que vuelva al estado ausente de fábrica, los ajustes modernos se dejan intactos |
| `companion-status` / `companion-install` | `{}` | estado del compañero de Google Drive `{ok,installed,bundled,versionCode}` / instalación bajo demanda `{ok,installed,hma}` |
| `telegram-check` | `{}` | `{ok,is_auth}` estado de la sesión de Telegram, además de la cuenta y el canal una vez iniciada la sesión. `is_auth:true` significa sesión iniciada, `ok:true` por sí solo no |
| `telegram-send-code` / `telegram-sign-in` | `{phone}` / `{phone,code,password?}` | inicio de sesión de Telegram, `sign-in` devuelve `2FA_REQUIRED` si la cuenta tiene 2FA y falta `password` |
| `telegram-logout` | `{}` | `{ok,loggedout}`, cierra la sesión de Telegram |
| `telegram-list` | `{}` | `{ok,backups:[{message_id,name,size,date}]}`, backups guardados en el canal de Telegram (los nombres son `<pkg>__<ts>_<vc>.vdb.tar`) |
| `telegram-pull` | `{message_id,name,user?}` | `{ok,opid}` descarga un backup de Telegram al almacenamiento local (desacoplada), después se restaura con el flujo normal de `restore` |
| `telegram-delete` | `{message_id}` | `{ok,deleted:[...]}` elimina una copia del canal de Telegram por `message_id` (lote: separado por comas) |
| `rclone-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,rref,package,tsvc,kind?,name?}]}`, backups Full guardados solo en el remoto en un destino rclone (`dest` es el id del destino, `rref` es `<pkg>/<ts_vc>`). Un Mirror allí viene con `mode:"mirror"`, su `user` y el paquete como `rref`. Un destino que aún no tiene backups devuelve una lista vacía, uno que falla devuelve `ERR_DEST_UNREACH`, `ERR_DEST_TIMEOUT`, `ERR_DEST_AUTH` (inicio de sesión rechazado), `ERR_DEST_DENIED` o `ERR_DEST_PATH`. `timeout` va en segundos (por defecto 30) |
| `rclone-pull` | `{dest,rref,user?}` | `{ok,opid}` descarga un backup de rclone guardado solo en el remoto al almacenamiento local (desacoplada), después se restaura con el flujo normal de `restore` |
| `rclone-delete` | `{dest,rref}` | `{ok,deleted}` elimina una copia de un remoto rclone, `rref` debe ser exactamente `<pkg>/<ts_vc>`. Para eliminar un Mirror, envía `{dest,rref:"<pkg>",mode:"mirror",user?}` |
| `snapshot-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,snapshot,sid,package,tsvc,host,user,size}]}` instantáneas restic que esta herramienta hizo en un destino restic (`dest` es el id del destino, `snapshot` es el id corto de restic, `package` viene de la etiqueta por paquete de la instantánea). La WebUI las combina con las listas de rclone y de Drive |
| `gdrive-list` | `{dest}` | `{ok,dest,backups:[{dest,rref,package,tsvc,folder}]}` copias Full almacenadas en un destino de Google Drive (mediante la app compañera), `rref` es `<pkg>/<ts_vc>` y `folder` es el id de carpeta de Drive que toman `gdrive-pull`/`gdrive-delete`, o `{ok:false,code:"ERR_DRIVE"}` |
| `gdrive-pull` | `{dest,rref,folder,user?}` | `{ok,opid}` (desacoplada) descarga una copia de Drive almacenada solo en remoto al almacenamiento local (`rref` es `<pkg>/<ts_vc>`, `folder` es el id de carpeta de Drive de `gdrive-list`), luego se restaura por el flujo normal de `restore` |
| `gdrive-delete` | `{dest,folder}` | `{ok,deleted}` elimina una copia de un destino de Google Drive por su id de `folder` de Drive |
| `dests-list` / `dest-add` / `dest-test` / `dest-del` | `{}` / `{id,type,...}` / `{id,timeout?}` / `{id,force?}` | gestión de destinos. `type` es `local` (`path`), `rclone` (`remote`, `path?`), `restic` (`repo`, `password`), `gdrive` (`path?`) o `telegram` (`path?` = nombre o id del canal). `dests-list` devuelve `{ok,dests:[...]}`, `dest-add` devuelve `{ok,saved,removable}` (`removable:true` = una tarjeta SD o unidad USB sin cifrar), `dest-test` devuelve `{ok,reachable}`, y `dest-del` rechaza un destino local que todavía contiene backups de apps con `ERR_DEST_HAS_BACKUPS`, salvo con `force:true` |
| `remote-add` / `remote-list` / `remote-del` | `{name,backend,params:{...}}` | gestión de remotos rclone (crea la entrada `rclone.conf` a la que apunta un dest `type:"rclone"`), `backend` puede ser cualquier backend de rclone, sin lista blanca (`{ok,name,backend}` / `{ok,remotes:[{name,type}]}` / `{ok,deleted}`) |
| `remote-authorize` | `{backend,client_id?,client_secret?}` | `{ok:true,url}` (el motor ya abrió el navegador del teléfono en esa URL de consentimiento mediante un intent VIEW de Android) o `{ok:false,code:"ERR_AUTHORIZE"}`. Ejecuta `rclone authorize <backend>` en un servidor de callback local (`127.0.0.1:53682`) para OAuth en el dispositivo. |
| `remote-authorize-poll` | `{}` | `{ok:true,done:false,url}` mientras espera, `{ok:true,done:true,token}` una vez que el usuario consintió (el `token` que se pasa a `remote-add`), o `{ok:false,code:"ERR_AUTHORIZE"}`. |
| `remote-authorize-cancel` | `{}` | `{ok:true,cancelled:true}`, detiene una autorización pendiente. |
| `cloud-status` | `{}` | `{ok,rclone,restic,fetchable,size}` (si los binarios `rclone`/`restic` están presentes, si esta edición `lite` puede obtenerlos, tamaño de la descarga en bytes) |
| `cloud-fetch` | `{}` | `{ok,opid}` (desacoplada) descarga+verifica+instala el addon `rclone`/`restic` en una edición `lite` |
| `schedule-set` / `schedule-list` / `schedule-delete` | ver abajo | trabajos agendados (un backup o una restauración, apuntan a una app, un conjunto o todas las apps) (`{ok,job}` / `{ok,jobs:[...]}` / `{ok,deleted}`) |
| `scheduler-tick` | `{}` | `{ok,now,checked,ran,auto}` ejecuta los trabajos vencidos + aplica la retención + el observador de copia automática (lo llama el heartbeat de arranque). Devuelve `{ok,skipped:"ce_locked"}` antes del primer desbloqueo |
| `update-check` | `{timeout?}` | `{ok,current_version,current_code,latest_version,latest_code,update_available,zipUrl,changelog,notes}` (no desacoplada, retorna de inmediato, `ERR_UPDATE_CHECK` en caso de fallo, ver abajo) |
| `backup-batch` | `{packages:[...], ...backup args}` | `{ok,opid}` (detached) respalda varias aplicaciones en una op independiente, el progreso lleva `n`/`of`. Un fallo por app no detiene el lote. |
| `restore-batch` | `{refs:[...],batch_password?,ssaid_pkgs?, ...restore args}` | `{ok,opid}` (desacoplada) restaura muchos backups en una sola op desacoplada, el progreso lleva `n`/`of`. Un fallo por app no detiene el lote. `batch_password` se prueba en las apps cuya frase de contraseña guardada no funciona, `ssaid_pkgs` enumera las únicas apps cuyo SSAID se restaura. |
| `list-volumes` | `{}` | `{ok,volumes:[{path,removable,id?}]}` volúmenes de almacenamiento para el selector de carpetas: interno más SD/USB extraíble. |
| `config-export` | `{password,dest?}` | `{ok,opid}` (desacoplada) exporta config, trabajos, destinos, credenciales y claves a un único archivo cifrado con frase de contraseña, bajo `.export/` en el directorio de backups, o en el destino local indicado en `dest` (uno de nube se rechaza). El inicio de sesión de Telegram no se incluye. |
| `config-import` | `{ref,password}` | `{ok,opid}` (desacoplada) combina un archivo de config exportado en este dispositivo. Las entradas con el mismo nombre se reemplazan por las importadas, todo lo demás se conserva. La clave de cifrado propia de este dispositivo se mantiene, y la importada se le añade. |
| `config-exports` | `{dest?}` | `{ok,exports:[{ref,name,size}]}` enumera los archivos de config cifrados disponibles para importar. |
| `wipe-credentials` | `{}` | `{ok,wiped}` elimina todos los inicios de sesión guardados: contraseñas de destinos, frases de contraseña por defecto, los remotos rclone, la sesión de Telegram y la clave de cifrado del dispositivo. Los destinos, trabajos y backups permanecen. |
| `reset-data` | `{config?,backups?}` | `{ok,reset}` empieza de cero, y no se puede deshacer (la WebUI pide una confirmación explícita). Borra únicamente el estado, las credenciales y las carpetas de backup locales del propio módulo. Nunca toca lo que está almacenado en un remoto de nube. `backups:true` borra las carpetas de backup locales. `config:true` borra la config, los destinos, los trabajos, las claves y las credenciales de este módulo, incluidos los inicios de sesión de rclone y la sesión de Telegram guardados en este dispositivo. `reset` indica qué se borró |
| `pass-set-global` | `{password}` | `{ok,set}` guarda (o, con un `password` vacío, borra) la frase de contraseña de backup global por defecto, solo-root y solo-escritura, el valor nunca se devuelve, `set` indica si ahora hay una guardada |
| `pass-set-app` | `{package,password}` | `{ok,set}` guarda o borra una frase de contraseña por defecto por app (un `password` vacío la borra), usada para ese paquete cuando no se da una frase de contraseña explícita |
| `pass-status` | `{package?}` | `{ok,global,app}` si hay una frase de contraseña global por defecto guardada y, cuando se da `package`, si esa app tiene la suya propia, solo booleanos, nunca la frase de contraseña en sí |
| `log-prune` | `{}` | `{ok,pruned}` poda registros de ops hace tiempo terminadas, limita el registro de auditoría y elimina iconos obsoletos (lo llama el servicio de arranque). |
| `sanitize` | `{}` | `{ok,sanitized}` reafirma la visibilidad (0755) de las carpetas de backup en cada usuario de Android, para que un gestor de archivos pueda abrir carpetas que una copia root en bruto o un backup anterior a v1.03.2 dejaron accesibles solo para el propietario, y mantiene las carpetas fuera de las galerías. |
| `boot-sweep` | `{}` | `{ok,reaped}` limpia los restos de un backup que fue interrumpido o terminado a la fuerza (lo llama el servicio de arranque), un backup que falla o se cancela ya lo limpia su propio worker. |
| `sysrestore-sweep` / `keystore-vault-apply` | ninguno | hooks de arranque, no pensados para que los llame un agente: el primero aplica los datos de una restauración-como-sistema pendiente, el segundo pone en su sitio una bóveda KeyStore armada por `keystore-restore` |

> Los montajes de apps de sistema viven en el módulo de flota compartido `/data/adb/modules/vdsysmount` (un módulo de carga neutral sembrado byte a byte idéntico por el módulo VD que monte primero). La procedencia de cada montaje se guarda bajo `vdsysmount/.vdmeta/<sub>/<pkg>` (fuera del árbol `system/` superpuesto), y el módulo se autodestruye cuando no queda ningún montaje, desde cualquiera de las dos herramientas.

### Campos de `progress`

Hacer poll de `progress` devuelve el `progress-<opid>.json` en vivo de la operación. Estos son los
**campos base** (`item` se descarta cuando la operación termina):

| Campo | Tipo | Significado |
|-------|------|-------------|
| `opid` | string | el id de la operación |
| `percent` | int | 0-100 de avance |
| `phase` | string | el label de la fase actual |
| `item` | string | el tipo de ítem que se está procesando ahora |
| `done` | bool | true en una escritura terminal (finish / dry-run / restore-test) |

Una escritura terminal añade `ok` (bool), `code` (`ERR_NONE` si todo fue bien) y a veces `warn`.

Una operación en curso también puede llevar estos campos en vivo **opcionales**. Están ausentes o
vacíos cuando son desconocidos, y se **omiten en las escrituras terminales** (un lote terminado conserva
`n` y `of`):

| Campo | Tipo | Significado |
|-------|------|-------------|
| `rate` | string | velocidad de transferencia, p. ej. `"4.2 MiB/s"` (vacío = desconocido) |
| `eta` | string | tiempo restante estimado, p. ej. `"1m12s"` (vacío = desconocido) |
| `n` | int | índice del ítem actual (0 = desconocido) |
| `of` | int | total de ítems (0 = desconocido) |
| `cur` | string | nombre del ítem actual (vacío = ninguno) |

Las transferencias de rclone llenan `rate`/`eta` (el percent viene de rclone), los backups Full
locales llenan `n`/`of`/`cur`, y un lote llena `eta` con su propia estimación. Los labels de fase incluyen la fase de sello de checksum
**`verified`** y, para transferencias de nube, **`transfer`** y **`mirror <item>`**.

### Args de `backup`

```json
{
  "package": "com.example.app",
  "user": 0,
  "mode": "full",                 // full | snapshot | mirror | differential
  "compression": "zstd:10",       // none | lz4 | zstd[:N] | gzip
  "items": ["apk","data","data_de","obb","external","media"],
  "encrypt_data": false,
  "encrypt_apk": false,
  "password": "...",              // necesaria cuando encrypt_data o encrypt_apk es true,
                                  // salvo que haya una frase de contraseña por defecto guardada
  "dest": "local",                // local | <destination id>
  "verify": true,                 // vuelve a hashear cada archivo contra el manifest (activado por defecto en Full)
  "dry_run": false,               // true = informa un plan de tamaños, no escribe nada
  "ssaid": false,                 // OPT-IN, ver abajo
  "netpolicy": false,             // OPT-IN, la política de red por app
  "manual": false                 // true = un único backup interactivo, conserva exactamente estos ítems,
                                  // omitido/false deja que config.app_items (un mapa de ítems por app)
                                  // sustituya el conjunto en ejecuciones masivas, automáticas y programadas
}
```

Pedir cifrado sin una frase de contraseña, y sin una por defecto guardada, falla con
`ERR_CRYPTO_PASS`. Nada se escribe en texto claro: un modo que no se puede cifrar
rechaza la operación, con `ERR_MIRROR_ENC` o `ERR_DIFF_ENC`.

`restore`/`import` reciben `{ref}` (un dir de backup / ref de scan). `restore` también acepta:
`"items"` (un subconjunto de los tipos de ítem del backup a restaurar, omítelo para todos, una
lista vacía se rechaza con `ERR_RESTORE`), `"test": true` (extrae a un dir temporal y verifica, sin tocar la app
instalada), `"password"` para un backup cifrado, `"ssaid"` y `"netpolicy"` (ambos opt-in) y las opciones de origen de instalación `"spoof_installer"`
(por defecto desde la config, fija el instalador como Play Store en el momento de la instalación) y
`"deep_spoof": true` (opt-in avanzado, además falsifica el paquete iniciador y el origen del paquete
editando la base de datos de paquetes, se aplica tras un reboot), `"as_system": true` (monta el/los APK respaldados como una app de sistema en lugar de instalarlos, por lo que la app pasa a ser una app de sistema en el próximo reboot, cuando un hook de arranque aplica los datos respaldados como una restauración de solo datos, y los datos cifrados no se difieren, sino que se restauran a mano tras el reboot) y `"data_only": true` (restaura solo los datos a una app ya presente, usado por ese hook de arranque). `sysrestore-sweep` es ese propio hook de arranque (ejecutado desde service.sh en el arranque, aplicando cada restauración-como-sistema pendiente en cuanto la app tiene un uid). `import` recibe
`"from": "neo" | "databackup"` y, para un backup Neo cifrado, `"password"`.

Un snapshot o un mirror se restaura por destino y paquete, sin `ref`: envía
`{"mode":"snapshot","dest":"<id>","package":"com.example.app","snapshot":"<id>"}` (omite
`snapshot` para el más reciente de ese paquete) o
`{"mode":"mirror","dest":"<id>","package":"com.example.app"}`, más `"user"` cuando no es el
propietario. Un mirror también respeta `"items"`.
En un destino compartido, cada usuario de Android tiene su propio Mirror de la app.
`"test": true` es para un backup con `ref`, un snapshot o un mirror lo rechaza con `ERR_INVALID_ARGS`.
Una restauración lo comprueba todo antes de su primer cambio: si falta espacio falla con `ERR_RESTORE_SPACE`, si el
backup no tiene ninguno de los `items` pedidos falla con `ERR_NO_ITEMS`, y en ambos casos la app queda intacta.

### Args de `schedule-set`

Un trabajo agendado elige **un** objetivo y una **acción**:

```json
{
  "id": "nightly-games",
  "action": "backup",             // "backup" (por defecto) | "restore"
  "package": "com.example.app",   // una app   (O)
  "packages": ["com.a","com.b"],  // un conjunto de apps   (O)
  "all": true,                    // todas las apps instaladas por el usuario, menos la lista de apps excluidas
  "user": 0,                      // un usuario de Android a respaldar (predeterminado 0, el propietario)
  "users": "all",                 // O varios usuarios: "all" (cada usuario al ejecutar) | [0, 10]
  "cron": "daily",                // hourly | daily | weekly
  "at": "02:30",                  // HH:MM
  "mode": "full",
  "dest": "local",
  "keep": 5,
  "items": ["apk","data"],
  "require_wifi": false,          // gate: solo corre en Wi-Fi
  "require_charging": false,      // gate: solo corre mientras carga
  "min_battery": 0,               // gate: solo corre con batería >= este % (0-100)
  "days": [1,2,3,4,5]             // gate: solo corre en estos días de la semana (0=domingo)
}
```

Pasa exactamente **uno** de `package`, `packages` o `all` como objetivo. Un trabajo `backup`
conserva los habituales `mode`/`dest`/`keep`/`items` (omite `items` para todo). Una app con su propio
conjunto en el mapa de config `app_items` usa ese conjunto. `keep` poda solo el almacén interno, así que las
copias que viven únicamente en otro destino local o en un remoto no se podan. Un trabajo `restore`
(`action: "restore"`) restaura el backup **más reciente** de cada app objetivo (o una
`ref` explícita) y **sobrescribe los datos actuales de la app en cada ejecución**: es deliberado y opcional,
así que configúralo solo a petición directa del usuario.

«Más reciente» se busca en el almacén interno y en los destinos locales configurados, y solo entre los
backups hechos del usuario al que se dirige el trabajo. Con el cifrado activado, un trabajo `mirror` se
rechaza con `ERR_MIRROR_ENC` salvo que lleve `encrypt_data: false` y `encrypt_apk: false`, porque un Mirror
son archivos sin cifrar. `schedule-list` marca con `blocked` un trabajo guardado que sería rechazado.

Define los usuarios objetivo con `user` (un único id de usuario de Android, predeterminado 0,
el propietario) o `users`: un array de ids, o la cadena `"all"` para cubrir cada usuario
presente al momento de ejecutar, de modo que un perfil de trabajo añadido después se siga
respaldando. El trabajo ejecuta un backup por usuario. Si no das ninguno de los dos campos,
usa el propietario (usuario 0).

### Gating del programador

Un trabajo agendado puede llevar **condiciones de gate opcionales**. Cuando el gate de un trabajo
vencido no se cumple, se **omite y se reintenta en el siguiente tick, sin avanzar su
programación** (su `last_run` no se sella, así que dispara en cuanto la condición se cumple):

| Campo | Tipo | Gate |
|-------|------|------|
| `require_wifi` | bool | solo corre mientras hay Wi-Fi |
| `require_charging` | bool | solo corre mientras carga |
| `min_battery` | int (0-100) | solo corre con la batería en este nivel o por encima |
| `days` | array de int (0-6, 0=domingo) | solo corre en estos días de la semana |

Una comprobación mínima de **seguridad térmica** se aplica siempre además de estas: una op
agendada se omite mientras el dispositivo está críticamente caliente. Cada omisión de gate se
escribe en la traza de auditoría como `op:"scheduler-gated"` con un `reason` de `wifi` /
`charging` / `battery` / `days` / `thermal`.

### Fiabilidad del lote

Un lote (`backup-batch` con `packages`, `restore-batch` con `refs`) ejecuta cada app en su propio subshell, de modo que una app no pueda romper las demás:

- **`batch_app_timeout`** (config, segundos, predeterminado `1800`, `0` lo desactiva): si una app tarda más, su árbol de procesos se termina, se registra como `ERR_TIMEOUT` y el lote continúa, de modo que una app atascada nunca congele toda la ejecución.
- **Resultado parcial**: la escritura final incluye `ok`, `n` de `of`, un recuento `fails` `{code:count}` (p. ej. `{"ERR_NO_SPACE":24}`), `failed` (`[{pkg,code}]`, qué apps fallaron y por qué), `skipped` (cuántas se dejaron fuera a propósito, como el gestor de root) y `free` (bytes libres en el sistema de archivos de las copias). Un lote parcial es `ERR_BATCH_PARTIAL`, nunca un error ciego.
- **Un reintento**: una app que falla por un motivo pasajero (una escritura incompleta, una transferencia cortada) se intenta una vez más antes de contar como fallida.
- **Ritmo térmico** (config `thermal_throttle`, activado por defecto): entre apps el worker se pausa para enfriarse cuando el dispositivo está caliente, emitiendo una fase de progreso `cooling`, para que una ejecución larga no sobrecaliente el dispositivo.
- **Estimación de espacio previa** (config `space_preflight`, activada por defecto): antes de un lote hacia un destino local, se suman los datos sin comprimir de las apps seleccionadas, si ya superan el espacio libre del destino, el lote se detiene de antemano con `ERR_NO_SPACE` (más un campo `need`) en lugar de llenar el disco a medias. Se omite en destinos remotos en streaming.

### Carpetas, nubes y edición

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

`path-backup` con `paths` hace una copia por carpeta, y `keep` elimina las más antiguas de cada
una. Una programación con `kind` `files` o `adb` no lleva app, y `files` rechaza `/data/adb`
con `ERR_JOB_PATH`. `restore-batch` con `cloud` descarga cada elemento, lo restaura y elimina
la copia descargada. Las listas de la nube muestran las copias de carpetas y de `/data/adb` con
`kind` `path` o `adb` y `package` vacío. `snapshot-delete` recibe el `sid` completo de
`snapshot-list`, y avisa con `WARN_SNAPSHOT_SPACE` cuando no se pudo liberar el espacio.
`remote-info` nunca devuelve contraseñas, y `edit` cambia solo los parámetros que envíes.

Con la clave de config `cloud_keep=true`, `keep` también elimina las copias más antiguas en la nube o en
el repositorio de Snapshots. Cuenta solo lo que envió este dispositivo, y termina con `WARN_CLOUD_KEEP`
cuando algo no se pudo eliminar.

### Args de `remote-add`

Un destino de nube es un dest `type:"rclone"` que nombra un remoto `rclone`, crea
ese remoto primero con `remote-add`. El `backend` puede ser **cualquier backend de rclone**,
no hay lista blanca. `remote-add` acepta cualquier nombre de backend (`dropbox`, `onedrive`,
`box`, `pcloud`, `mega`, `b2`, `s3`, `sftp`, `smb`, `webdav`, `ftp`, `drive` y los ~70 otros
que soporta rclone), y los `params` se pasan directamente a la config de `rclone` como pares
`key=value`. Los campos de contraseña se guardan ofuscados, nunca en claro. Backends comunes
y sus `params`:

```
sftp   : host, port, user, pass           smb  : host, port, user, pass
ftp    : host, port, user, pass           webdav: url, vendor, user, pass
s3     : provider, access_key_id, secret_access_key, endpoint, region
drive  : token, scope                     (token = output of `rclone authorize "drive"`)
```

**OAuth en el dispositivo (sin PC).** Los backends que necesitan iniciar sesión por navegador
(Google Drive, Dropbox, OneDrive, Box, pCloud) no requieren un escritorio ni un token pegado a
mano. Llama a `remote-authorize` con `{backend}`: el motor ejecuta `rclone authorize <backend>`
contra un servidor de callback local (`127.0.0.1:53682`) y abre el propio navegador del teléfono
en la página de consentimiento del proveedor mediante un intent VIEW de Android, devolviendo
`{ok:true,url}` (o `{ok:false,code:"ERR_AUTHORIZE"}`). Sondea `remote-authorize-poll` (`{}`):
devuelve `{ok:true,done:false,url}` mientras espera y `{ok:true,done:true,token}` una vez que el
usuario aprueba, pasa ese `token` a `remote-add`. `remote-authorize-cancel` (`{}`) detiene una
autorización pendiente (`{ok:true,cancelled:true}`). Pegar a mano la salida de
`rclone authorize "<backend>"` desde cualquier computadora sigue siendo compatible como alternativa.

Google Drive tiene dos caminos: este remoto `drive` o la app complementaria opcional. rclone está retirando su
cliente OAuth compartido, así que usa el del propio usuario: pasa `client_id` y `client_secret` a
`remote-authorize`, y los mismos dos en los `params` de `remote-add` junto con el token. Un token solo funciona
con el cliente que lo pidió. Ambos terminan como destinos comunes.

### Política de red

El campo de config `network_policy` controla qué conexión pueden usar las transferencias de nube:
`any` (por defecto), `wifi`, `mobile`, u `off` (ninguna transferencia de nube). Defínelo con `config-set`. Cuando es `wifi` o
`mobile`, cada transferencia de nube (upload Full `rclone`/Drive, sync Mirror, backup/restauración
de snapshot `restic` remoto, restauración Mirror) revisa el transporte activo primero y
aborta con `ERR_NET_POLICY` si no coincide, tanto para trabajos manuales como agendados. Con
`off` todas se abortan con ese código.
Los destinos locales nunca se gatean.

### Integridad y cuota de nube

- **Sello de checksum (rclone, modo Full).** Tras una copia exitosa a un remoto `rclone`, con
  `verify` activado, el engine corre una comprobación de
  checksum remota (`rclone check`), una discrepancia falla la op con `ERR_VERIFY`. Los backends
  que no comparten ningún hash común con el lado local se omiten (no es un fallo).
- **Comprobación de cuota (nube, modo Full).** Antes de un upload en modo Full a un remoto
  `rclone`, el engine consulta el espacio libre del remoto (`rclone about --json`) y se niega con
  `ERR_QUOTA` si el backup no cabe. Los remotos que no reportan información de cuota se omiten. El
  modo Mirror es un delta sync y está exento.

### Binarios de nube (edición `lite`)

Una edición `full` trae todos los binarios empaquetados y nunca necesita red. La edición `lite`
omite los dos más grandes, `rclone` y `restic`, y los obtiene bajo demanda la primera vez que
corres una acción de nube o snapshot. `cloud-status` informa si ya están presentes, si esta
edición puede obtenerlos, y el tamaño de la descarga en bytes. `cloud-fetch` corre **desacoplada**
(haz poll de `progress` con su `opid`): descarga el addon `rclone`+`restic` por arquitectura, lo
verifica contra el SHA-256 incrustado en el módulo, y lo instala en el caché de runtime. Sus
fases de progreso son `downloading`, `verifying` e `installing`, el código final es `ERR_NONE` en
caso de éxito, o `ERR_FETCH` (descarga fallida) / `ERR_FETCH_VERIFY` (checksum no coincide,
descartado) en caso de fallo. En una edición `full` es innecesaria. Un `backup`/`restore` a un
destino de nube o snapshot en una edición `lite`, antes de que los binarios estén presentes,
falla con `ERR_CLOUD_FETCHABLE`, el cliente debe ofrecer correr `cloud-fetch`, y luego reintentar.

### Categorías de copias especiales

`special-categories` reporta qué categorías a nivel de todo el sistema tiene un dispositivo,
`special-backup` captura las que pasas en `categories` y `special-restore` las re-aplica. Las
categorías son:

| Categoría | Qué es | Semántica de restauración |
|----------|-----------|-------------------|
| `messages` | SMS/MMS | reemplazo del proveedor (borra + extrae) |
| `rcs` | chat RCS (Google Messages, `bugle_db`), también exportado de forma portátil a `rcs.json` | reemplazo de datos de la app (borra + extrae), mismo dispositivo |
| `contacts` | contactos y registro de llamadas | reemplazo del proveedor (borra + extrae) |
| `wifi` | redes Wi-Fi guardadas | reemplazo del proveedor (borra + extrae) |
| `bluetooth` | emparejamientos Bluetooth | reemplazo del proveedor (borra + extrae) |
| `calendar` | el proveedor de calendario (`com.android.providers.calendar`, app + datos), también exportado de forma portable a `calendar.json` | reemplazo del proveedor (borra + extrae) |
| `wallpaper` | fondo de pantalla de inicio y de bloqueo más `wallpaper_info.xml`, guardado en crudo (binario) | archivos reemplazados |
| `dns` | el modo y el especificador de DNS privado, leídos de settings | `settings put` idempotente |
| `system_settings` | el volcado completo de los ajustes system/global/secure | **opt-in**, `settings put` idempotente, sobrescribe los ajustes del dispositivo |

**`system_settings` es estrictamente opt-in y destructivo en la restauración.** Como `ssaid`,
sobrescribe los ajustes de todo el dispositivo cuando se restaura, así que está protegido tras un
consentimiento explícito del usuario y se escribe en la traza de auditoría. Enumerar la
categoría no basta: la llamada también debe llevar `"system_settings": true`, en el backup y en la
restauración, o se omite. Nunca la selecciones por defecto, solo a petición directa y deliberada del usuario.
Lo que pertenece al propio dispositivo nunca se escribe: sus identificadores, la depuración USB, el verificador de apps y el estado de la configuración inicial.

### Backup de ruta independiente

`path-backup` / `path-restore` respaldan y restauran **cualquier ruta absoluta**: una carpeta o un
solo archivo, en el almacenamiento compartido o bajo `/data`, fuera del modelo por-app. El archive
se escribe como `tar.zst` más un `manifest.json` en el propio formato de VDBackup (sellado con SHA-256,
con un kit RECOVERY cuando está cifrado) bajo `.paths/` en el directorio de backups.

```json
// path-backup
{ "path": "/sdcard/DCIM/Camera", "compression": "zstd:10",
  "encrypt_data": true, "password": "..." }
// path-restore
{ "ref": "<.paths ref>", "confirm": true, "password": "..." }
```

- La ruta de origen debe ser **absoluta** y estar bajo uno de los roots permitidos:
  `/storage/emulated`, `/data/media`, `/sdcard`, `/data`, o una tarjeta SD o unidad USB montada
  (`/storage/<id>`, `/mnt/media_rw/<id>`). Una ruta que no existe falla
  con `ERR_NO_PATH`, una ruta fuera de los roots permitidos, o una que contiene `..`, falla con
  `ERR_BAD_PATH`.
- `path-restore` escribe de vuelta en la ubicación original, así que es destructivo y requiere
  `"confirm": true`, una barrera de alta fricción, como `special-restore`. Un `ref` que no es un
  backup de ruta válido falla con `ERR_BAD_REF`.
- El **cifrado** está activo cuando `encrypt_data` es true, en la llamada o en la config, o cuando la llamada solo
  envía un `password`. La frase de contraseña es el `password`, o la guardada por defecto. Si no hay ninguna de
  las dos, el backup falla con `ERR_CRYPTO_PASS`, nunca se escribe en texto claro.
- Ambos corren **desacoplados**, haz poll de `progress` con el `opid` devuelto.

### Backup del sistema de archivos /data/adb

`adb-backup` / `adb-restore` respaldan y restauran el entorno root bajo /data/adb (módulos,
sus datos y configuraciones), guiados por un selector de árbol perezoso (`adb-list` un nivel a la
vez, `adb-du` para el tamaño de una carpeta a demanda).

- Total o selectivo en ambos extremos: omite `paths` para todo, o pasa las sub-rutas elegidas
  (relativas a /data/adb), la restauración toma las mismas `paths`.
- **Fidelidad por archivo:** el archive conserva el contexto SELinux, propietario y xattrs de cada
  archivo, y la restauración se apoya en eso, NUNCA aplica un `chcon` general, que aplanaría los
  contextos heterogéneos de /data/adb y rompería root. `adb-restore` extrae SOBRE el árbol vivo, nunca
  lo borra.
- **Reversible:** antes de sobrescribir nada, `adb-restore` toma un snapshot de rollback exactamente de
  las rutas que va a sobrescribir (la misma fidelidad por archivo) en `.adb_rollback/` fuera de
  /data/adb, nunca se elimina automáticamente, así que la restauración puede deshacerse, y si ese
  snapshot no se puede tomar, aborta en lugar de sobrescribir de forma irrecuperable.
  Si la copia está cifrada, la instantánea de reversión se cifra con la misma frase de contraseña.
- Autorreferencia: la propia salida del backup y el staging del módulo se excluyen, así que un backup
  nunca se contiene a sí mismo.
- `adb-index` devuelve el listado de archivos almacenado de un backup para que una restauración pueda
  mostrar su árbol, la selección de la UI se expresa por completo mediante `paths` (una carpeta
  totalmente marcada es una ruta, una parcialmente marcada desciende a sus hijos marcados, así que no
  hace falta una lista de exclusión).
- `adb-restore` requiere `"confirm": true` (barrera de alta fricción), ambos corren desacoplados, haz poll de `progress`.

### `keystore-*` (bóveda KeyStore)

Las apps guardan secretos (inicios de sesión, tokens) tras claves de Android KeyStore que viven fuera del
directorio de datos de la app. Un backup Completo cifrado y un Snapshot llevan las claves y las cuentas
de la app (tipo de elemento `login`, se desactiva con la clave de config `app_logins=false`), y una
restauración las devuelve y prueba cada clave. La bóveda es para todo el dispositivo: en un backend de
software (TEESimulator, OhMyKeymint, TrickyStore) `keystore-backup` toma una instantánea de
`/data/misc/keystore` + la cripto del backend activo como una unidad y `keystore-restore` las devuelve al
MISMO backend.

- **Siempre cifrada:** la bóveda es material de clave crudo, así que `keystore-backup` rechaza sin una frase
  de contraseña y cifra con age.
- **Gate de backend:** `keystore-restore` rechaza con `ERR_KS_BACKEND_MISMATCH` cuando el backend actual
  (ver `keystore-info`) difiere del registrado al momento del backup, porque las claves no se descifrarían
  bajo una raíz KeyMint distinta.
- **Bloqueo de pantalla:** el keystore también guarda la clave que hay detrás del bloqueo de pantalla. El
  intercambio completo solo ocurre cuando esa clave es la misma en la bóveda y en el dispositivo, lo que
  se comprueba en la llamada y de nuevo en el arranque.
- **Reversible + aplicado en el arranque:** antes de que nada cambie, toma una instantánea del keystore actual
  en `.keystore_rollback/` (nunca auto-eliminada), verifica que la db preparada abre (`PRAGMA integrity_check`),
  y arma un intercambio que `post-fs-data.sh` aplica en el próximo arranque ANTES de que keystore2 abra la db
  (sobrescribirla en vivo la corrompería). La operación termina con `WARN_KS_REBOOT`. Reinicia para aplicar.
  Si la copia está cifrada, la instantánea de reversión se cifra con la misma frase de contraseña.
- **Salvaguardas proactivas:** `keystore-safeguard` (ejecutada en el arranque por `service.sh`, desactivable
  con la config `keystore_safeguard=false`) mantiene una instantánea local, solo-root, keep-last-N de buen
  estado conocido, deduplicada por sha, de modo que un error cometido FUERA de VDBackup (un cambio de backend)
  es deshacible vía `keystore-safeguard-restore` sin haber hecho antes un backup manual de bóveda. Misma
  doctrina que las copias de seguridad `.bak` de `ssaid`/`packages.xml`, que `xml_edit` ya escribe antes de
  cada edición de XML del sistema.

### `update-check`

`update-check` informa si se ha publicado una versión más nueva del módulo, para que un agente
(o la WebUI) pueda mostrarla. Es un **verbo de lectura que retorna de inmediato**: **no** es
desacoplado, así que no hay `opid` que sondear. La WebUI lo llama desde **Buscar actualizaciones** y por su
cuenta cuando se abre, como máximo una vez por hora. Busca el manifiesto de actualización publicado del módulo
(la URL `updateJson` del `module.prop`) con el `curl` empaquetado, o con `rclone` cuando aquel falla, mediante una
petición HTTP del lado root, esto corre fuera del WebView, así que no está sujeto a la CSP de la WebUI, y
compara el `versionCode` publicado con el instalado. El único argumento es un `timeout` opcional en segundos
(por defecto 20).

En caso de éxito retorna:

| Campo | Tipo | Significado |
|-------|------|-------------|
| `ok` | bool | `true` |
| `current_version` | string | el versionName instalado |
| `current_code` | int | el versionCode instalado |
| `latest_version` | string | el versionName publicado |
| `latest_code` | int | el versionCode publicado |
| `update_available` | bool | `true` cuando `latest_code` es mayor que `current_code` |
| `zipUrl` | string | la URL del zip publicado |
| `changelog` | string | la URL del changelog publicado |
| `notes` | string | las notas de la versión |

Si no hay URL `updateJson`, si la petición de red falla, o si el manifiesto no se puede parsear,
retorna `{"ok":false,"code":"ERR_UPDATE_CHECK"}`.

`update-check` solo **informa** la disponibilidad y las notas de la versión. La actualización en sí la
realiza el propio actualizador del módulo (la pestaña **Actualizaciones**) o tu gestor de root (KernelSU / APatch /
Magisk) a través del `updateJson` del módulo, nunca este verbo.

## Barandillas de seguridad que tu agente debe respetar

- **`ssaid` es estrictamente opt-in (por defecto apagado).** Hace backup / restaura el
  ANDROID_ID del dispositivo reescribiendo un archivo de sistema, una restauración se aplica solo tras un reboot, y
  el archivo anterior siempre se guarda primero para rollback. Solo envía `"ssaid": true`
  a petición directa y deliberada del usuario, nunca por defecto.
- **Las acciones mutables (restore, delete, import) son destructivas** y se registran en una
  traza de auditoría local (`logs/audit.jsonl`). La restauración es fiel (borra-luego-extrae), así que
  revierte la app al estado exacto del backup. Confirma la intención antes de llamarlas.
- **`system_settings` es opt-in y destructivo, exactamente como `ssaid`.** Restaurarlo
  sobrescribe los ajustes de todo el dispositivo, así que envíalo solo a petición directa del usuario,
  está protegido por consentimiento explícito y queda registrado en la traza de auditoría.
- **La restauración es idempotente.** Las restauraciones crudas de proveedor (messages/contacts/wifi/
  bluetooth/calendar) **reemplazan** en vez de fusionar, los datos del proveedor se borran y el archive
  se extrae sobre ellos, así que re-restaurar el mismo backup no puede duplicar filas. `dns` y
  `system_settings` se re-aplican con `settings put` idempotente.
- **La extracción de archives está protegida contra path traversal.** La restauración corre como root,
  así que cada archive (restore, import, special-restore, path-restore) se comprueba antes de extraerlo y antes de
  borrar los datos que reemplaza: uno cuyos miembros usen rutas absolutas o contengan `..` se rechaza con
  `ERR_UNSAFE_ARCHIVE`. Un archive manipulado nunca puede escapar de su directorio objetivo.
- **Nunca debilites** la preservación (SELinux/uid/gid/modos/xattr) ni la regla del APK (los APK
  siempre se comprimen, nunca se cifran salvo que `encrypt_apk` esté activado).
- Trata la salida JSON como la fuente de la verdad, revisa `ok`/`code`, haz poll de `progress`,
  y expón los códigos `ERR_*` en vez de adivinar.

Ve [ARCHITECTURE.md](ARCHITECTURE.md) y
[FILE-STRUCTURE.md](FILE-STRUCTURE.md) para los detalles internos.

<!-- doc-footer -->

---

> _Esta documentación se generó con Claude (Anthropic) y la mantiene VD171. Las correcciones y mejoras son bienvenidas, consulta [CONTRIBUTING.md](CONTRIBUTING.md)._
