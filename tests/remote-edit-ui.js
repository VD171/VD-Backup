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
// Run with node tests/remote-edit-ui.js. Override CHROME_BIN for another Chromium executable.
const runEditor = require("./editor-fixture.cjs");

function fixture() {
  const errors = [], writes = [], deletes = [];
  window.addEventListener("error", e => errors.push(e.message));
  window.addEventListener("unhandledrejection", e => errors.push(String(e.reason)));
  const profiles = {
    nas: ["sftp", { host: "nas.test", port: "2222", user: "phone" }],
    dav: ["webdav", { url: "https://dav.test", vendor: "nextcloud", user: "dav-user" }],
    hidden: ["webdav", { user: "account" }], aws: ["s3", { provider: "Ceph", region: "eu", access_key_id: "id" }],
    cloud: ["drive", {}], archive: ["b2", { account: "user" }], extra: ["crypt", {}]
  };
  const remotes = Object.keys(profiles).map(name => ({ name, type: profiles[name][0] }));
  let fail, pendingGet, authResponse;
  window.helper = async (verb, args) => {
    switch (verb) {
      case "config-get": return { language: "en" };
      case "remote-list": return { ok: true, remotes };
      case "remote-get": {
        if (args.name === "missing") return { ok: false, code: "ERR_DEST_CONFIG" };
        if (args.name === "nas" && pendingGet) await pendingGet;
        const [backend, params] = profiles[args.name];
        return { ok: true, backend, name: args.name, params };
      }
      case "remote-add": writes.push(args); return fail ? { ok: false, code: "ERR_REMOTE_ADD" } : { ok: true };
      case "remote-del": deletes.push(args); return { ok: true };
      case "remote-authorize-poll": return await authResponse;
      default: return { ok: true };
    }
  };
  const get = id => document.getElementById(id);
  const check = (condition, why) => { if (!condition) throw Error(why); };
  const tick = () => new Promise(resolve => setTimeout(resolve, 0));
  const save = get("r-save"), cancel = get("r-cancel"), be = get("r-backend"), name = get("r-name");
  function reset() {
    check(!name.readOnly && !name.value && !be.disabled && !be._csTrig.disabled && cancel.hidden && be.value === "sftp", "stale editor");
    check(!get("r-pass").value && !get("r-user").value && !get("r-token").value && !get("r-custom-backend").value, "stale credentials");
  }
  async function confirm(ok = true) {
    const count = writes.length;
    save.click(); await tick();
    check(!get("msg-modal").hidden && get("msg-body").textContent.includes(name.value) && !get("msg-cancel").hidden, "edit confirmation missing");
    check(writes.length === count, "wrote before confirmation");
    get(ok ? "msg-ok" : "msg-cancel").click(); await tick();
    check(writes.length === count + (ok ? 1 : 0), "incorrect write count");
    if (ok) check(writes[count].confirm_address && writes[count].edit, "missing edit flag");
    return writes[count]?.params;
  }
  async function test() {
    navTab("dests"); await tick();
    setSelectValue(get("d-type"), "rclone"); syncDestFields();
    get("d-path").value = "Unrelated";
    const card = get("remotelist").firstElementChild, edit = card.querySelector("button");
    check(edit.textContent === I18N.t("edit"), "missing card action");
    edit.click(); await tick();
    check(get("remote-box").closest("details").open && !cancel.hidden && name.value === "nas" && name.readOnly &&
      be.value === "sftp" && be._csTrig.disabled && be._csTrig.textContent === "SFTP", "wrong editor");
    check(get("r-host").value === "nas.test" && get("r-port").value === "2222" && get("r-user").value === "phone" &&
      get("r-url").hidden && !get("r-pass").value && !get("r-secret-hint").hidden, "SFTP prefill");
    get("r-pass").value = "discard"; cancel.click(); reset();
    check(!writes.length, "cancel wrote a remote");
    let release;
    pendingGet = new Promise(resolve => { release = resolve; });
    editRemote("nas"); await editRemote("dav"); release(); await tick();
    check(name.value === "dav" && get("r-host").hidden && get("r-url").value === "https://dav.test" &&
      get("r-vendor").value === "nextcloud" && get("r-user").value === "dav-user", "late request replaced active editor");
    get("r-url").value = "https://new.test"; get("r-user").value = "new-user";
    await confirm(false);
    fail = true;
    const patch = await confirm();
    check(patch.user === "new-user" && patch.url === "https://new.test" && Object.keys(patch).length === 2 &&
      writes[0].name === "dav" && writes[0].backend === "webdav", "wrong patch");
    check(!get("msg-modal").hidden && !save.disabled && get("r-user").value === "new-user", "failed save lost form");
    get("msg-ok").click(); fail = false;
    get("r-pass").value = " replacement ";
    check((await confirm()).pass === " replacement ", "password not replaced verbatim"); reset();
    await editRemote("hidden"); get("r-user").value = "new";
    check(!("url" in (await confirm())), "omitted URL was cleared");
    await editRemote("aws");
    check(get("r-akey").value === "id" && get("r-region").value === "eu", "S3 prefill");
    get("r-region").value = "";
    const s3 = await confirm();
    check(s3.region === "" && Object.keys(s3).length === 1, "changed provider or failed to clear optional field");
    await editRemote("archive"); check(get("r-account").value === "user" && !get("r-key").value, "B2 prefill");
    await editRemote("extra"); check(be.value === "custom" && get("r-custom-backend").value === "crypt" && get("r-custom-backend").readOnly, "custom type");
    get("r-add-param").click(); document.querySelector(".param-key").value = "remote"; document.querySelector(".param-value").value = "nas:path";
    check((await confirm()).remote === "nas:path", "custom patch");
    await editRemote("missing"); check(!get("msg-modal").hidden, "missing remote ignored"); get("msg-ok").click(); reset();
    const count = writes.length;
    await editRemote("cloud"); get("r-authorize").click(); await tick();
    authResponse = new Promise(resolve => { release = resolve; });
    pollAuthorize(); cancel.click(); await editRemote("dav"); release({ ok: true, done: true, token: "discard" }); await tick();
    check(writes.length === count && get("msg-modal").hidden && name.value === "dav", "stale OAuth response");
    await editRemote("cloud"); get("r-authorize").click(); await tick();
    authResponse = { ok: true, done: true, token: "fresh" };
    pollAuthorize(); await tick();
    check(writes.length === count && !get("msg-modal").hidden, "OAuth skipped confirmation");
    get("msg-ok").click(); await tick(); reset();
    check(writes[count].edit && writes[count].params.token === "fresh", "OAuth edit lost token");
    localStorage.setItem("vdb_pending_auth", JSON.stringify({ name: "cloud", backend: "drive", edit: true }));
    recoverPendingAuth(); await tick();
    check(writes.length === count + 1 && !get("msg-modal").hidden, "reload skipped edit confirmation");
    get("msg-cancel").click(); await tick();
    name.value = "new"; get("r-host").value = "server.test"; save.click(); await tick(); reset();
    check(writes.length === count + 2 && writes[count + 1].edit === false && writes[count + 1].params.host === "server.test", "create overwritten");
    await editRemote("nas"); get("remotelist").firstElementChild.lastElementChild.click(); await tick(); get("msg-ok").click(); await tick(); reset();
    check(deletes.length === 1 && deletes[0].name === "nas" && get("d-path").value === "Unrelated", "delete or unrelated destination changed");
    check(!errors.length, errors.join("\n"));
  }
  function finish(message) {
    document.body.innerHTML = "<pre></pre>";
    document.querySelector("pre").textContent = message;
  }
  window.addEventListener("load", () => test().then(() => finish("PASS"), e => finish(e.stack)));
}

runEditor(fixture, "Remote editing, confirmation, cancellation and OAuth checks passed");
