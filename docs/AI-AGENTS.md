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

> **Languages:** English · [العربية](ar/AI-AGENTS.md) · [Čeština](cs/AI-AGENTS.md) · [Deutsch](de/AI-AGENTS.md) · [Español](es/AI-AGENTS.md) · [فارسی](fa/AI-AGENTS.md) · [Français](fr/AI-AGENTS.md) · [हिन्दी](hi/AI-AGENTS.md) · [Bahasa Indonesia](id/AI-AGENTS.md) · [Italiano](it/AI-AGENTS.md) · [日本語](ja/AI-AGENTS.md) · [한국어](ko/AI-AGENTS.md) · [Nederlands](nl/AI-AGENTS.md) · [Polski](pl/AI-AGENTS.md) · [Português](pt/AI-AGENTS.md) · [Русский](ru/AI-AGENTS.md) · [Svenska](sv/AI-AGENTS.md) · [ไทย](th/AI-AGENTS.md) · [Türkçe](tr/AI-AGENTS.md) · [Українська](uk/AI-AGENTS.md) · [Tiếng Việt](vi/AI-AGENTS.md) · [中文](zh/AI-AGENTS.md)

---

# Driving VDBackup from an AI agent

VDBackup is built so an AI assistant or agent can administer **every** content and
action of the module headlessly, the same way a person does through the WebUI. The
WebUI is just one client of a small JSON API, your agent is another. Use the API,
do not scrape the WebUI.

## The contract

Everything goes through one entry point, run as root on the device:

```
sh /data/adb/modules/vdbackup/scripts/helper.sh <verb> <base64(JSON-args)>
```

- Arguments are a single JSON object, **base64-encoded**, passed as one argv token.
- The command prints **one JSON object** on stdout: `{"ok":true,...}` or
  `{"ok":false,"code":"ERR_...","message":"..."}`. Parse that, never scrape text.
- Long operations (`backup`, `restore`, `import` and every other verb the table below shows
  returning `{ok,opid}`) answer `{"ok":true,"opid":"..."}` immediately and run **detached**
  (they survive the caller/WebUI going away). Poll their progress, they are not finished when
  the call returns.
- `progress` and `cancel` take **base64 of the raw opid string**, not a JSON object.
- A finished restore may carry a non-fatal `warn` alongside `ok:true`: `WARN_KEYSTORE_SECRETS`
  (some KeyStore key or account of the app could not be brought back, the user may need to
  sign in again) or `WARN_KEYSTORE_BACKEND_CHANGED` (the KeyStore/KeyMint backend changed since the
  backup, so those secrets are certainly lost). Surface it, do not treat it as a failure.
  `WARN_ACCESS_NOT_RESTORED` means the app came back, but Android refused to give its notification or accessibility access back, so the user has to turn it on again.
- Every operation ends with a result. A cancelled one finishes with `done:true`, `ok:false` and
  `ERR_CANCELLED`, and one whose worker died (killed by the system, for example) finishes with
  `ERR_WORKER_DIED`.

A tiny helper for your shell:

```sh
b64() { printf '%s' "$1" | base64 -w0; }
H=/data/adb/modules/vdbackup/scripts/helper.sh
sh "$H" backup "$(b64 '{"package":"com.example.app","mode":"full"}')"
```

To drive it from a workstation, run that over your usual root channel to the device
(adb shell as root, or an SSH-to-root setup). The module ships bundled binaries, so
once installed it needs **no internet** for local backup/restore, only cloud
destinations (`rclone`/`restic`/ssh) talk to the network.

## Verbs

