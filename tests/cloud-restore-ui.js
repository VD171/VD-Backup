// Run with node tests/cloud-restore-ui.js. Exercise the shipped list renderers
// and events in a small DOM fixture, with no device or cloud account.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const read = name => fs.readFileSync(__dirname + "/../module/webroot/" + name, "utf8");
const flush = () => new Promise(resolve => setImmediate(resolve));
const version = "20261225T090102Z_42";
const remote = [
  { dtype: "rclone", dest: "云端", package: "com.example.a", rref: "com.example.a/" + version },
  { dtype: "rclone", dest: "云端", package: "com.example.a", rref: "com.example.a/20261224T090102Z-012345abcdef_41" },
  { dtype: "rclone", dest: "云端", package: "com.example.b", rref: "com.example.b/" + version },
  { dtype: "gdrive", dest: "Drive", package: "com.example.c", rref: "com.example.c/" + version, folder: "folder-c" },
  { dtype: "restic", dest: "Snapshots", package: "com.example.d", snapshot: "b1234567" },
  { dtype: "restic", dest: "云端", package: "com.example.a", snapshot: "c1234567" }
];
const telegram = remote.slice(0, 3).map((b, i) => ({
  dtype: "telegram", package: b.package, message_id: 101 + i, name: b.rref.replace("/", "__") + ".vdb.tar"
}));
for (const pkg of ["com.example.c", "com.example.d", "com.example.e", "com.example.f"]) {
  telegram.push({ dtype: "telegram", package: pkg, message_id: 101 + telegram.length, name: pkg + "__" + version + ".vdb.tar" });
}

function element(tag) {
  return {
    tag, children: [], dataset: {}, style: {}, hidden: false, disabled: false,
    classList: { toggle() {} }, setAttribute(name, value) { this[name] = value; },
    addEventListener(name, listener) { this["on" + name] = listener; },
    appendChild(child) { this.children.push(child); child.parentNode = this; return child; },
    get childNodes() { return this.children; },
    set innerHTML(html) { this.children = []; this.textContent = html; },
    click() {
      assert(!this.disabled && !this.hidden, "control unavailable");
      const event = { target: this, stopPropagation() {} };
      if (this.type === "checkbox") this.checked = !this.checked;
      if (this.onclick) this.onclick(event);
      if (this.type === "checkbox" && this.onchange) this.onchange(event);
    }
  };
}

