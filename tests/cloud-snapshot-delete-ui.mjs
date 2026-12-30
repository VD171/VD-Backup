// Run with node tests/cloud-snapshot-delete-ui.mjs [webroot] [evidence dir].
// CHROME_BIN overrides chromium-headless-shell. The real WebUI is loaded in
// Chromium with only the device helper and file:// translation fetches mocked.
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const source = process.argv[2] || fileURLToPath(new URL("../module/webroot", import.meta.url));
const output = process.argv[3] && path.resolve(process.argv[3]);
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "vd-snapshot-delete-ui-"));
const webroot = path.join(tmp, "webroot");
const index = path.join(webroot, "index.html");

function installFixture(translations) {
  const params = new URLSearchParams(location.search);
  const lang = params.get("lang"), theme = params.get("theme");
  const scenario = params.get("scenario"), user = Number(params.get("user"));
  const labels = lang === "zh" ? ["相册", "日历", "便笺", "阅读"] : ["Gallery", "Calendar", "Notes", "Reader"];
  const apps = Array.from({ length: 85 }, (_, i) => ({
    package: "com.example." + (["gallery", "calendar", "notes", "reader"][i] || "app" + String(i).padStart(2, "0")),
    label: labels[i] || (lang === "zh" ? "示例应用 " : "Example ") + i
  }));
  const repo = "f".repeat(64);
  function snapshot(i, old = false, sourceUser = 0, sharePrefix = false) {
    const date = new Date(Date.parse("2026-12-29T01:05:00Z") - (old ? 86400000 : 0) - i * 60000 + (sourceUser ? 3600000 : 0));
    const short = (0xae800000 + (old && !sharePrefix ? 0x1000 : 0) + i).toString(16);
    return {
      package: apps[i].package, user: sourceUser, dest: "cloud",
      size: old || i % 2 ? null : 2147483648, snapshot: short, repo_id: repo,
      snapshot_id: short + (old ? "b" : sourceUser ? "c" : "a").repeat(56),
      time: date.toISOString(), tsvc: date.toISOString().replace("T", " ").split(".")[0]
    };
  }
  const latest = apps.map((_, i) => snapshot(i));
  const history = apps.slice(0, 67).map((_, i) => snapshot(i, true, 0, scenario === "mixed" && i === 0));
  const clone = snapshot(0, false, 999);
  const archive = {
    package: "com.example.archives", dest: "cloud",
    rref: "com.example.archives/20261228T090000Z_41", tsvc: "20261228T090000Z_41"
  };
  let backups = latest.concat(history, scenario === "mixed" ? [clone] : []);
  if (scenario === "empty") backups = [latest[0]];
  if (scenario === "ambiguous") {
    // Older helpers can restore by short ID. Neither incomplete record is safe to forget.
    backups = latest.slice(0, 5);
    backups[3].repo_id = null;
    backups[4].snapshot_id = backups[4].snapshot;
  }
  const responses = {
    "config-get": { user, language: lang, default_mode: "snapshot", default_dest: "cloud", network_policy: "wifi" },
    "list-apps": { apps },
    "list-users": { users: [{ id: 0, name: "Owner" }, { id: 999, name: "XSpace" }] },
    "list-backups": { backups: [] },
    "dests-list": { dests: [{ id: "cloud", name: lang === "zh" ? "移动云盘" : "Cloud", type: "rclone", remote: "test", path: "phone", snapshot_ready: true }] },
    "remote-list": { remotes: [{ name: "test", type: "webdav" }] },
    "schedule-list": { jobs: [] },
    "rclone-list": { listed: true, backups: scenario === "mixed" ? [archive] : [] }
  };
  const wait = ms => new Promise(resolve => setTimeout(resolve, ms));
  const errors = [], calls = [], sizeCalls = [];
  let listed = 0, failCalendar = scenario === "delete", activeForgets = 0, maxForgets = 0;
  const unexpected = [];
  addEventListener("error", e => errors.push(e.message));
  addEventListener("unhandledrejection", e => errors.push(e.reason?.message ?? String(e.reason)));
  window.fetch = async file => ({ ok: true, json: async () => translations[file] || {} });
  window.helper = async (verb, args) => {
    if (verb === "snapshot-list") {
      listed++;
      // A stale list is unsafe after forget. Simulate a failed post-delete refresh.
      if (scenario === "refresh-error" && listed === 2) return { ok: false, code: "ERR_DEST_TIMEOUT" };
      return { ok: true, backups: backups.map(b => ({ ...b })) };
    }
    if (verb === "snapshot-size") {
      sizeCalls.push([args.dest, args.snapshot]); return { ok: true, size: 1572864 };
    }
    if (verb === "snapshot-forget") {
      calls.push({ ...args });
      if (++activeForgets > maxForgets) maxForgets = activeForgets;
      try {
        await wait(200);
        if (args.dest !== "cloud" || args.repo_id !== repo || !backups.some(b => b.snapshot_id === args.snapshot)) {
          return { ok: false, code: "ERR_SNAPSHOT_NOT_FOUND" };
        }
        if (args.snapshot === latest[1].snapshot_id && failCalendar) {
          failCalendar = false;
          return { ok: false, code: "ERR_RESTIC_LOCKED", message: "Repository is locked by another operation" };
        }
        if (scenario === "ambiguous" && args.snapshot === latest[0].snapshot_id) {
          return { ok: true, deleted: latest[2].snapshot_id }; // wrong acknowledgement
        }
        backups = backups.filter(b => b.snapshot_id !== args.snapshot);
        if (scenario === "ambiguous" && args.snapshot === latest[1].snapshot_id) {
          throw new Error("response lost after removal");
        }
        return { ok: true, deleted: args.snapshot };
      } finally { activeForgets--; }
    }
    if (verb.includes("delete") || verb.includes("forget") || verb === "restore-batch") unexpected.push({ verb, args });
    return { ok: true, ...responses[verb] };
  };

  const get = sel => document.querySelector(sel);
  const all = sel => [...document.querySelectorAll(sel)];
  const box = "#rc-backups-list";
  const dialog = "#snapshot-delete-modal";
  const isVisible = e => !!e && e.checkVisibility() && !e.hidden;
  window.probe = {
    async start() {
      applyTheme(theme); await I18N.set(lang); navTab("backups");
      get("#rc-backups-open").click();
      await wait(350); await document.fonts.ready;
    },
    metrics() {
      const cards = all(box + " .tgb-card"), checks = all(box + ' input[type="checkbox"]');
      const visibleSizes = all(box + " .cloud-snapshot-size").filter(e => !e.closest("details:not([open])"));
      const clipped = visibleSizes.filter(e => {
        const p = e.closest(".tgb-info").getBoundingClientRect(), rects = [...e.getClientRects()];
        return !rects.length || !isVisible(e) || rects.some(r => r.left < p.left - 1 || r.right > p.right + 1 ||
          r.top < p.top - 1 || r.bottom > p.bottom + 1);
      });
      return {
        listed, calls, sizeCalls, errors, maxForgets, activeForgets, unexpected,
        lang: document.documentElement.lang, theme: document.documentElement.dataset.theme, user: activeUser,
        cards: cards.length, checks: checks.length, histories: all(box + " details").length, checked: checks.filter(e => e.checked).length,
        count: get("#rc-selcount").textContent, text: get(box).textContent,
        countVisible: isVisible(get("#rc-selcount")),
        toolbarBottom: get("#rc-batchbar").getBoundingClientRect().bottom,
        footerTop: get("#rc-backups .modal-actions").getBoundingClientRect().top,
        clipped: clipped.length, sizes: visibleSizes.slice(0, 3).map(e => e.textContent),
        restoreDisabled: get("#rc-restoresel").disabled, deleteDisabled: get("#rc-deletesel")?.disabled,
        deleteVisible: isVisible(get("#rc-deletesel")), pickerVisible: isVisible(get("#rc-backups")),
        remaining: backups.map(b => b.snapshot_id),
        latest: latest.slice(0, 3), history: history.slice(0, 3), clone
      };
    },
    confirmation() {
      const card = get(dialog + " .modal-card"), list = get("#snapshot-delete-list");
      const ok = get("#snapshot-delete-confirm"), ack = get("#snapshot-delete-ack");
      const rect = card.getBoundingClientRect();
      return {
        visible: isVisible(get(dialog)), disabled: ok.disabled, ack: ack.checked, focus: document.activeElement?.id,
        title: get("#snapshot-delete-title").textContent, summary: get("#snapshot-delete-summary").textContent,
        list: list.textContent, text: card.textContent,
        width: innerWidth, height: innerHeight, bounds: [rect.left, rect.top, rect.right, rect.bottom],
        scroll: Math.max(card.scrollHeight - card.clientHeight, list.scrollHeight - list.clientHeight),
        overflow: all(dialog + " *").filter(e => e.clientWidth > 0 && e.scrollWidth > e.clientWidth + 1 &&
          getComputedStyle(e).textOverflow !== "ellipsis").map(e => e.id || e.className)
      };
    },
    point(sel, allowDisabled = false) {
      const el = get(sel);
      if (!isVisible(el) || (el.disabled && !allowDisabled)) throw new Error("Unavailable control " + sel);
      el.scrollIntoView({ block: "center", behavior: "instant" });
      const { left, top, width, height } = el.getBoundingClientRect(), x = left + width / 2, y = top + height / 2;
      const hit = document.elementFromPoint(x, y);
      if (!hit || !el.contains(hit)) throw new Error("Obstructed control " + sel + " by " + (hit?.outerHTML.slice(0, 90) || "viewport"));
      return { x, y, width, height };
    },
    row(packageName, occurrence = 0) {
      const matches = all(box + " .tgb-card").filter(card => card.textContent.includes(packageName));
      const card = matches[occurrence];
      if (!card) throw new Error("Missing card " + packageName);
      return box + " > :nth-child(" + ([...card.parentNode.children].indexOf(card) + 1) + ")";
    },
    filter(text) {
      const search = get("#rc-backups-search");
      search.value = text;
      search.dispatchEvent(new Event("input", { bubbles: true }));
    }
  };
}

