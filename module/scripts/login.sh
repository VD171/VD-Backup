#!/system/bin/sh
# ======================================================================
#  VD BACKUP  ::  root backup & restore, no grant prompt
#  Full app/data backup & restore as root: KernelSU/APatch/Magisk WebUI.
#
#  Copyright (C) 2026  VD171
#  SPDX-License-Identifier: AGPL-3.0-or-later
#
#  Free software under the GNU AGPL v3 or later. NETWORK COPYLEFT: run a
#  modified version, even as a service, and you MUST offer its source.
#
#  Site           : https://vd171.ru
#  Site           : https://vd.priv8.ru
#  Site           : https://vd171.github.io/VD-Modules/
#  Source         : https://github.com/VD171/VD-Backup
#  GitHub         : @VD171 https://github.com/VD171
#  XDA-Developers : @VD171 https://xdaforums.com/m/vd171.4699873/
#  XDA thread     : https://xdaforums.com/t/VD-Backup.4807267/
#  Telegram       : @VD_Priv8 https://t.me/VD_Priv8
#  Channel        : @Priv8_VD https://t.me/Priv8_VD
#  Discord        : @VD.Priv8 https://discord.com/users/1296831918989639721
#  E-mail         : vd.priv8@pm.me
# ======================================================================
# What an app keeps in Android itself and not in its folders: its KeyStore keys and its accounts. Sourced by the worker and
# by the helper. Needs common.sh. Keys never leave the device in the clear: callers only ask for them in an encrypted backup.
umask 022
KSDIR=/data/misc/keystore; KSDB="$KSDIR/persistent.sqlite"; LG_SQ="$BIN/sqlite3"; LG_DEX="$MODDIR/etc/vdbackup_helper.dex"
lg_sq() { "$LG_SQ" -batch -bail "$@" 2>/dev/null; }
# Google's own services tie their keys and accounts to the registration of this device.
login_wanted() {   # <pkg>
  case "$1" in com.google.android.gms|com.google.android.gsf|com.android.vending) return 1 ;; esac
  [ "$(cfg .app_logins)" != false ] && [ -x "$LG_SQ" ]; }

# --- keys. Android 12 and later: rows of a database, by uid. Before: one file per key, with the uid in its name.
LG_KT="keyentry blobentry blobmetadata keyparameter keymetadata"
keys_take() {   # <uid> <dir> [database] [folder of the files]; 1 = the app has none
  _kd="${3:-$KSDB}"; _kf="${4:-$KSDIR/user_$(( $1 / 100000 ))}"; rm -rf "$2/keys.db" "$2/keys.d"
  if [ -f "$_kd" ]; then
    _kst=""; lg_sq "file:$_kd?mode=ro" "SELECT name FROM pragma_table_info('blobentry')" | grep -qx state && _kst="AND state=0"
    lg_sq "file:$_kd?mode=ro" "ATTACH 'file:$2/keys.db?mode=rwc' AS o; BEGIN;
      CREATE TABLE o.keyentry AS SELECT * FROM main.keyentry WHERE domain=0 AND namespace=$1 AND key_type=0 AND state=1 AND alias IS NOT NULL;
      CREATE TABLE o.blobentry AS SELECT * FROM main.blobentry WHERE keyentryid IN (SELECT id FROM o.keyentry) $_kst;
      CREATE TABLE o.blobmetadata AS SELECT * FROM main.blobmetadata WHERE blobentryid IN (SELECT id FROM o.blobentry);
      CREATE TABLE o.keyparameter AS SELECT * FROM main.keyparameter WHERE keyentryid IN (SELECT id FROM o.keyentry);
      CREATE TABLE o.keymetadata AS SELECT * FROM main.keymetadata WHERE keyentryid IN (SELECT id FROM o.keyentry);
      CREATE TABLE o.master AS SELECT id FROM main.keyentry WHERE key_type=1; COMMIT;" || { rm -f "$2/keys.db"; return 1; }
    [ "$(lg_sq "$2/keys.db" 'SELECT count(*) FROM keyentry')" -gt 0 ] 2>/dev/null || { rm -f "$2/keys.db"; return 1; }
    return 0
  fi
  [ -d "$_kf" ] || return 1
  for _kx in "$_kf/$1"_* "$_kf/.$1"_chr_*; do
    [ -f "$_kx" ] || continue; _kn="${_kx##*/}"
    case "$_kn" in .*) _kn="c_${_kn#.$1_chr_}" ;; *) _kn="k_${_kn#$1_}" ;; esac
    mkdir -p "$2/keys.d" && cp "$_kx" "$2/keys.d/$_kn" || { rm -rf "$2/keys.d"; return 1; }; done
  [ -d "$2/keys.d" ] || return 1
  [ ! -f "$_kf/.masterkey" ] || sha256sum "$_kf/.masterkey" | cut -d' ' -f1 > "$2/keys.master"
  return 0; }
