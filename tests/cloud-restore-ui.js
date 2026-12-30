// Run with node tests/cloud-restore-ui.js. Exercise the shipped list renderers
// and events in a small DOM fixture, with no device or cloud account.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const read = name => fs.readFileSync(__dirname + "/../module/webroot/" + name, "utf8");
process.env.TZ = "Asia/Shanghai";
const flush = () => new Promise(resolve => setImmediate(resolve));
const version = "20261225T090102Z_42";
const remote = [
  { dtype: "rclone", dest: "云端", package: "com.example.a", rref: "com.example.a/" + version },
  { dtype: "rclone", dest: "云端", package: "com.example.a", rref: "com.example.a/20261224T090102Z-012345abcdef_41" },
  { dtype: "rclone", dest: "云端", package: "com.example.b", rref: "com.example.b/" + version },
  { dtype: "gdrive", dest: "Drive", package: "com.example.c", rref: "com.example.c/" + version, folder: "folder-c" },
  { dtype: "restic", dest: "Snapshots", package: "com.example.d", snapshot: "b1234567", tsvc: "2026-12-25 09:00:00" },
  { dtype: "restic", dest: "云端", package: "com.example.a", snapshot: "c1234567", tsvc: "2026-12-23 09:00:00" }
];
const telegram = remote.slice(0, 3).map((b, i) => ({
  dtype: "telegram", package: b.package, message_id: 101 + i, name: b.rref.replace("/", "__") + ".vdb.tar"
}));
for (const pkg of ["com.example.c", "com.example.d", "com.example.e", "com.example.f"]) {
  telegram.push({ dtype: "telegram", package: pkg, message_id: 101 + telegram.length, name: pkg + "__" + version + ".vdb.tar" });
}

function find(node, match) {
  return match(node) ? [node] : node.children.flatMap(child => find(child, match));
}

function element(tag) {
  return {
    tag, children: [], dataset: {}, style: {}, hidden: false, disabled: false,
    get textContent() { return (this.text || "") + this.children.map(child => child.textContent).join(""); },
    set textContent(value) { this.text = value; this.children = []; },
    classList: { toggle() {} }, setAttribute(name, value) { this[name] = value; },
    addEventListener(name, listener) { this["on" + name] = listener; },
    appendChild(child) { this.children.push(child); child.parentNode = this; return child; },
    get childNodes() { return this.children; },
    set innerHTML(html) { this.textContent = html; },
    click() {
      assert(!this.disabled && !this.hidden, "control unavailable");
      const event = { target: this, stopPropagation() {} };
      if (this.type === "checkbox") this.checked = !this.checked;
      if (this.tag === "summary") {
        this.parentNode.open = !this.parentNode.open;
        if (this.parentNode.ontoggle) this.parentNode.ontoggle(event);
      }
      if (this.onclick) this.onclick(event);
      if (this.type === "checkbox" && this.onchange) this.onchange(event);
    }
  };
}

