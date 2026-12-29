#!/bin/sh
. "$(dirname "$0")/worker-fixture.sh"
# Simulate Android settings locally and log every attempt to change them.
cat >> "$scripts/common.sh" <<'END'
fw() {
  [ "$1" = settings ] || return 0
  f="$STATE/$4"
  case "$2" in
    get) cat "$f" ;;
    put|delete)
      echo "$4" >> "$STATE/mutations"
      [ "$FAIL" != "$4" ] || return 1
      echo "${5:-null}" > "$f" ;;
  esac
}
END
snap="$state/verifier.snap"
a="$state/verifier_verify_adb_installs"; b="$state/package_verifier_user_consent"
printf '1\nnull\n' > "$snap"; echo 0 > "$a"; echo -1 > "$b"
"$scripts/worker.sh" backup op-test-1 "$(b64 "{\"package\":\"$pkg\",\"dry_run\":true}")" >/dev/null 2>&1 || :
test -s "$snap" && test ! -e "$state/mutations"
! grep -qE 'verifier_verify_adb_installs|package_verifier_user_consent|verifier.snap' "$scripts/worker.sh"
printf '\nnull\n' > "$snap"
helper boot-sweep '' >/dev/null
test -s "$snap" && test ! -e "$state/mutations"
printf '1\nnull\n' > "$snap"
FAIL=package_verifier_user_consent; export FAIL
helper boot-sweep '' >/dev/null
test -s "$snap" && test "$(cat "$a")" = 1 && test "$(cat "$b")" = -1
FAIL=
helper boot-sweep '' >/dev/null
test ! -e "$snap" && test "$(cat "$b")" = null
helper boot-sweep '' >/dev/null
test "$(wc -l < "$state/mutations")" -eq 3
echo "Worker isolation, legacy snapshot validation and retry passed"
