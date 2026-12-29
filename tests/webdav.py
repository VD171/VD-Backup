"""Run with python3 tests/webdav.py [sh|mksh|bash]. Real WebDAV uses loopback only."""
import base64
from http.server import BaseHTTPRequestHandler, HTTPServer
import json
import os
from pathlib import Path
import shutil
import socket
import subprocess
import sys
import tempfile
import threading
import time


def check(mode, result, path="my phone/", timeout=5, accessible=False):
    (root / "state/dests/cloud.json").write_text(json.dumps(
        dict(id="cloud", type="rclone", remote="dav", path=path)))
    for verb, field in [("dest-test", "id"), ("rclone-list", "dest")]:
        request = json.dumps({field: "cloud", "timeout": timeout}).encode()
        proc = subprocess.run([shell, root / "scripts/helper.sh", verb, base64.b64encode(request)],
                              env=dict(os.environ, MODE=mode, ROOT=str(root)),
                              text=True, capture_output=True, timeout=timeout + 3, check=True)
        assert "DO_NOT_LOG" not in proc.stdout + proc.stderr
        response = json.loads(proc.stdout)
        if verb == "dest-test" and (accessible or not isinstance(result, str)):
            # Connection status says nothing about the contents of either repository.
            assert response == {"ok": True, "reachable": True}, (mode, verb, response)
        elif isinstance(result, str):
            assert response.get("ok") is False and response.get("code") == result, (mode, verb, response)
        else:
            listed, count = result
            assert response["ok"] and response["reachable"], (mode, response)
            assert (response["listed"], response["count"]) == (listed, count), (mode, response)
            assert response["empty"] is (count == 0)
            items = response["backups"]
            assert len(items) == count
            if count:
                versions = ["20261225T090102Z_42", "20261225T090103Z-012345678abc_43"][:count]
                assert sorted(items, key=lambda item: item["tsvc"]) == [
                    dict(dest="cloud", package="my.app", tsvc=version, rref="my.app/" + version)
                    for version in versions
                ]
    assert not list((root / "state/staging").glob("rclone.*"))


def http_errors():
    # Drive real rclone PROPFIND requests against known status codes. Server
    # response bodies can contain private details, including on errors.
    class Failure(BaseHTTPRequestHandler):
        def do_PROPFIND(self):
            self.send_error(self.server.status, explain="DO_NOT_LOG")

        def log_message(self, *args):
            pass

    cfg = root / "secrets/rclone.conf"
    with HTTPServer(("127.0.0.1", 0), Failure) as server:
        cfg.write_text(f"[dav]\ntype = webdav\nurl = http://127.0.0.1:{server.server_port}/\nvendor = other\n")
        thread = threading.Thread(target=server.serve_forever)
        thread.start()
        try:
            for status, code in [(401, "AUTH"), (403, "PERMISSION"), (405, "PATH"), (504, "TIMEOUT")]:
                server.status = status
                check(f"http-{status}", "ERR_DEST_" + code)
        finally:
            server.shutdown()
            thread.join()
    for url in ("http://127.0.0.1:bad/", "127.0.0.1:99", "http://[::1"):
        cfg.write_text(f"[dav]\ntype = webdav\nurl = {url}\nvendor = other\n")
        check("invalid-endpoint", "ERR_DEST_PATH")


def loopback(rclone):
    remote = root / "remote"
    (remote / "my phone").mkdir(parents=True)
    (remote / "file").touch()
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        addr = "127.0.0.1:%d" % sock.getsockname()[1]
    cfg = root / "secrets/rclone.conf"
    cfg.write_text("[dav]\ntype = webdav\nurl = http://%s/\nvendor = other\n" % addr)
    server = subprocess.Popen([rclone, "--config", cfg, "serve", "webdav", "--addr", addr,
                               "--dir-cache-time", "0", "--poll-interval", "0", remote])
    try:
        for _ in range(50):
            try:
                socket.create_connection(tuple(addr.split(":")), timeout=0.1).close()
                break
            except OSError:
                time.sleep(0.1)
        check("new", (False, 0))
        check("root", (False, 0), "")
        check("absolute-root", (False, 0), "/")
        check("wrong-parent", "ERR_DEST_PATH", "missing")
        check("file", "ERR_DEST_PATH", "file")
        # rclone includes the unquoted path in its file-collision error.
        (remote / "timeout").mkdir()
        (remote / "timeout/vdbackup").touch()
        check("collision", "ERR_DEST_PATH", "timeout")
        folder = remote / "my phone/vdbackup"
        (remote / "empty/vdbackup").mkdir(parents=True)
        check("empty", (True, 0), "empty")
        (remote / "empty/vdbackup-restic").mkdir()
        (remote / "empty/vdbackup-restic/config").write_text("{}")
        (remote / "empty/vdbackup/my.app").mkdir()
        (remote / "empty/vdbackup/my.app/meta.json").write_text("{}")
        check("snapshot-and-mirror", (True, 0), "empty/")
        manifest = root / "manifest.json"
        manifest.write_text("{}")
        subprocess.run([rclone, "--config", cfg, "copyto", manifest,
                        "dav:my phone/vdbackup/my.app/20261225T090102Z_42/manifest.json"], timeout=10, check=True)
        assert (folder / "my.app/20261225T090102Z_42/manifest.json").read_text() == "{}"
        (folder / "my.app/20261225T090102Z_42/data").mkdir()
        (folder / "my.app/20261225T090102Z_42/data/manifest.json").write_text("{}")
        for version in ("20261225T090103Z-012345678abc_43", "20261225T090104Ztmp_42",
                        "20261225T090105Z_43bad"):
            (folder / "my.app" / version).mkdir()
            (folder / "my.app" / version / "manifest.json").write_text("{}")
        check("populated", (True, 2))
    finally:
        server.terminate()
        server.wait(timeout=5)


