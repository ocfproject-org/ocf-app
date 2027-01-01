// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview;

import android.test.InstrumentationTestCase;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.lang.reflect.InvocationTargetException;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;

/** Synthetic instrumented checks; requires independently configured private runner. */
@SuppressWarnings("deprecation")
public final class SourcePrivateStoreTest extends InstrumentationTestCase {
    private Object store;
    private Class<?> type;

    @Override protected void setUp() throws Exception {
        super.setUp();
        // Reflection keeps ordinary builds independent of githubPreview classes.
        // These tests must be selected only for the private Preview candidate.
        type = Class.forName("org.ocfproject.ocf.preview.SourcePrivateStore");
        store = type.getConstructor(android.content.Context.class)
            .newInstance(getInstrumentation().getTargetContext());
    }

    private String id() throws Exception {
        return (String) type.getMethod("newId").invoke(store);
    }

    private File record(String id) {
        return new File(new File(getInstrumentation().getTargetContext().getNoBackupFilesDir(),
            "audio-source-private"), id);
    }

    private byte[] readFile(File file) throws Exception {
        try (FileInputStream input = new FileInputStream(file)) {
            byte[] result = new byte[(int) file.length()];
            int offset = 0;
            while (offset < result.length) {
                int count = input.read(result, offset, result.length - offset);
                if (count < 0) throw new AssertionError("Incomplete synthetic record");
                offset += count;
            }
            return result;
        }
    }

    public void testEncryptedRoundTripOverwriteAndRemove() throws Exception {
        String id = id();
        byte[] payload = "synthetic-private-access-and-index".getBytes(StandardCharsets.UTF_8);
        try {
            type.getMethod("write", String.class, byte[].class).invoke(store, id, payload);
            assertTrue(Arrays.equals(payload,
                (byte[]) type.getMethod("read", String.class).invoke(store, id)));
            byte[] first = readFile(record(id));
            assertFalse(new String(first, StandardCharsets.ISO_8859_1)
                .contains("synthetic-private-access-and-index"));
            type.getMethod("write", String.class, byte[].class).invoke(store, id, payload);
            assertFalse(Arrays.equals(first, readFile(record(id))));
        } finally {
            type.getMethod("remove", String.class).invoke(store, id);
        }
        assertNull(type.getMethod("read", String.class).invoke(store, id));
        assertFalse(record(id).exists());
    }

    public void testRecordCannotBeSubstitutedUnderAnotherIdentifier() throws Exception {
        String first = id();
        String second = id();
        try {
            type.getMethod("write", String.class, byte[].class).invoke(store, first,
                "synthetic-record".getBytes(StandardCharsets.UTF_8));
            try (FileOutputStream output = new FileOutputStream(record(second))) {
                output.write(readFile(record(first)));
            }
            try {
                type.getMethod("read", String.class).invoke(store, second);
                fail("Substituted record must be rejected");
            } catch (InvocationTargetException expected) {
                assertEquals("Private storage unavailable", expected.getCause().getMessage());
                assertNull(expected.getCause().getCause());
            }
        } finally {
            type.getMethod("remove", String.class).invoke(store, first);
            type.getMethod("remove", String.class).invoke(store, second);
        }
    }

    public void testPathTraversalRejected() throws Exception {
        try {
            type.getMethod("read", String.class).invoke(store, "../synthetic");
            fail("Invalid identifier must be rejected");
        } catch (InvocationTargetException expected) {
            assertEquals("Invalid private record identifier", expected.getCause().getMessage());
        }
    }
}
