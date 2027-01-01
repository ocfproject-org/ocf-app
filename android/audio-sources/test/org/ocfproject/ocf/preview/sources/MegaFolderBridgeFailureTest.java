// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview.sources;

import org.junit.Test;
import static org.junit.Assert.assertEquals;
import nz.mega.sdk.MegaError;
import org.ocfproject.ocf.preview.sources.MegaFolderBridge.Failure;

/** Synthetic only. Compile with the admitted pinned SDK and JUnit 4. */
public final class MegaFolderBridgeFailureTest {
    @Test public void quotaCodesRemainDistinct() {
        assertEquals(Failure.QUOTA, MegaFolderBridge.transferFailure(MegaError.API_EOVERQUOTA));
        assertEquals(Failure.QUOTA, MegaFolderBridge.transferFailure(MegaError.API_EGOINGOVERQUOTA));
    }

    @Test public void removedExpiredAndDeniedNodesAreRevoked() {
        for (int code : new int[] {MegaError.API_EACCESS, MegaError.API_ENOENT, MegaError.API_EEXPIRED}) {
            assertEquals(Failure.REVOKED, MegaFolderBridge.transferFailure(code));
        }
    }

    @Test public void retryConditionsHaveSafeVocabulary() {
        assertEquals(Failure.OFFLINE, MegaFolderBridge.transferFailure(MegaError.API_EAGAIN));
        assertEquals(Failure.OFFLINE, MegaFolderBridge.transferFailure(MegaError.API_ERATELIMIT));
    }

    @Test public void localIntegrityFailureIsNotMisreportedAsLowSpace() {
        assertEquals(Failure.TRANSFER, MegaFolderBridge.transferFailure(MegaError.API_EWRITE));
        assertEquals(Failure.TRANSFER, MegaFolderBridge.transferFailure(123456));
        // API_OK plus local length/rename failure also remains a transfer error.
        assertEquals(Failure.TRANSFER, MegaFolderBridge.transferFailure(MegaError.API_OK));
    }

    @Test public void terminalCallbackPreservesTemporaryQuotaOrAccess() {
        for (Failure reason : new Failure[] {Failure.QUOTA, Failure.REVOKED}) {
            assertEquals(reason, MegaFolderBridge.terminalFailure(false, MegaError.API_EINCOMPLETE, reason));
        }
        assertEquals(Failure.REVOKED,
            MegaFolderBridge.terminalFailure(false, MegaError.API_EACCESS, Failure.OFFLINE));
        assertEquals(Failure.TRANSFER,
            MegaFolderBridge.terminalFailure(false, MegaError.API_EINCOMPLETE, null));
    }

    @Test public void explicitCancelOrCloseWinsOverProviderError() {
        assertEquals(Failure.CANCELLED,
            MegaFolderBridge.terminalFailure(true, MegaError.API_EOVERQUOTA, Failure.QUOTA));
    }
}
