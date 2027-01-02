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

> **Languages:** [English](../FILE-STRUCTURE.md) · [العربية](../ar/FILE-STRUCTURE.md) · [Čeština](../cs/FILE-STRUCTURE.md) · [Deutsch](../de/FILE-STRUCTURE.md) · [Español](../es/FILE-STRUCTURE.md) · [فارسی](../fa/FILE-STRUCTURE.md) · [Français](../fr/FILE-STRUCTURE.md) · [हिन्दी](../hi/FILE-STRUCTURE.md) · [Bahasa Indonesia](../id/FILE-STRUCTURE.md) · [Italiano](../it/FILE-STRUCTURE.md) · [日本語](../ja/FILE-STRUCTURE.md) · [한국어](../ko/FILE-STRUCTURE.md) · [Nederlands](../nl/FILE-STRUCTURE.md) · [Polski](../pl/FILE-STRUCTURE.md) · Português · [Русский](../ru/FILE-STRUCTURE.md) · [Svenska](../sv/FILE-STRUCTURE.md) · [ไทย](../th/FILE-STRUCTURE.md) · [Türkçe](../tr/FILE-STRUCTURE.md) · [Українська](../uk/FILE-STRUCTURE.md) · [Tiếng Việt](../vi/FILE-STRUCTURE.md) · [中文](../zh/FILE-STRUCTURE.md)

---

# Estrutura de arquivos

Um mapa comentado do repositório, para você saber por onde começar.

```
VD-Backup/
├── module/                         # o módulo flasheável (esta É a raiz do zip)
│   ├── module.prop                 # id, nome, versão (v1.29, v1.29.1...), versionCode, autor
│   ├── customize.sh                # instalação: guardas, semeia a config, define permissões
│   ├── service.sh                  # gancho de boot: espera o boot, inicia o agendador
│   ├── post-fs-data.sh             # gancho do início do boot: aplica uma restauração do cofre KeyStore já preparada (+ SSAID)
│   ├── uninstall.sh                # mantém os dados do usuário, remove só o estado transiente
│   ├── sepolicy.rule               # regras SELinux (nenhuma necessária ainda)
│   ├── update.json                 # manifesto do atualizador in-app
│   ├── update-*.json               # o mesmo manifesto, um por edição
│   ├── vdlu/                       # engine do VDLiveUpdate, sua config padrão e o verificador de assinatura
│   ├── .vd/sha256-gate.sh          # verificação de integridade dos arquivos distribuídos ao flashear
│   ├── scripts/                    # backend shell (dispatcher + engine desacoplado)
│   │   ├── common.sh               # SSOT do backend compartilhado, sourceado por helper + worker
│   │   ├── helper.sh               # dispatcher de comandos da WebUI (verbo -> JSON)
│   │   ├── login.sh                # chaves do KeyStore e contas de um app, conferência do bloqueio de tela do cofre
│   │   └── worker.sh               # engine de backup/restauração desacoplado (sobrevive ao fechar a UI)
│   ├── META-INF/.../update-binary  # stub instalador padrão (Magisk/KernelSU/APatch)
│   ├── bin/<abi>/                  # binários estáticos por-ABI (tar, zstd, rclone, ...)
│   │   ├── arm64-v8a/  armeabi-v7a/  x86/  x86_64/
│   ├── etc/                        # notify.sh, curl-ca.sh, authorize-landing.html (OAuth), RECOVERY.md, vdbackup_helper.dex, companion.apk
│   └── webroot/                    # a WebUI
│       ├── index.html              # layout (abas: Apps, Backups, Destinos, Configurações, Agendamento, Atualizações, Sobre)
│       ├── ns.js                   # prime do namespace da WebUI (carrega primeiro)
│       ├── boot.js                 # prime de tema/escala anti-FOUC no <head>
│       ├── shell.js                # shell compartilhado: tema, escala da interface, acento, rótulo de idioma
│       ├── scripts.js              # lógica do app + ponte root (execCommand/helper)
│       ├── i18n.js                 # engine de tradução (I18N.t / apply / init / set)
│       ├── cs-dropdown.js          # dropdowns customizados temáticos (componente compartilhado)
│       ├── cs-dropdown.css         # dropdowns customizados temáticos, estilos
│       ├── vdlu.js                 # painel WebUI do VDLiveUpdate (auto-atualização incremental)
│       ├── vdlu.css                # estilos do painel VDLiveUpdate
│       ├── vdlu-i18n/              # traduções do painel VDLiveUpdate, por idioma
│       ├── theme.css               # tokens de tema compartilhados + 3 estados (claro / escuro / auto) + escala
│       ├── fonts.css               # Poppins + Roboto Mono self-hosted @font-face
│       ├── styles.css              # estilos específicos do VDBackup (paleta + base do body vinda do theme.css)
│       ├── config.json             # manifesto da WebUI (título, ícone, CSP estrita)
│       ├── assets/                 # logo-icon.svg, logo-wordmark.svg, logo-wordmark.png
│       ├── fonts/                  # Poppins + Roboto Mono woff2
│       └── lang/                   # en.js (fallback) + en.json + mais 21 <code>.json
├── companion/                      # app complementar opcional do Google Drive (Gradle/Kotlin)
├── dex/                            # código-fonte do helper de framework (Java) + script de build
├── README.md + README.<code>.md    # inglês + os 21 idiomas padrão
├── CHANGELOG.md                    # somente inglês
├── CONTRIBUTING.md                 # como contribuir
├── CODE_OF_CONDUCT.md              # código de conduta do contribuidor
├── SECURITY.md                     # política de segurança + como reportar
├── LICENSE                         # GNU AGPL-3.0-or-later
├── NOTICE.md                       # avisos de terceiros
├── module.yaml                     # metadados do catálogo de módulos
├── docs/                           # todas as docs públicas (expandidas abaixo)
├── tools/screenshots/              # harness de dev: renderiza a WebUI -> docs/screenshots (não vai no pacote)
└── .github/
    ├── workflows/ci.yml            # build/sanidade em todo push e PR
    ├── workflows/VD-Backup.yml     # release manual (workflow_dispatch)
    ├── workflows/bin-refresh.yml   # checagem semanal: release de patch quando uma ferramenta embarcada mudou
    ├── workflows/wiki-sync.yml     # espelha docs/ na wiki
    ├── workflows/refresh-release-notes.yml  # re-publica as notas de um release (bot, sem rebuild)
    ├── bin-versions.lock           # versões das ferramentas embarcadas no último build
    ├── scripts/version.sh          # bump de versão (v1.29 -> v1.30 ...) + update.json
    ├── scripts/build_bin.sh        # compila os binários estáticos por-ABI
    ├── scripts/package-variants.sh # empacota os seis zips do release
    ├── scripts/gen_wiki.sh         # gera as páginas da wiki a partir de docs/
    ├── scripts/provenance-check.sh # confere o manifesto de binários antes de um release
    ├── scripts/*-lint.sh           # verificações rodadas pelo CI (acessibilidade, workflows, staging)
    ├── scripts/release-notes-body.sh  # corpo do release: changelog + banner @Priv8_VD
    ├── ISSUE_TEMPLATE/             # templates de bug / feature
    └── PULL_REQUEST_TEMPLATE.md
```

