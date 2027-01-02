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

> **Languages:** [English](../AI-AGENTS.md) · [العربية](../ar/AI-AGENTS.md) · [Čeština](../cs/AI-AGENTS.md) · [Deutsch](../de/AI-AGENTS.md) · [Español](../es/AI-AGENTS.md) · [فارسی](../fa/AI-AGENTS.md) · [Français](../fr/AI-AGENTS.md) · [हिन्दी](../hi/AI-AGENTS.md) · [Bahasa Indonesia](../id/AI-AGENTS.md) · [Italiano](../it/AI-AGENTS.md) · [日本語](../ja/AI-AGENTS.md) · [한국어](../ko/AI-AGENTS.md) · [Nederlands](../nl/AI-AGENTS.md) · [Polski](../pl/AI-AGENTS.md) · Português · [Русский](../ru/AI-AGENTS.md) · [Svenska](../sv/AI-AGENTS.md) · [ไทย](../th/AI-AGENTS.md) · [Türkçe](../tr/AI-AGENTS.md) · [Українська](../uk/AI-AGENTS.md) · [Tiếng Việt](../vi/AI-AGENTS.md) · [中文](../zh/AI-AGENTS.md)

---

# Dirigindo o VDBackup a partir de um agente de IA

O VDBackup é construído para que um assistente ou agente de IA possa administrar **toda**
ação e conteúdo do módulo de forma headless, do mesmo jeito que uma pessoa faz pela WebUI. A
WebUI é apenas um cliente de uma pequena API JSON, seu agente é outro. Use a API,
não raspe a WebUI.

## O contrato

Tudo passa por um único ponto de entrada, executado como root no dispositivo:

```
sh /data/adb/modules/vdbackup/scripts/helper.sh <verb> <base64(JSON-args)>
```

- Os argumentos são um único objeto JSON, **codificado em base64**, passado como um único token argv.
- O comando imprime **um objeto JSON** no stdout: `{"ok":true,...}` ou
  `{"ok":false,"code":"ERR_...","message":"..."}`. Faça o parse disso, nunca raspe texto.
- Operações longas (`backup`, `restore`, `import` e todo outro verbo que a tabela abaixo mostra
  retornando `{ok,opid}`) respondem `{"ok":true,"opid":"..."}` imediatamente e rodam **desacopladas**
  (sobrevivem à saída do chamador/WebUI). Faça poll do progresso delas, elas não estão concluídas quando
  a chamada retorna.
- `progress` e `cancel` recebem **o base64 da string opid crua**, não um objeto JSON.
- Um restore concluído pode trazer um `warn` não fatal junto de `ok:true`: `WARN_KEYSTORE_SECRETS`
  (alguma chave do KeyStore ou conta do app não pôde ser trazida de volta, o usuário pode precisar entrar
  de novo) ou `WARN_KEYSTORE_BACKEND_CHANGED` (o backend KeyStore/KeyMint mudou desde o backup, então
  esses segredos estão certamente perdidos). Exiba-o, não trate como falha.
  `WARN_ACCESS_NOT_RESTORED` significa que o app voltou, mas o Android recusou devolver o acesso dele às notificações ou à acessibilidade, então o usuário precisa ativá-lo de novo.
- Toda operação termina com um resultado. Uma cancelada termina com `done:true`, `ok:false` e
  `ERR_CANCELLED`, e uma cujo worker morreu (encerrado pelo sistema, por exemplo) termina com
  `ERR_WORKER_DIED`.

Um pequeno helper para o seu shell:

```sh
b64() { printf '%s' "$1" | base64 -w0; }
H=/data/adb/modules/vdbackup/scripts/helper.sh
sh "$H" backup "$(b64 '{"package":"com.example.app","mode":"full"}')"
```

Para dirigi-lo a partir de uma estação de trabalho, rode isso pelo seu canal root habitual até o dispositivo
(adb shell como root, ou um setup de SSH-para-root). O módulo entrega binários embarcados, então
uma vez instalado ele não precisa de **nenhuma internet** para backup/restauração local, apenas destinos
de nuvem (`rclone`/`restic`/ssh) falam com a rede.

## Verbos

