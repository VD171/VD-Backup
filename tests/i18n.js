// Run with node tests/i18n.js.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const webroot = path.join(__dirname, "../module/webroot");
const read = file => fs.readFileSync(path.join(webroot, file), "utf8");
const lang = code => JSON.parse(read("lang/" + code + ".json"));
const vars = s => [...new Set([...s.matchAll(/\$\{([^}]+)\}/g)].map(m => m[1]))].sort();

async function check() {
  const attrs = {};
  const ui = {
    window: {},
    document: {
      documentElement: { setAttribute(key, value) { attrs[key] = value; } },
      querySelectorAll: () => []
    },
    fetch: async name => ({ ok: true, json: async () => JSON.parse(read(name)) })
  };
  vm.createContext(ui);
  for (const file of ["lang/en.js", "i18n.js"]) vm.runInContext(read(file), ui);
  const en = lang("en");
  assert.deepEqual(JSON.parse(JSON.stringify(ui.window.__I18N_EN)), en);
  assert(read("index.html").includes('data-i18n="ui_rc_backups_msg">' + en.ui_rc_backups_msg + "</div>"));
  const zh = lang("zh");
  const keys = ["msg_warn_snapshot_apk", "msg_batch_snapshot_degraded", "msg_err_snapshot_identity",
    "msg_err_meta_enc", "msg_err_dest_path", "ui_rc_backups_msg",
    "msg_err_snapshot_config_lock", "msg_err_snapshot_not_found", "msg_err_snapshot_repo_changed", "msg_err_snapshot_denied"];
  const deletionKeys = Object.keys(en).filter(key => key.startsWith("ui_cloud_delete_"));
  assert(deletionKeys.includes("ui_cloud_delete_ack"), "deletion acknowledgement must be localized");
  keys.push(...deletionKeys);
  for (const key of keys) {
    assert(en[key] && zh[key], key + " must be present in English and Chinese");
  }

  const i18n = ui.window.I18N;
  for (const code of i18n.AVAILABLE) {
    const strings = lang(code);
    for (const [key, value] of Object.entries(strings)) {
      if (en[key] && value) assert.deepEqual(vars(value), vars(en[key]), code + ":" + key);
    }
    await i18n.set(code);
    assert.equal(attrs.lang, code);
    for (const key of keys) {
      assert.equal(i18n.t(key), strings[key] || en[key], code + ":" + key);
    }
  }
  await i18n.set("de");
  assert.match(i18n.t("msg_batch_snapshot_degraded", { n: 3 }), /3/);
  assert(!i18n.t("msg_batch_snapshot_degraded", { n: 3 }).includes("${n}"));
  await i18n.set("zh");
  assert.match(i18n.t("ui_cloud_delete_selected", { n: 152 }), /152 份/);
  assert.equal(i18n.t("ui_cloud_delete_result", { deleted: 150, failed: 2 }),
    "已删除 150 份快照，2 份删除失败。");
  console.log("English fallback, localized messages and placeholders passed in all WebUI languages");
}
check().catch(error => { console.error(error); process.exitCode = 1; });