## Por onde começar

- **WebUI/UX ou traduções:** `module/webroot/` (e `lang/`).
- **Lógica de backup/restauração:** `module/scripts/helper.sh` e `module/scripts/worker.sh`.
- **Empacotamento/CI:** `.github/`.

## Documentação (docs/)

```
docs/                               # toda a documentação pública
├── USER-GUIDE.md                   # guia do usuário final
├── ARCHITECTURE.md                 # como o VDBackup funciona internamente
├── FILE-STRUCTURE.md               # este arquivo
├── BINARIES.md                     # binários empacotados: origem, versão, sha256
├── AI-AGENTS.md                    # notas para agentes de IA trabalhando no repo
├── <code>/                         # 21 traduções (ar cs de es fa fr hi id it ja ko nl pl pt ru sv th tr uk vi zh)
│   ├── USER-GUIDE.md  ARCHITECTURE.md  FILE-STRUCTURE.md  BINARIES.md  AI-AGENTS.md
│   ├── SECURITY.md  CODE_OF_CONDUCT.md  CONTRIBUTING.md
│   └── RECOVERY.md  bug_report.md  feature_request.md  PULL_REQUEST_TEMPLATE.md
├── _tree-comments/                 # comentários traduzidos desta árvore, por idioma
└── screenshots/<code>/             # screenshots gerados da WebUI, por idioma
```

<!-- doc-footer -->

---

> _Esta documentação foi gerada com o Claude (Anthropic) e é mantida por VD171. Correções e melhorias são bem-vindas, veja [CONTRIBUTING.md](CONTRIBUTING.md)._
