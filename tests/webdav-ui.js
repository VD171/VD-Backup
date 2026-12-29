// Run with node tests/webdav-ui.js. Test the real WebUI with a local bridge and DOM.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const read = name => fs.readFileSync(__dirname + "/../module/webroot/" + name, "utf8");

async function check(language) {
  const node = () => ({ textContent: "", appendChild(el) { this.textContent += el.textContent; } });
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
  const expected = { new: words.ui_rc_missing, empty: words.ui_rc_no_backups };
  for (const reason of ["permission", "timeout", "path", "auth", "config", "tool", "parse", "list", "unreach"]) {
    results[reason] = { ok: false, code: "ERR_DEST_" + reason.toUpperCase() };
    expected[reason] = words["msg_err_dest_" + reason];
  }
  page.DESTS = Object.keys(results).map(id => ({ id, type: "rclone" }));
  page.helper = async (verb, args) => verb === "dests-list"
    ? { ok: true, dests: page.DESTS } : results[args.id || args.dest];
  page.modalAlert = text => alerts.push(text);
  for (const dest of page.DESTS) page.testDest(dest.id);
  page.openRcloneBackups();
  await new Promise(resolve => setImmediate(resolve));
  for (const [id, message] of Object.entries(expected)) {
    assert(message && alerts.includes(id + ": " + message), id);
    assert(box.textContent.includes(id + ": " + message), id);
  }
  assert(alerts.includes("cloud: " + page.I18N.t("ui_rc_count", { count: 1 })));
  assert(box.textContent.includes("my.app"));
  console.log(language, "WebDAV UI checks passed");
}
Promise.all([check("en"), check("zh")]).catch(error => { console.error(error); process.exitCode = 1; });
