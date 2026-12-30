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
// Run with node tests/select-ui.js. Set CHROME_BIN to use another Chromium executable.
const assert = require("node:assert/strict");
const { spawnSync } = require("node:child_process");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const { pathToFileURL } = require("node:url");

function fixture(languages) {
  const saves = [], errors = [];
  window.addEventListener("error", e => errors.push(e.message));
  window.addEventListener("unhandledrejection", e => errors.push(String(e.reason)));
  let releaseConfig, releaseDestinations;
  const config = new Promise(resolve => { releaseConfig = resolve; });
  const destinations = new Promise(resolve => { releaseDestinations = resolve; });
  const responses = {
    "config-get": { user: 10, language: "zh", default_mode: "snapshot", default_dest: "repo",
      network_policy: "wifi", compression: "zstd:19", verify: false, blocklist: ["test.app"], app_items: { "test.app": ["data"] },
      presets: [{ id: "both", name: "Both", items: ["apk", "data"] }] },
    "list-users": { users: [{ id: 0, name: "Owner" }, { id: 10, name: "Work" }] },
    "installed-packages": { packages: ["test.app"] },
    "list-apps": { apps: [{ package: "test.app" }] },
    "list-backups": { backups: [
      { ref: "one", package: "match.one" }, { ref: "two", package: "other.app" },
      { ref: "installed", package: "test.app", tags: ["match"] },
      { ref: "three", package: "match.three", mode: "mirror" }
    ] },
    "dests-list": { dests: [{ id: "repo", type: "restic" }, { id: "cloud", type: "rclone" }] },
    "schedule-list": { jobs: [{ id: "night", all: true, dest: "repo", mode: "snapshot", keep: 3 }] },
    "remote-list": { remotes: [{ name: "one", type: "smb" }, { name: "two", type: "webdav" }] }
  };
  window.fetch = async path => ({ ok: true, json: async () => languages[path] });
  window.helper = async (verb, args) => {
    if (verb === "config-get") await config;
    if (verb === "dests-list") await destinations;
    if (verb === "config-set") saves.push({ ...args });
    return responses[verb] || { ok: true };
  };
  const check = (ok, why) => { if (!ok) throw Error(why); };
  const get = id => document.getElementById(id);
  const afterAutoSave = () => new Promise(resolve => setTimeout(resolve, 300));
  function selected(target, expected) {
    const sel = typeof target === "string" ? get(target) : target;
    const id = sel.id || sel.dataset.cfg, option = sel.selectedOptions[0];
    const trigger = sel.previousElementSibling, group = sel.nextElementSibling;
    check(sel.value === expected, id + " expected " + expected + ", got " + sel.value);
    check(getComputedStyle(sel).display === "none", id + " exposed the native picker");
    if (trigger?.matches(".cs-trigger")) {
      const label = option?.textContent || "";
      check(trigger.textContent === label, id + " expected " + label + ", shows " + trigger.textContent);
      check(!group?.matches(".segmented"), id + " has two controls");
    } else {
      check(group?.matches(".segmented"), id + " missing control");
      const on = group.querySelectorAll(".segment.on");
      check(on.length === 1 && on[0].dataset.val === expected && on[0].textContent === option.textContent &&
        on[0].getAttribute("aria-checked") === "true", id + " incorrect active segment");
      const active = getComputedStyle(on[0]), idle = getComputedStyle(group.querySelector(".segment:not(.on)"));
      check(active.backgroundColor !== idle.backgroundColor && active.backgroundColor !== "rgba(0, 0, 0, 0)" && active.color !== idle.color &&
        active.backgroundColor !== active.color, id + " selected segment looks unselected or unreadable");
    }
  }
  function choose(id, value) {
    const sel = get(id), index = Array.from(sel.options).findIndex(o => o.value === value);
    if (sel.nextElementSibling?.matches(".segmented")) sel.nextElementSibling.children[index].click();
    else {
      sel.previousElementSibling.click();
      check(document.querySelector(".cs-sel")?.textContent === sel.selectedOptions[0]?.textContent, id + " stale panel");
      document.querySelectorAll(".cs-opt")[index].click();
    }
    selected(id, value);
  }
  function checkSegmentPalette() {
    // Sample both rgb() and color(srgb ...) through the browser's sRGB canvas.
    const ctx = document.createElement("canvas").getContext("2d");
    function luminance(color) {
      ctx.fillStyle = color;
      ctx.fillRect(0, 0, 1, 1);
      const [r, g, b] = Array.from(ctx.getImageData(0, 0, 1, 1).data, v => {
        const c = v / 255;
        return c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4;
      });
      return 0.2126 * r + 0.7152 * g + 0.0722 * b;
    }
    const active = getComputedStyle(document.querySelector("#set-theme + .segmented .on"));
    const bg = luminance(active.backgroundColor), fg = luminance(active.color);
    const contrast = (Math.max(bg, fg) + 0.05) / (Math.min(bg, fg) + 0.05);
    check(effectiveTheme() === "dark" ? bg < 0.1 : bg > 0.6, "segment fill inverted the theme");
    check(contrast >= 4.5, "selected segment contrast " + contrast);
    check(active.boxShadow !== "none", "missing selection line for a custom accent matching the surface");
  }
  async function settings() {
    choose("app-filter", "system");
    choose("app-filter", "all");
    choose("app-filter", "user");
    choose("app-sort", "package");
    choose("app-sort", "name");
    navTab("settings");
    get("set-save").click();
    releaseConfig();
    await new Promise(resolve => setTimeout(resolve, 0));
    selected("set-mode", "snapshot");
    selected("set-netpolicy", "wifi");
    selected("set-comp", "zstd:19");
    selected("set-dest", "repo");
    selected("set-lang", "zh");
    selected("user-sel", "10");
    check(get("set-mode").selectedOptions[0].textContent === languages["lang/zh.json"].opt_mode_snapshot,
      "missing translation");
    check(!get("applist").children.length, "excluded app shown in apps");
    check(document.querySelector("#block-applist .sel input:checked"), "excluded app missing in settings");
    check(document.querySelector("#ai-applist .sel .sub")?.textContent === I18N.t("item_data"), "override missing");
    checkSegmentPalette();
    get("theme-btn").click();
    selected("set-theme", "light");
    checkSegmentPalette();
    await afterAutoSave();
    check(!saves.length, "programmatic updates triggered auto-save");
    choose("set-theme", "auto");
    applyAccent("#000000");
    choose("set-theme", "dark");
    checkSegmentPalette();
    applyAccent("#ffffff");
    choose("set-theme", "light");
    checkSegmentPalette();
    applyAccent("");
    choose("set-netpolicy", "mobile");
    await afterAutoSave();
    check(saves.length === 1 && saves[0].network_policy === "mobile", "selection did not auto-save");
    check(saves[0].default_dest === "repo", "slow destination list overwrote saved ID");
    openBackupModal("test.app");
    selected("backup-dest", "repo");
    get("backup-ok").click(); await Promise.resolve();
    check(!get("backup-modal").hidden && !get("msg-modal").hidden, "submitted an unverified destination");
    get("msg-ok").click();
    releaseDestinations();
    await new Promise(resolve => setTimeout(resolve, 0));
    selected("backup-dest", "repo");
    check(get("backup-dest").selectedOptions[0].textContent.includes("restic"), "stale backup destination");
    get("backup-cancel").click();
    get("set-enc-data").checked = true;
    choose("set-mode", "mirror");
    await afterAutoSave();
    selected("set-mode", "snapshot");
    selected("set-dest", "repo");
    check(get("set-dest").selectedOptions[0].textContent.includes("restic"), "missing destination details");
    check(saves.length === 1, "incompatible mode was saved");
  }

  async function backup() {
    const result = openBackupModal("test.app");
    selected("backup-mode", "snapshot");
    selected("backup-dest", "repo");
    const verify = get("bi-verify");
    check(!verify.checked, "verification setting ignored");
    verify.click();
    const apk = get("bi-apk");
    choose("backup-mode", "full");
    selected("backup-dest", "local");
    check(!apk.disabled && !apk.checked, "lost app preference");
    apk.click();
    choose("backup-mode", "snapshot");
    check(!apk.disabled && apk.checked, "lost APK selection for snapshot");
    choose("backup-mode", "mirror");
    check(!apk.disabled && apk.checked, "lost APK selection for mirror");
    choose("backup-mode", "full");
    check(apk.checked, "lost manual selection");
    apk.click();
    choose("backup-mode", "differential");
    check(!apk.checked, "lost manual deselection");
    choose("backup-mode", "snapshot");
    choose("backup-preset", "both");
    check(!apk.disabled && apk.checked, "lost APK preset for snapshot");
    apk.click();
    selected("backup-preset", "");
    choose("backup-preset", "both");
    get("backup-ok").click();
    const args = await result;
    check(args.mode === "snapshot" && args.dest === "repo" && args.verify && args.items.join() === "apk,data", "wrong submission");
    openBackupModal("test.app");
    check(!verify.checked, "verification override retained on reopen");
    selected("backup-mode", "snapshot");
    selected("backup-preset", "");
    check(!apk.disabled && !apk.checked, "app preference lost on reopen");
    choose("backup-mode", "mirror");
    get("backup-cancel").click();
    openBackupModal("test.app");
    selected("backup-mode", "snapshot");
    get("backup-cancel").click();
    choose("set-mode", "full");
    choose("set-dest", "cloud");
    loadDests();
    await new Promise(resolve => setTimeout(resolve, 0));
    selected("set-dest", "cloud");
    navTab("apps");
    navTab("settings");
    selected("set-mode", "full");
    selected("set-dest", "cloud");
    await afterAutoSave();
    check(saves.length === 2 && saves[1].default_dest === "cloud", "lost or duplicated edit on tab switch");
    get("pb-path").value = "/test";
    openPathBackup();
    selected("pb-comp", "zstd:19");
    get("pb-cancel").click();
    adbOpenBackup();
    selected("adb-comp", "zstd:19");
    selected("adb-dest", "cloud");
    get("adb-cancel").click();
    navTab("backups");
    get("bk-search").value = "MATCH";
    get("bk-search").dispatchEvent(new Event("input"));
    await new Promise(resolve => setTimeout(resolve, 200));
    get("bk-select").click();
    get("bk-selall").click();
    check(document.querySelectorAll("#backuplist input:checked").length === 2 &&
      Object.keys(bkSelected).join() === "one,installed", "selected hidden or mirror backup");
    get("bk-selnone").click();
    get("bk-seluninstalled").click();
    await Promise.resolve();
    check(Object.keys(bkSelected).join() === "one", "wrong selection for uninstalled apps");
    navTab("apps");
    get("app-show-excluded").click();
    get("app-select").click();
    get("app-selall").click();
    check(Object.keys(window.selected).join() === "test.app", "app not selected");
    choose("user-sel", "0");
    const none = I18N.t("ui_selected_n", { n: 0 });
    check(!Object.keys(window.selected).length && !Object.keys(bkSelected).length &&
      get("app-selcount").textContent === none && get("bk-selcount").textContent === none &&
      get("app-backupsel").disabled && get("bk-restoresel").disabled && get("bk-deletesel").disabled,
      "retained selections from another Android user");
  }

  async function cloudPicker() {
    const original = { CFG, DESTS, helper };
    const cloud = { id: "移动云盘", type: "rclone", remote: "cmcc", path: "手机 test///" };
    const setTargets = list => { DESTS = list; renderDests(list); };
    const password = get("backup-repo-pass"), ok = get("backup-ok"), dry = get("bi-dryrun");
    const options = () => Array.from(get("backup-dest").options, opt => opt.value).join();
    const calls = [];
    let saveOK = false;
    window.helper = async (verb, args) => {
      if (verb === "dest-add") { calls.push({ ...args }); return { ok: saveOK }; }
      return { ok: true };
    };
    CFG = { default_dest: "local", default_mode: "snapshot" };
    setTargets([]);
    const result = openBackupModal("test.app");
    selected("backup-dest", "");
    check(ok.disabled && get("backup-dest")._csTrig.textContent === I18N.t("ui_snapshot_no_dest"), "empty picker");
    setTargets([cloud]);
    selected("backup-dest", cloud.id);
    check(options() === cloud.id && !ok.disabled && !password.hidden &&
      get("backup-dest")._csTrig.textContent.includes("restic"), "missing cloud repository");
    ok.click();
    check(!get("backup-modal").hidden && !calls.length && document.activeElement === password, "missing password accepted");
    password.value = "discard";
    choose("backup-mode", "full");
    check(options() === "local,移动云盘" && password.hidden && !password.value, "full targets or stale password");
    choose("backup-dest", cloud.id);
    for (const mode of ["differential", "mirror", "full", "snapshot"]) {
      choose("backup-mode", mode);
      selected("backup-dest", cloud.id);
      check(get("backup-diff-hint").hidden === (mode !== "differential"), "incorrect base notice");
    }
    await Promise.resolve();
    password.value = "repo password";
    const repeat = get("backup-repo-pass2");
    repeat.value = "typo"; ok.click();
    check(!calls.length && document.activeElement === repeat, "mismatched repository password accepted");
    repeat.value = password.value;
    ok.click(); await Promise.resolve(); await Promise.resolve();
    check(!get("backup-modal").hidden && !get("msg-modal").hidden && !cloud.snapshot_ready, "ignored failed credential save");
    get("msg-ok").click();
    saveOK = true;
    repeat.value = password.value;
    ok.click();
    const args = backupArgs("test.app", await result, true);
    check(calls.length === 2 && calls[1].id === cloud.id && calls[1].snapshot_only && calls[1].path === cloud.path &&
      calls[1].remote === cloud.remote && calls[1].password === "repo password", "wrong repository update");
    check(args.mode === "snapshot" && args.dest === cloud.id && !args.password && !password.value && !repeat.value, "wrong snapshot request");
    CFG.default_dest = cloud.id;
    CFG.encrypt_data = true;
    const stored = openBackupModal("test.app");
    await Promise.resolve();
    check(get("backup-pass").hidden && password.hidden, "snapshot asked for another password");
    choose("backup-mode", "differential");
    check(ok.disabled && !get("backup-diff-warning").hidden, "encrypted differential was allowed");
    choose("backup-mode", "snapshot");
    ok.click();
    check((await stored).dest === cloud.id && calls.length === 2, "saved repository password not reused");
    CFG.encrypt_data = false;
    setTargets([{ ...cloud, snapshot_ready: false }, { id: "repo", type: "restic" },
      { id: "sd", type: "local", path: "/sdcard/custom" }, { id: "drive", type: "gdrive" }, { id: "tg", type: "telegram" }]);
    const plan = openBackupModal("test.app");
    check(options() === "移动云盘,repo", "incompatible repository options");
    check(get("bi-verify").checked, "verification should default to enabled");
    dry.click(); ok.click();
    check((await plan).dry_run && calls.length === 2, "dry run modified credentials");
    for (const mode of ["full", "differential"]) {
      const modal = openBackupModal("test.app");
      check(!dry.checked, "dry-run retained on reopen");
      choose("backup-mode", mode);
      check(options() === (mode === "full" ? "local,移动云盘,sd,drive,tg" : "local,移动云盘"), mode + " targets");
      ok.click();
      const submitted = await modal;
      check(submitted.dest === cloud.id && submitted.mode === mode && !submitted.dry_run, mode + " request");
    }
    window.helper = original.helper;
    CFG = original.CFG;
    setTargets(original.DESTS);
  }

  function checkActions(id, count) {
    const buttons = get(id).firstElementChild.querySelectorAll("button");
    check(buttons.length === count, id + " missing actions");
    const rects = Array.from(buttons, b => b.getBoundingClientRect());
    rects.slice(1).forEach((b, i) => {
      const gap = b.left - rects[i].right;
      check(b.top === rects[i].top && gap >= 6 && gap <= 12, id + " split actions or excessive gap " + gap);
    });
  }
  async function test() {
    await settings();
    await backup();
    await cloudPicker();
    navTab("schedule");
    await new Promise(resolve => setTimeout(resolve, 0));
    checkActions("joblist", 2);
    choose("job-mode", "snapshot");
    choose("job-dest", "repo");
    navTab("dests");
    get("d-type").closest("details").open = true;
    await new Promise(resolve => setTimeout(resolve, 0));
    checkActions("destlist", 3);
    const remote = get("d-remote").previousElementSibling;
    check(!remote.getClientRects().length, "remote picker visible for local");
    choose("d-type", "rclone");
    checkActions("remotelist", 2);
    check(remote.getClientRects().length, "remote picker hidden for rclone");
    choose("d-remote", "two");
    remote.click();
    REMOTES.pop(); fillRemoteSelect();
    await Promise.resolve();
    check(!document.querySelector(".cs-panel"), "outdated remote still selectable");
    selected("d-remote", "one");
    VDLU.init({ exec: async () => "channel=canary\nnet_policy=wifi\n__VDLU_END__" });
    await VDLU.mountUpdatesPanel("vdlu-updates");
    selected(document.querySelector("select[data-cfg=channel]"), "canary");
    selected(document.querySelector("select[data-cfg=net_policy]"), "wifi");
    for (const lang of I18N.AVAILABLE) {
      await I18N.set(lang);
      check(document.documentElement.lang === lang, "failed to apply " + lang);
      for (const sel of document.querySelectorAll("select")) selected(sel, sel.value);
    }
    check(errors.length === 0, errors.join("\n"));
  }
  window.addEventListener("load", () => test().then(() => finish("PASS"), err => finish(err.stack)));
  function finish(result) {
    document.body.innerHTML = "<pre></pre>";
    document.querySelector("pre").textContent = result;
  }
}

const root = path.resolve(__dirname, "../module/webroot");
const read = file => fs.readFileSync(path.join(root, file), "utf8");
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "vd-select-"));
try {
  const file = path.join(tmp, "index.html");
  const languages = {};
  for (const name of fs.readdirSync(path.join(root, "lang"))) {
    if (name.endsWith(".json")) languages["lang/" + name] = JSON.parse(read("lang/" + name));
  }
  const data = JSON.stringify(languages).replaceAll("<", "\\u003c");
  fs.cpSync(root, tmp, { recursive: true });
  fs.writeFileSync(path.join(tmp, "fixture.js"), "(" + fixture + ")(" + data + ");");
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
  console.log("WebUI select, segment, backup items and translation checks passed");
} finally {
  fs.rmSync(tmp, { recursive: true, force: true });
}