async function fixture(prefix, items, user = 10) {
  const nodes = {}, calls = [], sizeCalls = [], tracked = [], alerts = [];
  for (const [html, tag, id] of read("index.html").matchAll(/<(\w+)\b[^>]*\bid="([^"]+)"[^>]*>/g)) {
    const node = nodes["#" + id] = element(tag);
    node.hidden = /\shidden\b/.test(html);
  }
  const ui = {
    Shell: {}, addEventListener() {}, document: {
      addEventListener() {}, querySelector: sel => nodes[sel], createElement: element,
      createTextNode: text => ({ children: [], textContent: text }),
      querySelectorAll: sel => sel === "#" + prefix + "-backups-list .tgb-acts button" ? actions() : [],
      documentElement: element("html")
    },
    fetch: async name => ({ ok: true, json: () => JSON.parse(read(name)) })
  };
  ui.window = ui;
  vm.createContext(ui);
  for (const file of ["lang/en.js", "i18n.js", "scripts.js"]) vm.runInContext(read(file), ui);
  await ui.I18N.init("zh");
  ui.activeUser = user;
  ui.helper = async (verb, args) => {
    if (verb === "dests-list") return { ok: true, dests: [
      { type: "rclone", id: "云端", snapshot_ready: true }, { type: "gdrive", id: "Drive" }, { type: "restic", id: "Snapshots" }
    ].filter(d => items.some(b => b.dest === d.id)) };
    if (verb === "snapshot-size") {
      sizeCalls.push({ verb, args });
      return { ok: true, size: 1572864 };
    }
    if (["rclone-list", "gdrive-list", "snapshot-list"].includes(verb)) {
      const entries = items.filter(b => b.dest === args.dest && !!b.snapshot === (verb === "snapshot-list")).map(({ dtype, ...b }) =>
        ({ ...b, tsvc: b.rref ? b.rref.split("/")[1] : b.tsvc }));
      return { ok: true, backups: entries };
    }
    if (verb === "telegram-check") return { ok: true, is_auth: true };
    if (verb === "telegram-list") return { ok: true, backups: items.map(({ name, message_id }) => ({ name, message_id })) };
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
  const list = get("backups-list");
  const cards = () => list.children.filter(node => node.className?.includes("tgb-card"));
  const inputs = (node = list) => find(node, e => e.type === "checkbox");
  const histories = (node = list) => find(node, e => e.tag === "details");
  const actions = (node = list) => find(node, e => e.className === "tgb-acts").flatMap(row => find(row, e => e.tag === "button"));
  function selection(n) {
    assert.equal(inputs().filter(cb => cb.checked).length, n);
    assert.equal(get("selcount").textContent, ui.I18N.t("ui_selected_n", { n }));
    assert.equal(go.disabled, n === 0);
    if (inputs().some(cb => !cb.disabled)) assert(actions().length && actions().every(b => b.disabled === (n > 0)));
  }
  async function open() {
    if (prefix === "rc") ui.openRcloneBackups(); else ui.openTelegramBackups();
    await flush();
    assert(!get("backups").hidden && !get("batchbar").hidden && !get("filters").hidden);
    assert.equal(inputs().length, items.length);
    assert(histories().every(d => !d.open), "histories start collapsed");
  }
  async function submit(expected, { switchUser = false, ordered = false } = {}) {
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
    const { user: target, confirm: approved, cloud, batch_password } = calls[0].args;
    assert.equal(target, user);
    assert.equal(approved, true);
    assert.equal(batch_password, "fixture");
    assert.deepEqual(calls[0].args.items, ["data"]);
    // Listing metadata is for display only. Check the exact transport identifiers.
    const refs = expected.map(({ time, tsvc, user, size, ...ref }) => ref);
    const sent = JSON.parse(JSON.stringify(cloud));
    if (!ordered) {
      const byPackage = (a, b) => a.package.localeCompare(b.package);
      sent.sort(byPackage);
      refs.sort(byPackage);
    }
    assert.deepEqual(sent, refs);
    assert.deepEqual(tracked.map(t => t.opid), ["fixture-op"]);
    assert(tracked[0].ctx.batch && tracked[0].ctx.restoreBatch);
    tracked[0].ctx.onDone(); await flush();
    if (switchUser) assert.equal(calls.length, 1, "do not refresh a different profile");
    else assert(calls[1].verb === "list-backups" && calls[1].args.user === user);
    calls.length = tracked.length = 0;
    ui.activeUser = user;
  }
  return { ui, get, go, cards, inputs, histories, actions, open, selection, submit, dialogs, calls, sizeCalls };
}

