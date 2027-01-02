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

> **Languages:** [English](../AI-AGENTS.md) · [العربية](../ar/AI-AGENTS.md) · [Čeština](../cs/AI-AGENTS.md) · [Deutsch](../de/AI-AGENTS.md) · [Español](../es/AI-AGENTS.md) · [فارسی](../fa/AI-AGENTS.md) · Français · [हिन्दी](../hi/AI-AGENTS.md) · [Bahasa Indonesia](../id/AI-AGENTS.md) · [Italiano](../it/AI-AGENTS.md) · [日本語](../ja/AI-AGENTS.md) · [한국어](../ko/AI-AGENTS.md) · [Nederlands](../nl/AI-AGENTS.md) · [Polski](../pl/AI-AGENTS.md) · [Português](../pt/AI-AGENTS.md) · [Русский](../ru/AI-AGENTS.md) · [Svenska](../sv/AI-AGENTS.md) · [ไทย](../th/AI-AGENTS.md) · [Türkçe](../tr/AI-AGENTS.md) · [Українська](../uk/AI-AGENTS.md) · [Tiếng Việt](../vi/AI-AGENTS.md) · [中文](../zh/AI-AGENTS.md)

---

# Piloter VDBackup depuis un agent IA

VDBackup est conçu pour qu'un assistant ou un agent IA puisse administrer **tout** le contenu et
toutes les actions du module sans interface, de la même manière qu'une personne le fait via la WebUI. La
WebUI n'est qu'un client d'une petite API JSON, votre agent en est un autre. Utilisez l'API,
ne grattez pas la WebUI.

## Le contrat

Tout passe par un point d'entrée unique, exécuté en root sur l'appareil :

```
sh /data/adb/modules/vdbackup/scripts/helper.sh <verb> <base64(JSON-args)>
```

- Les arguments forment un seul objet JSON, **encodé en base64**, passé comme un unique jeton argv.
- La commande affiche **un seul objet JSON** sur stdout : `{"ok":true,...}` ou
  `{"ok":false,"code":"ERR_...","message":"..."}`. Analysez-le, ne grattez jamais le texte.
- Les opérations longues (`backup`, `restore`, `import` et tout autre verbe que le tableau
  ci-dessous montre renvoyant `{ok,opid}`) répondent `{"ok":true,"opid":"..."}` immédiatement et
  s'exécutent **détachées** (elles survivent à la disparition de l'appelant/de la WebUI). Interrogez
  leur progression, elles ne sont pas terminées quand l'appel revient.
- `progress` et `cancel` prennent le **base64 de la chaîne opid brute**, pas un objet JSON.
- Une restauration terminée peut porter un `warn` non fatal à côté de `ok:true` :
  `WARN_KEYSTORE_SECRETS` (une clé KeyStore ou un compte de l'application n'a pas pu être ramené,
  l'utilisateur devra peut-être se reconnecter) ou `WARN_KEYSTORE_BACKEND_CHANGED` (le backend
  KeyStore/KeyMint a changé depuis la sauvegarde, donc ces secrets sont assurément perdus).
  Montre-le, ne le traite pas comme un échec.
  `WARN_ACCESS_NOT_RESTORED` signifie que l'application est revenue, mais qu'Android a refusé de lui rendre l'accès aux notifications ou à l'accessibilité, l'utilisateur doit donc le réactiver.
- Chaque opération se termine par un résultat. Une opération annulée finit avec `done:true`,
  `ok:false` et `ERR_CANCELLED`, et une opération dont le worker est mort (tué par le système, par
  exemple) finit avec `ERR_WORKER_DIED`.

Un petit utilitaire pour votre shell :

```sh
b64() { printf '%s' "$1" | base64 -w0; }
H=/data/adb/modules/vdbackup/scripts/helper.sh
sh "$H" backup "$(b64 '{"package":"com.example.app","mode":"full"}')"
```

Pour le piloter depuis un poste de travail, exécutez cela via votre canal root habituel vers l'appareil
(adb shell en root, ou une configuration SSH-vers-root). Le module livre des binaires empaquetés, donc
une fois installé il n'a besoin d'**aucun accès internet** pour la sauvegarde/restauration locale, seules les
destinations cloud (`rclone`/`restic`/ssh) communiquent avec le réseau.

## Verbes

