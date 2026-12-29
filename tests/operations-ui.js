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
  const log = track();
  log.ui.helper = async () => ({ entries: [{ op: "backup-batch", package: "com.example.app", stage: "backup",
    rc: 3, batch_index: 4, restic_error: "error: open [path]: permission denied" }] });
  log.ui.openLog();
  await flush();
  assert.equal(log.ops.children.at(-1).children.at(-1).textContent,
    "#4 restic backup rc=3 · error: open [path]: permission denied");

  log.ui.helper = async () => ({ entries: [{ op: "backup-batch", code: "WARN_SNAPSHOT_APK", stage: "apk_info",
    rc: 139, batch_index: 2, reason: "native_fault", stderr_summary: "Fatal signal 11; SEGV_MAPERR" }] });
  log.ui.openLog();
  await flush();
  assert.equal(log.ops.children.at(-1).children.at(-1).textContent,
    "#2 WARN_SNAPSHOT_APK · apk_info rc=139 · native_fault · Fatal signal 11; SEGV_MAPERR");

  for (const extra of [{}, { operation: "backup-batch", n: 2, of: 2, degraded: 1 }]) {
    const t = track();
    await t.tick({ ...finished("ERR_NONE"), warn: "WARN_SNAPSHOT_APK", ...extra });
    assert.equal(t.ops.children[0].children.at(-1).textContent, extra.degraded
      ? t.ui.I18N.t("msg_batch_snapshot_degraded", { n: 1 })
      : t.ui.I18N.t("msg_warn_snapshot_apk"));
    assert.deepEqual(t.results, ["ERR_NONE"]);
    assert(!t.timers.has(4000));
    assert.equal(t.button.textContent, "Close");
    t.button.onclick(); assert.equal(t.ops.children.length, 0);
  }

  // A card reattached mid-restore must get its batch context from the result.
  const batch = track();
  await batch.tick({ ...finished("ERR_BATCH_PARTIAL"), operation: "restore-batch", n: 1, of: 2,
    failed: [{ pkg: "com.example.a", code: "ERR_VERIFY", index: 2 }] });
  const failures = batch.ops.children[0].children.at(-1);
  assert.equal(batch.label.textContent, batch.ui.I18N.t("msg_batch_done", { n: 1, of: 2 }));
  assert.equal(failures.children[0].textContent, batch.ui.I18N.t("msg_restore_batch_failed_head", { n: 1 }));
  assert.equal(failures.children[1].children[0].textContent, "#2 com.example.a");
  assert(!batch.timers.has(4000));
  batch.button.onclick(); assert.equal(batch.ops.children.length, 0);

  const locked = track();
  await locked.tick({ phase: "snapshot-wait", operation: "backup-batch", percent: 0 });
  assert(locked.label.textContent.includes("Waiting for the repository"));
  await locked.tick({ ...finished("ERR_RESTIC_LOCKED"), operation: "backup-batch", n: 0, of: 88,
    unprocessed: 88, failed: [] });
  const lockedDetails = locked.ops.children[0].children.slice(4);
  assert.equal(locked.label.textContent, "0 of 88 done");
  assert.deepEqual(lockedDetails.map(child => child.textContent), [
    "The repository is locked. Wait for the operation using it to finish, then try again.",
    "Apps not processed: 88"
  ]);
  assert.deepEqual(locked.results, ["ERR_RESTIC_LOCKED"]);
  assert.equal(locked.ui.poll, null);
  assert(!locked.timers.has(4000));
  assert.equal(locked.button.textContent, "Close");
  locked.button.onclick(); assert.equal(locked.ops.children.length, 0);

  for (const code of ["ERR_VERIFY", "ERR_RESTIC_LOCKED", "ERR_TIMEOUT"]) {
    const verify = track();
    await verify.tick({ ...finished(code), stage: "check", operation: "backup-batch", n: 84, of: 84, failed: [] });
    assert.equal(verify.label.textContent, verify.ui.I18N.t("msg_err_verify"));
    assert.deepEqual(verify.results, [code]);
    assert(!verify.timers.has(4000));
    if (code === "ERR_RESTIC_LOCKED") assert.equal(verify.ops.children[0].children.at(-1).textContent, lockedDetails[0].textContent);
    verify.button.onclick(); assert.equal(verify.ops.children.length, 0);
  }

  const interrupted = track();
  await interrupted.tick({ ...finished("ERR_RESTIC_LOCKED"), operation: "backup-batch", n: 1, of: 4,
    unprocessed: 2, failed: [{ pkg: "com.example.b", code: "ERR_RESTIC_LOCKED", index: 2 }] });
  const [reason, unprocessed, attempted] = interrupted.ops.children[0].children.slice(4);
  assert.equal(interrupted.label.textContent, "1 of 4 done");
  assert.equal(reason.textContent, lockedDetails[0].textContent);
  assert.equal(unprocessed.textContent, "Apps not processed: 2");
  assert.equal(attempted.children[1].children[0].textContent, "#2 com.example.b");
  assert.equal(attempted.children[1].children[1].textContent, reason.textContent);
  assert(!interrupted.timers.has(4000));
  interrupted.button.onclick(); assert.equal(interrupted.ops.children.length, 0);

  const lost = track();
  for (let i = 0; i < 60; i++) await lost.tick(data); // slow archive, worker still live
  await lost.tick(finished("ERR_WORKER_DIED"));
  assert.deepEqual(lost.results, ["ERR_WORKER_DIED"]);
  assert.equal(lost.ui.poll, null);
  assert(!lost.timers.has(4000));
  lost.button.onclick();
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
  console.log("Worker exit, cancellation, retry, stale replies, bridge failure and repository batch stop passed");
}
check().catch(error => { console.error(error); process.exitCode = 1; });