# Puts them back under the uid the app has now. 0 = all of them are in place, 1 = some could not come.
keys_put() {   # <dir> <uid>
  _kp=0
  if [ -f "$1/keys.db" ]; then
    [ -f "$KSDB" ] || return 1
    _kw="$1/keys.put"; cp "$1/keys.db" "$_kw" || return 1
    [ "$(lg_sq "$_kw" 'PRAGMA integrity_check')" = ok ] || { rm -f "$_kw"; return 1; }
    _kall="$(lg_sq "$_kw" 'SELECT count(*) FROM keyentry')"
    # a key wrapped by the screen lock only opens with the lock of that same installation
    lg_sq "$_kw" "ATTACH 'file:$KSDB?mode=ro' AS l;
      DELETE FROM keyentry WHERE id IN (SELECT b.keyentryid FROM blobentry b JOIN blobmetadata m ON m.blobentryid=b.id WHERE
        (m.tag=0 AND m.data IS NOT NULL AND m.data NOT IN (SELECT id FROM l.keyentry WHERE key_type=1))
        OR (((m.tag=0 AND m.data IS NULL) OR m.tag=6) AND NOT EXISTS (SELECT 1 FROM master x JOIN l.keyentry s ON s.id=x.id AND s.key_type=1)));" || { rm -f "$_kw"; return 1; }
    [ "$(lg_sq "$_kw" 'SELECT count(*) FROM keyentry')" = "$_kall" ] || _kp=1
    # one that is already here, the same, is left alone
    lg_sq "$_kw" "ATTACH 'file:$KSDB?mode=ro' AS l;
      DELETE FROM keyentry WHERE EXISTS (SELECT 1 FROM l.keyentry e JOIN l.blobentry b ON b.keyentryid=e.id AND b.subcomponent_type=0
        JOIN blobentry w ON w.keyentryid=keyentry.id AND w.subcomponent_type=0 AND w.blob=b.blob
        WHERE e.domain=0 AND e.namespace=$2 AND e.state=1 AND e.alias=keyentry.alias);
      DELETE FROM blobentry WHERE keyentryid NOT IN (SELECT id FROM keyentry);" || { rm -f "$_kw"; return 1; }
    if [ "$(lg_sq "$_kw" 'SELECT count(*) FROM keyentry')" != 0 ]; then
      # only the columns both sides know: the table grows from one Android to the next
      for _kt in $LG_KT; do
        _kc="$(lg_sq "$_kw" "ATTACH 'file:$KSDB?mode=ro' AS l; SELECT group_concat(name) FROM (SELECT name FROM pragma_table_info('$_kt','main') WHERE name IN (SELECT name FROM pragma_table_info('$_kt','l')) AND name NOT IN ('id','keyentryid','blobentryid','namespace'))")"
        eval "_kc_$_kt=\$_kc"; done
      # One transaction on the live database, with SQLite's own locks: the service reads it at each use. An old key of the
      # same name is marked the way the service itself does, and it cleans it up.
      lg_sq "$KSDB" ".timeout 20000" "ATTACH '$_kw' AS w; BEGIN IMMEDIATE;
        CREATE TEMP TABLE km AS SELECT id AS o, random() AS n FROM w.keyentry;
        CREATE TEMP TABLE bm AS SELECT id AS o, (SELECT ifnull(max(id),0) FROM main.blobentry)+row_number() OVER (ORDER BY id) AS n FROM w.blobentry;
        UPDATE main.keyentry SET alias=NULL, domain=NULL, namespace=NULL, state=2 WHERE domain=0 AND namespace=$2 AND key_type=0 AND alias IN (SELECT alias FROM w.keyentry);
        INSERT INTO main.keyentry(id,namespace,$_kc_keyentry) SELECT km.n,$2,$_kc_keyentry FROM w.keyentry JOIN km ON km.o=id;
        INSERT INTO main.blobentry(id,keyentryid,$_kc_blobentry) SELECT bm.n,km.n,$_kc_blobentry FROM w.blobentry JOIN bm ON bm.o=id JOIN km ON km.o=keyentryid;
        INSERT INTO main.blobmetadata(blobentryid,$_kc_blobmetadata) SELECT bm.n,$_kc_blobmetadata FROM w.blobmetadata JOIN bm ON bm.o=blobentryid;
        INSERT INTO main.keyparameter(keyentryid,$_kc_keyparameter) SELECT km.n,$_kc_keyparameter FROM w.keyparameter JOIN km ON km.o=keyentryid;
        INSERT INTO main.keymetadata(keyentryid,$_kc_keymetadata) SELECT km.n,$_kc_keymetadata FROM w.keymetadata JOIN km ON km.o=keyentryid;
        COMMIT;" >/dev/null || _kp=1
    fi
    rm -f "$_kw"; return "$_kp"
  fi
  [ -d "$1/keys.d" ] || return 0
  _kf="$KSDIR/user_$(( $2 / 100000 ))"; [ ! -f "$KSDB" ] && [ -d "$_kf" ] || return 1
  _km=""; [ ! -f "$_kf/.masterkey" ] || _km="$(sha256sum "$_kf/.masterkey" | cut -d' ' -f1)"
  for _kx in "$1"/keys.d/*; do
    _kn="${_kx##*/}"; case "$_kn" in k_*) _kt="$_kf/$2_${_kn#k_}" ;; c_*) _kt="$_kf/.$2_chr_${_kn#c_}" ;; *) continue ;; esac
    cmp -s "$_kx" "$_kt" && continue
    # the third byte: wrapped by the screen lock (1, 4)
    case "$(od -An -tu1 -j2 -N1 "$_kx" | tr -d ' ')" in
      1|3|4|5|6|7|9|11|12|13|14|15|17|19|20|21|22|23|25|27|28|29|30|31) [ -n "$_km" ] && [ "$_km" = "$(cat "$1/keys.master" 2>/dev/null)" ] || { _kp=1; continue; } ;; esac
    cp "$_kx" "$_kt.vdb" && chown 1017:1017 "$_kt.vdb" && chmod 600 "$_kt.vdb" && mv -f "$_kt.vdb" "$_kt" || { rm -f "$_kt.vdb"; _kp=1; continue; }
    restorecon "$_kt" 2>/dev/null; done
  return "$_kp"; }
