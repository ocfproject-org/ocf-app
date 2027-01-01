// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview.sources;

import org.junit.Test;
import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertNotEquals;
import static org.junit.Assert.fail;

/** Synthetic identity contract; no SDK initialization or provider requests. */
public final class MegaFolderBridgeIdentityTest {
    @Test public void persistedIdentityResolvesWithoutConnectionLocalState() {
        String persisted = MegaFolderBridge.itemId(0x1234L, 0xabcdL);
        assertEquals(persisted, MegaFolderBridge.itemId(0x1234L, 0xabcdL));
        assertEquals(0xabcdL, MegaFolderBridge.itemHandle(0x1234L, persisted));
        // Nested parents and files use the same identity contract.
        assertEquals(0x5678L, MegaFolderBridge.itemHandle(0x1234L,
            MegaFolderBridge.itemId(0x1234L, 0x5678L)));
        assertNotEquals(persisted, MegaFolderBridge.itemId(0x4321L, 0xabcdL));
    }

    @Test public void unsignedHandlesRoundTrip() {
        assertEquals(-2L, MegaFolderBridge.itemHandle(-1L,
            MegaFolderBridge.itemId(-1L, -2L)));
    }

    @Test public void otherSharesLegacyRandomIdsAndMalformedIdsAreRejected() {
        for (String id : new String[] {null, "", "synthetic-old-random-id",
                "4321:abcd", "1234:0abcd", "01234:abcd", "1234:ABCD",
                "1234:abcd:1", "1234:10000000000000000"}) {
            try {
                MegaFolderBridge.itemHandle(0x1234L, id);
                fail("Invalid identity accepted");
            } catch (MegaFolderBridge.BridgeFailure failure) {
                assertEquals(MegaFolderBridge.Failure.INVALID_INPUT, failure.failure);
            }
        }
    }
}
