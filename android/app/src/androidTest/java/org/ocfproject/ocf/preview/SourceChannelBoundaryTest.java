// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview;

import android.test.InstrumentationTestCase;
import java.lang.reflect.Method;
import java.util.concurrent.CompletionException;

/** Synthetic private-only boundary checks, not SDK callback or device-flow proof. */
@SuppressWarnings("deprecation")
public final class SourceChannelBoundaryTest extends InstrumentationTestCase {
    private Method safeCode;
    private Class<?> failure;

    @Override protected void setUp() throws Exception {
        super.setUp();
        // Ordinary distributions do not include this class. Select this suite
        // only with the independently configured private instrumentation runner.
        Class<?> channel = Class.forName("org.ocfproject.ocf.preview.sources.SourceChannel");
        failure = Class.forName("org.ocfproject.ocf.preview.sources.SourceChannel$Failure");
        safeCode = channel.getDeclaredMethod("safeCode", Throwable.class);
        safeCode.setAccessible(true);
    }

    public void testClosedVocabularySurvivesAsyncWrapping() throws Exception {
        for (String code : new String[] {"INVALID_INPUT", "ACCESS", "REVOKED", "QUOTA",
                "OFFLINE", "LOW_SPACE", "CANCELLED", "BUSY", "CLOSED", "CHANGED", "TRANSFER"}) {
            Throwable error = (Throwable) failure.getConstructor(String.class).newInstance(code);
            assertEquals(code, safeCode.invoke(null, error));
            assertEquals(code, safeCode.invoke(null, new CompletionException(error)));
            assertEquals("Private source operation failed", error.getMessage());
            assertNull(error.getCause());
        }
    }

    public void testUnknownCodesAndPlatformMessagesAreNotPropagated() throws Exception {
        Throwable unknown = (Throwable) failure.getConstructor(String.class)
            .newInstance("synthetic-private-code");
        assertEquals("UNAVAILABLE", safeCode.invoke(null, unknown));
        assertEquals("UNAVAILABLE", safeCode.invoke(null,
            new IllegalStateException("synthetic-private-message")));
        assertEquals("UNAVAILABLE", safeCode.invoke(null,
            new CompletionException(new IllegalStateException("synthetic-private-message"))));
    }
}