| Verb | Args (JSON) | Returns |
|------|-------------|---------|
| `ping` | `{}` | `{ok,version,abi,crypto_ok}` (`crypto_ok` = the tools passphrase encryption needs are present) |
| `overview` | `{user?}` | `{ok:true,apps,instances,path_backups,jobs,backups_size,free,total}` counts (sizes in bytes): apps with backups, total backup instances, standalone path backups, scheduled jobs, total backups size, and the backups filesystem free/total. Non-detached, returns immediately, used by the WebUI home overview. |
| `config-get` | `{}` | the raw config object, with no `ok` wrapper (`{}` when none is stored yet) |
| `config-set` | the config object, or only the keys to change | `{ok,saved}` merges into the stored config, so keys you leave out are kept. Lists and the per-app maps `app_items`, `app_tags` and `app_note` are replaced as a whole, so send them complete: an entry you leave out is removed |
| `keygen` | `{}` | `{ok,created,public}` or `{ok,exists,public}` creates the device `age` keypair, which only seals the on-device listing of encrypted backups. Backups themselves are encrypted with a passphrase, and the keypair is created on its own when first needed |
| `list-apps` | `{user?}` | `{ok,source,apps:[{package,label,system,versionCode}]}`. When the framework helper is unavailable (`source:"shell"`) each entry is only `{package,base}` |
| `installed-packages` | `{}` | `{ok,packages}` package names installed for any Android user, in one quick call. If any list cannot be read the whole call fails |
| `icon` | `{package,user?,vc?}` | `{ok,package,icon}` (base64 PNG, cached per package+`vc`) |
| `backup` | see below | `{ok,opid}` (detached) |
| `restore` | see below | `{ok,opid}` (detached) |
| `import` | `{from,ref,password,salt,user}` | `{ok,opid}` (detached) |
| `import-scan` | `{from,path}` | `{ok,from,backups:[...]}` |
| `progress` | base64(opid) | the live `progress-<opid>.json` |
| `cancel` | base64(opid) | `{ok,cancelled}` |
| `list-ops` | `{}` | `{ok,ops:[...]}` (reattach after reconnecting) |
| `icons` | `{user?,items:[{package,vc}]}` | `{ok,icons:{<package>:<b64>}}` batched `icon`, packages without an icon are left out |
| `list-backups` | `{package?,user?}` | `{ok,backups:[{ref,package,label,versionName,versionCode,created_at,mode,note,tags,pinned,encrypted,locked,items}]}` (`encrypted` = the metadata is sealed, `locked` = encrypted and this device cannot read even the listing stub, e.g. a backup from another device, it still restores with the passphrase). A Mirror entry also carries `dest`. `keystore_secrets` and `keystore_backend` tell whether the app keeps KeyStore secrets and on which backend |
| `backup-index` | `{user?}` | `{ok,index:{<package>:<versionCode>}}` a fast newest-versionCode-per-package map for the Apps tab badge and filter, without the cost of a full `list-backups`, a mirror (no versionCode in its dir name) maps to `0`, which the UI treats as backed up, never as a stale version |
| `note-set` | `{ref,note?,tags?}` | `{ok}` set or clear a backup's custom name (`note`) and free `tags`, stored in a sidecar that travels with the backup, searchable from `list-backups`. The `ref` must sit in the internal store or a configured local destination |
| `pin-set` | `{ref,pinned}` | `{ok,pinned}` pin or unpin a backup so retention (`prune`) never deletes it, a `.pinned` marker in the backup dir that travels with it on export/import, same `ref` rules as `note-set` |
| `list-users` | `{}` | `{ok,users:[{id,name}]}` the device's Android users (multi-user). |
| `list-dirs` | `{path, files?}` | `{ok,path,parent,dirs:[...],files?:[...]}` sub-folders of a path (the file/folder picker), pass `files:true` to also list the files, for inputs that select a file. |
| `make-dir` | `{path, name}` | `{ok,path}` create a sub-folder in a storage path (the picker's New folder action), confined to storage, rejects a name with a slash. |
| `path-list` | `{user?}` | `{ok,backups:[{ref,source,created_at,encryption,compression,encrypted,locked}]}` standalone folder/file backups. |
| `provenance` | `{}` | the bundled-binary audit manifest (`PROVENANCE.json`). |
| `backup-info` | `{ref,password?}` | `{ok,...}` one backup's full details (version, install source, state, date, mode, size, items, permission counts, device, `keystore_secrets`, `keystore_backend`). For an encrypted backup it returns `encrypted:true`, `unlocked:false` and the stub-level fields only. Pass the passphrase as `password` to read the sealed details without restoring (`unlocked:true`, or `ERR_CRYPTO_PASS` when it is wrong). `keystore_secrets` = the app keeps secrets behind an Android KeyStore key that no backup can carry, `keystore_backend` = the KeyStore/KeyMint backend signature at backup time |
| `keystore-info` | `{}` | `{ok,backend}` the active KeyStore/KeyMint backend signature (e.g. `teesim:77+trickystore`, or `stock`). Switching the backend invalidates every key minted under the old one, so apps with KeyStore-backed secrets (logins) get logged out, use this to show the user what those secrets depend on. |
| `backup-icon` | `{ref}` | `{ok,icon}` base64 PNG from the manifest (works when the app is uninstalled) |
| `backup-icons` | `{refs:[...]}` | `{ok,icons:{<ref>:<b64 or "">}}` batched `backup-icon`, `""` = no icon, unknown refs left out |
| `delete-backup` | `{ref,force?}` | `{ok,deleted}` (ref must be under the backups dir). Refuses `ERR_BASE_IN_USE` when differential backups are built on it, `force:true` deletes it anyway. |
| `prune` | `{package,user?,keep}` | `{ok,pruned:[...]}` keep newest N of a package. Works on the internal store only: backups kept on another local destination or a remote are never pruned. Pinned backups, and a Full that a Differential still needs, are always kept |
| `integrity-sweep` | `{user?}` | `{ok,opid}` (detached) re-check every stored Full and Differential app backup, and the special, folder, /data/adb and KeyStore vault ones, in the internal store and in local destinations. A plaintext backup has its archives re-hashed against the checksums recorded at write time, and its APKs, which have no recorded checksum, tested for damage. An encrypted one (no passphrase) is checked for empty files, and for missing data archives when this device made it. Mirrors are not covered. Read-only, always finishes ok, the tally lands in `sweep_result.json`, read it with `sweep-result` |
| `sweep-result` | `{}` | `{ok,result}` the last integrity sweep's tally (`{checked,ok,failed:[{package,backup,problem}]}`), or `result:null` if none has run |
| `log-read` | `{limit?}` | `{ok,entries:[...]}` audit log, newest first |
| `log-export` | `{user?}` | `{ok:true,path}` (absolute path of a written `.txt` under the backups dir) or `{ok:false,code:"ERR_LOG_EXPORT"}`. Writes a build/device header, the last 200 activity entries and the most recent operation logs and progress snapshots to one user-visible text file for a bug report. App names, destinations and paths are redacted. Non-detached, returns immediately. |
| `log-clear` | `{}` | `{ok,cleared}` wipe the activity log (`audit.jsonl`), keeping a single stamp that records the clear and when, so the clear is itself auditable |
| `special-categories` | `{user?}` | `{ok,categories:[{id,available}]}` (messages/rcs/contacts/wifi/bluetooth/calendar/wallpaper/dns/system_settings, the last one also marked `opt_in`) |
| `special-backup` | `{categories,compression?,encrypt_data?,password?,portable?,system_settings?,dest?,user?}` | `{ok,opid}` system-wide backup (detached). `dest` may be a local destination such as an SD card, a cloud one is refused with `ERR_DEST_INCOMPAT` and a removable volume that is not mounted with `ERR_DEST_AUTH`. The `system_settings` category also needs `system_settings:true`, see below |
| `special-restore` | `{ref,confirm:true,categories?,password?,system_settings?,user?}` | `{ok,opid}` (reboot-required, `confirm` gates it). Restores to the user the backup was made for, `user` is only used when the backup does not record one |
| `special-list` | `{user?,dest?}` | `{ok,backups:[{ref,created_at,categories,encrypted,locked}]}` the internal store, or the local destination named in `dest` |
| `special-import` | `{ref,categories?,password?,user?}` | `{ok,opid}` (detached) cross-device MERGE of the `sms`/`calls`/`calendar` sidecars of a special backup (internal or on a local destination) into the live providers via `content insert`, additive so it can duplicate rows. A row whose text carries a line break, or that the provider refuses, is skipped and counted. `contacts` brings in the call log only, contact entries and `rcs` are unsupported and reported as such, the per-category tally lands in `import_result.json`, read it with `import-result` |
| `import-result` | `{}` | `{ok,result}` the last cross-device special-import tally (`{imported:[{category,status,count,skipped}]}`, `status` is `imported`, `locked`, `unsupported` or `no_calendar`), or `result:null` if none has run |
| `path-backup` | `{path,compression?,encrypt_data?,password?,dest?,user?}` | `{ok,opid}` back up any absolute path as `tar.zst`+`manifest.json` under `.paths/` (detached). It is encrypted when `encrypt_data` is true or a `password` is sent |
| `path-restore` | `{ref,confirm:true,password?}` | `{ok,opid}` restore a path backup to its original location (`confirm` gates it, detached) |
| `adb-list` | `{path?}` | `{ok,path,entries:[{name,type,size,has_children}]}` one lazy level of the /data/adb tree (default `/data/adb`), for the picker. |
| `adb-du` | `{path}` | `{ok,path,size}` recursive byte size of one /data/adb subtree, on demand. |
| `adb-backup` | `{paths?,exclude?,compression?,encrypt_data?,password?,dest?}` | `{ok,opid}` back up /data/adb, total (omit `paths`) or the chosen sub-paths, with per-file SELinux/owner fidelity, under `.adb/` (detached) |
| `adb-restore` | `{ref,paths?,confirm:true,password?}` | `{ok,opid}` restore a /data/adb backup OVER the live tree (total or chosen sub-paths) keeping each file's context (never a blanket chcon), `confirm` gates it (detached) |
| `adb-backups` | `{}` | `{ok,backups:[{ref,created_at,mode,paths,encryption,encrypted,locked}]}` the /data/adb filesystem backups. |
| `adb-index` | `{ref,password?}` | `{ok,lines:[...]}` a backup's stored verbose file listing, for the restore tree picker. An encrypted backup seals this list too, so it needs the `password`. |
| `keystore-backup` | `{password}` | `{ok,opid}` snapshot the device KeyStore (`/data/misc/keystore`) + the active KeyMint backend's crypto as a unit, ALWAYS passphrase-encrypted (raw key material), under `.keystore/` (detached). Device recovery material so KeyStore-bound app logins can survive a wipe. |
| `keystore-restore` | `{ref,confirm:true,password}` | `{ok,opid}` restore a vault. Refuses `ERR_KS_BACKEND_MISMATCH` if the backend changed (keys would not decrypt), snapshots the current keystore for rollback, and applies the swap on the NEXT reboot (post-fs-data, before keystore2 opens the db). Finishes `WARN_KS_REBOOT`. With another screen lock or installation, only the keys of the installed apps go back, live, and it finishes `WARN_KS_APPS`, or `ERR_KS_OTHER_LOCK` when the vault cannot tell the apps. `confirm` gates it (detached). |
| `keystore-backups` | `{}` | `{ok,backend,backups:[{ref,created_at,keystore_backend,sha256}]}` the local vault backups + the backend running now. |
| `keystore-safeguard` | `{}` | `{ok,saved\|skipped}` make a proactive, local, root-only, keep-last-N known-good snapshot of the keystore (+ backend crypto), deduped by sha. Run at boot by `service.sh`, opt-out via config `keystore_safeguard=false`, depth via `keystore_safeguard_keep` (default 3). |
| `keystore-safeguards` | `{}` | `{ok,backend,safeguards:[{ref,ts,backend,size}]}` the proactive safeguards (newest first). |
| `keystore-safeguard-restore` | `{ref,confirm:true}` | `{ok,opid}` restore a safeguard (same backend gate + rollback + reboot-apply as `keystore-restore`). Finishes `WARN_KS_REBOOT` (detached). |
| `keystore-app-check` | `{package,user?}` | `{ok,keystore}` read-only pre-check: whether an installed app keeps KeyStore-backed secrets (a `shared_prefs` marker or a `keystore2` key for its uid), so the backup dialog can warn before the backup, not only in the backup's details after. |
| `sysmount-status` | `{}` | `{ok,nomount,nm,ksu,live_capable,metamodule}` (`metamodule` = the active mount metamodule, empty when none was found) |
| `sysmount-add` / `sysmount-del` / `sysmount-list` | `{package,priv?,force?}` | mount an installed app as a system app (systemless sub-module, live via NoMount else next boot), `priv:true` serves it from `/system/priv-app` and writes its privapp-permissions allowlist automatically. `sysmount-add` returns `{ok,package,location,live,reboot_needed,install_source,install_source_opid,privapp_perms,hide_hint}` and also clears the app's recorded install source. Returns `ERR_SYSMOUNT_BUSY` while another mount change is running, and `ERR_ALREADY_MOUNTED` (with `by` and `sub`) when the package is already mounted in the shared container, pass `force:true` to replace it. `sysmount-del` removes one mount and, when it was the last one, self-destructs the empty mount container (`container_removed:true`) (`sysmount-list`: `{ok,mounts:[{package,sub}]}`) |
| `sysmount-verify` | `{package?}` | `{ok,verifies:[{package,sub,ctx_ok,mounted_system,reboot_pending,healthy}]}` health of each mount (all, or one): `ctx_ok` is the SELinux `system_file` label PMS needs, `mounted_system` is whether PMS already serves it from `/system`, `reboot_pending` is waiting for a reboot. The install source (tell) is checked by `install-source-status` |
| `sysmount-gc` | `{}` | `{ok,container_removed}` self-heal: remove the mount container if no mounts remain (e.g. the user deleted the mounted apps by hand). Runs at boot and is UI-callable |
| `hma-status` | `{packages:[...]}` | `{ok,hma_installed,config,results:[{package,hidden}]}` read-only: are the given packages configured to be hidden in HMA-OSS? A package is `hidden` if it is in a blacklist template's `appList` or any per-target `extraAppList` of the live config. Never changes HMA-OSS (hiding stays the user's job), used to verify and nag, not to act |
| `sysmount-migrate` | `{}` | `{ok,migrated}` one-time, idempotent: move mounts from the legacy per-tool module into the shared fleet module `vdsysmount` (both VD modules mount here). NoMount transitions live, an overlay metamodule takes the next reboot (the old module is tagged for removal). Runs at boot |
| `sysmount-apk` | `{apk,splits?,priv?,package?,force?}` | mount a sideloaded APK file directly as a system app without installing it first (`splits` is an array of split-APK paths mounted alongside the base, `force:true` replaces an existing mount, else it returns `ERR_ALREADY_MOUNTED` with `by` and `sub`) (no pm-install, no /data entry), a fresh mount records no install source, so it looks built-in, `priv:true` serves it from `/system/priv-app` but does NOT auto-generate a privapp-permissions allowlist (the package is not installed first), the mount folder is named by `package` when given, else the APK basename. Returns `{ok,folder,location,live,reboot_needed,privapp_autogen,hide_hint}`, `hide_hint` asks the UI to suggest hiding the new system app with HMA-OSS and its mount path with SUSFS |
| `install-source-status` | `{package}` | `{ok,installer,initiating,originating,package_source,system,system_mounted,is_tell}` an app's live install source and whether it is a tell (a system app still carrying a store installer), read-only, same for every user |
| `install-source` | `{package,mode:"clear"\|"store",installer?}` | `{ok,opid}` set or clear an installed app's recorded install source (detached). `clear` makes it look like a system app, `store` sets the installer and initiating package to the Play Store. The package database is backed up first, applies after a reboot |
| `verifier-health` | `{}` | `{ok,package_verifier_enable,user_consent,adb_installs,is_tell}` read-only report of the install-time verifier settings, `is_tell` is true when the legacy `package_verifier_enable` knob is present and not `1` (a fidelity tell an older build could leave), cleanable to the stock-absent state |
| `verifier-clean` | `{}` | `{ok,cleaned}` user-triggered only (never automatic): delete the residual legacy `package_verifier_enable` setting so it returns to stock-absent, the modern knobs are left untouched |
| `companion-status` / `companion-install` | `{}` | Google Drive companion status `{ok,installed,bundled,versionCode}` / on-demand install `{ok,installed,hma}` |
| `telegram-check` | `{}` | `{ok,is_auth}` Telegram session status, plus the account and channel once logged in. `is_auth:true` means logged in, `ok:true` alone does not |
| `telegram-send-code` / `telegram-sign-in` | `{phone}` / `{phone,code,password?}` | Telegram login, `sign-in` returns `2FA_REQUIRED` if the account has 2FA and no `password` was given |
| `telegram-logout` | `{}` | `{ok,loggedout}`, drop the Telegram session |
| `telegram-list` | `{}` | `{ok,backups:[{message_id,name,size,date}]}`, backups stored in the Telegram channel (names are `<pkg>__<ts>_<vc>.vdb.tar`) |
| `telegram-pull` | `{message_id,name,user?}` | `{ok,opid}` download a Telegram backup into local storage (detached), it then restores via the normal `restore` flow |
| `telegram-delete` | `{message_id}` | `{ok,deleted:[...]}` delete a backup from the Telegram channel by `message_id` (batch: comma-separated refs) |
| `rclone-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,rref,package,tsvc,kind?,name?}]}`, Full backups stored remote-only on an rclone destination (`dest` is the destination id, `rref` is `<pkg>/<ts_vc>`). A Mirror there comes with `mode:"mirror"`, its `user`, and the package as `rref`. A destination with no backups yet returns an empty list, one that fails returns `ERR_DEST_UNREACH`, `ERR_DEST_TIMEOUT`, `ERR_DEST_AUTH` (login refused), `ERR_DEST_DENIED` or `ERR_DEST_PATH`. `timeout` is in seconds (default 30) |
| `rclone-pull` | `{dest,rref,user?}` | `{ok,opid}` download an rclone remote-only backup into local storage (detached), it then restores via the normal `restore` flow |
| `rclone-delete` | `{dest,rref}` | `{ok,deleted}` delete one backup from an rclone remote, `rref` must be exactly `<pkg>/<ts_vc>`. To delete a Mirror, send `{dest,rref:"<pkg>",mode:"mirror",user?}` |
| `snapshot-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,snapshot,sid,package,tsvc,host,user,size}]}` restic snapshots this tool made on a restic destination (`dest` is the destination id, `snapshot` is the restic short id, `package` comes from the snapshot's per-package tag). The WebUI merges these with the rclone and Drive lists |
| `gdrive-list` | `{dest}` | `{ok,dest,backups:[{dest,rref,package,tsvc,folder}]}` Full backups stored on a Google Drive destination (via the companion app), `rref` is `<pkg>/<ts_vc>` and `folder` is the Drive folder id that `gdrive-pull`/`gdrive-delete` take, or `{ok:false,code:"ERR_DRIVE"}` |
| `gdrive-pull` | `{dest,rref,folder,user?}` | `{ok,opid}` (detached) download a Drive remote-only backup into local storage (`rref` is `<pkg>/<ts_vc>`, `folder` is the Drive folder id from `gdrive-list`), it then restores via the normal `restore` flow |
| `gdrive-delete` | `{dest,folder}` | `{ok,deleted}` delete one backup from a Google Drive destination by its Drive `folder` id |
| `dests-list` / `dest-add` / `dest-test` / `dest-del` | `{}` / `{id,type,...}` / `{id,timeout?}` / `{id,force?}` | destination management. `type` is `local` (`path`), `rclone` (`remote`, `path?`), `restic` (`repo`, `password`), `gdrive` (`path?`) or `telegram` (`path?` = channel name or id). `dests-list` returns `{ok,dests:[...]}`, `dest-add` returns `{ok,saved,removable}` (`removable:true` = an unencrypted SD card or USB drive), `dest-test` returns `{ok,reachable}`, and `dest-del` refuses a local destination that still holds app backups with `ERR_DEST_HAS_BACKUPS` unless `force:true` |
| `remote-add` / `remote-list` / `remote-del` | `{name,backend,params:{...}}` | rclone remote management (creates the `rclone.conf` entry a `type:"rclone"` dest points to), `backend` may be any rclone backend, no whitelist (`{ok,name,backend}` / `{ok,remotes:[{name,type}]}` / `{ok,deleted}`) |
| `remote-authorize` | `{backend,client_id?,client_secret?}` | `{ok:true,url}` (the engine already opened the phone browser to that consent URL via an Android VIEW intent) or `{ok:false,code:"ERR_AUTHORIZE"}`. Runs `rclone authorize <backend>` on a local callback server (`127.0.0.1:53682`) for on-device OAuth. |
| `remote-authorize-poll` | `{}` | `{ok:true,done:false,url}` while waiting, `{ok:true,done:true,token}` once the user consented (the `token` to pass to `remote-add`), or `{ok:false,code:"ERR_AUTHORIZE"}`. |
| `remote-authorize-cancel` | `{}` | `{ok:true,cancelled:true}`, stops a pending authorization. |
| `cloud-status` | `{}` | `{ok,rclone,restic,fetchable,size}` (are the `rclone`/`restic` binaries present, can this `lite` edition fetch them, download size in bytes) |
| `cloud-fetch` | `{}` | `{ok,opid}` (detached) fetch+verify+install the `rclone`/`restic` addon on a `lite` edition |
| `schedule-set` / `schedule-list` / `schedule-delete` | see below | scheduled jobs (a backup or a restore, targeting one app, a set, or all apps) (`{ok,job}` / `{ok,jobs:[...]}` / `{ok,deleted}`) |
| `scheduler-tick` | `{}` | `{ok,now,checked,ran,auto}` runs due jobs + applies retention + the auto-backup observer (the boot heartbeat calls this). Returns `{ok,skipped:"ce_locked"}` before the first unlock |
| `update-check` | `{timeout?}` | `{ok,current_version,current_code,latest_version,latest_code,update_available,zipUrl,changelog,notes}` (not detached, returns immediately, `ERR_UPDATE_CHECK` on failure, see below) |
| `backup-batch` | `{packages:[...], ...backup args}` | `{ok,opid}` (detached) backs up many apps in one detached op, progress carries `n`/`of`. A per-app failure does not stop the batch. |
| `restore-batch` | `{refs:[...],batch_password?,ssaid_pkgs?, ...restore args}` | `{ok,opid}` (detached) restores many backups in one detached op, progress carries `n`/`of`. A per-app failure does not stop the batch. `batch_password` is tried on apps whose stored passphrase does not work, `ssaid_pkgs` lists the only apps whose SSAID is restored. |
| `list-volumes` | `{}` | `{ok,volumes:[{path,removable,id?}]}` storage volumes for the folder picker: internal plus removable SD card / USB. |
| `config-export` | `{password,dest?}` | `{ok,opid}` (detached) exports config, jobs, destinations, credentials and keys to one passphrase-encrypted file under `.export/` in the backups dir, or in the local destination named in `dest` (a cloud one is refused). The Telegram login is not included. |
| `config-import` | `{ref,password}` | `{ok,opid}` (detached) merges an exported config file back into this device. Entries with the same name are replaced by the imported ones, everything else is kept. This device's own encryption key stays, and the imported one is added to it. |
| `config-exports` | `{dest?}` | `{ok,exports:[{ref,name,size}]}` lists the encrypted config files available to import. |
| `wipe-credentials` | `{}` | `{ok,wiped}` removes every stored login: destination passwords, default passphrases, the rclone remotes, the Telegram session and the device encryption key. Destinations, jobs and backups stay. |
| `reset-data` | `{config?,backups?}` | `{ok,reset}` starts over, and cannot be undone (the WebUI asks for an explicit confirmation). It deletes only the module's own state, credentials and local backup folders. It never touches what is stored in a cloud remote. `backups:true` deletes the local backup folders. `config:true` deletes this module's config, destinations, jobs, keys and credentials, including the rclone logins and the Telegram session stored on this device. `reset` names what was cleared |
| `pass-set-global` | `{password}` | `{ok,set}` store (or, with an empty `password`, clear) the global default backup passphrase, root-only and write-only, the value is never returned, `set` tells whether one is now stored |
| `pass-set-app` | `{package,password}` | `{ok,set}` store or clear a per-app default passphrase (empty `password` clears), used for that package when no explicit passphrase is given |
| `pass-status` | `{package?}` | `{ok,global,app}` whether a global default passphrase is stored and, when `package` is given, whether that app has its own, booleans only, never the passphrase itself |
| `log-prune` | `{}` | `{ok,pruned}` prunes long-finished op logs, caps the audit trail and evicts stale icons (the boot service calls this). |
| `sanitize` | `{}` | `{ok,sanitized}` re-asserts backup-folder visibility (0755) across every Android user, so a file manager can open folders a raw root copy or a pre-v1.03.2 backup left owner-only, and keeps the folders out of galleries. |
| `boot-sweep` | `{}` | `{ok,reaped}` reaps leftovers from a backup that was interrupted or force-killed (the boot service calls this), a backup that fails or is cancelled is already cleaned up by its own worker. |
| `sysrestore-sweep` / `keystore-vault-apply` | none | boot hooks, not meant to be called by an agent: the first applies the data of a pending restore-as-system, the second swaps in a KeyStore vault armed by `keystore-restore` |

> System-app mounts live in the shared fleet module `/data/adb/modules/vdsysmount` (a neutral payload module seeded byte-identically by whichever VD module mounts first). Provenance of each mount is kept under `vdsysmount/.vdmeta/<sub>/<pkg>` (outside the overlaid `system/` tree), and the module self-destructs once no mount remains, from either tool.

### `progress` fields

Polling `progress` returns the live `progress-<opid>.json` for the operation. These are the
**base fields** (`item` is dropped once the operation is done):

| Field | Type | Meaning |
|-------|------|---------|
| `opid` | string | the operation id |
| `percent` | int | 0-100 completion |
| `phase` | string | current phase label |
| `item` | string | current item type being processed |
| `done` | bool | true on a terminal write (finish / dry-run / restore-test) |

A terminal write adds `ok` (bool), `code` (`ERR_NONE` on success) and sometimes `warn`.

A running operation may also carry these **optional** live fields. They are absent or empty
when unknown, and are **omitted on terminal writes** (a finished batch keeps `n` and `of`):

| Field | Type | Meaning |
|-------|------|---------|
| `rate` | string | transfer speed, e.g. `"4.2 MiB/s"` (empty = unknown) |
| `eta` | string | estimated time remaining, e.g. `"1m12s"` (empty = unknown) |
| `n` | int | current item index (0 = unknown) |
| `of` | int | total item count (0 = unknown) |
| `cur` | string | current item name (empty = none) |

rclone transfers populate `rate`/`eta` (the percent comes from rclone), local Full backups
populate `n`/`of`/`cur`, and a batch fills `eta` with its own estimate. Phase labels include the checksum-seal phase **`verified`** and,
for cloud transfers, **`transfer`** and **`mirror <item>`**.

### `backup` args

```json
{
  "package": "com.example.app",
  "user": 0,
  "mode": "full",                 // full | snapshot | mirror | differential
  "compression": "zstd:10",       // none | lz4 | zstd[:N] | gzip
  "items": ["apk","data","data_de","obb","external","media"],
  "encrypt_data": false,
  "encrypt_apk": false,
  "password": "...",              // needed when encrypt_data or encrypt_apk is true,
                                  // unless a default passphrase is stored
  "dest": "local",                // local | <destination id>
  "verify": true,                 // re-hash each archive vs the manifest (default on for Full)
  "dry_run": false,               // true = report a size plan, write nothing
  "ssaid": false,                 // OPT-IN, see below
  "netpolicy": false,             // OPT-IN, the app's per-app network policy
  "manual": false                 // true = single interactive backup, keeps these exact items,
                                  // omit/false lets config.app_items (a per-app item map) override
                                  // the set on bulk, auto and scheduled runs
}
```

Asking for encryption without a passphrase, and with no default one stored, fails with
`ERR_CRYPTO_PASS`. Nothing is written in the clear: a mode that cannot be encrypted refuses the
job, with `ERR_MIRROR_ENC` or `ERR_DIFF_ENC`.

`restore`/`import` take `{ref}` (a backup dir / scan ref). `restore` also accepts:
`"items"` (a subset of the backup's item types to restore, omit for all, an empty list is
refused with `ERR_RESTORE`), `"test": true` (extract to a temp dir and verify, without
touching the live app), `"password"` for an encrypted backup, `"ssaid"` and `"netpolicy"`
(both opt-in), and the
install-source options `"spoof_installer"` (default from config, sets the installer to the
Play Store at install time) and `"deep_spoof": true` (advanced opt-in, also forges the
initiating package and package source by editing the package database, applies after a
reboot), `"as_system": true` (mount the backed-up APK(s) as a system app instead of
installing them, so the app becomes a system app at the next reboot, when a boot hook applies
the backed-up data as a data-only restore, with encrypted data not deferred but restored
by hand after the reboot), and `"data_only": true` (restore only the data to an app that is
already present, used by that boot hook). `sysrestore-sweep` is that boot hook itself (run
from service.sh at boot, applying each pending restore-as-system once the app has a uid).
`import` takes `"from": "neo" | "databackup"` and, for an encrypted Neo backup,
`"password"`.

A snapshot or a mirror is restored by destination and package, with no `ref`: send
`{"mode":"snapshot","dest":"<id>","package":"com.example.app","snapshot":"<id>"}` (omit
`snapshot` for the latest one of that package) or
`{"mode":"mirror","dest":"<id>","package":"com.example.app"}`, plus `"user"` when it is not
the owner. A mirror also honours `"items"`.
On a shared destination each Android user has a separate Mirror of the app.
`"test": true` is for a backup with a `ref`, a snapshot or a mirror refuses it with `ERR_INVALID_ARGS`.
A restore checks everything before its first change: no room fails with `ERR_RESTORE_SPACE`, none of the
requested `items` in the backup with `ERR_NO_ITEMS`, and in both cases the app is untouched.

### `schedule-set` args

A schedule job picks **one** target and an **action**:

```json
{
  "id": "nightly-games",
  "action": "backup",             // "backup" (default) | "restore"
  "package": "com.example.app",   // one app   (OR)
  "packages": ["com.a","com.b"],  // a set of apps   (OR)
  "all": true,                    // all user-installed apps, minus the excluded-apps list
  "user": 0,                      // one Android user to back up (default 0, the owner)
  "users": "all",                 // OR several users: "all" (every user at run time) | [0, 10]
  "cron": "daily",                // hourly | daily | weekly
  "at": "02:30",                  // HH:MM
  "mode": "full",
  "dest": "local",
  "keep": 5,
  "items": ["apk","data"],
  "require_wifi": false,          // gate: only run on Wi-Fi
  "require_charging": false,      // gate: only run while charging
  "min_battery": 0,               // gate: only run at/above this battery % (0-100)
  "days": [1,2,3,4,5]             // gate: only run on these weekdays (0=Sunday)
}
```

Give exactly **one** of `package`, `packages` or `all` for the target. A `backup` job
keeps the usual `mode`/`dest`/`keep`/`items` (omit `items` for everything). An app with its
own set in the config map `app_items` uses that set instead. `keep` prunes the internal store
only, so copies that live only on another local destination or a remote are not pruned. A
`restore` job (`action: "restore"`) restores each target app's **latest** backup
(or an explicit `ref`) and **overwrites the app's current data on every run**:
it is deliberate and opt-in, so set it only on a direct user request.

"Latest" is looked for in the internal store and in the configured local destinations, and only
among the backups made from the user the job is for. With encryption on, a `mirror` job is refused
with `ERR_MIRROR_ENC` unless it carries `encrypt_data: false` and `encrypt_apk: false`, because a
Mirror is plain files. `schedule-list` marks a stored job that would be refused with `blocked`.

Target **users** with either `user` (a single Android user id, default 0, the owner) or
`users`: an array of ids, or the string `"all"` to cover every user present at run time, so
a work profile added later is still backed up. The job runs one backup per user. Give neither
field and it uses the owner (user 0).

### Scheduler gating

A scheduled job may carry **optional gate conditions**. When a due job's gate is not met it
is **skipped and retried on the next tick, without advancing its schedule** (its `last_run`
is not stamped, so it fires as soon as the condition holds):

| Field | Type | Gate |
|-------|------|------|
| `require_wifi` | bool | only run while on Wi-Fi |
| `require_charging` | bool | only run while charging |
| `min_battery` | int (0-100) | only run at or above this battery level |
| `days` | array of int (0-6, 0=Sunday) | only run on these weekdays |

A minimal **thermal safety** check is always applied on top of these: a scheduled op is
skipped while the device is critically hot. Every gate skip is written to the audit trail as
`op:"scheduler-gated"` with a `reason` of `wifi` / `charging` / `battery` / `days` /
`thermal`.

### Batch reliability

A batch (`backup-batch` with `packages`, `restore-batch` with `refs`) runs each app in its own subshell,
so one app cannot break the rest:

- **`batch_app_timeout`** (config, seconds, default `1800`, `0` disables): if an app takes
  longer, its process tree is killed, it is recorded `ERR_TIMEOUT`, and the batch continues,
  so one stuck app never freezes the whole run.
- **Partial result**: the finish write carries `ok`, `n` of `of`, a `fails` tally
  `{code:count}` (e.g. `{"ERR_NO_SPACE":24}`), `failed` (`[{pkg,code}]`, which apps failed and
  why), `skipped` (how many were left out on purpose, such as the root manager), and `free`
  (bytes left on the backups filesystem). A partial batch is `ERR_BATCH_PARTIAL`, never a blind
  error.
- **One retry**: an app that fails for a passing reason (an incomplete write, a dropped
  transfer) is tried once more before it counts as failed.
- **Thermal pacing** (config `thermal_throttle`, default on): between apps the worker pauses
  to cool when the device is hot, emitting a `cooling` progress phase, so a long run cannot
  overheat the device.
- **Pre-run space estimate** (config `space_preflight`, default on): before a batch to a local
  destination, the uncompressed app data of the selected apps is summed, if it already exceeds
  the destination's free space, the batch stops up front with `ERR_NO_SPACE` (plus a `need`
  field) instead of filling the disk partway. Skipped for streaming remotes.

