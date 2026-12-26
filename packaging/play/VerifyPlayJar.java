// SPDX-License-Identifier: Apache-2.0
// JAR signing verifier for every ordinary AAB payload entry, not APK signing.
import java.io.InputStream;
import java.nio.file.Path;
import java.security.CodeSigner;
import java.security.MessageDigest;
import java.util.HexFormat;
import java.util.Locale;
import java.util.jar.JarEntry;
import java.util.jar.JarFile;

class VerifyPlayJar {
    public static void main(String[] args) throws Exception {
        if (args.length != 2 || !args[1].matches("[a-f0-9]{64}"))
            throw new IllegalArgumentException("Expected exact AAB and public upload certificate SHA-256");
        int payloads = 0;
        try (JarFile jar = new JarFile(Path.of(args[0]).toFile(), true)) {
            var entries = jar.entries();
            byte[] buffer = new byte[65536];
            while (entries.hasMoreElements()) {
                JarEntry entry = entries.nextElement();
                if (entry.isDirectory()) continue;
                String name = entry.getName().toUpperCase(Locale.ROOT);
                if (name.equals("META-INF/MANIFEST.MF") ||
                    name.matches("META-INF/[^/]+\\.(SF|RSA|DSA|EC)")) continue;
                try (InputStream stream = jar.getInputStream(entry)) {
                    while (stream.read(buffer) != -1) { /* triggers JAR signature verification */ }
                }
                CodeSigner[] signers = entry.getCodeSigners();
                if (signers == null || signers.length != 1 ||
                    signers[0].getSignerCertPath().getCertificates().isEmpty())
                    throw new SecurityException("Unsigned or multiply signed AAB payload");
                byte[] certificate = signers[0].getSignerCertPath().getCertificates().get(0).getEncoded();
                String digest = HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(certificate));
                if (!digest.equals(args[1])) throw new SecurityException("Wrong historical Play upload signer");
                payloads++;
            }
        }
        if (payloads == 0) throw new SecurityException("No signed AAB payloads");
        System.out.println("Exactly the expected certificate signs every AAB payload entry.");
    }
}
