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

> **Languages:** [English](../FILE-STRUCTURE.md) · [العربية](../ar/FILE-STRUCTURE.md) · [Čeština](../cs/FILE-STRUCTURE.md) · [Deutsch](../de/FILE-STRUCTURE.md) · Español · [فارسی](../fa/FILE-STRUCTURE.md) · [Français](../fr/FILE-STRUCTURE.md) · [हिन्दी](../hi/FILE-STRUCTURE.md) · [Bahasa Indonesia](../id/FILE-STRUCTURE.md) · [Italiano](../it/FILE-STRUCTURE.md) · [日本語](../ja/FILE-STRUCTURE.md) · [한국어](../ko/FILE-STRUCTURE.md) · [Nederlands](../nl/FILE-STRUCTURE.md) · [Polski](../pl/FILE-STRUCTURE.md) · [Português](../pt/FILE-STRUCTURE.md) · [Русский](../ru/FILE-STRUCTURE.md) · [Svenska](../sv/FILE-STRUCTURE.md) · [ไทย](../th/FILE-STRUCTURE.md) · [Türkçe](../tr/FILE-STRUCTURE.md) · [Українська](../uk/FILE-STRUCTURE.md) · [Tiếng Việt](../vi/FILE-STRUCTURE.md) · [中文](../zh/FILE-STRUCTURE.md)

---

# Estructura de archivos

Un mapa comentado del repositorio, para que sepas por dónde empezar.

```
VD-Backup/
├── module/                         # el módulo flasheable (este ES la raíz del zip)
│   ├── module.prop                 # id, nombre, versión (v1.29, v1.29.1...), versionCode, autor
│   ├── customize.sh                # instalación: salvaguardas, configuración inicial, establecer permisos
│   ├── service.sh                  # hook de arranque: espera el arranque, inicia el planificador
│   ├── post-fs-data.sh             # hook de arranque temprano: aplica una restauración preparada de la bóveda KeyStore (+ SSAID)
│   ├── uninstall.sh                # conserva los datos del usuario, elimina solo el estado transitorio
│   ├── sepolicy.rule               # reglas de SELinux (ninguna necesaria todavía)
│   ├── update.json                 # manifiesto del actualizador integrado en la app
│   ├── update-*.json               # el mismo manifiesto, uno por edición
│   ├── vdlu/                       # engine de VDLiveUpdate, su configuración por defecto y el verificador de firmas
│   ├── .vd/sha256-gate.sh          # comprobación de integridad de los archivos incluidos al flashear
│   ├── scripts/                    # backend de shell (dispatcher + engine desacoplado)
│   │   ├── common.sh               # SSOT del backend compartido, incluido por helper + worker
│   │   ├── helper.sh               # dispatcher de comandos de la WebUI (verbo -> JSON)
│   │   ├── login.sh                # claves del KeyStore y cuentas de una app, comprobación del bloqueo de pantalla de la bóveda
│   │   └── worker.sh               # engine de copia/restauración desacoplado (sobrevive al cierre de la UI)
│   ├── META-INF/.../update-binary  # stub de instalador estándar (Magisk/KernelSU/APatch)
│   ├── bin/<abi>/                  # binarios estáticos por ABI (tar, zstd, rclone, ...)
│   │   ├── arm64-v8a/  armeabi-v7a/  x86/  x86_64/
│   ├── etc/                        # notify.sh, curl-ca.sh, authorize-landing.html (OAuth), RECOVERY.md, vdbackup_helper.dex, companion.apk
│   └── webroot/                    # la WebUI
│       ├── index.html              # diseño (pestañas: Apps, Copias, Destinos, Ajustes, Programación, Actualizaciones, Acerca de)
│       ├── ns.js                   # prime del namespace de la WebUI (se carga primero)
│       ├── boot.js                 # prime de tema/escala anti-FOUC en <head>
│       ├── shell.js                # shell compartida: tema, escala de la interfaz, acento, etiqueta de idioma
│       ├── scripts.js              # lógica de la app + puente root (execCommand/helper)
│       ├── i18n.js                 # engine de traducción (I18N.t / apply / init / set)
│       ├── cs-dropdown.js          # menús desplegables personalizados con tema (componente compartido)
│       ├── cs-dropdown.css         # menús desplegables personalizados con tema, estilos
│       ├── vdlu.js                 # panel WebUI de VDLiveUpdate (autoactualización incremental)
│       ├── vdlu.css                # estilos del panel de VDLiveUpdate
│       ├── vdlu-i18n/              # traducciones del panel de VDLiveUpdate, por idioma
│       ├── theme.css               # tokens de tema compartidos + 3 estados (claro / oscuro / auto) + escala
│       ├── fonts.css               # self-hosted @font-face de Poppins + Roboto Mono
│       ├── styles.css              # estilos específicos de VDBackup (paleta + base del body desde theme.css)
│       ├── config.json             # manifiesto de la WebUI (título, icono, CSP estricta)
│       ├── assets/                 # logo-icon.svg, logo-wordmark.svg, logo-wordmark.png
│       ├── fonts/                  # Poppins + Roboto Mono woff2
│       └── lang/                   # en.js (fallback) + en.json + 21 <code>.json más
├── companion/                      # app compañera opcional de Google Drive (Gradle/Kotlin)
├── dex/                            # código fuente del helper de framework (Java) + script de compilación
├── README.md + README.<code>.md    # inglés + los 21 idiomas estándar
├── CHANGELOG.md                    # solo inglés
├── CONTRIBUTING.md                 # cómo contribuir
├── CODE_OF_CONDUCT.md              # código de conducta del colaborador
├── SECURITY.md                     # política de seguridad + cómo reportar
├── LICENSE                         # GNU AGPL-3.0-or-later
├── NOTICE.md                       # avisos de terceros
├── module.yaml                     # metadatos del catálogo de módulos
├── docs/                           # toda la documentación pública (ampliada abajo)
├── tools/screenshots/              # harness de dev: renderiza la WebUI -> docs/screenshots (no se incluye en el paquete)
└── .github/
    ├── workflows/ci.yml            # build/comprobación en cada push y PR
    ├── workflows/VD-Backup.yml     # release manual (workflow_dispatch)
    ├── workflows/bin-refresh.yml   # comprobación semanal: release de parche cuando cambió una herramienta incluida
    ├── workflows/wiki-sync.yml     # replica docs/ en la wiki
    ├── workflows/refresh-release-notes.yml  # volver a publicar las notas de un release (bot, sin rebuild)
    ├── bin-versions.lock           # versiones de las herramientas incluidas en la última compilación
    ├── scripts/version.sh          # subida de versión (v1.29 -> v1.30 ...) + update.json
    ├── scripts/build_bin.sh        # compilar los binarios estáticos por ABI
    ├── scripts/package-variants.sh # empaqueta los seis zips del release
    ├── scripts/gen_wiki.sh         # genera las páginas de la wiki a partir de docs/
    ├── scripts/provenance-check.sh # comprueba el manifiesto de binarios antes de un release
    ├── scripts/*-lint.sh           # comprobaciones que ejecuta el CI (accesibilidad, workflows, staging)
    ├── scripts/release-notes-body.sh  # cuerpo del release: changelog + banner @Priv8_VD
    ├── ISSUE_TEMPLATE/             # plantillas de bug / feature
    └── PULL_REQUEST_TEMPLATE.md
```

