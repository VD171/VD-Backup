// Run with node tests/webdav-ui.js. Test the real WebUI with a local bridge and DOM.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const read = name => fs.readFileSync(__dirname + "/../module/webroot/" + name, "utf8");

async function check(language) {
  const node = () => ({ classList: { toggle() {} }, setAttribute() {},
    textContent: "", appendChild(el) { this.textContent += el.textContent; } });
  const box = node(), alerts = [];
  const page = {
    Shell: {}, addEventListener() {},
    document: {
      addEventListener() {}, querySelectorAll: () => [], documentElement: { setAttribute() {} },
      createElement: node, querySelector: sel => sel === "#rc-backups-list" ? box : node()
    },
    fetch: async name => ({ ok: true, json: () => JSON.parse(read(name)) })
  };
  page.window = page;
  vm.createContext(page);
  for (const name of ["lang/en.js", "i18n.js", "scripts.js"]) vm.runInContext(read(name), page);
  await page.I18N.init(language);
  const words = JSON.parse(read("lang/" + language + ".json"));
  const results = {
    new: { ok: true, listed: false, count: 0, backups: [] },
    empty: { ok: true, listed: true, count: 0, backups: [] },
    cloud: { ok: true, listed: true, count: 1, backups: [{ dest: "cloud", package: "my.app" }] }
  };
  const expected = { new: words.ui_rc_missing, empty: words.ui_rc_no_archives };
  for (const reason of ["permission", "timeout", "path", "auth", "config", "tool", "parse", "list", "unreach"]) {
    results[reason] = { ok: false, code: "ERR_DEST_" + reason.toUpperCase() };
    expected[reason] = words["msg_err_dest_" + reason];
  }
  page.DESTS = Object.keys(results).map(id => ({ id, type: "rclone" }));
  page.DESTS.push({ id: "mobile", name: "移动云盘", type: "rclone", snapshot_ready: true });
  page.DESTS.push({ id: "unreadable", type: "restic" });
  page.helper = async (verb, args) => {
    if (verb === "dests-list") return { ok: true, dests: page.DESTS };
    if (verb === "dest-test") {
      const result = results[args.id];
      if (result && !result.ok) return result;
      // Also handle the VD15 response during a live update.
      return args.id === "mobile" ? { ...results.empty, reachable: true } : { ok: true, reachable: true };
    }
    if (verb === "snapshot-list") return args.dest === "mobile"
      ? { ok: true, backups: [{ dest: "mobile", package: "snapshot.app", snapshot: "aa123456" }] }
      : results.auth;
    if (verb === "rclone-list") return args.dest === "mobile" ? results.empty : results[args.dest];
    throw Error("Unexpected helper " + verb);
  };
  page.modalAlert = text => alerts.push(text);
  for (const dest of page.DESTS) page.testDest(dest.id);
  page.openRcloneBackups();
  await new Promise(resolve => setImmediate(resolve));
  for (const [id, message] of Object.entries(expected)) {
    if (!results[id].ok) assert(message && alerts.includes(id + ": " + message), id);
    assert(box.textContent.includes(id + ": " + message), id);
  }
  for (const name of ["new", "empty", "cloud", "移动云盘"]) {
    assert(alerts.includes(name + ": " + words.dest_ok), JSON.stringify(alerts));
  }
  assert(box.textContent.includes("snapshot.app"));
  assert(!box.textContent.includes("移动云盘: " + words.ui_rc_no_archives));
  assert(box.textContent.includes("unreadable: " + words.msg_err_dest_auth));
  assert(!box.textContent.includes("ui_rc_dest_failed"));
  let retry;
  page.fetchCloudThenRetry = fn => { retry = fn; };
  page.helper = async () => ({ ok: false, code: "ERR_CLOUD_FETCHABLE" });
  page.testDest("mobile");
  await new Promise(resolve => setImmediate(resolve));
  assert.equal(typeof retry, "function");
  assert(box.textContent.includes("my.app"));
  console.log(language, "WebDAV UI checks passed");
}
Promise.all([check("en"), check("zh")]).catch(error => { console.error(error); process.exitCode = 1; });
