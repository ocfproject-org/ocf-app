// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview;

import static org.ocfproject.ocf.preview.OcfNotificationLocale.Choice.*;

import java.nio.charset.StandardCharsets;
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
        eq(FRENCH, OcfNotificationLocale.decode("french\n".getBytes(StandardCharsets.UTF_8)));
        scenario("fr", FRENCH, TRIAL, TRIAL, "en-US");
        scenario("fr", DEVICE, TRIAL, TRIAL, "fr-CA", "en-US");
        scenario("fr", DEVICE, TRIAL, TRIAL, "fr-FR");
        scenario("en", ENGLISH, TRIAL, TRIAL, "fr-CA");
        scenario("en", FRENCH, PRODUCTION, TRIAL, "fr-CA");
        scenario("en", FRENCH, TRIAL, PRODUCTION, "fr-CA");
        scenario("en", DEVICE, TRIAL, TRIAL);
        scenario("en", SPANISH, TRIAL, PRODUCTION, "pt-BR");
        scenario("en", DEVICE, TRIAL, PRODUCTION, "es-MX", "pt-BR");
        eq(SIMPLIFIED_CHINESE, OcfNotificationLocale.decode("simplifiedChinese\n".getBytes(StandardCharsets.UTF_8)));
        scenario("zh-Hans", SIMPLIFIED_CHINESE, TRIAL, TRIAL, "en");
        scenario("zh-Hans", DEVICE, TRIAL, TRIAL, "zh-Hans-CN");
        scenario("zh-Hans", DEVICE, TRIAL, TRIAL, "zh-CN");
        scenario("zh-Hans", DEVICE, TRIAL, TRIAL, "zh-SG");
        scenario("zh-Hans", DEVICE, TRIAL, TRIAL, "zh-Hans");
        scenario("en", DEVICE, TRIAL, TRIAL, "zh-TW");
        scenario("en", DEVICE, TRIAL, TRIAL, "zh-HK");
        scenario("en", DEVICE, TRIAL, TRIAL, "zh-MO");
        scenario("en", DEVICE, TRIAL, TRIAL, "zh-Hant-CN");
        scenario("es", DEVICE, TRIAL, TRIAL, "zh-TW", "es-MX");
        scenario("pt-BR", DEVICE, TRIAL, TRIAL, "zh-HK", "pt-BR");
        scenario("fr", DEVICE, TRIAL, TRIAL, "zh-Hant", "fr-CA");
        scenario("en", DEVICE, PRODUCTION, TRIAL, "zh-CN");
        scenario("en", DEVICE, PRODUCTION, TRIAL, "zh-SG");
        scenario("zh-Hans", SIMPLIFIED_CHINESE, TRIAL, TRIAL, "zh-TW", "fr-CA");
        scenario("es", DEVICE, TRIAL, TRIAL, "es-MX", "zh-CN");
        scenario("en", DEVICE, TRIAL, PRODUCTION, "zh-SG");
        scenario("en", DEVICE, TRIAL, TRIAL, "zh-Hant");
        scenario("en", DEVICE, TRIAL, TRIAL, "zh");
        scenario("en", SIMPLIFIED_CHINESE, TRIAL, PRODUCTION, "en");
        scenario("en", DEVICE, PRODUCTION, TRIAL, "zh-Hans");
        System.out.println("49 notification locale policy checks passed");
    }
}