shell = sys.argv[1] if len(sys.argv) > 1 else "sh"
scripts = Path(__file__).resolve().parents[1] / "module/scripts"
with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    shutil.copytree(scripts, root / "scripts")
    (root / "state/dests").mkdir(parents=True)
    (root / "state/bin").mkdir()
    (root / "secrets").mkdir()
    (root / "secrets/.init").touch()
    common = root / "scripts/common.sh"
    common.write_text("getprop() { echo x86_64; }\n" +
                      common.read_text().replace("STATE=/data/adb/vdbackup", 'STATE="$ROOT/state"') +
                      '\nexec_ns() { "$@"; }\n')
    helper = root / "scripts/helper.sh"
    helper.write_text(helper.read_text().replace("SECRETS=/data/misc_ce/0/vdbackup", 'SECRETS="$ROOT/secrets"'))
    # No bundled rclone. Test and List must both select the same lite addon.
    fake = root / "state/bin/rclone"
    fake.write_text(r'''#!/bin/sh
printf '%s\n' "$*" >> "$ROOT/calls"
echo 'DO_NOT_LOG' >&2
for last; do :; done
case "$MODE:$last" in
  fresh:dav:my\ phone) echo '[]'; exit 0 ;;
  child:dav:my\ phone) echo '[{"Path":"vdbackup","IsDir":true}]'; exit 0 ;;
  blocked:dav:my\ phone) echo 'HTTP 403 Forbidden' >&2; exit 1 ;;
esac
case "$MODE" in
  fresh|wrong|child|blocked) exit 3 ;;
  denied) echo '403 Forbidden' >&2; exit 1 ;;
  denied3) echo 'permission denied' >&2; exit 3 ;;
  invalid) echo 'Failed to create file system for "dav:timeout/vdbackup": 400 Bad Request' >&2; exit 1 ;;
  slow) echo 'context deadline exceeded' >&2; exit 1 ;;
  offline) echo 'dial tcp: connection refused' >&2; exit 1 ;;
  unexec) exit 126 ;;
  auth) echo '401 Unauthorized' >&2; exit 1 ;;
  timeout) exit 124 ;;
  stall) trap '' TERM; exec sleep 10 ;;
  config) echo "didn't find section in config file" >&2; exit 1 ;;
  parse) echo '[bad' ;;
  partial) echo '[]'; exit 1 ;;
  *) echo '[{"Path":"my.app/20261225T090102Z_42/manifest.json"}]' ;;
esac
''')
    fake.chmod(0o700)
    check("success", (True, 1))
    first, second = (root / "calls").read_text().splitlines()
    assert first.endswith(" dav:my phone") and " -R " not in first
    assert second.endswith(" dav:my phone/vdbackup") and " -R " in second
    for call in (first, second):
        assert " lsjson " in call and "--config %s/secrets/rclone.conf" % root in call
    check("fresh", (False, 0))
    check("wrong", "ERR_DEST_PATH")
    # A nested listing failure can coexist with a reachable parent.
    check("child", "ERR_DEST_PATH", accessible=True)
    check("blocked", "ERR_DEST_PERMISSION")
    check("denied", "ERR_DEST_PERMISSION")
    check("denied3", "ERR_DEST_PERMISSION")
    check("invalid", "ERR_DEST_PATH")
    check("traversal", "ERR_DEST_PATH", "../")
    check("offline", "ERR_DEST_UNREACH")
    check("unexec", "ERR_DEST_TOOL")
    check("slow", "ERR_DEST_TIMEOUT")
    check("auth", "ERR_DEST_AUTH")
    check("timeout", "ERR_DEST_TIMEOUT")
    check("stall", "ERR_DEST_TIMEOUT", timeout=1)
    check("config", "ERR_DEST_CONFIG")
    check("parse", "ERR_DEST_PARSE")
    check("partial", "ERR_DEST_LIST")
    fake.unlink()
    # The release uses the bundled binary or the verified addon. If both
    # are absent, the UI must be able to offer the addon on a lite build.
    check("offline-build", "ERR_NO_CLOUD")
    (root / "etc").mkdir()
    (root / "etc/cloud_addons.json").write_text("{}")
    check("lite-build", "ERR_CLOUD_FETCHABLE")
    if shutil.which("rclone"):
        fake.symlink_to(shutil.which("rclone"))
        http_errors()
        loopback(shutil.which("rclone"))
    else:
        print("rclone unavailable, skipped loopback WebDAV")
    audit = (root / "state/logs/audit.jsonl").read_text()
    assert "DO_NOT_LOG" not in audit and "my phone" not in audit and "127.0.0.1" not in audit
    assert all("seconds" in json.loads(line) for line in audit.splitlines())
    print(shell, "WebDAV checks passed")