| Verbo | Args (JSON) | Retorna |
|------|-------------|---------|
| `ping` | `{}` | `{ok,version,abi,crypto_ok}` (`crypto_ok` = as ferramentas de que a criptografia por frase secreta precisa estão presentes) |
| `overview` | `{user?}` | `{ok:true,apps,instances,path_backups,jobs,backups_size,free,total}` contagens (tamanhos em bytes): apps com backups, total de instâncias de backup, backups de caminho avulsos, jobs agendados, tamanho total dos backups, e o livre/total do sistema de arquivos dos backups. Não desacoplada, retorna imediatamente, usada pelo overview inicial da WebUI. |
| `config-get` | `{}` | o objeto de config cru, sem o invólucro `ok` (`{}` quando ainda não há nenhum salvo) |
| `config-set` | o objeto de config, ou só as chaves a alterar | `{ok,saved}` mescla na config salva, então as chaves que você omite são mantidas. As listas e os mapas por app `app_items`, `app_tags` e `app_note` são substituídos por inteiro, então envie-os completos: uma entrada que você omite é removida |
| `keygen` | `{}` | `{ok,created,public}` ou `{ok,exists,public}` cria o par de chaves `age` do dispositivo, que só sela a listagem no dispositivo dos backups criptografados. Os backups em si são criptografados com uma frase secreta, e o par de chaves é criado sozinho quando é necessário pela primeira vez |
| `list-apps` | `{user?}` | `{ok,source,apps:[{package,label,system,versionCode}]}`. Quando o helper de framework não está disponível (`source:"shell"`), cada entrada é só `{package,base}` |
| `installed-packages` | `{}` | `{ok,packages}` nomes dos pacotes instalados em qualquer usuário do Android, em uma única chamada rápida. Se alguma lista não puder ser lida, a chamada inteira falha |
| `icon` | `{package,user?,vc?}` | `{ok,package,icon}` (PNG base64, cacheado por package+`vc`) |
| `backup` | veja abaixo | `{ok,opid}` (desacoplada) |
| `restore` | veja abaixo | `{ok,opid}` (desacoplada) |
| `import` | `{from,ref,password,salt,user}` | `{ok,opid}` (desacoplada) |
| `import-scan` | `{from,path}` | `{ok,from,backups:[...]}` |
| `progress` | base64(opid) | o `progress-<opid>.json` ao vivo |
| `cancel` | base64(opid) | `{ok,cancelled}` |
| `list-ops` | `{}` | `{ok,ops:[...]}` (reatar após reconectar) |
| `icons` | `{user?,items:[{package,vc}]}` | `{ok,icons:{<package>:<b64>}}` o `icon` em lote, pacotes sem ícone ficam de fora |
| `list-backups` | `{package?,user?}` | `{ok,backups:[{ref,package,label,versionName,versionCode,created_at,mode,note,tags,pinned,encrypted,locked,items}]}` (`encrypted` = os metadados estão selados, `locked` = criptografado e este dispositivo não consegue ler nem o stub de listagem, por exemplo um backup de outro dispositivo, ele ainda restaura com a frase secreta). Uma entrada Mirror também traz `dest`. `keystore_secrets` e `keystore_backend` informam se o app guarda segredos no KeyStore e em qual backend |
| `backup-index` | `{user?}` | `{ok,index:{<package>:<versionCode>}}` um mapa rápido do versionCode mais recente por pacote para o selo e o filtro da aba Apps, sem o custo de um `list-backups` completo, um mirror (sem versionCode no nome do seu diretório) mapeia para `0`, que a UI trata como tendo backup, nunca como uma versão obsoleta |
| `note-set` | `{ref,note?,tags?}` | `{ok}` define ou limpa o nome personalizado de um backup (`note`) e as `tags` livres, armazenado em um arquivo acompanhante que viaja com o backup, pesquisável a partir de `list-backups`. O `ref` deve estar no armazenamento interno ou em um destino local configurado |
| `pin-set` | `{ref,pinned}` | `{ok,pinned}` fixa ou desafixa um backup para que a retenção (`prune`) nunca o apague, um marcador `.pinned` no diretório do backup que viaja com ele na exportação/importação, as mesmas regras de `ref` do `note-set` |
| `list-users` | `{}` | `{ok,users:[{id,name}]}` usuários Android do dispositivo (multiusuário). |
| `list-dirs` | `{path, files?}` | `{ok,path,parent,dirs:[...],files?:[...]}` subdiretórios de um caminho (o seletor de arquivos/pastas), passe `files:true` para também listar os arquivos, para entradas que selecionam um arquivo. |
| `make-dir` | `{path, name}` | `{ok,path}` cria uma subpasta em um caminho de armazenamento (a ação Nova pasta do seletor), confinada ao armazenamento, rejeita um nome que contenha uma barra. |
| `path-list` | `{user?}` | `{ok,backups:[{ref,source,created_at,encryption,compression,encrypted,locked}]}` backups avulsos de pasta/arquivo. |
| `provenance` | `{}` | manifesto de auditoria dos binários embarcados (`PROVENANCE.json`). |
| `backup-info` | `{ref,password?}` | `{ok,...}` todos os detalhes de um backup (versão, fonte de instalação, estado, data, modo, tamanho, itens, contagens de permissão, dispositivo, `keystore_secrets`, `keystore_backend`). Para um backup criptografado ele retorna `encrypted:true`, `unlocked:false` e apenas os campos de nível de stub. Passe a frase secreta como `password` para ler os detalhes selados sem restaurar (`unlocked:true`, ou `ERR_CRYPTO_PASS` quando está errada). `keystore_secrets` = o app guarda segredos atrás de uma chave Android KeyStore que nenhum backup consegue levar, `keystore_backend` = a assinatura do backend KeyStore/KeyMint no momento do backup |
| `keystore-info` | `{}` | `{ok,backend}` a assinatura do backend KeyStore/KeyMint ativo (ex.: `teesim:77+trickystore`, ou `stock`). Trocar o backend invalida toda chave cunhada sob o antigo, então apps com segredos baseados em KeyStore (logins) são deslogados, use isto para mostrar ao usuário do que esses segredos dependem. |
| `backup-icon` | `{ref}` | `{ok,icon}` PNG base64 do manifesto (funciona quando o app está desinstalado) |
| `backup-icons` | `{refs:[...]}` | `{ok,icons:{<ref>:<b64 or "">}}` `backup-icon` em lote, `""` = sem ícone, refs desconhecidas omitidas |
| `delete-backup` | `{ref,force?}` | `{ok,deleted}` (ref deve estar sob o diretório de backups). Recusa com `ERR_BASE_IN_USE` se houver backups diferenciais baseados nele, `force:true` apaga mesmo assim. |
| `prune` | `{package,user?,keep}` | `{ok,pruned:[...]}` mantém os N mais recentes de um pacote. Age somente no armazenamento interno: backups mantidos em outro destino local ou em um remoto nunca são podados. Backups fixados, e um Full de que um Differential ainda precisa, são sempre mantidos |
| `integrity-sweep` | `{user?}` | `{ok,opid}` (desacoplada) reverifica todos os backups Full e Differential de apps armazenados, e os especiais, de pasta, de /data/adb e do cofre KeyStore, no armazenamento interno e nos destinos locais. Um backup em texto claro tem seus archives re-hasheados contra os checksums registrados no momento da escrita, e seus APKs, que não têm checksum registrado, testados quanto a danos. Um criptografado (sem frase secreta) é verificado quanto a arquivos vazios, e quanto a archives de dados ausentes quando foi feito por este dispositivo. Mirrors não são cobertos. Somente leitura, sempre termina ok, o balanço cai em `sweep_result.json`, leia-o com `sweep-result` |
| `sweep-result` | `{}` | `{ok,result}` o balanço da última varredura de integridade (`{checked,ok,failed:[{package,backup,problem}]}`), ou `result:null` se nenhuma rodou |
| `log-read` | `{limit?}` | `{ok,entries:[...]}` log de auditoria, do mais recente para o mais antigo |
| `log-export` | `{user?}` | `{ok:true,path}` (caminho absoluto de um `.txt` gravado sob o diretório de backups) ou `{ok:false,code:"ERR_LOG_EXPORT"}`. Grava um cabeçalho de build/dispositivo, as últimas 200 entradas de atividade e os logs de operação e snapshots de progresso mais recentes em um único arquivo de texto visível ao usuário, para um relatório de bug. Nomes de apps, destinos e caminhos são ocultados. Não desacoplada, retorna imediatamente. |
| `log-clear` | `{}` | `{ok,cleared}` apaga o log de atividades (`audit.jsonl`), mantendo um único carimbo que registra a limpeza e quando, para que a limpeza em si seja auditável |
| `special-categories` | `{user?}` | `{ok,categories:[{id,available}]}` (messages/rcs/contacts/wifi/bluetooth/calendar/wallpaper/dns/system_settings, a última também marcada como `opt_in`) |
| `special-backup` | `{categories,compression?,encrypt_data?,password?,portable?,system_settings?,dest?,user?}` | `{ok,opid}` backup de todo o sistema (desacoplada). `dest` pode ser um destino local, como um cartão SD, um de nuvem é recusado com `ERR_DEST_INCOMPAT` e um volume removível que não está montado com `ERR_DEST_AUTH`. A categoria `system_settings` também precisa de `system_settings:true`, veja abaixo |
| `special-restore` | `{ref,confirm:true,categories?,password?,system_settings?,user?}` | `{ok,opid}` (precisa de reboot, `confirm` o protege). Restaura para o usuário do qual o backup foi feito, `user` só é usado quando o backup não registra um |
| `special-list` | `{user?,dest?}` | `{ok,backups:[{ref,created_at,categories,encrypted,locked}]}` o armazenamento interno, ou o destino local indicado em `dest` |
| `special-import` | `{ref,categories?,password?,user?}` | `{ok,opid}` (desacoplada) MESCLAGEM entre dispositivos dos sidecars `sms`/`calls`/`calendar` de um backup especial (interno ou em um destino local) nos providers atuais via `content insert`, aditiva, então pode duplicar linhas. Uma linha cujo texto traz uma quebra de linha, ou que o provider recusa, é pulada e contada. `contacts` traz só o registro de chamadas, os contatos em si e `rcs` não são suportados e são reportados como tal, o balanço por categoria cai em `import_result.json`, leia-o com `import-result` |
| `import-result` | `{}` | `{ok,result}` o balanço da última special-import entre dispositivos (`{imported:[{category,status,count,skipped}]}`, `status` é `imported`, `locked`, `unsupported` ou `no_calendar`), ou `result:null` se nenhuma rodou |
| `path-backup` | `{path,compression?,encrypt_data?,password?,dest?,user?}` | `{ok,opid}` faz backup de qualquer caminho absoluto como `tar.zst`+`manifest.json` sob `.paths/` (desacoplada). É criptografado quando `encrypt_data` é true ou um `password` é enviado |
| `path-restore` | `{ref,confirm:true,password?}` | `{ok,opid}` restaura um backup de caminho para seu local original (`confirm` o protege, desacoplada) |
| `adb-list` | `{path?}` | `{ok,path,entries:[{name,type,size,has_children}]}` um nível preguiçoso da árvore /data/adb (padrão `/data/adb`), para o seletor. |
| `adb-du` | `{path}` | `{ok,path,size}` tamanho recursivo em bytes de uma subárvore de /data/adb, sob demanda. |
| `adb-backup` | `{paths?,exclude?,compression?,encrypt_data?,password?,dest?}` | `{ok,opid}` faz backup de /data/adb, total (omita `paths`) ou as sub-paths escolhidas, com fidelidade SELinux/dono por arquivo, sob `.adb/` (desacoplada) |
| `adb-restore` | `{ref,paths?,confirm:true,password?}` | `{ok,opid}` restaura um backup de /data/adb POR CIMA da árvore viva, total ou sub-paths escolhidas, preservando o contexto de cada arquivo (nunca um chcon geral), `confirm` o protege (desacoplada) |
| `adb-backups` | `{}` | `{ok,backups:[{ref,created_at,mode,paths,encryption,encrypted,locked}]}` os backups do sistema de arquivos /data/adb. |
| `adb-index` | `{ref,password?}` | `{ok,lines:[...]}` a listagem de arquivos detalhada armazenada de um backup, para o seletor de árvore de restauração. Um backup criptografado sela também esta lista, então ela precisa do `password`. |
| `keystore-backup` | `{password}` | `{ok,opid}` tira um snapshot do KeyStore do dispositivo (`/data/misc/keystore`) + a cripto do backend KeyMint ativo como uma unidade, SEMPRE criptografado com frase secreta (material de chave bruto), sob `.keystore/` (desacoplada). Material de recuperação do dispositivo para que logins de app atrelados ao KeyStore sobrevivam a um wipe. |
| `keystore-restore` | `{ref,confirm:true,password}` | `{ok,opid}` restaura um cofre. Recusa com `ERR_KS_BACKEND_MISMATCH` se o backend mudou (as chaves não seriam descriptografadas), tira um snapshot do keystore atual para rollback e aplica a troca no PRÓXIMO reboot (post-fs-data, antes de o keystore2 abrir o db). Termina com `WARN_KS_REBOOT`. Com outro bloqueio de tela ou outra instalação, só as chaves dos apps instalados voltam, ao vivo, e termina com `WARN_KS_APPS`, ou com `ERR_KS_OTHER_LOCK` quando o cofre não sabe de qual app é cada chave. `confirm` o protege (desacoplada). |
| `keystore-backups` | `{}` | `{ok,backend,backups:[{ref,created_at,keystore_backend,sha256}]}` os backups de cofre locais + o backend em execução agora. |
| `keystore-safeguard` | `{}` | `{ok,saved\|skipped}` faz um snapshot proativo, local, somente-root, keep-last-N e sabidamente íntegro do keystore (+ cripto do backend), deduplicado por sha. Rodado no boot pelo `service.sh`, desativável via config `keystore_safeguard=false`, profundidade via `keystore_safeguard_keep` (padrão 3). |
| `keystore-safeguards` | `{}` | `{ok,backend,safeguards:[{ref,ts,backend,size}]}` as salvaguardas proativas (mais recentes primeiro). |
| `keystore-safeguard-restore` | `{ref,confirm:true}` | `{ok,opid}` restaura uma salvaguarda (mesmo portão de backend + rollback + aplicação-no-reboot que o `keystore-restore`). Termina com `WARN_KS_REBOOT` (desacoplada). |
| `keystore-app-check` | `{package,user?}` | `{ok,keystore}` pré-verificação somente leitura: se um app instalado mantém segredos baseados em KeyStore (um marcador `shared_prefs` ou uma chave `keystore2` para seu uid), para que o diálogo de backup possa avisar antes do backup, não apenas nos detalhes do backup depois. |
| `sysmount-status` | `{}` | `{ok,nomount,nm,ksu,live_capable,metamodule}` (`metamodule` = o metamódulo de montagem ativo, vazio quando nenhum foi encontrado) |
| `sysmount-add` / `sysmount-del` / `sysmount-list` | `{package,priv?,force?}` | monta um app instalado como app de sistema (sub-módulo systemless, ao vivo via NoMount, senão no próximo boot), `priv:true` o serve a partir de `/system/priv-app` e escreve sua allowlist de privapp-permissions automaticamente. `sysmount-add` retorna `{ok,package,location,live,reboot_needed,install_source,install_source_opid,privapp_perms,hide_hint}` e também limpa a fonte de instalação registrada do app. Retorna `ERR_SYSMOUNT_BUSY` enquanto outra mudança de montagem está em andamento, e `ERR_ALREADY_MOUNTED` (com `by` e `sub`) quando o pacote já está montado no contêiner compartilhado, passe `force:true` para substituí-lo. `sysmount-del` remove uma montagem e, quando era a última, autodestrói o contêiner de montagem vazio (`container_removed:true`) (`sysmount-list`: `{ok,mounts:[{package,sub}]}`) |
| `sysmount-verify` | `{package?}` | `{ok,verifies:[{package,sub,ctx_ok,mounted_system,reboot_pending,healthy}]}` saúde de cada mount (todos, ou um): `ctx_ok` é o rótulo SELinux `system_file` de que o PMS precisa, `mounted_system` é se o PMS já o serve a partir de `/system`, `reboot_pending` é se está aguardando um reboot. A fonte de instalação (tell) é verificada por `install-source-status` |
| `sysmount-gc` | `{}` | `{ok,container_removed}` autorreparo: remove o contêiner de mounts se não restar nenhum mount (p. ex. o usuário apagou os apps montados à mão). Roda no boot e pode ser chamado pela UI |
| `hma-status` | `{packages:[...]}` | `{ok,hma_installed,config,results:[{package,hidden}]}` somente leitura: os pacotes informados estão configurados para serem escondidos no HMA-OSS? Um pacote é `hidden` se estiver no `appList` de um template de blacklist ou em qualquer `extraAppList` por-alvo da configuração ao vivo. Nunca altera o HMA-OSS (esconder continua sendo tarefa do usuário), usado para verificar e lembrar, não para agir |
| `sysmount-migrate` | `{}` | `{ok,migrated}` uma única vez, idempotente: move os mounts do antigo módulo por-ferramenta para o módulo de frota compartilhado `vdsysmount` (ambos os módulos VD montam aqui). As transições NoMount acontecem ao vivo, um metamódulo de overlay assume no próximo reboot (o módulo antigo é marcado para remoção). Roda no boot |
| `sysmount-apk` | `{apk,splits?,priv?,package?,force?}` | monta um arquivo APK sideload diretamente como app de sistema sem instalá-lo antes (`splits` é um array de caminhos de split-APK montados junto do base, `force:true` substitui um mount existente, senão retorna `ERR_ALREADY_MOUNTED` com `by` e `sub`) (sem pm-install, sem entrada em /data), um mount novo não registra fonte de instalação, então parece nativo, `priv:true` o serve a partir de `/system/priv-app` mas NÃO gera automaticamente uma allowlist de privapp-permissions (o pacote não é instalado antes), a pasta do mount é nomeada por `package` quando fornecido, senão pelo basename do APK. Retorna `{ok,folder,location,live,reboot_needed,privapp_autogen,hide_hint}`, `hide_hint` pede à UI para sugerir esconder o novo app de sistema com HMA-OSS e seu caminho de mount com SUSFS |
| `install-source-status` | `{package}` | `{ok,installer,initiating,originating,package_source,system,system_mounted,is_tell}` a fonte de instalação ao vivo de um app e se ele é um tell (um app de sistema ainda carregando um instalador de loja), somente leitura, igual para todos os usuários |
| `install-source` | `{package,mode:"clear"\|"store",installer?}` | `{ok,opid}` define ou limpa a fonte de instalação registrada de um app instalado (desacoplada). `clear` faz com que pareça um app de sistema, `store` define o instalador e o pacote iniciador como a Play Store. O banco de pacotes passa por backup primeiro, aplica-se após um reboot |
| `verifier-health` | `{}` | `{ok,package_verifier_enable,user_consent,adb_installs,is_tell}` relatório somente leitura das configurações do verificador de instalação, `is_tell` é true quando o knob legado `package_verifier_enable` está presente e não é `1` (um tell de fidelidade que um build mais antigo pode deixar), limpável ao estado ausente de fábrica |
| `verifier-clean` | `{}` | `{ok,cleaned}` acionado só pelo usuário (nunca automático): apaga a configuração legada residual `package_verifier_enable` para que ela volte ao ausente de fábrica, os knobs modernos ficam intocados |
| `companion-status` / `companion-install` | `{}` | status do companheiro do Google Drive `{ok,installed,bundled,versionCode}` / instalação sob demanda `{ok,installed,hma}` |
| `telegram-check` | `{}` | `{ok,is_auth}` status da sessão Telegram, mais a conta e o canal depois do login. `is_auth:true` significa logado, `ok:true` sozinho não |
| `telegram-send-code` / `telegram-sign-in` | `{phone}` / `{phone,code,password?}` | login no Telegram, `sign-in` retorna `2FA_REQUIRED` se a conta tem 2FA e falta `password` |
| `telegram-logout` | `{}` | `{ok,loggedout}`, encerra a sessão Telegram |
| `telegram-list` | `{}` | `{ok,backups:[{message_id,name,size,date}]}`, backups armazenados no canal Telegram (os nomes são `<pkg>__<ts>_<vc>.vdb.tar`) |
| `telegram-pull` | `{message_id,name,user?}` | `{ok,opid}` baixa um backup do Telegram para o armazenamento local (desacoplada), depois ele restaura pelo fluxo normal de `restore` |
| `telegram-delete` | `{message_id}` | `{ok,deleted:[...]}` apaga um backup do canal Telegram pelo `message_id` (lote: separado por vírgula) |
| `rclone-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,rref,package,tsvc,kind?,name?}]}`, backups Full armazenados somente no remoto em um destino rclone (`dest` é o id do destino, `rref` é `<pkg>/<ts_vc>`). Um Mirror ali vem com `mode:"mirror"`, o seu `user` e o pacote como `rref`. Um destino ainda sem backups retorna uma lista vazia, um que falha retorna `ERR_DEST_UNREACH`, `ERR_DEST_TIMEOUT`, `ERR_DEST_AUTH` (login recusado), `ERR_DEST_DENIED` ou `ERR_DEST_PATH`. `timeout` é em segundos (padrão 30) |
| `rclone-pull` | `{dest,rref,user?}` | `{ok,opid}` baixa um backup rclone armazenado somente no remoto para o armazenamento local (desacoplada), depois ele restaura pelo fluxo normal de `restore` |
| `rclone-delete` | `{dest,rref}` | `{ok,deleted}` apaga um backup de um remoto rclone, `rref` deve ser exatamente `<pkg>/<ts_vc>`. Para apagar um Mirror, envie `{dest,rref:"<pkg>",mode:"mirror",user?}` |
| `snapshot-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,snapshot,sid,package,tsvc,host,user,size}]}` snapshots restic que esta ferramenta fez num destino restic (`dest` é o id do destino, `snapshot` é o short id do restic, `package` vem da tag por pacote do snapshot). A WebUI mescla estes com as listas do rclone e do Drive |
| `gdrive-list` | `{dest}` | `{ok,dest,backups:[{dest,rref,package,tsvc,folder}]}` backups Full armazenados num destino Google Drive (via o app companheiro), `rref` é `<pkg>/<ts_vc>` e `folder` é o id da pasta do Drive que `gdrive-pull`/`gdrive-delete` recebem, ou `{ok:false,code:"ERR_DRIVE"}` |
| `gdrive-pull` | `{dest,rref,folder,user?}` | `{ok,opid}` (desacoplada) baixa um backup somente-remoto do Drive para o armazenamento local (`rref` é `<pkg>/<ts_vc>`, `folder` é o id da pasta do Drive de `gdrive-list`), depois restaura pelo fluxo normal de `restore` |
| `gdrive-delete` | `{dest,folder}` | `{ok,deleted}` apaga um backup de um destino Google Drive pelo id de `folder` do Drive |
| `dests-list` / `dest-add` / `dest-test` / `dest-del` | `{}` / `{id,type,...}` / `{id,timeout?}` / `{id,force?}` | gerenciamento de destinos. `type` é `local` (`path`), `rclone` (`remote`, `path?`), `restic` (`repo`, `password`), `gdrive` (`path?`) ou `telegram` (`path?` = nome ou id do canal). `dests-list` retorna `{ok,dests:[...]}`, `dest-add` retorna `{ok,saved,removable}` (`removable:true` = um cartão SD ou unidade USB sem criptografia), `dest-test` retorna `{ok,reachable}`, e `dest-del` recusa um destino local que ainda guarda backups de apps com `ERR_DEST_HAS_BACKUPS`, a menos que `force:true` |
| `remote-add` / `remote-list` / `remote-del` | `{name,backend,params:{...}}` | gerenciamento de remotos rclone (cria a entrada `rclone.conf` para a qual um dest `type:"rclone"` aponta), `backend` pode ser qualquer backend rclone, sem lista de permissões (`{ok,name,backend}` / `{ok,remotes:[{name,type}]}` / `{ok,deleted}`) |
| `remote-authorize` | `{backend,client_id?,client_secret?}` | `{ok:true,url}` (o motor já abriu o navegador do telefone nessa URL de consentimento via uma intent VIEW do Android) ou `{ok:false,code:"ERR_AUTHORIZE"}`. Roda `rclone authorize <backend>` num servidor de callback local (`127.0.0.1:53682`) para OAuth no dispositivo. |
| `remote-authorize-poll` | `{}` | `{ok:true,done:false,url}` enquanto aguarda, `{ok:true,done:true,token}` quando o usuário consente (o `token` a passar para `remote-add`), ou `{ok:false,code:"ERR_AUTHORIZE"}`. |
| `remote-authorize-cancel` | `{}` | `{ok:true,cancelled:true}`, interrompe uma autorização pendente. |
| `cloud-status` | `{}` | `{ok,rclone,restic,fetchable,size}` (se os binários `rclone`/`restic` estão presentes, se esta edição `lite` consegue buscá-los, tamanho do download em bytes) |
| `cloud-fetch` | `{}` | `{ok,opid}` (desacoplada) baixa+verifica+instala o addon `rclone`/`restic` numa edição `lite` |
| `schedule-set` / `schedule-list` / `schedule-delete` | veja abaixo | jobs agendados (um backup ou uma restauração, alvo de um app, um conjunto, ou todos os apps) (`{ok,job}` / `{ok,jobs:[...]}` / `{ok,deleted}`) |
| `scheduler-tick` | `{}` | `{ok,now,checked,ran,auto}` roda jobs vencidos + aplica retenção + o observador de auto-backup (o heartbeat de boot chama isto). Retorna `{ok,skipped:"ce_locked"}` antes do primeiro desbloqueio |
| `update-check` | `{timeout?}` | `{ok,current_version,current_code,latest_version,latest_code,update_available,zipUrl,changelog,notes}` (não desacoplada, retorna imediatamente, `ERR_UPDATE_CHECK` em caso de falha, veja abaixo) |
| `backup-batch` | `{packages:[...], ...backup args}` | `{ok,opid}` (detached) faz backup de vários apps numa op desacoplada, o progresso traz `n`/`of`. Uma falha por app não interrompe o lote. |
| `restore-batch` | `{refs:[...],batch_password?,ssaid_pkgs?, ...restore args}` | `{ok,opid}` (desacoplada) restaura vários backups numa única op desacoplada, o progresso traz `n`/`of`. Uma falha por app não interrompe o lote. `batch_password` é tentado nos apps cuja frase secreta salva não funciona, `ssaid_pkgs` lista os únicos apps cujo SSAID é restaurado. |
| `list-volumes` | `{}` | `{ok,volumes:[{path,removable,id?}]}` volumes de armazenamento para o seletor de pastas: interno mais SD/USB removível. |
| `config-export` | `{password,dest?}` | `{ok,opid}` (desacoplada) exporta config, jobs, destinos, credenciais e chaves para um único arquivo criptografado com frase secreta, sob `.export/` no diretório de backups, ou no destino local indicado em `dest` (um de nuvem é recusado). O login do Telegram não é incluído. |
| `config-import` | `{ref,password}` | `{ok,opid}` (desacoplada) mescla um arquivo de config exportado de volta neste dispositivo. Entradas com o mesmo nome são substituídas pelas importadas, todo o resto é mantido. A chave de criptografia deste dispositivo permanece, e a importada é somada a ela. |
| `config-exports` | `{dest?}` | `{ok,exports:[{ref,name,size}]}` lista os arquivos de config criptografados disponíveis para importar. |
| `wipe-credentials` | `{}` | `{ok,wiped}` remove todos os logins salvos: senhas de destinos, frases secretas padrão, os remotos rclone, a sessão do Telegram e a chave de criptografia do dispositivo. Destinos, jobs e backups permanecem. |
| `reset-data` | `{config?,backups?}` | `{ok,reset}` recomeça do zero, e não pode ser desfeito (a WebUI pede uma confirmação explícita). Apaga apenas o estado, as credenciais e as pastas de backup locais do próprio módulo. Nunca toca no que está guardado em um remoto de nuvem. `backups:true` apaga as pastas de backup locais. `config:true` apaga a config, os destinos, os jobs, as chaves e as credenciais deste módulo, incluindo os logins do rclone e a sessão do Telegram armazenados neste dispositivo. `reset` informa o que foi limpo |
| `pass-set-global` | `{password}` | `{ok,set}` armazena (ou, com um `password` vazio, limpa) a frase secreta padrão global de backup, somente-root e somente-escrita, o valor nunca é retornado, `set` diz se há uma armazenada agora |
| `pass-set-app` | `{package,password}` | `{ok,set}` armazena ou limpa uma frase secreta padrão por app (um `password` vazio limpa), usada para aquele pacote quando nenhuma frase secreta explícita é dada |
| `pass-status` | `{package?}` | `{ok,global,app}` se uma frase secreta padrão global está armazenada e, quando `package` é dado, se aquele app tem a sua própria, apenas booleanos, nunca a frase secreta em si |
| `log-prune` | `{}` | `{ok,pruned}` poda logs de ops há muito concluídas, limita a trilha de auditoria e remove ícones obsoletos (o serviço de boot chama isto). |
| `sanitize` | `{}` | `{ok,sanitized}` reafirma a visibilidade (0755) das pastas de backup em todos os usuários do Android, para que um gerenciador de arquivos consiga abrir pastas que uma cópia root crua ou um backup anterior ao v1.03.2 deixaram acessíveis apenas ao dono, e mantém as pastas fora das galerias. |
| `boot-sweep` | `{}` | `{ok,reaped}` limpa restos de um backup que foi interrompido ou morto à força (o serviço de boot chama isto), um backup que falha ou é cancelado já é limpo pelo seu próprio worker. |
| `sysrestore-sweep` / `keystore-vault-apply` | nenhum | hooks de boot, não feitos para serem chamados por um agente: o primeiro aplica os dados de uma restauração-como-sistema pendente, o segundo coloca no lugar um cofre KeyStore armado por `keystore-restore` |

