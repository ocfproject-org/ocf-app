// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview;

import static org.ocfproject.ocf.preview.OcfNotificationLocale.Choice.*;

import java.nio.charset.StandardCharsets;
import java.text.NumberFormat;
import java.util.Arrays;
import java.util.EnumSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import org.ocfproject.ocf.preview.OcfNotificationLocale.Choice;

final class OcfNotificationLocaleTest {
    private static final Set<Choice> PRODUCTION = EnumSet.of(DEVICE, ENGLISH);
    private static final Set<Choice> TRIAL = EnumSet.allOf(Choice.class);

    static void eq(Object expected, Object actual) {
        if (!expected.equals(actual)) throw new AssertionError(expected + " != " + actual);
    }

    static void scenario(String expected, Choice choice, Set<Choice> approved,
            Set<Choice> available, String... locales) {
        List<Locale> preferences = Arrays.stream(locales).map(Locale::forLanguageTag)
                .collect(java.util.stream.Collectors.toList());
        eq(expected, OcfNotificationLocale.resolve(choice, preferences, approved, available)
                .toLanguageTag());
    }

    public static void main(String[] args) {
        eq(ENGLISH, OcfNotificationLocale.decode("english\n".getBytes(StandardCharsets.UTF_8)));
        eq(SPANISH, OcfNotificationLocale.decode("spanish\n".getBytes(StandardCharsets.UTF_8)));
        eq(BRAZILIAN_PORTUGUESE, OcfNotificationLocale.decode(
                "brazilianPortuguese\n".getBytes(StandardCharsets.UTF_8)));
        eq(DEVICE, OcfNotificationLocale.decode("pt-BR".getBytes(StandardCharsets.UTF_8)));
        eq(DEVICE, OcfNotificationLocale.decode(null));
        eq(DEVICE, OcfNotificationLocale.decode("\0spanish\0".getBytes(StandardCharsets.UTF_8)));
        eq(SPANISH, OcfNotificationLocale.decode("\uFEFF\u00A0spanish\u2009".getBytes(StandardCharsets.UTF_8)));
        eq(DEVICE, OcfNotificationLocale.decode(new byte[] {(byte) 0xc3, 0x28}));
        eq(DEVICE, OcfNotificationLocale.decode(new byte[41]));
        scenario("en", DEVICE, PRODUCTION, TRIAL, "es-MX");
        scenario("en", SPANISH, PRODUCTION, TRIAL, "es-MX");
        scenario("en", ENGLISH, TRIAL, TRIAL, "es-MX", "pt-BR");
        scenario("es", SPANISH, TRIAL, TRIAL, "en-US");
        scenario("es", DEVICE, TRIAL, TRIAL, "es-MX", "pt-BR");
        scenario("pt-BR", BRAZILIAN_PORTUGUESE, TRIAL, TRIAL, "en-US");
        scenario("pt-BR", DEVICE, TRIAL, TRIAL, "pt-PT", "pt-BR", "es-MX");
        scenario("en", DEVICE, TRIAL, TRIAL, "pt-PT");
        scenario("es", DEVICE, TRIAL, TRIAL, "pt-PT", "es-MX");
        scenario("en", DEVICE, TRIAL, TRIAL);
        scenario("en", SPANISH, TRIAL, PRODUCTION, "pt-BR");
        scenario("en", DEVICE, TRIAL, PRODUCTION, "es-MX", "pt-BR");
        Locale formatDefault = Locale.getDefault(Locale.Category.FORMAT);
        try {
            Locale.setDefault(Locale.Category.FORMAT, Locale.forLanguageTag("ar-EG"));
            eq(NumberFormat.getPercentInstance().format(0.73),
                    OcfNotificationLocale.downloadPercentFormat(null).format(0.73));
            for (Choice choice : new Choice[] {SPANISH, BRAZILIAN_PORTUGUESE, ENGLISH}) {
                Locale selected = OcfNotificationLocale.resolve(
                        choice, Arrays.asList(Locale.forLanguageTag("ar-EG")), TRIAL, TRIAL);
                String shown = OcfNotificationLocale.downloadPercentFormat(selected).format(0.73);
                eq(NumberFormat.getPercentInstance(choice.locale).format(0.73), shown);
                if (shown.equals(NumberFormat.getPercentInstance().format(0.73))) {
                    throw new AssertionError("Explicit locale used the device format");
                }
            }
        } finally {
            Locale.setDefault(Locale.Category.FORMAT, formatDefault);
        }
        System.out.println("Notification locale policy and download percent formatting passed");
    }
}