keys_drop() {   # <dir> <uid>; the files keys_put wrote
  for _kx in "$1"/keys.d/*; do _kn="${_kx##*/}"; _kf="$KSDIR/user_$(( $2 / 100000 ))"
    case "$_kn" in k_*) rm -f "$_kf/$2_${_kn#k_}" ;; c_*) rm -f "$_kf/.$2_chr_${_kn#c_}" ;; esac; done; }
lg_dex() { LD_LIBRARY_PATH='' timeout 90 app_process -Djava.class.path="$LG_DEX" /system/bin ru.vd171.vdbackup.Helper "$@" 2>/dev/null | tail -1; }
# Each key is used once, as the app: the only proof that it lives here. Sets KEYS_SAY.
keys_check() {   # <uid> <pkg>; 1 = some are dead, or nobody could tell
  KEYS_SAY=""; [ -f "$LG_DEX" ] || return 1
  KEYS_SAY="$(lg_dex keys-check "$1" "$2" </dev/null)"
  case "$KEYS_SAY" in *'"ok":true'*'"dead":0'*) return 0 ;; *) return 1 ;; esac; }

# --- accounts. Read from Android's own database, written by asking Android: it takes an account only from the app that owns it.
accounts_take() {   # <pkg> <user> <dir>; 1 = none
  _ace="/data/system_ce/$2/accounts_ce.db"; _ade="/data/system_de/$2/accounts_de.db"; rm -f "$3/accounts"; [ -f "$_ace" ] || return 1
  _ape="$(printf '%s' "$1" | sed 's/\./\\./g')"
  _aty="$(fw dumpsys account 2>/dev/null | sed -n "s/.*AuthenticatorDescription {type=\([^}]*\)}, ComponentInfo{$_ape\/.*/\1/p" | sort -u | sed "s/'/''/g; s/.*/'&'/" | tr '\n' ',')"
  [ -n "$_aty" ] || return 1
  _avq="json('{}')"; _avt=""
  [ ! -f "$_ade" ] || { _avt="ATTACH 'file:$_ade?mode=ro' AS d;"
    _avq="json((SELECT json_group_object(_package,value) FROM d.visibility v JOIN d.accounts x ON x._id=v.accounts_id WHERE x.name=a.name AND x.type=a.type))"; }
  ( umask 077; lg_sq "file:$_ace?mode=ro" ".timeout 5000" "$_avt SELECT json_object('name',a.name,'type',a.type,'password',a.password,
      'extras',json((SELECT json_group_object(key,value) FROM extras WHERE accounts_id=a._id)),
      'tokens',json((SELECT json_group_object(type,authtoken) FROM authtokens WHERE accounts_id=a._id)),'visibility',$_avq)
      FROM accounts a WHERE a.type IN (${_aty%,});" > "$3/accounts" )
  [ -s "$3/accounts" ] || { rm -f "$3/accounts"; return 1; }; }

