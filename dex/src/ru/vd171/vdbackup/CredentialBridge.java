// SPDX-License-Identifier: AGPL-3.0-or-later
package ru.vd171.vdbackup;

import java.io.BufferedReader;
import java.io.File;
import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.StandardOpenOption;
import java.security.KeyFactory;
import java.security.KeyPair;
import java.security.KeyPairGenerator;
import java.security.spec.MGF1ParameterSpec;
import java.security.spec.PKCS8EncodedKeySpec;
import java.util.Base64;
import java.util.UUID;
import javax.crypto.Cipher;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.OAEPParameterSpec;
import javax.crypto.spec.PSource;
import javax.crypto.spec.SecretKeySpec;

// The manager's exec API accepts a command string, with no separate stdin.
// Exchange a one-use public key so even a recorded command cannot reveal
// passphrases. Only the shell can read the private key or receive plaintext.
public final class CredentialBridge {
    private static final long TTL_MS = 120_000;

    private static boolean expired(File file) {
        long age = System.currentTimeMillis() - file.lastModified();
        return age < 0 || age > TTL_MS;
    }

    private static void issue(File dir) throws Exception {
        File[] old = dir.listFiles();
        if (old == null) throw new IllegalStateException();
        for (File file : old) {
            if (file.getName().startsWith("request-") && expired(file)) file.delete();
        }
        KeyPairGenerator generator = KeyPairGenerator.getInstance("RSA");
        generator.initialize(2048);
        KeyPair pair = generator.generateKeyPair();
        String id = UUID.randomUUID().toString();
        Files.write(new File(dir, "request-" + id).toPath(), pair.getPrivate().getEncoded(),
                StandardOpenOption.CREATE_NEW, StandardOpenOption.WRITE);
        String key = Base64.getEncoder().encodeToString(pair.getPublic().getEncoded());
        System.out.println("{\"ok\":true,\"id\":\"" + id + "\",\"key\":\"" + key + "\"}");
    }

    private static void open(File dir, String verb) throws Exception {
        String request = new BufferedReader(new InputStreamReader(System.in, StandardCharsets.US_ASCII)).readLine();
        String[] fields = request.split(":", -1);
        if (fields.length != 4 || !fields[0].matches("[a-f0-9-]{36}")) throw new IllegalArgumentException();
        File path = new File(dir, "request-" + fields[0]);
        byte[] key = Files.readAllBytes(path.toPath());
        boolean stale = expired(path);
        // Only one concurrent consumer can unlink this key. Consume it even
        // on authentication failure, before attempting any decryption.
        if (!path.delete() || stale) throw new IllegalStateException();
        Base64.Decoder decoder = Base64.getDecoder();
        Cipher rsa = Cipher.getInstance("RSA/ECB/OAEPWithSHA-256AndMGF1Padding");
        rsa.init(Cipher.DECRYPT_MODE, KeyFactory.getInstance("RSA").generatePrivate(new PKCS8EncodedKeySpec(key)),
                new OAEPParameterSpec("SHA-256", "MGF1", MGF1ParameterSpec.SHA256, PSource.PSpecified.DEFAULT));
        byte[] aes = rsa.doFinal(decoder.decode(fields[1]));
        Cipher gcm = Cipher.getInstance("AES/GCM/NoPadding");
        gcm.init(Cipher.DECRYPT_MODE, new SecretKeySpec(aes, "AES"), new GCMParameterSpec(128, decoder.decode(fields[2])));
        gcm.updateAAD(verb.getBytes(StandardCharsets.UTF_8));
        byte[] json = gcm.doFinal(decoder.decode(fields[3]));
        System.out.println(Base64.getEncoder().encodeToString(json));
    }

    public static void main(String[] args) {
        try {
            File dir = new File(args[0]);
            if ("issue".equals(args[1])) issue(dir);
            else open(dir, args[1]);
        } catch (Exception ignored) {
            System.exit(1);
        }
    }
}
