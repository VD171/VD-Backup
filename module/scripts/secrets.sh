#!/system/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
# Sourced by installer, helper and worker. Both paths must be supplied by
# the caller. Avoid external printf on Android mksh for any sensitive input.
secret_out() {
  if [ -n "${KSH_VERSION:-}" ]; then print -rn -- "$1"
  else printf '%s' "$1"; fi
}
secret_line() { secret_out "$1" && echo; }
jget() { secret_out "$1" | "$JQ" -r "$2" 2>/dev/null; }

ce_ready() { [ "$(getprop sys.user.0.ce_available)" = true ]; }
secret_permissions() {
  [ ! -L "$1" ] && chown 0:0 "$1" && chmod "$2" "$1" &&
    [ "$(stat -c '%u:%g:%a' "$1")" = "0:0:$2" ]
}

# Commit a value only after a complete write, read-back and permission check.
secret_save() (
  umask 077
  [ ! -L "$1" ] && { [ ! -e "$1" ] || [ -f "$1" ]; } || exit 1
  _sw="$(mktemp "${1%/*}/.write.XXXXXXXX")" || exit 1
  trap 'rm -f "$_sw"' EXIT
  secret_out "$2" >"$_sw" && secret_permissions "$_sw" 600 &&
    secret_out "$2" | cmp -s - "$_sw" && mv -f "$_sw" "$1"
)

# No-clobber: a previous successful copy is acceptable only if byte-identical.
secret_move() (
  [ -f "$1" ] && [ ! -L "$1" ] && [ ! -L "$2" ] || exit 1
  if [ ! -e "$2" ]; then
    _sc="$(mktemp "${2%/*}/.migrate.XXXXXXXX")" || exit 1
    trap 'rm -f "$_sc"' EXIT
    cp "$1" "$_sc" && secret_permissions "$_sc" 600 && cmp -s "$1" "$_sc" &&
      mv -n "$_sc" "$2" || exit 1
  fi
  [ -f "$2" ] && secret_permissions "$2" 600 && cmp -s "$1" "$2" && rm -f "$1"
)

secrets_init() (
  umask 077
  ce_ready && [ ! -L "$SECRETS" ] || exit 1
  # Old .init could be present after a failed copy. Recheck the actual
  # sources even with our new marker, including a leftover rclone config.
  if [ ! -e "$STATE/.config-pending" ] && [ ! -L "$SECRETS/.init" ] && [ -f "$SECRETS/.init" ] &&
     [ "$(cat "$SECRETS/.init" 2>/dev/null)" = v3 ] &&
     [ ! -e "$STATE/creds" ] && [ ! -e "$STATE/keys" ] && [ ! -e "$STATE/rclone.conf" ] &&
     [ ! -L "$STATE/creds" ] && [ ! -L "$STATE/keys" ] && [ ! -L "$STATE/rclone.conf" ] &&
     [ "$(stat -c '%u:%g:%a' "$SECRETS" "$SECRETS/creds" "$SECRETS/keys")" = '0:0:700
0:0:700
0:0:700' ]; then exit 0; fi

  # A helper and a detached worker can both see an unfinished migration.
  # Serialize with imports and password changes before touching either tree.
  locked_operation config secrets_migrate
)

secrets_migrate() (
  if [ -e "$STATE/.config-pending" ]; then
    # Recover *before* recreating any missing directory or accepting another
    # write. Otherwise a later config import might undo a saved passphrase.
    . "$MODDIR/scripts/config-transfer.sh"
    config_recover || exit 1
  fi
  mkdir -p "$SECRETS" && secret_permissions "$SECRETS" 700 && rm -f "$SECRETS/.init" || exit 1
  for _sn in creds keys; do
    _to="$SECRETS/$_sn"; _from="$STATE/$_sn"
    [ ! -L "$_to" ] && mkdir -p "$_to" && secret_permissions "$_to" 700 &&
      ls -A "$_to" >/dev/null || exit 1
    for _sf in "$_to"/* "$_to"/.[!.]* "$_to"/..?*; do
      [ -e "$_sf" ] || [ -L "$_sf" ] || continue
      [ -f "$_sf" ] && secret_permissions "$_sf" 600 || exit 1
    done
    [ ! -L "$_from" ] || exit 1
    [ -e "$_from" ] || continue
    [ -d "$_from" ] && ls -A "$_from" >/dev/null || exit 1
    for _sf in "$_from"/* "$_from"/.[!.]* "$_from"/..?*; do
      [ -e "$_sf" ] || [ -L "$_sf" ] || continue
      secret_move "$_sf" "$_to/${_sf##*/}" || exit 1
    done
    rmdir "$_from" || exit 1
  done
  [ ! -L "$STATE/rclone.conf" ] && [ ! -L "$SECRETS/rclone.conf" ] || exit 1
  if [ -e "$STATE/rclone.conf" ]; then
    secret_move "$STATE/rclone.conf" "$SECRETS/rclone.conf" || exit 1
  fi
  if [ -e "$SECRETS/rclone.conf" ]; then
    [ -f "$SECRETS/rclone.conf" ] && secret_permissions "$SECRETS/rclone.conf" 600 || exit 1
  fi
  migrate_destinations "$STATE/dests" "$SECRETS/creds" || exit 1
  restorecon -R "$SECRETS" 2>/dev/null || :
  secret_save "$SECRETS/.init" v3
)

