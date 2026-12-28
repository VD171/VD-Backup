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

> **Languages:** [English](../../module/etc/RECOVERY.md) · [العربية](../ar/RECOVERY.md) · [Čeština](../cs/RECOVERY.md) · [Deutsch](../de/RECOVERY.md) · [Español](../es/RECOVERY.md) · [فارسی](../fa/RECOVERY.md) · [Français](../fr/RECOVERY.md) · [हिन्दी](../hi/RECOVERY.md) · [Bahasa Indonesia](../id/RECOVERY.md) · [Italiano](../it/RECOVERY.md) · [日本語](../ja/RECOVERY.md) · [한국어](../ko/RECOVERY.md) · [Nederlands](../nl/RECOVERY.md) · [Polski](../pl/RECOVERY.md) · Português · [Русский](../ru/RECOVERY.md) · [Svenska](../sv/RECOVERY.md) · [ไทย](../th/RECOVERY.md) · [Türkçe](../tr/RECOVERY.md) · [Українська](../uk/RECOVERY.md) · [Tiếng Việt](../vi/RECOVERY.md) · [中文](../zh/RECOVERY.md)

---

# VDBackup, recuperar um backup num PC (Windows / macOS / Linux)

Seus backups do VDBackup usam **formatos padrão**, então você pode abri-los em qualquer lugar,
sem este módulo. Uma pasta de backup contém um `manifest.json`, os APKs
(`*.apk.zst`) e os archives de dados (`<item>.tar.zst`, `.tar.gz`, `.tar.lz4` ou
`.tar` puro), opcionalmente criptografados com um `.age` final. Os backups especiais, de pasta e de
`/data/adb` são o mesmo tipo de pasta, com archives nomeados pelo que guardam.

**Se os dados estiverem criptografados**, os metadados também são criptografados, então nada deles vaza
para quem tiver apenas os arquivos. A pasta então também contém `manifest.full.age` (o
manifesto completo) e dois pequenos arquivos `stub.*.age`. Nesse caso o `manifest.json` é
apenas um marcador fino e não sensível, e os detalhes reais estão em `manifest.full.age`. Tudo
que é portátil (os archives de dados e o `manifest.full.age`) é descriptografado apenas com a sua
**frase secreta**, veja o passo 1. Os arquivos `stub.dev.age` / `stub.pass.age` são apenas o cache de
listagem do módulo no dispositivo. Você pode ignorá-los num PC.

## Ferramentas que você pode precisar

- **zstd**: https://github.com/facebook/zstd/releases  (macOS: `brew install zstd`, Linux: `apt install zstd`)
- **age** (só para arquivos `.age`): https://github.com/FiloSottile/age/releases
- `tar` já vem embutido no macOS, Linux e no Windows 10/11 moderno.
- `gzip` já vem embutido em todo lugar, para `.tar.gz` você não precisa de nada extra.
- **lz4** (só para `.tar.lz4`): https://github.com/lz4/lz4/releases
- **GNU tar** (só para um backup Diferencial, macOS: `brew install gnu-tar`, depois use `gtar`).
- **restic** (só para um backup Snapshot): https://github.com/restic/restic/releases

## 1. Descriptografar (só se o arquivo terminar com `.age`)

Frase secreta (a forma portátil, funciona em qualquer PC apenas com a sua frase secreta):

```
age -d -o data.tar.zst  data.tar.zst.age      # age will prompt for the passphrase
```

Faça o mesmo para cada arquivo `*.age` (APKs e archives de dados). Se o backup estiver
criptografado, descriptografe o `manifest.full.age` da mesma forma para ler o manifesto completo:

```
age -d -o manifest.json  manifest.full.age    # the full, readable manifest
```

## 2. Descomprimir + extrair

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

`.tar` (compressão desligada):

```
tar -xf data.tar
```

APKs são apenas arquivos APK (ZIP) comprimidos com zstd:

```
zstd -d base.apk.zst            # -> base.apk  (a normal installable APK)
```

## 3. Backups Diferenciais

Um Diferencial guarda só o que mudou desde o backup Completo do qual foi feito. Extraia primeiro o
Completo, depois o Diferencial por cima dele, na mesma pasta e com o GNU tar. A opção abaixo faz o
tar aplicar também as exclusões:

```
tar --listed-incremental=/dev/null -xf full/data.tar
tar --listed-incremental=/dev/null -xf differential/data.tar
```

## 4. Backups que não são uma pasta

- **Telegram:** cada backup é um único arquivo `.vdb.tar`. Extraia-o com `tar -xf` e você obtém a
  pasta descrita acima.
- **Snapshot (restic):** liste o que o repositório guarda, depois restaure um pelo seu id:

```
restic -r <repository> snapshots --tag vdbackup
restic -r <repository> restore <id> --target restored
```

- **Espelho:** arquivos comuns, copiados como estão. Só os APKs são comprimidos (`*.apk.zst`).
- **Exportação das configurações:** `vdbackup-config-<date>.tar.zst.age`, aberto com os passos 1 e 2.
  Ele guarda as suas credenciais salvas, então trate-o como uma senha.

## Notas

- Arquivos extraídos mantêm seus caminhos relativos, o contexto SELinux, uid/gid e modes
  estão dentro do tar (e são reaplicados adequadamente só quando você restaura no Android).
- `manifest.json` descreve exatamente o que cada arquivo é, a versão do app e o
  owner/contexto original. Ele é a fonte da verdade. Para um backup criptografado o manifesto
  completo é o `manifest.full.age` (descriptografe-o como no passo 1), e o `manifest.json` em texto
  claro é apenas um pequeno marcador e não carrega nenhum dado sensível.
- Nada aqui é atrelado a um dispositivo específico: a mesma frase secreta funciona em qualquer
  máquina.

<!-- doc-footer -->

---

> _Esta documentação foi gerada com o Claude (Anthropic) e é mantida por VD171. Correções e melhorias são bem-vindas, veja [CONTRIBUTING.md](CONTRIBUTING.md)._
