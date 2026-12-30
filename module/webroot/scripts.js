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
"use strict";

// Theme, interface scale and accent are provided by the shared shell (window.Shell,
// shell.js, loaded just before this file). This module keeps its own Settings UI and
// aliases the shell behaviors under the names its call sites already use.
var getTheme = Shell.getTheme, applyTheme = Shell.applyTheme, effectiveTheme = Shell.effectiveTheme,
    getAccent = Shell.getAccent, applyAccent = Shell.applyAccent;

var MOD = "/data/adb/modules/vdbackup";
var COMPANION_PKG = "ru.vd171.vdbackup";
var HMA_OSS_PKG = "org.frknkrc44.hma_oss";
var DRIVE_CONSENT_CODES = ["ERR_DRIVE_CONSENT", "ERR_NO_CONSENT", "ERR_CONSENT_REQUIRED", "ERR_CONSENT_DENIED"];

// --- shell / root bridge ------------------------------------------------
function shq(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'"; }
function b64(s) { return btoa(unescape(encodeURIComponent(String(s)))); }

// ksu.exec can hold the page until the command ends, so commands in a row would freeze it for their whole sum.
// Let one frame through before each: a tap or a scroll is served in between. The timer covers a hidden page,
// where no frame ever comes.
function afterPaint(fn) {
  var ran = false, go = function () { if (ran) return; ran = true; clearTimeout(t); fn(); };
  var t = setTimeout(go, 100);
  requestAnimationFrame(function () { setTimeout(go, 0); });
}
function execCommand(cmd, timeoutMs) {
  return new Promise(function (resolve, reject) {
    try {
      var done = false, tmr = null;
      var cb = "__vdb_cb_" + Math.random().toString(36).slice(2);
      window[cb] = function (errno, stdout, stderr) {
        if (done) return; done = true;
        if (tmr) clearTimeout(tmr);
        delete window[cb];
        resolve({ errno: errno, stdout: stdout || "", stderr: stderr || "" });
      };
      if (window.ksu && typeof ksu.exec === "function") {
        // Client-side backstop: the exec bridge is single-threaded, so a backend call that never
        // returns would wedge every later call (app list, icons, nav). The network verbs already
        // bound themselves server-side; this catches a truly stuck bridge. On expiry resolve with a
        // timeout result and neuter the callback so a late native fire is swallowed, not thrown.
        afterPaint(function () {
          if (timeoutMs > 0) tmr = setTimeout(function () {
            if (done) return; done = true;
            window[cb] = function () { delete window[cb]; };
            resolve({ errno: 124, stdout: "", stderr: "timeout" });
          }, timeoutMs);
          // the manager runs commands with umask 0: nothing written from here may be writable by everyone
          try { ksu.exec("umask 022; " + cmd, "{}", cb); } catch (e) { done = true; delete window[cb]; reject(e); }
        });
      } else reject(new Error("ksu.exec unavailable"));
    } catch (e) { reject(e); }
  });
}

// The root manager accepts a command string with no separate stdin. Both
// encoders use the same one-use CE key and authenticate the verb as GCM AAD.
async function sealWebCrypto(subtle, spki, verb, json, random) {
  var encode = new TextEncoder();
  var rsa = await subtle.importKey("spki", Uint8Array.from(spki, function (c) {
    return c.charCodeAt(0);
  }), { name: "RSA-OAEP", hash: "SHA-256" }, false, ["encrypt"]);
  var key = random.subarray(0, 32), iv = random.subarray(32, 44);
  var aes = await subtle.importKey("raw", key, "AES-GCM", false, ["encrypt"]);
  var wrapped = await subtle.encrypt("RSA-OAEP", rsa, key);
  var ciphertext = await subtle.encrypt({
    name: "AES-GCM", iv: iv, additionalData: encode.encode(verb)
  }, aes, encode.encode(json));
  function bytes64(buffer) {
    var bytes = new Uint8Array(buffer), out = "";
    for (var i = 0; i < bytes.length; i += 8192) {
      out += String.fromCharCode.apply(null, bytes.subarray(i, i + 8192));
    }
    return btoa(out);
  }
  return [bytes64(wrapped), bytes64(iv), bytes64(ciphertext)];
}

// Load the bundled library only for WebViews that need it. Share the load
// across concurrent requests, but allow a later retry after a load error.
var forgeLoad;
function loadCredentialForge() {
  if (!forgeLoad) {
    forgeLoad = new Promise(function (resolve, reject) {
      var script = document.createElement("script");
      script.src = "vendor/forge.min.js";
      script.onload = function () { if (window.forge) resolve(window.forge); else reject(); };
      script.onerror = reject;
      document.head.appendChild(script);
    }).catch(function (e) { forgeLoad = null; throw e; });
  }
  return forgeLoad;
}

// getRandomValues is often present even when subtle is restricted. If the
// entire API is absent, use KernelSU's native file bridge. Never put key
// material in an exec command or its output, or use a weak JS PRNG.
function credentialRandom(crypto) {
  var size = 32 + 12 + 32; // AES-256 key, GCM IV, independent SHA-256 OAEP seed
  if (crypto && typeof crypto.getRandomValues === "function") {
    try {
      var bytes = crypto.getRandomValues(new Uint8Array(size));
      if (bytes.length === size) return bytes;
    } catch (e) { /* try KernelSU */ }
  }
  if (window.ksu && typeof window.ksu.io === "function") {
    var stream = window.ksu.io().FileInputStream(), id = stream.open("/dev/urandom");
    if (id) {
      try {
        var random = atob(stream.read(id, size));
        if (random.length === size) return Uint8Array.from(random, function (c) { return c.charCodeAt(0); });
      } finally { stream.close(id); }
    }
  }
  throw new Error("Secure random source unavailable");
}

async function sealWithForge(spki, verb, json, bytes) {
  var forge = await loadCredentialForge();
  var rsa = forge.pki.publicKeyFromAsn1(forge.asn1.fromDer(spki));
  if (rsa.n.bitLength() !== 2048) throw new Error("Invalid public key");
  var random = String.fromCharCode.apply(null, bytes), key = random.slice(0, 32), iv = random.slice(32, 44);
  var wrapped = rsa.encrypt(key, "RSA-OAEP", {
    md: forge.md.sha256.create(), mgf1: { md: forge.md.sha256.create() }, seed: random.slice(44)
  });
  var cipher = forge.cipher.createCipher("AES-GCM", key);
  cipher.start({ iv: iv, additionalData: forge.util.encodeUtf8(verb), tagLength: 128 });
  cipher.update(forge.util.createBuffer(json, "utf8"));
  if (!cipher.finish()) throw new Error("Encryption failed");
  return [btoa(wrapped), btoa(iv), btoa(cipher.output.getBytes() + cipher.mode.tag.getBytes())];
}

async function sealedRequest(verb, json) {
  var crypto = window.crypto, random = credentialRandom(crypto);
  var ticket = await helper("credential-key", undefined, false, 18000);
  if (ticket && ticket.ok === false) return ticket;
  if (!ticket || ticket.ok !== true || !/^[a-f0-9-]{36}$/.test(ticket.id) || !ticket.key) {
    return { ok: false, code: "ERR_CREDENTIAL_KEY" };
  }
  var spki = atob(ticket.key), fields;
  // Fall back only during local encryption. A rejected ticket or submitted
  // command must never trigger another dispatch of a sensitive operation.
  try {
    if (crypto && crypto.subtle) fields = await sealWebCrypto(crypto.subtle, spki, verb, json, random);
  } catch (e) { /* Some WebViews expose subtle but reject RSA-OAEP or AES-GCM. */ }
  if (!fields) fields = await sealWithForge(spki, verb, json, random);
  return ["sealed", ticket.id].concat(fields).join(":");
}

// raw=true sends a plain opid encoded in Base64 (progress/cancel only).
function helper(verb, args, raw, timeoutMs) {
  var input = args === undefined ? "" : raw ? String(args) : JSON.stringify(args);
  var sensitive = args && !raw && (args.password || args.batch_password || args.repo ||
    verb === "remote-add" || verb === "telegram-sign-in" || verb === "telegram-send-code");
  var request = sensitive ? sealedRequest(verb, input).catch(function () {
    return { ok: false, code: "ERR_CREDENTIAL_BRIDGE" };
  }) : Promise.resolve(input ? b64(input) : "");
  return request.then(function (arg) {
    if (typeof arg !== "string") return arg;
    var cmd = "sh " + MOD + "/scripts/helper.sh " + verb + " " + shq(arg);
    return execCommand(cmd, timeoutMs).then(function (r) {
      if (r.errno === 124 && verb === "ping") return { ok: false, crypto_ok: false, crypto_code: "ERR_CRYPTO_TIMEOUT" };
      if (r.errno === 124 && verb === "credential-key") return { ok: false, code: "ERR_CREDENTIAL_KEY" };
      if (r.errno === 124) return { ok: false, code: "ERR_DEST_TIMEOUT" };
      try { return JSON.parse(r.stdout); }
      catch (e) { return { ok: false, code: "ERR_PARSE" }; }
    }, function () { return { ok: false, code: "ERR_BRIDGE" }; });
  });
}

function errMsg(r) {
  var code = r && r.code;
  if (code && code !== "ERR_NONE") {
    var key = "msg_err_" + String(code).replace(/^ERR_/, "").toLowerCase();
    var s = I18N.t(key);
    if (s !== key) {
      if (/^ERR_CRYPTO_/.test(code) && code !== "ERR_CRYPTO_PASS" && /^op-[0-9]+-[0-9]+(-[a-z0-9]+)?$/.test(r.opid)) {
        return s + " (" + r.opid + ")";
      }
      if (code === "ERR_BASE_IN_USE" && r.message) return s + "\n" + r.message;
      return s;
    }
  }
  if (r && r.message) return r.message;
  // a code with no text of its own is still named, so a report can say which one it was
  return I18N.t("msg_err_generic") + ((code && code !== "ERR_NONE") ? " (" + code + ")" : "");
}

// --- UI helpers ---------------------------------------------------------
function $(sel, root) { return (root || document).querySelector(sel); }
function el(tag, cls, text) { var e = document.createElement(tag); if (cls) e.className = cls; if (text != null) e.textContent = text; return e; }
// set a <select> from code: keeps the themed trigger in step, and keeps a stored value the list does not offer
function setSel(sel, value) {
  if (!sel) return;
  value = String(value == null ? "" : value);
  if (value && !Array.prototype.some.call(sel.options, function (o) { return o.value === value; })) {
    var o = el("option", null, value); o.value = value; sel.appendChild(o);
  }
  sel.value = value;
  if (typeof csSync === "function") csSync(sel);
}
// say why a dialog refused, where the user can see it: the message may sit far above the button just pressed
function dialogErr(box, msg) { box.textContent = msg; if (msg && box.scrollIntoView) box.scrollIntoView({ block: "center" }); }
// a list that could not be read must say so, never pass for an empty one
function listFail(ul, r) {
  if (!ul) return;
  var row = el(ul.tagName === "UL" ? "li" : "div", "muted list-fail", errMsg(r));
  row._fail = r;   // kept so a language change can translate the message
  ul.innerHTML = ""; ul.appendChild(row);
}
// a short status that can stay on screen: a string is an i18n key, an object a failed reply, null means "not known yet".
// Either way a language change translates it.
function setState(e, v) {
  if (!e) return;
  var key = typeof v === "string";
  if (key) e.setAttribute("data-i18n", v); else e.removeAttribute("data-i18n");
  e.classList.toggle("list-fail", !key && v !== null);
  e._fail = key ? null : v;
  e.textContent = key ? I18N.t(v) : (v === null ? "-" : errMsg(v));
}
// a failed read is an error, never "not set"
function passState(e, r, field) { setState(e, r && r.ok ? (r[field] ? "settings_gpass_set" : "settings_gpass_unset") : (r || {})); }
function listFailed(ul) { return !!(ul && ul.querySelector(".list-fail")); }
// make a row's text area reachable and operable from the keyboard (touch keeps the whole row)
function rowAction(li, grow, fn) {
  li.classList.add("tappable"); li.onclick = fn;
  grow.tabIndex = 0; grow.setAttribute("role", "button");
  grow.onkeydown = function (e) {
    if (e.target !== grow || (e.key !== "Enter" && e.key !== " ")) return;
    e.preventDefault(); fn(e);
  };
}
// Wrap the whole group under the description before splitting individual actions.
function actionGroup(buttons) {
  var group = el("div", "row-actions");
  buttons.forEach(function (b) { group.appendChild(b); });
  return group;
}
// A passphrase that protects a NEW backup is typed twice: a typo would make it impossible to open. The second
// field follows the first one (shown, hidden and cleared with it); wanted() says whether this use creates one.
function passTwice(input, wanted) {
  var two = el("input"); two.type = "password"; two.id = input.id + "2"; two.autocomplete = "new-password"; two.spellcheck = false;
  two.setAttribute("autocapitalize", "off"); two.setAttribute("data-i18n-ph", "settings_pass_confirm_ph"); two.placeholder = I18N.t("settings_pass_confirm_ph");
  two.setAttribute("aria-label", two.placeholder);
  input.parentNode.insertBefore(two, input.nextSibling);
  input._two = two; input._wanted = wanted;
  two.onkeydown = function (e) { if (input.onkeydown) input.onkeydown(e); };   // Enter works from either field
  var sync = function () { two.hidden = input.hidden || !wanted(); two.value = ""; };
  new MutationObserver(sync).observe(input, { attributes: true, attributeFilter: ["hidden"] });
  input._syncTwo = sync; sync();
}
function passMatches(input) {   // false = told the user, stay in the dialog
  var two = input._two;
  if (!two || input.hidden || !input._wanted() || two.value === input.value) return true;
  showToast(I18N.t("settings_pass_mismatch")); two.focus(); return false;
}
function debounce(fn, ms) { var t; return function () { clearTimeout(t); t = setTimeout(fn, ms); }; }

// Assigning .value fires no change event. Repaint the control immediately,
// without treating a config load or a validation rollback as a user edit.
function setSelectValue(sel, value, fallback) {
  if (!sel) return;
  sel.value = value == null ? "" : value;
  if (sel.selectedIndex < 0 && sel.options.length) sel.value = fallback || sel.options[0].value;
  if (sel._segSync) sel._segSync();
  else if (typeof csSync === "function") csSync(sel);
}

// pill badge on the semantic status scale (ok/info/warn/err, or accent when none)
function statusBadge(kind, text) { return el("span", "badge" + (kind ? " " + kind : ""), text); }

// brief, non-blocking confirmation toast (reused by tap-to-copy)
function showToast(msg) {
  var t = $("#copy-toast");
  if (!t) { t = el("div", "copy-toast"); t.id = "copy-toast"; document.body.appendChild(t); }
  t.textContent = msg;
  void t.offsetWidth;   // restart the transition if a toast is already showing
  t.classList.add("show");
  clearTimeout(t._timer);
  t._timer = setTimeout(function () { t.classList.remove("show"); }, 1600);
}
// clipboard write with a graceful fallback: the KSU/APatch/Magisk webview may not
// expose the async Clipboard API, so fall back to a hidden textarea + execCommand.
// Never throws; a failed copy simply shows no toast.
function fallbackCopy(str) {
  try {
    var ta = document.createElement("textarea");
    ta.value = str; ta.setAttribute("readonly", "");
    ta.style.position = "fixed"; ta.style.top = "-1000px"; ta.style.opacity = "0";
    document.body.appendChild(ta); ta.focus(); ta.select();
    var ok = false; try { ok = document.execCommand("copy"); } catch (e) {}
    document.body.removeChild(ta);
    return ok;
  } catch (e) { return false; }
}
function copyText(str) {
  str = String(str == null ? "" : str);
  var done = function () { showToast(I18N.t("ui_copied")); };
  try {
    if (navigator.clipboard && navigator.clipboard.writeText) {
      navigator.clipboard.writeText(str).then(done, function () { if (fallbackCopy(str)) done(); });
      return;
    }
  } catch (e) {}
  if (fallbackCopy(str)) done();
}
function copyIcon() {
  var span = el("span", "cp-ic");
  span.setAttribute("aria-hidden", "true");
  span.innerHTML = '<svg viewBox="0 0 24 24"><rect x="9" y="9" width="11" height="11" rx="2"/><path d="M5 15V5a2 2 0 0 1 2-2h10"/></svg>';
  return span;
}
// tap-to-copy InfoRow: monospace value + copy affordance, keyboard-accessible
function copyRow(k, v) {
  var row = el("div", "kv copyable");
  row.tabIndex = 0; row.setAttribute("role", "button");
  row.setAttribute("aria-label", k + ": " + v);
  row.setAttribute("title", I18N.t("ui_copy"));
  row.appendChild(el("span", "k", k));
  var val = el("span", "v");
  val.appendChild(el("span", "ct", String(v)));
  val.appendChild(copyIcon());
  row.appendChild(val);
  row.onclick = function () { copyText(v); };
  row.onkeydown = function (e) { if (e.key === "Enter" || e.key === " ") { e.preventDefault(); copyText(v); } };
  return row;
}

// --- VDLU flashless updater bridge --------------------------------------
// Adapts execCommand to the contract the vendored vdlu.js widget expects (resolve
// stdout on rc 0, reject otherwise) and drives the engine in MOD/vdlu via the
// Tier-2 state dir /data/adb/vdbackup/vdlu. The widget renders its own toast,
// reboot banner and the "Updates" panel; it is a no-op if the build omits vdlu.js.
var VDLU_STATE_DIR = "/data/adb/vdbackup/vdlu";
var _vdluReady = false, _vdluPanelMounted = false;
function vdluExec(cmd) {
  return execCommand(cmd).then(function (r) {
    if (r.errno === 0) return r.stdout;
    throw new Error(r.stderr || r.stdout || ("rc=" + r.errno));
  });
}
// VDLU panel translations: the active language's dict is loaded on demand from
// vdlu-i18n/<lang>.js (sets window.VDLU_I18N_<UPPER>), passed to VDLU.init({i18n}).
// English is the widget's built-in default; a missing/failed file falls back to it.
function loadVdluI18n(lang) {
  return new Promise(function (resolve) {
    if (!lang || lang === "en") return resolve(null);
    var file = (lang === "pt") ? "pt-BR" : lang;
    var g = "VDLU_I18N_" + file.toUpperCase().replace(/-/g, "_");
    if (typeof window[g] !== "undefined") return resolve(window[g]);
    var s = document.createElement("script");
    s.src = "vdlu-i18n/" + file + ".js";
    s.onload = function () { resolve((typeof window[g] !== "undefined") ? window[g] : null); };
    s.onerror = function () { resolve(null); };
    document.head.appendChild(s);
  });
}
var _vdluInit = false;
function initVdlu() {
  if (_vdluReady || !window.VDLU) return;
  _vdluReady = true;
  loadVdluI18n(currentUiLang()).then(function (dict) {
    var opts = { exec: vdluExec, moduleDir: MOD, vdluDir: VDLU_STATE_DIR, modid: "vdbackup", module: "VDBackup" };
    if (dict) opts.i18n = dict;
    VDLU.init(opts); _vdluInit = true;
    VDLU.onWebUIOpen().catch(function () {});
  });
}
function openUpdatesPanel() {
  if (!window.VDLU) return;
  initVdlu();
  if (!_vdluPanelMounted) { _vdluPanelMounted = true; VDLU.mountUpdatesPanel("vdlu-updates"); }
}

function switchTab(name) {
  // Flush the debounced edit before a quick return can reload the old config.
  if (_setSaveT && name !== "settings") saveSettings();
  if (name !== "dests" && curTabId() === "dests") {
    if (editingDest) fillDestForm(null);
    else resetRemoteForm();
  }
  document.querySelectorAll(".tab").forEach(function (t) { t.classList.toggle("active", t.dataset.tab === name); });
  document.querySelectorAll(".panel").forEach(function (p) { p.classList.toggle("active", p.id === name); });
  if (name === "apps") { loadOverview(); loadBackupIndex(); }
  if (name === "backups") ensureBackups();
  if (name === "dests") { loadDests(); recoverPendingAuth(); }
  if (name === "settings") loadSettings();
  if (name === "schedule") loadSchedule();
  if (name === "updates") openUpdatesPanel();
  if (name === "log") openLog();
}

// Back-button navigation: a back press closes an open dialog, else returns to the
// previous tab, and only closes the WebUI from the Apps tab with nothing open. A
// re-armed sentinel history entry intercepts back; a tab stack tracks order. Dialogs
// are tracked by open/closed state, not history, so closing one never desyncs the stack.
var _tabStack = ["apps"];
function curTabId() { var p = document.querySelector(".panel.active"); return p ? p.id : "apps"; }
function openModalEl() {
  // The topmost open modal is the one a back press should close. Pick it by effective z-index, not
  // DOM order: a confirm/alert (#msg-modal, z-index 70) floats above a base modal (z-index 60) even
  // when it sits earlier in the DOM, so plain DOM order would close the underlying one by mistake.
  var ms = document.querySelectorAll(".modal"), top = null, topZ = -1;
  for (var i = 0; i < ms.length; i++) {
    if (ms[i].hidden) continue;
    var z = parseInt(getComputedStyle(ms[i]).zIndex, 10); if (isNaN(z)) z = 0;
    if (z >= topZ) { topZ = z; top = ms[i]; }   // >= so an equal-z element later in the DOM (painted last) wins
  }
  return top;
}
// Each dialog's own way out. Back and Esc press it, so handlers run, passwords are cleared and the promise
// behind the dialog settles, exactly as if the user had tapped it.
var MODAL_EXIT = {
  "pw-modal": "pw-cancel", "msg-modal": "msg-cancel", "info-modal": "info-close", "cfg-import-modal": "cfg-import-close",
  "appbk-modal": "appbk-close", "backup-modal": "backup-cancel", "appitems-modal": "appitems-cancel",
  "sysmount-modal": "sysmount-cancel", "mount-hide-modal": "mount-hide-dismiss", "is-modal": "is-cancel",
  "dir-modal": "dir-cancel", "prov-modal": "prov-close", "special-modal": "special-cancel", "pathbk-modal": "pb-cancel",
  "adb-modal": "adb-cancel", "tg-login": "tg-cancel", "tg-backups": "tg-backups-close", "rc-backups": "rc-backups-close",
  "snapshot-delete-modal": "snapshot-delete-cancel"
};
function dismissModal(m) {
  var b = document.getElementById(MODAL_EXIT[m.id] || "");
  if (b && b.style.display === "none") b = $("#msg-ok");   // a plain alert only has OK
  if (!b) { m.hidden = true; return; }
  if (!b.disabled) b.click();                              // disabled = an action is running: stay open
}
function modalFocusables(m) {
  return Array.prototype.filter.call(m.querySelectorAll("button, input, select, textarea, a[href], [tabindex]"), function (e) {
    return !e.disabled && e.tabIndex >= 0 && e.getClientRects().length > 0;
  });
}
// Esc closes the top dialog, Tab stays inside it, and focus goes in when it opens and back out when it closes.
function setupDialogs() {
  var back = [];
  document.addEventListener("keydown", function (e) {
    var m = openModalEl(); if (!m) return;
    if (e.key === "Escape") { e.preventDefault(); dismissModal(m); return; }
    if (e.key !== "Tab" || (e.target.closest && e.target.closest(".cs-panel"))) return;
    var f = modalFocusables(m); if (!f.length) return;
    var first = f[0], last = f[f.length - 1], cur = document.activeElement;
    if (!m.contains(cur)) { e.preventDefault(); first.focus(); }
    else if (e.shiftKey && (cur === first || cur === m.firstElementChild)) { e.preventDefault(); last.focus(); }
    else if (!e.shiftKey && cur === last) { e.preventDefault(); first.focus(); }
  });
  document.querySelectorAll(".modal").forEach(function (m) {
    var card = m.querySelector(".modal-card"); if (card) card.tabIndex = -1;
    var open = !m.hidden;
    new MutationObserver(function () {
      if (open === !m.hidden) return;
      open = !m.hidden;
      if (open) {
        if (!m.contains(document.activeElement)) { back.push({ m: m, el: document.activeElement }); if (card) card.focus(); }
        return;
      }
      for (var i = back.length - 1; i >= 0; i--) if (back[i].m === m) {
        var to = back.splice(i, 1)[0].el;
        if (to && to.isConnected && to !== document.body && to.getClientRects().length) to.focus();
        break;
      }
    }).observe(m, { attributes: true, attributeFilter: ["hidden"] });
  });
}
function navTab(name) {   // forward tab navigation (nav bar + swipe)
  if (!name || name === curTabId()) return;
  _tabStack.push(name);
  switchTab(name);
}
function setupBackNav() {
  history.pushState({ vdb: 1 }, "");   // sentinel
  window.addEventListener("popstate", function () {
    var m = openModalEl();
    if (m) { dismissModal(m); history.pushState({ vdb: 1 }, ""); return; }   // close dialog, re-arm
    if (_tabStack.length > 1) {
      _tabStack.pop();
      switchTab(_tabStack[_tabStack.length - 1]);                            // previous tab
      history.pushState({ vdb: 1 }, "");                                     // re-arm
      return;
    }
    history.back();   // Apps tab, nothing open -> let the WebUI close
  });
}

// --- users --------------------------------------------------------------
var USERS = [];
var activeUser = 0;
function loadUsers() {   // returns a promise that settles once the app list request has
  return helper("list-users").then(function (r) {
    // no answer is not "one user": keep who was active instead of quietly moving to the owner's apps
    var known = !!(r && r.users && r.users.length);
    if (known) USERS = r.users;
    var sel = $("#user-sel"), field = $("#user-field");
    if (sel && known) {
      sel.innerHTML = "";
      USERS.forEach(function (u) {
        var o = document.createElement("option");
        o.value = u.id;
        o.textContent = u.name + " (" + u.id + ")";
        sel.appendChild(o);
      });
      if (!USERS.some(function (u) { return (u.id | 0) === activeUser; })) activeUser = 0;
      setSelectValue(sel, activeUser);
      activeUser = sel.value | 0;
      if (field) field.hidden = USERS.length <= 1;
    }
    if (curTabId() === "schedule") {
      buildJobUsers($("#job-users-field").hidden ? editingJob : { users: selectedJobUsers() });
    }
    return loadApps().then(loadBackupIndex);
  });
}
function changeUser() {
  activeUser = this.value | 0; CFG.user = activeUser;
  // A batch selection belongs to one profile. Drop the old rows and their
  // selections immediately, before another tab or a late reply can reuse them.
  APPS = []; BACKUPS = []; backupsLoaded = false;
  buildTagChips(); setSelectMode(false); setBkSelectMode(false);
  loadApps().then(loadBackupIndex); loadOverview();
}

// --- apps ---------------------------------------------------------------
var APPS = [];
// lazy app icons: row renders immediately with a letter placeholder; the real
// icon loads on scroll into view, is cached in localStorage, and fills in async.
var iconObserver = ("IntersectionObserver" in window) ? new IntersectionObserver(function (entries, obs) {
  entries.forEach(function (e) { if (e.isIntersecting) { obs.unobserve(e.target); loadIcon(e.target); } });
}, { rootMargin: "200px" }) : null;
function setIcon(ic, b64) {
  ic.style.backgroundImage = "url(data:image/png;base64," + b64 + ")";
  ic.style.backgroundSize = "cover"; ic.textContent = "";
}
function iconKey(pkg, vc) { return "vdb_ic:" + pkg + ":" + vc; }
// store an icon; when the quota is full drop every cached icon and try once more (they are fetched again on demand)
function putIcon(key, val) {
  try { localStorage.setItem(key, val); return; } catch (e) {}
  try {
    for (var i = localStorage.length - 1; i >= 0; i--) { var k = localStorage.key(i); if (/^vdb_b?ic:/.test(k || "")) localStorage.removeItem(k); }
    localStorage.setItem(key, val);
  } catch (e) {}
}
function cacheIcon(pkg, vc, b64) {
  try {
    var prefix = "vdb_ic:" + pkg + ":", key = prefix + vc;
    for (var i = localStorage.length - 1; i >= 0; i--) {   // evict stale versions of this app
      var k = localStorage.key(i);
      if (k && k.indexOf(prefix) === 0 && k !== key) localStorage.removeItem(k);
    }
    putIcon(key, b64);
  } catch (e) {}
}
// Icon loading is batched: many icons render in ONE helper call (one app_process)
// instead of one process per icon. Cache hits are instant.
var _iconQ = [], _iconTimer = null, ICON_BATCH = 40;
function loadIcon(ic) {
  var pkg = ic.dataset.pkg;
  if (!pkg) { if (ic.dataset.bref) loadBackupIcon(ic, ic.dataset.bref); return; }
  var vc = ic.dataset.vc || "0", cached = null;
  try { cached = localStorage.getItem(iconKey(pkg, vc)); } catch (e) {}
  if (cached) { setIcon(ic, cached); return; }
  _iconQ.push({ ic: ic, pkg: pkg, vc: vc });
  if (_iconQ.length >= ICON_BATCH) flushIcons();
  else if (!_iconTimer) _iconTimer = setTimeout(flushIcons, 120);
}
function flushIcons() {
  if (_iconTimer) { clearTimeout(_iconTimer); _iconTimer = null; }
  if (!_iconQ.length) return;
  var batch = _iconQ.splice(0, ICON_BATCH);
  var items = batch.map(function (e) { return { package: e.pkg, vc: e.vc }; });
  helper("icons", { user: activeUser, items: items }).then(function (r) {
    var map = (r && r.icons) ? r.icons : {};
    batch.forEach(function (e) {
      var b64 = map[e.pkg];
      if (b64) { cacheIcon(e.pkg, e.vc, b64); setIcon(e.ic, b64); }
    });
  });
  if (_iconQ.length) _iconTimer = setTimeout(flushIcons, 0);   // drain remaining
}
var selectMode = false;
var selected = {};   // package -> {package,label} while in select mode
function appFilter() { var e = $("#app-filter"); return e ? e.value : "user"; }
function appSort() { var e = $("#app-sort"); return e ? e.value : "name"; }
function appBackupFilter() { var e = $("#app-backup-filter"); return e ? e.value : "any"; }
// pick: for the pickers, which ignore the Apps tab filters. { blocked: true } also lists excluded apps, and
// keep(pkg) always lists an app that already carries a setting, so a choice can never hide from its own editor.
function visibleApps(filter, ignoreTag, pick) {
  var q = (filter || "").toLowerCase(), f = appFilter();
  var list = APPS.filter(function (a) {
    if (pick && pick.keep && pick.keep(a.package)) return true;
    if (f === "user" && a.system) return false;
    if (f === "system" && !a.system) return false;
    // apps excluded from auto/scheduled backups are hidden from the manual list too, unless
    // "show excluded" is on (so a one-off manual backup of an excluded app is still possible).
    if (!(pick && pick.blocked) && isBlocked(a.package) && !($("#app-show-excluded") && $("#app-show-excluded").checked)) return false;
    if (!ignoreTag && tagFilters.length && !appTags(a.package).some(function (t) { return tagFilters.indexOf(t) >= 0; })) return false;
    var _bf = pick ? "any" : appBackupFilter();
    if (_bf !== "any") {
      var _bv = backupIndex[a.package], _has = _bv != null;
      if (_bf === "none" && _has) return false;
      if (_bf === "has" && !_has) return false;
      if (_bf === "updated" && !(_has && _bv > 0 && (a.versionCode || 0) > _bv)) return false;
    }
    return !q || a.package.toLowerCase().indexOf(q) >= 0 || (a.label || "").toLowerCase().indexOf(q) >= 0;
  });
  return sortApps(list);
}
function sortApps(list) {
  var byName = appSort() === "name";
  list.sort(function (x, y) {
    var a = byName ? (x.label || x.package) : x.package, b = byName ? (y.label || y.package) : y.package;
    return a.toLowerCase().localeCompare(b.toLowerCase());
  });
  return list;
}
var _appsReady = false;   // until the first list arrives, "loading" stays up instead of an empty page
function renderApps(filter) {
  if (!_appsReady) return;
  var ul = $("#applist");
  if (iconObserver) Array.prototype.forEach.call(ul.querySelectorAll(".app-ic"), function (ic) { iconObserver.unobserve(ic); });   // drop only THIS list's rows, not other lists' pending icons
  ul.innerHTML = "";
  _iconQ = [];   // drop icon requests for the previous (now-removed) rows
  visibleApps(filter).forEach(function (a) {
    var li = el("li", "row");
    var ic = el("div", "app-ic", (a.label || a.package).charAt(0).toUpperCase());
    ic.dataset.pkg = a.package;
    ic.dataset.vc = (a.versionCode != null) ? String(a.versionCode) : "0";
    var grow = el("div", "grow");
    grow.appendChild(el("div", "name", a.label || a.package));
    grow.appendChild(el("div", "pkg", a.package));
    var _ts = appTags(a.package);
    if (_ts.length) { var tb = el("div", "tags"); _ts.forEach(function (t) { tb.appendChild(tagChip(t)); }); grow.appendChild(tb); }
    var _nt = appNote(a.package);
    if (_nt) grow.appendChild(el("div", "app-note", _nt));
    // backup-state badge: green "backed up" when a saved backup is current, amber "updated" when the
    // installed version is newer than the newest backup (so it is due for a fresh one). No badge = none.
    var _bv = backupIndex[a.package];
    if (_bv != null) {
      var _up = _bv > 0 && (a.versionCode || 0) > _bv;   // a mirror backup has no version (index 0): show "backed up", never a false "updated"
      var _bd = el("span", "badge " + (_up ? "warn" : "ok"));
      _bd.appendChild(el("span", "dot"));
      _bd.appendChild(document.createTextNode(I18N.t(_up ? "badge_updated" : "badge_backed_up")));
      _bd.title = I18N.t(_up ? "badge_updated_t" : "badge_backed_up_t");
      grow.appendChild(_bd);
    }
    if (selectMode) {
      var cb = el("input", "selbox"); cb.type = "checkbox"; cb.checked = !!selected[a.package];
      cb.onclick = function (e) { e.stopPropagation(); toggleSel(a, cb.checked); li.classList.toggle("sel", cb.checked); };
      li.appendChild(cb); li.appendChild(ic); li.appendChild(grow);
      li.classList.add("tappable"); if (selected[a.package]) li.classList.add("sel");
      li.onclick = function () { cb.checked = !cb.checked; toggleSel(a, cb.checked); li.classList.toggle("sel", cb.checked); };
    } else {
      var btn = el("button", "btn go small", I18N.t("backup"));
      btn.onclick = function (e) { e.stopPropagation(); startBackup(a.package, a.label); };
      li.appendChild(ic); li.appendChild(grow); li.appendChild(btn);
      rowAction(li, grow, function () { openAppBackups(a.package, a.label || a.package); });
    }
    ul.appendChild(li);
    if (iconObserver) iconObserver.observe(ic); else loadIcon(ic);
  });
  // "Back up tag" is offered only when a tag is active, we are not in select mode, and the
  // tag actually matches apps in the current (user/system) view, so it never dead-ends.
  var tb = $("#app-backuptag");
  if (tb) tb.hidden = !(tagFilters.length && !selectMode && tagFilterApps().length);
}
function toggleSel(a, on) {
  if (on) selected[a.package] = { package: a.package, label: a.label };
  else delete selected[a.package];
  updateSelCount();
}
function updateSelCount() {
  var n = Object.keys(selected).length;
  $("#app-selcount").textContent = I18N.t("ui_selected_n", { n: n });
  $("#app-backupsel").disabled = n === 0;
}
function setSelectMode(on) {
  selectMode = on; selected = {};
  $("#app-batchbar").hidden = !on;
  $("#app-select").textContent = I18N.t(on ? "ui_cancel" : "ui_select");
  updateSelCount();
  renderApps($("#search").value);
}
var _appsSeq = 0;
function loadApps() {
  var seq = ++_appsSeq;   // a user switch mid-load must not paint the previous user's apps
  $("#applist").innerHTML = "<li class='muted'>" + I18N.t("apps_loading") + "</li>";
  return helper("list-apps", { user: activeUser }).then(function (r) {
    if (seq !== _appsSeq) return;
    APPS = (r && r.apps) ? r.apps : [];
    buildTagChips();
    _appsReady = !!(r && r.apps);
    if (_appsReady) renderApps($("#search").value); else listFail($("#applist"), r);
    buildBlockPicker();   // keep the Settings "Excluded apps" picker in sync with APPS
    buildAppItemsPicker(); // and the "Per-app items and tags" picker
    if (curTabId() === "schedule") buildJobPicker();
  });
}

// --- backups ------------------------------------------------------------
var BACKUPS = [];
// the Backups panel is cached: its list + special/path/adb sections are queried once
// (five shell round-trips) on the first visit and kept in the DOM, so every later
// Apps<->Backups switch is instant instead of re-querying and re-rendering the lot.
// Any completed op and a user switch flip this back to false, so the next visit reloads.
var backupsLoaded = false;
// package -> newest backed-up versionCode, built from BACKUPS. Drives the Apps tab backup-state
// filter (not backed up / backed up / updated since backup) and the per-row status badge, so a
// user can find at a glance which apps still need a backup or have a newer version than the saved one.
var backupIndex = {};
function rebuildBackupIndex() {
  backupIndex = {};
  BACKUPS.forEach(function (b) {
    var v = b.versionCode || 0;
    if (backupIndex[b.package] == null || v > backupIndex[b.package]) backupIndex[b.package] = v;
  });
}
// Apps-tab fast path: the backup-index verb returns {pkg: newest versionCode} from directory
// names only, so the badge/filter work without the full (slow) list-backups. The Backups tab
// still loads the full list and rebuildBackupIndex() recomputes the same map from it.
function loadBackupIndex() {
  var u = activeUser;
  return helper("backup-index", { user: u }).then(function (r) {
    if (u !== activeUser) return;   // the user was switched meanwhile: this answer is about the other one
    if (r && r.index) { backupIndex = r.index; if (curTabId() === "apps") renderApps($("#search") ? $("#search").value : ""); }
  }).catch(function () {});
}
// Load the backups list once (shared by the Backups tab and the Apps backup-state filter/badge),
// so the Apps view can show backup status without a second query.
function ensureBackups() { if (!backupsLoaded) { backupsLoaded = true; loadBackups(); loadSpecial(); loadSysmounts(); } }
var SUSFS_DISMISSED = false;
var bkSelectMode = false, bkSelected = {};   // ref -> {ref,package,items} while selecting
var bkQuery = "";
// a backup matches the search when the query is in its user name (note), its tags, the app
// label or the package. Pure client-side filter over the already-loaded list.
function bkMatch(b, q) {
  return ((b.note || "").toLowerCase().indexOf(q) >= 0)
    || ((b.label || "").toLowerCase().indexOf(q) >= 0)
    || ((b.package || "").toLowerCase().indexOf(q) >= 0)
    || ((b.tags || []).some(function (t) { return (t || "").toLowerCase().indexOf(q) >= 0; }));
}
function shownBackups() {
  var q = (bkQuery || "").toLowerCase().trim();
  return q ? BACKUPS.filter(function (b) { return bkMatch(b, q); }) : BACKUPS;
}
function selectVisibleBackups(installed) {
  shownBackups().forEach(function (b) {
    if (b.mode === "mirror" || !b.ref) return;
    if (installed && (!b.package || b.package.indexOf(".") < 0 || installed[b.package])) return;
    bkSelected[b.ref] = { ref: b.ref, package: b.package, items: b.items };
  });
  updateBkSelCount(); renderBackups(BACKUPS);
}
var _bkIcons = [];
function renderBackups(list) {
  var ul = $("#backuplist"); ul.innerHTML = "";
  if (iconObserver) _bkIcons.forEach(function (ic) { iconObserver.unobserve(ic); });
  _bkIcons = [];
  BACKUPS = list || [];
  rebuildBackupIndex();
  // a backup just appeared or vanished: refresh the Apps badges/filter if that tab is showing.
  if (curTabId() === "apps") renderApps($("#search") ? $("#search").value : "");
  var shown = shownBackups();
  // the empty message means "no backups", never "no search matches": hide it while the user has
  // backups but the filter just hides them (the search box itself shows what is going on).
  $("#backups-empty").style.display = BACKUPS.length ? "none" : "";
  if (BACKUPS.length) showSusfsNotice(); else { var sb = $("#susfs-notice"); if (sb) sb.hidden = true; }
  shown.forEach(function (b) {
    var li = el("li", "row");
    var ic = el("div", "app-ic", (b.note || b.label || b.package).charAt(0).toUpperCase());
    var grow = el("div", "grow");
    grow.appendChild(el("div", "name", b.note || b.label || b.package));
    grow.appendChild(el("div", "pkg", b.note ? (b.label || b.package) : b.package));
    grow.appendChild(el("div", "sub", (b.pinned ? "📌 " : "") + (b.locked ? "🔒 " : (b.encrypted ? "🔐 " : "")) + shortDate(b.created_at)));
    if ((b.tags || []).length) { var tb = el("div", "tags"); b.tags.forEach(function (t) { tb.appendChild(tagChip(t)); }); grow.appendChild(tb); }
    if (bkSelectMode && b.mode !== "mirror") {
      var cb = el("input", "selbox"); cb.type = "checkbox"; cb.checked = !!bkSelected[b.ref];
      cb.onclick = function (e) { e.stopPropagation(); toggleBkSel(b, cb.checked); li.classList.toggle("sel", cb.checked); };
      li.appendChild(cb); li.appendChild(ic); li.appendChild(grow);
      li.classList.add("tappable"); if (bkSelected[b.ref]) li.classList.add("sel");
      li.onclick = function () { cb.checked = !cb.checked; toggleBkSel(b, cb.checked); li.classList.toggle("sel", cb.checked); };
    } else if (bkSelectMode) {
      // A Mirror restores by dest+package, not by ref, so it is not part of the ref-list batch.
      li.appendChild(ic); li.appendChild(grow);
    } else {
      var btn = el("button", "btn go", I18N.t("restore"));
      btn.onclick = function (e) { e.stopPropagation(); startRestore(b.ref, b.package, b.items, b.mode, b.dest); };
      li.appendChild(ic); li.appendChild(grow); li.appendChild(btn);
      rowAction(li, grow, function () { openBackupInfo(b); });
    }
    ul.appendChild(li);
    // icon comes from the manifest, not the live app; loaded lazily on scroll, like app icons
    ic.dataset.bref = b.ref || ""; _bkIcons.push(ic);
    if (iconObserver) iconObserver.observe(ic); else loadBackupIcon(ic, b.ref);
  });
}
function toggleBkSel(b, on) {
  if (on) bkSelected[b.ref] = { ref: b.ref, package: b.package, items: b.items };
  else delete bkSelected[b.ref];
  updateBkSelCount();
}
function updateBkSelCount() {
  var n = Object.keys(bkSelected).length;
  $("#bk-selcount").textContent = I18N.t("ui_selected_n", { n: n });
  $("#bk-restoresel").disabled = n === 0;
  if ($("#bk-deletesel")) $("#bk-deletesel").disabled = n === 0;
}
function setBkSelectMode(on) {
  bkSelectMode = on; bkSelected = {};
  $("#bk-batchbar").hidden = !on;
  $("#bk-select").textContent = I18N.t(on ? "ui_cancel" : "ui_select");
  updateBkSelCount();
  renderBackups(BACKUPS);
}
// batch restore: one options modal (applies to all), then restore each in turn.
var BITEMS_ORDER = ["apk", "data", "data_de", "external", "obb", "media", "profiles"];
function startBatchRestore() {
  // One backup per app, the newest: restoring several of the same app would overwrite it once each and leave
  // whichever happened to be ticked last.
  var newest = {}, when = {}, total = Object.keys(bkSelected);
  BACKUPS.forEach(function (b) { when[b.ref] = new Date(b.created_at || 0).getTime() || 0; });
  total.forEach(function (ref) {
    var pkg = bkSelected[ref].package, cur = newest[pkg];
    if (!cur || (when[ref] || 0) > (when[cur] || 0)) newest[pkg] = ref;
  });
  var refs = Object.keys(newest).map(function (p) { return newest[p]; }), older = total.length - refs.length;
  if (!refs.length) return;
  // per-app SSAID list for the batch modal: one toggle per app being restored (off by default)
  var ssaidApps = refs.map(function (ref) {
    var b = (BACKUPS || []).filter(function (x) { return x.ref === ref; })[0];
    var s = bkSelected[ref];
    return { ref: ref, pkg: s.package, label: (b && (b.label || b.package)) || s.package };
  });
  // union of item types across the selected backups, in canonical order, so the batch modal
  // offers the same per-item toggles as single restore. Each app then restores the intersection of
  // its own items and the picked types (restore skips a type the backup does not have).
  var bitemsSeen = {};
  refs.forEach(function (ref) { (bkSelected[ref].items || []).forEach(function (t) { bitemsSeen[t] = true; }); });
  var batchItems = BITEMS_ORDER.filter(function (t) { return bitemsSeen[t]; });
  confirmBatchRestore({ refs: refs, user: activeUser }, ssaidApps, batchItems, null, older);
}
function confirmBatchRestore(selection, apps, items, picker, older, onPickerResume) {
  var count = (selection.cloud || selection.refs).length;
  var msg = I18N.t("confirm_restore_n", { n: count });
  if (older) msg += " " + I18N.t("msg_restore_older", { n: older });
  if (picker) {
    if (picker.hidden) return;
    picker.hidden = true;
    msg += " " + I18N.t("ui_cloud_target", { user: cloudUserLabel(selection.user) }) + " " + I18N.t("msg_cloud_items");
    if (new Set(apps.map(function (a) { return a.pkg; })).size < count) msg += " " + I18N.t("msg_cloud_versions");
  }
  function resumePicker() {
    if (!picker) return;
    picker.hidden = false;
    if (onPickerResume) onPickerResume();
  }
  return openOpModal({ batchPassword: true, overwriteAck: true, allowTest: true, allowSpoof: true,
                       ssaidApps: apps, items: items, titleKey: "restore", confirmKey: "restore", msg: msg }).then(function (res) {
    if (res == null) { resumePicker(); return; }
    if (!picker) setBkSelectMode(false);
    var args = Object.assign({ confirm: true, netpolicy: res.netpolicy, test: res.test,
                               spoof_installer: res.spoof_installer, deep_spoof: res.deep_spoof }, selection);
    if (res.ssaid_pkgs) args.ssaid_pkgs = res.ssaid_pkgs; else args.ssaid = res.ssaid;
    if (res.batch_password) args.batch_password = res.batch_password;
    if (res.items && res.items.length && (!picker || res.items.length < items.length)) args.items = res.items;
    // One detached operation owns both transfer and restore, even after the WebUI closes.
    return helper("restore-batch", args).then(function (r) {
      if (!r || !r.opid) { resumePicker(); modalAlert(errMsg(r)); return; }
      trackOp(r.opid, { batch: true, restoreBatch: true, onDone: function () {
        if (picker && activeUser === selection.user) loadBackups();
      } });
    }, function () { resumePicker(); modalAlert(errMsg()); });
  });
}
// batch delete: one confirm, then delete each selected backup and reload the list.
function startBatchDelete() {
  var refs = Object.keys(bkSelected); if (!refs.length) return;
  var size = 0, diffs = {}, started = false;
  (BACKUPS || []).forEach(function (b) { if (bkSelected[b.ref]) size += b.size || 0; if (b.mode === "differential") diffs[b.ref] = true; });
  refs.sort(function (a, b) { return (diffs[b] ? 1 : 0) - (diffs[a] ? 1 : 0); });   // differentials first, or the full one they need is still in use
  modalConfirmAction(I18N.t(size ? "confirm_delete_n_size" : "confirm_delete_n", { n: refs.length, size: fmtSize(size) }), I18N.t("delete"), function () {
    // one after the other: the order above only holds if a differential is gone before its full one is asked for
    var out = []; started = true;
    return refs.reduce(function (p, ref) {
      return p.then(function () { return helper("delete-backup", { user: activeUser, ref: ref }); })
        .then(function (r) { if (r && r.ok) clearBackupIconCache(ref); out.push(r); });
    }, Promise.resolve()).then(function () { return out; });
  }).then(function (rs) {
    if (rs === null) { if (started) loadBackups(); return; }   // left while it was running: show what is really there
    var bad = [];
    (rs || []).forEach(function (r, i) { if (!r || !r.ok) bad.push((bkSelected[refs[i]] || {}).package + ": " + errMsg(r)); });
    setBkSelectMode(false); loadBackups();
    if (bad.length) modalAlert(bad.join("\n"));
  });
}
// Backup-list icon: read the icon stored in the manifest, so it shows even when
// the app is uninstalled. Cached per backup ref; "0" marks a backup with no icon.
// Batched like app icons (one helper call per ICON_BATCH refs), and a ref already
// being fetched is not asked for again: re-renders just add their icon to the wait list.
var _bicQ = [], _bicTimer = null, _bicPending = {};
function loadBackupIcon(ic, ref) {
  if (!ref) return;
  var cached = null;
  try { cached = localStorage.getItem("vdb_bic:" + ref); } catch (e) {}
  if (cached) { if (cached !== "0") setIcon(ic, cached); return; }
  if (_bicPending[ref]) { _bicPending[ref].push(ic); return; }
  _bicPending[ref] = [ic]; _bicQ.push(ref);
  if (_bicQ.length >= ICON_BATCH) flushBackupIcons();
  else if (!_bicTimer) _bicTimer = setTimeout(flushBackupIcons, 120);
}
function flushBackupIcons() {
  if (_bicTimer) { clearTimeout(_bicTimer); _bicTimer = null; }
  if (!_bicQ.length) return;
  var refs = _bicQ.splice(0, ICON_BATCH);
  var done = function (map) {
    refs.forEach(function (ref) {
      var ics = _bicPending[ref] || []; delete _bicPending[ref];
      // only an answered ref is cached ("" = no icon); a failed call is retried on a later render
      if (!map || !Object.prototype.hasOwnProperty.call(map, ref)) return;
      putIcon("vdb_bic:" + ref, map[ref] || "0");
      if (map[ref]) ics.forEach(function (ic) { setIcon(ic, map[ref]); });
    });
  };
  helper("backup-icons", { refs: refs }).then(function (r) { done(r && r.ok && r.icons); }, function () { done(null); });
  if (_bicQ.length) _bicTimer = setTimeout(flushBackupIcons, 0);   // drain remaining
}
// backup details (tap a backup entry)
var _infoSeq = 0;   // only the backup opened last may fill the dialog
function openBackupInfo(b) {
  var seq = ++_infoSeq;
  var m = $("#info-modal"), body = $("#info-body");
  $("#info-title").textContent = b.label || b.package;
  body.innerHTML = "<div class='muted'>" + I18N.t("apps_loading") + "</div>";
  m.hidden = false;
  $("#info-close").onclick = function () { m.hidden = true; };
  $("#info-restore").onclick = function () { m.hidden = true; startRestore(b.ref, b.package, b.items, b.mode, b.dest); };
  $("#info-delete").onclick = function () { deleteBackup(b, function () { m.hidden = true; loadBackups(); }); };
  // toggle whether retention keeps this backup forever (exempt from the keep-N prune).
  var pinBtn = $("#info-pin");
  if (pinBtn) {
    pinBtn.textContent = I18N.t(b.pinned ? "ui_unpin" : "ui_pin");
    pinBtn.onclick = function () {
      pinBtn.disabled = true;
      helper("pin-set", { user: activeUser, ref: b.ref, pinned: !b.pinned }).then(function (r) {
        pinBtn.disabled = false;
        if (r && r.ok) { b.pinned = !!r.pinned; pinBtn.textContent = I18N.t(b.pinned ? "ui_unpin" : "ui_pin"); loadBackups(); }
        else modalAlert(errMsg(r));
      }).catch(function () { pinBtn.disabled = false; modalAlert(errMsg()); });
    };
  }
  // user name + tags editor: a custom name and free tags for this backup, stored in a sidecar
  // that travels with it (note-set). Searchable from the backups list. Reloads so the change shows.
  $("#info-note").value = b.note || "";
  $("#info-tags").value = (b.tags || []).join(", ");
  $("#info-note-status").textContent = "";
  $("#info-note-save").onclick = function () {
    var note = ($("#info-note").value || "").trim();
    var tags = ($("#info-tags").value || "").split(",").map(function (t) { return t.trim(); }).filter(function (t) { return t.length; });
    $("#info-note-save").disabled = true;
    helper("note-set", { user: activeUser, ref: b.ref, note: note, tags: tags }).then(function (r) {
      $("#info-note-save").disabled = false;
      if (r && r.ok) { $("#info-note-status").textContent = I18N.t("saved"); b.note = note; b.tags = tags; loadBackups(); }
      else { $("#info-note-status").textContent = errMsg(r); }
    }).catch(function () { $("#info-note-save").disabled = false; $("#info-note-status").textContent = errMsg(); });
  };
  // A Mirror has no manifest, so backup-info has nothing to read: render its summary from the
  // list entry (package, mode, date, components) instead of calling the backend.
  if (b.mode === "mirror") {
    body.innerHTML = "";
    var mbadges = el("div", "badge-row");
    mbadges.appendChild(statusBadge("info", I18N.t("opt_mode_mirror")));
    body.appendChild(mbadges);
    [[I18N.t("info_package"), b.package],
     [I18N.t("info_date"), shortDate(b.created_at)],
     [I18N.t("info_items"), (b.items || []).join(", ")]].forEach(function (kv) {
      if (kv[1] == null || kv[1] === "") return;
      var row = el("div", "kv");
      row.appendChild(el("span", "k", kv[0]));
      row.appendChild(el("span", "v", String(kv[1])));
      body.appendChild(row);
    });
    return;
  }
  helper("backup-info", { ref: b.ref }).then(function (r) {
    if (seq !== _infoSeq) return;
    if (!r || !r.ok) { body.textContent = errMsg(r); return; }
    // the full-detail render. Works for a plaintext backup and for an encrypted one once it has been
    // unlocked with the passphrase (the reveal returns the same shape).
    var renderFull = function (r) {
      var rows = [
        [I18N.t("info_package"), r.package && r.package.name],
        [I18N.t("info_version"), r.package ? ((r.package.versionName || "") + " (" + (r.package.versionCode || "") + ")") : ""],
        [I18N.t("info_installer"), r.package && (r.package.installer || I18N.t("info_sideloaded"))],
        [I18N.t("info_enabled"), r.package ? I18N.t((r.package.enabled === 2 || r.package.enabled === 3) ? "info_disabled" : "info_enabled_yes") : ""],
        [I18N.t("info_date"), r.created_at],
        [I18N.t("info_user"), r.user_id],
        [I18N.t("info_size"), fmtSize(r.size)],
        [I18N.t("info_items"), (r.items || []).map(function (it) { return it.type; }).join(", ")],
        [I18N.t("info_perms"), (r.permissions ? (r.permissions.granted + "/" + r.permissions.runtime) : "")],
        [I18N.t("info_appops"), r.permissions && r.permissions.appops],
        ["SDK / ABI", r.device ? ((r.device.sdk || "?") + " / " + (r.device.abi || "?")) : ""],
        ["SELinux / root", r.device ? ((r.device.selinux || "?") + " / " + (r.device.root || "?")) : ""]
      ];
      body.innerHTML = "";
      // scannable summary: mode + (opt-in) SSAID state as status badges
      var badges = el("div", "badge-row");
      var modeLabel = I18N.t("opt_mode_" + r.mode);
      if (modeLabel === "opt_mode_" + r.mode) modeLabel = r.mode;
      if (modeLabel) badges.appendChild(statusBadge("info", modeLabel));
      if (r.encrypted) badges.appendChild(statusBadge("info", I18N.t("info_encrypted")));
      if (r.permissions && r.permissions.ssaid) badges.appendChild(statusBadge("warn", I18N.t("info_ssaid")));
      if (r.keystore_secrets) badges.appendChild(statusBadge("warn", I18N.t("info_keystore")));
      if (badges.children.length) body.appendChild(badges);
      rows.forEach(function (kv) {
        if (kv[1] == null || kv[1] === "") return;
        var row = el("div", "kv");
        row.appendChild(el("span", "k", kv[0]));
        row.appendChild(el("span", "v", String(kv[1])));
        body.appendChild(row);
      });
      // device fingerprint: a long technical value -> tap-to-copy
      if (r.device && r.device.fingerprint) body.appendChild(copyRow(I18N.t("info_device"), r.device.fingerprint));
      // per-item SHA-256 checksums: tap-to-copy for verification on a PC
      var sums = (r.items || []).filter(function (it) { return it && it.sha256; });
      if (sums.length) {
        body.appendChild(el("div", "kv-head", I18N.t("info_checksums")));
        sums.forEach(function (it) {
          var label = I18N.t("item_" + it.type);
          if (label === "item_" + it.type) label = it.type;
          body.appendChild(copyRow(label, it.sha256));
        });
      }
      // this app keeps KeyStore-wrapped secrets (logins) that no backup can carry across a restore
      if (r.keystore_secrets) {
        if (r.keystore_backend) {
          var kb = el("div", "kv");
          kb.appendChild(el("span", "k", I18N.t("info_keystore_backend")));
          kb.appendChild(el("span", "v", String(r.keystore_backend)));
          body.appendChild(kb);
        }
        body.appendChild(el("div", "hint", I18N.t("info_keystore_hint")));
        body.appendChild(el("div", "hint", I18N.t("info_keystore_save")));
      }
    };
    // an encrypted backup hides its device/items/permissions until unlocked. Show the stub-level
    // fields + a "show details" button that asks for the passphrase and reveals everything here,
    // without restoring. locked = even the stub is unreadable on this device (a backup from another one).
    if (r.encrypted && !r.unlocked) {
      body.innerHTML = "";
      var eb = el("div", "badge-row");
      eb.appendChild(statusBadge("info", I18N.t("info_encrypted")));
      if (r.locked) eb.appendChild(statusBadge("warn", I18N.t("info_locked")));
      if (r.keystore_secrets) eb.appendChild(statusBadge("warn", I18N.t("info_keystore")));
      body.appendChild(eb);
      [[I18N.t("info_package"), r.package && r.package.name],
       [I18N.t("info_version"), (r.package && r.package.versionName) ? (r.package.versionName + " (" + (r.package.versionCode || "") + ")") : ""],
       [I18N.t("info_date"), r.created_at],
       [I18N.t("info_size"), fmtSize(r.size)]].forEach(function (kv) {
        if (kv[1] == null || kv[1] === "") return;
        var row = el("div", "kv"); row.appendChild(el("span", "k", kv[0])); row.appendChild(el("span", "v", String(kv[1]))); body.appendChild(row);
      });
      if (!r.locked) {
        // "show details" reveals an INLINE passphrase field inside this same modal (a second dialog
        // would stack behind the open info modal). On success renderFull replaces the body in place.
        var sd = el("button", "btn small block", I18N.t("info_show_details"));
        sd.onclick = function () {
          sd.remove();
          var rv = el("div", "info-note");   // reuse the modal's input styling
          var inp = el("input"); inp.type = "password"; inp.autocomplete = "off"; inp.placeholder = I18N.t("info_reveal_prompt");
          var go = el("button", "btn small block", I18N.t("info_show_details"));
          var rerr = el("div", "muted");
          var reveal = function () {
            if (!inp.value) { inp.focus(); return; }
            go.disabled = true; rerr.textContent = "";
            helper("backup-info", { ref: b.ref, password: inp.value }).then(function (rr) {
              if (seq !== _infoSeq) return;
              go.disabled = false;
              if (rr && rr.ok && rr.unlocked) renderFull(rr);
              else rerr.textContent = errMsg(rr);
            }).catch(function () { go.disabled = false; rerr.textContent = errMsg(); });
          };
          go.onclick = reveal;
          inp.onkeydown = function (e) { if (e.key === "Enter") reveal(); };
          rv.appendChild(inp); rv.appendChild(go);
          body.appendChild(rv); body.appendChild(rerr);
          inp.focus();
        };
        body.appendChild(sd);
      }
      body.appendChild(el("div", "hint", I18N.t(r.locked ? "info_locked_hint" : "info_encrypted_hint")));
      if (r.keystore_secrets) {
        body.appendChild(el("div", "hint", I18N.t("info_keystore_hint")));
        body.appendChild(el("div", "hint", I18N.t("info_keystore_save")));
      }
      return;
    }
    renderFull(r);
  });
}
function shortDate(s) {
  if (!s) return "";
  var d = new Date(s); if (isNaN(d.getTime())) return s;
  function p(n) { return (n < 10 ? "0" : "") + n; }
  return d.getFullYear() + "-" + p(d.getMonth() + 1) + "-" + p(d.getDate()) + " " + p(d.getHours()) + ":" + p(d.getMinutes());
}
function fmtSize(n) {
  n = Number(n) || 0;
  var u = ["B", "KB", "MB", "GB", "TB"], i = 0;
  while (n >= 1024 && i < u.length - 1) { n /= 1024; i++; }
  return (i === 0 ? n : n.toFixed(1)) + " " + u[i];
}
var _bkSeq = 0, _bkUser = null;
function loadBackups() {
  var seq = ++_bkSeq;
  if (_bkUser !== activeUser) {   // the rows on screen belong to another user until this answers
    _bkUser = activeUser; BACKUPS = []; $("#backups-empty").style.display = "none";
    $("#backuplist").innerHTML = ""; $("#backuplist").appendChild(el("li", "muted", I18N.t("ui_loading")));
  }
  return helper("list-backups", { user: activeUser }).then(function (r) {
    if (seq !== _bkSeq) return;
    if (!r || !r.backups) {   // keep what is known, say why, and ask again on the next visit
      listFail($("#backuplist"), r); $("#backups-empty").style.display = "none"; backupsLoaded = false; return;
    }
    var here = {}; r.backups.forEach(function (b) { here[b.ref] = true; });
    Object.keys(bkSelected).forEach(function (ref) { if (!here[ref]) delete bkSelected[ref]; });
    if (bkSelectMode) updateBkSelCount();
    renderBackups(r.backups);
  });
}

// --- home overview (bento stats + storage bar) --------------------------
// Reads the read-only "overview" verb and fills the bento tiles + segmented
// storage bar at the top of the home view. On any failure the whole bento is
// hidden, so a broken or empty state never shows.
function loadOverview() {
  var box = $("#overview"); if (!box) return;
  var u = activeUser;
  helper("overview", { user: u }).then(function (r) {
    if (u !== activeUser) return;   // the user was switched meanwhile: this answer is about the other one
    if (!r || r.ok === false) { box.hidden = true; return; }
    $("#ov-apps").textContent = r.apps | 0;
    $("#ov-backups").textContent = r.instances | 0;
    $("#ov-folders").textContent = r.path_backups | 0;
    $("#ov-scheduled").textContent = r.jobs | 0;
    renderStorage(r.backups_size, r.free, r.total);
    box.hidden = false;
  }).catch(function () { if (u === activeUser) box.hidden = true; });
}
function renderStorage(used, free, total) {
  var wrap = $("#ov-storage"); if (!wrap) return;
  used = Number(used) || 0; free = Number(free) || 0; total = Number(total) || 0;
  if (total <= 0) { wrap.hidden = true; return; }
  var pct = Math.max(0, Math.min(100, used / total * 100));
  $("#ov-bar-used").style.width = pct.toFixed(1) + "%";
  $("#ov-storage-line").textContent = I18N.t("ui_storage_line",
    { used: fmtSize(used), free: fmtSize(free), total: fmtSize(total) });
  wrap.hidden = false;
}
function startRestore(ref, pkg, items, mode, dest) {
  // Snapshot (restic) and Mirror have no staging restore-test and no mount-as-system path, and a Mirror
  // carries no device ID or network policy: offer only what the engine will really do.
  var isFull = !mode || mode === "full" || mode === "differential", isMirror = mode === "mirror";
  openOpModal({
    overwriteAck: true,
    allowSsaid: !isMirror,
    allowTest: isFull,
    allowSpoof: true,
    allowAsSystem: isFull,
    items: items,
    titleKey: "restore",
    confirmKey: "restore",
    msg: I18N.t("confirm_restore", { name: pkg })
  }).then(function (res) {
    if (res == null) return;
    var args = { ref: ref, package: pkg, user: activeUser, ssaid: res.ssaid, netpolicy: res.netpolicy, test: res.test, spoof_installer: res.spoof_installer, deep_spoof: res.deep_spoof, as_system: res.as_system };
    if (res.items) args.items = res.items;
    // A Mirror has no manifest and is not a <TS_VC> dir: the worker resolves it by dest+package, not by ref.
    if (isMirror) { args.mode = "mirror"; args.package = pkg; args.dest = dest || "local"; }
    startOp("restore", args, { kind: "restore", askPass: { titleKey: "restore", msg: I18N.t("msg_restore_passphrase", { name: pkg }) } });
  });
}
// names what is about to go, so a wrong row is caught before it is gone
function deleteBackup(b, onGone) {
  var ref = b.ref, what = [b.note || b.label || b.package || b.source || b.keystore_backend || "", shortDate(b.created_at)].filter(Boolean).join(", ");
  modalConfirmAction((what ? what + "\n\n" : "") + I18N.t("confirm_delete_backup"), I18N.t("delete"), function () { return helper("delete-backup", { user: activeUser, ref: ref }); }).then(function (r) {
    if (r === null) return;
    if (r && r.ok) { clearBackupIconCache(ref); if (onGone) onGone(); return; }
    modalAlert(errMsg(r) + (r && r.code === "ERR_BASE_IN_USE" && r.message ? "\n" + r.message : ""));
  });
}
function clearBackupIconCache(ref) { try { localStorage.removeItem("vdb_bic:" + ref); } catch (e) {} }

// --- import (migrate from Neo Backup / DataBackup) ----------------------
function renderImports(from, list) {
  var ul = $("#importlist"); ul.innerHTML = "";
  $("#import-empty").hidden = !!(list && list.length);
  (list || []).forEach(function (b) {
    var li = el("li", "row");
    var grow = el("div", "grow");
    grow.appendChild(el("div", "name", (b.label || b.package) + (b.versionName ? " (" + b.versionName + ")" : "")));
    grow.appendChild(el("div", "pkg", b.package || ""));
    if (b.encrypted) grow.appendChild(statusBadge("info", I18N.t("ui_import_encrypted")));
    var btn = el("button", "btn go", I18N.t("ui_import_do"));
    btn.onclick = function () { startImport(from, b, false); };
    li.appendChild(grow); li.appendChild(btn);
    ul.appendChild(li);
  });
}
function scanImports() {
  var from = $("#import-from").value;
  $("#importlist").innerHTML = "<li class='muted'>" + I18N.t("apps_loading") + "</li>";
  $("#import-empty").hidden = true;
  helper("import-scan", { from: from, user: activeUser }).then(function (r) {
    if ($("#import-from").value !== from) return;   // another source was picked meanwhile
    if (!r || !r.backups) { listFail($("#importlist"), r); return; }
    renderImports(from, r.backups);
  });
}
function startImport(from, entry, retry) {
  var needPw = !!entry.encrypted || !!retry;
  openOpModal({
    needPassword: needPw,
    allowSsaid: false,   // those backups carry neither the device ID nor the network policy in a form we restore
    retry: retry,
    overwriteAck: true,
    allowSsaid: false,
    titleKey: needPw ? "ui_import_password" : "ui_import_do",
    confirmKey: "ui_import_do",
    msg: needPw ? I18N.t("msg_import_password", { name: entry.label || entry.package }) : ""
  }).then(function (res) {
    if (res == null) return;
    runImport(from, entry, res.password);
  });
}
function runImport(from, entry, password) {
  var args = { from: from, ref: entry.ref, package: entry.package, user: activeUser };
  if (password != null) args.password = password;
  startOp("import", args, { kind: "restore", from: from, entry: entry });
}
// One dialog element serves many callers: a request made while it is open waits for its turn instead of
// taking the dialog over and leaving the first caller unanswered.
var _slotTail = {};
function modalSlot(name, open) {
  var p = (_slotTail[name] || Promise.resolve()).then(open);
  _slotTail[name] = p.then(function () {}, function () {});
  return p;
}
function openOpModal(o) { return modalSlot("pw", function () { return opModal(o); }); }
var _pwNew = false;   // the shared dialog is asking for the passphrase of something being created
function opModal(o) {
  return new Promise(function (resolve) {
    var modal = $("#pw-modal"), input = $("#pw-input"), errBox = $("#pw-err"), ssaid = $("#pw-ssaid");
    var appnet = $("#pw-app-netpolicy");
    var okBtn = $("#pw-ok"), ackRow = $("#pw-overwrite-row"), ack = $("#pw-overwrite");
    var ssaidRow = $("#pw-ssaid-row"); ssaidRow.hidden = (o.allowSsaid === false);   // hide for flows where SSAID is irrelevant (e.g. settings backup)
    // batch restore: swap the single global SSAID checkbox for a per-app list (one toggle each, off by default)
    var ssaidAppsRow = $("#pw-ssaid-apps-row"), ssaidAppsBox = $("#pw-ssaid-apps");
    ssaidAppsBox.innerHTML = "";
    var batchSsaid = o.ssaidApps && o.ssaidApps.length;
    if (batchSsaid) {
      ssaidRow.hidden = true; ssaidAppsRow.hidden = false;
      var seenPkg = {};
      o.ssaidApps.forEach(function (app) {
        if (seenPkg[app.pkg]) return;   // de-dup: two backups of the same app = one toggle
        seenPkg[app.pkg] = true;
        var lab = document.createElement("label"), cb = document.createElement("input");
        cb.type = "checkbox"; cb.checked = false; cb.dataset.pkg = app.pkg;
        var sp = document.createElement("span"); sp.textContent = app.label;
        lab.appendChild(cb); lab.appendChild(sp); ssaidAppsBox.appendChild(lab);
      });
    } else {
      ssaidAppsRow.hidden = true;
    }
    var appnetRow = $("#pw-app-netpolicy-row"); appnetRow.hidden = (o.allowSsaid === false);   // same gating: system-file opt-ins are irrelevant for settings backup
    input.value = ""; ssaid.checked = false; appnet.checked = false; input.hidden = !(o.needPassword || o.batchPassword);
    _pwNew = !!o.newPassword; input._syncTwo();
    var batchRow = $("#pw-batch-row"), batchApply = $("#pw-batch-apply"); batchApply.checked = false; batchRow.hidden = !o.batchPassword;
    errBox.textContent = (o.needPassword && o.retry) ? I18N.t("msg_import_password_wrong") : "";
    $("#pw-title").textContent = I18N.t(o.titleKey || "ui_import_password");
    $("#pw-msg").textContent = o.msg || "";
    okBtn.textContent = I18N.t(o.confirmKey || "ui_import_do");
    // overwrite friction: on restore/import, the confirm button stays disabled until
    // the user acknowledges the current app data will be overwritten.
    ack.checked = false; ackRow.hidden = !o.overwriteAck;
    // test-restore toggle: extract to staging without touching the live app. When it
    // is ticked the overwrite acknowledgement is not needed (nothing is overwritten).
    var testRow = $("#pw-test-row"), test = $("#pw-test");
    test.checked = false; testRow.hidden = !o.allowTest;
    var spoofRow = $("#pw-spoof-row"), spoof = $("#pw-spoof");
    spoof.checked = (CFG.spoof_installer !== false); spoofRow.hidden = !o.allowSpoof;
    var deepRow = $("#pw-deep-row"), deep = $("#pw-deep");
    deep.checked = false; deepRow.hidden = !o.allowSpoof;   // advanced; always starts off (explicit choice)
    // restore-as-system toggle: mount the backed-up APK as a system app (takes effect at
    // next reboot; its data is applied then). Shown only where the flow allows it.
    var assysRow = $("#pw-assys-row"), assys = $("#pw-assys");
    assys.checked = !!o.asSystemDefault; assysRow.hidden = !o.allowAsSystem;
    // deep spoof only makes sense with the installer spoof on; follow it.
    spoof.onchange = function () { if (!spoof.checked) deep.checked = false; deep.disabled = !spoof.checked; };
    deep.disabled = !spoof.checked;
    function ackOk() { return !o.overwriteAck || ack.checked || (o.allowTest && test.checked); }
    function syncOk() { if (ackOk()) { errBox.textContent = ""; ackRow.classList.remove("needsack"); } }
    ack.onchange = syncOk; test.onchange = function () { ackRow.hidden = o.overwriteAck && test.checked; syncOk(); };
    syncOk();
    // selective restore: a checkbox per item the backup holds (all ticked by default)
    var itemsBox = $("#pw-items"); itemsBox.innerHTML = ""; itemsBox.hidden = !(o.items && o.items.length);
    (o.items || []).forEach(function (t) {
      var lab = document.createElement("label"), cb = document.createElement("input");
      cb.type = "checkbox"; cb.checked = true; cb.dataset.it = t;
      var sp = document.createElement("span"); sp.textContent = I18N.t("item_" + t);
      if (sp.textContent === "item_" + t) sp.textContent = t;
      lab.appendChild(cb); lab.appendChild(sp); itemsBox.appendChild(lab);
    });
    modal.hidden = false;
    if (o.needPassword) setTimeout(function () { input.focus(); }, 0);
    function cleanup() {
      input.value = ""; errBox.textContent = ""; modal.hidden = true; input.hidden = false;
      okBtn.disabled = false; ackRow.hidden = true; ackRow.classList.remove("needsack"); ack.onchange = null; itemsBox.hidden = true; itemsBox.innerHTML = ""; ssaidRow.hidden = false; appnetRow.hidden = false;
      ssaidAppsRow.hidden = true; ssaidAppsBox.innerHTML = "";   // reset per-app SSAID list so the next single flow is normal
      testRow.hidden = true; test.onchange = null; spoofRow.hidden = true; batchRow.hidden = true;
      deepRow.hidden = true; deep.disabled = false; spoof.onchange = null; assysRow.hidden = true;
      okBtn.onclick = null; $("#pw-cancel").onclick = null; input.onkeydown = null;
    }
    function submit() {
      if (!ackOk()) {   // data-loss confirmation required: tell the user instead of doing nothing
        errBox.textContent = I18N.t("msg_overwrite_ack_required");
        ackRow.classList.add("needsack");
        try { ack.focus(); } catch (e) {}
        return;
      }
      if (o.needPassword && !input.value) { dialogErr(errBox, I18N.t("msg_pass_required")); input.focus(); return; }
      if (!passMatches(input)) return;
      if (o.items && o.items.length && !itemsBox.querySelector("input:checked")) { dialogErr(errBox, I18N.t("msg_pick_item")); return; }
      var r = { password: o.needPassword ? input.value : null, netpolicy: appnet.checked };
      if (o.ssaidApps && o.ssaidApps.length) {   // batch: list of packages whose per-app toggle is ticked
        r.ssaid_pkgs = Array.prototype.map.call(ssaidAppsBox.querySelectorAll("input:checked"), function (c) { return c.dataset.pkg; });
      } else {
        r.ssaid = ssaid.checked;
      }
      if (o.batchPassword && batchApply.checked && input.value) r.batch_password = input.value;   // one shared password tried on apps the default cannot open
      if (o.allowTest) r.test = test.checked;
      if (o.allowSpoof) { r.spoof_installer = spoof.checked; r.deep_spoof = deep.checked; }
      if (o.allowAsSystem) r.as_system = assys.checked;
      if (o.items && o.items.length) {
        r.items = Array.prototype.map.call(itemsBox.querySelectorAll("input:checked"), function (c) { return c.dataset.it; });
        if (!r.items.length) { errBox.textContent = I18N.t("msg_pick_restore_item"); return; }
      }
      cleanup(); resolve(r);
    }
    function cancel() { cleanup(); resolve(null); }
    $("#pw-ok").onclick = submit;
    $("#pw-cancel").onclick = cancel;
    input.onkeydown = function (e) {
      if (e.key === "Enter") submit();   // Esc is handled for every dialog in setupDialogs()
    };
  });
}

// modern confirm/alert (replaces the native dialogs). Returns a Promise<boolean>.
function openMsg(o) { return modalSlot("msg", function () { return msgModal(o); }); }
function msgModal(o) {
  return new Promise(function (resolve) {
    var m = $("#msg-modal"), ok = $("#msg-ok"), cancel = $("#msg-cancel");
    $("#msg-title").textContent = o.title || "";
    $("#msg-body").textContent = o.body || "";
    cancel.style.display = o.confirm ? "" : "none";
    m.hidden = false;
    function done(v) { m.hidden = true; ok.onclick = null; cancel.onclick = null; resolve(v); }
    ok.onclick = function () { done(true); };
    cancel.onclick = function () { done(false); };
  });
}
function modalAlert(body, title) { return openMsg({ body: body, title: title || "", confirm: false }); }
function modalConfirm(body, title) { return openMsg({ body: body, title: title || "", confirm: true }); }
// Confirm dialog that runs an async action while STAYING OPEN, with the OK button disabled and
// spinning, until the action settles, then it closes. actionFn returns a Promise (the async wait only; keep the
// result-handling in the caller's .then). Resolves: null = cancelled (run nothing), the action's
// value on success, or undefined if the action rejected (caller treats that as a failure, as before).
function modalConfirmAction(body, title, actionFn) { return modalSlot("msg", function () { return confirmActionModal(body, title, actionFn); }); }
function confirmActionModal(body, title, actionFn) {
  return new Promise(function (resolve) {
    var m = $("#msg-modal"), ok = $("#msg-ok"), cancel = $("#msg-cancel");
    $("#msg-title").textContent = title || "";
    $("#msg-body").textContent = body || "";
    cancel.style.display = "";
    m.hidden = false;
    var over = false;
    function finish(v) {
      if (over) return; over = true;   // an answer that comes after the user left must not close the next dialog
      m.hidden = true; ok.onclick = null; cancel.onclick = null;
      ok.disabled = false; cancel.disabled = false; ok.classList.remove("busy");
      resolve(v);
    }
    cancel.onclick = function () { finish(null); };
    ok.onclick = function () {
      ok.disabled = true; cancel.disabled = true; ok.classList.add("busy");
      var p; try { p = actionFn(); } catch (e) { p = Promise.reject(e); }
      setTimeout(function () { if (!over) cancel.disabled = false; }, 60000);   // no answer at all: leave a way out, later dialogs wait behind this one
      Promise.resolve(p).then(function (r) { finish(r); }, function () { finish(undefined); });
    };
  });
}

// per-app backup history: tap an app to see its backups and restore one
var _appbkSeq = 0;
function openAppBackups(pkg, label) {
  var seq = ++_appbkSeq;
  var m = $("#appbk-modal"), ul = $("#appbk-list");
  $("#appbk-title").textContent = label || pkg;
  ul.innerHTML = "<li class='muted'>" + I18N.t("apps_loading") + "</li>";
  $("#appbk-empty").hidden = true;
  m.hidden = false;
  $("#appbk-close").onclick = function () { m.hidden = true; };
  $("#appbk-backup").onclick = function () { m.hidden = true; startBackup(pkg, label); };
  $("#appbk-items").onclick = function () { m.hidden = true; openAppItemsModal(pkg, label); };
  $("#appbk-sysmount").onclick = function () { m.hidden = true; openSysmount(pkg, label); };
  $("#appbk-installsource").onclick = function () { m.hidden = true; openInstallSource(pkg, label); };
  helper("list-backups", { package: pkg, user: activeUser }).then(function (r) {
    if (seq !== _appbkSeq) return;   // another app was opened meanwhile
    if (!r || !r.backups) { listFail(ul, r); return; }
    var all = r.backups;
    var mine = all.filter(function (b) { return b.package === pkg; });
    ul.innerHTML = "";
    $("#appbk-empty").hidden = mine.length > 0;
    mine.forEach(function (b) {
      var li = el("li", "row");
      var grow = el("div", "grow");
      grow.appendChild(el("div", "name", (b.versionName || b.versionCode || shortDate(b.created_at)) + ""));
      grow.appendChild(el("div", "pkg", [shortDate(b.created_at), (b.items || []).join(", ")].filter(Boolean).join(", ")));
      var btn = el("button", "btn go small", I18N.t("restore"));
      btn.onclick = function () { m.hidden = true; startRestore(b.ref, b.package, b.items, b.mode, b.dest); };
      var del = el("button", "btn danger small", I18N.t("delete"));
      del.onclick = function () { deleteBackup(b, function () { openAppBackups(pkg, label); backupsLoaded = false; loadBackupIndex(); }); };
      li.appendChild(grow); li.appendChild(btn); li.appendChild(del);
      ul.appendChild(li);
    });
  });
}

// --- destinations -------------------------------------------------------
var DESTS = [], destsLoaded = false, editingDest = null, destListRequest = 0;
var REMOTES = [], remoteListRequest = 0;
function renderDests(list) {
  var ul = $("#destlist"); ul.innerHTML = "";
  (list || []).forEach(function (d) {
    var li = el("li", "row"), grow = el("div", "grow");
    grow.appendChild(el("div", "name", (d.name || d.id) + "  (" + d.type + ")"));
    var location = d.type === "restic" ? publicRepo(d) : (d.type === "rclone" ? (d.remote || "") + ":" : "") + (d.path || "");
    if (location) grow.appendChild(el("div", "pkg", location));
    var t = el("button", "btn small", I18N.t("test")); t.onclick = function () { testDest(d.id); };
    var edit = el("button", "btn small", I18N.t("edit")); edit.onclick = function () { fillDestForm(d); };
    var x = el("button", "btn small danger", I18N.t("delete")); x.onclick = function () { delDest(d.id); };
    li.appendChild(grow); li.appendChild(actionGroup([t, edit, x])); ul.appendChild(li);
  });
  fillDestSelect();
  // Users can open a picker before the asynchronous destination list arrives.
  var job = $("#job-dest"), backup = $("#backup-dest"), adb = $("#adb-dest");
  if (job && job.options.length) fillJobDest();
  if (curTabId() === "schedule") refreshJobs();
  if (backup && backup._refreshDests) backup._refreshDests();
  if (adb && ADB && ADB.mode === "backup") fillDestOptions(adb, adb.value || CFG.default_dest);
}
function loadDests() {
  var request = ++destListRequest;
  helper("dests-list").then(function (r) {
    if (request !== destListRequest) return;
    if (!r || !Array.isArray(r.dests)) { listFail($("#destlist"), r); return; }
    DESTS = r.dests; destsLoaded = true; renderDests(DESTS);
  });
  loadRemotes();
  syncDestFields();
}
function loadRemotes() {
  var request = ++remoteListRequest;
  helper("remote-list").then(function (r) {
    if (request !== remoteListRequest) return;
    REMOTES = (r && r.remotes) ? r.remotes : [];
    renderRemotes();
    fillRemoteSelect();
  });
}
function renderRemotes() {
  var ul = $("#remotelist"); if (!ul) return; ul.innerHTML = "";
  REMOTES.forEach(function (rm) {
    var li = el("li", "row");
    li.appendChild(el("span", "grow", rm.name + "  (" + rm.type + ")"));
    var edit = el("button", "btn small", I18N.t("edit"));
    edit.onclick = function () { editRemote(rm.name); };
    var del = el("button", "btn small danger", I18N.t("delete"));
    del.onclick = function () { delRemote(rm.name); };
    li.appendChild(actionGroup([edit, del]));
    ul.appendChild(li);
  });
}
function fillRemoteSelect(value) {
  var sel = $("#d-remote"); if (!sel) return;
  var prev = value == null ? sel.value : value; sel.innerHTML = "";
  // An edited destination must never silently switch accounts while the
  // remote list is loading, or if its original remote was removed.
  if (editingDest && editingDest.type === "rclone" && !REMOTES.some(function (rm) { return rm.name === prev; })) {
    var missing = el("option", "", prev || I18N.t("msg_err_dest_config")); missing.value = prev; sel.appendChild(missing);
  } else if (!REMOTES.length) {
    var o = el("option", "", I18N.t("remote_none")); o.value = ""; o.dataset.i18n = "remote_none"; sel.appendChild(o);
  }
  REMOTES.forEach(function (rm) {
    var o = document.createElement("option"); o.value = rm.name; o.textContent = rm.name + " (" + rm.type + ")"; sel.appendChild(o);
  });
  setSelectValue(sel, prev);
  syncRemoteButton();
}
function syncRemoteButton() {
  var selected = $("#d-remote").value;
  var available = REMOTES.some(function (rm) { return rm.name === selected; });
  $("#d-edit-remote").hidden = !available;
  $("#d-rclone-hint").hidden = $("#d-type").value !== "rclone" || (!!editingDest && available);
}
// backends whose only stored credential is an rclone OAuth token: on-device
// authorize flow (helper remote-authorize/-poll/-cancel) or a manually pasted token.
var OAUTH_BACKENDS = ["drive", "dropbox", "onedrive", "box", "pcloud"];
function isOauthBackend(be) { return OAUTH_BACKENDS.indexOf(be) >= 0; }
var editingRemote = null, remoteRequest = 0;
var REMOTE_HOST_TYPES = ["sftp", "smb", "ftp"], REMOTE_USER_TYPES = REMOTE_HOST_TYPES.concat("webdav", "mega");
var REMOTE_FIELDS = {
  host: REMOTE_HOST_TYPES, port: REMOTE_HOST_TYPES, user: REMOTE_USER_TYPES, pass: REMOTE_USER_TYPES,
  url: ["webdav"], vendor: ["webdav"], access_key_id: ["s3"], secret_access_key: ["s3"],
  endpoint: ["s3"], region: ["s3"], account: ["b2"], key: ["b2"]
};
function remoteField(key) {
  return $("#r-" + (key === "access_key_id" ? "akey" : key === "secret_access_key" ? "skey" : key));
}
function syncRemoteFields() {
  var be = $("#r-backend").value, oauth = isOauthBackend(be);
  Object.keys(REMOTE_FIELDS).forEach(function (key) {
    var field = remoteField(key);
    field.hidden = REMOTE_FIELDS[key].indexOf(be) < 0;
    if (field.labels.length) field.labels[0].hidden = !editingRemote || field.hidden;
  });
  $("#r-authorize-box").hidden = $("#r-token").hidden = !oauth;
  $("#r-drive-hint").hidden = be !== "drive";
  $("#r-custom-box").hidden = be !== "custom";
  resetAuthorizeUI();
}
function setRemoteForm(remote) {
  editingRemote = remote;
  var edit = !!remote, be = $("#r-backend"), title = $("#r-title"), save = $("#r-save");
  $("#r-form").hidden = $("#r-form").inert = false;
  save.disabled = save.hidden = $("#r-cancel").disabled = false;
  $("#r-hint").hidden = edit;
  $("#r-cancel").hidden = $("#r-secret-hint").hidden = !edit;
  title.dataset.i18n = edit ? "remote_edit" : "remote_add";
  title.textContent = I18N.t(title.dataset.i18n);
  save.dataset.i18n = edit ? "save" : "remote_create";
  save.textContent = I18N.t(save.dataset.i18n);
  $("#r-params").innerHTML = "";
  $("#r-token").value = "";
  $("#r-name").value = edit ? remote.name : "";
  $("#r-name").readOnly = $("#r-custom-backend").readOnly = be.disabled = edit;
  if (be._csTrig) be._csTrig.disabled = edit;
  setSelectValue(be, edit ? remote.backend : "sftp", "custom");
  $("#r-custom-backend").value = be.value === "custom" ? remote.backend : "";
  syncRemoteFields();
  Object.keys(REMOTE_FIELDS).forEach(function (key) {
    var field = remoteField(key);
    field.value = edit && !field.hidden && field.type !== "password" ? remote.params[key] || "" : "";
  });
}
function resetRemoteForm() {
  remoteRequest++;
  setRemoteForm(null);
}
function finishRemoteEdit() {
  var selected = editingRemote && editingRemote.name === $("#d-remote").value;
  resetRemoteForm();
  $(selected ? "#d-remote-field" : "#remotelist").scrollIntoView({ block: "center" });
}
async function editRemote(name) {
  if (!name || $("#r-form").inert) return;
  resetRemoteForm();
  var request = remoteRequest, box = $("#remote-box"), r;
  box.closest("details").open = true;
  box.style.display = "";
  $("#r-title").textContent = I18N.t("ui_loading");
  $("#r-form").hidden = $("#r-hint").hidden = $("#r-save").hidden = true;
  $("#r-cancel").hidden = false;
  $("#remote-head").scrollIntoView({ block: "start" });
  try { r = await helper("remote-get", { name: name }); } catch (e) { r = null; }
  if (request !== remoteRequest) return;
  if (!r || !r.ok || r.name !== name || !r.backend || !r.params) {
    resetRemoteForm(); modalAlert(errMsg(r)); return;
  }
  setRemoteForm(r);
  $("#remote-head").scrollIntoView({ block: "start" });
}
async function addRemote() {
  var save = $("#r-save"), edit = editingRemote, request = remoteRequest;
  if (save.disabled || $("#r-form").hidden) return;
  var name = edit ? edit.name : $("#r-name").value.trim(), be = $("#r-backend").value;
  if (!name) { modalAlert(I18N.t("ui_r_name_needed")); return; }
  // Send only changed fields. The backend retains credentials, redacted URLs
  // and advanced options that the form has never seen.
  var p = {}, backend = be;
  Object.keys(REMOTE_FIELDS).forEach(function (key) {
    if (REMOTE_FIELDS[key].indexOf(be) < 0) return;
    var field = remoteField(key), secret = field.type === "password";
    var value = secret ? field.value : field.value.trim();
    if (edit && (secret ? !value : value === String(edit.params[key] || "").trim())) return;
    if (!edit && !value && ["port", "vendor", "region", "endpoint"].indexOf(key) >= 0) return;
    p[key] = value;
  });
  if (be === "s3" && (!edit || ("endpoint" in p && (!edit.params.provider || /^(AWS|Other)$/.test(edit.params.provider))))) {
    p.provider = p.endpoint ? "Other" : "AWS";
  } else if (isOauthBackend(be)) {
    var tok = $("#r-token").value.trim() || _authorizedToken;
    if (!tok && !edit) { modalAlert(I18N.t("ui_r_auth_needed")); return; }
    if (!edit && be === "drive") p.scope = "drive";
    if (tok) p.token = tok;
  } else if (be === "custom") {
    backend = $("#r-custom-backend").value.trim().toLowerCase();
    if (!/^[a-z0-9]+$/.test(backend)) { modalAlert(I18N.t("ui_r_custom_invalid")); return; }
    collectParamRows(p);
  }
  var args = { name: name, backend: backend, params: p, edit: !!edit }, r;
  save.disabled = $("#r-cancel").disabled = $("#r-form").inert = true;
  try {
    if (edit) {
      r = await confirmRemoteEdit(args);
      if (r === null) return;
    } else r = await helper("remote-add", args);
  } catch (e) { r = null; }
  finally { if (request === remoteRequest) save.disabled = $("#r-cancel").disabled = $("#r-form").inert = false; }
  if (r && r.ok) {
    if (request === remoteRequest) {
      if (edit) finishRemoteEdit(); else resetRemoteForm();
    }
    loadRemotes();
    showToast(I18N.t("saved"));
  } else if (request === remoteRequest) modalAlert(errMsg(r));
}
function confirmRemoteEdit(args) {
  var request = remoteRequest;
  return modalConfirmAction(I18N.t("remote_edit_confirm", { name: args.name }), I18N.t("remote_edit"), function () {
    if (request !== remoteRequest) return null;
    args.confirm_address = true;
    return helper("remote-add", args);
  });
}
// --- custom backend: repeatable key=value parameter rows ------------------
function addParamRow() {
  var box = $("#r-params"); if (!box) return;
  var row = el("div", "param-row");
  var k = el("input", "param-key"); k.type = "text"; k.placeholder = I18N.t("ui_r_key");
  var val = el("input", "param-value"); val.type = "text"; val.placeholder = I18N.t("ui_r_value");
  var del = el("button", "btn small param-del", "×"); del.type = "button";
  del.onclick = function () { box.removeChild(row); };
  row.appendChild(k); row.appendChild(val); row.appendChild(del);
  box.appendChild(row);
}
function collectParamRows(p) {
  var rows = $("#r-params").querySelectorAll(".param-row");
  Array.prototype.forEach.call(rows, function (row) {
    var k = row.querySelector(".param-key").value.trim();
    var v = row.querySelector(".param-value").value;
    if (k && (!editingRemote || v)) p[k] = v;
  });
}
// --- on-device OAuth (authorize in the phone browser, poll for the token) -
// Only one poll runs at a time; the handle is cleared on cancel/done/timeout/
// tab-switch. The engine opens the consent page via an Android VIEW intent.
var _authTimer = null, _authDeadline = 0, _authorizedToken = "", _authActive = false, _authRequest = 0;
var AUTH_TIMEOUT_MS = 300000, AUTH_POLL_MS = 2000;
function stopAuthorizePoll() { if (_authTimer) { clearInterval(_authTimer); _authTimer = null; } }
// opening the consent page backgrounds the webview, which throttles/stops the poll.
// When the app comes back to the foreground, resume: the token is already captured
// by rclone, so one poll completes the remote automatically. The user just returns.
function onAuthForeground() {
  if (!_authActive || document.visibilityState !== "visible") return;
  _authDeadline = Date.now() + AUTH_TIMEOUT_MS;   // do not count time spent in the browser
  if (!_authTimer) _authTimer = setInterval(pollAuthorize, AUTH_POLL_MS);
  pollAuthorize();                                 // check right away on return
}
document.addEventListener("visibilitychange", onAuthForeground);
window.addEventListener("focus", onAuthForeground);
function resetAuthorizeUI() {
  _authRequest++;
  _authorizedToken = "";
  _authActive = false;
  stopAuthorizePoll();
  var status = $("#r-auth-status"), link = $("#r-auth-link"), errBox = $("#r-auth-err");
  var cancel = $("#r-auth-cancel"), authBtn = $("#r-authorize");
  if (status) { status.hidden = true; var sp = status.querySelector(".spinner"); if (sp) sp.style.display = ""; }
  if (link) { link.hidden = true; link.removeAttribute("href"); }
  if (errBox) errBox.textContent = "";
  if (cancel) cancel.hidden = true;
  if (authBtn && authBtn.disabled) {
    authBtn.disabled = $("#r-save").disabled = false;
    clearPendingAuth();
    helper("remote-authorize-cancel").catch(function () {});
  }
}
function authMsg(key) { var m = $("#r-auth-msg"); if (m) m.textContent = I18N.t(key); }
function startAuthorize() {
  var name = $("#r-name").value.trim();
  if (!name) { modalAlert(I18N.t("ui_r_name_needed")); return; }
  var be = $("#r-backend").value;
  if (!isOauthBackend(be)) return;
  resetAuthorizeUI();
  var request = _authRequest;
  $("#r-token").value = "";
  $("#r-authorize").disabled = $("#r-save").disabled = true;
  $("#r-auth-status").hidden = false;
  $("#r-auth-cancel").hidden = false;
  authMsg("ui_r_authorizing");
  helper("remote-authorize", { backend: be }).catch(function () { return null; }).then(function (r) {
    if (request !== _authRequest) return;
    if (!r || !r.ok) { resetAuthorizeUI(); $("#r-auth-err").textContent = errMsg(r); return; }
    if (r.url && /^(https:\/\/|http:\/\/(127\.0\.0\.1|localhost)([:\/]|$))/i.test(r.url)) {
      var link = $("#r-auth-link");
      link.href = r.url; link.rel = "noopener noreferrer"; link.hidden = false;
    }
    _authActive = true;
    // persist the pending remote so we can finish it even if the webview is fully
    // reloaded while backgrounded (recoverPendingAuth() at boot picks it up).
    try { localStorage.setItem("vdb_pending_auth", JSON.stringify({ name: name, backend: be, edit: !!editingRemote })); } catch (e) {}
    _authDeadline = Date.now() + AUTH_TIMEOUT_MS;
    _authTimer = setInterval(pollAuthorize, AUTH_POLL_MS);
  });
}
function clearPendingAuth() { try { localStorage.removeItem("vdb_pending_auth"); } catch (e) {} }
// an authorization still pending when the page was closed, or the tab left, is picked up here: finished = the
// remote is stored without asking for consent again, still waiting = the form comes back and polling goes on.
function recoverPendingAuth() {
  var p, request = _authRequest;
  try { p = JSON.parse(localStorage.getItem("vdb_pending_auth") || "null"); } catch (e) {}
  if (!p || !p.name || !isOauthBackend(p.backend) || $("#r-authorize").disabled) return;
  clearPendingAuth();
  helper("remote-authorize-poll").then(function (r) {
    if (request !== _authRequest) return;
    if (r && r.ok && r.done && r.token) {
      var args = { name: p.name, backend: p.backend, params: { token: r.token }, edit: p.edit === true };
      (args.edit ? confirmRemoteEdit(args) : helper("remote-add", args)).then(function (res) {
        if (res && res.ok) { loadRemotes(); showToast(I18N.t("ui_r_authorized")); }
        else if (res !== null) modalAlert(errMsg(res));
      });
    }
  });
}
function pollAuthorize() {
  if (Date.now() > _authDeadline) {
    cancelAuthorize();
    $("#r-auth-err").textContent = I18N.t("ui_r_auth_timeout");
    return;
  }
  var request = _authRequest;
  helper("remote-authorize-poll").catch(function () { return null; }).then(function (r) {
    if (request !== _authRequest || !_authActive) return;
    if (!r || !r.ok) {
      clearPendingAuth(); stopAuthorizePoll(); resetAuthorizeUI();
      $("#r-auth-err").textContent = errMsg(r || { code: "ERR_AUTHORIZE" });
      return;
    }
    if (r.done) {
      // focus, visibilitychange and the interval can each have a poll in flight:
      // only the first one that sees done may store the remote
      _authActive = false;
      stopAuthorizePoll();
      _authorizedToken = r.token || "";
      $("#r-auth-cancel").hidden = true;
      $("#r-auth-status").querySelector(".spinner").style.display = "none";
      authMsg("ui_r_authorized");
      $("#r-authorize").disabled = $("#r-save").disabled = false;
      clearPendingAuth();
      addRemote();   // store the remote with the freshly obtained token
    }
  });
}
function cancelAuthorize() {
  resetAuthorizeUI();
}
function delRemote(name) {
  modalConfirmAction(I18N.t("confirm_delete", { name: name }), "", function () { return helper("remote-del", { name: name }); }).then(function (r) {
    if (r === null) return;
    if (!r || !r.ok) modalAlert(errMsg(r));
    else if ((editingRemote && editingRemote.name === name) || $("#r-form").hidden) resetRemoteForm();
    loadRemotes();
  });
}
// Populate a <select> with every destination (local + configured) and preselect
// `value`. Shared by the Settings default-destination and the per-backup picker.
function fillDestOptions(sel, value, mode) {
  if (!sel) return; sel.innerHTML = "";
  var allowTypes = Array.isArray(mode) ? mode : mode && destTypesForMode(mode);
  function okType(t) { return !allowTypes || allowTypes.indexOf(t) >= 0; }
  if (okType("local") || okType("internal")) { var o0 = document.createElement("option"); o0.value = "local"; o0.textContent = I18N.t("ui_vol_internal"); sel.appendChild(o0); }
  DESTS.forEach(function (d) {
    if (d.id === "local" || !okType(d.type)) return;
    if (mode === "differential" && d.type === "local" && d.path) return;
    var type = mode === "snapshot" && d.type === "rclone" ? "restic · rclone" : d.type;
    var o = document.createElement("option"); o.value = d.id; o.textContent = (d.name || d.id) + " (" + type + ")"; sel.appendChild(o);
  });
  // Keep the saved ID until dests-list arrives. A scheduled job may also
  // refer to a deleted destination. Never silently redirect it to local.
  if ((!destsLoaded || sel.id === "job-dest" || sel.id === "set-dest") && value && value !== "local" && !destById(value)) {
    var label = destsLoaded ? value + " - " + I18N.t("msg_err_dest_none") : value;
    var pending = el("option", "", label); pending.value = value; sel.appendChild(pending);
  }
  if (!sel.options.length && mode === "snapshot") {
    var key = destsLoaded ? "ui_snapshot_no_dest" : "ui_loading";
    var empty = el("option", "", I18N.t(key)); empty.value = ""; empty.dataset.i18n = key; sel.appendChild(empty);
  }
  setSelectValue(sel, value || "local");
}
// rclone can carry tar versions and a separate password-protected restic
// repository. Differential needs a full with tar indices at this destination.
function destTypesForMode(mode) {
  if (mode === "snapshot") return ["restic", "rclone"];
  if (mode === "mirror" || mode === "differential") return ["local", "rclone"];
  return ["local", "rclone", "gdrive", "telegram"];   // full
}
function fillDestSelect() {
  var sel = $("#set-dest");
  fillDestOptions(sel, _setSaveT && sel ? sel.value : CFG.default_dest, ($("#set-mode") || {}).value || CFG.default_mode);
  var c = $("#cfg-dest"); if (c) fillDestOptions(c, c.value, ["local"]);
}
function syncDestFields() {
  var type = $("#d-type").value;
  var set = function (sel, on) { var e = $(sel); if (e) e.style.display = on ? "" : "none"; };
  $("#d-remote-field").hidden = type !== "rclone";
  set("#d-repo", type === "restic");
  set("#d-pass", type === "restic" || type === "rclone");
  $("#d-snapshot-hint").hidden = type !== "rclone";
  $("#d-repo-label").hidden = $("#d-secret-hint").hidden = $("#d-repo-hint").hidden = !editingDest || type !== "restic";
  set("#d-path", type !== "restic");   // telegram reuses this field for the optional channel name/id
  var label = $("#d-path-label"), path = $("#d-path");
  label.hidden = !editingDest || type === "restic";
  path.dataset.i18nPh = label.dataset.i18n = type === "telegram" ? "ph_tg_channel" : "ph_dest_path";
  path.placeholder = label.textContent = I18N.t(label.dataset.i18n);
  set("#d-browse", type === "local");   // folder browser only makes sense for a local path
  set("#remote-box", type === "rclone");
  syncRemoteButton();
  var ghint = $("#d-gdrive-hint"); if (ghint) ghint.hidden = (type !== "gdrive");
  var rhint = $("#d-restic-hint"); if (rhint) rhint.hidden = (type !== "restic");
  // the path field is an optional remote sub-folder for rclone/gdrive (local uses it as a folder,
  // telegram as the channel): show the sub-folder hint only where it means a remote sub-folder.
  var phint = $("#d-path-hint"); if (phint) phint.hidden = !(type === "rclone" || type === "gdrive");
}
// jump to the Add-cloud-remote section and briefly highlight it, so choosing the
// rclone destination type makes clear that a remote is required and where to add it.
function focusAddRemote() {
  resetRemoteForm();
  var box = $("#remote-box"); if (!box) return;
  box.style.display = "";
  var head = $("#remote-head") || box;
  if (head.scrollIntoView) head.scrollIntoView({ behavior: "smooth", block: "start" });
  box.classList.remove("flash-target"); void box.offsetWidth;
  box.classList.add("flash-target");
  setTimeout(function () { box.classList.remove("flash-target"); }, 1700);
}
// folder browser for a local destination path (confined to shared storage)
var _dirCur = "/storage/emulated/0", _dirMode = "dir", _dirTarget = "#d-path";
// mode: "dir" (folders only) | "file" (files only) | "both" (files and folders)
function openDirPicker(targetSel, mode) {
  targetSel = targetSel || "#d-path";
  _dirMode = mode || "dir"; _dirTarget = targetSel;
  var m = $("#dir-modal"); m.hidden = false;
  var t = $("#dir-title"); if (t) t.textContent = I18N.t(_dirMode === "file" ? "ui_dir_title_file" : _dirMode === "both" ? "ui_dir_title_both" : "ui_dir_title");
  var ub = $("#dir-use"); if (ub) ub.hidden = (_dirMode === "file");
  var nb = $("#dir-new"); if (nb) nb.hidden = (_dirMode !== "dir");  // new folder only when picking a destination folder
  var nr = $("#dir-newrow"); if (nr) nr.hidden = true;
  var start = $(targetSel).value;
  loadDir((start && start.charAt(0) === "/") ? start : "/storage/emulated/0");
  loadVolumes();
  $("#dir-cancel").onclick = function () { m.hidden = true; };
  $("#dir-use").onclick = function () { if (!_dirCur) return; $(targetSel).value = _dirCur; m.hidden = true; };
  if (nb) nb.onclick = function () { var r = $("#dir-newrow"); if (r) { r.hidden = !r.hidden; if (!r.hidden) $("#dir-newname").focus(); } };
  $("#dir-newok").onclick = function () {
    var name = ($("#dir-newname").value || "").trim(); if (!name) return;
    helper("make-dir", { path: _dirCur, name: name }).then(function (r) {
      if (!r || !r.ok) { modalAlert(errMsg(r)); return; }
      $("#dir-newname").value = ""; $("#dir-newrow").hidden = true; loadDir(r.path);
    });
  };
}
// quick-jump chips for each storage volume (internal + any SD card / USB), so a
// destination on removable media is one tap away instead of climbing to /storage.
function loadVolumes() {
  var box = $("#dir-vols"); if (!box) return;
  box.innerHTML = "";
  helper("list-volumes").then(function (r) {
    var vols = (r && r.volumes) ? r.volumes : [];
    if (vols.length < 2) return;   // only internal: no shortcut worth showing
    vols.forEach(function (v) {
      var label = v.removable ? (I18N.t("ui_vol_sd") + (v.id ? " · " + v.id : "")) : I18N.t("ui_vol_internal");
      var c = el("button", "vol-chip", label);
      c.title = v.path;
      c.onclick = function () { loadDir(v.path); };
      box.appendChild(c);
    });
  });
}
var _dirSeq = 0;
function loadDir(path) {
  var seq = ++_dirSeq; $("#dir-use").disabled = true;
  var ul = $("#dir-list"); ul.innerHTML = "<li class='muted'>" + I18N.t("apps_loading") + "</li>";
  helper("list-dirs", _dirMode === "dir" ? { path: path } : { path: path, files: true }).then(function (r) {
    if (seq !== _dirSeq) return;
    if (!r || !r.ok) {   // a path that does not exist (yet) must still leave a way to browse
      _dirCur = ""; ul.innerHTML = ""; $("#dir-path").textContent = errMsg(r);
      var home = "/storage/emulated/0"; if (path === home) return;
      var hl = el("li", "row"), hg = el("div", "grow", home); rowAction(hl, hg, function () { loadDir(home); });
      hl.appendChild(hg); ul.appendChild(hl); return;
    }
    $("#dir-use").disabled = false;
    _dirCur = r.path; $("#dir-path").textContent = r.path; ul.innerHTML = "";
    if (r.parent) {
      var up = el("li", "row"), ug = el("div", "grow", ".."); up.appendChild(ug);
      rowAction(up, ug, function () { loadDir(r.parent); }); ul.appendChild(up);
    }
    (r.dirs || []).forEach(function (name) {
      var li = el("li", "row"), g = el("div", "grow", name + "/"); li.appendChild(g);
      rowAction(li, g, function () { loadDir(r.path + "/" + name); }); ul.appendChild(li);
    });
    if (_dirMode !== "dir") (r.files || []).forEach(function (name) {
      var li = el("li", "row"), g = el("div", "grow", name); li.appendChild(g);
      rowAction(li, g, function () { $(_dirTarget).value = r.path + "/" + name; $("#dir-modal").hidden = true; });
      ul.appendChild(li);
    });
  });
}
function destById(id) {
  for (var i = 0; i < DESTS.length; i++) if (DESTS[i].id === id) return DESTS[i];
  return null;
}
function publicRepo(d) {
  return /[@?]/.test(d.repo || "") ? "" : d.repo || "";
}
function fillDestForm(dest) {
  editingDest = dest;
  var d = dest || {}, form = $("#d-form"), type = $("#d-type"), title = $("#d-title");
  title.dataset.i18n = dest ? "dest_edit" : "dest_add";
  title.textContent = I18N.t(title.dataset.i18n);
  $("#d-cancel").hidden = !dest;
  var input = $("#d-id");
  input.dataset.i18nPh = dest ? "dest_name" : "ph_dest_id";
  input.placeholder = I18N.t(input.dataset.i18nPh);
  input.value = d.name || d.id || "";
  // Keep the storage type and ID stable for all jobs and existing backups.
  setSelectValue(type, d.type || "local");
  type.disabled = !!dest;
  form.querySelectorAll("#d-type + .segmented .segment").forEach(function (b) { b.disabled = !!dest; });
  $("#d-path").value = d.type === "restic" ? "" : d.path || "";
  $("#d-repo").value = publicRepo(d);
  $("#d-pass").value = "";
  fillRemoteSelect(d.type === "rclone" ? d.remote || "" : "");
  resetRemoteForm();
  syncDestFields();
  form.open = !!dest;
  if (dest) form.scrollIntoView({ block: "start" });
}
async function addDest() {
  var save = $("#d-save"), edit = editingDest;
  if (save.disabled) return;
  var type = edit ? edit.type : $("#d-type").value, name = $("#d-id").value.trim();
  if (!name || name === "local") { modalAlert(I18N.t("msg_err_dest_id")); return; }
  var d = {
    id: edit ? edit.id : name, name: name, type: type, edit: !!edit
  };
  if (type === "restic") {
    d.repo = $("#d-repo").value.trim();
    if (!d.repo) { modalAlert(I18N.t("msg_err_no_repo")); return; }
  } else d.path = $("#d-path").value.trim();
  if (type === "rclone") {
    d.remote = $("#d-remote").value;
    if (!d.remote || (!(edit && edit.remote === d.remote) && !REMOTES.some(function (rm) { return rm.name === d.remote; }))) {
      modalAlert(I18N.t("msg_err_dest_config")); return;
    }
  }
  if ((type === "restic" || type === "rclone") && $("#d-pass").value) d.password = $("#d-pass").value;
  // Match repo_prefix on the worker, including an absolute remote root.
  function folder(path) { return /^\/+$/.test(path) ? "/" : (path || "").replace(/\/+$/, ""); }
  var moved = edit && edit.snapshot_ready && (d.remote !== edit.remote || folder(d.path) !== folder(edit.path));
  var r;
  save.disabled = $("#dests").inert = true;
  try {
    if (moved && !d.password && !(await modalConfirm(I18N.t("dest_snapshot_move")))) return;
    r = await helper("dest-add", d);
  } catch (e) { r = null; }
  finally { save.disabled = $("#dests").inert = false; }
  if (!r || !r.ok) {
    modalAlert(edit && type === "restic" && !d.password && d.repo !== edit.repo && r && r.code === "ERR_CREDENTIAL_WRITE" ?
      I18N.t("dest_repo_hint") : errMsg(r)); return;
  }
  if (editingDest === edit) fillDestForm(null);
  loadDests();
  showToast(I18N.t("saved"));
  if (!edit && type === "gdrive") setupGdrive(d.id);
  if (!edit && type === "telegram") setupTelegram(d.id);
  if (r.removable && !CFG.encrypt_data) modalAlert(I18N.t("msg_removable_unencrypted"), I18N.t("ui_removable_title"));
}
function testDest(id) {
  var d = destById(id), name = d && d.name || id;
  if (d && d.type === "gdrive") { setupGdrive(id); return; }
  helper("dest-test", { id: id, timeout: 20 }, false, 30000).then(function (r) {
    if (offerCloudFetch(r, function () { testDest(id); })) return;
    modalAlert(name + ": " + ((r && r.ok && r.reachable) ? I18N.t("dest_ok") : errMsg(r)));
  }).catch(function () { modalAlert(name + ": " + errMsg()); });
}
function delDest(id) {
  var name = (destById(id) || {}).name || id;
  modalConfirmAction(I18N.t("confirm_delete", { name: name }), "", function () { return helper("dest-del", { id: id }); }).then(function (r) {
    if (r === null) return;
    if (!r || !r.ok) modalAlert(errMsg(r));
    else if (editingDest && editingDest.id === id) fillDestForm(null);
    loadDests();
  });
}

// --- Google Drive companion (opt-in, on-demand) -------------------------
function showCompanionHma() {
  var box = $("#companion-hma"); if (!box) return;
  var pkg = $("#companion-hma-pkg");
  if (pkg) pkg.textContent = I18N.t("companion_hma_pkg", { pkg: COMPANION_PKG });
  box.hidden = false;
  if (box.scrollIntoView) box.scrollIntoView({ block: "center" });
}
// SUSFS reminder: shown on the Backups tab when local backups exist, nudging the
// user to hide the backup folder with SUSFS (its presence can reveal root, just like
// the companion app). SUSFS does the hiding; this only points there. Session dismiss.
function showSusfsNotice() {
  var box = $("#susfs-notice"); if (!box || SUSFS_DISMISSED) return;
  var p = $("#susfs-notice-path");
  if (p) p.textContent = I18N.t("susfs_notice_path", { path: "/sdcard/VDBackup" });
  box.hidden = false;
}
function openHmaList() {
  var cmd = "monkey -p " + shq(HMA_OSS_PKG) + " -c android.intent.category.LAUNCHER 1";
  execCommand(cmd).then(function (r) {
    if (!r || r.errno !== 0) modalAlert(I18N.t("companion_hma_open_fail"));
  }).catch(function () { modalAlert(I18N.t("companion_hma_open_fail")); });
}
function launchConsent() {
  var res = "/data/data/" + COMPANION_PKG + "/files/consent." + Date.now();
  return execCommand("env -u LD_LIBRARY_PATH -u LD_PRELOAD /system/bin/am start -n " + shq(COMPANION_PKG + "/.ConsentActivity") + " -e result " + shq(res));
}
function driveTest(id, installed) {   // installed: the companion was just set up, so do not start over
  return helper("dest-test", { id: id }).then(function (r) {
    if (r && r.ok) { modalAlert(I18N.t("msg_dest_drive_ready")); return true; }
    var code = r && r.code;
    if (code === "ERR_COMPANION" && !installed) return setupGdrive(id);
    if (DRIVE_CONSENT_CODES.indexOf(code) >= 0) {
      return modalConfirm(I18N.t("msg_dest_consent_prompt")).then(function (ok) {
        if (!ok) return false;
        return launchConsent().then(function (x) {
          modalAlert(I18N.t((x && x.errno === 0) ? "msg_dest_consent_launched" : "msg_dest_consent_failed"));
          return false;
        });
      });
    }
    modalAlert(id + ": " + errMsg(r));
    return false;
  });
}
function setupGdrive(id) {
  return helper("companion-status").then(function (s) {
    if (s && s.installed) return driveTest(id, true);
    modalAlert(I18N.t("msg_dest_companion_installing"));
    return helper("companion-install").then(function (r) {
      if (r && r.code === "ERR_COMPANION") { modalAlert(I18N.t("msg_dest_companion_unavailable")); return false; }
      if (!r || !r.ok) { modalAlert(errMsg(r)); return false; }
      if (r.hma) showCompanionHma();
      return driveTest(id, true);
    });
  });
}

// Telegram destination: after adding it, make sure the account is logged in (the session
// lives encrypted on-device); if not, drive the phone -> code -> 2FA login flow.
function setupTelegram(id) {
  return helper("telegram-check").then(function (r) {
    if (r && r.ok && r.is_auth) return true;   // check-auth reports .is_auth (bool), not a user field
    return openTelegramLogin();
  }).catch(function () { return openTelegramLogin(); });
}
function openTelegramLogin() {
  return new Promise(function (resolve) {
    var m = $("#tg-login"), phoneStep = $("#tg-step-phone"), codeStep = $("#tg-step-code");
    var phone = $("#tg-phone"), code = $("#tg-code"), tfa = $("#tg-2fa"), err = $("#tg-err"), next = $("#tg-next");
    var state = "phone", ph = "";
    phone.value = ""; code.value = ""; tfa.value = ""; tfa.hidden = true; err.textContent = "";
    phoneStep.hidden = false; codeStep.hidden = true; next.disabled = false;
    next.textContent = I18N.t("ui_tg_send_code");
    m.hidden = false; setTimeout(function () { phone.focus(); }, 0);
    function close(v) { m.hidden = true; next.onclick = null; $("#tg-cancel").onclick = null; resolve(v); }
    $("#tg-cancel").onclick = function () { close(false); };
    next.onclick = function () {
      err.textContent = "";
      if (state === "phone") {
        ph = phone.value.trim(); if (!ph) { err.textContent = I18N.t("msg_err_invalid_phone"); return; }
        next.disabled = true;
        helper("telegram-send-code", { phone: ph }).then(function (r) {
          next.disabled = false;
          if (!r || r.ok === false) { err.textContent = errMsg(r); return; }
          state = "code"; phoneStep.hidden = true; codeStep.hidden = false;
          next.textContent = I18N.t("ui_tg_sign_in"); setTimeout(function () { code.focus(); }, 0);
        }).catch(function () { next.disabled = false; err.textContent = errMsg(); });
      } else {
        var cd = code.value.trim(); if (!cd) { err.textContent = I18N.t("ph_tg_code"); return; }
        var args = { phone: ph, code: cd }; if (!tfa.hidden && tfa.value) args.password = tfa.value;
        next.disabled = true;
        helper("telegram-sign-in", args).then(function (r) {
          next.disabled = false;
          if (r && r.ok && r.user) { close(true); return; }
          if (r && r.code === "2FA_REQUIRED") { tfa.hidden = false; err.textContent = I18N.t("msg_tg_2fa_needed"); setTimeout(function () { tfa.focus(); }, 0); return; }
          err.textContent = errMsg(r);
        }).catch(function () { next.disabled = false; err.textContent = errMsg(); });
      }
    };
  });
}

// Cloud lists only carry transport identifiers. Decode the UTC archive stamp,
// or the offset-bearing Restic time, before comparing or showing local dates.
function tgParseName(name) {
  var m = (name || "").match(/^([A-Za-z0-9_]+(?:\.[A-Za-z0-9_]+)+)__(\d{8}T\d{6}Z(?:-[a-f0-9]{12})?)_(\d+)\.vdb\.tar$/);
  return m && { pkg: m[1], ts: m[2], vc: m[3] };
}
function cloudTime(b, info) {
  var stamp = info ? info.ts : String(b.time || b.tsvc || "");
  var m = stamp.match(/^(\d{4})(\d{2})(\d{2})T(\d{2})(\d{2})(\d{2})Z(?:-[a-f0-9]{12})?(?:_-?\d+)?$/);
  if (m) return Date.UTC(+m[1], +m[2] - 1, +m[3], +m[4], +m[5], +m[6]);
  if (b.dtype === "restic") return Date.parse(stamp.replace(" ", "T"));
  if (b.date == null) return NaN;
  var n = Number(b.date);
  return isNaN(n) ? Date.parse(b.date) : n < 1e12 ? n * 1000 : n;
}
function cloudUserLabel(user) {
  if (user == null) return I18N.t("ui_cloud_unknown");
  if (user === 0) return I18N.t("ui_cloud_owner");
  var profile = USERS.find(function (u) { return Number(u.id) === user; });
  var name = profile && profile.name;
  if (user === 999 || /^(xspace|dual apps|双开)$/i.test(name)) name = I18N.t("ui_cloud_clone");
  return (name || I18N.t("ui_user_label")) + " (" + user + ")";
}
function cloudSnapshotRef(b) {
  var fullId = /^[a-f0-9]{64}$/;
  if (b.dtype !== "restic" || !b.package || b.package === "?" || typeof b.dest !== "string" || !b.dest ||
      typeof b.snapshot_id !== "string" || !fullId.test(b.snapshot_id) ||
      typeof b.repo_id !== "string" || !fullId.test(b.repo_id) ||
      typeof b.snapshot !== "string" || !/^[0-9a-f]{8,64}$/.test(b.snapshot) || !b.snapshot_id.startsWith(b.snapshot)) return null;
  return { dest: b.dest, snapshot: b.snapshot_id, repo_id: b.repo_id };
}
function cloudGroups(items, target) {
  var groups = new Map(), installed = new Map(), labels = new Map(), known = new Set();
  APPS.forEach(function (app) { installed.set(app.package, app); });
  BACKUPS.forEach(function (b) { if (b.label && !labels.has(b.package)) labels.set(b.package, b.label); });
  items.forEach(function (b) {
    var tg = b.dtype === "telegram", info = tg && tgParseName(b.name);
    var pkg = tg ? (info ? info.pkg : b.name) : b.package;
    // An archive name alone says nothing about the source Android user.
    var user = b.user == null ? null : Number(b.user);
    var key = JSON.stringify([pkg, user]), g = groups.get(key);
    if (!g) {
      g = { pkg: pkg, user: user, app: installed.get(pkg), entries: [] };
      groups.set(key, g);
    }
    var time = cloudTime(b, info);
    var text = isFinite(time) ? shortDate(new Date(time).toISOString()) : "";
    var ref = cloudSnapshotRef(b);
    var id = JSON.stringify([b.dtype, b.dest, ref ? ref.snapshot : b.snapshot, ref && ref.repo_id, b.rref, b.folder, b.message_id, b.name]);
    var valid = tg ? info && /^-?\d+$/.test(b.message_id) : pkg && pkg !== "?" && b.dest &&
      (b.dtype === "restic" ? b.snapshot : b.rref && (b.dtype !== "gdrive" || b.folder));
    var fraction = b.dtype === "restic" && String(b.time).match(/T\d\d:\d\d:\d\d(\.\d+)/);
    g.entries.push({ b: b, info: info, id: id, ref: ref, user: user, time: text ? time : -Infinity, text: text,
                     fraction: fraction ? Number(fraction[1]) : 0,
                     enabled: !!valid && (user == null || user === target) });
    if (user === target) known.add(pkg);
  });
  function newest(a, b) {
    // Date.parse truncates Restic fractional seconds to milliseconds.
    return b.time - a.time || (b.fraction - a.fraction) || a.id.localeCompare(b.id);
  }
  groups.forEach(function (g) {
    g.entries.sort(newest);
    var meta = g.entries.find(function (e) { return e.b.meta && e.b.meta.label; });
    g.label = (g.app && g.app.label) || (meta && meta.b.meta.label) || labels.get(g.pkg) || "";
    g.latest = g.entries[0];
    // Prefer an identified copy for this profile over an unclassified archive of the same app.
    g.auto = g.latest.enabled && (g.entries.length === 1 || !!g.latest.text) && (g.user != null || !known.has(g.pkg));
  });
  return Array.from(groups.values()).sort(function (a, b) { return newest(a.latest, b.latest); });
}

function clearCloudList(box) {
  if (iconObserver) box.querySelectorAll(".app-ic").forEach(function (ic) { iconObserver.unobserve(ic); });
  box.innerHTML = "";
}
function beginCloudPicker(prefix) {
  var modal = $(prefix + "-backups"), box = $(prefix + "-backups-list");
  clearCloudList(box);
  box.appendChild(el("li", "muted", I18N.t("apps_loading")));
  $(prefix + "-restoresel").hidden = $(prefix + "-batchbar").hidden = $(prefix + "-filters").hidden = true;
  $(prefix + "-selcount").textContent = I18N.t("ui_selected_n", { n: 0 });
  if (prefix === "#rc") $("#rc-deletesel").hidden = true;
  modal.hidden = false;
  // A slow response from a previous open must not reset the current selection.
  var request = { box: box, current: function () { return box.cloudRequest === request; } };
  box.cloudRequest = request;
  $(prefix + "-backups-close").onclick = function () {
    box.cloudRequest = null; modal.hidden = true; clearCloudList(box);
  };
  return request;
}

// Both pickers use the same filter scope and ordered selection. Never send
// hidden search/date results, or promote an older backup to latest on its day.
function renderCloudBackups(prefix, items, notices, previous) {
  var modal = $(prefix + "-backups"), box = $(prefix + "-backups-list");
  var search = $(prefix + "-backups-search"), date = $(prefix + "-date");
  var target = activeUser, groups = cloudGroups(items, target), mode = "all";
  var selected = new Set(), defaults = [], rows = [], summaries = [];
  var request = box.cloudRequest, renderVersion = 0, sizeQueue = new Map(), sizeLoading = false;
  var go = $(prefix + "-restoresel");
  var remove = prefix === "#rc" ? $("#rc-deletesel") : null;
  if (request) request.resume = drainHistorySizes;
  if (remove) remove.hidden = !groups.some(function (g) { return g.entries.some(function (e) { return e.ref; }); });
  go.hidden = $(prefix + "-batchbar").hidden = $(prefix + "-filters").hidden = !groups.length;
  search.value = previous ? previous.search : ""; search.hidden = groups.length < 6 && !search.value;
  date.value = previous ? previous.date : groups.length ? groups[0].latest.text.slice(0, 10) : "";
  $(prefix + "-filter-date").disabled = !date.value;
  function deletionSelection() {
    var refs = new Map();
    selected.forEach(function (e) { if (e.ref && !refs.has(e.id)) refs.set(e.id, e); });
    return Array.from(refs.values());
  }
  function canRestore() {
    return selected.size > 0 && Array.from(selected).every(function (e) { return e.enabled; });
  }
  function sync() {
    var n = selected.size;
    $(prefix + "-selcount").textContent = I18N.t("ui_selected_n", { n: n });
    go.disabled = !canRestore();
    if (remove && !remove.hidden) {
      var count = deletionSelection().length;
      remove.disabled = !count;
      remove.textContent = I18N.t("ui_cloud_delete_selected", { n: count });
    }
    rows.forEach(function (e) { e.cb.checked = selected.has(e); });
    summaries.forEach(function (s) {
      var checked = s.entries.filter(function (e) { return selected.has(e); }).length;
      s.node.textContent = I18N.t("ui_cloud_history", { n: s.entries.length }) +
        (checked ? " · " + I18N.t("ui_selected_n", { n: checked }) : "");
    });
    // Individual actions close the picker and discard a batch selection.
    box.classList.toggle("cloud-selecting", n > 0);
    document.querySelectorAll(prefix + "-backups-list .tgb-acts button").forEach(function (b) { b.disabled = n > 0; });
  }
  function selectLatest() { selected = new Set(defaults); sync(); }
  $(prefix + "-selall").onclick = selectLatest;
  $(prefix + "-selnone").onclick = function () { selected.clear(); sync(); };
  go.onclick = function () {
    if (canRestore()) startCloudBatchRestore(Array.from(selected, function (e) { return e.b; }), modal, target, drainHistorySizes);
  };
  if (remove) remove.onclick = function () {
    if (!request || !request.current() || modal.hidden || modal.inert) return;
    var picked = deletionSelection();
    if (!picked.length) return;
    var state = { mode: mode, search: search.value, date: date.value,
                  selected: new Set(Array.from(selected, function (e) { return e.id; })) };
    startCloudSnapshotDelete(picked, modal, request, function (deleted) {
      if (!request.current()) return;
      // Keep failures and other selected backups. A newly promoted latest backup must never be checked automatically.
      deleted.forEach(function (id) { state.selected.delete(id); });
      openRcloneBackups(state);
    });
  };
  function version(g, e, head) {
    rows.push(e);
    e.label = g.label;
    var row = el("div", "tgb-ver"), pick = el("label", "cloud-pick"), txt = el("span", "tgb-info");
    var cb = e.cb = el("input", "selbox");
    cb.type = "checkbox"; cb.disabled = !e.enabled && !e.ref;
    cb.onchange = function () {
      if (cb.checked) selected.add(e); else selected.delete(e);
      sync();
    };
    pick.appendChild(cb);
    if (head) {
      var title = el("span", "name", g.label || g.pkg);
      if (g.app) {
        var ic = el("span", "app-ic", (g.label || g.pkg).charAt(0).toUpperCase());
        ic.dataset.pkg = g.pkg; ic.dataset.vc = String(g.app.versionCode || 0);
        if (iconObserver) iconObserver.observe(ic); else loadIcon(ic);
        pick.appendChild(ic);
      }
      txt.appendChild(title);
      if (g.label) txt.appendChild(el("span", "pkg", g.pkg));
      if (prefix === "#tg" && !g.app) txt.appendChild(statusBadge("warn", I18N.t("ui_tg_not_installed")));
    }
    var b = e.b, latest = e === g.latest;
    var line = el("span", "tgb-date", e.text || b.tsvc || (e.info && e.info.ts) || b.name);
    line.appendChild(el("span", latest ? "badge ok" : "badge", I18N.t(latest ? "ui_tg_latest" : "ui_cloud_older")));
    txt.appendChild(line);
    var bits = [cloudUserLabel(g.user)];
    if (b.dest) bits.push((destById(b.dest) || {}).name || b.dest);
    if (b.snapshot) bits.push("restic " + (e.ref ? e.ref.snapshot.slice(0, 12) : b.snapshot));
    if (b.dtype !== "restic" && b.size) bits.push(fmtSize(b.size));
    if (e.info && e.info.vc !== "0") bits.push("v" + e.info.vc);
    var sub = el("span", "sub", bits.join(" · "));
    if (b.dtype === "restic") {
      e.sizeNode = el("span", "cloud-snapshot-size", sizeText(b.size));
      sub.appendChild(e.sizeNode);
    }
    txt.appendChild(sub);
    if (g.user != null && g.user !== target) txt.appendChild(el("span", "sub warn", I18N.t(e.ref ? "ui_cloud_delete_only" : "ui_cloud_switch")));
    pick.appendChild(txt); row.appendChild(pick);
    if (e.enabled) row.appendChild(cloudActions(b, modal, target, drainHistorySizes));
    return row;
  }
  function sizeText(size) {
    return " · " + (size == null ? I18N.t("ui_cloud_size_unknown") : fmtSize(size));
  }
  function loadHistorySizes(history, older, rendered) {
    if (rendered !== renderVersion) return;
    older.forEach(function (e) {
      var b = e.b;
      if (b.dtype !== "restic" || b.size != null || !b.dest || !b.snapshot) return;
      sizeQueue.set(e, history);
    });
    drainHistorySizes();
  }
  async function drainHistorySizes() {
    if (sizeLoading) return;
    sizeLoading = true;
    try {
      for (var [e, history] of sizeQueue) {
        // Keep undispatched requests for the still-open picker to resume after confirmation.
        if (modal.hidden || modal.inert || (request && !request.current())) return;
        var b = e.b;
        if (history.open && b.size == null) {
          try {
            var r = await helper("snapshot-size", { dest: b.dest, snapshot: b.snapshot, timeout: 20 }, false, 30000);
            if (r && r.ok && Number.isSafeInteger(r.size) && r.size >= 0) {
              b.size = r.size;
              if (e.sizeNode) e.sizeNode.textContent = sizeText(b.size);
            }
          } catch (err) { /* Keep the size unknown and allow retry on the next expansion. */ }
        }
        // Rendering a new history can replace this entry during the request.
        if (sizeQueue.get(e) === history) sizeQueue.delete(e);
      }
    } finally { sizeLoading = false; }
  }
  function render() {
    var query = search.value.trim().toLowerCase();
    var rendered = ++renderVersion;
    sizeQueue.clear();
    clearCloudList(box); rows = []; summaries = []; defaults = [];
    notices.forEach(function (n) {
      var li = el("li", n.empty ? "row muted" : "row warn");
      li.appendChild(el("div", "grow", n.text)); box.appendChild(li);
    });
    groups.forEach(function (g) {
      if (query && (g.pkg + " " + g.label).toLowerCase().indexOf(query) < 0) return;
      var shown = g.entries;
      if (mode === "latest") shown = [g.latest];
      if (mode === "date") shown = shown.filter(function (e) { return e.text && e.text.slice(0, 10) === date.value; });
      if (!shown.length) return;
      if (g.auto && shown[0] === g.latest) defaults.push(g.latest);
      var card = el("li", "tgb-card");
      card.appendChild(version(g, shown[0], true));
      if (shown.length > 1) {
        var history = el("details", "tgb-group"), title = el("summary", "tgb-head"), list = el("div", "tgb-vers");
        var older = shown.slice(1);
        summaries.push({ node: title, entries: older });
        history.open = older.some(function (e) { return selected.has(e); });
        older.forEach(function (e) { list.appendChild(version(g, e, false)); });
        history.addEventListener("toggle", function () {
          if (history.open) loadHistorySizes(history, older, rendered);
        });
        history.appendChild(title); history.appendChild(list); card.appendChild(history);
      }
      box.appendChild(card);
    });
    if (!rows.length && (groups.length || !notices.length)) {
      box.appendChild(el("li", "muted", I18N.t(groups.length ? "ui_cloud_none" :
        prefix === "#tg" ? "ui_tg_no_backups" : "ui_rc_no_backups")));
    }
    var visible = new Set(rows);
    selected.forEach(function (e) { if (!visible.has(e)) selected.delete(e); });
    box.scrollTop = 0;
    sync();
  }
  var modes = ["all", "latest", "date"];
  function filter(value) {
    mode = value; date.hidden = mode !== "date";
    modes.forEach(function (k) {
      var button = $(prefix + "-filter-" + k);
      button.classList.toggle("on", mode === k);
      button.setAttribute("aria-pressed", String(mode === k));
    });
    render();
  }
  modes.forEach(function (k) { $(prefix + "-filter-" + k).onclick = function () { filter(k); }; });
  date.onchange = search.oninput = render;
  if (previous) {
    var byId = new Map();
    groups.forEach(function (g) {
      g.entries.forEach(function (e) {
        if (e.enabled || e.ref) byId.set(e.id, e);
      });
    });
    previous.selected.forEach(function (id) { if (byId.has(id)) selected.add(byId.get(id)); });
    filter(previous.mode);
  } else {
    filter("all"); selectLatest();
  }
}

// Render from the same fixed set of full repository/snapshot IDs that will be dispatched.
function renderSnapshotDeletion(list, entries, failures) {
  list.innerHTML = "";
  var groups = new Map();
  function pad(n) { return ("0" + n).slice(-2); }
  function localTime(e) {
    if (!e.text) return I18N.t("ui_cloud_delete_time_unknown");
    var date = new Date(e.time), offset = -date.getTimezoneOffset(), minutes = Math.abs(offset);
    return e.text + ":" + pad(date.getSeconds()) + " UTC" + (offset < 0 ? "-" : "+") +
      pad(Math.floor(minutes / 60)) + ":" + pad(minutes % 60);
  }
  entries.forEach(function (e) {
    if (failures && !failures.has(e)) return;
    var key = JSON.stringify([e.b.package, e.user, e.ref.dest]);
    if (!groups.has(key)) groups.set(key, []);
    groups.get(key).push(e);
  });
  groups.forEach(function (copies) {
    var first = copies[0], pkg = first.b.package, dest = first.ref.dest, name = (destById(dest) || {}).name;
    var row = el("li"), times = el("ul");
    row.appendChild(el("strong", null, (first.label || pkg) + " · " + I18N.t("ui_cloud_delete_group_count", { n: copies.length })));
    if (first.label) row.appendChild(el("div", "snapshot-delete-meta", pkg));
    row.appendChild(el("div", null, cloudUserLabel(first.user) + " · " + (name && name !== dest ? name + " (" + dest + ")" : dest)));
    copies.forEach(function (e) {
      var copy = el("li", null, localTime(e));
      copy.appendChild(el("div", "snapshot-delete-meta", "restic " + e.ref.snapshot.slice(0, 12)));
      if (failures) copy.appendChild(el("div", "snapshot-delete-reason", failures.get(e)));
      times.appendChild(copy);
    });
    row.appendChild(times); list.appendChild(row);
  });
  list.scrollTop = 0;
  list.hidden = !groups.size;
}

function startCloudSnapshotDelete(picked, picker, request, refresh) {
  var modal = $("#snapshot-delete-modal"), list = $("#snapshot-delete-list"), summary = $("#snapshot-delete-summary");
  var ack = $("#snapshot-delete-ack"), confirm = $("#snapshot-delete-confirm"), cancel = $("#snapshot-delete-cancel");
  var progress = $("#snapshot-delete-progress"), ackRow = $("#snapshot-delete-ack-row");
  if (!modal.hidden) return;
  renderSnapshotDeletion(list, picked);
  $("#snapshot-delete-title").textContent = I18N.t("ui_cloud_delete_title");
  summary.textContent = I18N.t("ui_cloud_delete_review", { n: picked.length });
  cancel.textContent = I18N.t("ui_import_cancel");
  progress.hidden = confirm.disabled = true;
  ack.checked = ackRow.hidden = confirm.hidden = cancel.disabled = false;
  picker.inert = true;
  modal.hidden = false;
  ack.onchange = function () { confirm.disabled = !ack.checked; };
  cancel.onclick = function () {
    if (cancel.disabled) return;
    ack.onchange = confirm.onclick = cancel.onclick = null;
    ack.checked = false; confirm.disabled = true;
    modal.hidden = true; list.innerHTML = "";
    picker.inert = false;
    var current = request.box.cloudRequest;
    if (current && current.resume) current.resume();
  };
  confirm.onclick = async function () {
    if (confirm.disabled || !ack.checked || modal.hidden || !request.current()) return;
    // No second submission or dismissal once forget has started. A lost response is a
    // failure to verify deletion, never permission to repeat a destructive request.
    ack.onchange = confirm.onclick = null;
    cancel.disabled = confirm.disabled = ackRow.hidden = true;
    progress.hidden = false;
    var deleted = new Set(), failures = new Map();
    for (var i = 0; i < picked.length; i++) {
      progress.textContent = I18N.t("ui_cloud_delete_progress", { done: i, n: picked.length });
      var e = picked[i], result;
      try { result = await helper("snapshot-forget", e.ref, false, 30000); }
      catch (err) { result = { code: "ERR_BRIDGE" }; }
      if (result && result.ok === true && result.deleted === e.ref.snapshot) deleted.add(e.id);
      else failures.set(e, errMsg({ code: (result && result.code) || "ERR_PARSE" }));
    }
    $("#snapshot-delete-title").textContent = I18N.t("ui_cloud_delete_finished");
    summary.textContent = I18N.t("ui_cloud_delete_result", { deleted: deleted.size, failed: failures.size });
    renderSnapshotDeletion(list, picked, failures);
    progress.hidden = confirm.hidden = true;
    cancel.textContent = I18N.t("ui_close"); cancel.disabled = false;
    refresh(deleted);
  };
}

function startCloudBatchRestore(picked, modal, target, onPickerResume) {
  if (!picked.length) return;
  // Preserve selection order, including multiple versions of one app. Only send
  // transport identifiers. The worker resolves each published local path itself.
  var cloud = picked.map(function (b) {
    if (b.dtype === "telegram") {
      var info = tgParseName(b.name);
      if (info && b.message_id != null) return { dtype: "telegram", package: info.pkg, message_id: b.message_id, name: b.name };
    } else if (b.dest && b.package) {
      var item = { dtype: b.dtype, dest: b.dest, package: b.package };
      if (b.dtype === "restic" && b.snapshot) item.snapshot = b.snapshot;
      else if (b.dtype === "gdrive" && b.folder && b.rref) { item.folder = b.folder; item.rref = b.rref; }
      else if (b.dtype === "rclone" && b.rref) item.rref = b.rref;
      else return null;
      return item;
    }
    return null;
  });
  if (cloud.some(function (b) { return !b; })) { modalAlert(I18N.t("msg_cloud_batch_failed")); return; }
  var apps = cloud.map(function (b) { return { pkg: b.package, label: b.package }; });
  // Remote listings have no item inventory. Intersect the requested types with
  // each manifest in the worker, after the version has been verified.
  return confirmBatchRestore({ cloud: cloud, user: target }, apps, BITEMS_ORDER, modal, null, onPickerResume);
}
function cloudActions(b, m, target, onPickerResume) {
  var acts = el("div", "tgb-acts");
  if (b.dtype === "restic") {
    var rst = el("button", "btn small go", I18N.t("restore"));
    rst.onclick = function () { startCloudBatchRestore([b], m, target, onPickerResume); };
    acts.appendChild(rst);
    return acts;
  }
  var tg = b.dtype === "telegram", drive = b.dtype === "gdrive";
  var ref = tg ? { message_id: b.message_id, name: b.name } : { dest: b.dest, rref: b.rref };
  if (drive) ref.folder = b.folder;
  var del = el("button", "btn small danger", I18N.t("delete"));
  del.onclick = function () {
    modalConfirmAction(I18N.t(tg ? "msg_tg_delete_confirm" : "msg_rc_delete_confirm"), I18N.t("delete"), function () {
      return helper(b.dtype + "-delete", ref);
    }).then(function (r) {
      if (r === null) return;
      if (!r || !r.ok) { modalAlert(errMsg(r)); return; }
      modalAlert(I18N.t(tg ? "msg_tg_deleted" : "msg_rc_deleted"));
      if (tg) openTelegramBackups(); else openRcloneBackups();
    });
  };
  var pull = el("button", "btn small go", I18N.t(tg ? "ui_tg_pull" : "ui_rc_pull"));
  pull.onclick = function () {
    m.hidden = true;
    helper(b.dtype + "-pull", Object.assign({ user: target }, ref)).then(function (op) {
      if (op && op.opid) trackOp(op.opid, { onDone: function (p) {
        if (p.ok) { loadBackups(); modalAlert(I18N.t(tg ? "msg_tg_pulled" : "msg_rc_pulled")); }
      } });
      else modalAlert(errMsg(op));
    }).catch(function () { modalAlert(errMsg()); });
  };
  acts.appendChild(del); acts.appendChild(pull);
  return acts;
}
function openTelegramBackups() {
  var m = $("#tg-backups"), request = beginCloudPicker("#tg"), box = request.box;
  helper("telegram-check", undefined, false, 30000).then(function (c) {
    if (!request.current()) return;
    if (c && c.code === "ERR_DEST_TIMEOUT") { listFail(box, c); return; }
    if (!c || !c.ok || !c.is_auth) { m.hidden = true; openTelegramLogin().then(function (ok) { if (ok && request.current()) openTelegramBackups(); }); return; }
    helper("telegram-list", undefined, false, 30000).then(function (r) {
      if (!request.current()) return;
      if (r && !r.ok && r.code) { listFail(box, r); return; }
      var items = ((r && r.ok && r.backups) ? r.backups : []).filter(function (b) { return /\.vdb\.tar$/.test(b.name || ""); });
      items.forEach(function (b) { b.dtype = "telegram"; });
      renderCloudBackups("#tg", items, []);
    }).catch(function () { if (request.current()) listFail(box); });
  }).catch(function () { if (request.current()) listFail(box); });
}
function openRcloneBackups(previous) {
  var request = beginCloudPicker("#rc"), box = request.box;
  helper("dests-list", undefined, false, 30000).then(function (r) {
    if (!request.current()) return;
    if (!r || !r.ok || !Array.isArray(r.dests)) { box.textContent = errMsg(r); return; }
    var rdests = r.dests.filter(function (d) { return d.type === "rclone" || d.type === "gdrive" || d.type === "restic"; });
    // A single rclone ID can hold both kinds of backup. Query each index
    // separately so restore uses the right transport for each selection.
    r.dests.forEach(function (d) {
      if (d.type === "rclone" && d.snapshot_ready) rdests.push({ id: d.id, name: (d.name || d.id) + " (restic)", type: "restic" });
    });
    if (!rdests.length) { box.innerHTML = "<li class='muted'>" + I18N.t("ui_rc_no_dests") + "</li>"; return; }
    var all = [], notices = [], pending = rdests.length;
    rdests.forEach(function (d) {
      var verb = d.type === "gdrive" ? "gdrive-list" : d.type === "restic" ? "snapshot-list" : "rclone-list";
      var name = d.name || d.id;
      function failure(res) {
        notices.push({ text: name + ": " + errMsg({ code: (res && res.code) || "ERR_PARSE" }) });
      }
      // bound each probe: 20s server-side budget + a 30s client backstop, so one unreachable remote
      // can never stall the whole list (or wedge the serial exec queue behind it).
      helper(verb, { dest: d.id, timeout: 20 }, false, 30000).then(function (res) {
        if (res && res.ok && Array.isArray(res.backups)) {
          res.backups.forEach(function (entry) { entry.dtype = d.type; });
          all = all.concat(res.backups);
          if (d.type === "restic" && res.backups.some(function (b) { return !cloudSnapshotRef(b); })) {
            notices.push({ text: name + ": " + I18N.t("ui_cloud_delete_unavailable") });
          }
          if (d.type === "rclone" && !res.backups.length) {
            var status = I18N.t(res.listed === false ? "ui_rc_missing" : "ui_rc_no_archives");
            if (!d.snapshot_ready) status += " " + I18N.t("ui_rc_snapshot_hint");
            notices.push({ empty: true, dest: d.id, text: name + ": " + status });
          }
        } else failure(res);
      }).catch(failure).then(function () {
        if (--pending !== 0 || !request.current()) return;
        // A working snapshot index can share an otherwise empty rclone destination.
        renderCloudBackups("#rc", all, notices.filter(function (n) {
          return !n.empty || !all.some(function (b) { return b.dest === n.dest && b.dtype === "restic"; });
        }), previous);
      });
    });
  }).catch(function () { if (request.current()) listFail(box); });
}

// --- operations (detached; survive WebUI close) -------------------------
// ask which items to include before backing up
var _bkmSeq = 0;
function openBackupModal(pkg, label) {
  var seq = ++_bkmSeq;
  return new Promise(function (resolve) {
    var m = $("#backup-modal"), pass = $("#backup-pass"), passInfo = $("#backup-pass-info");
    var enc = !!(CFG.encrypt_data || CFG.encrypt_apk);   // encryption needs a passphrase
    $("#backup-title").textContent = label || pkg;
    // flag up front when the app keeps KeyStore-backed secrets (logins may not survive a restore),
    // instead of only showing it in the backup's details afterwards.
    var ksNote = $("#backup-ks-note"); if (ksNote) { ksNote.hidden = true;
      helper("keystore-app-check", { package: pkg, user: activeUser }).then(function (r) { if (seq === _bkmSeq && r && r.keystore) ksNote.hidden = false; }).catch(function () {}); }
    var destSel = $("#backup-dest"), repoPass = $("#backup-repo-pass"), dry = $("#bi-dryrun");
    var verify = $("#bi-verify");
    verify.checked = CFG.verify !== false; dry.checked = false;
    var preferred = CFG.default_dest, repoId = "", stored = false, saving = false;
    pass.value = repoPass.value = "";
    var modeSel = $("#backup-mode"); setSelectValue(modeSel, CFG.default_mode || "full");
    function refreshBackupFields() {
      var mode = modeSel.value, dest = destById(destSel.value);
      var mirrorBlocked = enc && mode === "mirror";
      var diffBlocked = !!CFG.encrypt_data && mode === "differential" && !dry.checked;
      var age = enc && mode !== "snapshot" && !mirrorBlocked && !diffBlocked;
      pass.hidden = !age || stored; if (pass._syncTwo) pass._syncTwo();
      if (passInfo) passInfo.hidden = !age || !stored;
      $("#backup-mirror-warning").hidden = !mirrorBlocked;
      $("#backup-diff-warning").hidden = !diffBlocked;
      $("#backup-diff-hint").hidden = mode !== "differential";
      var repo = mode === "snapshot" && dest && dest.type === "rclone" && !dest.snapshot_ready && !dry.checked;
      var id = repo ? JSON.stringify([dest.id, dest.remote, dest.path]) : "";
      if (repoId !== id) repoPass.value = "";
      repoId = id;
      $("#backup-repo-hint").hidden = repoPass.hidden = !repo;
      $("#backup-ok").disabled = saving || mirrorBlocked || diffBlocked || (!destSel.value && !dry.checked);
    }
    function refreshBackupMode() {
      fillDestOptions(destSel, preferred, modeSel.value);
      refreshBackupFields();
    }
    modeSel.onchange = destSel._refreshDests = refreshBackupMode;
    destSel.onchange = function () { preferred = destSel.value; refreshBackupFields(); };
    dry.onchange = refreshBackupFields;
    // pre-fill the item ticks: a per-app override (set in Settings) is the default here;
    // a single backup stays editable. Reset to full, then apply the app's override if any.
    var _ov = (CFG.app_items || {})[pkg];
    AI_ITEMS.forEach(function (k) {
      var e = $("#bi-" + k); if (!e) return;
      e.checked = _ov ? (_ov.indexOf(k) >= 0) : true;
      // A manual change no longer matches the selected preset.
      e.onchange = function () { setSelectValue($("#backup-preset"), ""); };
    });
    var _se = $("#backup-ssaid"); if (_se) _se.checked = !!CFG.ssaid;   // per-backup SSAID opt-in, defaults to the global setting
    fillPresetSelect();   // preset picker (pre-fills the item ticks); hidden when no presets exist
    refreshBackupMode();
    function done(res) {
      m.hidden = true; pass.value = repoPass.value = "";
      if (pass._two) pass._two.value = "";
      if (repoPass._two) repoPass._two.value = "";
      modeSel.onchange = destSel.onchange = destSel._refreshDests = dry.onchange = null;
      $("#backup-ok").onclick = null; $("#backup-cancel").onclick = null;
      resolve(res);
    }
    // the worker uses a stored passphrase automatically (this app's override, else the global
    // default), so when one exists we neither show the field nor require it, just note it is encrypted.
    function build(havePass) {
      stored = havePass;
      // The destination list may have arrived while waiting for pass-status.
      refreshBackupMode();
      m.hidden = false;
      $("#backup-ok").onclick = async function () {
        if (saving || $("#backup-ok").disabled) return;
        var items = AI_ITEMS.filter(function (k) {
          var e = $("#bi-" + k); return e && e.checked;
        });
        if (!items.length) { showToast(I18N.t("msg_pick_item")); return; }
        if (!pass.hidden && !passMatches(pass)) return;
        if (!pass.hidden && !pass.value) { pass.focus(); return; }
        if (!dry.checked) {
          if (!destSel.value) { modalAlert(I18N.t("msg_err_no_dest")); return; }
          // A saved ID shown during startup still needs its type checked.
          if (destSel.value !== "local" && !destById(destSel.value)) { modalAlert(I18N.t("ui_loading")); return; }
        }
        var result = { items: items, password: pass.hidden ? null : pass.value, dest: destSel.value,
          mode: modeSel.value, ssaid: !!($("#backup-ssaid") && $("#backup-ssaid").checked),
          verify: verify.checked, dry_run: dry.checked };
        if (!repoPass.hidden) {
          var d = destById(result.dest);
          if (!repoPass.value) { repoPass.focus(); return; }
          if (!passMatches(repoPass)) return;
          // The sealed credential bridge saves the repository password in
          // CE once. It never enters the backup arguments or retry closure.
          saving = m.inert = true;
          var saved;
          try {
            saved = await helper("dest-add", { id: d.id, type: d.type, remote: d.remote, path: d.path,
              snapshot_only: true, password: repoPass.value });
          } catch (e) { saved = null; }
          finally { saving = m.inert = false; }
          if (!saved || !saved.ok) { refreshBackupFields(); modalAlert(errMsg(saved)); return; }
          d.snapshot_ready = true;
        }
        done(result);
      };
      $("#backup-cancel").onclick = function () { if (!saving) done(null); };
    }
    if (enc) helper("pass-status", { package: pkg }).then(function (r) { if (seq === _bkmSeq) build(!!(r && (r.app || r.global))); });
    else build(false);
  });
}
function backupArgs(pkg, res, manual) {
  var args = {
    package: pkg, user: activeUser,
    mode: res.mode || CFG.default_mode || "full", dest: res.dest || CFG.default_dest || "local",
    items: res.items, ssaid: (res.ssaid != null ? !!res.ssaid : !!CFG.ssaid), netpolicy: !!CFG.app_netpolicy, verify: res.verify, dry_run: res.dry_run
  };
  if (manual) args.manual = true;   // single interactive backup: keep the user's exact ticks (skip per-app override)
  if (res.password) args.password = res.password;
  return args;
}
function startBackup(pkg, label) { withCfg(function () { startBackupGo(pkg, label); }); }
function startBackupGo(pkg, label) {
  openBackupModal(pkg, label).then(function (res) {
    if (!res) return;
    var args = backupArgs(pkg, res, true);
    startOp("backup", args, { kind: "backup" });
  });
}
// batch: one modal (items/verify/pass apply to all), then ONE detached op backs up the
// whole list server-side, so closing the WebUI or the root manager never stops it.
function startBatchBackup() { withCfg(startBatchBackupGo); }
function startBatchBackupGo() {
  var pkgs = Object.keys(selected);
  if (!pkgs.length) return;
  openBackupModal(I18N.t("ui_selected_n", { n: pkgs.length }), "").then(function (res) {
    if (!res) return;
    setSelectMode(false);
    runBatchBackup(pkgs, res);
  });
}
// ONE detached op backs up the whole list server-side (survives WebUI / manager close).
function runBatchBackup(pkgs, res) {
  var args = backupArgs(pkgs[0], res);   // shared settings (items/mode/dest/pass/verify/user)
  delete args.package; args.packages = pkgs;
  startOp("backup-batch", args, { batch: true, kind: "backup" });
}
function phaseLabel(ph) {
  if (!ph) return "";
  var key = "phase_" + String(ph).replace(/-/g, "_");
  var tr = I18N.t(key);
  if (tr !== key) return tr;
  var word = String(ph).split(" ")[0];   // "mirror data": the detail is shown by the item line
  return word !== ph ? phaseLabel(word) : ph;
}
// secondary progress line: current item + "N of M", and transfer rate + ETA. Every
// field is optional (terminal writes omit them); a missing/empty/0 piece is dropped,
// so the line never shows "0 of 0", "undefined" or a dangling dash.
function updateProgSub(sub, p) {
  var pieces = [];
  var cur = (p.cur != null) ? String(p.cur) : "";
  var n = p.n | 0, of = p.of | 0;
  var item = (n > 0 && of > 0) ? I18N.t("ui_prog_of", { n: n, of: of }) : "";
  if (cur) item = cur + (item ? ", " + item : "");
  if (item) pieces.push(item);
  var xfer = [];
  if (p.rate) xfer.push(String(p.rate));
  if (p.eta) xfer.push(I18N.t("ui_prog_eta", { eta: String(p.eta) }));
  if (xfer.length) pieces.push(xfer.join(" · "));
  sub.textContent = pieces.join(" · ");
  sub.hidden = !pieces.length;
}
// lite edition: the cloud binaries (rclone + restic) are not bundled. On the first
// cloud/snapshot action the engine returns ERR_CLOUD_FETCHABLE; ask the user, download
// the per-ABI addon once (verified by sha256 in the engine), then retry the action.
// true when the answer was "not downloaded yet" and the download was offered in its place
function offerCloudFetch(r, retryFn) {
  if (!r || r.code !== "ERR_CLOUD_FETCHABLE") return false;
  fetchCloudThenRetry(retryFn); return true;
}
function fetchCloudThenRetry(retryFn) {
  helper("cloud-status").then(function (s) {
    var mb = (s && s.size) ? Math.round(s.size / 1048576) : 0;
    modalConfirmAction(I18N.t("cloud_fetch_prompt", { mb: mb }), I18N.t("cloud_fetch_title"), function () { return helper("cloud-fetch"); }).then(function (r) {
      if (r === null) return;
      if (r && r.opid) trackOp(r.opid, { onDone: function (p) {
        if (p && p.ok && retryFn) retryFn();
      } });
      else modalAlert(errMsg(r));
    });
  });
}
// #ops is a download-manager-style stack of live-op cards: the newest card is expanded, older ones
// collapse to a one-line summary + progress + a × close, with a count badge. Cards are keyed by opid,
// so a repeat trackOp (reattach / retry) reuses the card instead of stacking a duplicate.
function opCard(opid) {
  var ops = $("#ops");
  var box = ops.querySelector('.op-card[data-opid="' + opid + '"]');
  if (box) { if (box._timer) { clearTimeout(box._timer); box._timer = null; } return box; }
  box = el("div", "op-card"); box.dataset.opid = opid; ops.appendChild(box); return box;
}
function layoutOps() {
  var ops = $("#ops"), cards = ops.querySelectorAll(".op-card");
  ops.hidden = cards.length === 0;
  ops.dataset.count = cards.length;                       // the count badge reads this
  ops.classList.toggle("multi", cards.length > 1);
  for (var i = 0; i < cards.length; i++) {                // newest (last) expanded, the rest collapsed
    cards[i].classList.toggle("expanded", i === cards.length - 1);
    cards[i].classList.toggle("collapsed", i !== cards.length - 1);
  }
}
function closeCard(box) {
  if (box) { if (box._timer) { clearTimeout(box._timer); box._timer = null; } if (box.parentNode) box.parentNode.removeChild(box); }
  layoutOps();
}
// Start a detached operation and follow it. ctx: kind ("backup" | "restore", for the cancel wording), batch,
// askPass ({ titleKey, msg }: ask for the passphrase and start again when the engine wants one), onDone(result).
function startOp(verb, args, ctx) {
  ctx = ctx || {};
  if (!ctx.retry) ctx.retry = function () { startOp(verb, args, ctx); };
  ctx.withPass = function (pw) { startOp(verb, Object.assign({}, args, { password: pw }), Object.assign({}, ctx, { retry: null })); };
  return helper(verb, args).then(function (r) {
    if (r && r.opid) trackOp(r.opid, ctx);
    else if (!offerCloudFetch(r, ctx.retry)) modalAlert(errMsg(r));
    return r;
  });
}
var OP_WARN = { WARN_KEYSTORE_SECRETS: "msg_warn_keystore_secrets", WARN_KEYSTORE_BACKEND_CHANGED: "msg_warn_keystore_backend",
  WARN_KS_REBOOT: "msg_warn_ks_reboot", WARN_SNAPSHOT_APK: "msg_warn_snapshot_apk" };
function trackOp(opid, ctx) {
  var box = opCard(opid); box.innerHTML = "";
  var me = box._track = {};   // a newer tracker on the same card retires this one, with any answer still in flight
  function live() { return box.parentNode && box._track === me; }
  var label = el("div", "op-label", I18N.t("op_running"));
  var bar = el("div", "bar"); var fill = el("i"); bar.appendChild(fill);
  var sub = el("div", "op-sub"); sub.hidden = true;
  box.appendChild(label); box.appendChild(bar); box.appendChild(sub);
  // Cancel the running op (kills the detached worker group via the cancel verb). Known-restore
  // ops warn about a possibly-partial app; a reattached op (no ctx) uses the generic message.
  var isRestore = !!(ctx && (ctx.kind === "restore" || ctx.pathRef || ctx.specialRef || ctx.restoreBatch));
  var cancelBtn = el("button", "btn small op-cancel", I18N.t("ui_cancel"));
  var missing = 0, polling = false;
  function active() { return live() && box._timer === timer; }
  function retryCancel() {
    if (!active()) return;
    cancelBtn.disabled = false;
    cancelBtn.textContent = I18N.t("ui_cancel");
    modalAlert(I18N.t("msg_err_cancel_failed"));
  }
  cancelBtn.onclick = function () {
    modalConfirm(I18N.t(isRestore ? "msg_cancel_restore" : (ctx && ctx.kind === "backup" ? "msg_cancel_backup" : "msg_cancel_op"))).then(function (yes) {
      if (!yes || !active()) return;
      cancelBtn.disabled = true;
      helper("cancel", opid, true, 8000).then(function (r) {
        if (!active()) return;
        if (r && r.progress && r.progress.done) { showProgress(r.progress); return; }
        if (!r || !r.ok || !r.cancelling) { retryCancel(); return; }
        // TERM was sent. Only a terminal result confirms that the worker stopped.
        cancelBtn.textContent = I18N.t("op_cancelling");
        setTimeout(retryCancel, 10000);
      }, retryCancel);
    });
  };
  box.appendChild(cancelBtn);
  layoutOps();
  var timer = setInterval(function () {
    if (!active()) { clearInterval(timer); return; }
    if (polling) return;
    polling = true;
    helper("progress", opid, true, 8000).then(function (p) {
      polling = false; showProgress(p);
    }, function () { polling = false; showProgress(null); });
  }, 1000);
  box._timer = timer;
  function keepOpen() {
    cancelBtn.textContent = I18N.t("ui_close"); cancelBtn.disabled = false;
    cancelBtn.onclick = function () { closeCard(box); }; cancelBtn.style.display = "";
    box.appendChild(cancelBtn);
  }
  function showResult(p) {
    var stay = !p.ok && p.code !== "ERR_CANCELLED";
    if (p.ok && p.dry_run && p.plan) {
      label.textContent = I18N.t("msg_dry_run", { size: fmtSize(p.plan.total_bytes) });
      (p.plan.items || []).forEach(function (it) {
        box.appendChild(el("div", "op-skipped", I18N.t("item_" + it.type) + ": " + fmtSize(it.bytes)));
      });
      stay = true;
    } else if (((ctx && ctx.batch) || Array.isArray(p.failed) || p.operation === "restore-batch" || p.operation === "backup-batch") && p.of > 0) {
      var batchStopped = !p.ok && p.code !== "ERR_BATCH_PARTIAL";
      var checkFailed = batchStopped && p.stage === "check";
      // n counts successful writes. A failed check still means the batch was unsuccessful.
      label.textContent = checkFailed ? I18N.t("msg_err_verify") : I18N.t("msg_batch_done", { n: p.n || 0, of: p.of });
      if (batchStopped && !(checkFailed && p.code === "ERR_VERIFY")) {
        box.appendChild(el("div", "op-warn", errMsg(p)));
      }
      if (p.skipped > 0) box.appendChild(el("div", "op-skipped", I18N.t("msg_batch_skipped", { n: p.skipped })));
      if (p.unprocessed > 0) box.appendChild(el("div", "op-skipped", I18N.t("msg_batch_unprocessed", { n: p.unprocessed })));
      if (p.degraded > 0) box.appendChild(el("div", "op-warn", I18N.t("msg_batch_snapshot_degraded", { n: p.degraded })));
      var failures = Array.isArray(p.failed) && p.failed;
      if (failures && failures.length) {
        var fl = el("div", "op-failed");
        var head = isRestore || p.operation === "restore-batch" ? "msg_restore_batch_failed_head" : "msg_batch_failed_head";
        fl.appendChild(el("div", "op-failed-h", I18N.t(head, { n: failures.length })));
        failures.forEach(function (f) {
          var row = el("div", "op-failed-row");
          row.appendChild(el("span", "op-failed-pkg", (f.index ? "#" + f.index + " " : "") + f.pkg));
          row.appendChild(el("span", "op-failed-why", errMsg({ code: f.code, opid: p.opid })));
          fl.appendChild(row);
        });
        box.appendChild(fl);
        stay = true;
      }
      stay = stay || p.unprocessed > 0 || p.degraded > 0;
    } else label.textContent = p.ok ? I18N.t("op_done") : errMsg(p);
    if (p.ok && OP_WARN[p.warn] && !(p.warn === "WARN_SNAPSHOT_APK" && p.degraded > 0)) {
      box.appendChild(el("div", "op-warn", I18N.t(OP_WARN[p.warn])));
      stay = true;
    }
    if (stay) keepOpen();
    else setTimeout(function () { if (live()) closeCard(box); }, 4000);
  }
  function showProgress(p) {
    // Ignore late replies after a cancel response, reattach, or another poll won.
    if (!active()) return;
    if (p && (p.phase || p.done)) {
      missing = 0;
      fill.style.width = (p.percent || 0) + "%";
      label.textContent = I18N.t("op_phase", { phase: phaseLabel(p.phase) }) + " " + (p.percent || 0) + "%";
      updateProgSub(sub, p);
      if (p.done) {
        clearInterval(timer); box._timer = null; sub.hidden = true;
        cancelBtn.style.display = "none";
        if (!p.dry_run) {
          backupsLoaded = false; loadBackupIndex();
          if (curTabId() === "backups") { backupsLoaded = true; loadBackups(); }
        }
        if (!p.ok && ctx && ctx.askPass && ctx.withPass && p.code === "ERR_CRYPTO_PASS") {
          closeCard(box);
          openOpModal(Object.assign({ needPassword: true, confirmKey: "restore" }, ctx.askPass)).then(function (res) {
            if (res) ctx.withPass(res.password);
          });
          return;
        }
        if (!p.ok && ctx && ctx.entry && p.code === "ERR_IMPORT_ENCRYPTED") {
          closeCard(box);
          startImport(ctx.from, ctx.entry, true);
          return;
        }
        if (!p.ok && ctx && ctx.specialRef && p.code === "ERR_CRYPTO_PASS") {
          closeCard(box);
          openOpModal({ needPassword: true, titleKey: "restore", confirmKey: "restore",
                        msg: I18N.t("special_pass_msg") }).then(function (res) {
            if (res == null) return;
            var a = { ref: ctx.specialRef, user: ctx.user, confirm: true, categories: ctx.specialCats, password: res.password };
            if (ctx.specialSysset) a.system_settings = true;
            helper("special-restore", a).then(function (r) {
              if (r && r.opid) trackOp(r.opid, ctx);
              else modalAlert(errMsg(r));
            }).catch(function () { modalAlert(errMsg()); });
          });
          return;
        }
        if (!p.ok && ctx && ctx.pathRef && p.code === "ERR_CRYPTO_PASS") {
          closeCard(box);   // encrypted folder backup: ask for the passphrase and retry
          openOpModal({ needPassword: true, titleKey: "ui_pathbk_restore_title", confirmKey: "restore",
                        msg: I18N.t("ui_pathbk_restore_confirm", { path: ctx.pathSource }) }).then(function (res) {
            if (res == null) return;
            helper("path-restore", { ref: ctx.pathRef, user: ctx.user, source: ctx.pathSource, manifest_hash: ctx.hash, confirm: true, password: res.password }).then(function (r) {
              if (r && r.opid) trackOp(r.opid, ctx);
            });
          });
          return;
        }
        if (!p.ok && ctx && ctx.retry && p.code === "ERR_CLOUD_FETCHABLE") {
          closeCard(box);        // lite edition: offer the one-time rclone+restic download, then retry
          fetchCloudThenRetry(ctx.retry);
          return;
        }
        showResult(p);
        if (ctx && ctx.onDone) ctx.onDone(p);
      }
    } else if (++missing >= 3) {
      // The bridge is unavailable. Don't claim that a detached job was cancelled.
      clearInterval(timer); box._timer = null;
      label.textContent = I18N.t("msg_err_progress_lost");
      keepOpen();
    }
  }
}
function reattachOps() {
  helper("list-ops").then(function (r) {
    if (!r || !r.ops) return;
    r.ops.forEach(function (o) {
      if (!o.opid || o.opid === "scheduler.loop") return;      // skip the scheduler heartbeat
      if (o.progress && o.progress.done) return;               // skip finished ops
      trackOp(o.opid);
    });
  });
}

// --- scheduled backups --------------------------------------------------
// selection persists in a Set-like map keyed by package, so filtering the picker
// never drops an earlier pick (a hidden/filtered-out row stays selected).
var jobSel = Object.create(null), _jobIcons = [];
var editingJob = null, jobIds = new Set(), jobRequest = 0;
function setJobSel(pkg, on) { if (on) jobSel[pkg] = true; else delete jobSel[pkg]; updateJobSelCount(); }
function updateJobSelCount() {
  $("#job-app-count").textContent = I18N.t("ui_selected_n", { n: Object.keys(jobSel).length });
}
// scrollable, searchable, tick-to-select app picker (same lazy icon loader as the
// Apps tab: iconObserver + loadIcon + the localStorage icon cache).
function buildJobPicker() {
  var ul = $("#job-applist"); if (!ul) return;
  if (iconObserver) _jobIcons.forEach(function (ic) { iconObserver.unobserve(ic); });
  _jobIcons = []; ul.innerHTML = "";
  // Keep saved packages selectable even when hidden by an Apps filter or
  // installed only in a different profile.
  var apps = visibleApps("", true), visible = new Set(apps.map(function (a) { return a.package; }));
  Object.keys(jobSel).forEach(function (pkg) {
    if (!visible.has(pkg)) apps.push({ package: pkg });
  });
  apps.forEach(function (a) {
    var li = el("li", "row tappable");
    var ic = el("div", "app-ic", (a.label || a.package).charAt(0).toUpperCase());
    ic.dataset.pkg = a.package;
    ic.dataset.vc = (a.versionCode != null) ? String(a.versionCode) : "0";
    var grow = el("div", "grow");
    grow.appendChild(el("div", "name", a.label || a.package));
    grow.appendChild(el("div", "pkg", a.package));
    var cb = el("input", "selbox"); cb.type = "checkbox"; cb.checked = !!jobSel[a.package];
    cb.onclick = function (e) { e.stopPropagation(); setJobSel(a.package, cb.checked); li.classList.toggle("sel", cb.checked); };
    li.appendChild(cb); li.appendChild(ic); li.appendChild(grow);
    if (jobSel[a.package]) li.classList.add("sel");
    li.dataset.hay = ((a.label || "") + " " + a.package).toLowerCase();
    li.onclick = function () { cb.checked = !cb.checked; setJobSel(a.package, cb.checked); li.classList.toggle("sel", cb.checked); };
    ul.appendChild(li); _jobIcons.push(ic);
    if (iconObserver) iconObserver.observe(ic); else loadIcon(ic);
  });
  filterJobPicker($("#job-app-search") ? $("#job-app-search").value : "");
  updateJobSelCount();
}
function filterJobPicker(q) {
  q = (q || "").toLowerCase();
  var rows = $("#job-applist").children, shown = 0, i;
  for (i = 0; i < rows.length; i++) {
    var hit = !q || rows[i].dataset.hay.indexOf(q) >= 0;
    rows[i].hidden = !hit; if (hit) shown++;
  }
  $("#job-app-nomatch").hidden = shown > 0;
}
// refresh only the saved-jobs list, leaving the form untouched: rebuilding the form
// (loadSchedule) after a save would reset the destination dropdown to its first option,
// so the Destination the user just picked appeared to revert to "local".
var JOBS = [];
function refreshJobs() {
  var request = ++jobRequest;
  return helper("schedule-list").then(function (r) {
    if (request !== jobRequest) return false;
    if (r && r.jobs) { JOBS = r.jobs; renderJobs(JOBS); return true; }
    $("#jobs-empty").hidden = true; listFail($("#joblist"), r); return r || { ok: false };
  });
}
function fillJobDest() {
  var d = $("#job-dest");
  fillDestOptions(d, d.value || CFG.default_dest, $("#job-mode").value);
}
function loadSchedule() {
  if ($("#job-save").disabled) return;
  fillJobForm(null);
  refreshJobs();
}
function fillJobForm(job) {
  editingJob = job;
  var j = job || {}, form = $("#job-form"), title = $("#job-title");
  title.dataset.i18n = job ? "job_edit" : "job_add";
  title.textContent = I18N.t(title.dataset.i18n);
  $("#job-cancel").hidden = !job;
  $("#job-status").textContent = "";
  setSelectValue($("#job-action"), j.action || "backup");
  $("#job-all").checked = !!j.all;
  jobSel = Object.create(null);
  if (!j.all) [j.package].concat(j.packages || []).forEach(function (pkg) { if (pkg) jobSel[pkg] = true; });
  $("#job-app-search").value = "";
  buildJobPicker();
  buildJobUsers(job);
  // The scheduler also accepts a time in place of the daily keyword.
  var dailyAt = /^\d\d:\d\d$/.test(j.cron);
  setSelectValue($("#job-cron"), dailyAt ? "daily" : (j.cron || "daily"));
  $("#job-at").value = dailyAt ? j.cron : (j.at || "");
  setSelectValue($("#job-mode"), j.mode || "full");
  fillDestOptions($("#job-dest"), j.dest || CFG.default_dest, j.mode || "full");
  $("#job-keep").value = j.keep == null ? 5 : j.keep;
  $("#job-wifi").checked = !!j.require_wifi;
  $("#job-charging").checked = !!j.require_charging;
  // Imported jobs may use a percentage outside the standard presets.
  var battery = $("#job-minbat"), custom = $("option[data-custom]", battery);
  if (custom) custom.remove();
  battery.value = j.min_battery || 0;
  if (battery.selectedIndex < 0) {
    custom = el("option", "", j.min_battery + "%"); custom.value = j.min_battery;
    custom.dataset.custom = "1"; battery.appendChild(custom);
  }
  setSelectValue(battery, j.min_battery || 0);
  buildDayToggles();
  var days = (j.days || []).map(String);
  document.querySelectorAll("#job-days .daytoggle").forEach(function (b) {
    b.classList.toggle("on", days.indexOf(b.dataset.day) >= 0);
  });
  updateJobForm();
  form.open = !!job;
  if (job) form.scrollIntoView({ block: "start" });
}
// weekday gate: 7 toggle buttons, 0=Sunday..6=Saturday (matches the engine). Built once;
// the data-i18n label keeps them localized across a language change.
var DAY_KEYS = ["ui_day_sun", "ui_day_mon", "ui_day_tue", "ui_day_wed", "ui_day_thu", "ui_day_fri", "ui_day_sat"];
function buildDayToggles() {
  var box = $("#job-days"); if (!box || box._built) return; box._built = true;
  DAY_KEYS.forEach(function (key, d) {
    var b = el("button", "daytoggle", I18N.t(key));
    b.type = "button"; b.dataset.day = d; b.setAttribute("data-i18n", key);
    b.onclick = function () { b.classList.toggle("on"); };
    box.appendChild(b);
  });
}
function selectedDays() {
  var box = $("#job-days"); if (!box) return [];
  return Array.prototype.map.call(box.querySelectorAll(".daytoggle.on"), function (b) { return b.dataset.day | 0; });
}
// "All users" includes work profiles added later. Show that choice on a
// single-user device too when editing a job with explicit user settings.
function buildJobUsers(job) {
  var field = $("#job-users-field"), box = $("#job-userlist");
  if (!field || !box) return;
  box.innerHTML = "";
  var single = job ? (job.user | 0) : activeUser;
  var users = USERS.slice(), selected = job && Array.isArray(job.users) ? job.users.map(Number) : [single];
  field.hidden = users.length <= 1 && !(job && job.users) && single === activeUser;
  if (field.hidden) return;
  // Retain users that are temporarily unavailable to list-users.
  selected.forEach(function (id) {
    if (!users.some(function (u) { return (u.id | 0) === id; })) users.push({ id: id });
  });
  var allL = el("label"), allC = el("input");
  allC.type = "checkbox"; allC.id = "job-users-all";
  allC.checked = !!job && job.users === "all";
  allC.onchange = function () {
    Array.prototype.forEach.call(box.querySelectorAll("input.job-user"), function (c) { c.disabled = allC.checked; });
  };
  allL.appendChild(allC); allL.appendChild(el("span", "", I18N.t("job_users_all")));
  box.appendChild(allL);
  users.forEach(function (u) {
    var l = el("label"), c = el("input");
    c.type = "checkbox"; c.className = "job-user"; c.value = String(u.id | 0);
    c.checked = selected.indexOf(u.id | 0) >= 0;
    c.disabled = allC.checked;
    l.appendChild(c); l.appendChild(el("span", "", (u.name || ("user " + u.id)) + " (" + u.id + ")"));
    box.appendChild(l);
  });
}
function selectedJobUsers() {
  if ($("#job-users-all").checked) return "all";
  return Array.prototype.map.call(document.querySelectorAll("#job-userlist input.job-user:checked"), function (c) { return c.value | 0; });
}
function daysLabel(days) {
  return days.slice().sort(function (a, b) { return a - b; }).map(function (d) { return I18N.t(DAY_KEYS[d]); }).join(",");
}
function jobTargetLabel(j) {
  if (j.all) return I18N.t("job_all_apps");
  if (j.packages && j.packages.length) return I18N.t("job_n_apps", { n: j.packages.length });
  return j.package || "";
}
function jobOptionLabel(group, value) {
  var key = "opt_" + group + "_" + value, label = I18N.t(key);
  return label === key ? value : label;
}
function renderJobs(jobs) {
  var ul = $("#joblist"); ul.innerHTML = "";
  jobIds.clear();
  $("#jobs-empty").hidden = !!(jobs && jobs.length);
  (jobs || []).forEach(function (j) {
    jobIds.add(j.id);
    var li = el("li", "row"), grow = el("div", "grow");
    var act = I18N.t((j.action === "restore") ? "opt_action_restore" : "opt_action_backup");
    grow.appendChild(el("div", "name", act + ": " + jobTargetLabel(j)));
    var when = jobOptionLabel("cron", j.cron || "daily") + (j.at ? " " + j.at : "");
    var last = j.last_run ? shortDate(new Date(j.last_run * 1000).toISOString()) : I18N.t("job_never");
    var parts = [when];
    if ((j.action || "backup") === "backup") {
      parts.push(jobOptionLabel("mode", j.mode || "full"));
      if (j.dest) parts.push((destById(j.dest) || {}).name || j.dest);
      parts.push(I18N.t("job_keep_n", { n: j.keep }));
    }
    parts.push(I18N.t("job_last", { when: last }));
    grow.appendChild(el("div", "sub", parts.join(" · ")));
    var badges = [];
    if (j.require_wifi) badges.push(I18N.t("ui_sched_badge_wifi"));
    if (j.require_charging) badges.push(I18N.t("ui_sched_badge_charging"));
    if (j.min_battery) badges.push(I18N.t("ui_sched_badge_battery", { n: j.min_battery }));
    if (j.days && j.days.length && j.days.length < 7) badges.push(daysLabel(j.days));
    if (j.users === "all") badges.push(I18N.t("job_users_all"));
    if (badges.length) {
      var gbox = el("div", "gates");
      badges.forEach(function (b) { gbox.appendChild(el("span", "badge", b)); });
      grow.appendChild(gbox);
    }
    var edit = el("button", "btn small", I18N.t("edit"));
    edit.onclick = function () { fillJobForm(j); };
    var del = el("button", "btn danger small", I18N.t("delete"));
    del.onclick = function () { delJob(j.id); };
    li.appendChild(grow); li.appendChild(actionGroup([edit, del])); ul.appendChild(li);
  });
}
function hashStr(s) { var h = 0, i; for (i = 0; i < s.length; i++) { h = ((h << 5) - h + s.charCodeAt(i)) | 0; } return (h >>> 0).toString(16); }
// show/hide the app picker (hidden when "all apps") and backup-only fields (hidden for restore)
function updateJobForm() {
  var all = $("#job-all").checked, restore = $("#job-action").value === "restore";
  $("#job-app-field").style.display = all ? "none" : "";
  $("#job-backup-only").style.display = restore ? "none" : "";
  $("#job-restore-warn").hidden = !restore;
}
async function saveJob() {
  var save = $("#job-save"), status = $("#job-status");
  if (save.disabled) return;
  status.textContent = "";
  var action = $("#job-action").value;
  var all = $("#job-all").checked;
  var pkgs = all ? [] : Object.keys(jobSel);
  if (!all && !pkgs.length) { status.textContent = I18N.t("job_need_app"); return; }
  if (!$("#job-at").reportValidity()) return;
  var job = { edit: !!editingJob, action: action, cron: $("#job-cron").value, at: $("#job-at").value || null };
  if (!$("#job-users-field").hidden) {
    job.users = selectedJobUsers();
    if (!job.users.length) { status.textContent = I18N.t("job_need_user"); return; }
  } else {
    job.user = activeUser;
  }
  if (all) job.all = true;
  else if (pkgs.length === 1) job.package = pkgs[0];
  else job.packages = pkgs;
  if (action === "backup") {
    job.mode = $("#job-mode").value; job.dest = $("#job-dest").value;
    if (job.mode === "mirror" && (CFG.encrypt_data || CFG.encrypt_apk)) {
      status.textContent = I18N.t("msg_err_mirror_enc"); return;
    }
    if (job.mode === "differential" && CFG.encrypt_data) { status.textContent = I18N.t("msg_err_diff_enc"); return; }
    var dest = job.dest === "local" ? { type: "local" } : destById(job.dest);
    if (!dest) { status.textContent = I18N.t(destsLoaded ? "msg_err_dest_none" : "ui_loading"); return; }
    if (job.mode === "snapshot" && dest.type === "rclone" && !dest.snapshot_ready) {
      status.textContent = I18N.t("dest_edit") + " · " + (dest.name || dest.id) + " · " + I18N.t("ui_snapshot_rclone"); return;
    }
    if (destTypesForMode(job.mode).indexOf(dest.type) < 0 || (job.mode === "differential" && dest.type === "local" && dest.path)) {
      status.textContent = I18N.t(job.mode === "snapshot" ? "msg_err_no_repo" : job.mode === "differential" ? "msg_err_diff_local" : "msg_err_dest_incompat"); return;
    }
    if (!$("#job-keep").reportValidity()) return;
    job.keep = $("#job-keep").valueAsNumber;
    if (!job.edit) job.items = ["apk", "data", "data_de", "obb", "external", "media"];
  }
  // gates (optional): only sent when meaningfully set; absent/false = no constraint.
  if ($("#job-wifi").checked) job.require_wifi = true;
  if ($("#job-charging").checked) job.require_charging = true;
  var minbat = parseInt($("#job-minbat").value, 10) || 0;
  if (minbat > 0) job.min_battery = minbat;
  var days = selectedDays();
  if (days.length) job.days = days;
  if (editingJob) {
    // The helper retains last_run and fields outside the form from disk.
    job.id = editingJob.id;
  } else {
    var tgt = all ? "all" : (pkgs.length === 1 ? pkgs[0] : ("set-" + hashStr(pkgs.slice().sort().join(","))));
    var base = "job-" + action + "-" + tgt;
    job.id = base;
    for (var n = 2; jobIds.has(job.id); n++) job.id = base + "-" + n;
  }
  save.disabled = $("#schedule").inert = true;
  var r;
  try { r = await helper("schedule-set", job); }
  catch (e) { r = null; }
  finally { save.disabled = $("#schedule").inert = false; }
  if (!r || !r.ok) { status.textContent = errMsg(r); return; }
  jobIds.add(job.id);
  fillJobForm(null);
  showToast(I18N.t("saved"));
  refreshJobs();
}
function delJob(id) {
  modalConfirmAction(I18N.t("confirm_delete", { name: id }), "", function () { return helper("schedule-delete", { id: id }); }).then(function (r) {
    if (r === null) return;
    if (!r || !r.ok) modalAlert(errMsg(r));
    else if (editingJob && editingJob.id === id) fillJobForm(null);
    refreshJobs();
  });
}

// --- mount an installed app as a system app (systemless sub-module) -------
function openSysmount(pkg, label) {
  var m = $("#sysmount-modal");
  $("#sysmount-sub").textContent = label || pkg;
  $("#sysmount-app").checked = true;
  var hint = $("#sysmount-hint"); hint.textContent = "";
  m.hidden = false;
  helper("sysmount-status").then(function (s) {
    hint.textContent = (s && s.live_capable) ? I18N.t("ui_sysmount_live")
      : (s && s.metamodule) ? I18N.t("ui_sysmount_reboot") : I18N.t("ui_sysmount_nonomount");
  });
  $("#sysmount-cancel").onclick = function () { m.hidden = true; };
  $("#sysmount-ok").onclick = function () {
    var priv = $("#sysmount-priv").checked;
    m.hidden = true;
    mountSysapp(pkg, label, priv, false);
  };
}
function mountSysapp(pkg, label, priv, force) {
  return helper("sysmount-add", { package: pkg, priv: priv, force: force }).then(function (r) {
    if (r && r.ok) { showMountHide(label || pkg, r.location, r.live); return; }
    if (r && r.code === "ERR_ALREADY_MOUNTED") {
      var tool = { vdbackup: "VDBackup", vdinstaller: "VDInstaller" }[r.by] || r.by || "?";
      modalConfirmAction(I18N.t("ui_sm_collision", { tool: tool }), "", function () {
        return mountSysapp(pkg, label, priv, true);
      });
      return;
    }
    modalAlert(errMsg(r));
  });
}

// mounted-app hide hint: point to HMA-OSS (hide the app) and SUSFS (hide the mount
// path), so a system app we added does not reveal root. Shown after a successful
// sysmount-add or sysmount-apk.
function showMountHide(label, loc, live) {
  $("#mount-hide-status").textContent = I18N.t(live ? "msg_sysmount_live" : "msg_sysmount_reboot", { pkg: label });
  var l = $("#mount-hide-loc"); if (l) l.textContent = loc || "";
  $("#mount-hide-modal").hidden = false;
  loadSysmounts();
}

// list and manage the apps mounted as system apps, with a health check per mount
function loadSysmounts() {
  var ul = $("#sysmount-ul"); if (!ul) return;
  helper("sysmount-status").then(function (s) {
    var cap = $("#sysmount-cap"); if (!cap) return;
    cap.textContent = (s && s.live_capable) ? I18N.t("ui_sysmount_live")
      : (s && s.metamodule) ? I18N.t("ui_sysmount_reboot") : I18N.t("ui_sysmount_nonomount");
  });
  helper("sysmount-verify", {}).then(function (r) {
    if (!r || !r.verifies) { listFail(ul, r); return; }
    ul.innerHTML = "";
    var arr = (r && r.verifies) || [];
    var empty = $("#sysmount-empty"); if (empty) empty.hidden = !!arr.length;
    var rowHma = {};
    arr.forEach(function (m) {
      var li = el("li", "row"), grow = el("div", "grow");
      grow.appendChild(el("div", "name", m.package));
      var status = m.mounted_system ? I18N.t("ui_sm_active") : m.reboot_pending ? I18N.t("ui_sm_reboot") : "";
      var sub = "/system/" + m.sub + (status ? " · " + status : "");
      if (!m.ctx_ok) sub += " · " + I18N.t("ui_sm_ctxbad");
      grow.appendChild(el("div", "sub", sub));
      rowHma[m.package] = el("div", "sub", ""); grow.appendChild(rowHma[m.package]);
      li.appendChild(grow);
      var btn = el("button", "btn small danger", I18N.t("ui_sm_unmount"));
      btn.onclick = function () { unmountSysapp(m.package); };
      li.appendChild(btn);
      ul.appendChild(li);
    });
    // verify (not change) whether each mounted app is actually hidden in HMA-OSS, and nag if not
    var pkgs = arr.map(function (m) { return m.package; });
    if (pkgs.length) helper("hma-status", { packages: pkgs }).then(function (h) {
      var inst = h && h.hma_installed, map = {};
      ((h && h.results) || []).forEach(function (x) { map[x.package] = x.hidden; });
      Object.keys(rowHma).forEach(function (p) {
        rowHma[p].textContent = !inst ? I18N.t("ui_sm_hma_noapp")
          : map[p] ? I18N.t("ui_sm_hma_ok") : I18N.t("ui_sm_hma_warn");
      });
    });
  });
}
function unmountSysapp(pkg) {
  modalConfirmAction(I18N.t("ui_sm_unmount_confirm", { pkg: pkg }), I18N.t("ui_sm_unmount"), function () {
    return helper("sysmount-del", { package: pkg });
  }).then(function (r) {
    if (!r) return;
    if (r.ok) { loadSysmounts(); if (r.container_removed) modalAlert(I18N.t("ui_sm_container_gone")); }
    else modalAlert(errMsg(r));
  });
}

// --- set or clear an installed app's recorded install source --------------
var _isSeq = 0;
function openInstallSource(pkg, label) {
  var seq = ++_isSeq, m = $("#is-modal");
  $("#is-sub").textContent = label || pkg;
  $("#is-tell").hidden = true;
  $("#is-clear").checked = true;
  var cur = $("#is-current"); cur.textContent = I18N.t("apps_loading");
  m.hidden = false;
  helper("install-source-status", { package: pkg }).then(function (s) {
    if (seq !== _isSeq) return;
    if (!s || !s.ok) { cur.textContent = errMsg(s); return; }
    var src = s.installer || s.initiating || I18N.t("info_sideloaded");
    cur.textContent = I18N.t("ui_is_current", { src: src });
    $("#is-tell").hidden = !s.is_tell;
  });
  $("#is-cancel").onclick = function () { m.hidden = true; };
  $("#is-ok").onclick = function () {
    var mode = $("#is-store").checked ? "store" : "clear";
    m.hidden = true;
    startOp("install-source", { package: pkg, mode: mode }, { onDone: function (p) { if (p.ok) modalAlert(I18N.t("msg_is_done", { pkg: pkg })); } });
  };
}

// --- bundled-binary provenance (supply-chain audit) ---------------------
function openProvenance() {
  var m = $("#prov-modal"), body = $("#prov-body");
  body.textContent = I18N.t("apps_loading");
  m.hidden = false;
  $("#prov-close").onclick = function () { m.hidden = true; };
  helper("provenance").then(function (r) {
    if (r && r.ok === false) { body.textContent = errMsg(r); return; }
    try { body.textContent = JSON.stringify(r, null, 2); }
    catch (e) { body.textContent = (r && r.raw) || String(r); }
  });
}

// --- activity log (audit trail; its own full-screen panel) --------------
// Opened by navigating to the #log panel (from the Schedule tab's button). The
// list fills the screen and scrolls with the page; log-read stays fast now.
function openLog() {
  var ul = $("#log-list"); if (!ul) return;
  // Show a centered spinner synchronously so the panel appears instantly on tap;
  // the (fast) log-read fetch runs after and replaces this with the entries.
  ul.innerHTML = "";
  var load = el("li", "log-loading");
  load.appendChild(el("span", "spinner"));
  load.appendChild(el("span", null, I18N.t("ui_loading")));
  ul.appendChild(load);
  $("#log-empty").hidden = true;
  var res = $("#log-export-result"); if (res) { res.hidden = true; res.innerHTML = ""; }
  helper("log-read", { limit: 200 }).then(function (r) {
    if (!r || !r.entries) { listFail(ul, r); return; }
    var entries = r.entries;
    ul.innerHTML = "";
    $("#log-empty").hidden = entries.length > 0;
    entries.forEach(function (e) {
      var li = el("li", "row");
      li.appendChild(el("div", "op", logLabel(e)));
      li.appendChild(el("div", "when", shortDate(e.ts)));
      var detail = e.detail || e.ref || e.id || e.package || "";
      if (detail) li.appendChild(el("div", "ref", detail));
      if (String(e.op || "").indexOf("scheduler-") === 0 && e.reason) {
        li.appendChild(el("div", "ref", e.reason + (e.transport ? " · " + e.transport : "")));
      }
      if (e.code === "ERR_BACKUP_APK" || e.code === "WARN_SNAPSHOT_APK") {
        var apkIndex = e.batch_index ? "#" + e.batch_index + " " : "";
        li.appendChild(el("div", "ref", apkIndex + e.code + " · " + e.stage + " rc=" + e.rc + " · " +
          e.reason + (e.stderr_summary ? " · " + e.stderr_summary : "")));
      }
      if (e.restic_error) {
        var index = e.batch_index ? "#" + e.batch_index + " " : "";
        li.appendChild(el("div", "ref", index + "restic " + e.stage + " rc=" + e.rc + " · " + e.restic_error));
      }
      ul.appendChild(li);
    });
  });
}
// Export the log to a file under shared storage and show its path, tap-to-copy,
// so the user can find and attach it to a bug report. Maps ERR_LOG_EXPORT via errMsg.
function exportLogs() {
  var btn = $("#log-export"); if (btn) btn.disabled = true;
  var done = function () { if (btn) btn.disabled = false; };
  helper("log-export", { user: activeUser }).then(function (r) {
    done();
    if (!r || !r.ok || !r.path) { modalAlert(errMsg(r)); return; }
    var res = $("#log-export-result"); if (!res) { copyText(r.path); return; }
    res.innerHTML = "";
    res.appendChild(copyRow(I18N.t("ui_logs_exported"), r.path));
    res.hidden = false;
    if (res.scrollIntoView) res.scrollIntoView({ block: "nearest" });
  }).catch(function () { done(); modalAlert(errMsg(null)); });
}
function logLabel(e) {
  var key = "log_op_" + String(e.op || "").replace(/-/g, "_");
  var tr = I18N.t(key);
  return tr === key ? (e.op || "") : tr;
}

// --- swipe left/right between tabs --------------------------------------
function setupSwipe() {
  var x0 = null, y0 = null, t0 = 0, moved = false;
  function order() { return Array.prototype.map.call(document.querySelectorAll(".tab"), function (t) { return t.dataset.tab; }); }
  document.addEventListener("touchstart", function (e) {
    if (e.touches.length !== 1) { x0 = null; return; }
    // a sideways-dragging control (the tab bar, the accent swatches, a range slider
    // like the interface scale) owns its own horizontal drag; it must not also flip tabs.
    if (e.target.closest && e.target.closest(".tabs, .swatches, input[type=range], [data-noswipe]")) { x0 = null; return; }
    x0 = e.touches[0].clientX; y0 = e.touches[0].clientY; t0 = Date.now(); moved = false;
  }, { passive: true });
  document.addEventListener("touchmove", function () { moved = true; }, { passive: true });
  document.addEventListener("touchend", function (e) {
    if (x0 === null) return;
    if (openModalEl()) { x0 = null; return; }   // a drag inside any dialog must not flip the tab behind it
    var c = e.changedTouches[0], dx = c.clientX - x0, dy = c.clientY - y0, dt = Date.now() - t0;
    x0 = null;
    if (!moved || dt > 700) return;
    if (Math.abs(dx) < 70 || Math.abs(dx) < Math.abs(dy) * 1.8) return;   // mostly-horizontal only
    var tabs = order(), cur = $(".panel.active"); if (!cur) return;
    var i = tabs.indexOf(cur.id); if (i < 0) return;
    var ni = dx < 0 ? i + 1 : i - 1;
    if (ni >= 0 && ni < tabs.length) navTab(tabs[ni]);
  }, { passive: true });
}

// --- settings -----------------------------------------------------------
var CFG = {}, _setSaveT;
// false until the stored settings were really read. Saving before that would write the defaults over them,
// turning encryption off without a word, so nothing is saved while it is false.
var CFG_OK = false;
function readCfg() {
  return helper("config-get").then(function (c) {
    if (!c || c.ok === false) return c || { ok: false };
    CFG = c; CFG_OK = true; return c;
  });
}
// The settings object the Settings form was last filled from. The form is only ever saved over that same one:
// a form still showing the defaults, or an older read, must never be written over what is stored.
var _formCfg = null;
// The stored settings have to be read (again) before anything can be saved. The change that got here is
// gone with the old values, so say so instead of letting it look saved.
function reloadBeforeSave() {
  return (CFG_OK ? Promise.resolve(CFG) : readCfg()).then(function (c) {
    if (!CFG_OK) { modalAlert(errMsg(c)); return; }
    loadSettings();
    modalAlert(I18N.t("msg_settings_reloaded"));
  });
}
// language option labels: each language shown in the current UI language AND in its
// own native name (e.g. "Ingles / English"); the chosen UI language shows once.
// Intl.DisplayNames localizes both when the webview supports it; a static endonym
// map is the fallback (then only the native name is shown). Indonesian uses the ISO
// code "id"; Android reports the legacy "in", which is normalized on detection.
var LANG_ENDONYM = {
  ar: "العربية", cs: "Čeština", de: "Deutsch", en: "English", es: "Español",
  fa: "فارسی", fr: "Français", hi: "हिन्दी", id: "Bahasa Indonesia", it: "Italiano",
  ja: "日本語", ko: "한국어", nl: "Nederlands", pl: "Polski", pt: "Português",
  ru: "Русский", sv: "Svenska", th: "ไทย", tr: "Türkçe", uk: "Українська", vi: "Tiếng Việt", zh: "中文"
};
function currentUiLang() {   // the language on screen, which i18n.js records on <html>
  var l = document.documentElement.getAttribute("lang");
  return I18N.AVAILABLE.indexOf(l) >= 0 ? l : "en";
}
function capFirst(s) { return s ? s.charAt(0).toUpperCase() + s.slice(1) : s; }
function langDisplayName(code, inLocale) {
  try {
    if (typeof Intl !== "undefined" && Intl.DisplayNames) {
      var dnCode = code;
      var dnLocale = inLocale;
      var name = new Intl.DisplayNames([dnLocale], { type: "language" }).of(dnCode);
      if (name && name !== dnCode) return capFirst(name);
    }
  } catch (e) {}
  return null;
}
function langLabel(code, uiLang) {
  var native = langDisplayName(code, code) || LANG_ENDONYM[code] || code;
  var localized = langDisplayName(code, uiLang);
  if (localized == null) return native;   // Intl.DisplayNames unavailable: native only
  return localized === native ? native : localized + " / " + native;
}
function saveGlobalPassphrase() {
  var input = $("#set-gpass"), confirm = $("#set-gpass-confirm"), state = $("#set-gpass-state");
  var status = $("#set-gpass-status"), button = $("#set-gpass-save");
  if (!input || !input.value) {
    if (status) status.textContent = I18N.t("settings_gpass_empty");
    if (input) input.focus();
    return Promise.resolve(false);
  }
  if (confirm && confirm.value !== input.value) {
    if (status) status.textContent = I18N.t("settings_pass_mismatch");
    if (state) state.textContent = I18N.t("settings_pass_mismatch");
    confirm.focus();
    return Promise.resolve(false);
  }
  if (button) button.disabled = true;
  return helper("pass-set-global", { password: input.value }).then(function (r) {
    if (!r || !r.ok) {
      var message = errMsg(r);
      if (status) status.textContent = message;
      if (state) state.textContent = message;
      return false;
    }
    if (state) state.textContent = I18N.t("settings_gpass_set");
    if (status) status.textContent = I18N.t("settings_gpass_saved");
    input.value = "";
    if (confirm) confirm.value = "";
    return true;
  }).catch(function () {
    var message = errMsg();
    if (status) status.textContent = message;
    if (state) state.textContent = message;
    return false;
  }).then(function (ok) {
    if (button) button.disabled = false;
    return ok;
  });
}
function buildLangOptions() {
  var sel = $("#set-lang"); if (!sel) return;
  var uiLang = currentUiLang();
  sel.innerHTML = "";
  ["auto"].concat(I18N.AVAILABLE).forEach(function (c) {
    var o = document.createElement("option"); o.value = c;
    o.textContent = (c === "auto") ? I18N.t("opt_theme_auto") : langLabel(c, uiLang);
    sel.appendChild(o);
  });
  setSelectValue(sel, CFG.language || "auto");
}
function loadSettings() {
  if ($("#settings").inert) return;
  _formCfg = CFG;
  buildLangOptions();
  setSelectValue($("#set-comp"), CFG.compression, "zstd:10");
  if ($("#set-gpass")) {
    $("#set-gpass").value = "";
    helper("pass-status", {}).then(function (r) { passState($("#set-gpass-state"), r, "global"); }).catch(function () { setState($("#set-gpass-state"), {}); });
    if ($("#set-gpass-save")) $("#set-gpass-save").onclick = saveGlobalPassphrase;
    if ($("#set-gpass-clear")) $("#set-gpass-clear").onclick = function () {
      helper("pass-set-global", { password: "" }).then(function (r) {
        if (!r || !r.ok) { modalAlert(errMsg(r)); return; }
        var e = $("#set-gpass-state"); if (e) e.textContent = I18N.t("settings_gpass_unset");
        var s = $("#set-gpass-status"); if (s) s.textContent = I18N.t("settings_gpass_cleared");
        $("#set-gpass").value = ""; if ($("#set-gpass-confirm")) $("#set-gpass-confirm").value = "";
      });
    };
  }
  if ($("#set-integrity-run")) $("#set-integrity-run").onclick = function () {
    startOp("integrity-sweep", { user: activeUser }, { onDone: function (p) {
        if (!p.ok) return;   // the card says why; a verdict needs a sweep that finished
        helper("sweep-result").then(function (r) {
          var s = r && r.result;
          if (!s || !Array.isArray(s.failed)) { modalAlert(errMsg(r)); return; }
          var limited = s.limited ? "\n" + I18N.t("msg_sweep_limited", { n: s.limited }) : "";
          if (!s.failed.length) { modalAlert(I18N.t("msg_sweep_ok", { n: s.checked }) + limited); return; }
          var list = s.failed.map(function (f) { return f.package + " / " + f.backup; }).join("\n");
          modalAlert(I18N.t("msg_sweep_bad", { bad: s.failed.length, n: s.checked }) + limited + "\n\n" + list);
        }).catch(function () { modalAlert(errMsg()); });
      } });
  };
  if ($("#set-enc-data")) $("#set-enc-data").checked = !!CFG.encrypt_data;
  if ($("#set-enc-apk"))  $("#set-enc-apk").checked = !!CFG.encrypt_apk;
  if ($("#set-ssaid"))    $("#set-ssaid").checked = !!CFG.ssaid;
  if ($("#set-app-netpolicy")) $("#set-app-netpolicy").checked = !!CFG.app_netpolicy;
  if ($("#set-relaunch")) $("#set-relaunch").checked = !!CFG.relaunch_apps;
  setSelectValue($("#set-mode"), CFG.default_mode || "full");
  setSelectValue($("#set-netpolicy"), CFG.network_policy || "any");
  if ($("#set-auto"))     $("#set-auto").checked = !!CFG.auto_backup;
  if ($("#set-auto-keep")) $("#set-auto-keep").value = CFG.auto_backup_keep || 5;
  if ($("#set-manual-keep")) $("#set-manual-keep").checked = (CFG.manual_keep === true);
  if ($("#set-thermal"))  $("#set-thermal").checked = (CFG.thermal_throttle !== false);
  if ($("#set-space-preflight")) $("#set-space-preflight").checked = (CFG.space_preflight !== false);
  if ($("#set-include-cache")) $("#set-include-cache").checked = (CFG.include_cache === true);
  if ($("#set-batch-timeout")) $("#set-batch-timeout").value = (CFG.batch_app_timeout != null ? CFG.batch_app_timeout : 1800);
  if ($("#set-local-copy")) $("#set-local-copy").checked = (CFG.local_copy === true);
  if ($("#set-spoof"))    $("#set-spoof").checked = (CFG.spoof_installer !== false);
  var bs = $("#block-app-search"); if (bs) bs.value = "";
  var as = $("#ai-app-search"); if (as) as.value = "";
  buildBlockPicker();
  buildAppItemsPicker();
  buildPresetsList();
  fillDestSelect();
  setSelectValue($("#set-theme"), getTheme(), "dark");
  buildAccentSwatches();
  if ($("#verifier-residue")) {
    helper("verifier-health", {}).then(function (r) { $("#verifier-residue").hidden = !(r && r.is_tell); }).catch(function () {});
    if ($("#verifier-clean")) $("#verifier-clean").onclick = function () {
      modalConfirmAction(I18N.t("verifier_residue_confirm"), I18N.t("verifier_residue_fix"), function () {
        return helper("verifier-clean", {}).then(function (r) {
          if (!r || !r.ok) { modalAlert(errMsg(r)); return; }
          return helper("verifier-health", {}).then(function (h) { $("#verifier-residue").hidden = !(h && h.is_tell); });
        });
      });
    };
  }
}
function saveSettings() {
  if (!CFG_OK || _formCfg !== CFG) { reloadBeforeSave(); return; }
  if ($("#settings").inert) return;
  clearTimeout(_setSaveT); _setSaveT = null;
  if ($("#set-mode").value === "mirror" && ($("#set-enc-data").checked || $("#set-enc-apk").checked)) {
    $("#set-status").textContent = I18N.t("msg_err_mirror_enc");
    setSelectValue($("#set-mode"), CFG.default_mode || "full");
fillDestSelect();
    $("#set-enc-data").checked = !!CFG.encrypt_data;
    $("#set-enc-apk").checked = !!CFG.encrypt_apk;
    return;
  }
  var _prevLang = CFG.language;
  CFG.compression = $("#set-comp").value;
  CFG.encrypt_data = $("#set-enc-data").checked;
  CFG.encrypt_apk = $("#set-enc-apk").checked;
  CFG.ssaid = $("#set-ssaid").checked;
  CFG.app_netpolicy = $("#set-app-netpolicy").checked;
  if ($("#set-relaunch")) CFG.relaunch_apps = $("#set-relaunch").checked;
  CFG.default_mode = $("#set-mode").value;
  if ($("#set-dest").value) CFG.default_dest = $("#set-dest").value;
  if ($("#set-gpass") && $("#set-gpass").value) saveGlobalPassphrase();
  if ($("#set-netpolicy")) CFG.network_policy = $("#set-netpolicy").value;
  if ($("#set-auto")) CFG.auto_backup = $("#set-auto").checked;
  if ($("#set-auto-keep")) { var _k = parseInt($("#set-auto-keep").value, 10) || 5; if (_k < 1) _k = 1; CFG.auto_backup_keep = _k; $("#set-auto-keep").value = _k; }   // never store keep<1 (retention would wipe)
  if ($("#set-manual-keep")) CFG.manual_keep = $("#set-manual-keep").checked;
  if ($("#set-thermal")) CFG.thermal_throttle = $("#set-thermal").checked;
  if ($("#set-space-preflight")) CFG.space_preflight = $("#set-space-preflight").checked;
  if ($("#set-include-cache")) CFG.include_cache = $("#set-include-cache").checked;
  if ($("#set-batch-timeout")) { var _bt = parseInt($("#set-batch-timeout").value, 10); CFG.batch_app_timeout = (isNaN(_bt) || _bt < 0) ? 1800 : _bt; $("#set-batch-timeout").value = CFG.batch_app_timeout; }
  if ($("#set-local-copy")) CFG.local_copy = $("#set-local-copy").checked;
  if ($("#set-spoof")) CFG.spoof_installer = $("#set-spoof").checked;
  CFG.language = $("#set-lang").value;
  cfgWrite().then(function (r) {
    if (!r || !r.ok) { saveFailed(r); return; }
    $("#set-status").textContent = I18N.t("saved");
    // Only re-init i18n when the language actually changed; auto-save fires on every field, and
    // re-rendering the whole UI on each toggle would be jarring (and lose focus).
    if (CFG.language !== _prevLang) I18N.init(CFG.language || "auto");   // the page follows through webui:i18n-applied
  });
}

// --- settings backup (export / import / wipe credentials) ----------------
// The bundle (config + jobs + dests + creds + keys) carries remote passwords, so a
// passphrase is always required; the detached worker writes it under VDBackup/.export.
function cfgDest() { return ($("#cfg-dest") && $("#cfg-dest").value) || "local"; }   // internal storage or a local folder (SD card)
function exportConfig() {
  openOpModal({ needPassword: true, newPassword: true, allowSsaid: false, titleKey: "settings_config_export",
                msg: I18N.t("settings_config_pass_msg"), confirmKey: "settings_config_export" }).then(function (res) {
    if (res == null) return;
    $("#cfg-config-status").textContent = I18N.t("settings_config_exporting");
    startOp("config-export", { password: res.password, dest: cfgDest(), user: activeUser }, { onDone: function (p) {
      $("#cfg-config-status").textContent = p.ok ? I18N.t("settings_config_exported", { path: p.path || "" }) : errMsg(p);
    } }).then(function (r) { if (!r || !r.opid) $("#cfg-config-status").textContent = ""; });
  });
}
function importConfig() {
  helper("config-exports", { dest: cfgDest(), user: activeUser }).then(function (r) {
    if (!r || !r.exports) { modalAlert(errMsg(r)); return; }
    var list = r.exports;
    var m = $("#cfg-import-modal"), ul = $("#cfg-import-list");
    ul.innerHTML = "";
    $("#cfg-import-empty").hidden = list.length > 0;
    list.forEach(function (ex) {
      var li = el("li", "row");
      var grow = el("div", "grow");
      grow.appendChild(el("div", "name", ex.name || ""));
      grow.appendChild(el("div", "pkg", fmtSize(ex.size)));
      var btn = el("button", "btn go small", I18N.t("settings_config_import"));
      btn.onclick = function () { m.hidden = true; runConfigImport(ex); };
      li.appendChild(grow); li.appendChild(btn);
      ul.appendChild(li);
    });
    m.hidden = false;
    $("#cfg-import-close").onclick = function () { m.hidden = true; };
  });
}
function runConfigImport(ex) {
  // importing a settings bundle overwrites config + jobs + destinations + saved credentials:
  // an explicit, dismissible confirmation before the (decryption) password step.
  modalConfirm(I18N.t("msg_config_import_confirm", { name: ex.name }), I18N.t("settings_config_import")).then(function (yes) {
    if (!yes) return;
    openOpModal({ needPassword: true, allowSsaid: false, titleKey: "settings_config_import",
                msg: I18N.t("settings_config_import_msg", { name: ex.name }),
                confirmKey: "settings_config_import" }).then(function (res) {
    if (res == null) return;
    $("#cfg-config-status").textContent = I18N.t("settings_config_importing");
    startOp("config-import", { ref: ex.ref, password: res.password }, { onDone: function (p) {
      $("#cfg-config-status").textContent = p.ok ? I18N.t("settings_config_imported") : errMsg(p);
      if (p.ok) readCfg().then(function (c) {
        if (!c || c.ok === false) { modalAlert(errMsg(c)); return; }
        I18N.init(CFG.language || "auto"); loadSettings(); loadDests();
      });
    } }).then(function (r) { if (!r || !r.opid) $("#cfg-config-status").textContent = ""; });
  });
  });
}
function resetData() {
  var rc = $("#set-reset-config") && $("#set-reset-config").checked;
  var rb = $("#set-reset-backups") && $("#set-reset-backups").checked;
  if (!rc && !rb) return;   // nothing selected, no-op
  modalConfirmAction(I18N.t("confirm_reset_data"), I18N.t("settings_reset_btn"), function () { return helper("reset-data", { config: !!rc, backups: !!rb }); }).then(function (r) {
    if (r === null) return;
    if (r && r.ok) location.reload(); else modalAlert(errMsg(r));
  });
}
function wipeCredentials() {
  modalConfirmAction(I18N.t("settings_wipe_credentials_confirm"), I18N.t("settings_wipe_credentials"), function () { return helper("wipe-credentials"); }).then(function (r) {
    if (r === null) return;
    if (r && r.ok) loadDests();
    $("#cfg-config-status").textContent = (r && r.ok) ? I18N.t("settings_wipe_credentials_done") : errMsg(r);
    loadRemotes();
  });
}

// --- blocklist (apps excluded from auto/scheduled backups) ---------------
// Same scrollable, searchable, tick-to-select picker as the Schedule tab (shared
// lazy icon loader: iconObserver + loadIcon + the localStorage icon cache). The
// selection store is CFG.blocklist itself (ticked = excluded), persisted on toggle.
var _blockIcons = [];
function isBlocked(pkg) { return (CFG.blocklist || []).indexOf(pkg) >= 0; }
function updateBlockCount() {
  var c = $("#block-app-count");
  if (c) c.textContent = I18N.t("ui_blocklist_count", { n: (CFG.blocklist || []).length });
}
function setBlock(pkg, on) {
  CFG.blocklist = CFG.blocklist || [];
  var i = CFG.blocklist.indexOf(pkg);
  if (on && i < 0) CFG.blocklist.push(pkg);
  else if (!on && i >= 0) CFG.blocklist.splice(i, 1);
  persistBlocklist(); updateBlockCount();
  reflectBlockInApps(pkg, on);
}
// surgically hide/show ONLY the affected app's row in the Apps list, so excluding (or
// re-including) it takes effect immediately with no full re-render. A later renderApps (search /
// filter / show-excluded toggle) rebuilds from visibleApps and stays consistent.
function reflectBlockInApps(pkg, on) {
  var list = $("#applist"); if (!list) return;
  var ic = list.querySelector('.app-ic[data-pkg="' + pkg + '"]');
  var row = ic && ic.closest(".row"); if (!row) return;
  var showExcl = $("#app-show-excluded") && $("#app-show-excluded").checked;
  row.style.display = (on && !showExcl) ? "none" : "";
}
var _cfgQ = Promise.resolve();
function cfgWrite() {
  // a write that waited behind one that failed is dropped: what is on screen is being read again
  var p = _cfgQ.then(function () { return CFG_OK ? helper("config-set", CFG) : { ok: false, skipped: true }; });
  _cfgQ = p.then(function () {}, function () {});
  return p;
}
// persist CFG; surface a failure instead of letting the in-memory toggle silently diverge from disk
function saveCfg() {
  if (!CFG_OK) { reloadBeforeSave(); return; }
  cfgWrite().then(function (r) { if (!r || !r.ok) saveFailed(r); });
}
// a change that was not stored must not stay on screen as if it were: say so and show what is stored
function saveFailed(r) {
  if (r && r.skipped) return;   // the failure before it already said so
  $("#set-status").textContent = "";
  modalAlert(errMsg(r));
  CFG_OK = false;
  // read again in the same queue as the writes: read ahead of one still on its way, it would show the old state
  _cfgQ = _cfgQ.then(readCfg).then(function () { if (CFG_OK) { loadSettings(); renderApps($("#search").value); } }, function () {});
}
function persistBlocklist() { saveCfg(); }
// The Settings pickers each hold a row per app. They are built only while the Settings tab is
// shown (loadSettings rebuilds both whenever the tab opens), so loading the app list on the Apps
// tab no longer renders every app three times.
function settingsShown() { var p = $("#settings"); return !!(p && p.classList.contains("active")); }
function buildBlockPicker() {
  var ul = $("#block-applist"); if (!ul || !settingsShown()) return;
  if (iconObserver) _blockIcons.forEach(function (ic) { iconObserver.unobserve(ic); });
  _blockIcons = []; ul.innerHTML = "";
  // Settings has its own search. The Apps tab's filters would hide the
  // very exclusions and overrides these two pickers need to edit.
  sortApps(APPS.slice()).forEach(function (a) {
    var li = el("li", "row tappable");
    var ic = el("div", "app-ic", (a.label || a.package).charAt(0).toUpperCase());
    ic.dataset.pkg = a.package;
    ic.dataset.vc = (a.versionCode != null) ? String(a.versionCode) : "0";
    var grow = el("div", "grow");
    grow.appendChild(el("div", "name", a.label || a.package));
    grow.appendChild(el("div", "pkg", a.package));
    var cb = el("input", "selbox"); cb.type = "checkbox"; cb.checked = isBlocked(a.package);
    cb.onclick = function (e) { e.stopPropagation(); setBlock(a.package, cb.checked); li.classList.toggle("sel", cb.checked); };
    li.appendChild(cb); li.appendChild(ic); li.appendChild(grow);
    if (isBlocked(a.package)) li.classList.add("sel");
    li.dataset.hay = ((a.label || "") + " " + a.package).toLowerCase();
    li.onclick = function () { cb.checked = !cb.checked; setBlock(a.package, cb.checked); li.classList.toggle("sel", cb.checked); };
    ul.appendChild(li); _blockIcons.push(ic);
    if (iconObserver) iconObserver.observe(ic); else loadIcon(ic);
  });
  filterBlockPicker($("#block-app-search") ? $("#block-app-search").value : "");
  updateBlockCount();
}
function filterBlockPicker(q) {
  q = (q || "").toLowerCase();
  var ul = $("#block-applist"); if (!ul) return;
  var rows = ul.children, shown = 0, i;
  for (i = 0; i < rows.length; i++) {
    var hit = !q || rows[i].dataset.hay.indexOf(q) >= 0;
    rows[i].hidden = !hit; if (hit) shown++;
  }
  var nm = $("#block-app-nomatch"); if (nm) nm.hidden = shown > 0;
}

// --- per-app backup item sets (an app's items for bulk/auto/scheduled backups) -------
// Store is CFG.app_items (package -> item list). Tapping an app opens a small modal to
// pick its items; no override (or all items) = the app backs up everything. The worker
// applies the set on bulk, auto and scheduled runs; a single manual backup keeps the
// user's modal choice (which is pre-filled from the set). Same searchable app picker.
var _aiIcons = [];
var AI_ITEMS = ["apk", "data", "data_de", "obb", "external", "media"];
var _aiPkg = null;
function hasAppItems(pkg) { var ov = (CFG.app_items || {})[pkg]; return !!(ov && ov.length && ov.length < AI_ITEMS.length); }
function appItemsSummary(pkg) {
  var ov = (CFG.app_items || {})[pkg];
  if (!hasAppItems(pkg)) return I18N.t("appitems_default");
  return ov.map(function (k) { return I18N.t("item_" + k); }).join(" + ");
}
function updateAiCount() {
  var n = 0, m = CFG.app_items || {};
  Object.keys(m).forEach(function (p) { if (hasAppItems(p)) n++; });
  var c = $("#ai-app-count"); if (c) c.textContent = I18N.t("ui_app_items_count", { n: n });
}
function setAppItems(pkg, items) {
  CFG.app_items = CFG.app_items || {};
  if (!items || !items.length || items.length === AI_ITEMS.length) delete CFG.app_items[pkg];
  else CFG.app_items[pkg] = items;
  saveCfg();
  updateAiCount();
}
function openAppItemsModal(pkg, label) {
  _aiPkg = pkg;
  if ($("#appitems-title")) $("#appitems-title").textContent = label || pkg;
  var ov = (CFG.app_items || {})[pkg];
  AI_ITEMS.forEach(function (k) {
    var e = $("#ai-" + k);
    if (e) e.checked = (ov && ov.length) ? (ov.indexOf(k) >= 0) : true;   // default: everything ticked
  });
  buildAiTags();
  var ti = $("#ai-tag-input"); if (ti) ti.value = "";
  var ne = $("#ai-note"); if (ne) ne.value = appNote(pkg);
  if ($("#ai-pass")) {
    $("#ai-pass").value = "";
    setState($("#ai-pass-state"), null);   // never show the previous app's state while this one loads
    helper("pass-status", { package: pkg }).then(function (r) { if (_aiPkg === pkg) passState($("#ai-pass-state"), r, "app"); })
      .catch(function () { if (_aiPkg === pkg) setState($("#ai-pass-state"), {}); });
    if ($("#ai-pass-clear")) $("#ai-pass-clear").onclick = function () { helper("pass-set-app", { package: pkg, password: "" }).then(function (r) { if (!r || !r.ok) { modalAlert(errMsg(r)); return; } setState($("#ai-pass-state"), "settings_gpass_unset"); $("#ai-pass").value = ""; }); };
  }
  $("#appitems-modal").hidden = false;
}
function closeAppItemsModal() { $("#appitems-modal").hidden = true; _aiPkg = null; }
function buildAppItemsPicker() {
  var ul = $("#ai-applist"); if (!ul || !settingsShown()) return;
  if (iconObserver) _aiIcons.forEach(function (ic) { iconObserver.unobserve(ic); });
  _aiIcons = []; ul.innerHTML = "";
  sortApps(APPS.slice()).forEach(function (a) {
    var li = el("li", "row tappable");
    var ic = el("div", "app-ic", (a.label || a.package).charAt(0).toUpperCase());
    ic.dataset.pkg = a.package;
    ic.dataset.vc = (a.versionCode != null) ? String(a.versionCode) : "0";
    var grow = el("div", "grow");
    grow.appendChild(el("div", "name", a.label || a.package));
    grow.appendChild(el("div", "pkg", a.package));
    grow.appendChild(el("div", "sub", appItemsSummary(a.package)));
    li.appendChild(ic); li.appendChild(grow);
    if (hasAppItems(a.package)) li.classList.add("sel");
    li.dataset.hay = ((a.label || "") + " " + a.package).toLowerCase();
    rowAction(li, grow, function () { openAppItemsModal(a.package, a.label || a.package); });
    ul.appendChild(li); _aiIcons.push(ic);
    if (iconObserver) iconObserver.observe(ic); else loadIcon(ic);
  });
  filterAppItemsPicker($("#ai-app-search") ? $("#ai-app-search").value : "");
  updateAiCount();
}
function filterAppItemsPicker(q) {
  q = (q || "").toLowerCase();
  var ul = $("#ai-applist"); if (!ul) return;
  var rows = ul.children, shown = 0, i;
  for (i = 0; i < rows.length; i++) {
    var hit = !q || rows[i].dataset.hay.indexOf(q) >= 0;
    rows[i].hidden = !hit; if (hit) shown++;
  }
  var nm = $("#ai-app-nomatch"); if (nm) nm.hidden = shown > 0;
}

// --- app tags (free labels to group apps; filter the list + back up a whole group) -----
// Store is CFG.app_tags (package -> [labels]). Pure client-side organization: the batch
// path reuses the normal per-app backup, so the worker needs no change.
function appTags(pkg) { return (CFG.app_tags || {})[pkg] || []; }
// Per-app free-text note (package -> string), like Neo-Backup's app Note. Client-side in CFG.
function appNote(pkg) { return (CFG.app_note || {})[pkg] || ""; }
function setAppNote(pkg, note) {
  CFG.app_note = CFG.app_note || {};
  note = (note || "").trim();
  if (!note) delete CFG.app_note[pkg]; else CFG.app_note[pkg] = note;
  saveCfg();
}
function allTags() {   // only tags carried by a currently-listed app, so uninstalled /
  var set = {};         // other-user packages never ghost into the filter dropdown
  APPS.forEach(function (a) { appTags(a.package).forEach(function (t) { set[t] = 1; }); });
  return Object.keys(set).sort(function (a, b) { return a.toLowerCase().localeCompare(b.toLowerCase()); });
}
function setAppTagList(pkg, tags) {
  CFG.app_tags = CFG.app_tags || {};
  if (!tags || !tags.length) delete CFG.app_tags[pkg]; else CFG.app_tags[pkg] = tags;
  saveCfg();
}
function addAppTag(pkg, t) {
  t = (t || "").trim(); if (!t || !pkg) return;
  var cur = appTags(pkg).slice(); if (cur.indexOf(t) < 0) { cur.push(t); setAppTagList(pkg, cur); }
}
function removeAppTag(pkg, t) { setAppTagList(pkg, appTags(pkg).filter(function (x) { return x !== t; })); }
function tagChip(text, onRemove) {
  var c = el("span", "tag-chip"); c.appendChild(el("span", null, text));
  if (onRemove) {
    var x = el("button", null, "×"); x.type = "button"; x.setAttribute("aria-label", I18N.t("delete") + ": " + text);
    x.onclick = function (e) { e.stopPropagation(); onRemove(); };
    c.appendChild(x);
  }
  return c;
}
function buildAiTags() {
  var box = $("#ai-tags"); if (!box) return;
  box.innerHTML = ""; var pkg = _aiPkg; if (!pkg) return;
  var ts = appTags(pkg);
  if (!ts.length) { box.appendChild(el("span", "muted", I18N.t("ui_tag_none"))); return; }
  ts.forEach(function (t) {
    box.appendChild(tagChip(t, function () { removeAppTag(pkg, t); buildAiTags(); buildTagChips(); renderApps($("#search").value); }));
  });
}
var tagFilters = [];
function tagActive(t) { return tagFilters.indexOf(t) >= 0; }
function toggleTagFilter(t) {
  var i = tagFilters.indexOf(t);
  if (i < 0) tagFilters.push(t); else tagFilters.splice(i, 1);
  buildTagChips(); renderApps($("#search").value);
}
function buildTagChips() {   // tap-to-toggle filter chips (multi-select, OR); renderApps owns the button
  var box = $("#app-tag-chips"); if (!box) return;
  var ts = allTags();
  tagFilters = tagFilters.filter(function (t) { return ts.indexOf(t) >= 0; });   // drop a filter whose tag is gone
  box.innerHTML = "";
  if (!ts.length) { box.hidden = true; return; }
  ts.forEach(function (t) {
    var c = el("button", "tag-filter-chip" + (tagActive(t) ? " on" : ""), t);
    c.type = "button"; c.onclick = function () { toggleTagFilter(t); };
    box.appendChild(c);
  });
  box.hidden = false;
}
// the apps a tag backup would act on: respects the user/system filter, ignores the search box
function tagFilterApps() { return tagFilters.length ? visibleApps("") : []; }
function startTagBackup() { withCfg(startTagBackupGo); }
function startTagBackupGo() {
  var pkgs = tagFilterApps().map(function (a) { return a.package; });
  if (!pkgs.length) return;
  openBackupModal(I18N.t("ui_tag_backup_title", { tag: tagFilters.join(", "), n: pkgs.length }), "").then(function (res) {
    if (!res) return;
    setSelectMode(false);
    runBatchBackup(pkgs, res);
  });
}

// --- backup presets (named item-sets; create in Settings, apply in the backup dialog) --
// Store is CFG.presets = [{id,name,items[]}]. No worker change: a preset just pre-fills the
// item checkboxes of the backup dialog, which already drives the per-op items.
function persistPresets() { saveCfg(); }
function presetById(id) { return (CFG.presets || []).filter(function (p) { return p.id === id; })[0]; }
function buildPresetsList() {
  var ul = $("#presets-list"); if (!ul) return;
  var ps = CFG.presets || []; ul.innerHTML = "";
  var em = $("#presets-empty"); if (em) em.style.display = ps.length ? "none" : "";
  ps.forEach(function (p) {
    var li = el("li", "row");
    var grow = el("div", "grow");
    grow.appendChild(el("div", "name", p.name));
    grow.appendChild(el("div", "sub", (p.items || []).map(function (k) { return I18N.t("item_" + k); }).join(" + ")));
    var del = el("button", "btn small", I18N.t("delete"));
    del.onclick = function () { CFG.presets = (CFG.presets || []).filter(function (x) { return x.id !== p.id; }); persistPresets(); buildPresetsList(); };
    li.appendChild(grow); li.appendChild(del);
    ul.appendChild(li);
  });
}
function addPreset() {
  var nm = $("#preset-name"); var name = ((nm && nm.value) || "").trim();
  if (!name) { if (nm) nm.focus(); return; }
  var items = ["apk", "data", "data_de", "obb", "external", "media"].filter(function (k) { var e = $("#pi-" + k); return e && e.checked; });
  if (!items.length) return;
  CFG.presets = CFG.presets || [];
  CFG.presets.push({ id: "p" + Date.now(), name: name, items: items });
  persistPresets();
  if (nm) nm.value = "";
  buildPresetsList();
}
function fillPresetSelect(onApply) {
  var sel = $("#backup-preset"), row = $("#backup-preset-row"); if (!sel || !row) return;
  var ps = CFG.presets || [];
  sel.innerHTML = "";
  if (!ps.length) { row.hidden = true; return; }
  var o0 = el("option", "", I18N.t("ui_preset_none")); o0.value = ""; o0.dataset.i18n = "ui_preset_none"; sel.appendChild(o0);
  ps.forEach(function (p) { var o = document.createElement("option"); o.value = p.id; o.textContent = p.name; sel.appendChild(o); });
  setSelectValue(sel, ""); row.hidden = false;
  sel.onchange = function () {
    var p = presetById(sel.value); if (!p) return;
    AI_ITEMS.forEach(function (k) {
      var e = $("#bi-" + k); if (e) e.checked = p.items.indexOf(k) >= 0;
    });
    if (onApply) onApply();
  };
}

// --- special (system-wide) backups --------------------------------------
var SPECIAL_CATS = [];
function loadSpecial() {
  helper("special-categories", { user: activeUser }).then(function (r) {
    if (!r || !r.categories) { listFail($("#special-cats"), r); return; }
    SPECIAL_CATS = (r && r.categories) ? r.categories : [];
    var box = $("#special-cats"); box.innerHTML = "";
    var ssNotice = $("#special-syssettings"), ssCb = $("#special-syssettings-cb");
    ssNotice.hidden = true; ssCb.checked = false;
    SPECIAL_CATS.forEach(function (c) {
      // opt-in categories (e.g. system_settings) overwrite device settings on restore,
      // so they get a prominent notice (off by default) instead of a plain checkbox.
      if (c.opt_in) {
        ssCb.dataset.cat = c.id; ssNotice.hidden = !c.available;
        return;
      }
      var lab = document.createElement("label"), cb = document.createElement("input");
      cb.type = "checkbox"; cb.dataset.cat = c.id; cb.checked = !!c.available; cb.disabled = !c.available;
      var sp = el("span", null, I18N.t("special_cat_" + c.id));
      if (sp.textContent === "special_cat_" + c.id) sp.textContent = c.id;
      lab.appendChild(cb); lab.appendChild(sp); box.appendChild(lab);
    });
  });
  // Destination picker (local destinations only: internal + any configured local-dir dest like an SD
  // card). The selector drives BOTH where a new special backup is written and which destination's
  // backups the list below shows.
  helper("dests-list").then(function (r) {
    DESTS = (r && r.dests) ? r.dests : DESTS;
    var sd = $("#special-dest");
    fillDestOptions(sd, (sd && sd.value) || "local", ["local"]);
    if (sd) sd.onchange = loadSpecialBackupsList;
    loadSpecialBackupsList();
  });
  loadPathBackups();
  loadAdbBackups();
  loadKeystore();
}
// list the special backups stored at the currently-selected destination (internal or a local-dir dest).
function loadSpecialBackupsList() {
  var dest = ($("#special-dest") && $("#special-dest").value) || "local";
  helper("special-list", { user: activeUser, dest: dest }).then(function (r) {
    if ((($("#special-dest") && $("#special-dest").value) || "local") !== dest) return;   // another destination was picked meanwhile
    if (r && r.backups) renderSpecialList(r.backups); else { $("#special-empty").hidden = true; listFail($("#special-list"), r); }
  });
}
// --- KeyStore vault (advanced): key material + active backend crypto ------------------------------
function ksTsDate(ts) {   // "20261217T141840Z" -> ISO so shortDate can format it
  var m = /^(\d{4})(\d\d)(\d\d)T(\d\d)(\d\d)(\d\d)Z$/.exec(ts || "");
  return m ? (m[1] + "-" + m[2] + "-" + m[3] + "T" + m[4] + ":" + m[5] + ":" + m[6] + "Z") : (ts || "");
}
function loadKeystore() {
  if (!$("#ks-backend")) return;
  helper("keystore-info", {}).then(function (r) { var e = $("#ks-backend"); if (e) e.textContent = (r && r.backend) || "-"; });
  helper("keystore-backups", {}).then(function (o) { if (o && o.backups) renderKsBackups(o.backups); else { $("#ksbk-empty").hidden = true; listFail($("#ksbk-list"), o); } });
  helper("keystore-safeguards", {}).then(function (o) { if (o && o.safeguards) renderKsSafeguards(o.safeguards); else { $("#kssg-empty").hidden = true; listFail($("#kssg-list"), o); } });
}
function renderKsBackups(list) {
  var ul = $("#ksbk-list"); if (!ul) return; ul.innerHTML = "";
  $("#ksbk-empty").hidden = !!(list && list.length);
  (list || []).forEach(function (bk) {
    var li = el("li", "row"), grow = el("div", "grow");
    grow.appendChild(el("div", "badge", I18N.t("ui_ks_badge")));
    grow.appendChild(el("div", "name", bk.keystore_backend || I18N.t("ui_ks_backend")));
    grow.appendChild(el("div", "sub", shortDate(bk.created_at)));
    var btn = el("button", "btn go small", I18N.t("restore"));
    btn.onclick = function () { ksRestore(bk.ref); };
    var del = el("button", "btn danger small", I18N.t("delete"));
    del.onclick = function () { deleteBackup(bk, loadKeystore); };
    li.appendChild(grow); li.appendChild(btn); li.appendChild(del);
    ul.appendChild(li);
  });
}
function renderKsSafeguards(list) {
  var ul = $("#kssg-list"); if (!ul) return; ul.innerHTML = "";
  $("#kssg-empty").hidden = !!(list && list.length);
  (list || []).forEach(function (sg) {
    var li = el("li", "row"), grow = el("div", "grow");
    grow.appendChild(el("div", "badge", I18N.t("ui_ks_sg_badge")));
    grow.appendChild(el("div", "name", sg.backend || "-"));
    grow.appendChild(el("div", "sub", shortDate(ksTsDate(sg.ts)) + " · " + fmtSize(sg.size)));
    var btn = el("button", "btn go small", I18N.t("restore"));
    btn.onclick = function () { ksSafeguardRestore(sg.ref); };
    li.appendChild(grow); li.appendChild(btn);
    ul.appendChild(li);
  });
}
function ksBackupOpen() {
  openOpModal({ needPassword: true, newPassword: true, allowSsaid: false, titleKey: "ui_ks_do", confirmKey: "ui_ks_do", msg: I18N.t("ui_ks_backup_msg") }).then(function (res) {
    if (res == null) return;
    startOp("keystore-backup", { password: res.password }, { kind: "backup", onDone: loadKeystore });
  });
}
function ksRestore(ref) {
  openOpModal({ needPassword: true, allowSsaid: false, titleKey: "ui_ks_restore_title", confirmKey: "restore", msg: I18N.t("ui_ks_restore_msg") }).then(function (res) {
    if (res == null) return;
    startOp("keystore-restore", { ref: ref, confirm: true, password: res.password }, { onDone: loadKeystore });
  });
}
function ksSafeguardRestore(ref) {
  modalConfirmAction(I18N.t("ui_ks_sg_restore_msg"), I18N.t("ui_ks_restore_title"), function () {
    return startOp("keystore-safeguard-restore", { ref: ref, confirm: true }, { onDone: loadKeystore });
  });
}
function renderSpecialList(list) {
  var ul = $("#special-list"); ul.innerHTML = "";
  $("#special-empty").hidden = !!(list && list.length);
  (list || []).forEach(function (bk) {
    var li = el("li", "row"), grow = el("div", "grow");
    if (bk.encrypted) grow.appendChild(statusBadge("info", I18N.t("info_encrypted")));
    grow.appendChild(el("div", "name", (bk.categories || []).map(function (c) {
      var t = I18N.t("special_cat_" + c); return t === "special_cat_" + c ? c : t; }).join(", ")));
    grow.appendChild(el("div", "sub", shortDate(bk.created_at)));
    li.appendChild(grow);
    rowAction(li, grow, function () { openSpecialRestore(bk); });
    ul.appendChild(li);
  });
}
// The backup dialogs take encryption and destination from the settings: without them a backup could go out
// in the clear, or to the wrong place. So read them first, and do not open when they cannot be read.
function withCfg(fn) {
  if (CFG_OK) return fn();
  return readCfg().then(function (c) { if (CFG_OK) { loadSettings(); return fn(); } modalAlert(errMsg(c)); });
}
function startSpecialBackup() { withCfg(specialBackupGo); }
function specialBackupGo() {
  var cats = Array.prototype.map.call($("#special-cats").querySelectorAll("input:checked"), function (c) { return c.dataset.cat; });
  var ssCb = $("#special-syssettings-cb"), ssOn = !$("#special-syssettings").hidden && ssCb.checked;
  if (ssOn) cats.push(ssCb.dataset.cat || "system_settings");
  if (!cats.length) { modalAlert(I18N.t("msg_pick_item")); return; }
  var args = { categories: cats, mode: "full", encrypt_data: !!CFG.encrypt_data, dest: (($("#special-dest") && $("#special-dest").value) || "local"), user: activeUser, portable: $("#special-portable").checked };
  if (ssOn) args.system_settings = true;   // opt-in: only sent when explicitly enabled
  var go = function (pw) { if (pw) args.password = pw; startOp("special-backup", args, { kind: "backup", onDone: loadSpecialBackupsList }); };
  if (!CFG.encrypt_data) { go(null); return; }
  // a saved default passphrase is used by the engine on its own; otherwise ask, and never go on without one
  helper("pass-status", {}).then(function (st) {
    if (st && st.global) { go(null); return; }
    openOpModal({ needPassword: true, newPassword: true, allowSsaid: false, titleKey: "backup", confirmKey: "backup", msg: I18N.t("msg_backup_pass_ask") }).then(function (res) { if (res != null) go(res.password); });
  });
}
function openSpecialRestore(bk, password) {
  var user = activeUser;
  if (bk.locked) {
    openOpModal({ needPassword: true, titleKey: "special_restore_title", confirmKey: "restore",
      msg: I18N.t("special_pass_msg") }).then(function (res) {
      if (!res) return;
      return helper("special-preview", { ref: bk.ref, user: user, password: res.password }).then(function (info) {
        if (!info || !info.ok) return modalAlert(errMsg(info));
        if (user === activeUser) openSpecialRestore(Object.assign({}, bk, { categories: info.categories, locked: false }), res.password);
      });
    }).catch(function () { modalAlert(errMsg()); });
    return;
  }
  var m = $("#special-modal"), ack = $("#special-ack"), ok = $("#special-ok"), pass = $("#special-pass");
  var err = $("#special-err"), ackRow = $("#special-ack-row");
  $("#special-modal-sub").textContent = (bk.categories || []).join(", ") + ", " + shortDate(bk.created_at);
  var box = $("#special-modal-cats"); box.innerHTML = "";
  var ssBox = $("#special-modal-syssettings"), ssCb = $("#special-modal-ss-cb");
  var hasSS = (bk.categories || []).indexOf("system_settings") >= 0;
  ssBox.hidden = !hasSS; ssCb.checked = false;
  (bk.categories || []).forEach(function (c) {
    if (c === "system_settings") return;   // opt-in: handled by the notice toggle below
    var lab = document.createElement("label"), cb = document.createElement("input");
    cb.type = "checkbox"; cb.checked = true; cb.dataset.cat = c;
    var sp = el("span", null, I18N.t("special_cat_" + c));
    if (sp.textContent === "special_cat_" + c) sp.textContent = c;
    lab.appendChild(cb); lab.appendChild(sp); box.appendChild(lab);
  });
  ack.checked = false; pass.value = password || ""; pass.hidden = !bk.encrypted;
  err.textContent = ""; ackRow.classList.remove("needsack");
  ack.onchange = function () { if (ack.checked) { err.textContent = ""; ackRow.classList.remove("needsack"); } };
  m.hidden = false;
  function closeSpecial() { pass.value = ""; m.hidden = true; }
  $("#special-cancel").onclick = closeSpecial;
  $("#special-delete").onclick = function () {
    deleteBackup({ ref: bk.ref, label: (bk.categories || []).join(", "), created_at: bk.created_at }, function () { closeSpecial(); loadSpecialBackupsList(); });
  };
  ok.onclick = function () {
    if (!ack.checked) {   // data-loss confirmation required: tell the user instead of doing nothing
      err.textContent = I18N.t("msg_overwrite_ack_required");
      ackRow.classList.add("needsack");
      try { ack.focus(); } catch (e) {}
      return;
    }
    var cats = Array.prototype.map.call(box.querySelectorAll("input:checked"), function (c) { return c.dataset.cat; });
    var ssOn = hasSS && ssCb.checked;
    if (ssOn) cats.push("system_settings");
    if (!cats.length) { err.textContent = I18N.t("msg_pick_restore_item"); return; }
    var args = { ref: bk.ref, user: user, confirm: true, categories: cats };
    if (ssOn) args.system_settings = true;   // opt-in: only sent when explicitly enabled
    if (pass.value) args.password = pass.value;
    closeSpecial();
    helper("special-restore", args).then(function (r) {
      if (r && r.opid) trackOp(r.opid, { specialRef: bk.ref, user: user, specialCats: cats, specialSysset: ssOn });
      else modalAlert(errMsg(r));
    }).catch(function () { modalAlert(errMsg()); });
  };
  // Cross-device import (merge into the live providers) of the selected categories. Additive, so it
  // is gated by an explicit warning. Shows a per-category tally (imported / skipped / unsupported).
  $("#special-import").onclick = function () {
    var cats = Array.prototype.map.call(box.querySelectorAll("input:checked"), function (c) { return c.dataset.cat; });
    if (!cats.length) { err.textContent = I18N.t("msg_pick_restore_item"); return; }
    modalConfirmAction(I18N.t("special_import_warn"), I18N.t("special_import"), function () {
      var a = { ref: bk.ref, user: user, categories: cats };
      if (pass.value) a.password = pass.value;
      return helper("special-import", a);
    }).then(function (op) {
      if (op === null) return;
      if (!op || !op.opid) { modalAlert(errMsg(op)); return; }
      closeSpecial();
      trackOp(op.opid, { onDone: function (p) {
        if (!p.ok) return;
        helper("import-result").then(function (r) {
          var s = r && r.result;
          if (!s || !s.imported) { modalAlert(errMsg(r)); return; }
          if (!s.imported.length) { modalAlert(I18N.t("special_import_none")); return; }
          var lines = s.imported.map(function (x) {
            if (x.status === "imported") return I18N.t("special_import_line", { cat: x.category, n: x.count, skipped: x.skipped });
            return x.category + ": " + I18N.t("special_import_" + x.status);
          });
          modalAlert(I18N.t("special_import_done") + "\n\n" + lines.join("\n"));
        });
      } });
    });
  };
}

// --- folder / file backup (path-backup / path-restore) -------------------
// Path backups live under .paths/ in the backups dir and are not app backups, so
// they have their own engine verb (path-list), same contract as list-backups.
function loadPathBackups() {
  helper("path-list", { user: activeUser | 0 }).then(function (out) {
    if (out && out.backups) renderPathBackups(out.backups); else { $("#pathbk-empty").hidden = true; listFail($("#pathbk-list"), out); }
  });
}
function renderPathBackups(list) {
  var ul = $("#pathbk-list"); ul.innerHTML = "";
  $("#pathbk-empty").hidden = !!(list && list.length);
  (list || []).forEach(function (bk) {
    var li = el("li", "row"), grow = el("div", "grow");
    grow.appendChild(el("div", "badge", I18N.t("ui_pathbk_badge")));
    grow.appendChild(el("div", "name", bk.source || bk.ref));
    grow.appendChild(el("div", "sub", shortDate(bk.created_at)));
    var btn = el("button", "btn go small", I18N.t("restore"));
    btn.onclick = function () { startPathRestore(bk); };
    var del = el("button", "btn danger small", I18N.t("delete"));
    del.onclick = function () { deleteBackup(bk, loadPathBackups); };
    li.appendChild(grow); li.appendChild(btn); li.appendChild(del);
    ul.appendChild(li);
  });
}
function openPathBackup() { withCfg(openPathBackupGo); }
function openPathBackupGo() {
  var p = ($("#pb-path").value || "").trim();
  if (!p || p.charAt(0) !== "/") { modalAlert(I18N.t("ui_pathbk_need_path")); return; }
  var m = $("#pathbk-modal");
  $("#pathbk-sub").textContent = p;
  var comp = $("#pb-comp"), enc = $("#pb-enc"), pass = $("#pb-pass");
  setSelectValue(comp, CFG.compression, "zstd:10");
  fillDestOptions($("#pb-dest"), CFG.default_dest, ["local", "rclone", "gdrive"]);
  enc.checked = !!CFG.encrypt_data; pass.value = ""; pass.hidden = !enc.checked;
  enc.onchange = function () { pass.hidden = !enc.checked; };
  m.hidden = false;
  $("#pb-cancel").onclick = function () { m.hidden = true; enc.onchange = null; };
  $("#pb-ok").onclick = function () {
    if (enc.checked && !pass.value) { pass.focus(); return; }
    if (!passMatches(pass)) return;
    var args = { path: p, dest: $("#pb-dest").value || "local", user: activeUser,
                 compression: comp.value, encrypt_data: enc.checked };
    if (enc.checked) args.password = pass.value;
    m.hidden = true; enc.onchange = null;
    startOp("path-backup", args, { kind: "backup", onDone: loadPathBackups });
  };
}
function startPathRestore(bk) {
  var msg = I18N.t("ui_pathbk_restore_confirm", { path: bk.source || bk.ref });
  var encd = bk.encrypted || bk.locked || (bk.encryption && bk.encryption !== "none");
  if (encd) {
    openOpModal({ needPassword: true, allowSsaid: false, overwriteAck: true, titleKey: "ui_pathbk_restore_title",
                  confirmKey: "restore", msg: msg }).then(function (res) {
      if (res == null) return;
      if (bk.source) return runPathRestore(bk, res.password);
      helper("path-preview", { ref: bk.ref, user: activeUser, manifest_hash: bk.manifest_hash, password: res.password }).then(function (info) {
        if (!info || !info.ok || !info.source) return modalAlert(errMsg(info));
        modalConfirm(I18N.t("ui_pathbk_restore_confirm", { path: info.source }), I18N.t("ui_pathbk_restore_title")).then(function (ok) {
          if (ok) runPathRestore(Object.assign({}, bk, { source: info.source }), res.password);
        });
      });
    });
  } else {
    modalConfirm(msg, I18N.t("ui_pathbk_restore_title")).then(function (ok) {
      if (!ok) return;
      runPathRestore(bk, null);
    });
  }
}
function runPathRestore(bk, password) {
  var args = { ref: bk.ref, confirm: true, user: activeUser, source: bk.source, manifest_hash: bk.manifest_hash };
  if (password) args.password = password;
  var ctx = { pathRef: bk.ref, user: activeUser, hash: bk.manifest_hash, pathSource: bk.source, onDone: loadPathBackups };
  helper("path-restore", args).then(function (r) {
    args.password = "";
    if (r && r.opid) trackOp(r.opid, ctx);
    else modalAlert(errMsg(r));
  });
}

// --- /data/adb filesystem backup (lazy tree picker) ------------------------
// Pick a subtree of /data/adb to back up or restore. The tree is lazy: one level per expand, from
// adb-list for a backup or from the stored index for a restore. Selection is tri-state, a fully
// checked folder is sent as one path (tar recurses); unchecking a child turns its folder partial
// and we descend, so .paths alone expresses any selection and no exclude list is needed.
var ADB = null, _adbSeq = 0;
function adbFmtSize(b) {
  b = +b || 0; if (!b) return "";
  var u = ["B", "KB", "MB", "GB", "TB"], i = 0;
  while (b >= 1024 && i < u.length - 1) { b /= 1024; i++; }
  return (i ? b.toFixed(1) : b) + u[i];   // 1 decimal (KB+), no space: 324B, 15.6KB, 184.3MB, 1.2GB
}
function adbIcon(t) { return t === "dir" ? "📁" : t === "link" ? "🔗" : "📄"; }
function adbMkNode(e, parent) {
  var pp = parent ? parent.path : "";
  return { name: e.name, path: (pp ? pp + "/" : "") + e.name, type: e.type, size: e.size || 0,
    hasKids: !!e.has_children, depth: parent ? parent.depth + 1 : 0, parent: parent || null,
    state: parent ? parent.state : 0, expanded: false, loaded: false, children: [],
    sizeKnown: e.type !== "dir" };
}
function adbShow() {
  var m = $("#adb-modal"); $("#adb-filter").value = ""; $("#adb-selinfo").textContent = "";
  $("#adb-tree").innerHTML = "<div class='adb-busy'>" + I18N.t("ui_adb_loading") + "</div>";
  $("#adb-total").checked = false; m.hidden = false;
}
function adbHide() { $("#adb-modal").hidden = true; ADB = null; }
function adbHelperList(path, cb) {
  helper("adb-list", { path: path }).then(function (r) {
    if (!r || r.ok === false) { modalAlert(errMsg(r)); cb([]); return; }
    cb(r.entries || []);
  }).catch(function () { cb([]); });
}
function adbOpenBackup() { withCfg(adbOpenBackupGo); }
function adbOpenBackupGo() {
  ADB = { mode: "backup", nodes: [], seq: ++_adbSeq };
  $("#adb-title").textContent = I18N.t("ui_adb_opts_title");
  $("#adb-sub").textContent = I18N.t("ui_adb_pick");
  $("#adb-bkopts").hidden = false; $("#adb-restwarn").hidden = true;
  fillDestOptions($("#adb-dest"), CFG.default_dest, ["local", "rclone", "gdrive"]);
  $("#adb-pass").onkeydown = null;
  var enc = $("#adb-enc"); enc.checked = !!CFG.encrypt_data;
  setSel($("#adb-comp"), CFG.compression || "zstd:10");
  $("#adb-pass").hidden = !enc.checked; $("#adb-pass").value = ""; $("#adb-pass")._syncTwo();
  enc.onchange = function () { $("#adb-pass").hidden = !enc.checked; };
  $("#adb-ok").textContent = I18N.t("ui_adb_do");
  adbShow();
  var _s = ADB.seq;
  adbHelperList("/data/adb", function (entries) {
    if (!ADB || ADB.seq !== _s) return;   // modal closed/reopened while loading
    ADB.nodes = entries.map(function (e) { return adbMkNode(e, null); });
    adbRender();
  });
}
function adbOpenRestore(bk) {
  ADB = { mode: "restore", nodes: [], ref: bk.ref, enc: !!(bk.encrypted || bk.locked || (bk.encryption && bk.encryption !== "none")), idx: {}, seq: ++_adbSeq };
  $("#adb-title").textContent = I18N.t("ui_adb_restore_title");
  $("#adb-sub").textContent = I18N.t("ui_adb_restore_pick");
  $("#adb-bkopts").hidden = true; $("#adb-restwarn").hidden = false;
  $("#adb-pass").hidden = !ADB.enc; $("#adb-pass").value = ""; $("#adb-pass")._syncTwo();
  $("#adb-ok").textContent = I18N.t("restore");
  adbShow();
  var _s = ADB.seq;
  // an encrypted /data/adb backup seals its file index, so the tree picker needs the passphrase.
  // Load without it for a plaintext backup; for an encrypted one, load once the user enters the
  // passphrase (Enter), reusing the same field the restore itself reads.
  var loadAdbIndex = function (pw) {
    helper("adb-index", { ref: bk.ref, password: pw }).then(function (r) {
      if (!ADB || ADB.seq !== _s) return;   // a later open supersedes this one (never cross backups)
      if (!r || r.ok === false) {
        if (r && r.code === "ERR_CRYPTO_PASS") { $("#adb-sub").textContent = I18N.t("msg_err_crypto_pass"); return; }
        modalAlert(errMsg(r)); adbHide(); return;
      }
      $("#adb-sub").textContent = I18N.t("ui_adb_restore_pick");
      var parsed = adbParseIndex(r.lines || []);
      ADB.idx = parsed.map; ADB.dirs = parsed.dirs;
      ADB.nodes = adbIdxLevel("", null); ADB.indexed = true;
      adbRender();
    });
  };
  if (ADB.enc) {
    $("#adb-sub").textContent = I18N.t("msg_err_crypto_pass");
    $("#adb-tree").innerHTML = ""; $("#adb-ok").disabled = false;   // the button opens the index first, then restores
    var _ap = $("#adb-pass"); ADB.open = function () { if (_ap.value) loadAdbIndex(_ap.value); else _ap.focus(); };
    _ap.onkeydown = function (e) { if (e.key === "Enter") { e.preventDefault(); if (_ap.value) loadAdbIndex(_ap.value); } };
  } else {
    loadAdbIndex("");
  }
}
function adbParseIndex(lines) {
  var map = Object.create(null), dirs = Object.create(null);   // null-proto: a file named "constructor"/"__proto__" must not collide
  lines.forEach(function (ln) {
    var m = ln.match(/^([dl-])\S*\s+\S+\s+(\d+)\s+\S+\s+\S+\s+(.*)$/);
    if (!m) return;
    var type = m[1] === "d" ? "dir" : m[1] === "l" ? "link" : "file";
    var p = m[3]; if (type === "link") p = p.replace(/ -> .*$/, "");
    p = p.replace(/\/+$/, "");
    // reject absolute + a real `..` SEGMENT (not a substring like foo..bar); the backend validates too
    if (!p || p.charAt(0) === "/" || ("/" + p + "/").indexOf("/../") >= 0) return;
    map[p] = { type: type, size: +m[2] || 0 };
    for (var i = p.indexOf("/"); i >= 0; i = p.indexOf("/", i + 1)) dirs[p.slice(0, i)] = true;   // every ancestor is a parent dir (O(1) hasKids)
  });
  return { map: map, dirs: dirs };
}
function adbIdxLevel(prefix, parent) {
  var pre = prefix ? prefix + "/" : "", seen = Object.create(null), out = [];
  Object.keys(ADB.idx).forEach(function (p) {
    if (pre && p.indexOf(pre) !== 0) return;
    var name = p.slice(pre.length).split("/")[0];
    if (!name || seen[name]) return; seen[name] = 1;
    var full = pre + name, info = ADB.idx[full] || { type: "dir", size: 0 };
    var hasKids = info.type === "dir" && !!ADB.dirs[full];
    out.push({ name: name, path: full, type: info.type, size: info.size, hasKids: hasKids,
      depth: parent ? parent.depth + 1 : 0, parent: parent || null,
      state: parent ? parent.state : 0, expanded: false, loaded: false, children: [], sizeKnown: true });
  });
  return out;
}
function adbLoadChildren(node, cb) {
  if (node.loaded) { cb(); return; }
  if (ADB.mode === "restore") {
    node.children = adbIdxLevel(node.path, node); node.loaded = true; cb();
  } else {
    var _s = ADB.seq;
    adbHelperList("/data/adb/" + node.path, function (entries) {
      if (!ADB || ADB.seq !== _s) return;   // stale: modal closed/reopened mid-load
      node.children = entries.map(function (e) { return adbMkNode(e, node); }); node.loaded = true; cb();
    });
  }
}
function adbMatch(n, f) {
  if (!f) return true;
  if (n.name.toLowerCase().indexOf(f) >= 0) return true;
  return n.loaded && n.children.some(function (c) { return adbMatch(c, f); });
}
function adbRender() {
  var box = $("#adb-tree"); box.innerHTML = "";
  var f = ($("#adb-filter").value || "").toLowerCase().trim();
  (function walk(nodes) {
    nodes.forEach(function (n) {
      if (!adbMatch(n, f)) return;
      box.appendChild(adbRowEl(n));
      // while filtering, descend into loaded children too, so a match in a collapsed-but-loaded
      // folder is actually revealed (not just its parent shown)
      if ((n.expanded || f) && n.children.length) walk(n.children);
    });
  })(ADB.nodes);
  if (!box.firstChild) box.innerHTML = "<div class='adb-busy'>" + I18N.t("ui_adb_nothing") + "</div>";
  adbUpdateSel();
}
function adbRowEl(n) {
  var row = el("div", "adb-row"); row.style.paddingInlineStart = (10 + n.depth * 16) + "px";
  var branch = n.type === "dir" && n.hasKids;
  var tw = el("span", "adb-twisty" + (branch ? "" : " leaf"), n.expanded ? "▾" : "▸");
  if (branch) {
    tw.setAttribute("role", "button"); tw.tabIndex = 0;
    tw.setAttribute("aria-expanded", n.expanded ? "true" : "false");
    tw.setAttribute("aria-label", n.name);
    tw.onclick = function (e) { e.stopPropagation(); adbToggle(n); };
    tw.onkeydown = function (e) { if (e.key === "Enter" || e.key === " ") { e.preventDefault(); e.stopPropagation(); adbToggle(n); } };
  }
  var cb = el("input", "adb-cb"); cb.type = "checkbox";
  cb.checked = n.state === 1; cb.indeterminate = n.state === 2;
  cb.onclick = function (e) { e.stopPropagation(); adbSet(n, cb.checked); };
  var nm = el("span", "adb-name", n.name); nm.title = n.name; if (branch) nm.onclick = function () { adbToggle(n); };
  var sz = el("span", "adb-size", n.sizeKnown ? adbFmtSize(n.size) : "");
  row.appendChild(tw); row.appendChild(cb); row.appendChild(el("span", "adb-ic", adbIcon(n.type)));
  row.appendChild(nm); row.appendChild(sz);
  if (n.type === "dir" && !n.sizeKnown && ADB.mode === "backup") {
    n.sizeKnown = true;
    helper("adb-du", { path: "/data/adb/" + n.path }).then(function (r) {
      if (r && r.size != null) { n.size = r.size; if (sz.isConnected) sz.textContent = adbFmtSize(r.size); }
    }).catch(function () {});
  }
  return row;
}
function adbToggle(n) {
  if (n.expanded) { n.expanded = false; adbRender(); return; }
  if (n.loaded) { n.expanded = true; adbRender(); return; }
  if (n.loading) return;   // a second tap before children arrive must not fire adb-list twice
  n.loading = true;
  adbLoadChildren(n, function () {
    n.loading = false;
    if (n.state === 1) n.children.forEach(function (c) { adbSetDown(c, 1); });
    n.expanded = true; adbRender();
  });
}
function adbSetDown(n, s) { n.state = s; if (n.loaded) n.children.forEach(function (c) { adbSetDown(c, s); }); }
function adbUp(n) {
  while (n) {
    var all = n.children.length > 0 && n.children.every(function (c) { return c.state === 1; });
    var none = n.children.every(function (c) { return c.state === 0; });
    n.state = all ? 1 : (none ? 0 : 2); n = n.parent;
  }
}
function adbSet(n, checked) {
  adbSetDown(n, checked ? 1 : 0); adbUp(n.parent);
  $("#adb-total").checked = ADB.nodes.length > 0 && ADB.nodes.every(function (x) { return x.state === 1; });
  adbRender();
}
function adbTotalToggle() {
  var on = $("#adb-total").checked;
  ADB.nodes.forEach(function (n) { adbSetDown(n, on ? 1 : 0); });
  adbRender();
}
function adbSelPaths() {
  var out = [];
  (function walk(nodes) {
    nodes.forEach(function (n) {
      if (n.state === 1) out.push(n.path);
      else if (n.state === 2 && n.loaded) walk(n.children);
    });
  })(ADB.nodes);
  return out;
}
function adbUpdateSel() {
  var total = $("#adb-total").checked, paths = total ? [] : adbSelPaths(), info = $("#adb-selinfo");
  info.textContent = total ? I18N.t("ui_adb_sel_all")
    : (paths.length ? I18N.t("ui_adb_sel_n", { n: paths.length }) : I18N.t("ui_adb_sel_none"));
  $("#adb-ok").disabled = !total && !paths.length && !(ADB.enc && !ADB.indexed);
}
function adbSubmit() {
  var total = $("#adb-total").checked, paths = total ? [] : adbSelPaths();
  if (ADB.enc && !ADB.indexed) { ADB.open(); return; }
  if (!total && !paths.length) return;
  if (ADB.mode === "backup") {
    var enc = $("#adb-enc").checked, pass = $("#adb-pass").value;
    if (enc && !pass) { $("#adb-pass").focus(); return; }
    if (!passMatches($("#adb-pass"))) return;
    var a = { compression: $("#adb-comp").value, encrypt_data: enc };
    var _ds = $("#adb-dest"); if (_ds && _ds.value) a.dest = _ds.value;
    if (!total) a.paths = paths;
    if (enc) a.password = pass;
    adbHide(); $("#adb-pass").value = "";
    startOp("adb-backup", a, { kind: "backup", onDone: loadAdbBackups });
  } else {
    var p2 = ADB.enc ? $("#adb-pass").value : null;
    if (ADB.enc && !p2) { $("#adb-pass").focus(); return; }
    var a2 = { ref: ADB.ref, confirm: true };
    if (!total) a2.paths = paths;
    if (p2) a2.password = p2;
    adbHide(); $("#adb-pass").value = "";
    startOp("adb-restore", a2, { onDone: function (p) { loadAdbBackups(); if (p.ok) modalAlert(I18N.t("ui_adb_restore_reboot")); } });
  }
}
function loadAdbBackups() {
  helper("adb-backups", {}).then(function (out) {
    if (out && out.backups) renderAdbBackups(out.backups); else { $("#adbbk-empty").hidden = true; listFail($("#adbbk-list"), out); }
  });
}
function renderAdbBackups(list) {
  var ul = $("#adbbk-list"); if (!ul) return; ul.innerHTML = "";
  $("#adbbk-empty").hidden = !!(list && list.length);
  (list || []).forEach(function (bk) {
    var li = el("li", "row"), grow = el("div", "grow");
    grow.appendChild(el("div", "badge", I18N.t("ui_adb_badge")));
    var what = bk.mode === "selective" && bk.paths && bk.paths.length ? bk.paths.join(", ") : I18N.t("ui_adb_sel_all");
    grow.appendChild(el("div", "name", what));
    grow.appendChild(el("div", "sub", shortDate(bk.created_at)));
    var btn = el("button", "btn go small", I18N.t("restore"));
    btn.onclick = function () { adbOpenRestore(bk); };
    var del = el("button", "btn danger small", I18N.t("delete"));
    del.onclick = function () { deleteBackup(bk, loadAdbBackups); };
    li.appendChild(grow); li.appendChild(btn); li.appendChild(del);
    ul.appendChild(li);
  });
}

// --- accent colour (optional, remembered on the device) ------------------
// A custom accent overrides the theme's default --accent in both light and dark.
// Empty = use the theme default. Presets + a free colour picker + a reset swatch.
var ACCENTS = ["#38bdf8", "#22c55e", "#f43f5e", "#a855f7", "#f59e0b", "#14b8a6", "#e11d48", "#6366f1"];
function buildAccentSwatches() {
  var box = $("#accent-swatches"); if (!box || box._built) return; box._built = true;
  // reset first, then the preset swatches and the custom picker, in one non-wrapping
  // horizontal row that scrolls sideways (see .swatches in the CSS).
  var reset = el("button", "swatch swatch-reset", "×"); reset.type = "button";
  reset.title = I18N.t("ui_accent_default"); reset.setAttribute("data-i18n-title", "ui_accent_default"); reset.onclick = function () { applyAccent(""); };
  box.appendChild(reset);
  ACCENTS.forEach(function (c) {
    var b = el("button", "swatch"); b.style.background = c; b.title = c; b.type = "button";
    b.onclick = function () { applyAccent(c); };
    box.appendChild(b);
  });
  var custom = document.createElement("input"); custom.type = "color"; custom.className = "swatch swatch-custom";
  custom.value = getAccent() || "#38bdf8";
  custom.oninput = function () { applyAccent(this.value); };
  box.appendChild(custom);
}

// Theme (auto|dark|light), interface scale and accent live in window.Shell (shell.js);
// the aliases at the top of this file map them to the names used below. The scale control
// is auto-wired by shell.js (<input data-scale> + [data-scale-readout]); nothing to do here.

// A static select has one presentation: data-segmented for inline buttons
// or data-cs for a dropdown. The native select owns the value in both cases.
function segmentize(sel) {
  if (sel._segSync) return;
  var group = el("div", "segmented"); group.setAttribute("role", "radiogroup");
  var buttons = [];
  function setActive() {
    buttons.forEach(function (b) {
      var on = b.dataset.val === sel.value;
      b.classList.toggle("on", on);
      b.setAttribute("aria-checked", on ? "true" : "false");
      b.tabIndex = on ? 0 : -1;
    });
  }
  Array.prototype.forEach.call(sel.options, function (o) {
    var b = el("button", "segment"); b.type = "button"; b.dataset.val = o.value;
    b.setAttribute("role", "radio");
    var key = o.getAttribute("data-i18n");
    if (key) { b.setAttribute("data-i18n", key); b.textContent = I18N.t(key); }
    else b.textContent = o.textContent;
    b.onclick = function () {
      if (sel.value === o.value) return;
      sel.value = o.value;
      sel.dispatchEvent(new Event("change", { bubbles: true }));
    };
    b.onkeydown = function (e) {
      if (e.key !== "ArrowLeft" && e.key !== "ArrowRight") return;
      e.preventDefault();
      var i = buttons.indexOf(b), ni = i + (e.key === "ArrowRight" ? 1 : -1);
      if (ni < 0 || ni >= buttons.length) return;
      buttons[ni].focus(); buttons[ni].click();
    };
    group.appendChild(b); buttons.push(b);
  });
  sel.style.display = "none"; sel._segSync = setActive;
  sel.addEventListener("change", setActive);
  sel.parentNode.insertBefore(group, sel.nextSibling);
  setActive();
}

// --- update check (button-triggered; never auto-runs on load) ------------
// Fills and shows the dismissible update banner from an update-check result that
// reports an available update. Shared by the manual check and the auto-check.
function showUpdateBanner(r, scroll) {
  var banner = $("#update-banner");
  $("#update-banner-title").textContent = I18N.t("ui_update_available", { version: r.latest_version || "" });
  var msg = I18N.t("ui_update_via_manager");
  if (r.notes) msg = r.notes + "\n\n" + msg;
  $("#update-banner-msg").textContent = msg;
  if (banner) { banner.classList.add("show"); if (scroll && banner.scrollIntoView) banner.scrollIntoView({ block: "center" }); }
}

// Wires to the helper "update-check" verb. On an available update it shows the
// dismissible banner and points the user at their root manager (which performs the
// actual update via the module's updateJson); it never opens external URLs itself.
function checkForUpdates() {
  var btn = $("#update-check");
  if (btn) { btn.disabled = true; btn.textContent = I18N.t("ui_update_checking"); }
  var restore = function () { if (btn) { btn.disabled = false; btn.textContent = I18N.t("ui_check_updates"); } };
  helper("update-check").then(function (r) {
    restore();
    if (!r || r.ok === false) { modalAlert(errMsg(r)); return; }
    if (r.update_available) { showUpdateBanner(r, true); }
    else { var b = $("#update-banner"); if (b) b.classList.remove("show"); modalAlert(I18N.t("ui_update_latest")); }
  }).catch(function () { restore(); modalAlert(I18N.t("msg_err_update_check")); });
}

// Silent, throttled auto-check on open: at most once an hour (localStorage ts).
// Shows the banner only when a newer version exists; never alerts, never nags,
// and fails silently (offline shows nothing). The manual button is unaffected.
var UPDATE_CHECK_THROTTLE_MS = 3600000;
// The update check is a NETWORK call (it fetches the published manifest). The root manager's
// exec bridge serializes shell calls, so running it inline on load let a slow or unreachable
// network hold the queue for the whole timeout and freeze the app list, icons and navigation
// (they all go through the same bridge). So it runs DEFERRED, once the UI is idle, and with a
// short timeout; a finished or failed check only ever raises the "update available" banner,
// never blocks.
function deferredUpdateCheck() {
  if (window.requestIdleCallback) requestIdleCallback(autoCheckUpdates, { timeout: 6000 });
  else setTimeout(autoCheckUpdates, 4000);
}
function autoCheckUpdates() {
  var now = Date.now(), last = 0;
  try { last = parseInt(localStorage.getItem("vdb_update_last_check"), 10) || 0; } catch (e) {}
  if (now - last < UPDATE_CHECK_THROTTLE_MS) return;
  try { localStorage.setItem("vdb_update_last_check", String(now)); } catch (e) {}
  helper("update-check", { timeout: 8 }).then(function (r) {
    if (r && r.ok !== false && r.update_available) showUpdateBanner(r, false);
  }).catch(function () {});
}

// Text built by script does not carry data-i18n: rebuild it when the language really changes.
var _shownLang = null;
function refreshLanguage() {
  var l = currentUiLang(), was = _shownLang; _shownLang = l;
  if (was === null || was === l) return;
  renderApps($("#search").value);
  buildTagChips(); updateSelCount(); updateJobSelCount(); updateBlockCount();
  // a list that failed to load keeps saying so: drawing it from the empty array would pass for "none"
  if (listFailed($("#destlist"))) fillDestSelect(); else renderDests(DESTS);
  if (!listFailed($("#remotelist"))) renderRemotes();
  fillRemoteSelect(); syncDestFields();
  if (!listFailed($("#joblist"))) renderJobs(JOBS);
  document.querySelectorAll(".list-fail").forEach(function (row) { row.textContent = errMsg(row._fail); });
  $("#app-select").textContent = I18N.t(selectMode ? "ui_cancel" : "ui_select");
  $("#bk-select").textContent = I18N.t(bkSelectMode ? "ui_cancel" : "ui_select");
  buildLangOptions(); buildPresetsList(); buildAppItemsPicker();
  backupsLoaded = false; if (curTabId() === "backups") ensureBackups();
}

// --- boot ---------------------------------------------------------------
function loadModuleStatus() {
  return helper("ping", undefined, false, 6000).then(function (r) {
    if (r && r.version) { $("#ver").textContent = r.version; if ($("#about-ver")) $("#about-ver").textContent = r.version + ", " + (r.abi || ""); }
    var hint = $("#set-crypto-check");
    if (hint && r && r.crypto_ok === false && /^ERR_CRYPTO_/.test(r.crypto_code)) {
      hint.dataset.i18n = "msg_" + r.crypto_code.toLowerCase();
      hint.textContent = errMsg({ code: r.crypto_code });
      hint.hidden = false;
    }
  }).catch(function () {});
}

function boot() {
  if (I18N.primeFromCache) I18N.primeFromCache();   // paint the saved language before the async config-get (no English flash)
  // cs-dropdown.js (shell) auto-enhances every static <select data-cs> on load; re-sync the themed
  // triggers whenever i18n (re)applies, since that rewrites <option> text the per-select observer misses.
  document.addEventListener("webui:i18n-applied", function () {
    if (typeof csEnhanceAll === "function") csEnhanceAll();
    refreshLanguage();
    if ($("#update-banner-x")) $("#update-banner-x").setAttribute("aria-label", I18N.t("ui_close"));
    if (_vdluInit && window.VDLU && typeof VDLU.applyI18n === "function") {   // re-translate the VDLU widget on a runtime language change, once it exists
      loadVdluI18n(currentUiLang()).then(function (dict) { VDLU.applyI18n(dict || {}); });
    }
  });
  applyTheme(getTheme());
  applyAccent(getAccent());
  document.querySelectorAll(".tab").forEach(function (t) {
    t.onclick = function () { navTab(t.dataset.tab); };
  });
  $("#refresh").onclick = loadApps;
  $("#search").oninput = debounce(function () { renderApps($("#search").value); }, 120);
  $("#app-filter").onchange = function () { renderApps($("#search").value); };
  $("#app-sort").onchange = function () { renderApps($("#search").value); };
  if ($("#app-backup-filter")) $("#app-backup-filter").onchange = function () { renderApps($("#search").value); };
  if ($("#app-show-excluded")) $("#app-show-excluded").onchange = function () { renderApps($("#search").value); };
  if ($("#app-backuptag")) $("#app-backuptag").onclick = startTagBackup;
  $("#app-select").onclick = function () { setSelectMode(!selectMode); };
  $("#app-selall").onclick = function () { visibleApps($("#search").value).forEach(function (a) { selected[a.package] = { package: a.package, label: a.label }; }); updateSelCount(); renderApps($("#search").value); };
  $("#app-selnone").onclick = function () { selected = {}; updateSelCount(); renderApps($("#search").value); };
  $("#app-backupsel").onclick = startBatchBackup;
  $("#bk-select").onclick = function () { setBkSelectMode(!bkSelectMode); };
  if ($("#bk-search")) $("#bk-search").oninput = debounce(function () { bkQuery = $("#bk-search").value; renderBackups(BACKUPS); }, 120);
  $("#bk-selall").onclick = function () { selectVisibleBackups(); };
  $("#bk-selnone").onclick = function () { bkSelected = {}; updateBkSelCount(); renderBackups(BACKUPS); };
  if ($("#bk-seluninstalled")) $("#bk-seluninstalled").onclick = function () {
    // select the backups whose app is no longer installed, so they can be bulk-deleted to free
    // space. Selects only (does not delete), the user reviews and uses the existing Delete button.
    // A destination can hold backups of every Android user, so an app only counts as gone when no user has it.
    // Any list that cannot be read stops this: guessing here would offer backups of installed apps for deletion.
    return helper("installed-packages").then(function (r) {
      if (!r || !r.packages || !r.packages.length) { modalAlert(errMsg(r)); return false; }
      var inst = {}; r.packages.forEach(function (p) { inst[p] = true; });
      shownBackups().forEach(function (b) {
        if (b.mode !== "mirror" && b.package && b.package.indexOf(".") >= 0 && !inst[b.package]) bkSelected[b.ref] = { ref: b.ref, package: b.package, items: b.items };
      });
      updateBkSelCount(); renderBackups(BACKUPS);
      return true;
    });
  };
  $("#bk-restoresel").onclick = startBatchRestore;
  if ($("#bk-deletesel")) $("#bk-deletesel").onclick = startBatchDelete;
  if ($("#tg-backups-open")) $("#tg-backups-open").onclick = openTelegramBackups;
  if ($("#rc-backups-open")) $("#rc-backups-open").onclick = function () { openRcloneBackups(); };
  $("#job-save").onclick = saveJob;
  $("#job-cancel").onclick = function () { fillJobForm(null); };
  $("#job-all").onchange = updateJobForm;
  $("#job-mode").onchange = fillJobDest;
  if ($("#set-mode")) $("#set-mode").onchange = fillDestSelect;
  $("#job-action").onchange = updateJobForm;
  $("#job-app-search").oninput = function () { filterJobPicker(this.value); };
  $("#log-open").onclick = function () { navTab("log"); };
  if ($("#log-export")) $("#log-export").onclick = exportLogs;
  if ($("#log-clear")) $("#log-clear").onclick = function () {
    modalConfirmAction(I18N.t("confirm_clear_logs"), I18N.t("ui_clear_logs"), function () { return helper("log-clear", {}); }).then(function (r) {
      if (r === null) return;
      if (r && r.ok) openLog(); else modalAlert(errMsg(r));
    });
  };
  $("#block-app-search").oninput = function () { filterBlockPicker(this.value); };
  if ($("#ai-app-search")) $("#ai-app-search").oninput = function () { filterAppItemsPicker(this.value); };
  if ($("#appitems-save")) $("#appitems-save").onclick = function () {
    if (!_aiPkg) return;
    var items = AI_ITEMS.filter(function (k) { var e = $("#ai-" + k); return e && e.checked; });
    if (!items.length) { showToast(I18N.t("msg_pick_item")); return; }   // none ticked must not turn into "everything"
    if ($("#ai-note")) setAppNote(_aiPkg, $("#ai-note").value);
    if ($("#ai-pass") && $("#ai-pass").value) {   // confirm a NEW passphrase before saving (typo -> unrecoverable backups)
      var _ac = $("#ai-pass-confirm");
      if (_ac && _ac.value !== $("#ai-pass").value) { setState($("#ai-pass-state"), "settings_pass_mismatch"); return; }
      helper("pass-set-app", { package: _aiPkg, password: $("#ai-pass").value }).then(function (r) { if (!r || !r.ok) modalAlert(errMsg(r)); });
      $("#ai-pass").value = ""; if (_ac) _ac.value = "";
    }
    setAppItems(_aiPkg, items); closeAppItemsModal(); buildAppItemsPicker(); renderApps($("#search") ? $("#search").value : "");
  };
  if ($("#appitems-clear")) $("#appitems-clear").onclick = function () {
    if (_aiPkg) setAppItems(_aiPkg, null);
    closeAppItemsModal(); buildAppItemsPicker();
  };
  if ($("#appitems-cancel")) $("#appitems-cancel").onclick = closeAppItemsModal;
  var _aiTagCommit = function () {
    var ti = $("#ai-tag-input"); if (!ti || !_aiPkg) return;
    addAppTag(_aiPkg, ti.value); ti.value = ""; ti.focus();
    buildAiTags(); buildTagChips(); renderApps($("#search").value);
  };
  if ($("#ai-tag-add")) $("#ai-tag-add").onclick = _aiTagCommit;
  if ($("#ai-tag-input")) $("#ai-tag-input").onkeydown = function (e) { if (e.key === "Enter") { e.preventDefault(); _aiTagCommit(); } };
  if ($("#preset-add")) $("#preset-add").onclick = addPreset;
  $("#special-backup").onclick = startSpecialBackup;
  if ($("#prov-open")) $("#prov-open").onclick = openProvenance;
  if ($("#update-check")) $("#update-check").onclick = checkForUpdates;
  if ($("#update-banner-x")) $("#update-banner-x").onclick = function () { $("#update-banner").classList.remove("show"); };
  $("#user-sel").onchange = changeUser;
  $("#set-save").onclick = saveSettings;
  // Auto-save: persist every Settings control the moment it changes (the app-pickers already did),
  // removing the deferred-Save island where toggling a field and leaving silently lost it. Scoped to
  // the set-* controls (pickers self-save); debounced for fast-firing selects. The Save button stays
  // as a harmless manual trigger.
  if ($("#settings")) {
    // Don't save placeholder values while waiting for config-get.
    $("#settings").inert = true;
    $("#settings").addEventListener("change", function (e) {
      if (this.inert || !e.target || !/^set-/.test(e.target.id || "")) return;
      // never auto-persist on the one-shot reset checkboxes (they are actioned by their own button,
      // not saved) nor the passphrase pair (saving before the confirm is typed flashes a spurious
      // mismatch); those go through the explicit Save button.
      if (/^set-(reset|gpass)/.test(e.target.id)) return;
      clearTimeout(_setSaveT); _setSaveT = setTimeout(saveSettings, 250);
    });
  }
  if ($("#cfg-export")) $("#cfg-export").onclick = exportConfig;
  if ($("#cfg-import")) $("#cfg-import").onclick = importConfig;
  if ($("#cfg-wipe")) $("#cfg-wipe").onclick = wipeCredentials;
  if ($("#cfg-reset")) $("#cfg-reset").onclick = resetData;
  $("#d-save").onclick = addDest;
  $("#d-cancel").onclick = function () { fillDestForm(null); };
  $("#d-type").onchange = function () { $("#d-pass").value = ""; resetRemoteForm(); syncDestFields(); };
  $("#d-remote").onchange = function () { $("#d-pass").value = ""; resetRemoteForm(); syncRemoteButton(); };
  $("#d-edit-remote").onclick = function () { editRemote($("#d-remote").value); };
  if ($("#d-add-remote")) $("#d-add-remote").onclick = focusAddRemote;
  $("#d-browse").onclick = function () { openDirPicker("#d-path"); };
  $("#pb-browse").onclick = function () { openDirPicker("#pb-path", "both"); };
  $("#pb-backup").onclick = openPathBackup;
  $("#mount-hide-dismiss").onclick = function () { $("#mount-hide-modal").hidden = true; };
  $("#mount-hide-add").onclick = function () { $("#mount-hide-modal").hidden = true; openHmaList(); };
  if ($("#adb-backup-open")) {
    $("#adb-backup-open").onclick = adbOpenBackup;
    $("#adb-cancel").onclick = adbHide;
    $("#adb-ok").onclick = adbSubmit;
    $("#adb-total").onchange = adbTotalToggle;
    $("#adb-filter").oninput = function () { if (ADB) adbRender(); };
  }
  if ($("#ks-backup-open")) $("#ks-backup-open").onclick = ksBackupOpen;
  $("#r-save").onclick = addRemote;
  $("#r-cancel").onclick = finishRemoteEdit;
  $("#r-backend").onchange = function () {
    $("#r-pass").value = $("#r-skey").value = $("#r-key").value = $("#r-token").value = "";
    syncRemoteFields();
  };
  $("#r-add-param").onclick = addParamRow;
  $("#r-authorize").onclick = startAuthorize;
  $("#r-auth-cancel").onclick = cancelAuthorize;
  syncDestFields();
  syncRemoteFields();
  $("#companion-hma-add").onclick = openHmaList;
  $("#companion-hma-dismiss").onclick = function () { $("#companion-hma").hidden = true; };
  if ($("#susfs-notice-dismiss")) $("#susfs-notice-dismiss").onclick = function () { SUSFS_DISMISSED = true; $("#susfs-notice").hidden = true; };
  $("#import-scan").onclick = scanImports;
  $("#theme-btn").onclick = function () {
    applyTheme(effectiveTheme() === "light" ? "dark" : "light");
    setSelectValue($("#set-theme"), getTheme(), "dark");
  };
  if ($("#set-theme")) $("#set-theme").onchange = function () { applyTheme(this.value); };
  passTwice($("#pw-input"), function () { return _pwNew; });
  passTwice($("#backup-pass"), function () { return true; });
  passTwice($("#backup-repo-pass"), function () { return true; });
  passTwice($("#pb-pass"), function () { return true; });
  passTwice($("#adb-pass"), function () { return !!(ADB && ADB.mode === "backup"); });
  document.querySelectorAll("select[data-segmented]").forEach(segmentize);
  setupSwipe();
  setupDialogs();
  setupBackNav();
  initVdlu();   // VDLU: evaluate reboot banner + auto_on_webui_open on load (panel mounts on tab open)

  readCfg().then(function () { activeUser = (CFG.user != null) ? (CFG.user | 0) : 0; return I18N.init(CFG_OK ? (CFG.language || "auto") : undefined); })   // settings not read: keep the language last shown
    .then(function () {
      I18N.apply();
      $("#settings").inert = false;
      if (settingsShown()) loadSettings();
      // The bridge runs one exec at a time, so call order is load order. The app list is the
      // first screen: ask for it first, and queue what the other tabs need only behind it.
      var rest = function () {
        loadOverview(); reattachOps(); loadDests();
        if (!settingsShown()) loadSettings();
        recoverPendingAuth(); deferredUpdateCheck();
        helper("sanitize").catch(function () {});   // self-heal backup-folder perms, fire-and-forget
      };
      loadUsers().then(rest, rest);
    });

  loadModuleStatus();
}
document.addEventListener("DOMContentLoaded", boot);
