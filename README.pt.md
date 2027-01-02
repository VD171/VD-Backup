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
  <b>Backup e restauração completos de apps e dados como root, conduzidos inteiramente por uma WebUI.</b><br>
  Módulo KernelSU / APatch / Magisk. Sem prompt de "conceder su", sem alternar <code>sucompat</code>.
</p>

<p align="center">
  <a href="https://github.com/VD171/VD-Backup/releases">Releases</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/pt-Home">Wiki</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/pt-USER-GUIDE">Guia do usuário</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/pt-AI-AGENTS">Agentes de IA</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/pt-ARCHITECTURE">Arquitetura</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/pt-BINARIES">Binários incluídos</a> ·
  <a href="https://github.com/VD171/VD-Backup/wiki/pt-CHANGELOG">Changelog</a> ·
  <a href="https://xdaforums.com/t/VD-Backup.4807267/">XDA thread</a>
</p>

> **Languages:** [English](README.md) · [العربية](README.ar.md) · [Čeština](README.cs.md) · [Deutsch](README.de.md) · [Español](README.es.md) · [فارسی](README.fa.md) · [Français](README.fr.md) · [हिन्दी](README.hi.md) · [Bahasa Indonesia](README.id.md) · [Italiano](README.it.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Nederlands](README.nl.md) · [Polski](README.pl.md) · Português · [Русский](README.ru.md) · [Svenska](README.sv.md) · [ไทย](README.th.md) · [Türkçe](README.tr.md) · [Українська](README.uk.md) · [Tiếng Việt](README.vi.md) · [中文](README.zh.md)

| Início | Apps | Agendamento |
|:---:|:---:|:---:|
| <img src="docs/screenshots/pt/home-dark.png" alt="Início" width="100%"> | <img src="docs/screenshots/pt/apps-dark.png" alt="Apps" width="100%"> | <img src="docs/screenshots/pt/schedule-dark.png" alt="Agendamento" width="100%"> |
| **Destinos** | **Configurações** | **Registro de atividade** |
| <img src="docs/screenshots/pt/destinations-dark.png" alt="Destinos" width="100%"> | <img src="docs/screenshots/pt/settings-dark.png" alt="Configurações" width="100%"> | <img src="docs/screenshots/pt/activitylog-dark.png" alt="Registro de atividade" width="100%"> |

---

## Por que

O VDBackup é um **módulo WebUI** root que faz backup e restauração dos seus apps e dos
seus dados **sem um app complementar para os recursos principais**: porque o módulo já
é root, não há nada para "permitir". Ele pretende cobrir tudo o que os apps de backup
populares fazem, em um único lugar, com uma WebUI limpa.

Ele é pensado como o **sucessor** aberto e root-nativo do **Swift Backup, do Neo-Backup e
do Android-DataBackup**: a união do que eles fazem, sob AGPLv3, e ele ainda consegue
importar backups existentes do Neo-Backup e do Android-DataBackup para que você possa migrar.

## Recursos

- **Apps:** APK (base + splits), dados do app (`/data/data`), dados protegidos pelo dispositivo
  (`/data/user_de`), dados externos (`Android/data`), OBB, mídia.
- **Dados de sistema/especiais:** permissões, AppOps e (opcional) SSAID, onde o root permite.
- **Modos de backup:** **Completo** (`tar.zst` portátil), **Snapshot** (incremental +
  versionado, via `restic`), **Espelho** (sincronização 1:1, via `rclone`/`rsync`) e **Diferencial** (só o
  que mudou desde o último backup Completo, como um `tar` incremental padrão, comprimido como um Completo).
- **Preservação fiel:** contextos SELinux, uid/gid, modes, xattr e capabilities.
- **Compressão:** nenhuma / lz4 / zstd / gzip (gzip = "modo de compatibilidade", abre em qualquer lugar).
- **Criptografia:** opcional e portátil (`age` + frase secreta), nunca
  atrelada ao hardware do dispositivo, então um backup restaura em outro dispositivo ou abre num PC. Um backup criptografado também sela os seus metadados (permissões, rótulo do app, a lista de arquivos), então os arquivos sozinhos não revelam nada, enquanto a WebUI ainda o lista instantaneamente.
