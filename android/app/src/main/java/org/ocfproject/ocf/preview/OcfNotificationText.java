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
import java.util.ArrayList;
import java.util.Arrays;
import java.util.EnumSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import org.ocfproject.ocf.preview.OcfNotificationLocale.Choice;

/** Gives notification copy its own configuration without changing app state. */
final class OcfNotificationText {
    private static Boolean regularAdmission;

    private OcfNotificationText() {}

    private static synchronized boolean isAdmitted(Context context) {
        if (regularAdmission == null) regularAdmission = AndroidRegularLocaleAdmission.isAdmitted(context);
        return regularAdmission;
    }

    private static Context localized(Context context, Locale locale) {
        Configuration configuration = new Configuration(context.getResources().getConfiguration());
        configuration.setLocale(locale);
        return context.createConfigurationContext(configuration);
    }

    static Context forApp(Context context) {
        if (BuildConfig.OCF_REGULAR_LOCALE_CHANNEL.isEmpty()) return context;
        if (!isAdmitted(context)) return localized(context, Locale.ENGLISH);
        Set<Choice> complete = EnumSet.of(Choice.ENGLISH);
        for (Choice choice : Arrays.asList(Choice.SPANISH, Choice.BRAZILIAN_PORTUGUESE, Choice.FRENCH, Choice.SIMPLIFIED_CHINESE)) {
            Context qualified = localized(context, choice.locale);
            int marker = qualified.getResources().getIdentifier(
                    "ocf_native_notification_locale", "string", context.getPackageName());
            if (marker != 0 && choice.locale.toLanguageTag().equals(qualified.getString(marker))) {
                complete.add(choice);
            }
        }
        return resolve(context, EnumSet.allOf(Choice.class), complete);
    }

    static Context resolve(Context context, Set<Choice> approved, Set<Choice> complete) {
        // Preserve existing resource behavior exactly while OCF is English-only.
        if (!approved.contains(Choice.SPANISH)
                && !approved.contains(Choice.BRAZILIAN_PORTUGUESE)
                && !approved.contains(Choice.FRENCH)
                && !approved.contains(Choice.SIMPLIFIED_CHINESE)) return context;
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