> Os mounts de app de sistema ficam no módulo de frota compartilhado `/data/adb/modules/vdsysmount` (um módulo de payload neutro semeado de forma byte-idêntica pelo primeiro módulo VD que montar). A procedência de cada mount é mantida sob `vdsysmount/.vdmeta/<sub>/<pkg>` (fora da árvore `system/` sobreposta), e o módulo se autodestrói assim que não resta nenhum mount, de qualquer uma das ferramentas.

### Campos de `progress`

Fazer poll de `progress` retorna o `progress-<opid>.json` ao vivo da operação. Estes são os
**campos base** (`item` é descartado quando a operação termina):

| Campo | Tipo | Significado |
|-------|------|-------------|
| `opid` | string | o id da operação |
| `percent` | int | 0-100 de conclusão |
| `phase` | string | o label da fase atual |
| `item` | string | o tipo de item sendo processado no momento |
| `done` | bool | true numa escrita terminal (finish / dry-run / restore-test) |

Uma escrita terminal acrescenta `ok` (bool), `code` (`ERR_NONE` em caso de sucesso) e às vezes `warn`.

Uma operação em andamento também pode carregar estes campos ao vivo **opcionais**. Eles ficam
ausentes ou vazios quando desconhecidos, e são **omitidos nas escritas terminais** (um lote concluído
mantém `n` e `of`):