# --- both, for one app
login_take() {   # <pkg> <user> <dir>; the folder is left empty when there is nothing
  login_wanted "$1" || return 1; ( umask 077; rm -rf "${3:?}"; mkdir -p "$3" ) || return 1
  _ltu="$(stat -c %u "/data/user/$2/$1" 2>/dev/null)"; case "$_ltu" in ''|*[!0-9]*) return 1 ;; esac; [ $(( _ltu % 100000 )) -ge 10000 ] || return 1
  _ltr=1; keys_take "$_ltu" "$3" && _ltr=0; accounts_take "$1" "$2" "$3" && _ltr=0
  return "$_ltr"; }
# 0 = the app finds its keys and accounts as they were. 1 = something did not come: it may ask to sign in.
login_put() {   # <pkg> <user> <dir>
  login_wanted "$1" || return 1
  _lpu="$(stat -c %u "/data/user/$2/$1" 2>/dev/null)"; case "$_lpu" in ''|*[!0-9]*) return 1 ;; esac; [ $(( _lpu % 100000 )) -ge 10000 ] || return 1
  _lpr=0
  if [ -f "$3/keys.db" ] || [ -d "$3/keys.d" ]; then
    keys_put "$3" "$_lpu" || { _lpr=1; audit "some keys of $1 belong to another lock or device"; }
    if ! keys_check "$_lpu" "$1"; then _lpr=1
      # the older service may leave a dead key where it is: the app is better off with none
      case "$KEYS_SAY" in *'"dead":0'*|'') : ;; *) [ ! -d "$3/keys.d" ] || keys_drop "$3" "$_lpu" ;; esac; fi
    audit "keys of $1: ${KEYS_SAY:-not checked}"
  fi
  if [ -s "$3/accounts" ]; then
    _lpa="$(lg_dex accounts-put "$_lpu" "$1" < "$3/accounts")"; audit "accounts of $1: ${_lpa:-not written}"
    case "$_lpa" in *'"ok":true'*) : ;; *) _lpr=1 ;; esac
  fi
  return "$_lpr"; }

