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
// Run with node tests/schedule-edit-ui.js. Override CHROME_BIN for another Chromium executable.
const runEditor = require("./editor-fixture.cjs");

function fixture() {
  const errors = [], writes = [], deletes = [];
  window.addEventListener("error", e => errors.push(e.message));
  window.addEventListener("unhandledrejection", e => errors.push(String(e.reason)));
  const jobs = [
    { id: "job-backup-all", action: "backup", all: true, users: "all", mode: "snapshot", dest: "cloud",
      cron: "weekly", at: "21:05", keep: 3, min_battery: 37, require_wifi: true, require_charging: true,
      days: [0, "3", 6], items: ["apk"], last_run: 1710000000 },
    { id: "imported", action: "restore", packages: ["a.app", "b.missing"], users: [10, 11], cron: "05:30" },
    { id: "legacy", package: "c.system", user: 0, dest: "gone", keep: 2, cron: "hourly" }
  ];
  let releaseLists, releaseDests, fail = true;
  const lists = new Promise(resolve => { releaseLists = resolve; });
  const dests = new Promise(resolve => { releaseDests = resolve; });
  window.helper = async (verb, args) => {
    switch (verb) {
      case "config-get": return { user: 10, language: "en" };
      case "list-users": await lists; return { users: [{ id: 0 }, { id: 10 }] };
      case "list-apps": return { apps: [{ package: "a.app" }, { package: "c.system", system: true }] };
      case "dests-list": await dests; return { dests: [{ id: "cloud", type: "rclone", name: "Remote", snapshot_ready: true }] };
      case "schedule-list": return { jobs: jobs.slice() };
      case "schedule-delete": deletes.push(args); return { ok: true };
      case "log-read": return { entries: [
        { op: "scheduler-gated", id: "job-backup-all", reason: "wifi", transport: "cellular", ts: "2026-12-28T01:18:00Z" },
        { op: "scheduler-gated", id: "job-backup-all", reason: "charging", ts: "2026-12-28T01:19:00Z" }
      ] };
      case "schedule-set":
        writes.push(args);
        if (fail) return { ok: false, code: "ERR_JOB_WRITE" };
        if (args.edit) jobs[jobs.findIndex(j => j.id === args.id)] = { ...args };
        else jobs.push({ ...args });
        return { ok: true };
      default: return { ok: true };
    }
  };
  const check = (condition, message) => { if (!condition) throw Error(message); };
  const get = id => document.getElementById(id);
  const tick = () => new Promise(resolve => setTimeout(resolve, 0));
  const form = get("job-form"), save = get("job-save"), status = get("job-status");
  const card = i => get("joblist").children[i];
  function edit(i) {
    const button = card(i).querySelector("button");
    check(button.textContent === I18N.t("edit"), "missing edit button");
    button.click();
    check(form.open && !get("job-cancel").hidden && get("job-title").textContent === I18N.t("job_edit"), "editor closed");
  }
  function selected(id, value) {
    const s = get(id);
    check(s.value === value, id + " expected " + value + ", got " + s.value);
    if (s.hasAttribute("data-segmented")) {
      check(s.nextElementSibling.querySelector(".segment.on")?.dataset.val === value, id + " stale segment");
    } else {
      check(s.previousElementSibling.textContent === s.selectedOptions[0].textContent, id + " stale dropdown");
    }
  }
  function choose(id, value) {
    const s = get(id), i = Array.from(s.options).findIndex(o => o.value === value);
    if (s.hasAttribute("data-segmented")) s.nextElementSibling.children[i].click();
    else { s.previousElementSibling.click(); document.querySelectorAll(".cs-opt")[i].click(); }
    selected(id, value);
  }
  function reset() {
    check(!form.open && get("job-cancel").hidden && get("job-title").textContent === I18N.t("job_add"), "still editing");
    check(!get("job-at").value && !get("job-all").checked && !document.querySelector("#job-applist input:checked") &&
      !document.querySelector("#job-days .on") && get("job-keep").value === "5", "stale form fields");
    selected("job-mode", "full"); selected("job-minbat", "0"); selected("job-action", "backup");
  }
  async function test() {
    navTab("schedule"); await tick();
    check(card(0).textContent.includes(I18N.t("opt_cron_weekly")) && card(0).textContent.includes(I18N.t("opt_mode_snapshot")), "untranslated job details");
    edit(0);
    selected("job-cron", "weekly"); selected("job-mode", "snapshot"); selected("job-dest", "cloud"); selected("job-minbat", "37");
    check(get("job-at").value === "21:05" && get("job-keep").value === "3" && get("job-wifi").checked && get("job-charging").checked &&
      get("job-all").checked && !get("job-app-field").getClientRects().length && selectedDays().join() === "0,3,6", "incomplete prefill");
    releaseLists(); await tick();
    check(get("job-users-all").checked && document.querySelectorAll("#job-userlist input:disabled").length === 2, "lost all users");
    releaseDests(); await tick();
    selected("job-dest", "cloud");
    check(get("job-dest").selectedOptions[0].textContent.includes("rclone"), "late destination list ignored");
    DESTS[0].snapshot_ready = false; save.click();
    check(!writes.length && status.textContent.includes(I18N.t("ui_snapshot_rclone")), "unusable snapshot target accepted");
    DESTS[0].snapshot_ready = true;
    edit(1);
    selected("job-action", "restore"); selected("job-cron", "daily");
    check(get("job-at").value === "05:30" && !get("job-restore-warn").hidden && !get("job-backup-only").getClientRects().length &&
      selectedJobUsers().join() === "10,11" && document.querySelectorAll("#job-applist input:checked").length === 2 &&
      !selectedDays().length && !get("job-wifi").checked, "restore, legacy time or missing profile lost");
    get("job-cancel").click(); reset();
    edit(2);
    selected("job-dest", "gone");
    check(selectedJobUsers().join() === "0" && document.querySelector("#job-applist .sel .pkg").textContent === "c.system", "legacy targets lost");
    save.click(); await tick();
    check(!writes.length && status.textContent === I18N.t("msg_err_dest_none"), "redirected missing destination");
    navTab("apps"); navTab("schedule"); await tick(); reset();

    edit(0);
    get("job-all").click(); get("job-users-all").click();
    save.click(); check(status.textContent === I18N.t("job_need_app"), "empty app selection accepted");
    document.querySelector("#job-applist .selbox").click();
    choose("job-cron", "daily"); choose("job-mode", "full"); choose("job-dest", "local"); choose("job-minbat", "0");
    get("job-at").value = "03:12"; get("job-wifi").click(); get("job-charging").click();
    document.querySelectorAll("#job-days .on").forEach(b => b.click());
    get("job-keep").value = "0"; save.click();
    check(!writes.length, "invalid retention accepted");
    get("job-keep").value = "8"; save.click(); save.click(); await tick();
    check(writes.length === 1 && form.open && !save.disabled && status.textContent === I18N.t("msg_err_job_write"), "failed save lost draft");
    const editRequest = writes[0];
    check(editRequest.edit && editRequest.id === "job-backup-all" && editRequest.package === "a.app" && editRequest.users.join() === "0" &&
      editRequest.cron === "daily" && editRequest.at === "03:12" && editRequest.keep === 8 && editRequest.mode === "full" && editRequest.dest === "local",
      "incorrect edit request");
    for (const key of ["last_run", "items", "days", "require_wifi", "require_charging", "min_battery", "all", "packages", "user"]) {
      check(!(key in editRequest), "submitted stale field " + key);
    }
    fail = false; save.click(); await tick(); reset();
    check(writes.length === 2 && get("joblist").children.length === 3 && card(0).textContent.includes("03:12"), "edit did not refresh in place");
    form.open = true; get("job-all").click(); save.click(); await tick();
    check(writes.length === 3 && writes[2].edit === false && writes[2].id !== "job-backup-all" && writes[2].all, "create clobbered existing job");
    reset();
    edit(1); choose("job-action", "backup"); choose("job-mode", "differential"); choose("job-dest", "cloud"); save.click(); await tick();
    check(writes[3].id === "imported" && writes[3].packages.join() === "a.app,b.missing" && writes[3].users.join() === "10,11" &&
      writes[3].mode === "differential" && writes[3].dest === "cloud" && writes[3].action === "backup" && !deletes.length, "changed target or identity");
    edit(1); card(1).querySelector("button.danger").click(); await tick(); get("msg-ok").click(); await tick(); reset();
    check(deletes.length === 1 && deletes[0].id === "imported", "delete no longer works");
    navTab("log"); await tick();
    const log = get("log-list");
    check(log.children.length === 2 && log.children[0].textContent.includes("job-backup-all") &&
      log.children[0].textContent.includes("wifi · cellular") && log.children[1].textContent.includes("charging"),
      "activity log omitted the scheduling gate reason or network transport");
    check(!errors.length, errors.join("\n"));
  }
  function finish(message) {
    document.body.innerHTML = "<pre></pre>";
    document.querySelector("pre").textContent = message;
  }
  window.addEventListener("load", () => test().then(() => finish("PASS"), e => finish(e.stack)));
}

runEditor(fixture, "Schedule editing, validation, cancellation and identity checks passed");
