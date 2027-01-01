// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview.sources;

import java.io.File;
import java.net.URI;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.function.Consumer;

import nz.mega.sdk.MegaApiJava;
import nz.mega.sdk.MegaCancelToken;
import nz.mega.sdk.MegaError;
import nz.mega.sdk.MegaNode;
import nz.mega.sdk.MegaRequest;
import nz.mega.sdk.MegaRequestListenerInterface;
import nz.mega.sdk.MegaTransfer;
import nz.mega.sdk.MegaTransferListenerInterface;

/**
 * Held private-candidate bridge source; NOT registered or compiled by ordinary
 * builds. Requires the pinned SDK's generated Java/JNI artifact and independent
 * compilation against its complete listener interfaces before admission.
 *
 * One dedicated, no-account API instance per reviewed share. The platform owner
 * must supply an admitted pinned SDK, API28+ gate, app-owned no-backup directory,
 * disabled diagnostic logging, and an ephemeral private SDK node-index basePath. Do not share
 * an authenticated/account API instance with this bridge.
 */
public final class MegaFolderBridge {
    public enum Failure { INVALID_INPUT, ACCESS, REVOKED, QUOTA, OFFLINE, UNAVAILABLE, BUSY, LOW_SPACE, CANCELLED, TRANSFER }

    /** Closed vocabulary only; SDK messages and request values never cross it. */
    static Failure transferFailure(int code) {
        switch (code) {
            case MegaError.API_EOVERQUOTA:
            case MegaError.API_EGOINGOVERQUOTA:
                return Failure.QUOTA;
            case MegaError.API_EACCESS:
            case MegaError.API_ENOENT:
            case MegaError.API_EEXPIRED:
                return Failure.REVOKED;
            case MegaError.API_EAGAIN:
            case MegaError.API_ERATELIMIT:
                return Failure.OFFLINE;
            default:
                // EWRITE also includes integrity failures: never guess low space.
                return Failure.TRANSFER;
        }
    }

    static Failure terminalFailure(boolean stopped, int code, Failure temporary) {
        if (stopped) return Failure.CANCELLED;
        // Cancellation requested after a significant temporary error can end as
        // EINCOMPLETE. Preserve the reason rather than expose an SDK message.
        if (code == MegaError.API_EINCOMPLETE && temporary != null) return temporary;
        return transferFailure(code);
    }

    public static final class BridgeFailure extends RuntimeException {
        public final Failure failure;
        BridgeFailure(Failure failure) {
            super(failure.name());
            this.failure = failure;
        }
    }

    public static final class Item {
        public final String id;
        public final String revision;
        public final String name;
        public final boolean folder;
        public final long bytes;
        Item(String id, MegaNode node) {
            this.id = id;
            this.revision = revisionOf(node);
            this.name = node.getName();
            this.folder = node.isFolder();
            this.bytes = node.getSize();
        }
        @Override public String toString() { return "Item(<redacted>)"; }
    }

    private final MegaApiJava api;
    private final File privateDirectory;
    private final Map<File, File> unclaimed = new HashMap<>();
    private MegaNode root;
    private MegaCancelToken token;
    private CompletableFuture<File> active;
    private CompletableFuture<Void> requestInFlight;
    private CompletableFuture<Void> closing;
    private boolean closed;
    private boolean opening;
    private boolean cancelled;

    private final Runnable releaseApi;
    public MegaFolderBridge(MegaApiJava dedicatedFolderApi, File privateDirectory) {
        this(dedicatedFolderApi,privateDirectory,()->{});
    }
    public MegaFolderBridge(MegaApiJava dedicatedFolderApi, File privateDirectory,Runnable releaseApi) {
        this.api = dedicatedFolderApi;
        this.privateDirectory = privateDirectory;
        this.releaseApi=releaseApi;
    }

    private static String revisionOf(MegaNode node) {
        // Internal/private only; never store these values in recipes or logs.
        return node.getModificationTime() + ":" + node.getSize() + ":" + node.getFingerprint();
    }

    // Share-scoped SDK handles are durable across connections. These identities
    // belong only in the protected bookmark/index store, never local recipes.
    static String itemId(long rootHandle, long handle) {
        return Long.toHexString(rootHandle) + ":" + Long.toHexString(handle);
    }