| Verbe | Args (JSON) | Renvoie |
|------|-------------|---------|
| `ping` | `{}` | `{ok,version,abi,crypto_ok}` (`crypto_ok` = les outils nécessaires au chiffrement par phrase secrète sont présents) |
| `overview` | `{user?}` | `{ok:true,apps,instances,path_backups,jobs,backups_size,free,total}` comptes (tailles en octets) : applications avec sauvegardes, total des instances de sauvegarde, sauvegardes de chemin autonomes, tâches planifiées, taille totale des sauvegardes, et l'espace libre/total du système de fichiers des sauvegardes. Non détachée, retourne immédiatement, utilisée par l'aperçu d'accueil de la WebUI. |
| `config-get` | `{}` | l'objet de configuration brut, sans enveloppe `ok` (`{}` tant qu'aucune n'est enregistrée) |
| `config-set` | l'objet de configuration, ou seulement les clés à changer | `{ok,saved}` fusionne dans la configuration enregistrée, donc les clés omises sont conservées. Les listes et les tables par application `app_items`, `app_tags` et `app_note` sont remplacées en bloc, envoyez-les donc complètes : une entrée omise est supprimée |
| `keygen` | `{}` | `{ok,created,public}` ou `{ok,exists,public}` crée la paire de clés `age` de l'appareil, qui ne sert qu'à sceller le listage des sauvegardes chiffrées sur l'appareil. Les sauvegardes elles-mêmes sont chiffrées avec une phrase secrète, et la paire de clés est créée d'elle-même au premier besoin |
| `list-apps` | `{user?}` | `{ok,source,apps:[{package,label,system,versionCode}]}`. Quand le helper du framework est indisponible (`source:"shell"`), chaque entrée se limite à `{package,base}` |
| `installed-packages` | `{}` | `{ok,packages}` noms des paquets installés pour n'importe quel utilisateur Android, en un seul appel rapide. Si une liste ne peut pas être lue, l'appel entier échoue |
| `icon` | `{package,user?,vc?}` | `{ok,package,icon}` (PNG base64, en cache par package+`vc`) |
| `backup` | voir ci-dessous | `{ok,opid}` (détaché) |
| `restore` | voir ci-dessous | `{ok,opid}` (détaché) |
| `import` | `{from,ref,password,salt,user}` | `{ok,opid}` (détaché) |
| `import-scan` | `{from,path}` | `{ok,from,backups:[...]}` |
| `progress` | base64(opid) | le `progress-<opid>.json` en direct |
| `cancel` | base64(opid) | `{ok,cancelled}` |
| `list-ops` | `{}` | `{ok,ops:[...]}` (se rattache après reconnexion) |
| `icons` | `{user?,items:[{package,vc}]}` | `{ok,icons:{<package>:<b64>}}` version par lot de `icon`, les packages sans icône sont omis |
| `list-backups` | `{package?,user?}` | `{ok,backups:[{ref,package,label,versionName,versionCode,created_at,mode,note,tags,pinned,encrypted,locked,items}]}` (`encrypted` = les métadonnées sont scellées, `locked` = chiffré et cet appareil ne peut même pas lire le stub de listage, p. ex. une sauvegarde venant d'un autre appareil, elle se restaure quand même avec la phrase secrète). Une entrée Mirror porte aussi `dest`. `keystore_secrets` et `keystore_backend` indiquent si l'application garde des secrets KeyStore et sur quel backend |
| `backup-index` | `{user?}` | `{ok,index:{<package>:<versionCode>}}` une carte rapide du versionCode le plus récent par package pour le badge et le filtre de l'onglet Applications, sans le coût d'un `list-backups` complet, un miroir (pas de versionCode dans le nom de son dossier) correspond à `0`, que l'UI traite comme sauvegardé, jamais comme une version obsolète |
| `note-set` | `{ref,note?,tags?}` | `{ok}` définit ou efface le nom personnalisé d'une sauvegarde (`note`) et les `tags` libres, stocké dans un fichier annexe qui voyage avec la sauvegarde, interrogeable depuis `list-backups`. La `ref` doit se trouver dans le magasin interne ou dans une destination locale configurée |
| `pin-set` | `{ref,pinned}` | `{ok,pinned}` épingle ou désépingle une sauvegarde pour que la rétention (`prune`) ne la supprime jamais, un marqueur `.pinned` dans le dossier de la sauvegarde qui voyage avec elle à l'export/import, mêmes règles de `ref` que `note-set` |
| `list-users` | `{}` | `{ok,users:[{id,name}]}` utilisateurs Android de l'appareil (multi-utilisateur). |
| `list-dirs` | `{path, files?}` | `{ok,path,parent,dirs:[...],files?:[...]}` sous-dossiers d'un chemin (le sélecteur de fichier/dossier), passez `files:true` pour lister aussi les fichiers, pour les entrées qui sélectionnent un fichier. |
| `make-dir` | `{path, name}` | `{ok,path}` crée un sous-dossier dans un chemin de stockage (l'action Nouveau dossier du sélecteur), confiné au stockage, refuse un nom contenant une barre oblique. |
| `path-list` | `{user?}` | `{ok,backups:[{ref,source,created_at,encryption,compression,encrypted,locked}]}` sauvegardes autonomes de dossier/fichier. |
| `provenance` | `{}` | manifeste d'audit des binaires fournis (`PROVENANCE.json`). |
| `backup-info` | `{ref,password?}` | `{ok,...}` tous les détails d'une sauvegarde (version, source d'installation, état, date, mode, taille, items, nombres de permissions, appareil, `keystore_secrets`, `keystore_backend`). Pour une sauvegarde chiffrée, il renvoie `encrypted:true`, `unlocked:false` et seulement les champs de niveau stub. Passez la phrase secrète dans `password` pour lire les détails scellés sans restaurer (`unlocked:true`, ou `ERR_CRYPTO_PASS` quand elle est erronée). `keystore_secrets` = l'application garde des secrets derrière une clé Android KeyStore qu'aucune sauvegarde ne peut emporter, `keystore_backend` = la signature du backend KeyStore/KeyMint au moment de la sauvegarde |
| `keystore-info` | `{}` | `{ok,backend}` la signature du backend KeyStore/KeyMint actif (p. ex. `teesim:77+trickystore`, ou `stock`). Changer de backend invalide toute clé créée sous l'ancien, donc les applications ayant des secrets adossés à KeyStore (connexions) sont déconnectées, sers-toi de ceci pour montrer à l'utilisateur ce dont ces secrets dépendent. |
| `backup-icon` | `{ref}` | `{ok,icon}` PNG base64 depuis le manifeste (fonctionne quand l'application est désinstallée) |
| `backup-icons` | `{refs:[...]}` | `{ok,icons:{<ref>:<b64 or "">}}` `backup-icon` par lots, `""` = pas d'icône, refs inconnues omises |
| `delete-backup` | `{ref,force?}` | `{ok,deleted}` (ref doit être sous le répertoire des sauvegardes). Refuse avec `ERR_BASE_IN_USE` si des sauvegardes différentielles reposent dessus, `force:true` la supprime quand même. |
| `prune` | `{package,user?,keep}` | `{ok,pruned:[...]}` garde les N plus récentes d'un package. Agit uniquement sur le magasin interne : les sauvegardes conservées sur une autre destination locale ou un remote ne sont jamais élaguées. Les sauvegardes épinglées, et une Full dont une Differential a encore besoin, sont toujours gardées |
| `integrity-sweep` | `{user?}` | `{ok,opid}` (détaché) revérifie chaque sauvegarde d'application Full et Differential stockée, ainsi que les sauvegardes spéciales, de dossiers, de /data/adb et du coffre KeyStore, dans le magasin interne et dans les destinations locales. Pour une sauvegarde en clair, les archives sont re-hachées et comparées aux sommes de contrôle enregistrées à l'écriture, et les APK, qui n'ont pas de somme enregistrée, sont testés pour détecter tout dommage. Une sauvegarde chiffrée (sans phrase secrète) est contrôlée pour les fichiers vides, et pour les archives de données manquantes quand c'est cet appareil qui l'a faite. Les Mirrors ne sont pas couverts. En lecture seule, se termine toujours ok, le décompte atterrit dans `sweep_result.json`, lisez-le avec `sweep-result` |
| `sweep-result` | `{}` | `{ok,result}` le décompte du dernier balayage d'intégrité (`{checked,ok,failed:[{package,backup,problem}]}`), ou `result:null` si aucun n'a été exécuté |
| `log-read` | `{limit?}` | `{ok,entries:[...]}` journal d'audit, les plus récentes d'abord |
| `log-export` | `{user?}` | `{ok:true,path}` (chemin absolu d'un `.txt` écrit sous le répertoire des sauvegardes) ou `{ok:false,code:"ERR_LOG_EXPORT"}`. Écrit un en-tête build/appareil, les 200 dernières entrées d'activité ainsi que les journaux d'opération et les instantanés de progression les plus récents dans un seul fichier texte visible par l'utilisateur, pour un rapport de bug. Les noms d'applications, les destinations et les chemins sont masqués. Non détachée, retourne immédiatement. |
| `log-clear` | `{}` | `{ok,cleared}` efface le journal d'activité (`audit.jsonl`), en gardant une seule empreinte qui enregistre l'effacement et sa date, de sorte que l'effacement est lui-même auditable |
| `special-categories` | `{user?}` | `{ok,categories:[{id,available}]}` (messages/rcs/contacts/wifi/bluetooth/calendar/wallpaper/dns/system_settings, la dernière étant aussi marquée `opt_in`) |
| `special-backup` | `{categories,compression?,encrypt_data?,password?,portable?,system_settings?,dest?,user?}` | `{ok,opid}` sauvegarde à l'échelle du système (détaché). `dest` peut être une destination locale telle qu'une carte SD, une destination cloud est refusée avec `ERR_DEST_INCOMPAT` et un volume amovible non monté avec `ERR_DEST_AUTH`. La catégorie `system_settings` exige aussi `system_settings:true`, voir ci-dessous |
| `special-restore` | `{ref,confirm:true,categories?,password?,system_settings?,user?}` | `{ok,opid}` (redémarrage requis, `confirm` le conditionne). Restaure vers l'utilisateur pour lequel la sauvegarde a été faite, `user` ne sert que si la sauvegarde n'en enregistre aucun |
| `special-list` | `{user?,dest?}` | `{ok,backups:[{ref,created_at,categories,encrypted,locked}]}` le magasin interne, ou la destination locale nommée dans `dest` |
| `special-import` | `{ref,categories?,password?,user?}` | `{ok,opid}` (détaché) FUSION entre appareils des annexes `sms`/`calls`/`calendar` d'une sauvegarde spéciale (interne ou sur une destination locale) dans les fournisseurs en service via `content insert`, additive donc elle peut dupliquer des lignes. Une ligne dont le texte porte un saut de ligne, ou que le fournisseur refuse, est ignorée et comptée. `contacts` n'apporte que le journal d'appels, les fiches de contacts et `rcs` ne sont pas pris en charge et sont signalés comme tels, le décompte par catégorie atterrit dans `import_result.json`, lisez-le avec `import-result` |
| `import-result` | `{}` | `{ok,result}` le décompte du dernier special-import entre appareils (`{imported:[{category,status,count,skipped}]}`, `status` vaut `imported`, `locked`, `unsupported` ou `no_calendar`), ou `result:null` si aucun n'a été exécuté |
| `path-backup` | `{path,compression?,encrypt_data?,password?,dest?,user?}` | `{ok,opid}` sauvegarde n'importe quel chemin absolu en `tar.zst`+`manifest.json` sous `.paths/` (détaché). Elle est chiffrée quand `encrypt_data` vaut true ou qu'un `password` est envoyé |
| `path-restore` | `{ref,confirm:true,password?}` | `{ok,opid}` restaure une sauvegarde de chemin vers son emplacement d'origine (`confirm` le conditionne, détaché) |
| `adb-list` | `{path?}` | `{ok,path,entries:[{name,type,size,has_children}]}` un niveau paresseux de l'arbre /data/adb (par défaut `/data/adb`), pour le sélecteur. |
| `adb-du` | `{path}` | `{ok,path,size}` taille récursive en octets d'un sous-arbre /data/adb, à la demande. |
| `adb-backup` | `{paths?,exclude?,compression?,encrypt_data?,password?,dest?}` | `{ok,opid}` sauvegarde /data/adb, complet (omettre `paths`) ou les sous-chemins choisis, avec une fidélité SELinux/propriétaire par fichier, sous `.adb/` (détaché) |
| `adb-restore` | `{ref,paths?,confirm:true,password?}` | `{ok,opid}` restaure une sauvegarde /data/adb PAR-DESSUS l'arbre vivant, complet ou sous-chemins choisis, en conservant le contexte de chaque fichier (jamais un chcon global), `confirm` le conditionne (détaché) |
| `adb-backups` | `{}` | `{ok,backups:[{ref,created_at,mode,paths,encryption,encrypted,locked}]}` les sauvegardes du système de fichiers /data/adb. |
| `adb-index` | `{ref,password?}` | `{ok,lines:[...]}` la liste de fichiers détaillée stockée d'une sauvegarde, pour le sélecteur d'arbre de restauration. Une sauvegarde chiffrée scelle aussi cette liste, il faut donc le `password`. |
| `keystore-backup` | `{password}` | `{ok,opid}` prend un instantané du KeyStore de l'appareil (`/data/misc/keystore`) + la crypto du backend KeyMint actif comme une unité, TOUJOURS chiffré par phrase secrète (matériel de clé brut), sous `.keystore/` (détaché). Matériel de récupération de l'appareil pour que les connexions d'applications liées à KeyStore puissent survivre à un wipe. |
| `keystore-restore` | `{ref,confirm:true,password}` | `{ok,opid}` restaure un coffre. Refuse avec `ERR_KS_BACKEND_MISMATCH` si le backend a changé (les clés ne se déchiffreraient pas), prend un instantané du keystore actuel pour le retour en arrière, et applique l'échange au PROCHAIN redémarrage (post-fs-data, avant que keystore2 ouvre la db). Se termine par `WARN_KS_REBOOT`. Avec un autre verrouillage de l'écran ou une autre installation, seules les clés des applications installées reviennent, à chaud, et l'opération se termine par `WARN_KS_APPS`, ou par `ERR_KS_OTHER_LOCK` quand le coffre ne sait pas à quelle application appartient chaque clé. `confirm` le conditionne (détaché). |
| `keystore-backups` | `{}` | `{ok,backend,backups:[{ref,created_at,keystore_backend,sha256}]}` les sauvegardes de coffre locales + le backend en cours d'exécution maintenant. |
| `keystore-safeguard` | `{}` | `{ok,saved\|skipped}` crée un instantané proactif, local, root-seulement, keep-last-N de bon état connu du keystore (+ crypto du backend), dédupliqué par sha. Exécuté au démarrage par `service.sh`, désactivable via la config `keystore_safeguard=false`, profondeur via `keystore_safeguard_keep` (3 par défaut). |
| `keystore-safeguards` | `{}` | `{ok,backend,safeguards:[{ref,ts,backend,size}]}` les copies de protection (la plus récente en premier). |
| `keystore-safeguard-restore` | `{ref,confirm:true}` | `{ok,opid}` restaure une copie de protection (même garde-fou de backend + retour en arrière + application au démarrage que `keystore-restore`). Se termine par `WARN_KS_REBOOT` (détaché). |
| `keystore-app-check` | `{package,user?}` | `{ok,keystore}` pré-vérification en lecture seule : si une application installée conserve des secrets adossés à KeyStore (un marqueur `shared_prefs` ou une clé `keystore2` pour son uid), afin que le dialogue de sauvegarde puisse avertir avant la sauvegarde, pas seulement dans les détails de la sauvegarde après. |
| `sysmount-status` | `{}` | `{ok,nomount,nm,ksu,live_capable,metamodule}` (`metamodule` = le métamodule de montage actif, vide quand aucun n'a été trouvé) |
| `sysmount-add` / `sysmount-del` / `sysmount-list` | `{package,priv?,force?}` | monte une application installée en tant qu'application système (sous-module systemless, en direct via NoMount sinon au prochain démarrage), `priv:true` la sert depuis `/system/priv-app` et écrit automatiquement sa liste d'autorisation privapp-permissions. `sysmount-add` renvoie `{ok,package,location,live,reboot_needed,install_source,install_source_opid,privapp_perms,hide_hint}` et efface aussi la source d'installation enregistrée de l'application. Renvoie `ERR_SYSMOUNT_BUSY` pendant qu'une autre modification de montage est en cours, et `ERR_ALREADY_MOUNTED` (avec `by` et `sub`) quand le paquet est déjà monté dans le conteneur partagé, passez `force:true` pour le remplacer. `sysmount-del` retire un montage et, quand c'était le dernier, autodétruit le conteneur de montage vide (`container_removed:true`) (`sysmount-list`: `{ok,mounts:[{package,sub}]}`) |
| `sysmount-verify` | `{package?}` | `{ok,verifies:[{package,sub,ctx_ok,mounted_system,reboot_pending,healthy}]}` santé de chaque montage (tous, ou un seul) : `ctx_ok` est l'étiquette SELinux `system_file` dont PMS a besoin, `mounted_system` indique si PMS le sert déjà depuis `/system`, `reboot_pending` est l'attente d'un redémarrage. La source d'installation (signe révélateur) est vérifiée par `install-source-status` |
| `sysmount-gc` | `{}` | `{ok,container_removed}` auto-réparation : supprime le conteneur de montage s'il ne reste aucun montage (p. ex. l'utilisateur a supprimé les applications montées à la main). S'exécute au démarrage et est appelable depuis l'UI |
| `hma-status` | `{packages:[...]}` | `{ok,hma_installed,config,results:[{package,hidden}]}` en lecture seule : les paquets donnés sont-ils configurés pour être cachés dans HMA-OSS? Un paquet est `hidden` s'il figure dans l'`appList` d'un modèle de liste noire ou dans une `extraAppList` par cible de la configuration en direct. Ne change jamais HMA-OSS (le masquage reste le travail de l'utilisateur), sert à vérifier et à relancer, pas à agir |
| `sysmount-migrate` | `{}` | `{ok,migrated}` unique, idempotent : déplace les montages de l'ancien module propre à chaque outil vers le module de flotte partagé `vdsysmount` (les deux modules VD montent ici). Les transitions NoMount sont en direct, un métamodule de superposition prend le prochain redémarrage (l'ancien module est marqué pour suppression). S'exécute au démarrage |
| `sysmount-apk` | `{apk,splits?,priv?,package?,force?}` | monte un fichier APK chargé de côté directement en tant qu'application système sans l'installer d'abord (`splits` est un tableau de chemins d'APK fractionnés montés aux côtés de la base, `force:true` remplace un montage existant, sinon renvoie `ERR_ALREADY_MOUNTED` avec `by` et `sub`) (pas de pm-install, pas d'entrée dans /data), un montage frais n'enregistre aucune source d'installation, il paraît donc intégré, `priv:true` la sert depuis `/system/priv-app` mais ne génère PAS automatiquement de liste d'autorisation privapp-permissions (le paquet n'est pas installé d'abord), le dossier de montage est nommé d'après `package` quand il est fourni, sinon d'après le nom de base de l'APK. Renvoie `{ok,folder,location,live,reboot_needed,privapp_autogen,hide_hint}`, `hide_hint` demande à l'UI de suggérer de cacher la nouvelle application système avec HMA-OSS et son chemin de montage avec SUSFS |
| `install-source-status` | `{package}` | `{ok,installer,initiating,originating,package_source,system,system_mounted,is_tell}` la source d'installation en direct d'une application et si elle est un signe révélateur (une application système portant encore un installateur de store), en lecture seule, identique pour chaque utilisateur |
| `install-source` | `{package,mode:"clear"\|"store",installer?}` | `{ok,opid}` définit ou efface la source d'installation enregistrée d'une application installée (détaché). `clear` lui donne l'air d'une application système, `store` règle l'installateur et le paquet d'origine sur le Play Store. La base de données des paquets est sauvegardée d'abord, prend effet après un redémarrage |
| `verifier-health` | `{}` | `{ok,package_verifier_enable,user_consent,adb_installs,is_tell}` rapport en lecture seule des réglages du vérificateur d'installation, `is_tell` est vrai quand le réglage hérité `package_verifier_enable` est présent et différent de `1` (un signe révélateur de fidélité qu'une ancienne build a pu laisser), nettoyable vers l'état absent d'origine |
| `verifier-clean` | `{}` | `{ok,cleaned}` déclenché par l'utilisateur uniquement (jamais automatique) : supprime le réglage hérité résiduel `package_verifier_enable` pour qu'il revienne à l'état absent d'origine, les réglages modernes sont laissés intacts |
| `companion-status` / `companion-install` | `{}` | statut du compagnon Google Drive `{ok,installed,bundled,versionCode}` / installation à la demande `{ok,installed,hma}` |
| `telegram-check` | `{}` | `{ok,is_auth}` état de la session Telegram, avec en plus le compte et le canal une fois connecté. `is_auth:true` signifie connecté, `ok:true` seul ne suffit pas |
| `telegram-send-code` / `telegram-sign-in` | `{phone}` / `{phone,code,password?}` | connexion Telegram, `sign-in` renvoie `2FA_REQUIRED` si le compte a la 2FA et qu'il manque `password` |
| `telegram-logout` | `{}` | `{ok,loggedout}`, ferme la session Telegram |
| `telegram-list` | `{}` | `{ok,backups:[{message_id,name,size,date}]}`, sauvegardes stockées dans le canal Telegram (les noms sont `<pkg>__<ts>_<vc>.vdb.tar`) |
| `telegram-pull` | `{message_id,name,user?}` | `{ok,opid}` télécharge une sauvegarde Telegram vers le stockage local (détaché), elle se restaure ensuite par le flux `restore` normal |
| `telegram-delete` | `{message_id}` | `{ok,deleted:[...]}` supprime une sauvegarde du canal Telegram par `message_id` (lot : séparés par des virgules) |
| `rclone-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,rref,package,tsvc,kind?,name?}]}` sauvegardes Full stockées uniquement en remote sur une destination rclone (`dest` est l'id de la destination, `rref` est `<pkg>/<ts_vc>`). Un Mirror y apparaît avec `mode:"mirror"`, son `user` et le package comme `rref`. Une destination encore sans sauvegarde renvoie une liste vide, une destination en échec renvoie `ERR_DEST_UNREACH`, `ERR_DEST_TIMEOUT`, `ERR_DEST_AUTH` (connexion refusée), `ERR_DEST_DENIED` ou `ERR_DEST_PATH`. `timeout` est en secondes (30 par défaut) |
| `rclone-pull` | `{dest,rref,user?}` | `{ok,opid}` télécharge une sauvegarde rclone stockée uniquement en remote vers le stockage local (détaché), elle se restaure ensuite par le flux `restore` normal |
| `rclone-delete` | `{dest,rref}` | `{ok,deleted}` supprime une sauvegarde d'un remote rclone, `rref` doit être exactement `<pkg>/<ts_vc>`. Pour supprimer un Mirror, envoyez `{dest,rref:"<pkg>",mode:"mirror",user?}` |
| `snapshot-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,snapshot,sid,package,tsvc,host,user,size}]}` instantanés restic que cet outil a créés sur une destination restic (`dest` est l'id de la destination, `snapshot` est l'id court restic, `package` provient du tag par package de l'instantané). La WebUI les fusionne avec les listes rclone et Drive |
| `gdrive-list` | `{dest}` | `{ok,dest,backups:[{dest,rref,package,tsvc,folder}]}` sauvegardes Full stockées sur une destination Google Drive (via l'application compagnon), `rref` est `<pkg>/<ts_vc>` et `folder` est l'id du dossier Drive que `gdrive-pull`/`gdrive-delete` prennent, ou `{ok:false,code:"ERR_DRIVE"}` |
| `gdrive-pull` | `{dest,rref,folder,user?}` | `{ok,opid}` (détaché) télécharge une sauvegarde Drive uniquement distante vers le stockage local (`rref` est `<pkg>/<ts_vc>`, `folder` est l'id du dossier Drive issu de `gdrive-list`), elle se restaure ensuite par le flux `restore` normal |
| `gdrive-delete` | `{dest,folder}` | `{ok,deleted}` supprime une sauvegarde d'une destination Google Drive par son id de dossier Drive `folder` |
| `dests-list` / `dest-add` / `dest-test` / `dest-del` | `{}` / `{id,type,...}` / `{id,timeout?}` / `{id,force?}` | gestion des destinations. `type` vaut `local` (`path`), `rclone` (`remote`, `path?`), `restic` (`repo`, `password`), `gdrive` (`path?`) ou `telegram` (`path?` = nom ou id du canal). `dests-list` renvoie `{ok,dests:[...]}`, `dest-add` renvoie `{ok,saved,removable}` (`removable:true` = une carte SD ou clé USB non chiffrée), `dest-test` renvoie `{ok,reachable}`, et `dest-del` refuse avec `ERR_DEST_HAS_BACKUPS` une destination locale qui contient encore des sauvegardes d'applications, sauf avec `force:true` |
| `remote-add` / `remote-list` / `remote-del` | `{name,backend,params:{...}}` | gestion des remotes rclone (crée l'entrée `rclone.conf` que pointe une destination `type:"rclone"`), `backend` peut être n'importe quel backend rclone, sans liste blanche (`{ok,name,backend}` / `{ok,remotes:[{name,type}]}` / `{ok,deleted}`) |
| `remote-authorize` | `{backend,client_id?,client_secret?}` | `{ok:true,url}` (le moteur a déjà ouvert le navigateur du téléphone sur cette URL de consentement via un intent VIEW Android) ou `{ok:false,code:"ERR_AUTHORIZE"}`. Lance `rclone authorize <backend>` sur un serveur de rappel local (`127.0.0.1:53682`) pour l'OAuth sur l'appareil. |
| `remote-authorize-poll` | `{}` | `{ok:true,done:false,url}` pendant l'attente, `{ok:true,done:true,token}` une fois que l'utilisateur a consenti (le `token` à passer à `remote-add`), ou `{ok:false,code:"ERR_AUTHORIZE"}`. |
| `remote-authorize-cancel` | `{}` | `{ok:true,cancelled:true}`, arrête une autorisation en attente. |
| `cloud-status` | `{}` | `{ok,rclone,restic,fetchable,size}` (si les binaires `rclone`/`restic` sont présents, si cette édition `lite` peut les récupérer, taille du téléchargement en octets) |
| `cloud-fetch` | `{}` | `{ok,opid}` (détaché) télécharge+vérifie+installe l'addon `rclone`/`restic` sur une édition `lite` |
| `schedule-set` / `schedule-list` / `schedule-delete` | voir ci-dessous | tâches planifiées (une sauvegarde ou une restauration, ciblant une seule application, un ensemble, ou toutes les applications) (`{ok,job}` / `{ok,jobs:[...]}` / `{ok,deleted}`) |
| `scheduler-tick` | `{}` | `{ok,now,checked,ran,auto}` exécute les tâches dues + applique la rétention + l'observateur de sauvegarde automatique (le battement de cœur au démarrage appelle ceci). Renvoie `{ok,skipped:"ce_locked"}` avant le premier déverrouillage |
| `update-check` | `{timeout?}` | `{ok,current_version,current_code,latest_version,latest_code,update_available,zipUrl,changelog,notes}` (non détaché, retourne immédiatement, `ERR_UPDATE_CHECK` en cas d'échec, voir ci-dessous) |
| `backup-batch` | `{packages:[...], ...backup args}` | `{ok,opid}` (detached) sauvegarde plusieurs applications en une op détachée, la progression porte `n`/`of`. Un échec par application n'arrête pas le lot. |
| `restore-batch` | `{refs:[...],batch_password?,ssaid_pkgs?, ...restore args}` | `{ok,opid}` (détaché) restaure plusieurs sauvegardes en une op détachée, la progression porte `n`/`of`. Un échec par application n'arrête pas le lot. `batch_password` est essayé sur les applications dont la phrase secrète enregistrée ne fonctionne pas, `ssaid_pkgs` liste les seules applications dont le SSAID est restauré. |
| `list-volumes` | `{}` | `{ok,volumes:[{path,removable,id?}]}` volumes de stockage pour le sélecteur de dossiers : interne plus carte SD / USB amovible. |
| `config-export` | `{password,dest?}` | `{ok,opid}` (détaché) exporte config, tâches, destinations, identifiants et clés vers un seul fichier chiffré par phrase secrète, sous `.export/` dans le dossier des sauvegardes, ou dans la destination locale nommée dans `dest` (une destination cloud est refusée). La connexion Telegram n'est pas incluse. |
| `config-import` | `{ref,password}` | `{ok,opid}` (détaché) fusionne un fichier de config exporté dans cet appareil. Les entrées de même nom sont remplacées par celles importées, tout le reste est conservé. La clé de chiffrement propre à cet appareil reste en place, et celle importée s'y ajoute. |
| `config-exports` | `{dest?}` | `{ok,exports:[{ref,name,size}]}` liste les fichiers de config chiffrés disponibles à l'import. |
| `wipe-credentials` | `{}` | `{ok,wiped}` supprime toutes les connexions enregistrées : mots de passe des destinations, phrases secrètes par défaut, remotes rclone, session Telegram et clé de chiffrement de l'appareil. Destinations, tâches et sauvegardes restent. |
| `reset-data` | `{config?,backups?}` | `{ok,reset}` repart de zéro, de façon irréversible (la WebUI demande une confirmation explicite). Il ne supprime que l'état propre du module, ses identifiants et ses dossiers de sauvegarde locaux. Il ne touche jamais à ce qui est stocké sur un remote cloud. `backups:true` supprime les dossiers de sauvegarde locaux. `config:true` supprime la configuration, les destinations, les tâches, les clés et les identifiants de ce module, y compris les connexions rclone et la session Telegram enregistrées sur cet appareil. `reset` nomme ce qui a été effacé |
| `pass-set-global` | `{password}` | `{ok,set}` enregistre (ou, avec un `password` vide, efface) la phrase secrète de sauvegarde par défaut globale, root-seulement et écriture-seulement, la valeur n'est jamais renvoyée, `set` indique si une phrase est désormais enregistrée |
| `pass-set-app` | `{package,password}` | `{ok,set}` enregistre ou efface une phrase secrète par défaut par application (un `password` vide l'efface), utilisée pour ce package quand aucune phrase secrète explicite n'est fournie |
| `pass-status` | `{package?}` | `{ok,global,app}` si une phrase secrète par défaut globale est enregistrée et, quand `package` est fourni, si cette application a la sienne, des booléens seulement, jamais la phrase secrète elle-même |
| `log-prune` | `{}` | `{ok,pruned}` élague les journaux d'ops terminées depuis longtemps, limite le journal d'audit et supprime les icônes obsolètes (le service de démarrage l'appelle). |
| `sanitize` | `{}` | `{ok,sanitized}` réaffirme la visibilité (0755) des dossiers de sauvegarde pour chaque utilisateur Android, afin qu'un gestionnaire de fichiers puisse ouvrir des dossiers qu'une copie root brute ou une sauvegarde antérieure à v1.03.2 ont laissés accessibles au seul propriétaire, et garde ces dossiers hors des galeries. |
| `boot-sweep` | `{}` | `{ok,reaped}` récupère les restes d'une sauvegarde interrompue ou tuée de force (le service de démarrage l'appelle), une sauvegarde qui échoue ou est annulée est déjà nettoyée par son propre worker. |
| `sysrestore-sweep` / `keystore-vault-apply` | aucun | hooks de démarrage, qu'un agent n'a pas à appeler : le premier applique les données d'une restauration-en-système en attente, le second met en place un coffre KeyStore armé par `keystore-restore` |

> Les montages d'applications système vivent dans le module de flotte partagé
> `/data/adb/modules/vdsysmount` (un module de charge neutre semé à l'octet près par le premier
> module VD qui monte). La provenance de chaque montage est conservée sous
> `vdsysmount/.vdmeta/<sub>/<pkg>` (en dehors de l'arbre `system/` superposé), et le module
> s'autodétruit dès qu'il ne reste aucun montage, depuis l'un ou l'autre outil.

### Champs de `progress`

Interroger `progress` renvoie le `progress-<opid>.json` en direct de l'opération. Voici les **champs
de base** (`item` disparaît une fois l'opération terminée) :

| Champ | Type | Signification |
|-------|------|---------------|
| `opid` | string | l'id de l'opération |
| `percent` | int | avancement de 0 à 100 |
| `phase` | string | le libellé de la phase en cours |
| `item` | string | le type d'élément en cours de traitement |
| `done` | bool | true lors d'une écriture terminale (finish / dry-run / restore-test) |

Une écriture terminale ajoute `ok` (bool), `code` (`ERR_NONE` en cas de succès) et parfois `warn`.

Une opération en cours peut aussi porter ces champs en direct **optionnels**. Ils sont absents ou
vides quand ils sont inconnus, et sont **omis lors des écritures terminales** (un lot terminé garde
`n` et `of`) :

| Champ | Type | Signification |
|-------|------|---------------|
| `rate` | string | débit de transfert, p. ex. `"4.2 MiB/s"` (vide = inconnu) |
| `eta` | string | temps restant estimé, p. ex. `"1m12s"` (vide = inconnu) |
| `n` | int | index de l'élément en cours (0 = inconnu) |
| `of` | int | nombre total d'éléments (0 = inconnu) |
| `cur` | string | nom de l'élément en cours (vide = aucun) |

Les transferts rclone remplissent `rate`/`eta` (le percent vient de rclone), les sauvegardes Full
locales remplissent `n`/`of`/`cur`, et un lot remplit `eta` avec sa propre estimation. Les libellés
de phase incluent la phase de scellement par somme de contrôle **`verified`** et, pour les
transferts cloud, **`transfer`** et **`mirror <item>`**.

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
  "password": "...",              // nécessaire quand encrypt_data ou encrypt_apk vaut true,
                                  // sauf si une phrase secrète par défaut est enregistrée
  "dest": "local",                // local | <destination id>
  "verify": true,                 // re-hache chaque archive vs le manifeste (activé par défaut pour Full)
  "dry_run": false,               // true = rapporte un plan de taille, n'écrit rien
  "ssaid": false,                 // OPT-IN, voir ci-dessous
  "netpolicy": false,             // OPT-IN, la politique réseau propre à l'application
  "manual": false                 // true = sauvegarde interactive unique, garde exactement ces éléments,
                                  // omis/false laisse config.app_items (éléments par application) remplacer
                                  // l'ensemble lors des exécutions en masse, automatiques et planifiées
}
```

Demander le chiffrement sans phrase secrète, et sans phrase par défaut enregistrée, échoue avec
`ERR_CRYPTO_PASS`. Rien n'est écrit en clair : un mode qui ne peut pas être chiffré refuse
l'opération, avec `ERR_MIRROR_ENC` ou `ERR_DIFF_ENC`.

`restore`/`import` prennent `{ref}` (un répertoire de sauvegarde / ref de scan). `restore` accepte
aussi : `"items"` (un sous-ensemble des types d'élément de la sauvegarde à restaurer, à omettre pour
tout, une liste vide est refusée avec `ERR_RESTORE`), `"test": true` (extraire vers un répertoire
temporaire et vérifier, sans toucher à l'application en service), `"password"` pour une sauvegarde
chiffrée, `"ssaid"` et `"netpolicy"` (tous deux opt-in), et les options de source d'installation
`"spoof_installer"` (par défaut depuis la config, définit l'installateur sur le Play Store au moment
de l'installation) et `"deep_spoof": true` (avancé, opt-in, forge aussi le paquet et la source du
paquet à l'origine de l'installation en modifiant la base de données des paquets, s'applique après
un redémarrage), `"as_system": true` (monter le(s) APK sauvegardé(s) en tant qu'application système
au lieu de les installer, si bien que l'application devient une application système au prochain
redémarrage, quand un hook de démarrage applique les données sauvegardées comme une restauration de
données seules, les données chiffrées n'étant pas différées mais restaurées à la main après le
redémarrage) et `"data_only": true` (restaurer seulement les données vers une application déjà
présente, utilisé par ce hook de démarrage). `sysrestore-sweep` est ce hook de démarrage lui-même
(lancé depuis service.sh au démarrage, appliquant chaque restauration-en-système en attente dès que
l'application a un uid). `import` prend `"from": "neo" | "databackup"` et, pour une sauvegarde Neo
chiffrée, `"password"`.

Un snapshot ou un mirror se restaure par destination et par package, sans `ref` : envoyez
`{"mode":"snapshot","dest":"<id>","package":"com.example.app","snapshot":"<id>"}` (omettez
`snapshot` pour le plus récent de ce package) ou
`{"mode":"mirror","dest":"<id>","package":"com.example.app"}`, plus `"user"` quand ce n'est pas le
propriétaire. Un mirror respecte aussi `"items"`.
Sur une destination partagée, chaque utilisateur Android a son propre Mirror de l'application.
`"test": true` est réservé à une sauvegarde avec un `ref`, un snapshot ou un mirror le refuse avec
`ERR_INVALID_ARGS`. Une restauration vérifie tout avant sa première modification : si la place manque, elle échoue avec
`ERR_RESTORE_SPACE`, si la sauvegarde ne contient aucun des `items` demandés, elle échoue avec `ERR_NO_ITEMS`, et
dans les deux cas l'application reste intacte.

### Args de `schedule-set`

Une tâche planifiée choisit **une** cible et une **action** :

```json
{
  "id": "nightly-games",
  "action": "backup",             // "backup" (par défaut) | "restore"
  "package": "com.example.app",   // une seule app   (OU)
  "packages": ["com.a","com.b"],  // un ensemble d'apps   (OU)
  "all": true,                    // toutes les apps installées par l'utilisateur, moins la liste des apps exclues
  "user": 0,                      // un utilisateur Android à sauvegarder (par défaut 0, le propriétaire)
  "users": "all",                 // OU plusieurs utilisateurs : "all" (chaque utilisateur à l'exécution) | [0, 10]
  "cron": "daily",                // hourly | daily | weekly
  "at": "02:30",                  // HH:MM
  "mode": "full",
  "dest": "local",
  "keep": 5,
  "items": ["apk","data"],
  "require_wifi": false,          // gate : ne s'exécute qu'en Wi-Fi
  "require_charging": false,      // gate : ne s'exécute qu'en charge
  "min_battery": 0,               // gate : ne s'exécute qu'à batterie >= ce % (0-100)
  "days": [1,2,3,4,5]             // gate : ne s'exécute que ces jours (0=dimanche)
}
```

Donnez exactement **un** parmi `package`, `packages` ou `all` pour la cible. Une tâche `backup`
conserve les habituels `mode`/`dest`/`keep`/`items` (omettez `items` pour tout inclure). Une
application qui a son propre ensemble dans la table de configuration `app_items` utilise cet
ensemble à la place. `keep` n'élague que le magasin interne, donc les copies qui n'existent que sur
une autre destination locale ou un remote ne sont pas élaguées. Une tâche `restore`
(`action: "restore"`) restaure la sauvegarde la **plus récente** de chaque application ciblée
(ou une `ref` explicite) et **écrase les données actuelles de l'application à
chaque exécution** : c'est délibéré et opt-in, ne la définissez donc que sur demande directe de
l'utilisateur.

« Plus récente » est cherchée dans le magasin interne et dans les destinations locales configurées,
et seulement parmi les sauvegardes faites depuis l'utilisateur visé par la tâche. Quand le
chiffrement est activé, une tâche `mirror` est refusée avec `ERR_MIRROR_ENC` sauf si elle porte
`encrypt_data: false` et `encrypt_apk: false`, car un Mirror est fait de fichiers en clair.
`schedule-list` signale par `blocked` une tâche enregistrée qui serait refusée.

Ciblez les **utilisateurs** avec soit `user` (un seul id d'utilisateur Android, par défaut 0, le
propriétaire), soit `users` : un tableau d'ids, ou la chaîne `"all"` pour couvrir chaque utilisateur
présent à l'exécution, afin qu'un profil professionnel ajouté plus tard soit toujours sauvegardé. La
tâche exécute une sauvegarde par utilisateur. Ne donnez aucun des deux champs et elle utilise le
propriétaire (utilisateur 0).

### Conditionnement du planificateur

Une tâche planifiée peut porter des **conditions de gate optionnelles**. Quand le gate d'une tâche
due n'est pas satisfait, elle est **ignorée et réessayée au prochain tick, sans faire avancer sa
planification** (son `last_run` n'est pas horodaté, elle se déclenche donc dès que la condition est
remplie) :

| Champ | Type | Gate |
|-------|------|------|
| `require_wifi` | bool | ne s'exécute qu'en Wi-Fi |
| `require_charging` | bool | ne s'exécute qu'en charge |
| `min_battery` | int (0-100) | ne s'exécute qu'à ce niveau de batterie ou au-dessus |
| `days` | array d'int (0-6, 0=dimanche) | ne s'exécute que ces jours de la semaine |

Une vérification minimale de **sécurité thermique** s'applique toujours en plus : une op planifiée
est ignorée tant que l'appareil est dangereusement chaud. Chaque saut de gate est écrit dans la
piste d'audit comme `op:"scheduler-gated"` avec un `reason` parmi `wifi` / `charging` / `battery` /
`days` / `thermal`.

### Fiabilité du lot

Un lot (`backup-batch` avec `packages`, `restore-batch` avec `refs`) exécute chaque application dans
son propre sous-shell, afin qu'une application ne puisse pas casser les autres :

- **`batch_app_timeout`** (config, secondes, par défaut `1800`, `0` désactive) : si une application dépasse ce délai, son arbre de processus est arrêté, elle est enregistrée comme `ERR_TIMEOUT`, et le lot continue, afin qu'une application bloquée ne gèle jamais toute l'exécution.
- **Résultat partiel** : l'écriture finale porte `ok`, `n` sur `of`, un décompte `fails`
  `{code:count}` (p. ex. `{"ERR_NO_SPACE":24}`), `failed` (`[{pkg,code}]`, quelles applications ont
  échoué et pourquoi), `skipped` (combien ont été laissées de côté volontairement, comme le
  gestionnaire root), et `free` (octets restants sur le système de fichiers des sauvegardes). Un lot
  partiel est `ERR_BATCH_PARTIAL`, jamais une erreur aveugle.
- **Une nouvelle tentative** : une application qui échoue pour une raison passagère (une écriture
  incomplète, un transfert interrompu) est essayée une fois de plus avant d'être comptée comme
  échouée.
- **Régulation thermique** (config `thermal_throttle`, activée par défaut) : entre les applications, le worker fait une pause pour refroidir quand l'appareil est chaud, en émettant une phase de progression `cooling`, afin qu'une longue exécution ne surchauffe pas l'appareil.
- **Estimation de l'espace avant exécution** (config `space_preflight`, activée par défaut) : avant
  un lot vers une destination locale, la taille non compressée des données des applications
  sélectionnées est additionnée, si elle dépasse déjà l'espace libre de la destination, le lot
  s'arrête d'emblée avec `ERR_NO_SPACE` (plus un champ `need`) au lieu de remplir le disque à
  moitié. Ignoré pour les destinations distantes en flux.

### Dossiers, clouds et modification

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

`path-backup` avec `paths` fait une sauvegarde par dossier, et `keep` élague les plus anciennes
de chacun. Une planification avec `kind` `files` ou `adb` ne prend pas d'application, et
`files` refuse `/data/adb` avec `ERR_JOB_PATH`. `restore-batch` avec `cloud` télécharge chaque
élément, le restaure et supprime la copie téléchargée. Les listes du cloud montrent les
sauvegardes de dossiers et de `/data/adb` avec `kind` `path` ou `adb` et un `package` vide.
`snapshot-delete` prend le `sid` complet de `snapshot-list`, et avertit avec
`WARN_SNAPSHOT_SPACE` quand l'espace n'a pas pu être libéré. `remote-info` ne renvoie jamais de
mots de passe, et `edit` ne change que les paramètres envoyés.

Avec la clé de config `cloud_keep=true`, `keep` supprime aussi les copies plus anciennes dans le
cloud ou dans le dépôt d'Instantanés. Il ne compte que ce que cet appareil a envoyé, et se termine
par `WARN_CLOUD_KEEP` quand quelque chose n'a pas pu être supprimé.

### Args de `remote-add`

Une destination cloud est une destination `type:"rclone"` qui nomme un remote `rclone`, créez
ce remote d'abord avec `remote-add`. Le `backend` peut être **n'importe quel backend rclone** : il
n'y a pas de liste blanche. `remote-add` accepte n'importe quel nom de backend (`dropbox`,
`onedrive`, `box`, `pcloud`, `mega`, `b2`, `s3`, `sftp`, `smb`, `webdav`, `ftp`, `drive` et les
~70 autres pris en charge par rclone), et les `params` sont transmis directement à la configuration
`rclone` sous forme de paires `key=value`. Les champs de mot de passe sont stockés obscurcis, jamais
en clair. Backends courants et leurs `params` :

```
sftp   : host, port, user, pass           smb  : host, port, user, pass
ftp    : host, port, user, pass           webdav: url, vendor, user, pass
s3     : provider, access_key_id, secret_access_key, endpoint, region
drive  : token, scope                     (token = sortie de `rclone authorize "drive"`)
```

**OAuth sur l'appareil (sans PC).** Les backends qui nécessitent une connexion par navigateur
(Google Drive, Dropbox, OneDrive, Box, pCloud) n'ont besoin ni d'un ordinateur ni d'un token collé
à la main. Appelez `remote-authorize` avec `{backend}` : le moteur lance `rclone authorize <backend>`
contre un serveur de rappel local (`127.0.0.1:53682`) et ouvre le navigateur du téléphone sur la page
de consentement du fournisseur via un intent VIEW Android, en renvoyant `{ok:true,url}` (ou
`{ok:false,code:"ERR_AUTHORIZE"}`). Interrogez `remote-authorize-poll` (`{}`) : il renvoie
`{ok:true,done:false,url}` pendant l'attente et `{ok:true,done:true,token}` une fois que l'utilisateur
a approuvé, passez ce `token` à `remote-add`. `remote-authorize-cancel` (`{}`) arrête une autorisation
en attente (`{ok:true,cancelled:true}`). Coller à la main la sortie de `rclone authorize "<backend>"`
depuis n'importe quel ordinateur reste pris en charge comme solution de repli.

Google Drive a deux voies : ce remote `drive` ou l'application compagnon facultative. rclone met fin à son client
OAuth partagé, utilisez donc celui de l'utilisateur : passez `client_id` et `client_secret` à
`remote-authorize`, et les deux mêmes dans les `params` de `remote-add` avec le token. Un token ne fonctionne
qu'avec le client qui l'a demandé. Les deux finissent comme des destinations ordinaires.

### Politique réseau

Le champ de configuration `network_policy` contrôle quelle connexion les transferts cloud peuvent
utiliser : `any` (par défaut), `wifi`, `mobile`, ou `off` (aucun transfert cloud). Définissez-le
avec `config-set`. Lorsqu'il est `wifi` ou `mobile`, chaque transfert cloud (téléversement Full
`rclone`/Drive, synchro Mirror, sauvegarde/restauration de snapshot `restic` distant, restauration
Mirror) vérifie d'abord le transport actif et avorte avec `ERR_NET_POLICY` s'il ne correspond pas,
pour les tâches manuelles comme planifiées. Avec `off`, ils avortent tous avec ce code. Les
destinations locales ne sont jamais soumises à cette règle.

### Intégrité et quota cloud

- **Scellement par somme de contrôle (rclone, mode Full).** Après une copie réussie vers un remote
  `rclone`, avec `verify` activé, le moteur lance une vérification de somme de contrôle distante
  (`rclone check`), une non-concordance fait échouer l'op avec `ERR_VERIFY`. Les backends qui ne
  partagent aucun hash commun avec le côté local sont ignorés (ce n'est pas un échec).
- **Vérification de quota (cloud, mode Full).** Avant un téléversement en mode Full vers un remote
  `rclone`, le moteur interroge l'espace libre du remote (`rclone about --json`) et refuse avec
  `ERR_QUOTA` si la sauvegarde ne tient pas. Les remotes qui ne rapportent aucune information de
  quota sont ignorés. Le mode Mirror est une synchro delta et en est exempt.

### Binaires cloud (édition `lite`)

Une édition `full` embarque tous les binaires et n'a jamais besoin du réseau. L'édition `lite`
omet les deux plus gros, `rclone` et `restic`, et les récupère à la demande la première fois que
vous lancez une action cloud ou snapshot. `cloud-status` indique s'ils sont déjà présents, si
cette édition peut les récupérer, et la taille du téléchargement en octets. `cloud-fetch` tourne
**détaché** (interrogez `progress` avec son `opid`) : il télécharge l'addon `rclone`+`restic`
propre à l'architecture, le vérifie face au SHA-256 gravé dans le module, et l'installe dans le
cache d'exécution. Ses phases de progression sont `downloading`, `verifying` et `installing`, le
code final est `ERR_NONE` en cas de succès, ou `ERR_FETCH` (échec du téléchargement) /
`ERR_FETCH_VERIFY` (somme de contrôle non concordante, écartée) en cas d'échec. Sur une édition
`full`, il est inutile. Un `backup`/`restore` vers une destination cloud ou snapshot sur
l'édition `lite`, avant que les binaires soient présents, échoue avec `ERR_CLOUD_FETCHABLE`, le
client devrait proposer de lancer `cloud-fetch`, puis réessayer.

### Catégories de sauvegarde spéciale

`special-categories` indique quelles catégories à l'échelle du système un appareil possède,
`special-backup` capture celles que vous passez dans `categories` et `special-restore` les
réapplique. Les catégories sont :

| Catégorie | Ce que c'est | Sémantique de restauration |
|----------|-----------|-------------------|
| `messages` | SMS/MMS | remplacement du fournisseur (effacement + extraction) |
| `rcs` | chat RCS (Google Messages, `bugle_db`), aussi exporté de façon portable vers `rcs.json` | remplacement des données de l'application (efface + extrait), même appareil |
| `contacts` | contacts et journal d'appels | remplacement du fournisseur (effacement + extraction) |
| `wifi` | réseaux Wi-Fi enregistrés | remplacement du fournisseur (effacement + extraction) |
| `bluetooth` | appairages Bluetooth | remplacement du fournisseur (effacement + extraction) |
| `calendar` | le fournisseur de calendrier (`com.android.providers.calendar`, application + données), aussi exporté de façon portable vers `calendar.json` | remplacement du fournisseur (effacement + extraction) |
| `wallpaper` | fonds d'écran d'accueil et de verrouillage plus `wallpaper_info.xml`, stockés bruts (binaire) | fichiers remplacés |
| `dns` | le mode DNS privé et son spécificateur, lus depuis les réglages | `settings put` idempotent |
| `system_settings` | le dump complet des réglages système/global/secure | **opt-in**, `settings put` idempotent, écrase les réglages de l'appareil |

**`system_settings` est strictement opt-in et destructif à la restauration.** Comme `ssaid`, il
écrase les réglages à l'échelle de l'appareil quand il est restauré, il est donc protégé par le
consentement explicite de l'utilisateur et écrit dans la piste d'audit. Lister la catégorie ne
suffit pas : l'appel doit aussi porter `"system_settings": true`, à la sauvegarde comme à la
restauration, sinon elle est ignorée. Ne la sélectionnez jamais par défaut, uniquement sur une
demande directe et délibérée de l'utilisateur.
Ce qui appartient à l'appareil lui-même n'est jamais écrit : ses identifiants, le débogage USB, la vérification des applications et l'état de la configuration initiale.

### Sauvegarde de chemin autonome

`path-backup` / `path-restore` sauvegardent et restaurent **n'importe quel chemin absolu** : un
dossier ou un seul fichier, sur le stockage partagé ou sous `/data`, en dehors du modèle par
application. L'archive est écrite en `tar.zst` plus un `manifest.json` au format propre de VDBackup
(scellé en SHA-256, avec un kit RECOVERY quand elle est chiffrée) sous `.paths/` dans le répertoire
des sauvegardes.

```json
// path-backup
{ "path": "/sdcard/DCIM/Camera", "compression": "zstd:10",
  "encrypt_data": true, "password": "..." }
// path-restore
{ "ref": "<.paths ref>", "confirm": true, "password": "..." }
```

- Le chemin source doit être **absolu** et sous l'une des racines autorisées : `/storage/emulated`,
  `/data/media`, `/sdcard`, `/data`, ou une carte SD ou clé USB montée (`/storage/<id>`,
  `/mnt/media_rw/<id>`). Un chemin qui n'existe pas échoue avec `ERR_NO_PATH`, un chemin hors des
  racines autorisées, ou contenant `..`, échoue avec `ERR_BAD_PATH`.
- `path-restore` réécrit vers l'emplacement d'origine, il est donc destructif et requiert
  `"confirm": true`, un garde-fou à forte friction, comme `special-restore`. Une `ref` qui n'est
  pas une sauvegarde de chemin valide échoue avec `ERR_BAD_REF`.
- Le **chiffrement** est actif quand `encrypt_data` vaut true, dans l'appel ou dans la
  configuration, ou quand l'appel envoie seulement un `password`. La phrase secrète est `password`,
  ou celle enregistrée par défaut. Sans aucune des deux, la sauvegarde échoue avec
  `ERR_CRYPTO_PASS`, elle n'est jamais écrite en clair.
- Les deux s'exécutent **détachés**, interrogez `progress` avec l'`opid` renvoyé.

### Sauvegarde du système de fichiers /data/adb

`adb-backup` / `adb-restore` sauvegardent et restaurent l'environnement root sous /data/adb (modules,
leurs données et configs), pilotés par un sélecteur d'arbre paresseux (`adb-list` un niveau à la fois,
`adb-du` pour la taille d'un dossier à la demande).

- Complet ou sélectif aux deux bouts : omettez `paths` pour tout, ou passez les sous-chemins choisis
  (relatifs à /data/adb), la restauration prend les mêmes `paths`.
- **Fidélité par fichier :** l'archive conserve le contexte SELinux, le propriétaire et les xattrs de
  chaque fichier, et la restauration s'appuie dessus, elle n'applique JAMAIS un `chcon` global, qui
  aplatirait les contextes hétérogènes de /data/adb et casserait root. `adb-restore` extrait PAR-DESSUS
  l'arbre vivant, il ne l'efface jamais.
- **Réversible :** avant d'écraser quoi que ce soit, `adb-restore` prend un snapshot de retour en arrière
  exactement des chemins qu'il va écraser (la même fidélité par fichier) dans `.adb_rollback/` hors de
  /data/adb, jamais supprimé automatiquement, de sorte que la restauration peut être annulée, et si ce
  snapshot ne peut pas être pris, il abandonne plutôt que d'écraser de façon irrécupérable.
  Si la sauvegarde est chiffrée, l'instantané de retour arrière est chiffré avec la même phrase secrète.
- Auto-référence : la sortie propre de la sauvegarde et le staging du module sont exclus, donc une
  sauvegarde ne se contient jamais elle-même.
- `adb-index` renvoie la liste de fichiers stockée d'une sauvegarde pour qu'une restauration puisse
  montrer son arbre, la sélection de l'UI est exprimée entièrement via `paths` (un dossier entièrement
  coché est un chemin, un dossier partiellement coché descend vers ses enfants cochés, donc aucune
  liste d'exclusion n'est nécessaire).
- `adb-restore` requiert `"confirm": true` (garde-fou à forte friction), les deux s'exécutent détachés, interrogez `progress`.

### `keystore-*` (coffre KeyStore)

Les applications gardent des secrets (connexions, jetons) derrière des clés Android KeyStore qui
vivent hors du dossier de données de l'application. Une sauvegarde Complète chiffrée et un
Instantané emportent les clés et les comptes de l'application (type d'élément `login`, désactivé
avec la clé de config `app_logins=false`), et une restauration les remet en place et essaie chaque
clé. Le coffre concerne tout l'appareil : sur un backend logiciel (TEESimulator, OhMyKeymint,
TrickyStore), `keystore-backup` prend un instantané de `/data/misc/keystore` + la crypto du backend
actif comme une unité et `keystore-restore` les remet sur le MÊME backend.

- **Toujours chiffré :** le coffre est du matériel de clé brut, donc `keystore-backup` refuse sans une phrase
  secrète et chiffre avec age.
- **Garde-fou de backend :** `keystore-restore` refuse avec `ERR_KS_BACKEND_MISMATCH` quand le backend actuel
  (voir `keystore-info`) diffère de celui enregistré au moment de la sauvegarde, parce que les clés ne se
  déchiffreraient pas sous une racine KeyMint différente.
- **Verrouillage de l'écran :** le keystore contient aussi la clé qui se trouve derrière le
  verrouillage de l'écran. L'échange complet n'a lieu que si cette clé est la même dans le coffre et
  sur l'appareil, ce qui est vérifié à l'appel puis au démarrage.
- **Réversible + appliqué au démarrage :** avant que quoi que ce soit change, il prend un instantané du
  keystore actuel dans `.keystore_rollback/` (jamais supprimé automatiquement), vérifie que la db préparée
  s'ouvre (`PRAGMA integrity_check`), et arme un échange que `post-fs-data.sh` applique au prochain démarrage
  AVANT que keystore2 ouvre la db (l'écraser en direct la corromprait). L'opération se termine par
  `WARN_KS_REBOOT`. Redémarrez pour appliquer.
  Si la sauvegarde est chiffrée, l'instantané de retour arrière est chiffré avec la même phrase secrète.
- **Sauvegardes proactives :** `keystore-safeguard` (exécuté au démarrage par `service.sh`, désactivable via la
  config `keystore_safeguard=false`) conserve un instantané local, root-seulement, keep-last-N de bon état
  connu, dédupliqué par sha, de sorte qu'une erreur commise EN DEHORS de VDBackup (un changement de backend)
  soit annulable via `keystore-safeguard-restore` sans avoir fait d'abord une sauvegarde manuelle de coffre.
  Même doctrine que les copies de sécurité `.bak` de `ssaid`/`packages.xml`, que `xml_edit` écrit déjà avant
  chaque édition de XML système.

### `update-check`

`update-check` indique si une version plus récente du module a été publiée, afin qu'un agent (ou la
WebUI) puisse l'afficher. C'est un **verbe de lecture qui retourne immédiatement** : il n'est
**pas** détaché, il n'y a donc pas d'`opid` à interroger. La WebUI l'appelle depuis **Rechercher des
mises à jour** et d'elle-même à son ouverture, au plus une fois par heure. Il récupère le manifeste
de mise à jour publié du module (l'URL `updateJson` de `module.prop`) avec le `curl` empaqueté, ou
`rclone` quand celui-ci échoue, via une requête HTTP côté root, cela s'exécute hors du WebView, donc
n'est pas soumis à la CSP de la WebUI, et compare le `versionCode` publié avec celui installé. Le
seul argument est un `timeout` optionnel en secondes (20 par défaut).

En cas de succès, il retourne :

| Champ | Type | Signification |
|-------|------|---------------|
| `ok` | bool | `true` |
| `current_version` | string | le versionName installé |
| `current_code` | int | le versionCode installé |
| `latest_version` | string | le versionName publié |
| `latest_code` | int | le versionCode publié |
| `update_available` | bool | `true` quand `latest_code` est supérieur à `current_code` |
| `zipUrl` | string | l'URL du zip publié |
| `changelog` | string | l'URL du changelog publié |
| `notes` | string | les notes de version |

S'il n'y a pas d'URL `updateJson`, si la requête réseau échoue, ou si le manifeste ne peut pas
être analysé, il retourne `{"ok":false,"code":"ERR_UPDATE_CHECK"}`.

`update-check` ne fait que **signaler** la disponibilité et les notes de version. La mise à jour
elle-même est effectuée par l'outil de mise à jour du module (l'onglet **Mises à jour**) ou par
votre gestionnaire root (KernelSU / APatch / Magisk) via le `updateJson` du module, jamais par ce
verbe.

## Garde-fous que votre agent doit respecter

- **`ssaid` est strictement opt-in (désactivé par défaut).** Il sauvegarde / restaure l'ANDROID_ID
  de l'appareil en réécrivant un fichier système, une restauration ne s'applique qu'après un redémarrage, et
  le fichier précédent est toujours enregistré d'abord pour permettre un retour en arrière. N'envoyez `"ssaid": true`
  que sur une demande directe et délibérée de l'utilisateur, jamais par défaut.
- **Les actions mutantes (restore, delete, import) sont destructrices** et sont consignées dans une
  piste d'audit locale (`logs/audit.jsonl`). La restauration est fidèle (effacement puis extraction), elle
  ramène donc l'application à l'état exact de la sauvegarde. Confirmez l'intention avant de les appeler.
- **`system_settings` est opt-in et destructif, exactement comme `ssaid`.** Sa restauration
  écrase les réglages à l'échelle de l'appareil, ne l'envoyez donc que sur une demande directe de
  l'utilisateur, il est protégé par le consentement explicite et consigné dans la piste d'audit.
- **La restauration est idempotente.** Les restaurations brutes de fournisseur (messages/contacts/
  wifi/bluetooth/calendar) **remplacent** au lieu de fusionner, les données du fournisseur sont
  effacées et l'archive est extraite par-dessus, de sorte que re-restaurer la même sauvegarde ne
  peut pas dupliquer de lignes. `dns` et `system_settings` sont réappliqués avec un `settings put`
  idempotent.
- **L'extraction d'archive est protégée contre la traversée de chemin.** La restauration s'exécute
  en root, donc chaque archive (restore, import, special-restore, path-restore) est vérifiée avant
  d'être extraite et avant l'effacement des données qu'elle remplace : une archive dont les membres
  utilisent des chemins absolus ou contiennent `..` est rejetée avec `ERR_UNSAFE_ARCHIVE`. Une
  archive altérée ne peut jamais s'échapper de son répertoire cible.
- **N'affaiblissez jamais** la préservation (SELinux/uid/gid/modes/xattr) ni la règle APK (les APK
  sont toujours compressés, jamais chiffrés sauf si `encrypt_apk` est défini).
- Traitez la sortie JSON comme la source de vérité, vérifiez `ok`/`code`, interrogez `progress`,
  et faites remonter les codes `ERR_*` plutôt que de deviner.

Voir [ARCHITECTURE.md](ARCHITECTURE.md) et
[FILE-STRUCTURE.md](FILE-STRUCTURE.md) pour les détails internes.

<!-- doc-footer -->

---

> _Cette documentation a été générée avec Claude (Anthropic) et est maintenue par VD171. Les corrections et améliorations sont les bienvenues, voir [CONTRIBUTING.md](CONTRIBUTING.md)._