# --- the whole KeyStore (vault). It also holds the key behind the screen lock: an old copy put over a newer lock, or over
# another installation, would leave nobody able to unlock the device.
ks_same_lock() {   # <keystore folder about to replace the live one>
  if [ -f "$KSDB" ]; then
    [ -f "$1/persistent.sqlite" ] && [ -x "$LG_SQ" ] || return 1
    _kq="SELECT k.key_type,k.domain,k.namespace,hex(k.alias),hex(b.blob) FROM %s k JOIN %s b ON b.keyentryid=k.id AND b.subcomponent_type=0 WHERE k.state=1 AND (k.key_type=1 OR CAST(k.alias AS TEXT) LIKE 'synthetic_password%%')"
    # shellcheck disable=SC2059
    _kn="$(lg_sq "file:$KSDB?mode=ro" "ATTACH '$1/persistent.sqlite' AS n; SELECT count(*) FROM ($(printf "$_kq" main.keyentry main.blobentry) EXCEPT $(printf "$_kq" n.keyentry n.blobentry))")"
    [ "$_kn" = 0 ]; return
  fi
  for _ku in "$KSDIR"/user_*; do
    [ -d "$_ku" ] || continue
    for _kx in "$_ku"/.masterkey "$_ku"/*_synthetic_password_*; do [ ! -f "$_kx" ] || cmp -s "$_kx" "$1/${_ku##*/}/${_kx##*/}" || return 1; done; done; return 0; }
# Another lock or another installation: only the keys of the apps, each to the uid that app has now. <folder> holds the vault
# as it was saved. Sets KSA_N (apps done) and KSA_BAD (apps with some key that could not come). 1 = the vault cannot tell the apps.
ks_apps_put() {   # <folder> <work folder>
  KSA_N=0; KSA_BAD=0; _kl="$1/data/system/packages.list"; [ -s "$_kl" ] || return 1
  while read -r _kap _kau _krest <&4; do
    valid_pkg "$_kap" && login_wanted "$_kap" || continue; case "$_kau" in ''|*[!0-9]*) continue ;; esac
    [ "$_kau" -ge 10000 ] || continue
    for _kdd in /data/user/*; do
      _kus="${_kdd##*/}"; case "$_kus" in *[!0-9]*) continue ;; esac; [ -d "$_kdd/$_kap" ] || continue
      rm -rf "${2:?}"; ( umask 077; mkdir -p "$2" )
      _kow=$(( _kus * 100000 + _kau % 100000 ))
      if [ -f "$1$KSDB" ]; then keys_take "$_kow" "$2" "$1$KSDB" || continue
      else keys_take "$_kow" "$2" /nonexistent "$1$KSDIR/user_$_kus" || continue; fi
      KSA_N=$((KSA_N+1)); login_put "$_kap" "$_kus" "$2" || KSA_BAD=$((KSA_BAD+1))
    done; done 4< "$_kl"
  rm -rf "${2:?}"; return 0; }
# Boot step: the backend's own folders. Its key material goes back, what the user configured since stays. <staged root>
ks_backend_put() {
  for _kb in teesim tricky_store; do
    [ -d "$1/data/adb/$_kb" ] || continue; mkdir -p "/data/adb/$_kb" || continue
    for _kx in "$1/data/adb/$_kb"/* "$1/data/adb/$_kb"/.[!.]*; do
      [ -f "$_kx" ] || [ -d "$_kx" ] || continue; _kt="/data/adb/$_kb/${_kx##*/}"
      case "${_kx##*/}" in
        *.pid|*.sock|*.token|log|logs) continue ;;
        hbk|boot_key|key_db|keys) [ ! -e "$_kt" ] || { rm -rf "$_kt.vdks_prev"; mv "$_kt" "$_kt.vdks_prev" || continue; } ;;
        *) [ ! -e "$_kt" ] || continue ;; esac
      cp -a "$_kx" "$_kt" || { rm -rf "$_kt"; [ ! -e "$_kt.vdks_prev" ] || mv "$_kt.vdks_prev" "$_kt"; }
    done; done; return 0; }
