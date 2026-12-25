// Run the actual bridge parser and Settings warning against both UI languages.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const read = name => fs.readFileSync(__dirname + "/../module/webroot/" + name, "utf8");
const hint = { dataset: {}, hidden: true };
const scope = {
  Shell: {}, window: { addEventListener() {} },
  document: { addEventListener() {}, querySelector: id => id === "#set-crypto-check" ? hint : {} }
};
vm.runInNewContext(read("lang/en.js"), scope);
vm.runInNewContext(read("scripts.js"), scope);
assert.match(read("index.html"), /id="set-crypto-check"[^>]*hidden/);
const en = JSON.parse(read("lang/en.json"));
const zh = JSON.parse(read("lang/zh.json"));
const opid = "op-123456-789";
(async () => {
  for (const strings of [en, zh]) {
    scope.I18N = { t: key => strings[key] || key };
    for (const reason of ["PASS", "MISSING", "EXEC", "LINK", "PTY", "PROMPT", "WRITE", "CHECK", "TIMEOUT", "NO_TIMEOUT"]) {
      const code = "ERR_CRYPTO_" + reason, key = "msg_" + code.toLowerCase();
      assert.ok(strings[key]);
      assert.equal(scope.window.__I18N_EN[key], en[key]);
      assert.equal(scope.errMsg({ code, opid }), strings[key] + (reason === "PASS" ? "" : " (" + opid + ")"));
    }
    scope.execCommand = async () => ({ stdout: '{"crypto_ok":true}' });
    hint.hidden = true;
    await scope.loadModuleStatus();
    assert.ok(hint.hidden);
    for (const reason of ["link", "timeout"]) {
      scope.execCommand = async () => reason === "timeout" ? { errno: 124 }
        : { stdout: '{"crypto_ok":false,"crypto_code":"ERR_CRYPTO_LINK"}' };
      await scope.loadModuleStatus();
      assert.equal(hint.hidden, false);
      assert.equal(hint.dataset.i18n, "msg_err_crypto_" + reason);
      assert.equal(hint.textContent, strings[hint.dataset.i18n]);
    }
  }
  console.log("Crypto UI messages, operation IDs, ping and timeout passed");
})().catch(e => { console.error(e); process.exitCode = 1; });