    static long itemHandle(long rootHandle, String id) {
        if (id == null || !id.matches("[0-9a-f]{1,16}:[0-9a-f]{1,16}")) {
            throw new BridgeFailure(Failure.INVALID_INPUT);
        }
        try {
            String[] parts = id.split(":");
            long handle = Long.parseUnsignedLong(parts[1], 16);
            if (!itemId(rootHandle, handle).equals(id)) {
                throw new BridgeFailure(Failure.INVALID_INPUT);
            }
            return handle;
        } catch (NumberFormatException ignored) {
            throw new BridgeFailure(Failure.INVALID_INPUT);
        }
    }

    private static boolean isFolderLink(String value) {
        try {
            URI uri = new URI(value);
            return "https".equalsIgnoreCase(uri.getScheme()) &&
                "mega.nz".equalsIgnoreCase(uri.getRawAuthority()) &&
                uri.getRawQuery() == null &&
                uri.getRawPath().matches("/folder/[A-Za-z0-9_-]{8}") &&
                uri.getRawFragment() != null &&
                uri.getRawFragment().matches("[A-Za-z0-9_-]{22}");
        } catch (Exception ignored) {
            return false;
        }
    }

    private abstract static class Request implements MegaRequestListenerInterface {
        @Override public void onRequestStart(MegaApiJava api, MegaRequest request) {}
        @Override public void onRequestUpdate(MegaApiJava api, MegaRequest request) {}
        @Override public void onRequestTemporaryError(MegaApiJava api, MegaRequest request, MegaError error) {}
    }

    /** Explicit confirmation only. Password decoding is performed by the SDK. */
    public synchronized CompletableFuture<Void> open(String link, String key, String password) {
        CompletableFuture<Void> result = new CompletableFuture<>();
        if (closed || opening || root != null) {
            result.completeExceptionally(new BridgeFailure(Failure.BUSY));
            return result;
        }
        opening = true;
        requestInFlight = result;
        result.whenComplete((value, error) -> { synchronized (this) { opening = false; } });
        try {
            if (password != null && !password.isEmpty()) {
                URI wrapped = new URI(link);
                if (!"https".equalsIgnoreCase(wrapped.getScheme()) ||
                    !"mega.nz".equalsIgnoreCase(wrapped.getRawAuthority()) ||
                    !"/".equals(wrapped.getRawPath()) || wrapped.getRawQuery() != null ||
                    wrapped.getRawFragment() == null ||
                    !wrapped.getRawFragment().matches("P![A-Za-z0-9_-]+")) {
                    throw new BridgeFailure(Failure.INVALID_INPUT);
                }
                api.decryptPasswordProtectedLink(link, password, new Request() {
                    @Override public void onRequestFinish(MegaApiJava api, MegaRequest request, MegaError error) {
                        if (error.getErrorCode() != MegaError.API_OK) {
                            result.completeExceptionally(new BridgeFailure(Failure.ACCESS));
                            return;
                        }
                        // getLink/getPassword are intentionally never inspected.
                        login(request.getText(), result);
                    }
                });
            } else {
                String complete = link;
                if (key != null && !key.isEmpty()) {
                    if (link.contains("#") || !key.matches("[A-Za-z0-9_-]{22}")) {
                        throw new BridgeFailure(Failure.INVALID_INPUT);
                    }
                    complete = link + "#" + key;
                }
                login(complete, result);
            }
        } catch (Exception ignored) {
            result.completeExceptionally(new BridgeFailure(Failure.INVALID_INPUT));
        }
        return result;
    }

    private synchronized void login(String link, CompletableFuture<Void> result) {
        if (closed || !isFolderLink(link)) {
            result.completeExceptionally(new BridgeFailure(Failure.INVALID_INPUT));
            return;
        }
        api.loginToFolder(link, new Request() {
            @Override public void onRequestFinish(MegaApiJava api, MegaRequest request, MegaError error) {
                synchronized (MegaFolderBridge.this) {
                    if (closed || error.getErrorCode() != MegaError.API_OK) {
                        result.completeExceptionally(new BridgeFailure(Failure.ACCESS));
                    } else {
                        fetch(result);
                    }
                }
            }
        });
    }

