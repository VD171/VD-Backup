// Run with node tests/operations-ui.js. Use the WebUI code with deterministic timers.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const flush = () => new Promise(resolve => setImmediate(resolve));
const data = { phase: "data", percent: 40, done: false };
const finished = code => ({ phase: "finished", done: true, ok: code === "ERR_NONE", code });

function track() {
  const el = () => ({
    style: {}, dataset: {}, classList: { toggle() {} }, children: [],
    appendChild(child) { this.children.push(child); child.parentNode = this; },
    removeChild(child) { this.children.splice(this.children.indexOf(child), 1); child.parentNode = null; },
    querySelector() { return null; }, querySelectorAll() { return this.children; }
  });
  const ops = el(), timers = new Map(), results = [], alerts = [];
  const ui = {
    Shell: {}, addEventListener() {},
    document: { querySelector: () => ops, createElement: el, addEventListener() {} },
    setInterval(fn) { ui.poll = fn; return fn; },
    clearInterval(fn) { if (ui.poll === fn) ui.poll = null; },
    setTimeout(fn, ms) { timers.set(ms, fn); }
  };
  ui.window = ui;
  vm.createContext(ui);
  for (const name of ["lang/en.js", "i18n.js", "scripts.js"]) {
    vm.runInContext(fs.readFileSync(__dirname + "/../module/webroot/" + name, "utf8"), ui);
  }
  ui.loadBackupIndex = () => {};
  ui.modalConfirm = async () => true;
  ui.modalAlert = text => alerts.push(text);
  ui.helper = async (verb, opid, raw, timeout) => {
    assert(opid === "test" && raw && timeout > 0);
    return ui[verb];
  };
  ui.trackOp("test", { onDone: p => results.push(p.code) });
  const [label, , , button] = ops.children[0].children;
  return {
    ui, ops, timers, button, results, alerts, label,
    async tick(p) { ui.progress = p; ui.poll(); await flush(); },
    async cancel(r) { ui.cancel = r; button.onclick(); await flush(); }
  };
}

async function check() {
  const lost = track();
  for (let i = 0; i < 60; i++) await lost.tick(data); // slow archive, worker still live
  await lost.tick(finished("ERR_WORKER_DIED"));
  assert.deepEqual(lost.results, ["ERR_WORKER_DIED"]);
  assert.equal(lost.ui.poll, null);
  lost.timers.get(4000)();
  assert.equal(lost.ops.children.length, 0);

  for (const code of ["ERR_WORKER_DIED", "ERR_NONE"]) {
    const t = track();
    let release;
    await t.tick(new Promise(resolve => { release = resolve; }));
    await t.cancel({ ok: true, progress: finished(code) });
    release(data); await flush(); // a late response cannot revive a card
    assert.deepEqual(t.results, [code]);
    assert(!t.label.textContent.includes("40%"));
    assert.equal(t.ui.poll, null);
  }

  const t = track();
  await t.tick(data);
  await t.cancel({ ok: false, code: "ERR_CANCEL_FAILED" });
  assert.equal(t.button.disabled, false);
  await t.cancel({ ok: true, cancelling: true });
  assert(t.button.disabled);
  t.timers.get(10000)(); // signal sent, but still waiting for confirmation
  assert.equal(t.button.disabled, false);
  assert.equal(t.alerts.length, 2);
  await t.cancel({ ok: true, cancelling: true });
  await t.tick(finished("ERR_CANCELLED"));
  t.timers.get(10000)();
  assert.equal(t.alerts.length, 2);
  assert.deepEqual(t.results, ["ERR_CANCELLED"]);
  assert.equal(t.ui.poll, null);

  const failed = track();
  for (let i = 0; i < 3; i++) await failed.tick({ ok: false, code: "ERR_PARSE" });
  assert.equal(failed.ui.poll, null);
  assert.deepEqual(failed.results, []);
  failed.timers.get(4000)();
  assert.equal(failed.ops.children.length, 0);
  console.log("Worker exit, cancellation, retry, stale replies and bridge failure passed");
}
check().catch(error => { console.error(error); process.exitCode = 1; });
