// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview;

import android.content.Context;
import android.content.res.Configuration;
import android.os.Build;
import android.os.LocaleList;
import android.system.ErrnoException;
import android.system.Os;
import android.system.OsConstants;
import java.io.File;
import java.io.FileDescriptor;
import java.io.InterruptedIOException;
import java.text.NumberFormat;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.EnumSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import org.ocfproject.ocf.preview.OcfNotificationLocale.Choice;

/** Gives notification copy its own configuration without changing app state. */
final class OcfNotificationText {
    // Keep both sets English-only until Flutter selection and native resources
    // are approved together. Draft strings are not packaged.
    private static final Set<Choice> APPROVED = EnumSet.of(Choice.DEVICE, Choice.ENGLISH);
    private static final Set<Choice> COMPLETE = EnumSet.of(Choice.ENGLISH);

    private OcfNotificationText() {}

    static Context forApp(Context context) {
        return resolve(context, APPROVED, COMPLETE);
    }

    static NumberFormat downloadPercentFormat(Context context) {
        Context localized = forApp(context);
        Locale appLocale = localized == context ? null
                : localized.getResources().getConfiguration().getLocales().get(0);
        return OcfNotificationLocale.downloadPercentFormat(appLocale);
    }

    static Context resolve(Context context, Set<Choice> approved, Set<Choice> complete) {
        // Preserve existing resource behavior exactly while OCF is English-only.
        if (!approved.contains(Choice.SPANISH)
                && !approved.contains(Choice.BRAZILIAN_PORTUGUESE)) return context;
        Configuration configuration = new Configuration(context.getResources().getConfiguration());
        List<Locale> preferred = new ArrayList<>();
        if (Build.VERSION.SDK_INT >= 24) {
            LocaleList locales = configuration.getLocales();
            for (int i = 0; i < locales.size(); i++) preferred.add(locales.get(i));
        } else if (configuration.locale != null) {
            preferred.add(configuration.locale);
        }
        Choice saved = OcfNotificationLocale.decode(readPreference(context.getFilesDir()));
        configuration.setLocale(OcfNotificationLocale.resolve(saved, preferred, approved, complete));
        return context.createConfigurationContext(configuration);
    }

    /** Read at most 41 bytes from the atomically replaced app-private file. */
    static byte[] readPreference(File filesDir) {
        if (filesDir == null) return null;
        File path = new File(filesDir, "app-language-v1.txt");
        FileDescriptor fd = null;
        try {
            fd = Os.open(path.getPath(),
                    OsConstants.O_RDONLY | OsConstants.O_NOFOLLOW
                            | OsConstants.O_NONBLOCK | OsConstants.O_CLOEXEC, 0);
            // Inspect the opened descriptor, not an earlier observation of the path.
            if (!OsConstants.S_ISREG(Os.fstat(fd).st_mode)) return null;
            byte[] bytes = new byte[OcfNotificationLocale.MAX_CHOICE_BYTES + 1];
            int position = 0;
            while (position < bytes.length) {
                int count = Os.read(fd, bytes, position, bytes.length - position);
                if (count == 0) return Arrays.copyOf(bytes, position);
                position += count;
            }
            return null;
        } catch (ErrnoException | InterruptedIOException | SecurityException ignored) {
            return null;
        } finally {
            if (fd != null) {
                try {
                    Os.close(fd);
                } catch (ErrnoException ignored) {
                    // No caller-owned descriptor or file is involved.
                }
            }
        }
    }
}
