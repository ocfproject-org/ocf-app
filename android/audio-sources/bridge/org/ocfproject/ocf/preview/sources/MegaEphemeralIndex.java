// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview.sources;

import java.io.File;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.LinkOption;
import java.nio.file.Path;

/** One SDK-only, no-backup index directory beneath an owned random session.
 * In SDK v10.24.0 null basePath selects current_path(), which is not writable
 * in an Android app. The native children methods return zero with no DB table.
 * The index never becomes a saved source, recipe, transfer, or backup asset.
 */
final class MegaEphemeralIndex {
    static final String DIRECTORY="sdk-index";
    private MegaEphemeralIndex() {}
    static File create(File session) throws IOException {
        if (!Files.isDirectory(session.toPath(),LinkOption.NOFOLLOW_LINKS) ||
            !session.getCanonicalFile().equals(session.getAbsoluteFile())) {
            throw new IOException("Private index unavailable");
        }
        File index=new File(session,DIRECTORY);
        Files.createDirectory(index.toPath());
        return index;
    }
    /** Delete only direct regular files in our exact SDK-only directory. The
     * caller owns the session lock and has destroyed the SDK instance (or
     * acquired the exclusive crash-recovery lock). Never follow symlinks.
     */
    static void remove(File index) throws IOException {
        Path path=index.toPath();
        if (!index.getName().equals(DIRECTORY)) throw new IOException("Private index unavailable");
        if (!Files.exists(path,LinkOption.NOFOLLOW_LINKS)) return;
        if (!Files.isDirectory(path,LinkOption.NOFOLLOW_LINKS) ||
            !index.getCanonicalFile().equals(index.getAbsoluteFile())) {
            throw new IOException("Private index unavailable");
        }
        File[] files=index.listFiles();
        if(files==null) throw new IOException("Private index unavailable");
        for(File file:files) {
            if(!Files.isRegularFile(file.toPath(),LinkOption.NOFOLLOW_LINKS)) {
                throw new IOException("Private index unavailable");
            }
        }
        for(File file:files) Files.deleteIfExists(file.toPath());
        Files.deleteIfExists(path);
    }
}