async function check(prefix, items) {
  const { get, go, cards, inputs, histories, open, selection, submit, dialogs, calls } = await fixture(prefix, items);
  const latest = prefix === "rc" ? [remote[0], remote[2], remote[3], remote[4]] : telegram.filter((_, i) => i !== 1);
  function card(item) {
    const match = cards().find(c => c.textContent.includes(item.package));
    assert(match, "missing card for " + item.package);
    return match;
  }
  const first = item => inputs(card(item))[0];
  await open();
  assert.equal(cards().length, latest.length);
  selection(latest.length);
  await submit(latest);

  await open();
  get("selnone").click(); selection(0);
  first(items[0]).click(); selection(1);
  first(items[2]).click(); selection(2);
  first(items[2]).click(); selection(1);
  first(items[2]).click(); selection(2);
  go.click(); await flush();
  assert(get("backups").hidden);
  assert.equal(dialogs.length, 1);
  dialogs.shift()(null); await flush();
  assert.deepEqual(calls, [], "cancelled confirmation must not start any job");
  assert(!get("backups").hidden, "return to the same picker on cancel");
  selection(2);
  assert(first(items[0]).checked && first(items[2]).checked);
  await submit([items[0], items[2]], { switchUser: true });

  // Manual version selection must still submit in tick order, newest last.
  await open();
  get("selnone").click();
  const history = histories(card(items[0]))[0];
  find(history, e => e.tag === "summary")[0].click();
  assert(history.open);
  inputs(history)[0].click();
  first(items[0]).click();
  await submit([items[1], items[0]], { ordered: true });

  if (prefix === "rc") {
    // Same app and destination, different transport. Keep the restic ID.
    await open();
    get("selnone").click();
    const snapshots = histories(card(remote[0]))[0];
    find(snapshots, e => e.tag === "summary")[0].click();
    inputs(snapshots)[1].click();
    await submit([remote[5]]);
  } else {
    await open();
    const search = get("backups-search");
    assert(!search.hidden);
    search.value = "example.a"; search.oninput();
    get("selall").click(); selection(1);
    search.value = ""; search.oninput(); selection(1);
    await submit([items[0]]);
  }
  await open();
  get("selall").click();
  await submit(latest);
  console.log(prefix, "grouping, cancel, user binding, version order and single batch passed");
}

async function rowActions(prefix, items, item) {
  const { ui, get, cards, actions, histories, open, selection, calls } = await fixture(prefix, items);
  // Exercise historical archive actions as well as the latest-only Drive row.
  function buttons() {
    get("selnone").click(); selection(0);
    const card = cards().find(c => c.textContent.includes(item.package));
    const history = histories(card)[0];
    if (history) find(history, e => e.tag === "summary")[0].click();
    return actions(history || card);
  }
  const { dtype, package: pkg, ...ref } = item;
  let confirm;
  ui.modalConfirmAction = (body, title, run) => new Promise(resolve => { confirm = () => resolve(run()); });
  await open();
  buttons().find(b => b.className.includes("danger")).click();
  assert.deepEqual(calls, [], "wait for confirmation before deleting");
  confirm(); await flush();
  assert.deepEqual(JSON.parse(JSON.stringify(calls)), [{ verb: dtype + "-delete", args: ref }]);
  calls.length = 0;
  // The simulated deletion reloads the list from the unchanged fixture.
  buttons().find(b => b.className.includes("go")).click();
  await flush();
  assert.deepEqual(JSON.parse(JSON.stringify(calls)), [{ verb: dtype + "-pull", args: { ...ref, user: 10 } }]);
  console.log(dtype, pkg, "individual pull and confirmed delete preserved transport identifiers");
}

