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
 *  Source         : https://github.com/VD171/VD-Backup
 *  GitHub         : @VD171 https://github.com/VD171
 *  XDA-Developers : @VD171 https://xdaforums.com/m/vd171.4699873/
 *  XDA thread     : https://xdaforums.com/t/VD-Backup.4807267/
 *  Telegram       : @VD_Priv8 https://t.me/VD_Priv8
 *  Channel        : @Priv8_VD https://t.me/Priv8_VD
 *  Discord        : @VD.Priv8 https://discord.com/users/1296831918989639721
 *  E-mail         : vd.priv8@pm.me
 * ======================================================================
 *
 *  What an app keeps in Android itself (KeyStore keys, accounts), for the helper verbs
 *  keys-check and accounts-put.
 */
package ru.vd171.vdbackup;

import android.accounts.Account;
import android.app.Application;
import android.content.Context;
import android.content.ContextWrapper;
import android.os.Build;
import android.os.Bundle;
import android.os.IBinder;
import android.os.Looper;
import android.security.keystore.KeyInfo;
import android.security.keystore.KeyPermanentlyInvalidatedException;
import android.security.keystore.KeyProperties;
import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.lang.reflect.Constructor;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.nio.charset.StandardCharsets;
import java.security.Key;
import java.security.KeyFactory;
import java.security.KeyStore;
import java.security.PrivateKey;
import java.security.Signature;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Iterator;
import java.util.List;
import javax.crypto.Cipher;
import javax.crypto.Mac;
import javax.crypto.SecretKey;
import javax.crypto.SecretKeyFactory;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.IvParameterSpec;
import org.json.JSONObject;

/** What an app keeps in Android itself: its KeyStore keys and its accounts. Runs as that app's own uid. */
final class Logins {

    private Logins() { }

    /** Root steps down to the app for good. Binder reports the main thread, the one this runs on. */
    static void become(int uid) throws Exception {
        if (uid % 100000 < 10000) throw new IllegalArgumentException("not an app uid");
        Class<?> os = Class.forName("android.system.Os");
        try { os.getMethod("setgroups", int[].class).invoke(null, (Object) new int[0]); } catch (Throwable ignore) { }
        os.getMethod("setgid", int.class).invoke(null, uid);
        os.getMethod("setuid", int.class).invoke(null, uid);
        if (android.os.Process.myUid() != uid) throw new IllegalStateException("uid not changed");
    }

    private static KeyStore open(final String pkg) throws Exception {
        if (Build.VERSION.SDK_INT < 31) {   // the older provider asks the running application for its name
            if (Looper.getMainLooper() == null) Looper.prepareMainLooper();
            Class<?> at = Class.forName("android.app.ActivityThread");
            Constructor<?> c = at.getDeclaredConstructor(); c.setAccessible(true);
            Object t = c.newInstance();
            Field cur = at.getDeclaredField("sCurrentActivityThread"); cur.setAccessible(true); cur.set(null, t);
            Application app = new Application();
            Method attach = ContextWrapper.class.getDeclaredMethod("attachBaseContext", Context.class); attach.setAccessible(true);
            attach.invoke(app, new ContextWrapper((Context) at.getMethod("getSystemContext").invoke(t)) {
                @Override public String getPackageName() { return pkg; }
                public String getOpPackageName() { return pkg; }
                @Override public Context getApplicationContext() { return this; }
            });
            Field ini = at.getDeclaredField("mInitialApplication"); ini.setAccessible(true); ini.set(t, app);
        }
        Class<?> p;
        try { p = Class.forName("android.security.keystore2.AndroidKeyStoreProvider"); }
        catch (ClassNotFoundException e) { p = Class.forName("android.security.keystore.AndroidKeyStoreProvider"); }
        p.getMethod("install").invoke(null);
        KeyStore ks = KeyStore.getInstance("AndroidKeyStore"); ks.load(null);
        return ks;
    }

    /** True only when Android says the key itself is no good. Anything else, a busy service or a fingerprint asked for, is not. */
    private static boolean dead(Throwable e) {
        for (Throwable t = e; t != null; t = t.getCause()) {
            if (t instanceof KeyPermanentlyInvalidatedException) return true;
            if (t.getClass().getName().endsWith("KeyStoreException")) {
                try {
                    int c = (Integer) t.getClass().getMethod("getErrorCode").invoke(t);
                    if (c == -33) return true;   // the backend does not recognise the key as its own
                } catch (Throwable ignore) { }
                String s = String.valueOf(t.getMessage());
                if (s.contains("INVALID_KEY_BLOB") || s.contains("Invalid key blob") || s.contains("code: -33 ")) return true;
            }
            if (t == t.getCause()) break;
        }
        return false;
    }

    private static String one(String[] a, String no) { return a == null || a.length == 0 ? no : a[0]; }