credential_bridge() (
  umask 077
  [ -f "$MODDIR/etc/vdbackup_helper.dex" ] && [ ! -L "$SECRETS/requests" ] &&
    mkdir -p "$SECRETS/requests" && secret_permissions "$SECRETS/requests" 700 || exit 1
  LD_LIBRARY_PATH='' timeout -s KILL 15 app_process -Djava.class.path="$MODDIR/etc/vdbackup_helper.dex" \
    /system/bin ru.vd171.vdbackup.CredentialBridge "$SECRETS/requests" "$1" 2>/dev/null
)

# Split the optional REST server login BEFORE committing a destination to
# device-encrypted storage. As in older versions, allow a literal @ or / in
# the password and decode %HH escapes only in the login, never in the path.
restic_split() {
  RREPO="$1"; RLOGIN=""
  case "$RREPO" in http://*|https://*) RREPO="rest:$RREPO" ;; esac
  case "$RREPO" in
    rest:http://*|rest:https://*)
      _server="${RREPO#*://}"; _scheme="${RREPO%%://*}"
      case "$_server" in
        *@*) RLOGIN="${_server%@*}"; _server="${_server##*@}" ;;
      esac
      # A query could itself contain a bearer token.
      case "$_server" in ""|/*|*'?'*|*'#'*) return 1 ;; esac
      RREPO="$_scheme://$_server" ;;
    ""|*@*|*://*'?'*) return 1 ;;
  esac
}

pct_dec() (
  _pi="$1"
  while :; do
    case "$_pi" in *%[0-9A-Fa-f][0-9A-Fa-f]*) ;; *) break ;; esac
    _pp="${_pi%%%[0-9A-Fa-f][0-9A-Fa-f]*}"; _pi="${_pi#"$_pp"%}"
    _ph="${_pi%"${_pi#??}"}"; _pi="${_pi#??}"
    case "$_ph" in 00|0[aAdD]) exit 1 ;; esac
    # Android mksh uses an external printf. Keep even encoded login
    # bytes inside the shell, including multi-byte UTF-8 credentials.
    _b=$((0x$_ph)); _octal="\0$((_b/64))$((_b/8%8))$((_b%8))"
    secret_out "$_pp" || exit 1
    if [ -n "${KSH_VERSION:-}" ]; then print -n -- "$_octal"
    else printf '%b' "$_octal"; fi || exit 1
  done
  secret_out "$_pi"
)

dest_id_ok() {
  case "$1" in ""|.*|*/*|*[[:space:]]*) return 1 ;; esac
}

