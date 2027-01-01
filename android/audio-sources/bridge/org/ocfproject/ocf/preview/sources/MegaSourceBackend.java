// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview.sources;

import java.io.File;
import android.media.MediaExtractor;
import android.media.MediaFormat;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.function.Consumer;

/** Actual bridge/channel adapter. Held with the SDK bridge until native admission.
 * The factory must allocate a dedicated no-account API and private directory per
 * session. It must not initialize any API until open follows explicit review.
 */
public final class MegaSourceBackend implements SourceChannel.Backend {
    public interface Factory { MegaFolderBridge create(); }
    private static final class Session {
        final MegaFolderBridge bridge;
        final Map<String, File> files = new HashMap<>();
        String transfer;
        boolean closed;
        Session(MegaFolderBridge bridge) { this.bridge = bridge; }
    }
    private final Factory factory;
    private final long decodeReserveBytes;
    private final Map<String, Session> sessions = new HashMap<>();
    private boolean closed;

    public MegaSourceBackend(Factory admittedFactory, long decodeReserveBytes) {
        if (admittedFactory == null || decodeReserveBytes <= 0) {
            throw new SourceChannel.Failure("UNAVAILABLE");
        }
        factory = admittedFactory;
        this.decodeReserveBytes = decodeReserveBytes;
    }

    private static String text(Map<String, Object> args, String name, boolean optional) {
        Object value = args.get(name);
        if (value == null && optional) return null;
        if (!(value instanceof String) || ((String) value).isEmpty()) {
            throw new SourceChannel.Failure("INVALID_INPUT");
        }
        return (String) value;
    }

    private static RuntimeException failure(Throwable error) {
        if (error instanceof java.util.concurrent.CompletionException) error = error.getCause();
        if (error instanceof MegaFolderBridge.BridgeFailure) {
            return new SourceChannel.Failure(((MegaFolderBridge.BridgeFailure) error).failure.name());
        }
        if (error instanceof SourceChannel.Failure) return (SourceChannel.Failure) error;
        return new SourceChannel.Failure("UNAVAILABLE");
    }

    /** Selected local file only; no network retrieval or media name logging. */
    static Integer inspectedAudioChannels(File file) {
        MediaExtractor extractor=new MediaExtractor();
        try {
            extractor.setDataSource(file.getAbsolutePath());
            Integer count=null;
            for(int i=0;i<extractor.getTrackCount();i++){
                MediaFormat format=extractor.getTrackFormat(i);
                String mime=format.getString(MediaFormat.KEY_MIME);
                if(mime==null||!mime.startsWith("audio/"))continue;
                if(count!=null||!format.containsKey(MediaFormat.KEY_CHANNEL_COUNT))return null;
                count=format.getInteger(MediaFormat.KEY_CHANNEL_COUNT);
            }
            return count!=null&&count>0&&count<=32?count:null;
        } catch(Exception ignored){return null;}
        finally{extractor.release();}
    }
    @Override public synchronized CompletableFuture<Object> call(String method,
            Map<String, Object> args, Consumer<Map<String, Object>> progress) {
        try {
            return dispatch(method, args, progress).handle((value, error) -> {
                if (error != null) throw failure(error);
                return value;
            });
        } catch (RuntimeException error) {
            CompletableFuture<Object> result = new CompletableFuture<>();
            result.completeExceptionally(failure(error));
            return result;
        }
    }

