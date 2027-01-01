// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview.sources;

import android.content.Context;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.EventChannel;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import java.util.Collections;
import java.util.HashMap;
import java.util.Map;
import java.util.concurrent.CompletableFuture;
import java.util.function.Consumer;

/** Private-flavor transport. This class has no SDK, credential or account defaults. */
@androidx.annotation.Keep
public final class SourceChannel implements AutoCloseable {
    public interface Backend extends AutoCloseable {
        CompletableFuture<Object> call(String method, Map<String, Object> arguments,
                                      Consumer<Map<String, Object>> progress);
        @Override void close();
    }

    /** Only this closed code crosses Flutter; never include a cause or SDK text. */
    public static final class Failure extends RuntimeException {
        public final String code;
        public Failure(String code) {
            super("Private source operation failed");
            this.code = code;
        }
    }

    private final Handler main = new Handler(Looper.getMainLooper());
    private final MethodChannel methods;
    private final EventChannel events;
    private final Backend backend;
    private EventChannel.EventSink sink;
    private boolean closed;

    /** Only the explicitly selected private ARM64 build includes the pinned
     * factory and binaries. Ordinary Preview remains unavailable. */
    public static AutoCloseable attach(FlutterEngine engine, Context context) {
        if (org.ocfproject.ocf.preview.BuildConfig.OCF_PRIVATE_AUDIO_SOURCES && Build.VERSION.SDK_INT >= 28) {
            try {
                return (AutoCloseable) Class.forName("org.ocfproject.ocf.preview.sources.PrivateMegaSourceFactory")
                    .getMethod("attach", FlutterEngine.class, Context.class).invoke(null,engine,context);
            } catch (ReflectiveOperationException | LinkageError ignored) {
                // No fallback provider or SDK secrets; unavailable is explicit.
            }
        }
        return new SourceChannel(engine, null);
    }

    public SourceChannel(FlutterEngine engine, Backend admittedBackend) {
        backend = Build.VERSION.SDK_INT >= 28 ? admittedBackend : null;
        if (backend == null && admittedBackend != null) admittedBackend.close();
        methods = new MethodChannel(engine.getDartExecutor().getBinaryMessenger(),
            "ocf/private-audio-sources");
        events = new EventChannel(engine.getDartExecutor().getBinaryMessenger(),
            "ocf/private-audio-sources/progress");
        events.setStreamHandler(new EventChannel.StreamHandler() {
            @Override public void onListen(Object arguments, EventChannel.EventSink eventSink) {
                sink = closed ? null : eventSink;
            }
            @Override public void onCancel(Object arguments) { sink = null; }
        });
        methods.setMethodCallHandler(this::handle);
    }

    private static String safeCode(Throwable error) {
        // CompletableFuture wraps failures; inspect types only, never messages.
        if (error instanceof java.util.concurrent.CompletionException) error = error.getCause();
        String code = error instanceof Failure ? ((Failure) error).code : "UNAVAILABLE";
        switch (code) {
            case "INVALID_INPUT": case "ACCESS": case "REVOKED": case "QUOTA":
            case "OFFLINE": case "LOW_SPACE": case "CANCELLED": case "BUSY":
            case "CLOSED": case "CHANGED": case "TRANSFER": return code;
            default: return "UNAVAILABLE";
        }
    }

    @SuppressWarnings("unchecked")
    private void handle(MethodCall call, MethodChannel.Result result) {
        if ("capabilities".equals(call.method)) {
            Map<String, Object> value = new HashMap<>();
            value.put("protocol", 1);
            value.put("provider", "mega");
            value.put("available", !closed && backend != null);
            result.success(value);
            return;
        }
        if (closed || backend == null) {
            result.error("UNAVAILABLE", null, null);
            return;
        }
        switch (call.method) {
            case "open": case "list": case "refresh": case "download":
            case "cancel": case "dispose": case "close": break;
            default: result.notImplemented(); return;
        }
        if (!(call.arguments instanceof Map)) {
            result.error("INVALID_INPUT", null, null);
            return;
        }
        try {
            Map<String, Object> arguments = new HashMap<>((Map<String, Object>) call.arguments);
            backend.call(call.method, Collections.unmodifiableMap(arguments), value ->
                main.post(() -> { if (!closed && sink != null) sink.success(value); })
            ).whenComplete((value, error) -> main.post(() -> {
                if (error != null) result.error(safeCode(error), null, null);
                else result.success(value);
            }));
        } catch (RuntimeException error) {
            result.error(safeCode(error), null, null);
        }
    }

    @Override public void close() {
        if (closed) return;
        closed = true;
        sink = null;
        methods.setMethodCallHandler(null);
        events.setStreamHandler(null);
        if (backend != null) backend.close();
    }
}