# Only named remotes from rclone.conf, with an optional remote subfolder.
rclone_location_ok() {
  case "$1" in ''|-*|*:*|*/*|*[[:cntrl:]]*) return 1 ;; esac
  case "/$2/" in */../*|*[[:cntrl:]]*) return 1 ;; esac
}

# New immutable CE files are published through a single atomic rename of
# the public descriptor, so a failed update leaves the old pair usable.
save_destination() (
  umask 077
  _dest="$1"; _creds="$2"; _data="$3"
  _id="${_dest##*/}"; _id="${_id%.json}"
  dest_id_ok "$_id" && [ ! -L "$_dest" ] || exit 1
  _type="$(jget "$_data" '.type // "local"')" || exit 1
  _snapshot_only="$(jget "$_data" '.snapshot_only // false')" || exit 1
  [ "$_snapshot_only" != true ] || [ "$_type" = rclone ] || exit 1
  # The ID is used in jobs, manifests and CE file names. A display name
  # can change independently and survives a password-only update.
  _name="$(jget "$_data" '.name // empty')" || exit 1
  if [ -f "$_dest" ] && { [ -z "$_name" ] || [ "$_snapshot_only" = true ]; }; then
    _name="$("$JQ" -r '.name // empty' "$_dest")" || exit 1
  fi
  _login=""; _saved_login=""; _pass=""; _new_pass=""; RREPO=""
  # A failed update owns only its freshly allocated files. An inherited
  # password still belongs to the previous descriptor.
  trap 'if [ -n "$_login" ]; then rm -f "$_login"; fi
        if [ -n "$_new_pass" ]; then rm -f "$_new_pass"; fi' EXIT
  trap 'exit 1' TERM INT HUP
  if [ "$_type" = restic ]; then
    _repo="$(secret_out "$_data" | "$JQ" -er '.repo|strings|select(test("[[:cntrl:]]")|not)|gsub("^\\s+|\\s+$";"")')" &&
      restic_split "$_repo" || exit 1
    if [ -n "$RLOGIN" ]; then
      _login="$(mktemp "$_creds/$_id.rest.XXXXXXXX")" &&
        _auth="$(secret_out "$RLOGIN" | "$JQ" -Rec --arg repo "$RREPO" '{repo:$repo,login:.}')" &&
        secret_save "$_login" "$_auth" || exit 1
    fi
  fi
  if [ "$_type" = restic ] || [ "$_type" = rclone ]; then
    # Updating a repository password from the backup dialog must never
    # recreate a deleted destination or overwrite a changed remote/path.
    _same=false
    if [ -f "$_dest" ] && secret_out "$_data" | "$JQ" -e --slurpfile old "$_dest" --arg repo "$RREPO" '
      def rest_url: if test("^https?://") then "rest:" + . else . end;
      def folder: (. // "") | if test("^/+$") then "/" else sub("/+$";"") end;
      .type == $old[0].type and (if .type == "restic" then $repo == ($old[0].repo | rest_url)
        else .remote == $old[0].remote and (.path | folder) == ($old[0].path | folder) end)' >/dev/null; then
      _same=true
    fi
    # dests-list deliberately omits REST login details. Reuse their
    # handle only for the exact same repository. Never unlink it on failure.
    if [ "$_type" = restic ] && [ "$_same" = true ] && [ -z "$_login" ]; then
      _saved_login="$("$JQ" -r '.login_file // empty' "$_dest")" || exit 1
    fi
    _pwd="$(secret_out "$_data" | "$JQ" -er '(.password // "")|strings|select(test("[\u0000\r\n]")|not)')" || exit 1
    if [ "$_type" = restic ] && [ "$_same" != true ] && [ -z "$_pwd" ] &&
       [ "$(jget "$_data" .edit)" = true ]; then exit 1; fi
    if [ "$_type" = rclone ]; then
      if [ "$_snapshot_only" = true ]; then
        [ "$_same" = true ] && [ -n "$_pwd" ] || exit 1
        # A second open dialog must not replace a password just saved.
        if (restic_repo "$_dest" "$_id"); then exit 1; fi
      fi
      if [ -n "$_pwd" ]; then
        rclone_location_ok "$(jget "$_data" '.remote // empty')" "$(jget "$_data" '.path // empty')" || exit 1
      fi
    fi
    if [ -n "$_pwd" ]; then
      _new_pass="$(mktemp "$_creds/$_id.pass.XXXXXXXX")" &&
        secret_save "$_new_pass" "$_pwd" || exit 1
      _pass="$_new_pass"
    elif [ "$_same" = true ]; then
      _pass="$("$JQ" -r '.pass_file // ""' "$_dest")" || exit 1
    fi
  fi
  [ -z "$_login" ] || _saved_login="${_login##*/}"
  _public="$(secret_out "$_data" | "$JQ" -ces --arg id "$_id" --arg name "$_name" --arg type "$_type" \
    --arg repo "$RREPO" --arg login "$_saved_login" --arg pass "${_pass##*/}" '
      select(length==1)|.[0]|select((.id // $id)==$id)|
      {id:$id,type:$type} + (if $name != "" and $name != $id then {name:$name} else {} end)
      + (if $type=="restic" then {repo:$repo}
        + (if $login != "" then {login_file:$login} else {} end)
      else {remote:(.remote // ""),path:(.path // "")} end)
      + (if $pass != "" then {pass_file:$pass} else {} end)')" || exit 1
  trap '' TERM INT HUP
  secret_save "$_dest" "$_public" || exit 1
  trap - EXIT
)

# Caller may supply either the live trees or a private config-import stage.
# Keep the original in CE for recovery before changing an old descriptor.
keep_legacy_destination() (
  # Every helper invocation retries a failed migration. Reuse a verified
  # copy rather than consuming more space on every progress poll.
  for _backup in "$2/${1##*/}.legacy."????????; do
    if [ -f "$_backup" ] && [ ! -L "$_backup" ] && cmp -s "$1" "$_backup"; then
      secret_permissions "$_backup" 600
      exit $?
    fi
  done
  _backup="$(mktemp "$2/${1##*/}.legacy.XXXXXXXX")" || exit 1
  if cp "$1" "$_backup" && secret_permissions "$_backup" 600 && cmp -s "$1" "$_backup"; then exit 0; fi
  rm -f "$_backup"
  exit 1
)

migrate_destinations() (
  [ ! -L "$1" ] && [ ! -L "$2" ] || exit 1
  [ -e "$1" ] || exit 0
  [ -d "$1" ] && ls -A "$1" >/dev/null || exit 1
  for _d in "$1"/*.json; do
    [ ! -L "$_d" ] || exit 1
    [ -e "$_d" ] || continue
    [ -f "$_d" ] && _json="$(cat "$_d")" || exit 1
    _needs="$(jget "$_json" 'has("password") or ((.repo // "") | test("@|[?]"))')" || exit 1
    [ "$_needs" = false ] && continue
    keep_legacy_destination "$_d" "$2" && save_destination "$_d" "$2" "$_json" || exit 1
  done
)

# Read a sanitized descriptor once. A login is bound to the saved URL so
# it cannot accidentally be reused for a different remote.
restic_repo() {
  unset RESTIC_REST_USERNAME RESTIC_REST_PASSWORD RESTIC_PASSWORD_FILE
  RREPO=""
  [ "$SECRETS_READY" = 1 ] && dest_id_ok "$2" && [ ! -L "$1" ] &&
    _rd="$(cat "$1")" || return 1
  _login="$(jget "$_rd" '.login_file // ""')" || return 1
  _pass="$(jget "$_rd" '.pass_file // ""')" || return 1
  case "$(jget "$_rd" .type)" in
    restic)
      _rr="$(jget "$_rd" '.repo // ""')" && restic_split "$_rr" && [ -z "$RLOGIN" ] || return 1 ;;
    rclone)
      # Never borrow the legacy <id>.pass of a former REST destination.
      [ -n "$_pass" ] && [ -z "$_login" ] &&
        _rr_remote="$(jget "$_rd" '.remote // empty')" && _rr_path="$(jget "$_rd" '.path // empty')" &&
        rclone_location_ok "$_rr_remote" "$_rr_path" || return 1
      RREPO="rclone:$_rr_remote:$(repo_prefix "$_rr_path")-restic" ;;
    *) return 1 ;;
  esac
  case "$_login:$_pass" in */*) return 1 ;; esac
  case "$_pass" in "" ) _pass="$2.pass" ;; "$2.pass."????????) ;; *) return 1 ;; esac
  RESTIC_PASSWORD_FILE="$SECRETS/creds/$_pass"
  [ ! -L "$RESTIC_PASSWORD_FILE" ] && [ -f "$RESTIC_PASSWORD_FILE" ] && [ -s "$RESTIC_PASSWORD_FILE" ] || return 1
  export RESTIC_PASSWORD_FILE
  case "$_login" in "" ) return 0 ;; "$2.rest."????????) ;; *) return 1 ;; esac
  _lf="$SECRETS/creds/$_login"
  [ ! -L "$_lf" ] && [ -f "$_lf" ] &&
    _raw="$("$JQ" -er --arg repo "$RREPO" 'select(.repo==$repo)|.login|strings' "$_lf")" || return 1
  _rp=""; case "$_raw" in *:*) _rp="${_raw#*:}" ;; esac
  RESTIC_REST_USERNAME="$(pct_dec "${_raw%%:*}")" &&
    RESTIC_REST_PASSWORD="$(pct_dec "$_rp")" || return 1
  export RESTIC_REST_USERNAME RESTIC_REST_PASSWORD
}

