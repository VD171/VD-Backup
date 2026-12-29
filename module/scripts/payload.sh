#!/system/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
# All work files (including cleartext, hashes and status records) are private.
# Never let age truncate an existing output or expose an unauthenticated prefix.
enc_age() (
  umask 077
  [ -n "$PW" ] && [ ! -e "$1" ] && [ ! -L "$1" ] || exit 1
  w="$(mktemp -d "$STAGING/enc.$OPID.XXXXXXXX")" || exit 1
  trap 'rm -rf "$w"' EXIT
  cat > "$w/plain" && [ -s "$w/plain" ] &&
    { secret_line "$PW"; secret_line "$PW"; } | age_pty -p "$w/plain" "$w/sealed" >/dev/null 2>&1 &&
    [ -s "$w/sealed" ] && mv -n "$w/sealed" "$1" && [ ! -e "$w/sealed" ] && [ -s "$1" ]
)

dec_age() (
  umask 077
  [ -n "$PW" ] && [ -s "$1" ] || exit 1
  w="$(mktemp -d "$STAGING/dec.$OPID.XXXXXXXX")" || exit 1
  trap 'rm -rf "$w"' EXIT
  secret_line "$PW" | age_pty -d "$1" "$w/plain" >/dev/null 2>&1 &&
    [ -s "$w/plain" ] && cat "$w/plain"
)

# Keep successful producer statuses explicitly. Neither dash nor all Android
# shells support pipefail. Read back the entire compressed stream as well.
pack_checked() ( # destination, compression, optional index (or -), tar arguments...
  umask 077
  out="$1"; compression="$2"; index="$3"; shift 3
  w="$(mktemp -d "$STAGING/pack.$OPID.XXXXXXXX")" || exit 1
  trap 'rm -rf "$w"' EXIT
  { exec_ns "$TAR" "$@" && echo ok > "$w/created"; } |
    comp "$compression" > "$w/packed" || exit 1
  [ -s "$w/created" ] && [ -s "$w/packed" ] || exit 1
  case "$out" in
    *.age)
      digest="$(file_hash "$w/packed")" &&
        enc_age "$out" < "$w/packed" && rm "$w/packed" &&
        dec_age "$out" > "$w/packed" &&
        [ "$(file_hash "$w/packed")" = "$digest" ] || exit 1 ;;
  esac
  case "$index" in -) index=/dev/null ;; esac
  { case "$compression" in
      gzip) "$GZIP" -dc ;; lz4) "$ZSTD" -dq --format=lz4 -c ;;
      none) cat ;; *) "$ZSTD" -dqc ;;
    esac < "$w/packed" && echo ok > "$w/decoded"; } |
    exec_ns "$TAR" -itv > "$index" || exit 1
  [ -s "$w/decoded" ] || exit 1
  case "$out" in *.age) exit 0 ;; esac
  mv -n "$w/packed" "$out" && [ ! -e "$w/packed" ] && [ -s "$out" ]
)

# Read sensitive metadata back before it can replace the private original.
seal_file() (
  [ -s "$1" ] && enc_age "$2" < "$1" || exit 1
  check="$(mktemp "$STAGING/check.$OPID.XXXXXXXX")" || exit 1
  trap 'rm -f "$check"' EXIT
  dec_age "$2" > "$check" && cmp -s "$1" "$check"
)

write_digest() {
  _dg="$(file_hash "$1")" && printf '%s\n' "$_dg" > "$2" &&
    [ "$(cat "$2")" = "$_dg" ]
}

manifest_ready() {
  "$JQ" -se 'length==1 and (.[0] | .format_version==1 and
    (if .kind=="special" then (.items|length)>0
     elif .kind then (.sha256 | test("^[0-9a-f]{64}$"))
     else ((.items|length)+(.package.apk.files|length))>0 end))' "$1" >/dev/null &&
    write_digest "$1" "$1.sha256"
}

# The public inventory binds ciphertexts to the selected scope. It detects
# missing and damaged files without a password. Only the decrypted manifest
# is authoritative for installation or for changes to application data.
seal_meta() (
  umask 077
  d="$1"; m="$d/manifest.json"
  w="$(mktemp -d "$STAGING/seal.$OPID.XXXXXXXX")" || exit 1
  trap 'rm -rf "$w"' EXIT
  "$JQ" -ce "$2 | select(type==\"object\")" "$m" > "$w/stub" &&
    seal_file "$w/stub" "$d/stub.pass.age" || exit 1
  # A CE key is optional for listing. A failed write must never leave a
  # truncated device stub in a version that can be published.
  if device_keys; then
    "$AGE" -R "$SECRETS/keys/age.pub" -o "$w/device" "$w/stub" 2>/dev/null &&
      [ -s "$w/device" ] && mv "$w/device" "$d/stub.dev.age" || exit 1
  fi
  seal_file "$m" "$d/manifest.full.age" &&
    write_digest "$m" "$d/manifest.full.age.sha256" &&
    scope="$(repo_scope "$U" "$VERSION_GROUP")" || exit 1
  for f in "$d"/* "$d"/.[!.]* "$d"/..?*; do
    [ ! -L "$f" ] || exit 1
    [ -e "$f" ] || continue
    case "${f##*/}" in
      manifest.json|manifest.json.sha256|manifest.full.age.sha256|RECOVERY.md) continue ;;
      *.age|*.apk.zst) ;;
      *) exit 1 ;;
    esac
    [ -f "$f" ] && [ -s "$f" ] && [ ! -L "$f" ] &&
      hash="$(file_hash "$f")" && bytes="$(stat -c %s "$f")" &&
      "$JQ" -nc --arg file "${f##*/}" --arg h "$hash" --argjson b "$bytes" \
        '{file:$file,sha256:$h,bytes:$b}' >> "$w/files" || exit 1
  done
  "$JQ" -ce --arg s "$scope" --arg v "${d##*/}" --slurpfile files "$w/files" \
    '{format_version, created_at, created_epoch, mode, encrypted:true, scope:$s, version:$v, payloads:$files}
     + (if .kind then {kind:.kind} else {} end)' "$m" > "$w/marker" &&
    write_digest "$w/marker" "$d/manifest.json.sha256" &&
    mv -f "$w/marker" "$m" && verify_sealed "$d"
)

verify_sealed() (
  m="$1/manifest.json"
  regular_input "$m" && regular_input "$m.sha256" &&
    [ "$(file_hash "$m")" = "$(cat "$m.sha256")" ] &&
    "$JQ" -se 'length==1 and (.[0] | .encrypted==true and
      (.payloads|type=="array") and any(.payloads[]; .file=="manifest.full.age") and
      any(.payloads[]; .file=="stub.pass.age") and
      any(.payloads[]; (.file|IN("manifest.full.age","stub.pass.age","stub.dev.age")|not)) and
      ([.payloads[].file]|unique|length)==(.payloads|length) and
      all(.payloads[]; (.file|test("^[a-zA-Z0-9_][a-zA-Z0-9_.-]*[.](age|apk[.]zst)\\z")) and
        (.sha256|test("^[a-f0-9]{64}\\z")) and (.bytes|type=="number" and .>0)))' "$m" >/dev/null || exit 1
  records="$("$JQ" -r '.payloads[]|[.file,.sha256,.bytes]|@tsv' "$m")" || exit 1
  while read -r name sha size; do
    regular_input "$1/$name" && [ "$(stat -c %s "$1/$name")" = "$size" ] &&
      [ "$(file_hash "$1/$name")" = "$sha" ] || exit 1
  done <<EOF
$records
EOF
)