- **Destinos:** armazenamento local, cartão SD ou unidade USB, SFTP, SMB, WebDAV, FTP, S3 e mais de 70
  outros (`rclone`), além de repositórios `restic`. Google Drive opcional via um pequeno complemento opt-in.
- **Telegram:** faça backup para um canal privado do Telegram como armazenamento de nuvem ilimitado via MTProto, restaurar e apagar também pela WebUI.
- **Integridade:** os arquivos de dados são verificados contra o manifesto após cada backup, uma verificação
  de corrupção relê os backups que você já tem, e dry-run e restore-test deixam você conferir sem tocar em
  nada.
- **Restauração seletiva e em lote:** restaure qualquer subconjunto dos itens de um backup, ou
  selecione vários backups e restaure todos de uma vez, apague backups e mantenha um log de
  atividade/auditoria de toda ação destrutiva.
- **Backups especiais:** mensagens (SMS/MMS/RCS), contatos e registro de chamadas, Wi-Fi e Bluetooth,
  calendário, papel de parede, DNS privado e (opt-in) o conjunto completo de configurações do sistema,
  com uma exportação JSON portátil opcional de mensagens, registro de chamadas, contatos e calendário
  que você pode abrir num PC.
- **Arquivos de sistema (`/data/adb`):** faça backup do próprio ambiente root (módulos, seus dados
  e configurações) tudo isso ou uma subárvore que você escolhe de uma árvore de arquivos, com cada
  arquivo restaurado ao seu dono e contexto SELinux originais para que o root continue funcionando. Avançado, só o que você escolher.
- **Segredos baseados em KeyStore:** detecta apps cujos logins vivem atrás de uma chave do Android
  KeyStore (AndroidX EncryptedSharedPreferences, flutter_secure_storage, ou qualquer app que possua uma
  chave) e leva as chaves e as contas Android deles em um backup criptografado ou em um Snapshot. A
  restauração as coloca de volta sem reiniciar e testa cada chave, então você sabe se precisa entrar de
  novo. Um **cofre KeyStore** avançado pode tirar um snapshot e restaurar o keystore inteiro do
  dispositivo no **mesmo backend KeyMint por software** (TEESimulator, OhMyKeymint, TrickyStore), com
  salvaguardas automáticas sabidamente íntegras no boot.
- **Agendamento + automação:** jobs recorrentes de **backup ou restauração** com alvo de um
  app, um conjunto, ou todos os apps que você instalou, para um ou mais usuários Android (um perfil de trabalho incluído), com poda keep-N, mais auto-backup opt-in ao
  instalar/atualizar e uma lista de apps excluídos.
- **Fonte de instalação:** apps restaurados reportam a Play Store como sua fonte de instalação por
  padrão (alternável), um opt-in avançado também faz spoof do pacote iniciador e da fonte.
- **Montagem como app de sistema:** monte um app instalado, ou restaure um a partir de um backup, como app
  de sistema sem tocar na partição `/system` real (sub-módulo de overlay systemless, ciente de NoMount),
  com sugestão e verificação para escondê-lo com HMA-OSS e SUSFS.
- **Em segundo plano:** backup/restore rodam desacoplados e sobrevivem ao fechamento da WebUI, com
  notificações de início/fim.
- **Migrar para cá:** importa backups existentes do Neo-Backup e do Android-DataBackup,
  inclusive os protegidos por senha.

## Agentes de IA