    private CompletableFuture<Object> dispatch(String method, Map<String, Object> args,
            Consumer<Map<String, Object>> progress) {
        if (closed) throw new SourceChannel.Failure("CLOSED");
        if ("open".equals(method)) {
            String link = text(args, "link", false);
            String key = text(args, "key", true);
            String password = text(args, "password", true);
            String id = UUID.randomUUID().toString();
            Session session = new Session(factory.create());
            sessions.put(id, session);
            return session.bridge.open(link, key, password).handleAsync((unused, error) -> {
                synchronized (MegaSourceBackend.this) {
                    if (error != null || closed) {
                        session.closed = true;
                        session.bridge.close();
                        throw error == null ? new SourceChannel.Failure("CLOSED") : failure(error);
                    }
                    return (Object) id;
                }
            });
        }
        String id = text(args, "session", false);
        Session session = sessions.get(id);
        // A closed session still owns disposal tokens until teardown.
        if (session == null) throw new SourceChannel.Failure("INVALID_INPUT");
        if (session.closed && !"dispose".equals(method) && !"close".equals(method)) {
            throw new SourceChannel.Failure("CLOSED");
        }
        switch (method) {
            case "list": {
                List<Object> rows = new ArrayList<>();
                for (MegaFolderBridge.Item item : session.bridge.list(text(args, "parent", true))) {
                    Map<String, Object> row = new HashMap<>();
                    row.put("id", item.id);
                    row.put("revision", item.revision);
                    row.put("name", item.name);
                    row.put("folder", item.folder);
                    row.put("bytes", item.folder ? 0L : item.bytes);
                    rows.add(row);
                }
                return CompletableFuture.completedFuture(rows);
            }
            case "refresh": return session.bridge.refresh().thenApply(unused -> null);
            case "download": {
                if (session.transfer != null) throw new SourceChannel.Failure("BUSY");
                String item = text(args, "item", false);
                String revision = text(args, "revision", false);
                String transfer = text(args, "transfer", false);
                session.transfer = transfer;
                CompletableFuture<File> download;
                try {
                    download = session.bridge.download(item, revision, decodeReserveBytes, bytes -> {
                        Map<String, Object> event = new HashMap<>();
                        event.put("session", id);
                        event.put("transfer", transfer);
                        event.put("received", bytes[0]);
                        event.put("total", bytes[1]);
                        progress.accept(event);
                    });
                } catch (RuntimeException error) {
                    session.transfer = null;
                    throw error;
                }
                // SDK completes under the bridge monitor. Schedule outside that
                // monitor to avoid inversion with channel -> backend -> bridge.
                return download.handleAsync((file, error) -> {
                    synchronized (MegaSourceBackend.this) {
                        session.transfer = null;
                        if (error != null) throw failure(error);
                        if (closed || session.closed) {
                            session.bridge.disposeUnclaimed(file);
                            throw new SourceChannel.Failure("CANCELLED");
                        }
                        String token = UUID.randomUUID().toString();
                        session.files.put(token, file);
                        Map<String, Object> result = new HashMap<>();
                        result.put("token", token);
                        result.put("path", file.getAbsolutePath());
                        result.put("bytes", file.length());
                        result.put("channels", inspectedAudioChannels(file));
                        return (Object) result;
                    }
                });
            }
            case "cancel":
                if (text(args, "transfer", false).equals(session.transfer)) session.bridge.cancel();
                return CompletableFuture.completedFuture(null);
            case "dispose": {
                String token = text(args, "token", false);
                File file = session.files.get(token);
                if (file != null) {
                    session.bridge.disposeUnclaimed(file);
                    session.files.remove(token);
                }
                return CompletableFuture.completedFuture(null);
            }
            case "close":
                session.closed = true;
                return session.bridge.close().thenApply(unused -> null);
            default: throw new SourceChannel.Failure("INVALID_INPUT");
        }
    }

    private CompletableFuture<Void> closing;
    public synchronized CompletableFuture<Void> closeAsync() {
        if (closing != null) return closing;
        closed = true;
        List<CompletableFuture<Void>> pending=new ArrayList<>();
        for (Session session : sessions.values()) {
            session.closed = true;
            pending.add(session.bridge.close());
        }
        closing=CompletableFuture.allOf(pending.toArray(new CompletableFuture<?>[0]));
        return closing;
    }
    @Override public void close() { closeAsync(); }
}