let browser, sessionId, serial = 0, incoming = "";
const pending = new Map();
const sleep = ms => new Promise(resolve => setTimeout(resolve, ms));
function startBrowser() {
  browser = spawn(process.env.CHROME_BIN || "chromium-headless-shell", [
    ...(process.getuid?.() === 0 ? ["--no-sandbox"] : []), "--headless", "--hide-scrollbars",
    "--disable-background-networking", "--user-data-dir=" + path.join(tmp, "profile"),
    "--remote-debugging-pipe", "about:blank"
  ], { stdio: ["ignore", "ignore", "ignore", "pipe", "pipe"] });
  const fail = error => {
    for (const handler of pending.values()) handler({ error });
    pending.clear();
  };
  browser.on("error", fail);
  browser.on("exit", () => fail(new Error("Chromium exited")));
  browser.stdio[3].on("error", fail);
  browser.stdio[4].setEncoding("utf8");
  browser.stdio[4].on("data", chunk => {
    incoming += chunk;
    let end;
    while ((end = incoming.indexOf("\0")) >= 0) {
      const msg = JSON.parse(incoming.slice(0, end));
      incoming = incoming.slice(end + 1);
      const callback = pending.get(msg.id);
      pending.delete(msg.id);
      callback?.(msg);
    }
  });
}
function cdp(method, params = {}, sid = sessionId) {
  return new Promise((resolve, reject) => {
    const id = ++serial;
    const timer = setTimeout(() => { pending.delete(id); reject(new Error("Chromium timed out in " + method)); }, 10000);
    pending.set(id, msg => { clearTimeout(timer); msg.error ? reject(new Error(msg.error.message)) : resolve(msg.result); });
    browser.stdio[3].write(JSON.stringify({ id, method, params, sessionId: sid }) + "\0");
  });
}
async function evaluate(expression) {
  const result = await cdp("Runtime.evaluate", { expression, returnByValue: true, awaitPromise: true });
  if (result.exceptionDetails) throw new Error(result.result.description || result.exceptionDetails.text);
  return result.result.value;
}
const call = (name, ...args) => evaluate("probe." + name + "(" + args.map(x => JSON.stringify(x)).join(",") + ")");
async function tap(selector, allowDisabled = false) {
  const { x, y } = await call("point", selector, allowDisabled);
  await cdp("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: [{ x, y }] });
  await cdp("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
  await sleep(50);
}
async function key(key) {
  await cdp("Input.dispatchKeyEvent", { type: "keyDown", key });
  await cdp("Input.dispatchKeyEvent", { type: "keyUp", key });
}
async function screen(name) {
  if (!output) return;
  const { data } = await cdp("Page.captureScreenshot", { format: "png" });
  fs.writeFileSync(path.join(output, name + ".png"), Buffer.from(data, "base64"));
}
async function until(predicate, message) {
  for (let i = 0; i < 80; i++) {
    const value = await predicate();
    if (value) return value;
    await sleep(50);
  }
  throw new Error(message);
}

const launchDelete = "#rc-deletesel";
const ok = "#snapshot-delete-confirm";
const ack = "#snapshot-delete-ack";
const close = "#snapshot-delete-cancel";
const inputCheckbox = ' input[type="checkbox"]';
const checkbox = " .tgb-ver" + inputCheckbox;
const confirm = () => call("confirmation");
const metrics = () => call("metrics");
const pick = async (pkg, occurrence = 0) => tap(await call("row", "com.example." + pkg, occurrence) + checkbox);
const count = (state, expected) => {
  assert.equal(state.checked, expected);
  assert.match(state.count, new RegExp("\\b" + expected + "\\b"));
};
const args = ref => ({ dest: ref.dest, repo_id: ref.repo_id, snapshot: ref.snapshot_id });
function geometry(c) {
  assert.deepEqual(c.overflow, [], "confirmation has horizontal overflow");
  assert(c.bounds[0] >= 0 && c.bounds[1] >= 0 && c.bounds[2] <= c.width && c.bounds[3] <= c.height,
    "confirmation is outside the mobile viewport");
}
async function checkConfirm() {
  const c = await confirm();
  assert(c.visible);
  assert(!c.ack && c.disabled, "every opening must require fresh acknowledgement");
  assert.notEqual(c.focus, "snapshot-delete-confirm", "dangerous action must not grab focus");
  geometry(c);
  return c;
}
async function assertAction() {
  await tap(ack);
  assert.equal((await confirm()).disabled, false);
  await tap(ok);
}
async function finished(listCount) {
  await until(async () => {
    const m = await metrics();
    if (m.listed !== listCount || m.activeForgets) return false;
    return evaluate('document.querySelector("#snapshot-delete-confirm").hidden && !document.querySelector("#snapshot-delete-cancel").disabled');
  }, "delete or post-delete refresh did not finish");
  const c = await confirm();
  assert(c.visible);
  return c;
}

async function layout(initial, data) {
  const lang = initial.lang;
  assert.equal(initial.cards, 85);
  assert.equal(initial.checks, 152);
  assert.equal(initial.histories, 67);
  assert.deepEqual(initial.sizeCalls, []);
  assert.equal(initial.clipped, 0);
  assert.match(initial.sizes[0], /2\.0 GB/);
  assert.match(initial.sizes[1], lang === "zh" ? /大小未知/ : /Size unknown/);
  assert.equal(initial.listed, 1);
  assert(initial.deleteVisible && !initial.deleteDisabled);
  count(initial, 85);
  await screen(data.id + "-picker");
  assert(initial.toolbarBottom <= initial.footerTop + 1, "sticky footer covers the selection controls");
  await tap(launchDelete);
  const c = data.confirm = await checkConfirm();
  assert.match(c.summary, /\b85\b/);
  assert.match(c.list, /com\.example\.gallery/);
  assert.match(c.list, /com\.example\.app84/);
  assert.match(c.list, /2026-12-29 09:05:00 UTC\+08:00/);
  assert(c.list.includes(initial.latest[0].snapshot_id.slice(0, 12)));
  assert.match(c.list, lang === "zh" ? /主空间/ : /Main space/);
  assert(c.scroll > 500, "85 selections must be reviewable in a scrollable area");
  const cancelRect = await call("point", close);
  const okRect = await call("point", ok, true);
  assert(cancelRect.height >= 40 && okRect.height >= 40, "confirmation buttons too small for touch");
  await screen(data.id + "-confirmation");
  await key("Enter");
  await tap(ok, true);
  assert.deepEqual((await metrics()).calls, []);
  assert((await confirm()).visible);
  await key("Escape");
  assert.equal((await confirm()).visible, false);
  const restored = data.afterCancel = await metrics();
  assert(restored.pickerVisible);
  count(restored, 85);
  assert.equal(restored.listed, 1);
  assert.deepEqual(restored.calls, []);
}

async function deleteAndRetry(initial, data) {
  const { latest, history } = initial;
  await tap("#rc-selnone");
  assert((await metrics()).deleteDisabled, "empty selection can open delete");
  await pick("gallery");
  await pick("calendar");
  const notes = await call("row", "com.example.notes");
  await tap(notes + " details summary");
  await until(async () => (await metrics()).sizeCalls.length, "history size lookup not started");
  assert.deepEqual((await metrics()).sizeCalls, [["cloud", history[2].snapshot]]);
  await tap(notes + " details" + inputCheckbox);
  await tap(notes + " details summary");
  count(await metrics(), 3);
  await tap(launchDelete);
  const c = data.confirm = await checkConfirm();
  assert.match(c.summary, /\b3\b/);
  for (const name of ["gallery", "calendar", "notes"]) assert(c.list.includes("com.example." + name));
  assert.doesNotMatch(c.list, /com\.example\.reader/);
  assert.match(c.list, /2026-12-28.*09:03/);
  await tap(ack);
  assert(!(await confirm()).disabled);
  await tap(close);
  count(await metrics(), 3);
  assert.deepEqual((await metrics()).calls, []);
  assert.equal((await metrics()).listed, 1);

  await tap(launchDelete);
  await checkConfirm();
  await assertAction();
  await until(async () => (await metrics()).activeForgets === 1, "no work after final confirmation");
  await key("Escape");
  await evaluate('document.querySelector("#snapshot-delete-confirm").click()');
  assert((await confirm()).visible, "Escape dismissed confirmation during deletion");
  const first = data.partialResult = await finished(2);
  assert.equal(first.title, await evaluate('I18N.t("ui_cloud_delete_finished")'));
  assert.match(first.text, /Calendar|日历/);
  assert.match(first.text, /locked|正在使用|已锁定|锁住|锁定/i);
  await screen(data.id + "-partial-result");
  await tap(close);
  const mid = data.afterPartial = await metrics();
  assert.deepEqual(mid.calls, [latest[0], latest[1], history[2]].map(args));
  assert.equal(mid.maxForgets, 1);
  assert.equal(mid.cards, 85);
  assert.equal(mid.checks, 150);
  assert.equal(mid.histories, 65);
  count(mid, 1);
  assert.deepEqual(mid.remaining, initial.remaining.filter(id => id !== latest[0].snapshot_id && id !== history[2].snapshot_id));
  const gallery = await call("row", "com.example.gallery");
  assert.match(await evaluate("document.querySelector(" + JSON.stringify(gallery) + ").textContent"), /2026-12-28.*09:05/);
  assert.equal(await evaluate("document.querySelector(" + JSON.stringify(gallery + checkbox) + ").checked"), false,
    "newly promoted latest was selected implicitly");
  assert.equal(mid.clipped, 0);
  await tap(launchDelete);
  const retry = await checkConfirm();
  assert.match(retry.summary, /\b1\b/);
  assert.match(retry.list, /com\.example\.calendar/);
  assert.doesNotMatch(retry.list, /com\.example\.gallery|com\.example\.notes/);
  await assertAction();
  await finished(3);
  await tap(close);
  const end = data.afterRetry = await metrics();
  assert.deepEqual(end.calls, [latest[0], latest[1], history[2], latest[1]].map(args));
  assert.deepEqual(end.remaining, mid.remaining.filter(id => id !== latest[1].snapshot_id));
  count(end, 0);
  assert.equal(end.checks, 149);
  assert.equal(end.cards, 85);
  assert.equal(end.histories, 64);
  assert(end.deleteDisabled && end.restoreDisabled);
  await screen(data.id + "-after-retry");
}

async function mixed(initial, data) {
  const { latest, history, clone, user, lang } = initial;
  assert.equal(initial.cards, 87);
  assert.equal(initial.checks, 154);
  count(initial, user ? 2 : 86);
  await tap("#rc-selnone");
  await pick("archives");
  let selected = await metrics();
  count(selected, 1);
  assert(!selected.deleteVisible || selected.deleteDisabled, "archives must not enable snapshot forget");
  assert(!selected.restoreDisabled, "archive remains restorable");

  const galleryClone = await call("row", "com.example.gallery", 0);
  const galleryOwner = await call("row", "com.example.gallery", 1);
  const ownerText = await evaluate("document.querySelector(" + JSON.stringify(galleryOwner) + ").textContent");
  assert.match(ownerText, lang === "zh" ? /主空间/ : /Main space/);
  await tap(galleryClone + checkbox);
  await tap(galleryOwner + " details summary");
  await tap(galleryOwner + " details" + inputCheckbox);
  selected = await metrics();
  count(selected, 3);
  assert(selected.restoreDisabled, "a snapshot from another space should never enter restore");
  await tap(launchDelete);
  const c = data.confirm = await checkConfirm();
  assert.match(c.summary, /\b2\b/);
  assert.match(c.list, /com\.example\.gallery/);
  assert.match(c.list, lang === "zh" ? /双开\s*\(999\)/ : /Dual apps\s*\(999\)/i);
  assert.match(c.list, lang === "zh" ? /主空间/ : /Main space/);
  assert.match(c.list, /2026-12-28.*09:05/);
  assert(c.list.includes(history[0].snapshot_id.slice(0, 12)));
  assert(!c.list.includes(latest[0].snapshot_id.slice(0, 12)));
  assert.doesNotMatch(c.list, /com\.example\.archives/);
  await screen(data.id + "-confirmation");
  await assertAction();
  await finished(2);
  await tap(close);
  const end = data.after = await metrics();
  assert.deepEqual(end.calls, [clone, history[0]].map(args));
  assert.equal(history[0].snapshot, latest[0].snapshot, "fixture should exercise shared short ID prefix");
  assert(end.remaining.includes(latest[0].snapshot_id), "unselected same-prefix snapshot disappeared");
  assert(!end.remaining.includes(clone.snapshot_id) && !end.remaining.includes(history[0].snapshot_id));
  count(end, 1);
  assert.equal(end.cards, 86);
  assert.equal(end.checks, 152);
  assert.match(end.text, /com\.example\.archives/);
  assert(!end.restoreDisabled && (!end.deleteVisible || end.deleteDisabled));
}

async function grouped(initial, data) {
  const { latest, history } = initial;
  await tap("#rc-selnone");
  await call("filter", "com.example.gallery");
  const gallery = await call("row", "com.example.gallery");
  await tap(gallery + checkbox);
  await tap(gallery + " details summary");
  await tap(gallery + " details" + inputCheckbox);
  await tap(launchDelete);
  const c = data.confirm = await checkConfirm();
  assert.match(c.summary, /\b2\b/);
  assert.equal((c.list.match(/com\.example\.gallery/g) || []).length, 1, "versions of an app were not grouped");
  assert(c.list.includes(await evaluate('I18N.t("ui_cloud_delete_group_count", { n: 2 })')));
  for (const date of ["2026-12-29", "2026-12-28"]) assert(c.list.includes(date));
  await assertAction();
  await finished(2);
  await tap(close);
  const end = data.after = await metrics();
  assert.deepEqual(end.calls, [latest[0], history[0]].map(args));
  assert.deepEqual(end.remaining, initial.remaining.filter(id => ![latest[0].snapshot_id, history[0].snapshot_id].includes(id)));
  count(end, 0);
  assert.doesNotMatch(end.text, /com\.example\.gallery/);
  await call("filter", "");
  const unfiltered = await metrics();
  assert.equal(unfiltered.cards, 84);
  assert.equal(unfiltered.checks, 150);
  count(unfiltered, 0);
}

async function refreshError(initial, data) {
  await tap("#rc-selnone");
  await pick("gallery");
  await tap(launchDelete);
  await checkConfirm();
  await assertAction();
  data.result = await finished(2);
  await tap(close);
  const end = data.afterRefreshError = await metrics();
  assert.deepEqual(end.calls, [args(initial.latest[0])]);
  assert(!end.remaining.includes(initial.latest[0].snapshot_id));
  assert.equal(end.checks, 0, "failed destination refresh left old entries visible");
  assert(!end.deleteVisible || end.deleteDisabled);
  assert.match(end.text, /timed out|timeout|超时/i);
  await tap("#rc-backups-close");
  await tap("#rc-backups-open");
  const reopened = data.reopened = await until(async () => {
    const m = await metrics();
    return m.checks === 151 && m.listed === 3 && m;
  }, "reopening after a failed refresh did not load the new list");
  count(reopened, 85);
  assert.equal(reopened.cards, 85);
}

async function empty(initial, data) {
  count(initial, 1);
  await tap(launchDelete);
  await checkConfirm();
  await assertAction();
  await finished(2);
  await tap(close);
  const end = data.after = await metrics();
  assert.deepEqual(end.calls, [args(initial.latest[0])]);
  assert.equal(end.checks, 0);
  assert.equal(end.cards, 0);
  count(end, 0);
  assert(!end.deleteVisible && !end.countVisible);
}

async function ambiguous(initial, data) {
  count(initial, 5);
  const notice = await evaluate('I18N.t("ui_cloud_delete_unavailable")');
  assert.equal(initial.text.split(notice).length, 2, "warn once about incomplete snapshot references");
  await tap(launchDelete);
  const c = await checkConfirm();
  assert.match(c.summary, /\b3\b/);
  assert.doesNotMatch(c.list, /com\.example\.(reader|app04)/);
  await assertAction();
  const result = data.result = await finished(2);
  assert.match(result.text, /Calendar/);
  assert.match(result.text, /Gallery/);
  assert.match(result.text, /could not read the response/i);
  assert.match(result.text, /root manager did not answer/i);
  assert.doesNotMatch(result.text, /response lost after removal/);
  await tap(close);
  const end = data.after = await metrics();
  assert.deepEqual(end.calls, initial.latest.map(args), "an unverified result must not retry automatically");
  count(end, 3);
  assert.equal(end.checks, 3);
  await tap(launchDelete);
  const retry = await checkConfirm();
  assert.match(retry.summary, /\b1\b/);
  assert.match(retry.list, /Gallery/);
  assert.doesNotMatch(retry.list, /Calendar/);
  await tap(close);
}

async function run(width, height, lang, theme, scenario, user = 0) {
  const id = [scenario, lang, theme, width, height, user].join("-");
  const data = { id };
  try {
    await cdp("Emulation.setDeviceMetricsOverride", { width, height, deviceScaleFactor: 1, mobile: true });
    await cdp("Page.navigate", { url: pathToFileURL(index).href + "?" + new URLSearchParams({ lang, theme, scenario, user }) });
    await until(() => evaluate('document.readyState === "complete" && !!window.probe'), "fixture did not load");
    await call("start");
    const initial = data.initial = await metrics();
    assert.equal(initial.lang, lang); assert.equal(initial.theme, theme); assert.equal(initial.user, user);
    await ({ layout, delete: deleteAndRetry, mixed, grouped, empty, ambiguous, "refresh-error": refreshError })[scenario](initial, data);
    const end = await metrics();
    assert.deepEqual(end.errors, []);
    assert.deepEqual(end.unexpected, [], "unexpected archive deletion or restore was started");
    console.log(id, "PASS");
  } catch (error) {
    data.error = error.stack;
    data.last = await metrics().catch(() => null);
    await screen(id + "-error").catch(() => {});
    console.error(id, "FAIL", error);
    process.exitCode = 1;
  } finally {
    if (output) fs.writeFileSync(path.join(output, id + ".json"), JSON.stringify(data, null, 2) + "\n");
  }
}

try {
  if (output) fs.mkdirSync(output, { recursive: true });
  fs.cpSync(source, webroot, { recursive: true });
  const translations = Object.fromEntries(["zh", "en"].map(lang => {
    const file = "lang/" + lang + ".json";
    return [file, JSON.parse(fs.readFileSync(path.join(webroot, file), "utf8"))];
  }));
  fs.writeFileSync(index, fs.readFileSync(index, "utf8").replace("</body>", '<script src="fixture.js"></script></body>'));
  fs.writeFileSync(path.join(webroot, "fixture.js"), "(" + installFixture + ")(" + JSON.stringify(translations) + ");");
  startBrowser();
  const { targetId } = await cdp("Target.createTarget", { url: "about:blank" });
  sessionId = (await cdp("Target.attachToTarget", { targetId, flatten: true })).sessionId;
  await cdp("Emulation.setTimezoneOverride", { timezoneId: "Asia/Shanghai" });
  await cdp("Emulation.setTouchEmulationEnabled", { enabled: true });
  for (const [width, height] of [[320, 480], [360, 740], [412, 915]]) {
    for (const lang of ["zh", "en"]) for (const theme of ["light", "dark"]) await run(width, height, lang, theme, "layout");
  }
  await run(360, 740, "zh", "dark", "delete");
  await run(320, 480, "en", "light", "delete");
  await run(360, 740, "zh", "light", "mixed", 0);
  await run(320, 480, "en", "dark", "mixed", 999);
  await run(360, 740, "en", "dark", "grouped");
  await run(360, 740, "en", "dark", "refresh-error");
  await run(360, 740, "zh", "dark", "empty");
  await run(360, 740, "en", "light", "ambiguous");
} finally {
  if (browser) {
    await cdp("Browser.close").catch(() => browser.kill());
    await sleep(250);
  }
  fs.rmSync(tmp, { recursive: true, force: true });
}