### Folders, clouds and editing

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

`path-backup` with `paths` makes one backup per folder, and `keep` prunes the older ones of
each. A schedule with `kind` `files` or `adb` takes no app, and `files` refuses `/data/adb`
with `ERR_JOB_PATH`. `restore-batch` with `cloud` downloads each item, restores it and removes
the downloaded copy. Cloud lists show folder and `/data/adb` backups with `kind` `path` or
`adb` and an empty `package`. `snapshot-delete` takes the full `sid` from `snapshot-list`, and
warns with `WARN_SNAPSHOT_SPACE` when the space could not be freed. `remote-info` never returns
passwords, and `edit` changes only the parameters you send.

With the config key `cloud_keep=true`, `keep` also deletes the older copies in the cloud or the Snapshot
repository. It counts only what this device sent, and finishes with `WARN_CLOUD_KEEP` when something could
not be deleted.

### `remote-add` args

A cloud destination is a `type:"rclone"` dest that names an `rclone` remote, create
that remote first with `remote-add`. The `backend` may be **any rclone backend**: there
is no whitelist. `remote-add` accepts any backend name (`dropbox`, `onedrive`, `box`,
`pcloud`, `mega`, `b2`, `s3`, `sftp`, `smb`, `webdav`, `ftp`, `drive` and the ~70 others
rclone supports), and the `params` are passed straight through to the `rclone` config as
`key=value` pairs. Password fields are stored obscured, never in clear. Common backends
and their `params`:

```
sftp   : host, port, user, pass           smb  : host, port, user, pass
ftp    : host, port, user, pass           webdav: url, vendor, user, pass
s3     : provider, access_key_id, secret_access_key, endpoint, region
drive  : token, scope                     (token = output of `rclone authorize "drive"`)
```

**On-device OAuth (no PC).** Backends that need a browser sign-in (Google Drive, Dropbox,
OneDrive, Box, pCloud) do not require a desktop or a manually pasted token. Call
`remote-authorize` with `{backend}`: the engine runs `rclone authorize <backend>` against a
local callback server (`127.0.0.1:53682`) and opens the phone's own browser at the provider
consent page via an Android VIEW intent, returning `{ok:true,url}` (or
`{ok:false,code:"ERR_AUTHORIZE"}`). Poll `remote-authorize-poll` (`{}`): it returns
`{ok:true,done:false,url}` while waiting and `{ok:true,done:true,token}` once the user
approves, pass that `token` to `remote-add`. `remote-authorize-cancel` (`{}`) stops a
pending authorization (`{ok:true,cancelled:true}`). Manually pasting the output of
`rclone authorize "<backend>"` from any computer is still supported as a fallback.

Google Drive has two paths: this `drive` remote or the opt-in companion app. rclone is retiring its shared
OAuth client, so use the user's own: pass `client_id` and `client_secret` to `remote-authorize`, and the
same two in the `params` of `remote-add` together with the token. A token only works with the client that
asked for it. Both paths end up as ordinary destinations.