O VDBackup foi feito para ser receptivo a assistentes e agentes de IA, não só a pessoas.
O engine fala JSON (todo verbo do `helper.sh` retorna um único objeto JSON), o
código, a documentação e a estrutura de arquivos são organizados para leitura por máquina, e
contribuições assistidas por IA são revisadas e aceitas como qualquer outra. Um agente pode administrar
**cada** ação do módulo sem interface através da mesma API que a WebUI usa. Veja
**[docs/AI-AGENTS.md](docs/AI-AGENTS.md)** para a superfície de controle completa, e
[CONTRIBUTING.md](CONTRIBUTING.md#ai-contributors-welcome) para contribuir.

## Instalação

1. Baixe o `VD-Backup-<version>-<edition>.zip` mais recente em [Versões](https://github.com/VD171/VD-Backup/releases) (Android 8.0 ou mais novo, as edições são explicadas abaixo).
2. Instale-o no gerenciador KernelSU / APatch / Magisk, usável na hora, sem precisar reiniciar.
3. Abra a **WebUI** do módulo para configurar e rodar backups. É só isso.

**Edições.** Seis zips por release. `universal-full`, toda arquitetura e todo binário
embutido (incl. `rclone` para provedores de nuvem, `restic` para snapshots), totalmente
offline, nada é baixado, qualquer aparelho, o maior. `universal-lite`, toda arquitetura sem
os dois maiores binários (`rclone`, `restic`), o menor que funciona em qualquer aparelho, ainda faz backups locais e um
Espelho local sem baixar nada, e na primeira vez que você usa um destino de nuvem (`rclone`) ou o
modo snapshot (`restic`) ele oferece baixar aquele pequeno complemento por arquitetura uma
vez (verificado por SHA-256) e o guarda em cache, então esses recursos também funcionam.
`<abi>-full` (`arm64-v8a`, `armeabi-v7a`, `x86`, `x86_64`), uma única arquitetura com todo
binário embutido, bem menor que o `universal-full`. Sabe sua arquitetura -> escolha `<abi>-full`,
quer um zip só para qualquer aparelho e não se importa com um download único para nuvem ou snapshots -> `universal-lite`,
quer tudo embutido sem downloads (offline / recuperação) -> uma edição full.
Veja [Versões](https://github.com/VD171/VD-Backup/releases).

Chegou agora? O [Guia do usuário](docs/USER-GUIDE.md) leva você da instalação ao restore.

## Segurança

O VDBackup roda como root e lida com os dados dos seus apps e, opcionalmente, com suas credenciais e frases secretas de criptografia, um backup pode conter dados sensíveis, então proteja-o com uma frase secreta e guarde-o em um lugar em que você confia. As credenciais ficam em arquivos somente-root no armazenamento do Android com criptografia por credencial, bloqueado até o primeiro desbloqueio após reiniciar. A criptografia dos backups nunca é atrelada ao hardware do dispositivo, então a frase secreta é o que protege um backup criptografado. Reporte uma vulnerabilidade conforme o [SECURITY.md](SECURITY.md).

## Compilação

O módulo é shell + WebUI mais binários estáticos por ABI (`tar`, `zstd`, `lz4`,
`rclone`, `rsync`, ssh, `restic`) compilados para `armeabi-v7a`, `arm64-v8a`, `x86`,
`x86_64`. Veja [CONTRIBUTING.md](CONTRIBUTING.md) e os workflows de CI.

## Portabilidade

Seus backups **não ficam presos a este módulo**. Tudo usa formatos padrão
(`tar`, `gzip`, `zstd`, `lz4`, `age`, `restic`) que abrem no Windows, macOS e
Linux com ferramentas comuns ou gerenciadores de arquivos. Todo backup criptografado vem com uma
nota **RECOVERY** contendo os comandos exatos para descriptografar e extrair num PC.

## Atualizações incrementais (VDLU)

O VDBackup traz o engine **[VDLiveUpdate](https://github.com/VD171/VDLiveUpdate) (VDLU)** (incorporado em `vdlu/`): o módulo se atualiza baixando apenas os
arquivos que mudaram (blobs endereçados por conteúdo + um `manifest.json` assinado), em vez de baixar de novo o
`.zip` inteiro. Perfil **Hardened**: a assinatura ed25519 é obrigatória e os downgrades são bloqueados, o
`.zip` completo continua válido como alternativa.

- **Live** (sem reinício para quase tudo): as atualizações se aplicam quando a WebUI abre ou em segundo plano no boot via `service.sh`, sem efeito quando nenhum feed está acessível. Os poucos arquivos que o Android só lê no boot esperam o próximo reinício, e a WebUI avisa.
- **Estado** em `/data/adb/vdbackup/vdlu/`, fora do módulo, para sobreviver a um reflash.
- **WebUI:** um painel **Atualizações** com um toast de progresso e cancelamento. As atualizações automáticas vêm ativadas por padrão, no boot e quando a WebUI abre, e podem ser desativadas ali.

## Documentação

- **[Wiki](https://github.com/VD171/VD-Backup/wiki/pt-Home)**: a documentação, navegável online.
- **[Guia do usuário](https://github.com/VD171/VD-Backup/wiki/pt-USER-GUIDE)**: de ponta a ponta, da instalação ao restore.
- **[Agentes de IA](https://github.com/VD171/VD-Backup/wiki/pt-AI-AGENTS)**: conduza cada ação sem interface pela API JSON.
- **[Arquitetura](https://github.com/VD171/VD-Backup/wiki/pt-ARCHITECTURE)** e **[Estrutura de arquivos](https://github.com/VD171/VD-Backup/wiki/pt-FILE-STRUCTURE)**: como funciona.
- **[Binários incluídos](https://github.com/VD171/VD-Backup/wiki/pt-BINARIES)**: proveniência e SHA-256 de cada binário pré-compilado, para auditoria completa.
- **[Recuperação](https://github.com/VD171/VD-Backup/wiki/pt-RECOVERY)**: abra e descriptografe um backup no PC, sem o módulo.
- **[Como contribuir](https://github.com/VD171/VD-Backup/wiki/pt-CONTRIBUTING)** e **[Segurança](https://github.com/VD171/VD-Backup/wiki/pt-SECURITY)**.
- **[Changelog](https://github.com/VD171/VD-Backup/wiki/pt-CHANGELOG)** e **[Código de Conduta](https://github.com/VD171/VD-Backup/wiki/pt-CODE_OF_CONDUCT)**.

<!-- /vd-docs -->

## Veja também

- **[COPG-VD](https://github.com/VD171/COPG-VD)**: spoofing global do fingerprint do aparelho, no aparelho inteiro com escopo por app e uma WebUI.
- **[VDdropbear](https://github.com/VD171/VD-dropbear)**: um daemon SSH independente com root (Dropbear).
- **[VDGoogle](https://github.com/VD171/VD-Google)**: seus serviços Google (RCS, Wallet, atestações do Play Integrity), lidos no seu aparelho via root.
- **[VDInstaller](https://github.com/VD171/VD-Installer)**: um instalador root de sideload sem fricção para APKs únicos, em lote e split, com interruptor do verificador do Play Protect e spoofing da fonte de instalação.
- **[VDInfos](https://github.com/VD171/VD-Infos)**: um depurador de métodos do aparelho que lê cada item por todos os métodos que conseguem lê-lo e os compara lado a lado.
- **[VDLiveUpdate](https://github.com/VD171/VDLiveUpdate)**: um motor de autoatualização sem flash e incremental, embarcado em módulos KernelSU, APatch e Magisk.
- **[VDModules](https://github.com/VD171/VD-Modules)**: o lar e catálogo do ecossistema Android do VD171.
- **[@VictorGabriel7Dev/build.prop](https://github.com/VictorGabriel7Dev/build.prop)**: um conjunto de dados de fingerprints de `build.prop` de Pixel (fork de [@T3SL4](https://github.com/0x11DFE)).
- **[@VictorGabriel7Dev/mtproto-store](https://github.com/VictorGabriel7Dev/mtproto-store)**: use o Telegram como object store a partir de um CLI Go pequeno.

## Contatos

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

## Licença

[GNU AGPL-3.0-or-later](LICENSE). Copyleft de rede: se você rodar uma versão modificada,
mesmo como serviço, você precisa oferecer o código-fonte dela.

## Marcas registradas

O VDBackup é um projeto independente e não oficial. Não é afiliado, endossado nem patrocinado pela Google LLC ou por qualquer outro fornecedor. "Google Drive", "Android" e os nomes e logotipos relacionados são marcas registradas de seus respectivos proprietários. O VDBackup roda no seu dispositivo e envia dados apenas para os destinos que você configurar.

## Etiquetas

`android` `backup` `restore` `app-data` `migration` `neo-backup` `databackup` `kernelsu` `apatch` `magisk` `webui` `root` `tar` `zstd` `restic` `rclone` `age` `encryption` `ssaid` `appops` `on-device` `agpl` `ai-friendly` `telegram` `rcs` `vdbackup`

---

📣 **Entre no canal para receber atualizações:** @Priv8_VD https://t.me/Priv8_VD