    private void fetch(CompletableFuture<Void> result) {
        api.fetchNodes(new Request() {
            @Override public void onRequestFinish(MegaApiJava api, MegaRequest request, MegaError error) {
                synchronized (MegaFolderBridge.this) {
                    // The SDK explicitly documents API_OK + getFlag() as an
                    // invalid public-folder key. Never report that as an empty
                    // successful folder or cache it as a valid listing.
                    if (error.getErrorCode() == MegaError.API_OK && request.getFlag()) {
                        result.completeExceptionally(new BridgeFailure(Failure.ACCESS));
                        return;
                    }
                    MegaNode fetched = closed || error.getErrorCode() != MegaError.API_OK
                        ? null : api.getRootNode();
                    if (fetched == null || !fetched.isFolder()) {
                        result.completeExceptionally(new BridgeFailure(Failure.ACCESS));
                    } else {
                        root = fetched;
                        result.complete(null);
                    }
                }
            }
        });
    }

    public synchronized CompletableFuture<Void> refresh() {
        requireOpen();
        if (active != null || (requestInFlight != null && !requestInFlight.isDone())) {
            throw new BridgeFailure(Failure.BUSY);
        }
        CompletableFuture<Void> result = new CompletableFuture<>();
        requestInFlight = result;
        fetch(result);
        return result;
    }

    private void requireOpen() {
        if (closed || root == null) throw new BridgeFailure(Failure.UNAVAILABLE);
    }

    /** Only nodes reached from this share's root are addressable. No media IO. */
    public synchronized List<Item> list(String parentId) {
        requireOpen();
        // Refresh the root object from the current SDK node index, not a
        // snapshot retained at fetch completion. Distinguish an unavailable
        // filesystem or undecrypted folder from a genuinely empty directory.
        if (!api.isFilesystemAvailable()) throw new BridgeFailure(Failure.UNAVAILABLE);
        MegaNode liveRoot = api.getRootNode();
        if (liveRoot == null || liveRoot.getHandle() != root.getHandle()) {
            throw new BridgeFailure(Failure.ACCESS);
        }
        root = liveRoot;
        MegaNode parent = parentId == null ? root : currentNode(parentId);
        if (!parent.isFolder()) throw new BridgeFailure(Failure.INVALID_INPUT);
        if (!parent.isNodeKeyDecrypted()) throw new BridgeFailure(Failure.ACCESS);
        List<MegaNode> children = api.getChildren(parent, MegaApiJava.ORDER_DEFAULT_ASC);
        if (children == null || children.size() != api.getNumChildren(parent)) {
            throw new BridgeFailure(Failure.UNAVAILABLE);
        }
        List<Item> result = new ArrayList<>();
        for (MegaNode node : children) {
            String id = itemId(root.getHandle(), node.getHandle());
            result.add(new Item(id, node));
        }
        return result;
    }

    private MegaNode currentNode(String id) {
        MegaNode current = api.getNodeByHandle(itemHandle(root.getHandle(), id));
        if (current == null) throw new BridgeFailure(Failure.ACCESS);
        MegaNode ancestor = current;
        while (ancestor != null && ancestor.getHandle() != root.getHandle()) {
            ancestor = api.getParentNode(ancestor);
        }
        if (ancestor == null) throw new BridgeFailure(Failure.ACCESS);
        return current;
    }

