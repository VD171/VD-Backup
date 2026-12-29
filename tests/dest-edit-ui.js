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
// Run with node tests/dest-edit-ui.js. Override CHROME_BIN for another Chromium executable.
const runEditor = require("./editor-fixture.cjs");

function fixture() {
  const errors = [], writes = [], deletes = [];
  window.addEventListener("error", e => errors.push(e.message));
  window.addEventListener("unhandledrejection", e => errors.push(String(e.reason)));
  const targets = [
    { id: "disk", type: "local", path: "/sdcard/Saved" },
    { id: "cloud", name: "My phone", type: "rclone", remote: "dav", path: "photos", snapshot_ready: true },
    { id: "snap", type: "restic", repo: "rest:https://example.test/files" },
    { id: "chat", type: "telegram", path: "channel" },
    { id: "drive", type: "gdrive", path: "Google" }
  ];
  let fail = true, release;
  const remotes = new Promise(resolve => { release = resolve; });
  window.helper = async (verb, args) => {
    switch (verb) {
      case "config-get": return { language: "en", default_dest: "cloud" };
      case "dests-list": return { ok: true, dests: targets.slice() };
      case "remote-list": await remotes; return { ok: true, remotes: [{ name: "one", type: "sftp" }, { name: "dav", type: "webdav" }] };
      case "remote-get": return { ok: true, name: args.name, backend: "webdav", params: { url: "https://example.test/", user: "demo" } };
      case "dest-add":
        writes.push(args);
        if (fail) return { ok: false, code: "ERR_DEST_EXISTS" };
        if (args.edit) targets[targets.findIndex(d => d.id === args.id)] = { ...args };
        else targets.push({ ...args });
        return { ok: true };
      case "dest-del": deletes.push(args.id); return { ok: true };
      default: return { ok: true };
    }
  };
  const get = id => document.getElementById(id);
  const check = (ok, why) => { if (!ok) throw Error(why); };
  const tick = () => new Promise(resolve => setTimeout(resolve, 0));
  const form = get("d-form"), name = get("d-id"), path = get("d-path"), type = get("d-type");
  const pass = get("d-pass"), repo = get("d-repo"), remote = get("d-remote"), save = get("d-save");
  const card = i => get("destlist").children[i];
  function edit(i) {
    const btn = Array.from(card(i).querySelectorAll("button")).find(b => b.textContent === I18N.t("edit"));
    check(btn && btn.getClientRects().length, "edit button missing"); btn.click();
    check(form.open && get("d-title").textContent === I18N.t("dest_edit") && !get("d-cancel").hidden, "editor missing");
    check(type.disabled && type.nextElementSibling.querySelector(".on").dataset.val === targets[i].type, "type mismatch");
    check(name.value === (targets[i].name || targets[i].id) && !pass.value, "wrong prefill");
  }
  function reset() {
    check(!form.open && get("d-cancel").hidden && !type.disabled && type.value === "local" && !name.value &&
      !pass.value && !path.value && !repo.value && !get("r-user").value, "still editing");
  }
  async function test() {
    navTab("dests"); await tick();
    edit(1);
    check(remote.value === "dav" && path.value === "photos", "lost remote during load");
    release(); await tick();
    check(remote.value === "dav" && remote._csTrig.textContent === "dav (webdav)", "late remote list changed selection");
    name.value = "New name";
    get("d-edit-remote").click(); await tick();
    check(get("r-name").value === "dav" && get("r-user").value === "demo" && !get("r-pass").value, "account editor unavailable");
    get("r-cancel").click();
    check(name.value === "New name" && path.value === "photos", "account editor cleared destination draft");
    pass.value = "test"; edit(2);
    check(repo.value === targets[2].repo && !path.value && !get("d-secret-hint").hidden, "restic prefill");
    get("d-cancel").click(); reset();
    edit(3); check(path.value === "channel" && !repo.value, "channel missing");
    edit(4); check(path.value === "Google", "drive folder missing");
    edit(1); path.value = "2026"; name.value = "Phone cloud";
    save.click(); await tick(); get("msg-cancel").click(); await tick();
    check(!writes.length && form.open && !save.disabled, "cancel changed snapshot settings");
    remote._csTrig.click(); document.querySelector(".cs-opt").click();
    pass.value = "test"; save.click(); save.click(); await tick();
    check(writes.length === 1 && writes[0].edit && writes[0].remote === "one" && writes[0].password === "test" &&
      writes[0].id === "cloud" && writes[0].name === "Phone cloud" && writes[0].path === "2026", "wrong write");
    check(get("msg-body").textContent === I18N.t("msg_err_dest_exists") && form.open && !save.disabled && pass.value === "test", "failed save lost draft");
    get("msg-ok").click(); fail = false; pass.value = ""; save.click(); await tick(); get("msg-ok").click(); await tick(); reset();
    check(!("password" in writes[1]) && targets.length === 5 && card(1).textContent.includes("Phone cloud") && !deletes.length, "did not update in place");
    check(get("set-dest").value === "cloud" && get("set-dest")._csTrig.textContent.includes("Phone cloud"), "wrong default destination");
    navTab("schedule"); await tick();
    check(Array.from(get("job-dest").options).some(o => o.value === "cloud" && o.textContent.includes("Phone cloud")), "job picker stale");
    navTab("dests"); await tick();
    edit(0); path.value = "/sdcard/New"; save.click(); await tick(); reset();
    check(writes[2].id === "disk" && writes[2].path === "/sdcard/New" && !("remote" in writes[2]), "local request");
    form.open = true; name.value = "added"; save.click(); await tick();
    check(writes[3].edit === false && writes[3].id === "added" && targets.length === 6, "add modified original");
    edit(1); card(1).querySelector(".danger").click(); await tick();
    check(get("msg-body").textContent.includes("Phone cloud"), "delete confirmation uses wrong name");
    get("msg-ok").click(); await tick(); reset();
    check(deletes.join() === "cloud", "deleted wrong destination");
    check(!errors.length, errors.join("\n"));
  }
  function finish(message) {
    document.body.innerHTML = "<pre></pre>";
    document.querySelector("pre").textContent = message;
  }
  window.addEventListener("load", () => test().then(() => finish("PASS"), e => finish(e.stack)));
}

runEditor(fixture, "Destination editor, picker labels, credential handling and retries passed");
