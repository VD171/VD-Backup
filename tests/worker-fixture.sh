# Host-only fixture, sourced from tests/*.sh. All writes stay in a fresh temp tree.
# Replace Android's framework and mount namespace, run the actual dispatcher + tools.
set -eu
cd "$(dirname "$0")/.."
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
shell=$(command -v "${WORKER_SHELL:-sh}")
scripts="$root/scripts"
bin="$root/bin/arm64-v8a"
state="$root/data/adb/vdbackup"
logs="$state/logs"
pkg=com.example.fixture
src="$root/data/user/0/$pkg"
backups="$root/data/media/0/VDBackup"
mkdir -p "$scripts" "$bin" "$state/dests" "$logs" "$src" "$backups" "$root/data/local/tmp"
printf 'sample\n' > "$src/input"
printf '{}\n' > "$state/config.json"
cp module/module.prop "$root/"
# Dispatcher unit tests run ticks explicitly. Integration tests can opt in to the daemon.
touch "$root/.scheduler.skip"
for file in module/scripts/*.sh; do
  sed -e "1s|^#!.*|#!$shell|" \
      -e "s@/data/\(adb\|data\|media\|user\|local\|misc\|system\)@$root/data/\1@g" \
      -e "s@/sys/power/wake_@$root/wake_@g" -e "s@/proc/\$\$/oom_score_adj@$root/oom_score@g" \
      -e "s@/sys/fs/cgroup/cgroup.procs@$root/cgroup.procs@g" \
      "$file" > "$scripts/${file##*/}"
done
# Replace only the system executable paths, leaving the APK launcher and its
# environment cleanup in place. The mock app_process uses host utilities.
sed -i -e "s@/system/bin/env@$(command -v env)@" \
       -e "s@/system/bin/timeout@$(command -v timeout)@" \
       -e "s@/system/bin/app_process@$bin/app_process@" \
       -e 's@PATH=/system/bin:[a-z_/:]*@PATH=/usr/bin:/bin@' "$scripts/apk.sh"
chmod +x "$scripts/"*.sh
# Make pidof return no matches so the test never attempts to quiesce an app.
printf '#!/bin/sh\nexit 1\n' > "$bin/pidof"
chmod +x "$bin/pidof"
ln -s "$(command -v jq)" "$bin/jq"
printf 'getprop() { :; }\n' > "$scripts/framework.sh"
cat "$scripts/common.sh" >> "$scripts/framework.sh"
mv "$scripts/framework.sh" "$scripts/common.sh"
cat >> "$scripts/common.sh" <<'SH'
exec_ns() { "$@"; }
fw() { :; }
SH
export TEST_TAR
TEST_TAR=$(command -v tar)
cat > "$bin/tar" <<'SH'
#!/bin/sh
if [ "$1" = --help ] && [ "${NO_SNAR:-}" = 1 ]; then echo '-p'; exit; fi
case " $* " in
  *" -c "*)
    case "${ARCHIVE_TEST:-}" in
      fatal) exit 2 ;;
      slow) exec sleep 30 ;;
    esac ;;
esac
exec "$TEST_TAR" "$@"
SH
chmod +x "$bin/tar"
b64() { printf '%s' "$1" | base64 | tr -d '\n'; }
helper() { "$scripts/helper.sh" "$1" "$(b64 "$2")"; }