async function check(prefix, items) {
  const nodes = {}, calls = [], tracked = [], alerts = [];
  for (const [html, tag, id] of read("index.html").matchAll(/<(\w+)\b[^>]*\bid="([^"]+)"[^>]*>/g)) {
    const node = nodes["#" + id] = element(tag);
    node.hidden = /\shidden\b/.test(html);
  }
  const ui = {
    Shell: {}, addEventListener() {}, document: {
      addEventListener() {}, querySelector: sel => nodes[sel], createElement: element,
      createTextNode: text => ({ children: [], textContent: text }),
      querySelectorAll: sel => sel === "#" + prefix + "-backups-list button" ? buttons() : [],
      documentElement: element("html")
    },
    fetch: async name => ({ json: () => JSON.parse(read(name)) })
  };
  ui.window = ui;
  vm.createContext(ui);
  for (const file of ["lang/en.js", "i18n.js", "scripts.js"]) vm.runInContext(read(file), ui);
  await ui.I18N.init("zh");
  ui.activeUser = 10;
  ui.helper = async (verb, args) => {
    if (verb === "dests-list") return { ok: true, dests: [
      { type: "rclone", id: "云端", snapshot_ready: true }, { type: "gdrive", id: "Drive" }, { type: "restic", id: "Snapshots" }
    ] };
    if (["rclone-list", "gdrive-list", "snapshot-list"].includes(verb)) {
      const entries = remote.filter(b => b.dest === args.dest && !!b.snapshot === (verb === "snapshot-list")).map(({ dtype, ...b }) =>
        ({ ...b, tsvc: b.rref ? b.rref.split("/")[1] : version }));
      return { ok: true, backups: entries };
    }
    if (verb === "telegram-check") return { ok: true, is_auth: true };
    if (verb === "telegram-list") return { ok: true, backups: telegram.map(({ name, message_id }) => ({ name, message_id })) };
    calls.push({ verb, args });
    return { ok: true, opid: "fixture-op" };
  };
  const dialogs = [];
  ui.openOpModal = opts => {
    assert(opts.overwriteAck && opts.allowTest && opts.batchPassword && opts.items.includes("data"));
    return new Promise(resolve => dialogs.push(resolve));
  };
  ui.modalConfirm = () => assert.fail("unexpected additional confirmation");
  ui.modalAlert = msg => alerts.push(msg);
  ui.trackOp = (opid, ctx) => tracked.push({ opid, ctx });
  ui.renderBackups = () => {};

  const get = name => nodes["#" + prefix + "-" + name];
  const go = get("restoresel");
  function buttons(node = get("backups-list")) {
    return node.tag === "button" ? [node] : node.children.flatMap(buttons);
  }
  function inputs(node = get("backups-list")) {
    if (node.tag === "details") assert(node.open, "Telegram backups start expanded");
    return node.type === "checkbox" ? [node] : node.children.flatMap(inputs);
  }
  function selection(n) {
    assert.equal(inputs().filter(cb => cb.checked).length, n);
    assert.equal(get("selcount").textContent, ui.I18N.t("ui_selected_n", { n }));
    assert.equal(go.disabled, n === 0);
    assert(buttons().length && buttons().every(b => b.disabled === (n > 0)));
  }
  async function open() {
    if (prefix === "rc") ui.openRcloneBackups(); else ui.openTelegramBackups();
    await flush();
    assert(!get("backups").hidden && !get("batchbar").hidden);
    assert.equal(inputs().length, items.length);
    selection(0);
  }
  async function submit(expected, switchUser = false) {
    selection(expected.length);
    go.click(); await flush();
    assert(get("backups").hidden, "cloud picker must not cover the confirmation");
    assert.equal(dialogs.length, 1);
    assert.deepEqual(calls, [], "wait for explicit confirmation");
    if (switchUser) ui.activeUser = 0;
    dialogs.shift()({ test: false, batch_password: "fixture", items: ["data"] });
    await flush();
    assert.deepEqual(alerts, []);
    assert.deepEqual(calls.map(c => c.verb), ["restore-batch"]);
    const { user, confirm: approved, cloud, batch_password } = calls[0].args;
    assert.equal(user, 10);
    assert.equal(approved, true);
    assert.equal(batch_password, "fixture");
    assert.deepEqual(calls[0].args.items, ["data"]);
    assert.equal(cloud.length, expected.length);
    for (const [i, item] of expected.entries()) {
      for (const key of Object.keys(item)) assert.equal(cloud[i][key], item[key], key);
    }
    assert.deepEqual(tracked.map(t => t.opid), ["fixture-op"]);
    assert(tracked[0].ctx.batch && tracked[0].ctx.restoreBatch);
    tracked[0].ctx.onDone(); await flush();
    if (switchUser) assert.equal(calls.length, 1, "do not refresh a different profile");
    else assert(calls[1].verb === "list-backups" && calls[1].args.user === 10);
    calls.length = tracked.length = 0;
    ui.activeUser = 10;
  }
  await open();
  get("selall").click(); selection(items.length);
  get("selnone").click(); selection(0);
  inputs()[0].click(); selection(1);
  inputs()[2].click(); selection(2);
  inputs()[2].click(); selection(1);
  inputs()[2].click(); selection(2);
  go.click(); await flush();
  assert(get("backups").hidden);
  assert.equal(dialogs.length, 1);
  dialogs.shift()(null); await flush();
  assert.deepEqual(calls, [], "cancelled confirmation must not start any job");
  assert(!get("backups").hidden, "return to the same picker on cancel");
  selection(2);
  assert(inputs()[0].checked && inputs()[2].checked);
  await submit([items[0], items[2]], true);

  // Select the older version first, in reverse display order. Both versions
  // must be submitted in that order so the newest one will be restored last.
  await open();
  inputs()[1].click(); inputs()[0].click();
  await submit([items[1], items[0]]);
  if (prefix === "tg") {
    await open();
    const search = get("backups-search");
    assert(!search.hidden);
    search.value = "example.a"; search.oninput();
    get("selall").click(); selection(2);
    search.value = ""; search.oninput(); selection(2);
    await submit(items.slice(0, 2));
  }
  await open();
  get("selall").click();
  await submit(items);
  console.log(prefix, "selection, cancel, user binding, version order and single batch passed");
}

Promise.all([check("rc", remote), check("tg", telegram)])
  .catch(err => { console.error(err); process.exitCode = 1; });
