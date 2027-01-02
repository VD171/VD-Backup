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

> **Languages:** [English](../USER-GUIDE.md) · [العربية](../ar/USER-GUIDE.md) · [Čeština](../cs/USER-GUIDE.md) · [Deutsch](../de/USER-GUIDE.md) · [Español](../es/USER-GUIDE.md) · [فارسی](../fa/USER-GUIDE.md) · [Français](../fr/USER-GUIDE.md) · [हिन्दी](../hi/USER-GUIDE.md) · [Bahasa Indonesia](../id/USER-GUIDE.md) · [Italiano](../it/USER-GUIDE.md) · [日本語](../ja/USER-GUIDE.md) · [한국어](../ko/USER-GUIDE.md) · [Nederlands](../nl/USER-GUIDE.md) · [Polski](../pl/USER-GUIDE.md) · Português · [Русский](../ru/USER-GUIDE.md) · [Svenska](../sv/USER-GUIDE.md) · [ไทย](../th/USER-GUIDE.md) · [Türkçe](../tr/USER-GUIDE.md) · [Українська](../uk/USER-GUIDE.md) · [Tiếng Việt](../vi/USER-GUIDE.md) · [中文](../zh/USER-GUIDE.md)

---

# Guia do usuário do VDBackup

Um passo a passo completo e amigável do VDBackup, da instalação do módulo até fazer
seu primeiro backup, restaurá-lo, enviá-lo para a nuvem, agendá-lo, e abri-lo
num PC anos depois. Se você já usou o Swift Backup, Neo-Backup ou
Android-DataBackup antes, isto vai parecer familiar, só que tudo acontece num só
lugar, sem nada para "permitir".

## Sumário