async function largeList() {
  // Both timestamps fall on the same UTC day but different local dates.
  const latest = Array.from({ length: 85 }, (_, i) => ({
    dtype: "restic", dest: "Snapshots", package: "com.example.app" + i, user: 0,
    time: "2026-12-24T16:01:00.123456789Z", snapshot: (0xa0000000 + i).toString(16),
    size: i === 67 ? 2147483648 : null
  }));
  const older = latest.slice(0, 67).map((b, i) => ({
    ...b, size: undefined, time: "2026-12-24T23:59:00+08:00", snapshot: (0xb0000000 + i).toString(16)
  }));
  const { get, cards, inputs, histories, open, selection, submit, sizeCalls } = await fixture("rc", older.concat(latest), 0);
  await open();
  assert.equal(cards().length, 85);
  assert.equal(inputs().length, 152);
  assert.equal(histories().length, 67);
  assert(cards().every(card => inputs(card)[0].checked));
  assert(histories().every(d => inputs(d).every(cb => !cb.checked)));
  assert.equal(sizeCalls.length, 0,
    "opening a large snapshot list must not query individual sizes");
  assert(cards().find(c => c.textContent.includes("restic " + latest[67].snapshot)).textContent.includes("2.0 GB"));
  assert(cards().find(c => c.textContent.includes("restic " + latest[84].snapshot)).textContent.includes("大小未知"));
  const firstHistory = histories()[0];
  assert(firstHistory.textContent.includes("大小未知"));
  const expected = older.find(b => firstHistory.textContent.includes("restic " + b.snapshot));
  find(firstHistory, e => e.tag === "summary")[0].click();
  await flush();
  assert.equal(sizeCalls.length, 1,
    "expanding history queries only the missing historical snapshot");
  assert.equal(sizeCalls[0].args.snapshot, expected.snapshot);
  assert(firstHistory.textContent.includes("1.5 MB"));
  assert(!firstHistory.textContent.includes("大小未知"));
  find(firstHistory, e => e.tag === "summary")[0].click();
  find(firstHistory, e => e.tag === "summary")[0].click();
  await flush();
  assert.equal(sizeCalls.length, 1, "the same history keeps the fetched size");
  await submit(latest);

  await open();
  const history = histories()[0];
  find(history, e => e.tag === "summary")[0].click();
  inputs(history)[0].click(); selection(86);
  get("selall").click(); selection(85);
  assert(histories().every(d => inputs(d).every(cb => !cb.checked)));
  inputs(history)[0].click(); selection(86);
  get("filter-latest").click();
  assert.equal(inputs().length, 85);
  assert.equal(histories().length, 0);
  selection(85);
  get("filter-all").click();
  assert.equal(inputs().length, 152);
  selection(85);

  get("filter-date").click();
  const date = get("date");
  assert(!date.hidden);
  date.value = "2026-12-24"; date.onchange();
  assert.equal(inputs().length, 67);
  selection(0);
  get("selall").click(); selection(0);
  inputs()[0].click(); selection(1);
  date.value = "2026-12-25"; date.onchange();
  assert.equal(inputs().length, 85);
  selection(0);
  get("selall").click();
  await submit(latest);

  await open();
  const search = get("backups-search");
  assert(!search.hidden);
  search.value = "missing.app"; search.oninput();
  assert.equal(cards().length, 0);
  selection(0);
  search.value = "example.app84"; search.oninput();
  assert.equal(cards().length, 1);
  get("selall").click();
  await submit([latest[84]]);
  console.log("152 snapshots, 85 collapsed apps, 85 latest defaults, select-all and local dates passed");
}

async function timestampEdges() {
  const a = { dtype: "restic", dest: "Snapshots", package: "com.example.app", user: 0,
    time: "2026-12-25T00:00:00.001000001Z", snapshot: "a0123456" };
  const b = { ...a, time: "2026-12-25T00:00:00.001000002Z", snapshot: "b0123456" };
  const snapshots = await fixture("rc", [a, b], 0);
  await snapshots.open();
  await snapshots.submit([b]);
  const invalid = ["notadate_1", "20261225T090102Z_-1"].map((stamp, i) =>
    ({ name: "com.app__" + stamp + ".vdb.tar", message_id: i + 1 }));
  const chat = await fixture("tg", invalid.concat(telegram[0]));
  await chat.open();
  assert.equal(chat.inputs().filter(cb => cb.disabled).length, 2);
  await chat.submit([telegram[0]]);
  console.log("Sub-millisecond Restic ordering and unsupported Telegram archives passed");
}