    /** One selected file, synthetic destination name, no folder downloads. */
    public synchronized CompletableFuture<File> download(String id, String revision,
            long decodeReserveBytes, Consumer<long[]> progress) {
        requireOpen();
        if (active != null) throw new BridgeFailure(Failure.BUSY);
        MegaNode node = currentNode(id);
        if (!node.isFile() || !revisionOf(node).equals(revision) || decodeReserveBytes < 0) {
            throw new BridgeFailure(Failure.INVALID_INPUT);
        }
        long size = node.getSize();
        long free = privateDirectory.getUsableSpace();
        if (size < 0 || size > free || decodeReserveBytes > free - size) {
            throw new BridgeFailure(Failure.LOW_SPACE);
        }
        final File directory = new File(privateDirectory, UUID.randomUUID().toString());
        if (!directory.mkdir()) throw new BridgeFailure(Failure.TRANSFER);
        final File partial = new File(directory, "selected.part");
        final File complete = new File(directory, "selected.audio");
        final CompletableFuture<File> result = new CompletableFuture<>();
        active = result;
        cancelled = false;
        token = MegaCancelToken.createInstance();
        try {
            api.startDownload(node, partial.getAbsolutePath(), null, null, false, token,
                MegaTransfer.COLLISION_CHECK_ALWAYSERROR,
                MegaTransfer.COLLISION_RESOLUTION_NEW_WITH_N, new MegaTransferListenerInterface() {
                    private Failure temporaryFailure;
                    @Override public void onTransferStart(MegaApiJava api, MegaTransfer transfer) {}
                    @Override public void onTransferUpdate(MegaApiJava api, MegaTransfer transfer) {
                        if (progress != null) {
                            try { progress.accept(new long[] {transfer.getTransferredBytes(), transfer.getTotalBytes()}); }
                            catch (RuntimeException ignored) { cancel(); }
                        }
                    }
                    @Override public void onTransferTemporaryError(MegaApiJava api, MegaTransfer transfer, MegaError error) {
                        synchronized (MegaFolderBridge.this) {
                            temporaryFailure = transferFailure(error.getErrorCode());
                            // Do not leave quota/access retries running indefinitely.
                            // Transient retry/backoff remains owned by the SDK.
                            if (temporaryFailure == Failure.QUOTA || temporaryFailure == Failure.REVOKED) {
                                if (token != null) token.cancel();
                            }
                        }
                    }
                    @Override public void onFolderTransferUpdate(MegaApiJava api, MegaTransfer transfer,
                            int stage, long folderCount, long createdFolderCount, long fileCount,
                            String currentFolder, String currentFileLeafName) {
                        // The read-only bridge admits one file, never a folder transfer.
                        cancel();
                    }
                    @Override public boolean onTransferData(MegaApiJava api, MegaTransfer transfer, byte[] buffer) { return false; }
                    @Override public void onTransferFinish(MegaApiJava api, MegaTransfer transfer, MegaError error) {
                        synchronized (MegaFolderBridge.this) {
                            boolean stopped = cancelled || closed;
                            boolean success = !stopped && error.getErrorCode() == MegaError.API_OK &&
                                partial.isFile() && partial.length() == size && partial.renameTo(complete);
                            active = null;
                            token = null; // Retained through the terminal callback.
                            if (success) {
                                unclaimed.put(complete, directory);
                                result.complete(complete);
                            } else {
                                partial.delete();
                                directory.delete();
                                result.completeExceptionally(new BridgeFailure(
                                    terminalFailure(stopped, error.getErrorCode(), temporaryFailure)));
                            }
                        }
                    }
                });
        } catch (RuntimeException ignored) {
            active = null;
            token = null;
            partial.delete();
            directory.delete();
            result.completeExceptionally(new BridgeFailure(Failure.TRANSFER));
        }
        return result;
    }

    public synchronized void cancel() {
        cancelled = true;
        if (token != null) token.cancel();
    }

    /** Explicit handoff to the app-owned playback/import lifecycle owner. */
    public synchronized void claim(File file) {
        if (closed || unclaimed.remove(file) == null) {
            throw new BridgeFailure(Failure.INVALID_INPUT);
        }
    }

    /** Idempotent, including after close; never deletes arbitrary input paths. */
    public synchronized void disposeUnclaimed(File file) {
        File directory = unclaimed.get(file);
        if (directory == null) return;
        if ((file.exists() && !file.delete()) ||
            (directory.exists() && !directory.delete())) {
            // Retain ownership so a subsequent cleanup can retry.
            throw new BridgeFailure(Failure.TRANSFER);
        }
        unclaimed.remove(file);
    }

    public synchronized CompletableFuture<Void> close() {
        if (closing != null) return closing;
        closed = true;
        cancel();
        root = null;
        CompletableFuture<Void> stopped = active == null
            ? CompletableFuture.completedFuture(null) : active.handle((file, error) -> null);
        CompletableFuture<Void> requestsStopped = requestInFlight == null
            ? CompletableFuture.completedFuture(null) : requestInFlight.handle((value, error) -> null);
        closing = CompletableFuture.allOf(stopped, requestsStopped).thenCompose(unused -> {
            CompletableFuture<Void> result = new CompletableFuture<>();
            api.logout(new Request() {
                @Override public void onRequestFinish(MegaApiJava api, MegaRequest request, MegaError error) {
                    synchronized (MegaFolderBridge.this) {
                        try {
                            for (File file : new ArrayList<>(unclaimed.keySet())) disposeUnclaimed(file);
                            if (error.getErrorCode() == MegaError.API_OK) result.complete(null);
                            else result.completeExceptionally(new BridgeFailure(Failure.UNAVAILABLE));
                        } catch (BridgeFailure failure) {
                            result.completeExceptionally(failure);
                        }
                    }
                }
            });
            return result;
        }).whenCompleteAsync((unused,error)->releaseApi.run());
        return closing;
    }
}