- [1. O que é o VDBackup](#1-o-que-é-o-vdbackup)
- [2. Requisitos](#2-requisitos)
- [3. Instalação e primeira execução](#3-instalação-e-primeira-execução)
- [4. Tour pela WebUI](#4-tour-pela-webui)
- [5. Fazendo um backup](#5-fazendo-um-backup)
  - [5.1 Escolhendo o que fazer backup](#51-escolhendo-o-que-fazer-backup)
  - [5.2 Modos de backup: Completo, Snapshot, Espelho, Diferencial](#52-modos-de-backup-completo-snapshot-espelho-diferencial)
  - [5.3 Compressão](#53-compressão)
  - [5.4 Criptografia](#54-criptografia)
  - [5.5 Verificar após o backup e simulação](#55-verificar-após-o-backup-e-simulação)
  - [5.6 Backups especiais (mensagens, registro de chamadas, Wi-Fi, Bluetooth, calendário, papel de parede, DNS, configurações do sistema)](#56-backups-especiais-mensagens-registro-de-chamadas-wi-fi-bluetooth-calendário-papel-de-parede-dns-configurações-do-sistema)
  - [5.7 Backups avulsos de pastas e arquivos](#57-backups-avulsos-de-pastas-e-arquivos)
  - [5.8 Arquivos de sistema (/data/adb)](#58-arquivos-de-sistema-dataadb)
  - [5.9 Segredos do app atrelados ao dispositivo (KeyStore)](#59-segredos-do-app-atrelados-ao-dispositivo-keystore)
  - [5.10 Cofre KeyStore (avançado)](#510-cofre-keystore-avançado)
  - [5.11 Verificando backups armazenados quanto a corrupção (varredura de integridade)](#511-verificando-backups-armazenados-quanto-a-corrupção-varredura-de-integridade)
  - [5.12 Importando dados especiais em outro dispositivo](#512-importando-dados-especiais-em-outro-dispositivo)
- [6. Restaurando um backup](#6-restaurando-um-backup)
- [7. Destinos: local e remoto](#7-destinos-local-e-remoto)
  - [7.1 Backup das suas configurações](#71-backup-das-suas-configurações)
- [8. Agendamento e retenção](#8-agendamento-e-retenção)
- [9. Migrando para cá: importando Neo-Backup e Android-DataBackup](#9-migrando-para-cá-importando-neo-backup-e-android-databackup)
- [10. SSAID (ANDROID_ID do dispositivo)](#10-ssaid-android_id-do-dispositivo)
- [11. Portabilidade: abrindo backups num PC](#11-portabilidade-abrindo-backups-num-pc)
- [12. Dirigindo o VDBackup a partir de um assistente de IA](#12-dirigindo-o-vdbackup-a-partir-de-um-assistente-de-ia)
- [13. Solução de problemas e FAQ](#13-solução-de-problemas-e-faq)
- [14. Desinstalando](#14-desinstalando)

---

## 1. O que é o VDBackup

VDBackup é um módulo root com uma WebUI embutida que faz backup e restaura seus apps
e seus dados. Ele é projetado como o sucessor aberto e root-native do Swift Backup,
Neo-Backup e Android-DataBackup: ele visa fazer a união do que essas ferramentas fazem, num
único lugar, e pode até importar seus backups existentes do Neo-Backup e do
Android-DataBackup para que você possa migrar sem perder nada.

A diferença-chave para um app de backup comum: o VDBackup roda **inteiramente a partir da
WebUI do seu gerenciador de root**, e o módulo já é root. Não há app companheiro para
instalar para os recursos principais, nenhum prompt de "conceder su" para aprovar, e nada
para ligar. Você abre a WebUI, escolhe o que fazer backup, e executa.

Tudo o que o VDBackup produz usa **formatos padrão** (tar, gzip, zstd, lz4, age,
restic), então seus backups nunca ficam presos ao módulo e nunca ficam atrelados ao seu
dispositivo específico. Veja a [seção 11](#11-portabilidade-abrindo-backups-num-pc).

## Capturas de tela

| Início | Apps | Agendamento |
|:---:|:---:|:---:|
| ![Início](../screenshots/pt/home-dark.png) | ![Apps](../screenshots/pt/apps-dark.png) | ![Agendamento](../screenshots/pt/schedule-dark.png) |
| **Destinos** | **Configurações** | **Registro de atividade** |
| ![Destinos](../screenshots/pt/destinations-dark.png) | ![Configurações](../screenshots/pt/settings-dark.png) | ![Registro de atividade](../screenshots/pt/activitylog-dark.png) |

## 2. Requisitos

- **Um dispositivo Android rooteado** gerenciado por **KernelSU**, **APatch** ou **Magisk**.
  O VDBackup é instalado como um módulo a partir desse gerenciador.
- **Android 8.0 ou mais novo.**
- Armazenamento livre suficiente para seus backups (os backups locais vivem em `/sdcard/VDBackup`, veja
  a [seção 3](#3-instalação-e-primeira-execução)).
- Nada mais. O módulo embarca os binários de que precisa (tar, zstd, age, rclone, rsync, ssh, restic
  e alguns outros, a edição **lite** baixa rclone e restic no primeiro uso), então **backup e
  restauração locais funcionam totalmente offline**.

Alguns extras finos (AppOps, SSAID, alguns bits privilegiados de sistema) dependem do
framework do Android, o módulo lida com eles internamente, com um fallback em shell puro, e
eles degradam graciosamente quando não estão disponíveis no seu dispositivo.

## 3. Instalação e primeira execução

1. Baixe o zip do release mais recente (`VD-Backup-<ver>-<edition>.zip`, veja abaixo qual).
2. No seu gerenciador KernelSU / APatch / Magisk, faça flash do zip do módulo como qualquer outro
   módulo.
3. Ele é usável imediatamente, **sem precisar de reboot**. (Só algumas restaurações pedem um,
   como SSAID, dados especiais e o cofre KeyStore, e cada seção avisa.)
4. Abra a **WebUI** do módulo a partir do gerenciador. Essa é a interface inteira.

**Qual edição baixar.** Cada release vem como várias edições de zip flasheáveis, então você
baixa só o que precisa. Escolha uma:

- **`VD-Backup-<ver>-universal-full.zip`**: todas as arquiteturas de CPU e todos os
  binários embutidos, incluindo `rclone` (provedores de nuvem: Google Drive, S3 e mais de 70
  outros backends do rclone) e `restic` (snapshots deduplicados). Totalmente offline, nada é
  baixado. Funciona em qualquer aparelho. O maior download.
- **`VD-Backup-<ver>-universal-lite.zip`**: todas as arquiteturas, mas **sem** os dois
  maiores binários (`rclone` e `restic`). O menor zip que funciona em qualquer aparelho, ainda faz backups locais e
  um **Espelho** local sem baixar nada, com criptografia `age` portável. Na primeira vez que você
  usa um destino de nuvem (`rclone`) ou o modo snapshot (`restic`), a WebUI oferece baixar
  aquele pequeno complemento por arquitetura uma vez (verificado por SHA-256) e o guarda em
  cache, depois disso esses recursos também funcionam.
- **`VD-Backup-<ver>-<abi>-full.zip`** (uma de `arm64-v8a`, `armeabi-v7a`, `x86`,
  `x86_64`), uma única arquitetura com todos os binários embutidos (os mesmos recursos da
  `universal-full`, mas só para a arquitetura do seu aparelho, então bem menor). Num celular
  ARM é o menor download de todos.

Se você conhece a arquitetura do seu aparelho e quer tudo embutido, escolha a **`<abi>-full`**
correspondente (a maioria dos celulares é **`arm64-v8a`**). Se você quer um zip só que funcione em qualquer
aparelho e não se importa com um download único, verificado por SHA-256, na primeira vez que usar provedores
de nuvem (`rclone`) ou snapshots (`restic`), escolha a **`universal-lite`**. Se você quer tudo
embutido sem downloads (offline / recuperação) e não tem certeza da arquitetura, escolha uma
edição **full**. Na instalação o módulo mantém apenas
a arquitetura do seu aparelho, independentemente da edição que você flashar.

Na primeira execução o módulo semeia uma configuração padrão (só se nenhuma existir ainda),
então suas configurações são preservadas entre atualizações do módulo.

**Onde o estado vive.** Os dados de trabalho do VDBackup (sua configuração, jobs agendados,
destinos salvos, logs e trilha de auditoria, e área de staging) vivem sob:

```
/data/adb/vdbackup/
```

Senhas, frases secretas, logins de nuvem e a chave do dispositivo ficam à parte, em
`/data/misc_ce/0/vdbackup`, que permanece bloqueado até você desbloquear o dispositivo pela primeira vez
após reiniciar.

**Onde os backups vivem.** Os backups em si são escritos em armazenamento visível ao usuário e
criptografado por credencial (então só são legíveis depois que você desbloqueia o dispositivo, e
sobrevivem à desinstalação do módulo), uma pasta por usuário do Android:

```
/sdcard/VDBackup/            (= /data/media/<user>/VDBackup)
```

Tenha isso em mente por dois motivos: backups ocupam espaço sob `/sdcard/VDBackup`, e
`/data/adb/vdbackup/logs/` é onde você olha se algo der errado.

## 4. Tour pela WebUI

A WebUI é organizada em algumas abas:

- **Apps**: abre com um resumo dos seus backups (apps, backups, pastas e jobs agendados) e uma barra de
  armazenamento de quanto espaço eles usam em relação ao livre. Abaixo dele fica a lista de apps instalados
  (de usuário e de sistema), cada um mostrado com seu nome
  real, seu nome de pacote, e seu ícone (os ícones carregam sob demanda e são cacheados, então a
  lista permanece responsiva). O botão numa linha faz backup do app, tocar na linha abre o
  histórico de backups daquele app, onde você pode restaurar qualquer backup anterior. Você pode filtrar a
  lista por **estado do backup**, sem backup, com backup, ou atualizado desde o último backup, e cada
  linha traz um pequeno selo para o seu estado, então os apps que ainda precisam de um backup, ou de um novo
  após uma atualização, são fáceis de encontrar.
  **Selecionar** faz backup de vários apps de uma vez.
- **Backups**: os backups que você já tem, cada um mostrando o nome do app numa linha e o
  pacote na seguinte. Toque num backup para ver seus detalhes completos (versão, data, tamanho,
  itens incluídos, contagens de permissão, e o dispositivo de onde veio). Também é aqui que
  você restaura, roda um restore-test, apaga um backup, ou importa backups do Neo-Backup ou do
  Android-DataBackup. Você também pode dar a um backup um nome e tags e buscar por eles, e **Fixar** um
  para que a retenção keep-N nunca o remova.
- **Destinos**: gerencie para onde os backups vão: armazenamento local além de quaisquer
  destinos remotos que você adicionar (veja a [seção 7](#7-destinos-local-e-remoto)). Você pode
  testar um destino aqui antes de depender dele.
- **Configurações**: um seletor de tema (Sistema, Escuro ou Claro), um seletor de cor de destaque (presets, uma cor
  personalizada, ou reset), um seletor de idioma (a interface é renderizada da direita para a
  esquerda para árabe e persa), um controle deslizante de escala da interface que você arrasta
  para redimensionar toda a interface (cabeçalho, conteúdo e navegação inferior juntos) de 85% a 120% (100% é o padrão), para
  telas de diferentes densidades de pixels, padrões para novos
  jobs (compressão padrão, verify ligado/desligado, criptografia padrão), a política de rede para
  transferências de nuvem (veja a [seção 7](#7-destinos-local-e-remoto)), o backup automático e a lista de apps
  excluídos, a opção de fonte de instalação, uma frase secreta padrão, presets, a verificação de corrupção nos
  backups, a exportação das configurações e uma redefinição. As configurações de ligar/desligar usam
  interruptores de alternância no estilo Android.
- **Agendamento**: seus jobs agendados, o formulário para adicionar um, e o registro de atividade (veja a
  [seção 8](#8-agendamento-e-retenção)).
- **Atualizações**: o atualizador próprio do módulo e suas opções, mais **Verificar atualizações**, que informa
  se uma versão mais nova foi publicada. O atualizador baixa só os arquivos que mudaram e os aplica sem
  flashear. Ele roda sozinho no boot e quando a WebUI abre, e você pode desligar os dois aqui. Flashear um zip
  mais novo no seu gerenciador de root também funciona.
- **Sobre**: versão, links, os módulos VD relacionados (See also) e o manifesto de auditoria dos binários
  embarcados.

O app também verifica por conta própria se há uma versão mais nova toda vez que você o abre (no máximo 1 vez por hora) e mostra o aviso de atualização na aba **Atualizações** só quando há uma, fica silencioso se estiver atualizado ou offline.

Confirmações e mensagens usam diálogos no app (não os antigos pop-ups do sistema), e um
restore ou import pede que você reconheça que ele sobrescreve os dados atuais do app antes
de prosseguir.

Backups e restaurações rodam **desacoplados** como um processo root em background. Você pode fechar
a WebUI, ou até fechar o gerenciador de root, e a operação continua. Quando você volta,
a WebUI reata e mostra o progresso ao vivo com um label de fase localizado. Para um job em
andamento o card de progresso também mostra a velocidade de transferência ao vivo e o tempo
restante estimado, mais um contador de itens (por exemplo "12 de 40") com o nome do item atual. Em
ROMs que expõem notificações de shell você também recebe uma notificação do Android quando um job
começa e termina, de qualquer forma o card de progresso no app é o indicador confiável.

## 5. Fazendo um backup

O fluxo básico: abra **Apps**, escolha um app, selecione o que incluir, escolha um modo,
defina a compressão e (opcionalmente) a criptografia, depois execute. O progresso aparece ao vivo e uma
notificação te avisa quando termina.

Enquanto um backup ou uma restauração está em andamento, seu cartão de progresso tem um botão **Cancelar**. Cancelar um backup o interrompe e remove qualquer cópia parcial que ele tenha começado, então nada escrito pela metade fica para trás. Cancelar uma restauração também a interrompe, mas o app pode ficar parcialmente restaurado, então o VDBackup te avisa antes, rode a restauração de novo para terminar. De qualquer forma, a operação é então informada como cancelada, nunca fica pendurada.

No diálogo de backup você também pode escolher o **destino** deste backup, armazenamento local ou qualquer destino de nuvem/remoto que você adicionou, sem precisar mudar antes o destino padrão nas Configurações.

O VDBackup roda duas salvaguardas automáticas durante um backup, ambas ligadas por padrão nas Configurações. **"Pausar para esfriar quando o aparelho esquentar"** deixa um trabalho longo respirar, e espera o aparelho esfriar se ele estiver realmente quente, então um backup grande nunca superaquece o aparelho, só o ritmo muda, nunca a fidelidade. **"Verificar o espaço livre antes de um backup em lote"** estima o que um backup de vários apps vai precisar e para no começo, em vez de no meio, se o armazenamento não fosse comportá-lo.

Mais alguns interruptores nas Configurações ajustam como os backups rodam. **"Incluir os caches dos apps nos backups"** vem desligado por padrão, porque os caches são recriados pelo app e só deixam o backup maior. **"Limite de tempo por app em um lote (segundos)"** pula um app que demora demais para que o resto do lote continue (1800 por padrão, 0 o desliga). **"Reabrir apps após um backup"** abre o app de novo após um backup individual se ele estava rodando antes.

### 5.1 Escolhendo o que fazer backup

Para cada app você pode incluir qualquer combinação destes itens:

| Item | O que é |
|------|-----------|
| **APK** | O próprio app instalado (APK base + quaisquer split APKs). |
| **data** | Os dados privados do app (`/data/data`). Estes são os "dados do app" habituais. |
| **device-protected data** | Armazenamento direct-boot / device-protected (`/data/user_de`). Alguns apps guardam configurações aqui. |
| **external** | Os dados externos do app sob `Android/data`. |
| **OBB** | Os arquivos de expansão OBB do app (`Android/obb`), usados por alguns jogos. |
| **media** | A mídia do app sob `Android/media`. |

Um bom padrão para "fazer backup completo deste app" é incluir todos eles. Se você
só quer os dados (por exemplo para mover um save de jogo), você pode desmarcar o APK e os
grandes itens OBB/media.

O VDBackup também preserva as coisas que tornam uma restauração fiel: contextos SELinux,
ownership uid/gid, modos de arquivo, atributos estendidos (xattr) e capabilities.

Algumas ROMs permitem bloquear a rede para um único app. **Incluir a política de rede por app** nas
Configurações faz backup dessa escolha e a aplica de novo na restauração. É opcional e vem desligado por
padrão, como o SSAID.

### 5.2 Modos de backup: Completo, Snapshot, Espelho, Diferencial

O VDBackup oferece quatro modos. A WebUI pré-seleciona **Completo**, que é a escolha certa
para a maioria das pessoas.

- **Completo**: um backup completo, autocontido e portável escrito como `tar.zst` (ou
  a compressão que você escolher). Cada execução produz um backup standalone que você pode copiar
  para qualquer lugar e abrir num PC. Melhor para: um snapshot limpo e portável de um app que você pode
  arquivar e mover por aí. Este é o padrão e a opção mais portável.
- **Snapshot**: incremental e versionado, apoiado por `restic`. Cada execução adiciona um novo
  snapshot point-in-time a um repositório, guardando só o que mudou e
  de-duplicando entre snapshots. Melhor para: manter um histórico corrente de um app
  sem pagar o tamanho cheio a cada execução.
- **Espelho**: um sync 1:1 dos dados vivos para o destino, apoiado por
  `rclone`/`rsync`. Ele mantém o destino idêntico ao que está no dispositivo agora
  (arquivos alterados são copiados, arquivos removidos são apagados no destino). Melhor
  para: uma cópia rápida e sempre atual, por exemplo para um remoto de nuvem. Note que o APK
  ainda é guardado comprimido mesmo num mirror, nunca cru. Um Espelho **não é criptografado**, seus arquivos
  continuam legíveis no destino, então com a criptografia ligada ele é recusado em vez de gravado.
- **Diferencial**: só o que mudou desde o último backup **Completo** local, escrito
  como um `tar` incremental padrão, comprimido como um Completo, que abre num PC sem o restic. Uma restauração assenta primeiro o
  Completo base, depois aplica o diferencial por cima. Melhor para: um complemento
  rápido e pequeno entre backups Completo. Disponível para backups locais e não
  criptografados (ele precisa do Completo base e do seu índice de mudanças presentes).

### 5.3 Compressão

Você pode escolher a compressão para um backup Completo:

- **nenhuma**: sem compressão (mais rápido, maior).
- **lz4**: compressão muito rápida e leve.
- **zstd**: o padrão, um forte equilíbrio de velocidade e razão. Você também pode escolher um
  nível (por exemplo um nível mais alto para um arquivo menor).
- **gzip**: o **"modo de compatibilidade"**. gzip abre com ferramentas embutidas em
  praticamente qualquer computador e na maioria dos gerenciadores de arquivos, sem nada extra para instalar.
  Escolha isto quando o que mais te importa é poder abrir o archive em qualquer lugar.

Se você não escolher, o VDBackup usa seu padrão configurado (zstd num nível sensato).

### 5.4 Criptografia

A criptografia é **opcional** e portável. O VDBackup criptografa com **age** usando uma
frase secreta (scrypt), que foi escolhida especificamente por portabilidade: qualquer ferramenta
`age` padrão em qualquer sistema operacional pode descriptografar seu backup com apenas a frase secreta.
A criptografia **nunca** fica atrelada às chaves de hardware do seu dispositivo, então um backup criptografado
restaura em outro dispositivo e abre num PC.

Quando um backup é criptografado, seus **metadados também são selados**, as permissões, o
rótulo do app, os tamanhos dos arquivos e a lista de arquivos são todos criptografados, então
quem conseguir apenas os arquivos (uma cópia na nuvem, um cartão SD removido) não aprende nada
com eles. A WebUI ainda lista seus backups criptografados instantaneamente, porque um pequeno
stub de listagem é guardado criptografado com uma chave exclusiva do dispositivo, e um backup
movido para outro dispositivo continua listável lá assim que você digita sua frase secreta. Apenas
o nome do pacote do app fica visível no nome da pasta, então os backups permanecem portáveis e
fáceis de gerenciar.

Para usar criptografia, ligue **Criptografar dados** nas Configurações e informe uma frase secreta ao
fazer o backup. Se preferir não digitá-la toda vez, guarde uma **Frase secreta padrão** nas
Configurações, e um app pode ter a sua própria frase secreta no lugar dela (**Itens e tags por app**). Se a
criptografia está ligada e nenhuma frase secreta está disponível, ou se o modo não pode ser criptografado
(Espelho e Diferencial), o backup para com um erro. Ele nunca é gravado sem criptografia. A frase secreta é o que protege o backup, então escolha uma forte, não há chave
de hardware e nenhum backdoor de recuperação.
Ao criar um backup você a digita duas vezes, para que um erro de digitação não impeça de abri-lo.

**A regra do APK (importante):**

- O **APK é sempre guardado comprimido**, nunca cru, para economizar espaço.
- O **APK não é criptografado por padrão**, porque o APK de um app é conteúdo público.
- Criptografia de APK e criptografia de dados são **toggles independentes**. Ligar a
  criptografia de dados **não** criptografa o APK. Se você especificamente quer o APK criptografado
  também, habilite o toggle de criptografia de APK explicitamente.

### 5.5 Verificar após o backup e simulação

Duas opções de segurança te ajudam a confiar num backup antes de depender dele:

- **Verificar após o backup**: depois de escrever, o VDBackup re-hasheia cada archive de dados e o confere contra
  o manifest. Isto está **ligado por padrão para backups Completo**. Se um arquivo não casar,
  o job falha com um erro claro em vez de te deixar com um backup silenciosamente corrompido.
- **Simulação (apenas estimar)**: planeja o job e reporta os tamanhos que ele produziria **sem escrever
  nada**. Use-o para estimar espaço ou para conferir sua seleção de itens antes de rodar
  a coisa real.

Quando um backup Completo vai para um remoto **rclone**, o VDBackup adiciona mais duas salvaguardas.
Ele roda um passo final **verificado por checksum** que reconfere a cópia enviada contra o
original no remoto, e falha o job (em vez de deixar uma cópia corrompida na nuvem) se eles não
casarem. E antes de um upload Completo ele checa o **espaço livre** do remoto e para cedo com um erro
claro de **"espaço insuficiente"** se o backup não couber, em vez de encher o remoto e falhar no
meio. (Uma verificação é pulada quando o remoto não informa o espaço livre ou não tem nenhum
tipo de checksum em comum. O backup em si é executado mesmo assim.)

### 5.6 Backups especiais (mensagens, registro de chamadas, Wi-Fi, Bluetooth, calendário, papel de parede, DNS, configurações do sistema)

Abaixo das listas de apps na aba **Backups**, os **Backups especiais** cobrem dados de todo
o sistema que não estão atrelados a um único app. Escolha as categorias e faça backup delas,
elas são arquivadas com a mesma preservação de SELinux/xattr e criptografia opcional dos
backups de app. O seletor de **Destino** ali define onde eles são gravados e quais a lista mostra: o
armazenamento interno, ou uma pasta local que você adicionou em Destinos, como uma em um cartão SD. O cartão
precisa estar inserido, e destinos de nuvem não estão disponíveis para backups especiais. As
categorias são:

| Categoria | O que é |
|-----------|---------|
| **Mensagens (SMS/MMS)** | Suas mensagens de texto. |
| **Conversa RCS (Google Messages)** | Suas conversas RCS do Google Messages, como cópia crua (restaura no mesmo aparelho) e um export legível. |
| **Contatos e registro de chamadas** | Seus contatos e histórico de chamadas. |
| **Redes Wi-Fi** | Suas redes Wi-Fi salvas. |
| **Bluetooth** | Seus pareamentos Bluetooth. |
| **Calendário** | O provider de calendário (app e dados). Um **`calendar.json` portátil** também é escrito, então seus eventos ficam legíveis num PC sem o módulo. |
| **Papel de parede** | Seu papel de parede da tela inicial e de bloqueio mais `wallpaper_info.xml`, guardado como a imagem crua. |
| **DNS** | Seu modo e servidor de DNS privado. |
| **Configurações do sistema** | Um dump completo das configurações system, global e secure do dispositivo. |

Para mensagens, registro de chamadas, contatos e calendário, uma **cópia portátil** (JSON abrível) também
é escrita, então você tem uma cópia multi-dispositivo que pode ler num PC sem o módulo.

**Configurações do sistema é opt-in e sobrescreve as configurações do seu dispositivo na
restauração.** Assim como o SSAID (veja a [seção 10](#10-ssaid-android_id-do-dispositivo)), a categoria **Configurações
do sistema** é a mais sensível: restaurá-la sobrescreve as configurações de todo o dispositivo,
então ela fica desligada a menos que você a selecione deliberadamente, pede que você reconheça
primeiro, e é escrita no registro de atividade.
O que pertence ao próprio aparelho nunca é gravado: seus identificadores, a depuração USB, o verificador de apps e o estado da configuração inicial.

Restaurar um backup especial sobrescreve dados vivos do sistema e precisa de um reboot, então é
protegido por um aviso destacado e é confiável no mesmo dispositivo e ROM. As restaurações são
**idempotentes**: as categorias cruas (mensagens, contatos, Wi-Fi, Bluetooth, calendário) são
restauradas **substituindo** os dados em vez de mesclá-los, então restaurar o mesmo backup duas
vezes nunca cria duplicatas, e DNS e configurações do sistema são simplesmente reaplicados.

### 5.7 Backups avulsos de pastas e arquivos

Às vezes você quer fazer backup de uma pasta ou arquivo comum que não é um app, uma pasta de
câmera, um diretório de documentos, um único banco de dados. O VDBackup pode fazer backup de
**qualquer caminho absoluto** no armazenamento compartilhado, em um cartão SD ou unidade USB, ou sob `/data`, com o mesmo formato
portátil de um backup de app: um archive `tar.zst` mais um `manifest.json`, selado com SHA-256,
com uma nota RECOVERY quando você o criptografa. Esses backups de caminho são mantidos à parte,
sob uma pasta `.paths` no seu diretório de backups.

- **Escolha um caminho e faça backup dele.** A origem deve ser um caminho absoluto sob um dos
  locais permitidos (`/storage/emulated`, `/data/media`, `/sdcard`, `/data`, ou um cartão SD ou
  unidade USB montados). Caminhos que tentam
  escapar com `..` são recusados. Também é recusado um caminho que não poderia ser restaurado depois: a
  raiz inteira de um armazenamento, ou qualquer coisa sob `/data/adb` (para isso use
  [Arquivos de sistema](#58-arquivos-de-sistema-dataadb)).
- **Restaurar escreve de volta no local original**, então, como qualquer restauração, é
  destrutivo e pede que você **confirme** antes de sobrescrever qualquer coisa.
- Como os backups de app, os backups e restaurações de caminho rodam **desacoplados** com progresso
  ao vivo, usam a compressão que você escolheu, e podem ser criptografados com uma frase secreta.

### 5.8 Arquivos de sistema (`/data/adb`)

`/data/adb` é onde o seu gerenciador root guarda os módulos instalados, seus dados e sua
configuração, o próprio ambiente root. O VDBackup pode fazer backup disso, inteiro ou em parte,
para que você leve a sua configuração root através de um wipe ou uma troca de ROM.

- **Total ou seletivo.** Faça backup de todo o `/data/adb`, ou abra a árvore de arquivos e escolha
  exatamente as pastas e arquivos que você quer, uma pasta meio-marcada inclui apenas os filhos que
  você marcou.
- **Tudo fica nas suas mãos.** A árvore é neutra, nada é pré-selecionado ou ocultado, exceto os
  próprios arquivos de trabalho do VDBackup, que de outra forma apenas fariam backup de si mesmo. A
  compressão e a criptografia são as mesmas opções portáteis de qualquer outro backup.
- **A restauração mantém o root funcionando.** Cada arquivo é escrito de volta com seu dono, grupo,
  modo e contexto SELinux originais, um arquivo por vez, sobre a árvore viva (nunca um apagamento
  geral), de modo que os contextos diferentes sob `/data/adb` sejam preservados e o seu gerenciador
  root ainda inicialize.
- **Avançado.** Isto toca o ambiente root diretamente. Restaurar é destrutivo e pede que você
  confirme, uma restauração seletiva escreve de volta apenas os caminhos que você escolheu. Antes de
  sobrescrever qualquer coisa, o VDBackup tira um snapshot de rollback exatamente dos caminhos que vai
  tocar, mantido fora de `/data/adb`, então a restauração pode ser desfeita, e se esse snapshot não
  puder ser tirado a restauração para em vez de sobrescrever de forma irrecuperável.
  Se o backup for cifrado, a cópia de reversão é cifrada com a mesma frase secreta.

### 5.9 Segredos do app atrelados ao dispositivo (KeyStore)

Alguns apps guardam seus dados mais sensíveis, logins, tokens, chaves de sessão, atrás de uma chave
**Android KeyStore**, e alguns mantêm uma **conta** na lista do próprio Android. As duas coisas ficam
**fora da pasta de dados do app**. Um **backup criptografado** e um **Snapshot** também as levam, e a
restauração as coloca de volta sem reiniciar. Depois, cada chave é testada uma vez, do jeito que o
próprio app a usaria, então o resultado que você vê é comprovado, não presumido.

O que uma restauração não consegue trazer de volta:

- **Chaves em outro dispositivo.** Uma chave feita pelo hardware seguro do dispositivo só funciona no
  dispositivo que a criou. O VDBackup remove as que não funcionam, para que o app crie novas, e avisa que
  **você pode precisar entrar de novo**.
- **Chaves atreladas ao bloqueio de tela**, depois que o dispositivo foi formatado.
- **Backups sem criptografia e Espelhos.** Chaves e senhas de contas nunca são gravadas em texto puro.
  Ligue a criptografia para incluí-las.
- **Serviços do próprio Google.** As chaves e contas deles pertencem ao registro do dispositivo.

O VDBackup marca um app que guarda segredos no KeyStore com um selo **Segredos do KeyStore** nos detalhes
do backup. Para deixar chaves e contas fora de todo backup e de toda restauração, desligue **Salvar
logins dos apps (chaves e contas)** nas Configurações.

Num dispositivo com root o backend KeyStore pode ser um módulo como TEESimulator, TrickyStore ou
OhMyKeymint. **Trocar entre eles invalida toda chave feita sob o anterior**, o que desloga todo app com
segredos baseados em KeyStore, não só o que você restaurou. Se isso aconteceu desde o backup, o restore
avisa claramente. Para manter esses logins através de um wipe ou troca de ROM, **fixe um backend e não o
troque**.

### 5.10 Cofre KeyStore (avançado)

As chaves de cada app já vão junto com o backup criptografado dele, como a seção 5.9 explica. O **cofre
KeyStore** salva o keystore inteiro do dispositivo de uma vez. Ele é feito para um backend KeyMint de
**software** (um módulo root como TEESimulator, OhMyKeymint ou TrickyStore), em que o material de chave
fica em disco. Ele está na seção avançada junto de /data/adb.

- **Fazer backup do cofre.** Ele tira um snapshot do keystore do dispositivo (`/data/misc/keystore`) junto
  com a cripto do próprio backend ativo. Como isto é material de chave bruto, o cofre é **sempre
  criptografado** com uma frase secreta que você escolhe. O painel mostra o **backend ativo** para você saber do que o cofre
  depende.
- **Restaurar o cofre.** Só funciona no **mesmo backend** sob o qual o cofre foi feito. Se o backend mudou,
  o VDBackup recusa e avisa, porque as chaves não seriam mais descriptografadas. A restauração **se aplica no próximo
  reboot** (ela é trocada antes de o sistema abrir o keystore, então o banco de dados vivo nunca é
  sobrescrito por baixo), e o keystore atual é **snapshotado primeiro** para que a restauração possa ser
  desfeita. O material de chave do backend volta junto. As configurações dele e a sua keybox ficam como
  estão agora.
- **Um bloqueio de tela diferente.** O keystore do dispositivo também guarda a chave por trás do seu
  bloqueio de tela. Se você mudou o PIN, o padrão ou a senha desde então, ou formatou o dispositivo,
  substituir tudo poderia **deixar você sem acesso ao dispositivo**. O VDBackup confere isso duas vezes, quando
  você pede e de novo no boot. Nesse caso ele repõe só as chaves dos apps instalados, na hora e sem
  reiniciar. Um cofre feito antes da v1.31 não diz a qual app cada chave pertence, então ele é recusado.
- **Salvaguardas automáticas.** Para você estar coberto mesmo sem um backup manual do cofre, o VDBackup
  mantém um pequeno anel de **snapshots sabidamente íntegros** do keystore, tirados automaticamente no boot
  (um novo só quando ele mudou). Se um engano fora do VDBackup, como trocar o backend KeyMint, deslogar seus
  apps, restaure a salvaguarda de **antes** do engano, por data. É leve
  (deduplicado, keep-last-N). Para desligá-lo, defina `keystore_safeguard` como `false` em
  `/data/adb/vdbackup/config.json`.

Esta é a mesma doutrina de segurança que o VDBackup já aplica aos outros arquivos de sistema sensíveis que
edita: uma cópia de backup byte-a-byte de `settings_ssaid.xml` e de `packages.xml` é escrita **antes** de
qualquer mudança, e mantida, para que essas edições também sejam reversíveis.

### 5.11 Verificando backups armazenados quanto a corrupção (varredura de integridade)

Um backup só ajuda se ainda estiver íntegro quando você precisar dele. **Verificar corrupção nos
backups**, nas Configurações, confere de novo seus backups armazenados contra os checksums que o VDBackup
registrou quando cada um foi escrito, de modo que a corrupção silenciosa, a degradação de bits ou um disco
que encheu no meio da cópia seja pega agora em vez de no momento em que você tenta restaurar. Ela cobre os
backups de apps, especiais, de pastas, de /data/adb e do cofre KeyStore, no armazenamento interno e nos
seus destinos locais. Espelhos não fazem parte dela.

Um backup em texto claro tem cada archive de dados **re-hasheado** e cada APK testado quanto a danos. Um
backup criptografado não pode ser hasheado sem a sua frase secreta, então ele é verificado quanto a arquivos
vazios, e quanto a archives de dados ausentes se foi feito neste dispositivo. A varredura roda em background e sempre termina, ela informa
quantos backups foram verificados, quantos passaram, e lista quaisquer que falharam com o
arquivo que não casou, para que você possa apagar e refazer um backup ruim.

### 5.12 Importando dados especiais em outro dispositivo

Um backup especial (seção 5.6) escreve sidecars portáteis de `sms`, `calls` e `calendar` que
você pode levar a outro telefone, em um cartão SD por exemplo. **Importar (mesclar)** adiciona esses sidecars
às mensagens, ao registro de chamadas e ao calendário atuais do novo dispositivo através dos providers do Android, então
você leva seus textos, histórico de chamadas e eventos entre dispositivos. O import é
**aditivo**: ele adiciona linhas em vez de substituí-las, então rodá-lo contra dados que você
já tem pode criar duplicatas, a WebUI avisa isso antes de você começar. Uma linha cujo texto
contém uma quebra de linha não pode ser importada dessa forma, nem uma que o Android recuse. As duas são
puladas e contadas, nunca descartadas em silêncio, e o resultado te diz quantos de cada categoria entraram e quantos foram
pulados. **Contatos e RCS não são suportados** pelo import entre dispositivos (contatos
precisam de linhas raw-contact e de dados vinculadas, o RCS não tem API de import), e são
reportados como não suportados.

## 6. Restaurando um backup

Abra a aba **Backups**, escolha o backup que você quer, e inicie a restauração. Como a
restauração é uma ação destrutiva, o VDBackup te pede para **confirmar** primeiro, e ela
registra a ação num log de auditoria local.

Uma restauração é **fiel**: o VDBackup apaga o estado atual do app e extrai o
backup, então o app é revertido ao **estado exato** capturado naquele backup
(incluindo ownership, modos, contextos SELinux e xattr). Não é um merge, é uma
restauração verdadeira ao ponto no tempo do backup. Como uma restauração roda como root, o
VDBackup também checa cada archive antes de extrair qualquer coisa e recusa um adulterado que
tente escrever fora do seu destino, então um backup modificado nunca pode sobrescrever o resto
do seu sistema.

Opções úteis de restauração:

- **Restore-test**: extrai o backup para uma área de staging temporária e o verifica
  **sem tocar no app vivo**. Esta é a forma segura de confirmar que um backup está
  íntegro e restaurável antes de você sobrescrever qualquer coisa. Se o teste falhar você recebe um
  erro claro e seu app instalado fica intocado.
- **Restauração parcial**: restaura só alguns dos itens incluídos no backup. Por
  exemplo, restaura só os dados do app sem reinstalar o APK, ou restaura os arquivos de
  save sem os grandes OBB/media. Escolha os itens que você quer na tela de restauração,
  pelo menos um precisa estar marcado. Isto também funciona para um **Espelho**.
- Para backups **Snapshot** e **Espelho**, a restauração puxa do repositório versionado
  ou da cópia espelhada respectivamente.
- **Origem da instalação**: por padrão um app restaurado reporta a **Play Store** como sua
  fonte de instalação (em vez de parecer sideloaded), que é o que a maioria dos apps e
  verificações de app esperam. Você pode desligar isto globalmente nas Configurações ou por
  restauração, e quando desligado a fonte de instalação original é mantida. Um toggle avançado
  e opt-in **"Fazer spoof também da origem iniciadora"** vai além e também faz o pacote iniciador e a
  fonte do pacote do app parecerem instalados pela Play, ele edita o banco de pacotes do
  sistema (com backup antes) e entra em vigor após um reboot.
- **Restaurar como app do sistema**: para um app que era um app de sistema, marque **Restaurar como app do
  sistema** na tela de restauração. Em vez de instalá-lo em `/data`, o VDBackup monta o APK do backup (e
  seus splits) sob `/system`, então o sistema o reconhece como um app de sistema real no **próximo reboot**,
  e os dados dele são aplicados nessa hora. Um reboot é necessário, e os dados de um backup criptografado são
  restaurados à mão após esse reboot. Como em qualquer app montado como sistema, considere escondê-lo com
  **HMA-OSS** e seu caminho de montagem com **SUSFS**.

**Restauração em lote.** A aba **Backups** tem um modo **Selecionar**, do mesmo jeito que a aba
Apps tem para o backup em lote. Ligue o **Selecionar**, marque os backups que você quer com suas
caixas de seleção, e restaure todos de uma vez. **Desinstalados** marca os backups dos apps que
não estão mais no dispositivo. Um único diálogo de opções cobre a seleção inteira: o reconhecimento de
sobrescrita, o restore-test e a escolha de fonte de instalação se aplicam a cada backup que você escolheu, e
eles são restaurados um após o outro. Se alguns falharem, o resultado diz quais.
Cada app é restaurado uma vez, a partir do backup selecionado mais recente.

**Apagando um backup.** Abra os detalhes de um backup (ou o histórico de um app) e use
**Excluir**, você é solicitado a confirmar, e a exclusão é anotada no registro de atividade.
Você também pode limitar quantos backups manter por app (retenção) para que os antigos no armazenamento interno sejam
podados automaticamente.

**Montar um app instalado como app de sistema.** A partir do histórico de backups de um app,
**Montar como sistema** prepara o APK do app num sub-módulo de overlay do VDBackup para que o
gerenciador de root o sirva a partir de `/system/app` (ou `/system/priv-app`), a partição
`/system` real nunca é tocada. Um app privilegiado também recebe sua allowlist de privapp-permissions escrita automaticamente, então suas permissões privilegiadas são concedidas em ROMs que as impõem. Com **NoMount** no KernelSU ele se aplica ao vivo, caso
contrário ele se aplica após um reboot. Isto nunca depende de o NoMount estar instalado. A lista
**Apps do sistema montados** na aba **Backups** mostra cada app montado dessa forma, permite **Desmontar** um deles, e verifica se cada um está realmente escondido no HMA-OSS. Após uma montagem, o
VDBackup sugere esconder o app com **HMA-OSS** e seu caminho de montagem com **SUSFS**, para que um app de
sistema que você adicionou não revele o root.

**Definir ou limpar a fonte de instalação de um app instalado.** A partir do histórico de backups
de um app, **Origem da instalação** abre um diálogo que mostra o que o sistema registra atualmente
como tendo instalado o app, e avisa você se o app é um tell: um app de sistema que
ainda carrega um instalador de loja, o que nenhum app de sistema de verdade tem. Você pode
**limpar** a fonte (para que pareça um app de sistema de verdade) ou **defini-la como a Play
Store** (para que pareça instalado por loja). O banco de pacotes passa por backup primeiro e a
mudança entra em vigor após um reboot. Limpar a fonte é o passo seguinte natural a montar um app
como app de sistema.

## 7. Destinos: local e remoto

Por padrão, os backups são escritos no armazenamento **local**, em `/sdcard/VDBackup`. Você também pode adicionar destinos remotos na aba **Destinos**. Para um destino
local, **Procurar** abre um seletor de pastas para que você possa escolher uma subpasta em vez de digitar
o caminho. O seletor mostra um atalho para cada volume de armazenamento, então você pode fazer backup no
armazenamento interno ou em um **cartão SD ou unidade USB** removível. O cartão não é criptografado, então o
VDBackup lembra você de ligar a criptografia dos backups para ele. Caminhos de sistema como `/data/adb`, que são
legíveis antes do primeiro desbloqueio, são recusados. Para um destino **remoto** (uma nuvem
ou um remote rclone), o campo opcional **caminho / subpasta** é uma subpasta no remote para guardar os backups, por
exemplo `Backups/Phone`, em vez da sua raiz. Deixe vazio para usar a raiz. Cada app ainda recebe a sua
própria pasta dentro dela.

O transporte remoto é feito pelas ferramentas embarcadas:

- **rclone**: o hub para uma vasta gama de remotos: **SFTP, SMB, WebDAV, FTP, S3,
  Google Drive** e mais de 70 outros serviços.
- **rsync**: mantém um **Espelho** sincronizado no armazenamento local.
- **restic**: repositórios **Snapshot** criptografados e de-duplicados (locais ou remotos).
- **Telegram**: sua própria conta do Telegram como armazenamento offsite ilimitado. Escolha o destino **Telegram**, faça login uma vez (telefone -> código -> senha de dois fatores se tiver), e os backups sobem para um canal privado. **Restaurar do Telegram** na aba Backups baixa um backup de volta para o aparelho, onde ele restaura como qualquer local. Restaurar no **mesmo aparelho** é o caso confiável (a sessão fica nesse aparelho).

**Criando um remoto de nuvem (sem SSH necessário).** Na aba Destinos, escolha o
tipo de destino **rclone** e use **Adicionar remoto de nuvem**. Você pode conectar **qualquer backend
rclone**: a lista suspensa oferece os populares (**Google Drive, Dropbox, OneDrive, Box, pCloud,
Mega, Backblaze B2, S3, SFTP, WebDAV, FTP, SMB**) mais uma opção **Personalizado (avançado)** onde você
digita qualquer outro tipo de backend e seus parâmetros `key=value`. Preencha os campos
(host/user/password, ou as chaves S3, por exemplo) e salve. Para provedores que fazem seu login
por um navegador (Google Drive, Dropbox, OneDrive, Box, pCloud), use o botão **Autorizar no
navegador**: ele faz seu login pelo próprio navegador do telefone e captura o token
automaticamente, então **nenhum PC é necessário** (colar um token à mão ainda funciona como
fallback). O remoto então aparece na lista de remotos do destino. As senhas são guardadas
obscurecidas, nunca em texto claro. Você pode listar e apagar seus remotos do mesmo lugar.

Duas regras mantêm o uso remoto seguro:

- **As credenciais ficam em armazenamento criptografado.** Elas são guardadas em arquivos somente-root sob
  `/data/misc_ce/0/vdbackup`, que o Android mantém bloqueado até o primeiro desbloqueio após reiniciar. Um
  login digitado dentro do endereço de um repositório restic é a exceção: ele é salvo com o destino sob
  `/data/adb/vdbackup`.
- **Valide antes de usar.** Use o teste de destino na aba Destinos para
  confirmar que um destino funciona antes de apontar um backup real para ele.

**Política de rede (Wi-Fi vs dados móveis).** Nas Configurações, "Transferências de nuvem via" permite que você
restrinja qual conexão as transferências de nuvem podem usar: **Wi-Fi e dados móveis** (o
padrão), **Somente Wi-Fi**, **Somente dados móveis**, ou **Desativado (sem rede)**, que para
todas as transferências de nuvem. Quando você restringe, toda transferência de nuvem,
manual ou agendada, upload ou restauração, checa a conexão ativa primeiro
e se recusa a rodar na errada, então uma política só-Wi-Fi nunca gasta dados móveis.
Backups locais nunca são afetados.

**Mantenha uma cópia local, ou vá só-remoto.** Quando um backup vai para um remoto que o VDBackup consegue listar e puxar de volta sozinho (Telegram ou um remoto rclone), ele é **só-remoto por padrão**: o backup é enviado e nada fica neste aparelho, o que economiza espaço e não deixa rastro local. Um backup enviado a outra pasta local, como um cartão SD, também fica só lá. O Google Drive pelo companheiro também sempre mantém uma cópia local. Ligue **"Manter uma cópia local quando um backup vai para um destino"** nas Configurações para também manter a cópia no aparelho para uma restauração local instantânea. De qualquer forma você consegue trazer um backup remoto de volta com **Restaurar do remoto de nuvem** na aba Backups, que lista seus backups remotos e puxa o que você escolher.

**Vários de uma vez, e edição.** Em **Restaurar do remoto de nuvem** e **Restaurar do
Telegram** você pode marcar vários backups e restaurar ou apagar todos juntos. Os backups de
pastas e de `/data/adb` também aparecem ali: baixe um e depois restaure pela seção dele. Os
Snapshots mostram o tamanho e podem ser apagados, o que também libera o espaço deles no
repositório. Destinos, remotos de nuvem e agendamentos têm um botão **Editar**. Uma senha
deixada vazia continua como está.

**Google Drive.** Você tem duas maneiras de chegar ao Google Drive:

1. **Via rclone**: adicione o Drive como um remoto rclone como qualquer outro destino, sem app
   extra. O rclone está encerrando o acesso ao Google que todos os usuários dele compartilham, então
   crie o seu próprio **ID do cliente** (de graça, [passo a passo aqui](https://rclone.org/drive/#making-your-own-client-id)) e informe-o com a chave
   secreta no formulário do remoto. Depois toque em **Autorizar no navegador**, ou rode `rclone authorize "drive" ID SECRET` em um
   computador e cole o token que ele imprime. Sem um ID do cliente é usado o acesso compartilhado,
   enquanto ele ainda funcionar.
2. **Via o companheiro opcional**: um app companheiro minúsculo e opt-in que lida com o
   login do Google e o upload para o Drive. Ele é instalado **só quando você explicitamente escolhe
   o destino companheiro do Google Drive**, nunca por padrão, e você pode desinstalá-lo como qualquer
   outro app quando não o usar mais. A tela de consentimento Google única é o único passo que acontece
   fora da WebUI. Quando o companheiro está instalado, o VDBackup te lembra de
   **sempre ocultá-lo com o [HMA-OSS](https://github.com/frknkrc44/HMA-OSS)** para que a presença dele não revele root ou
   um bootloader desbloqueado, e ele se oferece para adicioná-lo à lista do [HMA-OSS](https://github.com/frknkrc44/HMA-OSS) para você. O VDBackup também te lembra, quando você tem backups locais, de ocultar a pasta de backups (/sdcard/VDBackup) com o SUSFS pelo mesmo motivo.

### 7.1 Backup das suas configurações

A sua própria configuração do VDBackup, os destinos, agendamentos, predefinições e credenciais salvas, pode ser gravada num único arquivo e levada para outro aparelho ou restaurada após uma instalação limpa. Em **Configurações**, no **Backup das configurações**:

- **Exportar configurações** grava um arquivo criptografado em `VDBackup/.export`, ou no destino local que você escolher ali, como um cartão SD. Ele sempre pede uma frase secreta, porque o arquivo carrega as suas senhas remotas.
- **Importar configurações** lê esse arquivo de volta e o mescla neste aparelho. Entradas com o mesmo nome são substituídas pelas importadas, todo o resto permanece: seus outros remotos de nuvem, presets e apps excluídos, e a chave que abre os backups feitos neste aparelho.
- **Apagar credenciais salvas** remove todos os logins salvos em um passo: senhas remotas, frases secretas padrão, os remotos de nuvem, a sessão do Telegram e a chave de criptografia do aparelho. Seus destinos, agendamentos e backups permanecem no lugar.

O login do Telegram não faz parte do arquivo, então entre de novo no aparelho novo.

**Redefinir / começar do zero**, também nas Configurações, apaga as configurações deste módulo, seus backups locais, ou ambos, conforme o que você marcar. Isso não pode ser desfeito. Redefinir as configurações também remove os logins de nuvem salvos neste dispositivo. O que está guardado na nuvem nunca é tocado.

## 8. Agendamento e retenção

O VDBackup pode rodar backups, e restaurações, automaticamente num agendamento. No
agendador você define um job com:

- um **alvo**: um único app, um conjunto de apps, ou **todos os apps** que você
  instalou (apps do sistema não entram, e os apps excluídos são pulados), e os itens/modo a usar,
- os **usuários para backup**: num dispositivo com mais de um usuário, escolha usuários específicos ou
  **Todos os usuários** (que também cobre um usuário adicionado depois, como um perfil de trabalho), e o job
  então roda um backup por usuário,
- uma **ação**: **Fazer backup** (o padrão) ou **Restaurar o mais recente**, que restaura o backup mais
  recente de cada app-alvo no armazenamento interno,
- um destino,
- um **agendamento tipo cron**: de hora em hora, diário ou semanal, num horário que você escolhe (HH:MM),
- uma configuração de **retenção**: **manter N** backups mais recentes de cada app, os mais antigos são
  podados automaticamente (só no armazenamento interno, veja abaixo),
- **condições de execução** opcionais: só no **Wi-Fi**, só enquanto **carregando**, só com um
  **nível mínimo de bateria**, e só em **dias da semana** escolhidos.

Jobs agendados são disparados por um heartbeat de boot no módulo: quando um job está
vencido ele roda, registra seu horário da última execução para não disparar duas vezes, e aplica
retenção para podar backups antigos. Como tudo roda como root em background, os
backups agendados não precisam da WebUI aberta.

**O que a retenção cobre.** O keep-N age sobre os backups em `/sdcard/VDBackup`. Backups que vivem apenas em
um cartão SD, um remoto de nuvem ou no Telegram não são podados, então apague os antigos de lá você mesmo pela
WebUI, ou ligue **Aplicar "Manter os últimos N" também às nuvens e aos Snapshots** nas Configurações. Aí os
mais antigos também são apagados lá, contando só o que este dispositivo enviou a partir da v1.31. Backups
fixados são sempre mantidos, assim como um backup Completo de que um Diferencial ainda precisa. Backups que
você inicia à mão só são podados se você ligar **Aplicar "Manter os últimos N" também aos backups manuais**.

**Pastas e `/data/adb`.** Um job pode copiar uma ou mais pastas, ou `/data/adb`, em vez de
apps. O keep-N então conta as cópias de cada pasta, ou de `/data/adb`. Um backup de pasta que
você inicia à mão também aceita várias pastas de uma vez.

**Condições de execução (gates).** Um job agendado pode carregar condições que precisam valer
para ele rodar: só Wi-Fi, só carregando, um nível mínimo de bateria, e dias específicos da
semana. Quando um job está vencido mas uma condição não é atendida, ele é **pulado e tentado de
novo na próxima checagem**. Seu agendamento não avança, então ele roda assim que a condição for
satisfeita. Uma checagem embutida de segurança térmica também pula um job agendado enquanto o
dispositivo está quente demais. Todo skip desses é anotado no registro de atividade.

**A restauração agendada sobrescreve a cada execução.** Um job **Restaurar o mais recente** re-restaura
o backup mais recente de cada app-alvo toda vez que dispara, e a restauração é destrutiva: a
cada execução ela **sobrescreve os dados atuais do app** com o backup mais recente. Isto é
deliberado e opt-in, escolha isto só quando você quer os alvos mantidos no seu backup mais
recente.

**Auto-backup ao instalar/atualizar.** Nas Configurações você pode ligar o **backup automático**: o
mesmo heartbeat em background nota apps que foram recém-instalados ou atualizados e faz backup
deles para você (com retenção keep-N). A primeira execução só registra o que está instalado,
então habilitá-lo nunca faz backup do seu dispositivo inteiro de uma vez.

**Apps excluídos (blocklist).** Também nas Configurações, você pode excluir apps dos quais nunca quer
backup automático ou agendado, você pode adicionar vários de uma vez (seleção múltipla), e apps
excluídos são pulados por ambos.

**Presets de backup.** Também nas Configurações, você pode salvar presets nomeados, conjuntos de itens a incluir, como só APK ou APK + OBB, e escolher um no diálogo de backup para preencher os itens de uma vez.

**Itens de backup por app.** Também nas Configurações, você pode escolher exatamente quais itens cada app faz backup em backups em massa, automáticos e agendados, por exemplo só APK, ou APK + OBB. Um backup manual individual ainda te deixa escolher na hora, partindo do conjunto do app. Apps que você não configurar aqui fazem backup de tudo.

**Tags de app.** Toque num app nas Configurações (Itens e tags por app) para dar a ele rótulos livres, por exemplo games ou work. Seus rótulos então aparecem como chips de tocar-para-alternar acima da lista de apps: toque em um ou mais para mostrar os apps que tenham qualquer um deles e faça backup do grupo inteiro de uma vez. Você também chega nele pela aba Apps: toque num app e depois em Itens e tags. O mesmo lugar guarda uma **Nota** de texto livre para o app.

**Registro de atividade.** A aba Agendamento tem um botão **Ver registro de atividade** que abre uma tela cheia
(instantaneamente) mostrando a trilha de auditoria local, backups, restaurações, exclusões,
execuções agendadas e automáticas, e podas, do mais recente para o mais antigo. Uma ação
**Exportar registro** salva um arquivo de log (sob a pasta de backups) que você pode anexar a um
relatório de feedback ou bug.

## 9. Migrando para cá: importando Neo-Backup e Android-DataBackup

Se você está vindo do Neo-Backup ou do Android-DataBackup, você não precisa começar
do zero. A partir da aba **Backups** você pode **importar** seus backups existentes:

1. Aponte o VDBackup para o local dos seus backups existentes do Neo-Backup ou do Android-DataBackup
   (o import-scan lista o que ele encontra lá).
2. Escolha quais backups importar.
3. Inicie o import. Como outras operações longas ele roda desacoplado com progresso ao vivo.

**Backups do Neo-Backup criptografados por senha são suportados.** Os backups criptografados
AES-256 do Neo-Backup podem ser importados, a **senha é solicitada** quando ela é
necessária, e a senha é usada só para descriptografar, nunca guardada na linha de comando.

## 10. SSAID (ANDROID_ID do dispositivo)

SSAID é o `ANDROID_ID` por-app, um identificador em nível de dispositivo que alguns apps leem.
O VDBackup pode fazer backup dele e restaurá-lo, mas esta é a coisa mais sensível que ele
toca, então é tratada com cuidado extra:

- **É OPCIONAL e DESLIGADA por padrão.** O VDBackup **nunca** vai capturar ou restaurar
  SSAID a menos que você a ligue explicitamente para aquele job. A WebUI mostra um aviso
  "Opcional" claramente marcado e destacado onde quer que o SSAID apareça (backup e
  restore), e ela fica desligada até você fazer opt-in.
- **Aplica-se só após um reboot no restore.** O settings provider do Android cacheia
  esses valores, então um SSAID restaurado só entra em vigor depois que você reinicia o dispositivo.
  Reinicie antes de abrir o app restaurado: aberto antes disso, ele se registra com um ID novo.
- **O valor anterior é sempre salvo em backup primeiro.** Antes de sobrescrever qualquer SSAID,
  o VDBackup copia o `settings_ssaid.xml` vivo byte-a-byte para um backup com timestamp
  (que nunca é auto-apagado). Se essa cópia de segurança não puder ser feita, a sobrescrita
  não acontece. Para reverter, restaure aquele arquivo salvo e reinicie.

**Recomendação:** deixe o SSAID desligado a menos que você especificamente saiba que precisa dele (por
exemplo, um app específico que se atrela ao ID do dispositivo e que você está migrando
deliberadamente). Para backups comuns de app e dados você não precisa dele.

## 11. Portabilidade: abrindo backups num PC

Seus backups **não ficam presos a este módulo** e **nunca são hardware-bound**.
Tudo usa formatos padrão, então você pode abrir um backup no Windows, macOS ou Linux
sem o VDBackup instalado.

Uma pasta de backup Completo contém um `manifest.json` (a fonte da verdade descrevendo cada
arquivo, a versão do app e o owner/contexto original), os APKs como `*.apk.zst`, e
os archives de dados como `<item>.tar.zst` (ou `.tar.gz`, `.tar.lz4`, ou `.tar` puro sem compressão), opcionalmente com um
`.age` no final quando criptografado.

Para abrir um num PC, em resumo:

- **Descriptografe** (só se o arquivo terminar em `.age`) com a ferramenta `age` padrão e sua
  frase secreta.
- **Descomprima e extraia**: `.tar.zst` com `zstd` depois `tar`, `.tar.gz` com `tar`
  diretamente, `.tar.lz4` com a ferramenta `lz4` (`lz4 -d`) depois `tar`. Um APK é apenas um APK comprimido com zstd,
  então descomprimir `base.apk.zst` te dá um `base.apk` normal e instalável.
- Backups **Diferenciais** precisam do Completo do qual foram feitos, indicado em `base` dentro do
  `manifest.json`. Extraia primeiro o Completo e o diferencial por cima dele, ambos com o GNU tar e
  `--listed-incremental=/dev/null`. Sem essa opção, os arquivos apagados desde o Completo voltam.
- Backups do **Telegram** são baixados como um único `<package>__<date>_<version>.vdb.tar`. Extraia-o com `tar`
  e você tem a pasta de backup normal.
- Repositórios **Snapshot** abrem com a ferramenta `restic` padrão e a senha do repositório.

Todo backup criptografado vem com uma nota **RECOVERY** contendo os comandos exatos
de copiar-colar para Windows, macOS e Linux. Veja
[`../module/etc/RECOVERY.md`](RECOVERY.md) para o kit completo, passo a passo.

Note que contextos SELinux, uid/gid e modos são guardados dentro do tar e só são
reaplicados corretamente quando você restaura no Android, num PC você ainda recebe todos os seus
arquivos, só sem o ownership específico do Android sendo imposto.

## 12. Dirigindo o VDBackup a partir de um assistente de IA

O VDBackup é construído para ser amigável a assistentes e agentes de IA, não só a pessoas. A
WebUI é apenas um cliente de uma pequena API JSON, um agente pode administrar **toda** ação
do módulo de forma headless através dessa mesma API (todo comando retorna um único objeto JSON,
operações longas rodam desacopladas e você faz poll do progresso delas, e os mesmos trilhos de segurança
se aplicam, SSAID fica opt-in, ações que alteram dados ficam confirmadas e auditadas).

Se você quer que um assistente rode seus backups e restaurações para você, aponte-o para
[`AI-AGENTS.md`](AI-AGENTS.md), que documenta toda a superfície de controle: o contrato
de comando, todo verbo com seus argumentos e valor de retorno, e as regras de segurança que um
agente deve respeitar.

## 13. Solução de problemas e FAQ

**Onde estão os logs?** Sob o diretório de estado do módulo,
`/data/adb/vdbackup/logs/`. O progresso ao vivo de uma operação em andamento está em
`progress-<opid>.json`, e a **trilha de auditoria** de ações que alteram dados (restore, delete,
import, mudanças de SSAID) está em `audit.jsonl`.

**Um backup/restore parece travado ou eu fechei a WebUI.** As operações rodam desacopladas, então
fechar a WebUI não as para. Reabra a WebUI e ela reata a qualquer operação em
andamento e mostra o progresso atual.

**Recebi uma mensagem `ERR_...`.** Os erros são reportados com um código claro. Alguns comuns:
- `ERR_VERIFY`, um archive escrito não casou com o hash do seu manifest (a verificação
  pegou um backup ruim). Rode o backup de novo.
- `ERR_RESTORE_TEST`, um restore-test falhou, o backup não extraiu/verificou
  de forma limpa e seu app vivo ficou intocado.
- `ERR_UNSAFE_ARCHIVE`, um archive foi recusado porque tentou escrever fora do seu diretório de
  destino (caminhos absolutos ou com `..`). Isto te protege de um backup adulterado, nada foi
  escrito.
- `ERR_QUOTA`, um remoto de nuvem não tinha espaço livre suficiente para um upload Completo, o
  backup foi interrompido antes de enviar qualquer coisa.
- `ERR_CRYPTO_PASS`, a criptografia está ligada mas nenhuma frase secreta foi informada ou salva, ou a
  informada está errada.
- `ERR_DEST_AUTH`, o destino recusou o login. Para um cartão SD ou unidade USB, confira se está inserido.
- `ERR_DEST_UNREACH` ou `ERR_DEST_TIMEOUT`, não foi possível acessar o destino, ou ele demorou demais
  para responder. Verifique a rede e o endereço.
- `ERR_DEST_DENIED` ou `ERR_DEST_PATH`, o login funciona, mas aquela pasta não pode ser usada: falta
  permissão, ou ela não existe.
- `ERR_RESTORE_SPACE`, não há espaço livre suficiente para restaurar. Isso é conferido antes, então nada
  foi alterado.
- `ERR_NO_ITEMS`, o backup não tem nenhum dos itens que você selecionou.
- `ERR_MIRROR_ENC`, um Espelho não pode ser criptografado. Use Completo ou Snapshot para um backup
  criptografado.
- `ERR_DEST_EXISTS` ou `ERR_REMOTE_EXISTS`, o nome já está em uso por outro destino ou remoto.
- `WARN_SNAPSHOT_PARTIAL`, o snapshot foi salvo sem alguns arquivos que não puderam ser lidos.
- `ERR_CANCELLED`, você cancelou a operação.
- `ERR_WORKER_DIED`, a operação parou antes de poder terminar, muitas vezes porque o dispositivo ficou com
  pouca memória. Rode-a de novo.

**Meu destino remoto falha.** Use o **teste** de destino na aba Destinos para
validar credenciais e conectividade. Lembre-se de que só destinos de nuvem precisam
da rede, backup/restauração local é totalmente offline.

**Algo disto faz phone home ou baixa em runtime?** Ele não informa nada sobre você ou seus backups
a ninguém. Além dos destinos de nuvem que você configura, ele usa a rede para duas coisas. Ele verifica se há
atualizações do módulo e as instala, e a instalação automática pode ser desligada na aba **Atualizações**. Só na
edição **lite**, ele baixa `rclone` e `restic` uma vez, depois que você concorda.

**Meu backup vai restaurar num celular diferente?** Sim, os backups são portáveis e não
atrelados ao hardware do dispositivo. (O SSAID é a única exceção específica de dispositivo, e é opt-in
e aplicado-no-reboot, veja a [seção 10](#10-ssaid-android_id-do-dispositivo).)

**Meu backup criptografado não abre, eu perdi a frase secreta.** Não há backdoor de recuperação
por design, a frase secreta é o que protege o backup. Mantenha-a segura.

## 14. Desinstalando

Desinstale o VDBackup como qualquer outro módulo pelo seu gerenciador KernelSU / APatch / Magisk. A desinstalação **preserva o seu setup** e remove apenas estado transitório, então reinstalar depois reaproveita a sua configuração, destinos e agendamentos. Ela mantém os seus backups em `/sdcard/VDBackup` (formatos padrão, abríveis num PC sem o módulo), a sua configuração em `/data/adb/vdbackup`, e as suas credenciais salvas, o rclone.conf e a chave age em `/data/misc_ce/0/vdbackup` (credential-encrypted, bloqueado até o primeiro desbloqueio). Para remover qualquer um deles também, apague esse diretório manualmente após desinstalar.

<!-- doc-footer -->

---

> _Esta documentação foi gerada com o Claude (Anthropic) e é mantida por VD171. Correções e melhorias são bem-vindas, veja [CONTRIBUTING.md](CONTRIBUTING.md)._