async function stopSizeQueue() {
  const entries = [0, 1, 2].map(i => ({
    dtype: "restic", dest: "Snapshots", package: "com.example.app", user: 0,
    time: "2026-12-2" + (7 - i) + "T00:00:00Z", snapshot: "a123456" + i,
    size: i === 0 ? 0 : null
  }));
  for (const cancel of [true, false]) {
    const { ui, get, go, cards, histories, open, dialogs, selection } = await fixture("rc", entries, 0);
    const original = ui.helper, pending = [];
    let finishStart;
    ui.helper = (verb, args) => {
      if (verb === "snapshot-size") return new Promise(resolve => pending.push({ args, resolve }));
      if (verb === "restore-batch") return new Promise(resolve => { finishStart = resolve; });
      return original(verb, args);
    };
    await open();
    assert.match(cards()[0].textContent, /0 B/);
    const history = histories()[0], summary = find(history, e => e.tag === "summary")[0];
    summary.click(); await flush();
    assert.deepEqual(pending.map(p => p.args.snapshot), [entries[1].snapshot]);
    summary.click(); summary.click(); await flush();
    assert.equal(pending.length, 1, "reopening cannot duplicate the in-flight lookup");
    go.click(); await flush();
    assert(get("backups").hidden);
    pending[0].resolve({ ok: true, size: 1048576 }); await flush();
    assert.equal(pending.length, 1, "a hidden picker must stop dispatching size requests");
    dialogs.shift()(cancel ? null : { test: false, items: ["data"] }); await flush();
    if (!cancel) {
      assert(get("backups").hidden && pending.length === 1, "stay paused until the start result arrives");
      finishStart({ ok: false, code: "ERR_BRIDGE" }); await flush();
    }
    assert(!get("backups").hidden && history.open);
    selection(1);
    assert.deepEqual(pending.map(p => p.args.snapshot), entries.slice(1).map(b => b.snapshot));
    pending[1].resolve({ ok: true, size: 2097152 }); await flush();
    assert.match(history.textContent, /1.0 MB/);
    assert.match(history.textContent, /2.0 MB/);
  }
  console.log("History size lookups pause during restore confirmation and resume on cancel or failed start");
}

async function profiles() {
  const entries = [null, 999, 0].map((user, i) => ({
    dtype: "restic", dest: "Snapshots", package: "com.example.shared", user,
    time: "2026-12-2" + (7 - i) + "T01:00:00Z", snapshot: "a123456" + i
  }));
  for (const user of [0, 999]) {
    const { get, cards, inputs, open, selection, submit } = await fixture("rc", entries, user);
    await open();
    assert.equal(cards().length, 3);
    const owner = cards().find(c => c.textContent.includes("主空间"));
    const clone = cards().find(c => c.textContent.includes("双开"));
    assert(cards().some(c => c.textContent.includes("来源空间未知")));
    assert(owner && clone && owner !== clone);
    assert.equal(inputs(owner)[0].disabled, user !== 0);
    assert.equal(inputs(clone)[0].disabled, user !== 999);
    assert.equal(find(user === 0 ? clone : owner, e => e.className === "tgb-acts").length, 0);
    assert(inputs(user === 0 ? owner : clone)[0].checked);
    selection(1);
    get("selall").click();
    await submit(entries.filter(b => b.user === user));
  }
  console.log("Owner, cloned and unknown profiles stay distinct, batch targets only the active profile");
}

async function reopen(prefix) {
  const { ui, get, cards, inputs } = await fixture(prefix, [], 0);
  const pending = [];
  ui.helper = async verb => {
    if (verb === "dests-list") return { ok: true, dests: [{ id: "Snapshots", type: "restic" }] };
    if (verb === "telegram-check") return { ok: true, is_auth: true };
    return new Promise(resolve => pending.push(pkg => resolve({ ok: true, backups: [prefix === "rc"
      ? { package: pkg, dest: "Snapshots", snapshot: "1234abcd", time: "2026-12-25T08:00:00Z" }
      : { name: pkg + "__" + version + ".vdb.tar", message_id: 42 }] })));
  };
  const open = prefix === "rc" ? ui.openRcloneBackups : ui.openTelegramBackups;
  open(); await flush();
  get("backups-close").click();
  open(); await flush();
  pending[1]("com.example.current"); await flush();
  assert(inputs()[0].checked);
  get("selnone").click();
  pending[0]("com.example.stale"); await flush();
  assert.match(cards()[0].textContent, /com\.example\.current/);
  assert(!inputs()[0].checked, "a late response reset the new selection");
  console.log(prefix, "ignored stale list after reopening");
}

Promise.all([reopen("rc"), reopen("tg"), check("rc", remote), check("tg", telegram), largeList(), profiles(), timestampEdges(), stopSizeQueue(),
  rowActions("rc", remote, remote[1]), rowActions("rc", remote, remote[3]), rowActions("tg", telegram, telegram[1])])
  .catch(err => { console.error(err); process.exitCode = 1; });
