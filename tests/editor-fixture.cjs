/*
 * ======================================================================
 *  VD BACKUP  ::  root backup & restore, no grant prompt
 *  Full app/data backup & restore as root: KernelSU/APatch/Magisk WebUI.
 *
 *  Copyright (C) 2026  VD171
 *  SPDX-License-Identifier: AGPL-3.0-or-later
 *
 *  Free software under the GNU AGPL v3 or later. NETWORK COPYLEFT: run a
 *  modified version, even as a service, and you MUST offer its source.
 *
 *  Site           : https://vd171.ru
 *  Site           : https://vd.priv8.ru
 *  Site           : https://vd171.github.io/VD-Modules/
 *  Source         : https://github.com/VD171/VD-Backup
 *  GitHub         : @VD171 https://github.com/VD171
 *  XDA-Developers : @VD171 https://xdaforums.com/m/vd171.4699873/
 *  XDA thread     : https://xdaforums.com/t/VD-Backup.4807267/
 *  Telegram       : @VD_Priv8 https://t.me/VD_Priv8
 *  Channel        : @Priv8_VD https://t.me/Priv8_VD
 *  Discord        : @VD.Priv8 https://discord.com/users/1296831918989639721
 *  E-mail         : vd.priv8@pm.me
 * ======================================================================
 */
// Serve the real WebUI from disk with a fixture installed before DOMContentLoaded.
const assert = require("node:assert/strict");
const { spawnSync } = require("node:child_process");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const { pathToFileURL } = require("node:url");

module.exports = function runEditor(fixture, message) {
  const root = path.resolve(__dirname, "../module/webroot");
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "vd-editor-"));
  try {
    const file = path.join(tmp, "index.html");
    fs.cpSync(root, tmp, { recursive: true });
  fs.writeFileSync(path.join(tmp, "fixture.js"), "(" + fixture + ")(" + "" + ");");
  const html = fs.readFileSync(file, "utf8").replace("</body>", '<script src="fixture.js"></script></body>');
  fs.writeFileSync(file, html);
    const result = spawnSync(process.env.CHROME_BIN || "chromium-headless-shell", [
      "--headless", "--window-size=360,720", "--dump-dom", "--virtual-time-budget=4000", "--user-data-dir=" + tmp,
      ...(process.getuid?.() === 0 ? ["--no-sandbox"] : []), pathToFileURL(file).href
    ], { encoding: "utf8", timeout: 30000, maxBuffer: 4 * 1024 * 1024 });
    if (result.error) throw result.error;
    assert.equal(result.status, 0, result.stderr);
    const report = result.stdout.match(/<pre>(.*?)<\/pre>/s)?.[1];
    assert.ok(report === "PASS", report || result.stderr);
    console.log(message);
  } finally {
    fs.rmSync(tmp, { recursive: true, force: true });
  }
};