| Campo | Tipo | Significado |
|-------|------|-------------|
| `rate` | string | velocidade de transferência, ex. `"4.2 MiB/s"` (vazio = desconhecido) |
| `eta` | string | tempo restante estimado, ex. `"1m12s"` (vazio = desconhecido) |
| `n` | int | índice do item atual (0 = desconhecido) |
| `of` | int | total de itens (0 = desconhecido) |
| `cur` | string | nome do item atual (vazio = nenhum) |

Transferências rclone preenchem `rate`/`eta` (o percent vem do rclone), backups Full locais
preenchem `n`/`of`/`cur`, e um lote preenche `eta` com a sua própria estimativa. Os labels de fase incluem a fase de selo de checksum **`verified`** e,
para transferências de nuvem, **`transfer`** e **`mirror <item>`**.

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
  "password": "...",              // necessária quando encrypt_data ou encrypt_apk é true,
                                  // a menos que haja uma frase secreta padrão salva
  "dest": "local",                // local | <destination id>
  "verify": true,                 // refaz o hash de cada archive contra o manifesto (ligado por padrão no Full)
  "dry_run": false,               // true = informa um plano de tamanhos, não grava nada
  "ssaid": false,                 // OPT-IN, veja abaixo
  "netpolicy": false,             // OPT-IN, a política de rede por app
  "manual": false                 // true = um único backup interativo, mantém exatamente estes itens,
                                  // omitido/false deixa config.app_items (um mapa de itens por app)
                                  // substituir o conjunto em execuções em massa, automáticas e agendadas
}
```

Pedir criptografia sem uma frase secreta, e sem uma padrão salva, falha com
`ERR_CRYPTO_PASS`. Nada é gravado em texto claro: um modo que não pode ser
criptografado recusa a operação, com `ERR_MIRROR_ENC` ou `ERR_DIFF_ENC`.

`restore`/`import` recebem `{ref}` (um dir de backup / ref de scan). `restore` também aceita:
`"items"` (um subconjunto dos tipos de item do backup a restaurar, omita para todos, uma lista
vazia é recusada com `ERR_RESTORE`), `"test": true` (extrai para um dir temporário e verifica, sem tocar
no app instalado), `"password"` para um backup criptografado, `"ssaid"` e `"netpolicy"` (ambos opt-in), e as
opções de fonte de instalação `"spoof_installer"` (padrão vindo da config, define o instalador como a
Play Store no momento da instalação) e `"deep_spoof": true` (opt-in avançado, também faz spoof do
pacote iniciador e da fonte do pacote editando o banco de pacotes, aplica-se após um
reboot), `"as_system": true` (monta o(s) APK(s) do backup como um app de sistema em vez de instalá-los, então o app vira um app de sistema no próximo reboot, quando um hook de boot aplica os dados do backup como uma restauração somente-dados, com os dados criptografados não adiados mas restaurados à mão após o reboot) e `"data_only": true` (restaura apenas os dados em um app já presente, usado por esse hook de boot). `sysrestore-sweep` é esse próprio hook de boot (executado a partir do service.sh no boot, aplicando cada restauração-como-sistema pendente assim que o app tem um uid). `import` recebe `"from": "neo" | "databackup"` e, para um backup Neo criptografado,
`"password"`.

Um snapshot ou um mirror é restaurado por destino e pacote, sem `ref`: envie
`{"mode":"snapshot","dest":"<id>","package":"com.example.app","snapshot":"<id>"}` (omita
`snapshot` para o mais recente daquele pacote) ou
`{"mode":"mirror","dest":"<id>","package":"com.example.app"}`, mais `"user"` quando não é o
dono. Um mirror também respeita `"items"`.
Em um destino compartilhado, cada usuário do Android tem o próprio Mirror do app.
`"test": true` é para um backup com `ref`, um snapshot ou um mirror o recusa com `ERR_INVALID_ARGS`.
Uma restauração confere tudo antes da primeira mudança: sem espaço ela falha com `ERR_RESTORE_SPACE`, sem nenhum
dos `items` pedidos no backup ela falha com `ERR_NO_ITEMS`, e nos dois casos o app fica intocado.

### Args de `schedule-set`

Um job de agendamento escolhe **um** alvo e uma **ação**:

```json
{
  "id": "nightly-games",
  "action": "backup",             // "backup" (padrão) | "restore"
  "package": "com.example.app",   // um app   (OU)
  "packages": ["com.a","com.b"],  // um conjunto de apps   (OU)
  "all": true,                    // todos os apps instalados pelo usuário, menos a lista de apps excluídos
  "user": 0,                      // um usuário Android para backup (padrão 0, o dono)
  "users": "all",                 // OU vários usuários: "all" (todo usuário presente na execução) | [0, 10]
  "cron": "daily",                // hourly | daily | weekly
  "at": "02:30",                  // HH:MM
  "mode": "full",
  "dest": "local",
  "keep": 5,
  "items": ["apk","data"],
  "require_wifi": false,          // gate: só roda no Wi-Fi
  "require_charging": false,      // gate: só roda enquanto carregando
  "min_battery": 0,               // gate: só roda com bateria >= este % (0-100)
  "days": [1,2,3,4,5]             // gate: só roda nestes dias da semana (0=domingo)
}
```

Dê exatamente **um** de `package`, `packages` ou `all` para o alvo. Um job `backup`
mantém os habituais `mode`/`dest`/`keep`/`items` (omita `items` para tudo). Um app com um conjunto
próprio no mapa de config `app_items` usa esse conjunto. `keep` poda só o armazenamento interno, então
cópias que vivem apenas em outro destino local ou em um remoto não são podadas. Um job `restore`
(`action: "restore"`) restaura o backup **mais recente** de cada app-alvo (ou um
`ref` explícito) e **sobrescreve os dados atuais do app a cada execução**: é deliberado e opt-in, então
defina isto só a um pedido direto do usuário.

"Mais recente" é procurado no armazenamento interno e nos destinos locais configurados, e só entre os
backups feitos do usuário a quem o job se destina. Com a criptografia ligada, um job `mirror` é recusado com
`ERR_MIRROR_ENC`, a menos que traga `encrypt_data: false` e `encrypt_apk: false`, porque um Espelho são
arquivos sem criptografia. O `schedule-list` marca com `blocked` um job salvo que seria recusado.

Direcione os usuários com `user` (um único id de usuário Android, padrão 0, o dono) ou `users`: um array
de ids, ou a string `"all"` para cobrir todo usuário presente no momento da execução, de modo que um
perfil de trabalho adicionado depois ainda seja incluído no backup. O job roda um backup por usuário. Não
forneça nenhum dos dois campos e ele usa o dono (usuário 0).

### Gating do agendador

Um job agendado pode carregar **condições de gate opcionais**. Quando o gate de um job vencido
não é atendido, ele é **pulado e tentado de novo no próximo tick, sem avançar seu agendamento**
(seu `last_run` não é carimbado, então ele dispara assim que a condição se cumpre):

| Campo | Tipo | Gate |
|-------|------|------|
| `require_wifi` | bool | só roda enquanto no Wi-Fi |
| `require_charging` | bool | só roda enquanto carregando |
| `min_battery` | int (0-100) | só roda com a bateria neste nível ou acima |
| `days` | array de int (0-6, 0=domingo) | só roda nestes dias da semana |

Uma checagem mínima de **segurança térmica** é sempre aplicada além destas: uma op agendada é
pulada enquanto o dispositivo está criticamente quente. Todo skip de gate é escrito na trilha de
auditoria como `op:"scheduler-gated"` com um `reason` de `wifi` / `charging` / `battery` / `days`
/ `thermal`.

### Confiabilidade do lote

Um lote (`backup-batch` com `packages`, `restore-batch` com `refs`) roda cada app no seu próprio subshell, para que um app não possa quebrar os demais:

- **`batch_app_timeout`** (config, segundos, padrão `1800`, `0` desativa): se um app demorar mais que isso, sua árvore de processos é encerrada, ele é registrado como `ERR_TIMEOUT`, e o lote continua, para que um app travado nunca congele a execução inteira.
- **Resultado parcial**: a escrita final traz `ok`, `n` de `of`, um balanço `fails` `{code:count}` (ex.: `{"ERR_NO_SPACE":24}`), `failed` (`[{pkg,code}]`, quais apps falharam e por quê), `skipped` (quantos foram deixados de fora de propósito, como o gerenciador de root) e `free` (bytes livres no sistema de arquivos dos backups). Um lote parcial é `ERR_BATCH_PARTIAL`, nunca um erro cego.
- **Uma nova tentativa**: um app que falha por um motivo passageiro (uma gravação incompleta, uma transferência interrompida) é tentado mais uma vez antes de contar como falho.
- **Ritmo térmico** (config `thermal_throttle`, ligado por padrão): entre os apps o worker pausa para esfriar quando o aparelho está quente, emitindo uma fase de progresso `cooling`, para que uma execução longa não superaqueça o aparelho.
- **Estimativa de espaço antes da execução** (config `space_preflight`, ligado por padrão): antes de um lote para um destino local, os dados não comprimidos dos apps selecionados são somados, se já excederem o espaço livre do destino, o lote para de antemão com `ERR_NO_SPACE` (mais um campo `need`) em vez de encher o disco pela metade. Ignorado para destinos remotos de streaming.

### Pastas, nuvens e edição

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

`path-backup` com `paths` faz um backup por pasta, e `keep` poda os mais antigos de cada uma.
Um agendamento com `kind` `files` ou `adb` não leva app, e `files` recusa `/data/adb` com
`ERR_JOB_PATH`. `restore-batch` com `cloud` baixa cada item, restaura e remove a cópia baixada.
As listas da nuvem mostram backups de pastas e de `/data/adb` com `kind` `path` ou `adb` e
`package` vazio. `snapshot-delete` recebe o `sid` completo de `snapshot-list`, e avisa com
`WARN_SNAPSHOT_SPACE` quando o espaço não pôde ser liberado. `remote-info` nunca devolve
senhas, e `edit` muda só os parâmetros que você enviar.

Com a chave de config `cloud_keep=true`, o `keep` também apaga as cópias mais antigas na nuvem ou no
repositório de Snapshots. Ele conta só o que este dispositivo enviou, e termina com `WARN_CLOUD_KEEP`
quando algo não pôde ser apagado.

### Args de `remote-add`

Um destino de nuvem é um dest `type:"rclone"` que nomeia um remoto `rclone`, crie
esse remoto primeiro com `remote-add`. O `backend` pode ser **qualquer backend rclone**: não há
lista de permissões. O `remote-add` aceita qualquer nome de backend (`dropbox`, `onedrive`,
`box`, `pcloud`, `mega`, `b2`, `s3`, `sftp`, `smb`, `webdav`, `ftp`, `drive` e os ~70 outros que
o rclone suporta), e os `params` são repassados diretamente para a config do `rclone` como pares
`key=value`. Campos de senha são guardados obscurecidos, nunca em claro. Backends comuns e seus
`params`:

```
sftp   : host, port, user, pass           smb  : host, port, user, pass
ftp    : host, port, user, pass           webdav: url, vendor, user, pass
s3     : provider, access_key_id, secret_access_key, endpoint, region
drive  : token, scope                     (token = output of `rclone authorize "drive"`)
```

**OAuth no dispositivo (sem PC).** Backends que precisam de login no navegador (Google Drive,
Dropbox, OneDrive, Box, pCloud) não exigem um computador nem um token colado manualmente. Chame
`remote-authorize` com `{backend}`: o motor roda `rclone authorize <backend>` contra um servidor
de callback local (`127.0.0.1:53682`) e abre o próprio navegador do telefone na página de
consentimento do provedor via uma intent VIEW do Android, retornando `{ok:true,url}` (ou
`{ok:false,code:"ERR_AUTHORIZE"}`). Faça poll de `remote-authorize-poll` (`{}`): retorna
`{ok:true,done:false,url}` enquanto aguarda e `{ok:true,done:true,token}` quando o usuário aprova.
Passe esse `token` para `remote-add`. `remote-authorize-cancel` (`{}`) interrompe uma
autorização pendente (`{ok:true,cancelled:true}`). Colar manualmente o output de
`rclone authorize "<backend>"` de qualquer computador ainda é suportado como fallback.

O Google Drive tem dois caminhos: este remoto `drive` ou o app companheiro opcional. O rclone está encerrando o
cliente OAuth compartilhado, então use o do próprio usuário: passe `client_id` e `client_secret` ao
`remote-authorize`, e os mesmos dois nos `params` do `remote-add` junto com o token. Um token só funciona com o
cliente que o pediu. Ambos terminam como destinos comuns.

### Política de rede

O campo de config `network_policy` controla qual conexão as transferências de nuvem podem usar:
`any` (padrão), `wifi`, `mobile`, ou `off` (nenhuma transferência de nuvem). Defina-o com `config-set`. Quando for `wifi` ou
`mobile`, toda transferência de nuvem (upload Full `rclone`/Drive, sync Mirror, backup/restauração
de snapshot `restic` remoto, restauração Mirror) checa o transporte ativo primeiro e
aborta com `ERR_NET_POLICY` se não casar, tanto para jobs manuais quanto agendados. Com
`off`, todas são abortadas com esse código.
Destinos locais nunca são gateados.

### Integridade e cota de nuvem

- **Selo de checksum (rclone, modo Full).** Após uma cópia bem-sucedida para um remoto `rclone`, com
  `verify` ligado, o engine roda uma checagem
  de checksum remota (`rclone check`), uma divergência falha a op com `ERR_VERIFY`. Backends que
  não compartilham nenhum hash em comum com o lado local são pulados (não é uma falha).
- **Checagem de cota (nuvem, modo Full).** Antes de um upload em modo Full para um remoto
  `rclone`, o engine consulta o espaço livre do remoto (`rclone about --json`) e recusa com
  `ERR_QUOTA` se o backup não couber. Remotos que não reportam informação de cota são pulados. O
  modo Mirror é um delta sync e está isento.

### Binários de nuvem (edição `lite`)

Uma edição `full` entrega todos os binários embarcados e nunca precisa de rede. A edição `lite`
omite os dois maiores, `rclone` e `restic`, e os busca sob demanda na primeira vez que você roda
uma ação de nuvem ou snapshot. `cloud-status` informa se eles já estão presentes, se esta edição
consegue buscá-los, e o tamanho do download em bytes. `cloud-fetch` roda **desacoplada** (faça poll
de `progress` com o `opid` dela): baixa o addon `rclone`+`restic` por arquitetura, verifica-o
contra o SHA-256 embutido no módulo, e o instala no cache de runtime. Suas fases de progresso são
`downloading`, `verifying` e `installing`, o código final é `ERR_NONE` em caso de sucesso, ou
`ERR_FETCH` (download falhou) / `ERR_FETCH_VERIFY` (checksum não bate, descartado) em caso de
falha. Numa edição `full` ela é desnecessária. Um `backup`/`restore` para um destino de nuvem ou
snapshot numa edição `lite`, antes de os binários estarem presentes, falha com
`ERR_CLOUD_FETCHABLE`, o cliente deve oferecer rodar `cloud-fetch`, e então tentar de novo.

### Categorias de backup especial

`special-categories` informa quais categorias de todo o sistema um dispositivo tem,
`special-backup` captura as que você passa em `categories` e `special-restore` as reaplica.
As categorias são:

| Categoria | O que é | Semântica de restauração |
|-----------|---------|--------------------------|
| `messages` | SMS/MMS | substituição no provider (apaga + extrai) |
| `rcs` | chat RCS (Google Messages, `bugle_db`), também exportado de forma portátil para `rcs.json` | substituição de dados do app (apaga + extrai), mesmo aparelho |
| `contacts` | contatos e registro de chamadas | substituição no provider (apaga + extrai) |
| `wifi` | redes Wi-Fi salvas | substituição no provider (apaga + extrai) |
| `bluetooth` | pareamentos Bluetooth | substituição no provider (apaga + extrai) |
| `calendar` | o provider de calendário (`com.android.providers.calendar`, app + dados), também exportado de forma portátil para `calendar.json` | substituição no provider (apaga + extrai) |
| `wallpaper` | papel de parede da tela inicial e de bloqueio mais `wallpaper_info.xml`, guardado cru (binário) | arquivos substituídos |
| `dns` | o modo e o especificador de DNS privado, lidos das settings | `settings put` idempotente |
| `system_settings` | o dump completo das settings system/global/secure | **opt-in**, `settings put` idempotente, sobrescreve as configurações do dispositivo |

**`system_settings` é estritamente opt-in e destrutivo na restauração.** Como o `ssaid`, ele
sobrescreve as configurações de todo o dispositivo quando é restaurado, então é protegido por
consentimento explícito do usuário e escrito na trilha de auditoria. Listar a categoria
não basta: a chamada também precisa levar `"system_settings": true`, no backup e na restauração, ou ela é
pulada. Nunca a selecione por padrão, só a um pedido direto e deliberado do usuário.
O que pertence ao próprio aparelho nunca é gravado: seus identificadores, a depuração USB, o verificador de apps e o estado da configuração inicial.

### Backup de caminho avulso

`path-backup` / `path-restore` fazem backup e restauram **qualquer caminho absoluto**: uma
pasta ou um único arquivo, no armazenamento compartilhado ou sob `/data`, fora do modelo
por-app. O archive é escrito como `tar.zst` mais um `manifest.json` no formato próprio do
VDBackup (selado com SHA-256, com um kit RECOVERY quando criptografado) sob `.paths/` no
diretório de backups.

```json
// path-backup
{ "path": "/sdcard/DCIM/Camera", "compression": "zstd:10",
  "encrypt_data": true, "password": "..." }
