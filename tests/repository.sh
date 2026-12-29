#!/bin/sh
# Run the real helper with an isolated store and a mock rclone.
. "$(dirname "$0")/worker-fixture.sh"
version=20261225T090102Z_42
leaf="$backups/$pkg/$version"
mkdir -p "$leaf"
printf '{"format_version":1,"package":{"name":"%s","versionCode":42},"mode":"full","user_id":0}\n' "$pkg" > "$leaf/manifest.json"
check() {
  result=$(helper delete-backup "$(jq -nc --arg ref "$1" --argjson u "$2" '{ref:$ref,user:$u}')")
  printf '%s' "$result" | jq -e ".ok==$3" >/dev/null || { echo "unexpected delete $1 $result"; exit 1; }
}
for ref in "$backups" "$backups/" "$backups/$pkg" "$backups/$pkg/" "$leaf/" "$leaf/." "$leaf/.." "$leaf/manifest.json" "$backups/$pkg//$version" "$backups/$pkg/./$version"; do
  check "$ref" 0 false
done
check "$leaf" 10 false
check "$leaf" null false
ln -s "$leaf" "$backups/$pkg/20261225T090102Z-aaaaaaaaaaaa_42"
check "$backups/$pkg/20261225T090102Z-aaaaaaaaaaaa_42" 0 false
mkdir "$backups/$pkg/20261225T090102Z_43"
cp "$leaf/manifest.json" "$backups/$pkg/20261225T090102Z_43/"
check "$backups/$pkg/20261225T090102Z_43" 0 false
for grp in .paths .special .adb .keystore; do
  type=${grp#.}; dir="$backups/$grp/${version%_*}"
  if [ "$grp" = .paths ]; then type=path; dir="$backups/$grp/data_media_0_docs_${version%_*}"; fi
  mkdir -p "$dir"
  printf '{"format_version":1,"kind":"%s"}\n' "$type" > "$dir/manifest.json"
  check "$backups/$grp/" 0 false
  check "$dir" 0 true
  [ ! -e "$dir" ]
done
mir="$backups/.mirror/vdbackup/$pkg"
mkdir -p "$mir/data"
cp "$leaf/manifest.json" "$mir/meta.json"
check "$backups/.mirror/vdbackup" 0 false
check "$mir" 0 true
[ -f "$leaf/manifest.json" ]
check "$leaf" 0 true
[ ! -e "$leaf" ]

cat > "$bin/rclone" <<'MOCK'
#!/bin/sh
case " $* " in
  *' lsjson '*) printf '[{"Path":"com.example.fixture/20261225T090102Z_42/manifest.json"}]\n' ;;
  *' purge '*) printf '%s\n' "$*" >> "$RLOG" ;;
  *) exit 1 ;;
esac
MOCK
chmod +x "$bin/rclone"
export RLOG="$root/rlog"
printf '{"type":"rclone","remote":"fixture","path":"backup"}\n' > "$state/dests/cloud.json"
for bad in '' / "$pkg" "$pkg/" "$pkg/." "$pkg/.." "$pkg//$version" "$pkg/$version/" "$pkg/other" "$pkg/20261225T090102Z_43" ".$pkg/$version"; do
  helper rclone-delete "{\"dest\":\"cloud\",\"rref\":\"$bad\"}" | jq -e '.ok==false' >/dev/null
done
[ ! -f "$RLOG" ]
helper rclone-delete "{\"dest\":\"cloud\",\"rref\":\"$pkg/$version\"}" | jq -e '.ok==true' >/dev/null
grep -F "purge fixture:backup/vdbackup/$pkg/$version" "$RLOG" >/dev/null
echo 'repository deletion guards passed'