### Network policy

The config field `network_policy` controls which connection cloud transfers may use:
`any` (default), `wifi`, `mobile`, or `off` (no cloud transfer at all). Set it with
`config-set`. When it is `wifi` or `mobile`, every cloud transfer (Full `rclone`/Drive upload, Mirror sync, remote
`restic` snapshot backup/restore, Mirror restore) checks the active transport first and
aborts with `ERR_NET_POLICY` if it does not match, for both manual and scheduled jobs. With
`off` they all abort with that code.
Local destinations are never gated.

### Cloud integrity and quota

- **Checksum seal (rclone, Full mode).** After a successful copy to an `rclone` remote, with
  `verify` on, the engine runs a remote checksum check (`rclone check`), a mismatch fails the op with `ERR_VERIFY`. Backends that share no
  common hash with the local side are skipped (not a failure).
- **Quota check (cloud, Full mode).** Before a Full-mode upload to an `rclone` remote the
  engine queries the remote's free space (`rclone about --json`) and refuses with
  `ERR_QUOTA` if the backup would not fit. Remotes that report no quota information are
  skipped. Mirror mode is a delta sync and is exempt.

### Cloud binaries (`lite` edition)

A `full` edition bundles every binary and never needs the network. The `lite` edition omits
the two largest, `rclone` and `restic`, and fetches them on demand the first time you run a
cloud or snapshot action. `cloud-status` reports whether they are already present, whether this
edition can fetch them, and the download size in bytes. `cloud-fetch` runs **detached** (poll
`progress` with its `opid`): it downloads the per-architecture `rclone`+`restic` addon, verifies
it against the SHA-256 baked into the module, and installs it into the runtime cache. Its
progress phases are `downloading`, `verifying`, and `installing`, the final code is `ERR_NONE`
on success, or `ERR_FETCH` (download failed) / `ERR_FETCH_VERIFY` (checksum mismatch, discarded)
on failure. On a `full` edition it is unnecessary. A `backup`/`restore` to a cloud or snapshot
destination on the `lite` edition, before the binaries are present, fails with
`ERR_CLOUD_FETCHABLE`, the client should offer to run `cloud-fetch`, then retry.