## Por dónde empezar

- **WebUI/UX o traducciones:** `module/webroot/` (y `lang/`).
- **Lógica de backup/restauración:** `module/scripts/helper.sh` y `module/scripts/worker.sh`.
- **Empaquetado/CI:** `.github/`.

## Documentación (docs/)

```
docs/                               # toda la documentación pública
├── USER-GUIDE.md                   # guía del usuario final
├── ARCHITECTURE.md                 # cómo funciona VDBackup internamente
├── FILE-STRUCTURE.md               # este archivo
├── BINARIES.md                     # binarios incluidos: origen, versión, sha256
├── AI-AGENTS.md                    # notas para agentes de IA que trabajan en el repo
├── <code>/                         # 21 traducciones (ar cs de es fa fr hi id it ja ko nl pl pt ru sv th tr uk vi zh)
│   ├── USER-GUIDE.md  ARCHITECTURE.md  FILE-STRUCTURE.md  BINARIES.md  AI-AGENTS.md
│   ├── SECURITY.md  CODE_OF_CONDUCT.md  CONTRIBUTING.md
│   └── RECOVERY.md  bug_report.md  feature_request.md  PULL_REQUEST_TEMPLATE.md
├── _tree-comments/                 # comentarios traducidos de este árbol, por idioma
└── screenshots/<code>/             # capturas de pantalla de la WebUI generadas, por idioma
```

<!-- doc-footer -->

---

> _Esta documentación se generó con Claude (Anthropic) y la mantiene VD171. Las correcciones y mejoras son bienvenidas, consulta [CONTRIBUTING.md](CONTRIBUTING.md)._