rclone_tool() {
  if [ -x "$BIN/rclone" ]; then echo "$BIN/rclone"; else echo "$STATE/bin/rclone"; fi
}

# Project the config inside the private pipe. Never expose arbitrary settings,
# embedded URL logins, tokens, or even obscured passwords to the WebUI.
remote_details() {
  "$(rclone_tool)" config dump | "$JQ" -ces --arg n "$1" '
    select(length == 1) | .[0][$n] | objects | select(.type | strings | test("^[a-z0-9]+$")) |
    .type as $be |
    (if $be == "sftp" or $be == "smb" or $be == "ftp" then {host,port,user}
     elif $be == "webdav" then {url,vendor,user}
     elif $be == "s3" then {endpoint,region,provider,access_key_id}
     elif $be == "b2" then {account}
     elif $be == "mega" then {user}
     else {} end) |
    with_entries(select((.value | strings | test("[[:cntrl:]]") | not) and
      ((.key != "url" and .key != "host" and .key != "endpoint") or
       (.value | test("[@?#]") | not)))) |
    {ok:true,name:$n,backend:$be,params:.}'
}

# rclone's "config create name type key=value" exposes even tokens in
# argv. Prepare the new section inside CE instead. Ask the installed
# rclone which options are passwords and send those through its stdin.
save_remote() (
  umask 077
  name="$1"; be="$2"; j="$3"
  rb="$(rclone_tool)"
  [ -x "$rb" ] && [ ! -L "$SECRETS/rclone.conf" ] || exit 1
  tmp="$(mktemp -d "$SECRETS/.remote.XXXXXXXX")" || exit 1
  trap 'rm -rf "$tmp"' EXIT
  trap 'exit 1' TERM INT HUP
  export RCLONE_CONFIG="$tmp/rclone.conf"
  if [ -e "$SECRETS/rclone.conf" ]; then
    cp "$SECRETS/rclone.conf" "$RCLONE_CONFIG" &&
      cmp -s "$SECRETS/rclone.conf" "$RCLONE_CONFIG" || exit 1
    "$rb" config dump > "$tmp/current" || exit 1
  else
    echo '{}' > "$tmp/current" || exit 1
  fi
  "$rb" config providers > "$tmp/providers" &&
    "$JQ" -er --arg be "$be" '.[]|select(.Name==$be)|
      [.Options[]?|select(.IsPassword)|.Name]|join(" ")' "$tmp/providers" > "$tmp/passwords" || exit 1
  passwords="$(cat "$tmp/passwords")" || exit 1
  # Preserve unsubmitted fields byte-for-byte from the previous profile. Only
  # newly supplied passwords should pass through rclone obscure. Omitting edit
  # keeps the original replace-or-create behavior for command-line clients.
  secret_out "$j" | "$JQ" -ces --arg n "$name" --arg be "$be" --arg passwords " $passwords " --slurpfile cfg "$tmp/current" '
    select(length==1 and ($cfg|length)==1) | .[0] | select(.name==$n and .backend==$be) |
    $cfg[0][$n] as $old |
    select((has("edit")|not) or (.edit==false and $old==null) or (.edit==true and $old.type==$be)) |
    (.params // {} | objects |
      if has("password") and ($passwords|contains(" password ")|not) then .pass=.password | del(.password) else . end) as $p |
    select(.edit!=true or .confirm_address==true or
      all("host","port","url","endpoint","user","provider","account","access_key_id";
          . as $k | ($p|has($k)|not) or $p[$k]==($old[$k] // ""))) |
    (if .edit==true then $p | with_entries(select(.value!="" or
      (.key | test("^(host|port|url|vendor|user|endpoint|region|provider|account|access_key_id)$"))))
     else $p end) as $patch |
    (if .edit==true then $old | del(.type) | with_entries(select(.key as $k | $patch | has($k) | not))
     else {} end) as $keep |
    select(all(($keep + $patch)|to_entries[]; (.key|test("^[a-zA-Z0-9_-]+\\z") and ascii_downcase!="type") and
      (.value|type=="string" and (test("[\u0000\r\n]")|not)))) |
    {keep:$keep,params:(if .edit==true then $patch|with_entries(select(.value!="")) else $patch end)}' > "$tmp/params" || exit 1
  if "$JQ" -e --arg n "$name" 'has($n)' "$tmp/current" >/dev/null; then
    "$rb" config delete "$name" || exit 1
  fi
  "$JQ" -r '.params | keys[]' "$tmp/params" > "$tmp/keys" || exit 1
  {
    printf '\n[%s]\ntype = %s\n' "$name" "$be" || exit 1
    "$JQ" -r '.keep | to_entries[] | "\(.key) = \(.value)"' "$tmp/params" || exit 1
    while IFS= read -r k; do
      v="$("$JQ" -r --arg key "$k" '.params[$key]' "$tmp/params")" || exit 1
      case " $passwords " in
        *" $k "*) v="$(secret_line "$v" | "$rb" obscure -)" && [ -n "$v" ] || exit 1 ;;
      esac
      secret_line "$k = $v" || exit 1
    done < "$tmp/keys"
  } >> "$RCLONE_CONFIG" || exit 1
  # Run the backend's configuration step, reread the result, then publish.
  "$rb" config update "$name" --non-interactive &&
    "$rb" config dump > "$tmp/check" &&
    "$JQ" -e --arg n "$name" --arg b "$be" --slurpfile staged "$tmp/params" '
      .[$n] as $saved | $saved.type==$b and all($staged[0].keep|to_entries[]; $saved[.key]==.value)' "$tmp/check" &&
    secret_permissions "$RCLONE_CONFIG" 600 &&
    mv -f "$RCLONE_CONFIG" "$SECRETS/rclone.conf"
)
