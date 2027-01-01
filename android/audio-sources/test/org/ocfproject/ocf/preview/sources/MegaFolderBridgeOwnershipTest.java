// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview.sources;

import java.io.File;
import java.lang.reflect.Field;
import java.util.Map;
import org.junit.Rule;
import org.junit.Test;
import org.junit.rules.TemporaryFolder;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

/** Ownership-unit tests only, not SDK callback or channel integration evidence. */
public final class MegaFolderBridgeOwnershipTest {
    @Rule public TemporaryFolder temporary = new TemporaryFolder();

    // Seed the exact state after a successful native completion, without SDK IO.
    @SuppressWarnings("unchecked")
    private void completed(MegaFolderBridge bridge, File file) throws Exception {
        Field field = MegaFolderBridge.class.getDeclaredField("unclaimed");
        field.setAccessible(true);
        ((Map<File, File>) field.get(bridge)).put(file, file.getParentFile());
    }

    @Test public void unclaimedCompletionAndStagingAreDisposedIdempotently() throws Exception {
        File directory = temporary.newFolder();
        File file = new File(directory, "selected.audio");
        assertTrue(file.createNewFile());
        MegaFolderBridge bridge = new MegaFolderBridge(null, temporary.getRoot());
        completed(bridge, file);
        bridge.cancel();
        bridge.disposeUnclaimed(file);
        bridge.disposeUnclaimed(file);
        assertFalse(file.exists());
        assertFalse(directory.exists());
    }

    @Test public void handoffPreservesOwnedPlaybackFile() throws Exception {
        File directory = temporary.newFolder();
        File file = new File(directory, "selected.audio");
        assertTrue(file.createNewFile());
        MegaFolderBridge bridge = new MegaFolderBridge(null, temporary.getRoot());
        completed(bridge, file);
        bridge.claim(file);
        bridge.cancel();
        bridge.disposeUnclaimed(file);
        assertTrue(file.exists());
        assertTrue(directory.exists());
    }

    @Test public void arbitraryCallerFileIsNeverDeleted() throws Exception {
        File unrelated = temporary.newFile();
        MegaFolderBridge bridge = new MegaFolderBridge(null, temporary.getRoot());
        bridge.disposeUnclaimed(unrelated);
        assertTrue(unrelated.exists());
    }

    @Test public void disposalRemainsAvailableAfterClosedState() throws Exception {
        File directory = temporary.newFolder();
        File file = new File(directory, "selected.audio");
        assertTrue(file.createNewFile());
        MegaFolderBridge bridge = new MegaFolderBridge(null, temporary.getRoot());
        completed(bridge, file);
        Field closed = MegaFolderBridge.class.getDeclaredField("closed");
        closed.setAccessible(true);
        closed.setBoolean(bridge, true);
        bridge.disposeUnclaimed(file);
        assertFalse(directory.exists());
    }
}
