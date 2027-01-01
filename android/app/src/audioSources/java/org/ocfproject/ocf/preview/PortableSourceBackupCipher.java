// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview;

import java.nio.ByteBuffer;
import java.security.GeneralSecurityException;
import java.security.SecureRandom;
import java.util.Arrays;
import javax.crypto.Cipher;
import javax.crypto.SecretKeyFactory;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.PBEKeySpec;
import javax.crypto.spec.SecretKeySpec;

/** Versioned portable password-encrypted bookmark envelope, private Preview only.
 * No provider input is logged or written to disk here. The Android Keystore
 * aggregate stays separate; the user's password is required on another device.
 */
public final class PortableSourceBackupCipher {
    private static final byte[] MAGIC = {'O','C','F','S','R','C','0','1'};
    private static final int SALT_BYTES=16, IV_BYTES=12, TAG_BYTES=16;
    private static final int HEADER_BYTES=MAGIC.length+SALT_BYTES+IV_BYTES;
    private static final int MAX_PAYLOAD=4*1024*1024;
    private static final int ITERATIONS=600000;
    private static final SecureRandom RANDOM=new SecureRandom();
    private PortableSourceBackupCipher() {}
    private static void validPassword(char[] password) throws GeneralSecurityException {
        if (password==null || password.length<12 || password.length>256)
            throw new GeneralSecurityException("Invalid backup password");
    }
    private static byte[] derive(char[] password, byte[] salt) throws GeneralSecurityException {
        PBEKeySpec spec=new PBEKeySpec(password,salt,ITERATIONS,256);
        try { return SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).getEncoded(); }
        finally { spec.clearPassword(); }
    }
    public static byte[] seal(byte[] plaintext, char[] password) throws GeneralSecurityException {
        validPassword(password);
        if (plaintext==null || plaintext.length==0 || plaintext.length>MAX_PAYLOAD)
            throw new GeneralSecurityException("Invalid backup payload");
        byte[] salt=new byte[SALT_BYTES], iv=new byte[IV_BYTES];
        RANDOM.nextBytes(salt); RANDOM.nextBytes(iv);
        byte[] header=ByteBuffer.allocate(HEADER_BYTES).put(MAGIC).put(salt).put(iv).array();
        byte[] secret=derive(password,salt);
        try {
            Cipher cipher=Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.ENCRYPT_MODE,new SecretKeySpec(secret,"AES"),new GCMParameterSpec(128,iv));
            cipher.updateAAD(header);
            byte[] ciphertext=cipher.doFinal(plaintext);
            return ByteBuffer.allocate(header.length+ciphertext.length).put(header).put(ciphertext).array();
        } finally { Arrays.fill(secret,(byte)0); }
    }
    public static byte[] open(byte[] envelope, char[] password) throws GeneralSecurityException {
        validPassword(password);
        if (envelope==null || envelope.length<=HEADER_BYTES+TAG_BYTES ||
            envelope.length>HEADER_BYTES+TAG_BYTES+MAX_PAYLOAD ||
            !Arrays.equals(MAGIC,Arrays.copyOf(envelope,MAGIC.length)))
            throw new GeneralSecurityException("Invalid backup envelope");
        byte[] salt=Arrays.copyOfRange(envelope,MAGIC.length,MAGIC.length+SALT_BYTES);
        byte[] iv=Arrays.copyOfRange(envelope,MAGIC.length+SALT_BYTES,HEADER_BYTES);
        byte[] secret=derive(password,salt);
        try {
            Cipher cipher=Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.DECRYPT_MODE,new SecretKeySpec(secret,"AES"),new GCMParameterSpec(128,iv));
            cipher.updateAAD(envelope,0,HEADER_BYTES);
            return cipher.doFinal(envelope,HEADER_BYTES,envelope.length-HEADER_BYTES);
        } finally { Arrays.fill(secret,(byte)0); }
    }
}