    private static void probe(Key k) throws Exception {
        KeyInfo i; String alg = k.getAlgorithm();
        if (k instanceof PrivateKey) i = KeyFactory.getInstance(alg, "AndroidKeyStore").getKeySpec(k, KeyInfo.class);
        else i = (KeyInfo) SecretKeyFactory.getInstance(alg, "AndroidKeyStore").getKeySpec((SecretKey) k, KeyInfo.class);
        if (Build.VERSION.SDK_INT >= 31 && i.getRemainingUsageCount() != -1) return;   // never spend a counted use
        int u = i.getPurposes();
        if (k instanceof PrivateKey) {
            if ((u & KeyProperties.PURPOSE_SIGN) != 0) {
                String d = one(i.getDigests(), "NONE").replace("-", "");
                boolean pss = "PSS".equals(one(i.getSignaturePaddings(), ""));
                Signature s = Signature.getInstance(d + "with" + ("EC".equals(alg) ? "ECDSA" : "RSA" + (pss ? "/PSS" : "")));
                s.initSign((PrivateKey) k);
            } else if ((u & KeyProperties.PURPOSE_DECRYPT) != 0 && "RSA".equals(alg)) {
                Cipher c = Cipher.getInstance("RSA/ECB/" + ("PKCS1Padding".equals(one(i.getEncryptionPaddings(), "")) ? "PKCS1Padding" : "OAEPPadding"));
                c.init(Cipher.DECRYPT_MODE, k);
            }
        } else if (alg.startsWith("Hmac")) {
            Mac m = Mac.getInstance(alg); m.init(k);
        } else if ("AES".equals(alg)) {
            String b = one(i.getBlockModes(), "GCM"), p = one(i.getEncryptionPaddings(), "NoPadding");
            Cipher c = Cipher.getInstance("AES/" + b + "/" + p);
            if ((u & KeyProperties.PURPOSE_ENCRYPT) != 0) c.init(Cipher.ENCRYPT_MODE, k);
            else if ("ECB".equals(b)) c.init(Cipher.DECRYPT_MODE, k);
            else c.init(Cipher.DECRYPT_MODE, k, "GCM".equals(b) ? new GCMParameterSpec(128, new byte[12]) : new IvParameterSpec(new byte[16]));
        }
    }

    /** keys-check uid pkg: use each key once. One that is dead here goes, so the app makes a new one instead of failing. */
    static String keys(int uid, String pkg) throws Exception {
        become(uid);
        KeyStore ks = open(pkg);
        int good = 0, unsure = 0, gone = 0; StringBuilder why = new StringBuilder();
        for (String a : Collections.list(ks.aliases())) {
            try {
                if (!ks.isKeyEntry(a)) continue;
                Key k = ks.getKey(a, null);
                if (k == null) { unsure++; continue; }
                probe(k); good++;
            } catch (Throwable e) {
                if (dead(e)) { gone++; try { ks.deleteEntry(a); } catch (Throwable ignore) { } }
                else { unsure++; Throwable r = e; while (r.getCause() != null && r.getCause() != r) r = r.getCause();
                       if (why.length() < 200) why.append(r.getClass().getSimpleName()).append(' '); }
            }
        }
        return "{\"ok\":true,\"good\":" + good + ",\"unsure\":" + unsure + ",\"dead\":" + gone + ",\"why\":\"" + why.toString().trim() + "\"}";
    }

    private static Method find(Object o, String name, int min) throws Exception {
        for (Method m : o.getClass().getMethods()) if (m.getName().equals(name) && m.getParameterTypes().length >= min) return m;
        throw new NoSuchMethodException(name);
    }

    /** accounts-put uid pkg < one JSON object per line. Android takes an account only from the app that owns its type. */
    static String accounts(int uid, String pkg) throws Exception {
        List<JSONObject> l = new ArrayList<>();
        try (BufferedReader r = new BufferedReader(new InputStreamReader(System.in, StandardCharsets.UTF_8))) {
            for (String s; (s = r.readLine()) != null; ) if (!s.trim().isEmpty()) l.add(new JSONObject(s));
        }
        become(uid);
        IBinder b = (IBinder) Class.forName("android.os.ServiceManager").getMethod("getService", String.class).invoke(null, "account");
        Object am = Class.forName("android.accounts.IAccountManager$Stub").getMethod("asInterface", IBinder.class).invoke(null, b);
        Method add = find(am, "addAccountExplicitly", 3);
        int done = 0, bad = 0; String why = "";
        for (JSONObject o : l) {
            try {
                Account a = new Account(o.getString("name"), o.getString("type"));
                String pw = o.isNull("password") ? null : o.getString("password");
                JSONObject ex = o.optJSONObject("extras"), tk = o.optJSONObject("tokens"), vi = o.optJSONObject("visibility");
                Bundle bu = new Bundle();
                if (ex != null) for (Iterator<String> i = ex.keys(); i.hasNext(); ) { String k = i.next(); if (!ex.isNull(k)) bu.putString(k, ex.getString(k)); }
                boolean fresh = false;
                for (int n = 0; ; n++) {   // right after an install Android takes a moment to learn that the app has accounts
                    try {
                        fresh = (Boolean) (add.getParameterTypes().length == 3 ? add.invoke(am, a, pw, bu) : add.invoke(am, a, pw, bu, pkg));
                        break;
                    } catch (java.lang.reflect.InvocationTargetException e) {
                        if (!(e.getCause() instanceof SecurityException) || n >= 20) throw e;
                        Thread.sleep(500);
                    }
                }
                if (!fresh) {   // already there: bring it to what the backup says
                    find(am, "setPassword", 2).invoke(am, a, pw);
                    for (String k : bu.keySet()) find(am, "setUserData", 3).invoke(am, a, k, bu.getString(k));
                }
                if (tk != null) for (Iterator<String> i = tk.keys(); i.hasNext(); ) { String k = i.next(); if (!tk.isNull(k)) find(am, "setAuthToken", 3).invoke(am, a, k, tk.getString(k)); }
                if (vi != null) for (Iterator<String> i = vi.keys(); i.hasNext(); ) { String k = i.next();
                    try { find(am, "setAccountVisibility", 3).invoke(am, a, k, vi.getInt(k)); } catch (Throwable ignore) { } }
                done++;
            } catch (Throwable e) { bad++; Throwable r = e; while (r.getCause() != null && r.getCause() != r) r = r.getCause(); why = r.getClass().getSimpleName(); }
        }
        return "{\"ok\":" + (bad == 0) + ",\"done\":" + done + ",\"failed\":" + bad + ",\"why\":\"" + why + "\"}";
    }
}