### Special backup categories

`special-categories` reports which system-wide categories a device has, `special-backup`
captures the ones you pass in `categories` and `special-restore` re-applies them. The
categories are:

| Category | What it is | Restore semantics |
|----------|-----------|-------------------|
| `messages` | SMS/MMS | provider replace (wipe + extract) |
| `rcs` | RCS chat (Google Messages, `bugle_db`), also exported portably to `rcs.json` | app-data replace (wipe + extract), same-device |
| `contacts` | contacts and call log | provider replace (wipe + extract) |
| `wifi` | saved Wi-Fi networks | provider replace (wipe + extract) |
| `bluetooth` | Bluetooth pairings | provider replace (wipe + extract) |
| `calendar` | the calendar provider (`com.android.providers.calendar`, app + data), also exported portably to `calendar.json` | provider replace (wipe + extract) |
| `wallpaper` | home and lock wallpaper plus `wallpaper_info.xml`, stored raw (binary) | files replaced |
| `dns` | the private DNS mode and specifier, read from settings | idempotent `settings put` |
| `system_settings` | the full system/global/secure settings dump | **opt-in**, idempotent `settings put`, overwrites device settings |

**`system_settings` is strictly opt-in and destructive on restore.** Like `ssaid`, it
overwrites device-wide settings when it is restored, so it is gated behind explicit user
consent and written to the audit trail. Listing the category is not enough: the call must
also carry `"system_settings": true`, on backup and on restore, or it is skipped. Never
select it by default, only on a direct, deliberate user request.
What belongs to the device itself is never written: its IDs, USB debugging, the app verifier and the setup state.