// path-restore
{ "ref": "<.paths ref>", "confirm": true, "password": "..." }
```

- O caminho de origem deve ser **absoluto** e estar sob uma das roots permitidas:
  `/storage/emulated`, `/data/media`, `/sdcard`, `/data`, ou um cartão SD ou unidade USB montados
  (`/storage/<id>`, `/mnt/media_rw/<id>`). Um caminho que não existe falha com
  `ERR_NO_PATH`, um caminho fora das roots permitidas, ou um que contenha `..`, falha com
  `ERR_BAD_PATH`.
- `path-restore` escreve de volta no local original, então é destrutivo e exige
  `"confirm": true`, um portão de alto atrito, como o `special-restore`. Um `ref` que não é um
  backup de caminho válido falha com `ERR_BAD_REF`.
- A **criptografia** fica ligada quando `encrypt_data` é true, na chamada ou na config, ou quando a chamada só
  envia um `password`. A frase secreta é o `password`, ou a padrão salva. Sem nenhuma das duas disponível, o
  backup falha com `ERR_CRYPTO_PASS`, ele nunca é gravado em texto claro.
- Ambos rodam **desacoplados**, faça poll de `progress` com o `opid` retornado.

### Backup do sistema de arquivos /data/adb

`adb-backup` / `adb-restore` fazem backup e restauram o ambiente root sob /data/adb (módulos,
seus dados e configs), conduzidos por um seletor de árvore preguiçoso (`adb-list` um nível de cada
vez, `adb-du` para o tamanho de uma pasta sob demanda).

- Total ou seletivo nas duas pontas: omita `paths` para tudo, ou passe as sub-paths escolhidas
  (relativas a /data/adb), a restauração toma as mesmas `paths`.
- **Fidelidade por arquivo:** o archive mantém o contexto SELinux, o dono e os xattrs de cada arquivo, e
  a restauração se apoia nisso, ela NUNCA aplica um `chcon` geral, que achataria os contextos
  heterogêneos de /data/adb e quebraria o root. `adb-restore` extrai POR CIMA da árvore viva, nunca a
  apaga.
- **Reversível:** antes de sobrescrever qualquer coisa, o `adb-restore` tira um snapshot de rollback
  exatamente das paths que vai sobrescrever (com a mesma fidelidade por arquivo) em `.adb_rollback/`
  fora de /data/adb, nunca removido automaticamente, então a restauração pode ser desfeita, e se esse
  snapshot não puder ser tirado ela aborta em vez de sobrescrever de forma irrecuperável.
  Se o backup for cifrado, a cópia de reversão é cifrada com a mesma frase secreta.
- Autorreferência: a própria saída do backup e o staging do módulo são excluídos, então um backup nunca
  contém a si mesmo.
- `adb-index` retorna a listagem de arquivos armazenada de um backup para que uma restauração possa
  mostrar sua árvore, a seleção da UI é expressa inteiramente por `paths` (uma pasta totalmente marcada
  é uma path, uma parcialmente marcada desce aos seus filhos marcados, então nenhuma lista de exclusão é
  necessária).
- `adb-restore` exige `"confirm": true` (portão de alto atrito), ambos rodam desacoplados, faça poll de `progress`.

### `keystore-*` (cofre KeyStore)

Apps guardam segredos (logins, tokens) atrás de chaves do Android KeyStore que vivem fora da pasta de
dados do app. Um backup Completo criptografado e um Snapshot levam as chaves e as contas do app (tipo de
item `login`, desligado com a chave de config `app_logins=false`), e um restore as coloca de volta e
testa cada chave. O cofre é para o dispositivo inteiro: num backend de software (TEESimulator,
OhMyKeymint, TrickyStore) o `keystore-backup` tira um snapshot de `/data/misc/keystore` + a cripto do
backend ativo como uma unidade e o `keystore-restore` os repõe no MESMO backend.

- **Sempre criptografado:** o cofre é material de chave bruto, então o `keystore-backup` recusa sem uma
  frase secreta e criptografa com age.
- **Portão de backend:** o `keystore-restore` recusa com `ERR_KS_BACKEND_MISMATCH` quando o backend atual
  (veja `keystore-info`) difere do registrado no momento do backup, porque as chaves não seriam descriptografadas sob
  uma raiz KeyMint diferente.
- **Bloqueio de tela:** o keystore também guarda a chave por trás do bloqueio de tela. A troca completa
  só acontece quando essa chave é a mesma no cofre e no dispositivo, conferida na chamada e de novo no
  boot.
- **Reversível + aplicado no boot:** antes de qualquer mudança ele tira um snapshot do keystore atual para
  `.keystore_rollback/` (nunca removido automaticamente), verifica que o db preparado abre
  (`PRAGMA integrity_check`) e arma uma troca que o `post-fs-data.sh` aplica no próximo boot ANTES de o
  keystore2 abrir o db (sobrescrevê-lo ao vivo o corromperia). A operação termina com `WARN_KS_REBOOT`.
  Reinicie para aplicar. Se o backup for cifrado, a cópia de reversão é cifrada com a mesma frase secreta.
- **Salvaguardas proativas:** o `keystore-safeguard` (rodado no boot pelo `service.sh`, desativável via
  config `keystore_safeguard=false`) mantém um snapshot local, somente-root, keep-last-N e sabidamente
  íntegro, deduplicado por sha, de modo que um engano feito FORA do VDBackup (uma troca de backend) seja
  desfazível via `keystore-safeguard-restore` sem ter feito antes um backup manual do cofre. Mesma doutrina
  das cópias de segurança `.bak` de `ssaid`/`packages.xml`, que o `xml_edit` já escreve antes de cada
  edição de XML de sistema.

### `update-check`

`update-check` informa se uma versão mais nova do módulo foi publicada, para que um agente
(ou a WebUI) possa exibi-la. É um **verbo de leitura que retorna imediatamente**: **não** é
desacoplado, então não há `opid` para fazer poll. A WebUI o chama a partir de
**Verificar atualizações** e por conta própria quando abre, no máximo uma vez por hora. Ele busca o manifesto
de atualização publicado do módulo (a URL `updateJson` do `module.prop`) com o `curl` embarcado, ou o
`rclone` quando aquele falha, por uma requisição HTTP do lado root, isso roda fora do WebView, então não está
sujeito à CSP da WebUI, e compara o `versionCode` publicado com o instalado. O único argumento é um `timeout`
opcional em segundos (padrão 20).

Em caso de sucesso retorna:

| Campo | Tipo | Significado |
|-------|------|-------------|
| `ok` | bool | `true` |
| `current_version` | string | o versionName instalado |
| `current_code` | int | o versionCode instalado |
| `latest_version` | string | o versionName publicado |
| `latest_code` | int | o versionCode publicado |
| `update_available` | bool | `true` quando `latest_code` é maior que `current_code` |
| `zipUrl` | string | a URL do zip publicado |
| `changelog` | string | a URL do changelog publicado |
| `notes` | string | as notas de versão |

Se não houver URL `updateJson`, se a requisição de rede falhar, ou se o manifesto não puder ser
parseado, ele retorna `{"ok":false,"code":"ERR_UPDATE_CHECK"}`.

O `update-check` apenas **informa** a disponibilidade e as notas de versão. A atualização em si é feita
pelo próprio atualizador do módulo (a aba **Atualizações**) ou pelo seu gerenciador de root (KernelSU / APatch /
Magisk) através do `updateJson` do módulo, nunca por este verbo.

## Trilhos de segurança que seu agente deve respeitar

- **`ssaid` é estritamente opt-in (padrão desligado).** Ele faz backup / restaura o
  ANDROID_ID do dispositivo reescrevendo um arquivo de sistema, uma restauração se aplica só após um reboot, e
  o arquivo anterior é sempre salvo primeiro para rollback. Só envie `"ssaid": true`
  a pedido direto e deliberado do usuário, nunca por padrão.
- **Ações que alteram dados (restore, delete, import) são destrutivas** e são logadas em uma
  trilha de auditoria local (`logs/audit.jsonl`). A restauração é fiel (apaga-depois-extrai), então
  ela reverte o app ao estado exato do backup. Confirme a intenção antes de chamá-las.
- **`system_settings` é opt-in e destrutivo, exatamente como o `ssaid`.** Restaurá-lo
  sobrescreve as configurações de todo o dispositivo, então envie-o só a um pedido direto do
  usuário, é protegido por consentimento explícito e registrado na trilha de auditoria.
- **A restauração é idempotente.** Restaurações cruas de provider (messages/contacts/wifi/
  bluetooth/calendar) **substituem** em vez de mesclar, os dados do provider são apagados e o
  archive é extraído por cima, então re-restaurar o mesmo backup não pode duplicar linhas. `dns`
  e `system_settings` são reaplicados com `settings put` idempotente.
- **A extração de archives é protegida contra path traversal.** A restauração roda como root,
  então cada archive (restore, import, special-restore, path-restore) é checado antes de ser extraído e antes de
  os dados que ele substitui serem apagados: um cujos membros usem caminhos absolutos ou contenham `..` é
  rejeitado com `ERR_UNSAFE_ARCHIVE`. Um archive adulterado nunca pode escapar do seu diretório de destino.
- **Nunca enfraqueça** a preservação (SELinux/uid/gid/modos/xattr) ou a regra do APK (APKs
  são sempre comprimidos, nunca criptografados a menos que `encrypt_apk` esteja setado).
- Trate a saída JSON como a fonte da verdade, cheque `ok`/`code`, faça poll de `progress`,
  e exponha os códigos `ERR_*` em vez de adivinhar.

Veja [ARCHITECTURE.md](ARCHITECTURE.md) e
[FILE-STRUCTURE.md](FILE-STRUCTURE.md) para os detalhes internos.

<!-- doc-footer -->

---

> _Esta documentação foi gerada com o Claude (Anthropic) e é mantida por VD171. Correções e melhorias são bem-vindas, veja [CONTRIBUTING.md](CONTRIBUTING.md)._
