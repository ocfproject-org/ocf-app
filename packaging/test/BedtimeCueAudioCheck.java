// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview;

import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;
import kotlin.Unit;

public final class BedtimeCueAudioCheck {
    private static void require(boolean value) { if (!value) throw new AssertionError(); }

    private static byte[] fixture(int frames, short sample) {
        var b = ByteBuffer.allocate(44 + frames * 2).order(ByteOrder.LITTLE_ENDIAN);
        b.put("RIFF".getBytes(StandardCharsets.US_ASCII)).putInt(36 + frames * 2);
        b.put("WAVEfmt ".getBytes(StandardCharsets.US_ASCII)).putInt(16);
        b.putShort((short)1).putShort((short)1).putInt(8000).putInt(16000);
        b.putShort((short)2).putShort((short)16).put("data".getBytes(StandardCharsets.US_ASCII)).putInt(frames * 2);
        while (b.hasRemaining()) b.putShort(sample);
        return b.array();
    }

    private static byte[] prepare(byte[] samples) throws IOException {
        return BedtimeCueAudio.INSTANCE.prepare(new ByteArrayInputStream(samples), () -> Unit.INSTANCE);
    }

    private static void rejects(byte[] bytes) {
        try {
            prepare(bytes);
            throw new AssertionError("Invalid cue accepted");
        } catch (IOException expected) {
            // No usable output.
        }
    }

    public static void main(String[] args) throws Exception {
        var loud = fixture(4000, Short.MIN_VALUE);
        var safe = ByteBuffer.wrap(prepare(loud)).order(ByteOrder.LITTLE_ENDIAN);
        require(safe.capacity() == loud.length);
        require(safe.getShort(44) == 0 && safe.getShort(safe.capacity() - 2) == 0);
        require(safe.getShort(44 + 2000) == -8192);
        var quiet = ByteBuffer.wrap(prepare(fixture(4000, (short)200))).order(ByteOrder.LITTLE_ENDIAN);
        require(quiet.getShort(44 + 2000) == 200);
        rejects(fixture(64001, (short)100));
        rejects(fixture(399, (short)100));
        rejects(fixture(4000, (short)0));
        rejects(new byte[2 * 1024 * 1024 + 1]);
        var dishonest = fixture(4000, (short)100);
        dishonest[40] = (byte)0xff;
        dishonest[41] = (byte)0xff;
        rejects(dishonest);
        var plan = OcfReminderPlan.INSTANCE;
        var custom = "clip-0123456789abcdef01234567";
        require(plan.acceptsTone("bedtime", custom));
        require(plan.acceptsTone("bedtime", "soft-bell"));
        require(!plan.acceptsTone("bedtime", "device"));
        require(!plan.acceptsTone("reality", custom));
        require(!plan.acceptsTone("dream", custom));
        require(!plan.acceptsTone("bedtime", "../active.wav"));
        System.out.println("Custom cue PCM: bounded input, no amplification, peak and fades, invalid/silent audio rejected");
    }
}