### Standalone path backup

`path-backup` / `path-restore` back up and restore **any absolute path**: a folder or a
single file, on shared storage or under `/data`, outside the per-app model. The archive
is written as `tar.zst` plus a `manifest.json` in VDBackup's own format (SHA-256 sealed,
with a RECOVERY kit when encrypted) under `.paths/` in the backups directory.

```json
// path-backup
{ "path": "/sdcard/DCIM/Camera", "compression": "zstd:10",
  "encrypt_data": true, "password": "..." }
// path-restore
{ "ref": "<.paths ref>", "confirm": true, "password": "..." }
```

- The source path must be **absolute** and under one of the allowed roots:
  `/storage/emulated`, `/data/media`, `/sdcard`, `/data`, or a mounted SD card or USB drive
  (`/storage/<id>`, `/mnt/media_rw/<id>`). A path that does not exist fails
  with `ERR_NO_PATH`, a path outside the allowed roots, or one containing `..`, fails with
  `ERR_BAD_PATH`.
- `path-restore` writes back to the original location, so it is destructive and requires
  `"confirm": true`, a heavy-friction gate, like `special-restore`. A `ref` that is not a
  valid path backup fails with `ERR_BAD_REF`.
- **Encryption** is on when `encrypt_data` is true, in the call or in the config, or when the call only sends a `password`. The passphrase
  is `password`, or the stored default one. With neither available the backup fails with
  `ERR_CRYPTO_PASS`, it is never written in the clear.
- Both run **detached**, poll `progress` with the returned `opid`.

### /data/adb filesystem backup

