// Exercise the actual WebUI request encoder and Java bridge with synthetic data.
// Run with Node 18+ and a JDK 11+ on PATH or under JAVA_HOME.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const os = require("node:os");
const vm = require("node:vm");
const { spawnSync } = require("node:child_process");
const { webcrypto, randomBytes, createHash } = require("node:crypto");
const dir = fs.mkdtempSync(path.join(os.tmpdir(), "vd-bridge-"));
const webroot = path.join(__dirname, "../module/webroot");
const randomOnly = { getRandomValues: webcrypto.getRandomValues.bind(webcrypto) };
let loads = 0;
const scope = {
  Shell: {}, window: { crypto: webcrypto, addEventListener() {} },
  navigator: {}, setTimeout, clearTimeout, TextEncoder, atob, btoa,
  document: {
    addEventListener() {}, createElement(tag) { assert.equal(tag, "script"); return {}; },
    head: { appendChild(script) {
      assert.equal(script.src, "vendor/forge.min.js");
      const lib = fs.readFileSync(path.join(webroot, script.src));
      assert.equal(createHash("sha256").update(lib).digest("hex"),
        "18d1bb0d35da9b8a9272abe2f04643adf97981c685ad1ab44a290f8e5103a321");
      loads++;
      vm.runInContext(lib.toString(), scope);
      // The fallback must supply its own secure OAEP seed as well as key and IV.
      scope.window.forge.random.getBytes = () => { throw new Error("unexpected Forge RNG"); };
      script.onload();
    } }
  }
};
scope.self = scope.window;
function java(tool, args, input) {
  const bin = process.env.JAVA_HOME ? path.join(process.env.JAVA_HOME, "bin", tool) : tool;
  const r = spawnSync(bin, args, { input, encoding: "utf8", timeout: 20000 });
  if (r.error) throw r.error;
  return r;
}
function bridge(verb, input) {
  return java("java", ["-cp", dir, "ru.vd171.vdbackup.CredentialBridge", dir, verb], input);
}
// Exercise the actual pipe, Base64 decoding, shell builtins and CE writer.
// The host JVM replaces Android's app_process in an isolated module tree.
async function checkDispatcher() {
  const scripts = path.join(dir, "scripts");
  const bin = path.join(dir, "bin/arm64-v8a");
  fs.cpSync(path.join(__dirname, "../module/scripts"), scripts, { recursive: true });
  fs.mkdirSync(bin, { recursive: true });
  fs.mkdirSync(path.join(dir, "etc"));
  // The original v1.29 DEX has Helper but cannot issue a one-time key.
  const dex = fs.readFileSync(path.join(__dirname, "../module/etc/vdbackup_helper.dex"));
  assert.equal(dex.subarray(0, 4).toString(), "dex\n");
  assert.equal(dex.readUInt32LE(32), dex.length, "truncated helper DEX");
  for (const name of ["Helper", "CredentialBridge"]) {
    assert.ok(dex.includes("Lru/vd171/vdbackup/" + name + ";"), "missing DEX class " + name);
  }
  fs.writeFileSync(path.join(dir, "etc/vdbackup_helper.dex"), dex);
  fs.writeFileSync(path.join(bin, "app_process"), `#!/bin/sh
case "$1:$2:$3" in -Djava.class.path="$ROOT/etc/vdbackup_helper.dex":/system/bin:ru.vd171.vdbackup.CredentialBridge) ;; *) exit 1 ;; esac
shift 2
exec java -cp "$ROOT" "$@"
`, { mode: 0o755 });
  const common = path.join(scripts, "common.sh");
  fs.writeFileSync(common, 'getprop() { echo true; }\n' +
    fs.readFileSync(common, "utf8").replace("STATE=/data/adb/vdbackup", 'STATE="$ROOT/state"') +
    `\nchown() { :; }
stat() { shift 2; command stat -c '0:0:%a' "$@"; }
restorecon() { :; }\n`);
  const helper = path.join(scripts, "helper.sh");
  fs.writeFileSync(helper, fs.readFileSync(helper, "utf8").replace(
    "SECRETS=/data/misc_ce/0/vdbackup", 'SECRETS="$ROOT/secrets"'));
  const env = { ...process.env, ROOT: dir };
  if (env.JAVA_HOME) env.PATH = path.join(env.JAVA_HOME, "bin") + path.delimiter + env.PATH;
  const calls = [];
  let corrupt = false;
  scope.execCommand = async cmd => {
    const m = cmd.match(/\/helper\.sh ([\w-]+) '([^']*)'$/);
    assert.ok(m && !cmd.includes("DEMO_SECRET"));
    calls.push(m[1]);
    if (m[1] === "credential-key") assert.equal(m[2], "");
    else if (m[1] === "pass-status") assert.equal(m[2], btoa("{}"));
    else if (m[2] !== btoa('{"password":""}')) {
      assert.match(m[2], /^sealed:[a-f0-9-]{36}:[A-Za-z0-9+/]{342}==:[A-Za-z0-9+/]{16}:[A-Za-z0-9+/]+=*$/);
      if (corrupt) m[2] = m[2].slice(0, -4);
    }
    const r = spawnSync(env.WORKER_SHELL || "sh", [helper, m[1], m[2]],
      { env, encoding: "utf8", timeout: 20000 });
    assert.equal(r.status, 0, r.stderr);
    assert.ok(!r.stdout.includes("DEMO_SECRET") && !r.stderr.includes("DEMO_SECRET"));
    return r;
  };
  const password = "DEMO_SECRET 密码 \\ end";
  const out = await scope.helper("pass-set-app", { package: "com.example.demo", password });
  assert.ok(out.ok && out.set, JSON.stringify(out));
  assert.equal(fs.readFileSync(path.join(dir, "secrets/creds/pass.app.com.example.demo"), "utf8"), password);
  const dest = { id: "移动云盘", type: "rclone", remote: "fixture", path: "手机" };
  const destFile = path.join(dir, "state/dests/移动云盘.json");
  fs.mkdirSync(path.dirname(destFile), { recursive: true });
  fs.writeFileSync(destFile, JSON.stringify(dest));
  const saved = await scope.helper("dest-add", { ...dest, snapshot_only: true, password });
  assert.ok(saved.ok && saved.saved === dest.id, JSON.stringify(saved));
  const descriptor = JSON.parse(fs.readFileSync(destFile, "utf8"));
  assert.ok(!JSON.stringify(descriptor).includes("DEMO_SECRET"));
  const repoPassword = path.join(dir, "secrets/creds", descriptor.pass_file);
  assert.equal(fs.readFileSync(repoPassword, "utf8"), password);
  assert.equal(fs.statSync(repoPassword).mode & 0o777, 0o600);
  const file = path.join(dir, "secrets/creds/pass.global");
  const input = {}, confirm = {}, button = {}, status = {};
  const elements = { "#set-gpass": input, "#set-gpass-confirm": confirm,
    "#set-gpass-save": button, "#set-gpass-status": status };
  scope.document.querySelector = id => elements[id];
  const zh = JSON.parse(fs.readFileSync(path.join(webroot, "lang/zh.json")));
  scope.I18N = { t: key => zh[key] || key };
  async function save(value, ok, expectedCalls = ["credential-key", "pass-set-global"]) {
    calls.length = 0;
    input.value = confirm.value = value;
    assert.equal(await scope.saveGlobalPassphrase(), ok, status.textContent);
    assert.deepEqual(calls, expectedCalls);
    assert.equal(button.disabled, false);
    assert.equal(input.value, ok ? "" : value);
    assert.equal(confirm.value, input.value);
    if (ok) {
      assert.equal(status.textContent, zh.settings_gpass_saved);
      assert.equal(fs.readFileSync(file, "utf8"), value);
      assert.equal(fs.statSync(file).mode & 0o777, 0o600);
    }
  }
  await save(password, true);
  scope.window.crypto = randomOnly;
  await save("  ' \" $() 🗝️ " + password + "  ", true);
  scope.window.crypto = { ...randomOnly, subtle: {
    async importKey() { throw new Error("NotSupportedError"); }
  } };
  await save(password + " rejected import", true);
  scope.window.crypto = { ...randomOnly, subtle: {
    importKey: webcrypto.subtle.importKey.bind(webcrypto.subtle),
    async encrypt() { throw new Error("NotSupportedError"); }
  } };
  await save(password + " rejected encrypt", true);
  scope.window.crypto = webcrypto;
  scope.TextEncoder = undefined;
  await save(password + " no encoder", true);
  scope.TextEncoder = TextEncoder;
  scope.window.crypto = null;
  let closed = 0, shortRead = false;
  scope.window.ksu = { io: () => ({ FileInputStream: () => ({
    open(name) { assert.equal(name, "/dev/urandom"); return "stream"; },
    read(id, size) {
      assert.equal(id, "stream"); assert.equal(size, 76);
      return randomBytes(shortRead ? size - 1 : size).toString("base64");
    },
    close(id) { assert.equal(id, "stream"); closed++; }
  }) }) };
  await save(password + " native RNG", true);
  assert.equal(closed, 1);
  assert.equal((await scope.helper("pass-status", {})).global, true);
  shortRead = true;
  await save("DEMO_SECRET short read", false, []);
  assert.equal(closed, 2);
  delete scope.window.ksu;
  await save("DEMO_SECRET no RNG", false, []);
  scope.window.crypto = randomOnly;
  corrupt = true;
  await save("DEMO_SECRET damaged", false);
  assert.equal(status.textContent, zh.msg_err_credential_bridge);
  fs.unlinkSync(path.join(dir, "etc/vdbackup_helper.dex"));
  await save("DEMO_SECRET no DEX", false, ["credential-key"]);
  assert.equal(status.textContent, zh.msg_err_credential_key);
  assert.equal(fs.readFileSync(file, "utf8"), password + " native RNG");
  assert.equal((await scope.helper("pass-set-global", { password: "" })).set, false);
  assert.equal((await scope.helper("pass-status", {})).global, false);
  assert.ok(!fs.existsSync(file));
  assert.deepEqual(fs.readdirSync(path.join(dir, "secrets/requests")), []);
  console.log("Settings save, status, failed replacement and clear through helper.sh and CE passed");
}
async function check() {
  const build = java("javac", ["--release", "11", "-d", dir,
    path.join(__dirname, "../dex/src/ru/vd171/vdbackup/CredentialBridge.java")]);
  assert.equal(build.status, 0, build.stderr);
  vm.runInNewContext(fs.readFileSync(path.join(webroot, "scripts.js"), "utf8"), scope);
  const commands = [];
  for (const [reply, code] of [
    [{ errno: 124 }, "ERR_CREDENTIAL_KEY"],
    [{ stdout: '{"ok":false,"code":"ERR_LOCKED"}' }, "ERR_LOCKED"],
    [{ stdout: '"invalid ticket"' }, "ERR_CREDENTIAL_KEY"]
  ]) {
    scope.execCommand = async cmd => { commands.push(cmd); return reply; };
    assert.equal((await scope.helper("pass-set-global", { password: "DEMO_SECRET" })).code, code);
    assert.deepEqual(commands.splice(0), ["sh " + scope.MOD + "/scripts/helper.sh credential-key ''"]);
  }
  let sent;
  scope.execCommand = async cmd => {
    const m = cmd.match(/\/helper\.sh ([\w-]+) '([^']*)'$/);
    assert.ok(m);
    if (m[1] === "credential-key") {
      const issued = bridge("issue");
      assert.equal(issued.status, 0);
      return { stdout: issued.stdout };
    }
    assert.ok(m[2].startsWith("sealed:"));
    assert.ok(!cmd.includes("DEMO_SECRET"));
    sent = m[2].slice("sealed:".length);
    return { stdout: '{"ok":true}' };
  };
  const args = { batch_password: "DEMO_SECRET 密码", refs: ["abc", "def"] };
  assert.ok((await scope.helper("restore-batch", args)).ok);
  const result = bridge("restore-batch", sent);
  assert.equal(result.status, 0);
  assert.deepEqual(JSON.parse(Buffer.from(result.stdout, "base64").toString("utf8")), args);
  assert.deepEqual(fs.readdirSync(dir).filter(f => f.startsWith("request-")), []);
  assert.equal(bridge("restore-batch", sent).status, 1);
  assert.equal(loads, 0);
  scope.window.crypto = randomOnly;
  const append = scope.document.head.appendChild;
  scope.document.head.appendChild = script => script.onerror(new Error("missing local library"));
  await assert.rejects(scope.loadCredentialForge(), /missing local library/);
  scope.document.head.appendChild = append;
  assert.ok((await scope.helper("restore-batch", args)).ok);
  const wrongVerb = bridge("pass-set-global", sent);
  assert.equal(wrongVerb.status, 1);
  assert.equal(wrongVerb.stdout, "");
  assert.deepEqual(fs.readdirSync(dir).filter(f => f.startsWith("request-")), []);
  assert.ok((await scope.helper("dest-add", { repo: "https://demo:DEMO_SECRET@example.invalid/path" })).ok);
  const ticket = path.join(dir, "request-" + sent.split(":")[0]);
  fs.utimesSync(ticket, new Date(0), new Date(0));
  const expired = bridge("dest-add", sent);
  assert.equal(expired.status, 1);
  assert.equal(expired.stdout, "");
  assert.ok(!fs.existsSync(ticket));
  scope.window.crypto = webcrypto;
  await checkDispatcher();
  assert.equal(loads, 1);
  console.log("WebCrypto and offline Forge to Java, verb binding, replay and expiry passed");
}
check().catch(err => { console.error(err); process.exitCode = 1; })
  .finally(() => fs.rmSync(dir, { recursive: true, force: true }));
