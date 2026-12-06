// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.test.trimfixture;

import android.database.Cursor;
import android.database.MatrixCursor;
import android.os.CancellationSignal;
import android.os.ParcelFileDescriptor;
import android.provider.DocumentsContract.Document;
import android.provider.DocumentsContract.Root;
import android.provider.DocumentsProvider;
import java.io.FileNotFoundException;
import java.io.IOException;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;

/** Disposable system-file-picker fixture. Contains no user or project audio. */
public final class TrimDocuments extends DocumentsProvider {
    private static final String ROOT = "trim-fixtures";
    private static final String GOOD = "good";
    private static final String BROKEN = "broken";
    private static final String[] ROOT_COLUMNS = {
        Root.COLUMN_ROOT_ID, Root.COLUMN_DOCUMENT_ID, Root.COLUMN_TITLE, Root.COLUMN_FLAGS,
        Root.COLUMN_MIME_TYPES
    };
    private static final String[] DOC_COLUMNS = {
        Document.COLUMN_DOCUMENT_ID, Document.COLUMN_DISPLAY_NAME, Document.COLUMN_MIME_TYPE,
        Document.COLUMN_SIZE, Document.COLUMN_FLAGS
    };

    @Override public boolean onCreate() { return true; }

    @Override public Cursor queryRoots(String[] projection) {
        MatrixCursor cursor = new MatrixCursor(projection == null ? ROOT_COLUMNS : projection);
        cursor.newRow().add(Root.COLUMN_ROOT_ID, ROOT).add(Root.COLUMN_DOCUMENT_ID, ROOT)
            .add(Root.COLUMN_TITLE, "OCF trim test fixtures").add(Root.COLUMN_FLAGS, 0)
            .add(Root.COLUMN_MIME_TYPES, "audio/wav");
        return cursor;
    }

    private void row(MatrixCursor cursor, String id) throws FileNotFoundException {
        boolean dir = ROOT.equals(id);
        if (!dir && !GOOD.equals(id) && !BROKEN.equals(id)) throw new FileNotFoundException();
        String name = dir ? "OCF trim test fixtures"
            : GOOD.equals(id) ? "Streamed stereo.wav" : "Interrupted stereo.wav";
        cursor.newRow().add(Document.COLUMN_DOCUMENT_ID, id).add(Document.COLUMN_DISPLAY_NAME, name)
            .add(Document.COLUMN_MIME_TYPE, dir ? Document.MIME_TYPE_DIR : "audio/wav")
            .add(Document.COLUMN_SIZE, null).add(Document.COLUMN_FLAGS, 0);
    }

    @Override public Cursor queryDocument(String id, String[] projection) throws FileNotFoundException {
        MatrixCursor cursor = new MatrixCursor(projection == null ? DOC_COLUMNS : projection);
        row(cursor, id);
        return cursor;
    }

    @Override public Cursor queryChildDocuments(String parent, String[] projection, String sort)
        throws FileNotFoundException {
        if (!ROOT.equals(parent)) throw new FileNotFoundException();
        MatrixCursor cursor = new MatrixCursor(projection == null ? DOC_COLUMNS : projection);
        row(cursor, GOOD);
        row(cursor, BROKEN);
        return cursor;
    }

    @Override public ParcelFileDescriptor openDocument(String id, String mode, CancellationSignal signal)
        throws FileNotFoundException {
        if (!"r".equals(mode)) throw new UnsupportedOperationException("Read-only fixture");
        if (!GOOD.equals(id) && !BROKEN.equals(id)) throw new FileNotFoundException();
        try {
            ParcelFileDescriptor[] pipe = ParcelFileDescriptor.createReliablePipe();
            new Thread(() -> stream(pipe[1], BROKEN.equals(id), signal), "OCF-trim-fixture").start();
            return pipe[0];
        } catch (IOException e) {
            throw new FileNotFoundException("Could not open test pipe");
        }
    }

    private static void stream(ParcelFileDescriptor writer, boolean fail, CancellationSignal signal) {
        ParcelFileDescriptor.AutoCloseOutputStream output =
            new ParcelFileDescriptor.AutoCloseOutputStream(writer);
        try {
            int rate = 48000, frames = 4 * rate, bytes = frames * 4;
            ByteBuffer wav = ByteBuffer.allocate(44 + bytes).order(ByteOrder.LITTLE_ENDIAN);
            wav.put(new byte[]{'R','I','F','F'}).putInt(36 + bytes)
                .put(new byte[]{'W','A','V','E','f','m','t',' '}).putInt(16)
                .putShort((short) 1).putShort((short) 2).putInt(rate).putInt(rate * 4)
                .putShort((short) 4).putShort((short) 16)
                .put(new byte[]{'d','a','t','a'}).putInt(bytes);
            // Give each source second a distinct marker on each channel.
            int[] left = {360, 440, 540, 640}, right = {390, 470, 570, 670};
            for (int i = 0; i < frames; i++) {
                wav.putShort((short) (1800 * Math.sin(2 * Math.PI * left[i / rate] * i / rate)));
                wav.putShort((short) (1200 * Math.sin(2 * Math.PI * right[i / rate] * i / rate)));
            }
            int size = fail ? 32768 : wav.position();
            for (int offset = 0; offset < size; offset += 4096) {
                if (signal != null) signal.throwIfCanceled();
                output.write(wav.array(), offset, Math.min(4096, size - offset));
            }
            if (fail) writer.closeWithError("Synthetic provider interrupted the read");
        } catch (IOException | android.os.OperationCanceledException ignored) {
            // Reader can close the pipe before the fixture finishes streaming.
        } finally {
            try { output.close(); } catch (IOException ignored) {}
        }
    }
}