`adb-backup` / `adb-restore` back up and restore the root environment under /data/adb (modules,
their data and configs), driven by a lazy tree picker (`adb-list` one level at a time, `adb-du`
for a folder's size on demand).

- Total or selective at both ends: omit `paths` for everything, or pass the chosen sub-paths
  (relative to /data/adb), restore takes the same `paths`.
- **Per-file fidelity:** the archive keeps each file's SELinux context, owner and xattrs, and the
  restore relies on that, it NEVER applies a blanket `chcon`, which would flatten /data/adb's
  heterogeneous contexts and break root. `adb-restore` extracts OVER the live tree, it never wipes it.
- **Reversible:** before it overwrites anything, `adb-restore` takes a rollback snapshot of exactly the
  paths it will overwrite (same per-file fidelity) to `.adb_rollback/` outside /data/adb, never
  auto-removed, so the restore can be undone, and if that snapshot cannot be taken it aborts rather than
  overwrite unrecoverably.
  When the backup is encrypted, the rollback snapshot is encrypted with the same passphrase.
- Self-reference: the backup's own output and the module's staging are excluded, so a backup never
  contains itself.
- `adb-index` returns a backup's stored file listing so a restore can show its tree, the UI selection
  is expressed entirely through `paths` (a fully-checked folder is one path, a partly-checked one
  descends to its checked children, so no exclude list is needed).
- `adb-restore` requires `"confirm": true` (heavy-friction gate), both run detached, poll `progress`.

### `keystore-*` (KeyStore vault)

Apps keep secrets (logins, tokens) behind Android KeyStore keys that live outside the app data dir.
An encrypted Full backup and a Snapshot carry the keys and the accounts of the app (item type `login`,
off with the config key `app_logins=false`), and a restore puts them back and tries each key. The
vault is for the whole device: on a software backend (TEESimulator, OhMyKeymint, TrickyStore)
`keystore-backup` snapshots `/data/misc/keystore` + the active backend's crypto as a unit and
`keystore-restore` puts them back onto the SAME backend.

- **Always encrypted:** the vault is raw key material, so `keystore-backup` refuses without a
  passphrase and encrypts with age.
- **Backend gate:** `keystore-restore` refuses `ERR_KS_BACKEND_MISMATCH` when the current backend
  (see `keystore-info`) differs from the one recorded at backup time, because the keys would not
  decrypt under a different KeyMint root.
- **Screen lock:** the keystore also holds the key behind the screen lock. The whole swap only happens
  when that key is the same in the vault and on the device, checked at the call and again at boot.
- **Reversible + boot-applied:** before anything changes it snapshots the current keystore to
  `.keystore_rollback/` (never auto-removed), verifies the staged db opens (`PRAGMA integrity_check`),
  and arms a swap that `post-fs-data.sh` applies on the next boot BEFORE keystore2 opens the db
  (overwriting it live would corrupt it). The op finishes `WARN_KS_REBOOT`. Reboot to apply.
  When the backup is encrypted, the rollback snapshot is encrypted with the same passphrase.
- **Proactive safeguards:** `keystore-safeguard` (run at boot by `service.sh`, opt-out config
  `keystore_safeguard=false`) keeps a local, root-only, keep-last-N known-good snapshot, deduped by
  sha, so a mistake made OUTSIDE VDBackup (a backend switch) is undoable via `keystore-safeguard-restore`
  without having made a manual vault backup first. Same doctrine as the `ssaid`/`packages.xml` `.bak`
  safety copies, which `xml_edit` already writes before every system-XML edit.

### `update-check`

`update-check` reports whether a newer version of the module has been published, so an agent
(or the WebUI) can surface it. It is a **read verb that returns immediately**: it is **not**
detached, so there is no `opid` to poll. The WebUI calls it from **Check for updates** and on its
own when it opens, at most once an hour. It fetches the module's published update manifest (the
`updateJson` URL from `module.prop`) with the bundled `curl`, or `rclone` when that fails, over a
root-side HTTP request, this runs outside the WebView, so it is not subject to the WebUI CSP, and
compares the published `versionCode` with the installed one. The only argument is an optional
`timeout` in seconds (default 20).

On success it returns:

| Field | Type | Meaning |
|-------|------|---------|
| `ok` | bool | `true` |
| `current_version` | string | the installed versionName |
| `current_code` | int | the installed versionCode |
| `latest_version` | string | the published versionName |
| `latest_code` | int | the published versionCode |
| `update_available` | bool | `true` when `latest_code` is greater than `current_code` |
| `zipUrl` | string | the published zip URL |
| `changelog` | string | the published changelog URL |
| `notes` | string | the release notes |

If there is no `updateJson` URL, the network request fails, or the manifest cannot be parsed, it
returns `{"ok":false,"code":"ERR_UPDATE_CHECK"}`.

`update-check` only **reports** availability and release notes. The update itself is performed by
the module's own updater (the **Updates** tab) or by your root manager (KernelSU / APatch /
Magisk) through the module's `updateJson`, never by this verb.

## Safety rails your agent must respect

- **`ssaid` is strictly opt-in (default off).** It backs up / restores the device
  ANDROID_ID by rewriting a system file, a restore applies only after a reboot, and
  the previous file is always saved first for rollback. Only send `"ssaid": true`
  on a direct, deliberate user request, never by default.
- **Mutating actions (restore, delete, import) are destructive** and are logged to a
  local audit trail (`logs/audit.jsonl`). Restore is faithful (wipe-then-extract), so
  it reverts the app to the backup's exact state. Confirm intent before you call them.
- **`system_settings` is opt-in and destructive, exactly like `ssaid`.** Restoring it
  overwrites device-wide settings, so send it only on a direct user request, it is gated
  by explicit consent and recorded in the audit trail.
- **Restore is idempotent.** Raw provider restores (messages/contacts/wifi/bluetooth/
  calendar) **replace** rather than merge, the provider data is wiped and the archive is
  extracted over it, so re-restoring the same backup cannot duplicate rows. `dns` and
  `system_settings` are re-applied with idempotent `settings put`.
- **Archive extraction is guarded against path traversal.** Restore runs as root, so
  each archive (restore, import, special-restore, path-restore) is checked before it is
  extracted and before the data it replaces is wiped: one whose members use absolute paths or
  contain `..` is rejected with `ERR_UNSAFE_ARCHIVE`. A tampered archive can never escape its
  target directory.
- **Never weaken** preservation (SELinux/uid/gid/modes/xattr) or the APK rule (APKs
  are always compressed, never encrypted unless `encrypt_apk` is set).
- Treat the JSON output as the source of truth, check `ok`/`code`, poll `progress`,
  and surface `ERR_*` codes rather than guessing.

See [ARCHITECTURE.md](ARCHITECTURE.md) and
[FILE-STRUCTURE.md](FILE-STRUCTURE.md) for the internals.

<!-- doc-footer -->

---

> _This documentation was generated with Claude (Anthropic) and is maintained by VD171. Corrections and improvements are welcome, see [CONTRIBUTING.md](../CONTRIBUTING.md)._
