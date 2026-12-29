#!/bin/sh
. "$(dirname "$0")/worker-fixture.sh"
check_mirror() {
  id="op-test-$1"
  args=$(jq -nc --arg pkg "$pkg" --argjson opts "$3" '{package:$pkg,packages:[$pkg],mode:"mirror",items:["data"]} + $opts')
  "$scripts/worker.sh" "$2" "$id" "$(b64 "$args")" >"$logs/$id.out" 2>&1 || :
  jq -e '.done and (.ok == false) and .code=="ERR_MIRROR_ENC"' "$logs/progress-$id.json" >/dev/null ||
    { cat "$logs/$id.out" "$logs/progress-$id.json"; exit 1; }
}
check_mirror data backup '{"encrypt_data":true}'
check_mirror apk backup '{"encrypt_apk":true}'
check_mirror batch backup-batch '{"password":"example"}'
echo '{"encrypt_data":true}' > "$state/config.json"
check_mirror auto backup-batch '{"auto":true}'
check_mirror stale backup '{"encrypt_data":false}'
helper schedule-set '{"id":"daily","all":true,"mode":"mirror"}' | jq -e '.code=="ERR_MIRROR_ENC"' >/dev/null
test ! -d "$backups/.mirror"
echo "Mirror protection passed"
