// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview;

import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.security.MessageDigest;
import java.util.Arrays;
import java.util.HexFormat;
import java.util.Random;
import kotlin.Unit;
import kotlin.jvm.functions.Function0;

/** Run against the actual Android Kotlin classes on a JVM; no provider simulated as real. */
public final class BackupDocumentTransferCheck {
    interface Checked { void run() throws IOException; }

    private static void require(boolean rule) {
        if (!rule) throw new AssertionError("Backup transfer check failed");
    }

    private static void rejects(Checked test) throws IOException {
        try {
            test.run();
            throw new AssertionError("Bad stream was accepted");
        } catch (IOException expected) {
            // A bad transfer cannot return a verified receipt.
        }
    }

    public static void main(String[] args) throws Exception {
        var transfer = BackupDocumentTransfer.INSTANCE;
        byte[] source = new byte[65537];
        new Random(42).nextBytes(source);
        Function0<Unit> active = () -> Unit.INSTANCE;
        var out = new ByteArrayOutputStream();
        var expected = transfer.transfer(new ByteArrayInputStream(source), out, source.length, active);
        require(expected.getBytes() == source.length);
        require(Arrays.equals(source, out.toByteArray()));
        String sha = HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(source));
        require(sha.equals(expected.getSha256()));
        require(expected.equals(transfer.transfer(new ByteArrayInputStream(out.toByteArray()), null, source.length, active)));

        byte[] altered = source.clone();
        altered[400] ^= 1;
        require(!expected.equals(transfer.transfer(new ByteArrayInputStream(altered), null, source.length, active)));
        byte[] truncated = Arrays.copyOf(source, source.length - 1);
        require(!expected.equals(transfer.transfer(new ByteArrayInputStream(truncated), null, source.length, active)));
        rejects(() -> transfer.transfer(new ByteArrayInputStream(new byte[12]), null, source.length, active));
        var capped = new ByteArrayOutputStream();
        rejects(() -> transfer.transfer(new ByteArrayInputStream(source), capped, 65536, active));
        require(capped.size() == 65536);
        rejects(() -> transfer.transfer(new InputStream() {
            public int read() { return 0; }
            public int read(byte[] b) { return 0; }
        }, null, source.length, active));
        rejects(() -> transfer.transfer(new InputStream() {
            public int read() throws IOException { throw new IOException("Provider disconnected"); }
            public int read(byte[] b) throws IOException { return read(); }
        }, null, source.length, active));
        final class Cancelled extends RuntimeException {}
        int[] checks = {0};
        var cancelled = new ByteArrayOutputStream();
        try {
            transfer.transfer(new ByteArrayInputStream(source), cancelled, source.length, () -> {
                if (++checks[0] == 4) throw new Cancelled();
                return Unit.INSTANCE;
            });
            throw new AssertionError("Cancelled transfer returned success");
        } catch (Cancelled expectedCancel) {
            require(cancelled.size() == 65536);
        }
        long large = 3L * 1024 * 1024 * 1024;
        transfer.checkIntakeSpace(null, 0, true);
        transfer.checkIntakeSpace(0L, 0, true);
        transfer.checkIntakeSpace(large, 2 * large, true);
        rejects(() -> transfer.checkIntakeSpace(large, 2 * large - 1, true));
        transfer.checkIntakeSpace(large, large, false);
        rejects(() -> transfer.checkIntakeSpace(large, large - 1, false));
        long gb = 1024L * 1024 * 1024;
        long reserve = 8L * 1024 * 1024;
        rejects(() -> transfer.streamStagingBudget(5 * gb, gb, false));
        require(transfer.streamStagingBudget(5 * gb, 5 * gb, false) == 5 * gb - reserve);
        // Unknown provider size is still bounded by private staging headroom.
        require(transfer.streamStagingBudget(null, gb, false) == gb - reserve);
        require(transfer.streamStagingBudget(0L, gb, false) == gb - reserve);
        require(transfer.streamStagingBudget(null, 100 * gb, false) == BackupDocumentTransfer.MaxBytes);
        rejects(() -> transfer.streamStagingBudget(null, reserve, false));
        long selectedBudget = transfer.streamStagingBudget(5 * gb, gb, true);
        require(selectedBudget == (gb - reserve) / 2);
        require(transfer.streamStagingBudget(null, gb, true) == selectedBudget);
        rejects(() -> transfer.streamStagingBudget(5 * gb, reserve, true));
        System.out.println("Android Kotlin backup transfer: copy, readback, tampering, truncation, limits, stalled/failing input, cancellation, and storage bounds passed");
    }
}
