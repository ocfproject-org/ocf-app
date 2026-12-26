// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview;

import java.nio.ByteBuffer;
import java.nio.charset.CharacterCodingException;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.regex.Pattern;

/** Locale selection only; callers select an isolated Resources context. */
final class OcfNotificationLocale {
    static final int MAX_CHOICE_BYTES = 40;
    // Dart String.trim accepts Unicode White_Space and the byte-order mark,
    // not arbitrary control bytes (which Java String.trim would accept).
    private static final String WHITESPACE =
            "\\u0009-\\u000D\\u0020\\u0085\\u00A0\\u1680\\u2000-\\u200A"
            + "\\u2028\\u2029\\u202F\\u205F\\u3000\\uFEFF";
    private static final Pattern EDGE_WHITESPACE =
            Pattern.compile("\\A[" + WHITESPACE + "]+|[" + WHITESPACE + "]+\\z");

    enum Choice {
        DEVICE("device", null),
        ENGLISH("english", Locale.ENGLISH),
        SPANISH("spanish", Locale.forLanguageTag("es")),
        BRAZILIAN_PORTUGUESE("brazilianPortuguese", Locale.forLanguageTag("pt-BR")),
        FRENCH("french", Locale.FRENCH),
        SIMPLIFIED_CHINESE("simplifiedChinese", Locale.forLanguageTag("zh-Hans"));

        final String storedName;
        final Locale locale;

        Choice(String storedName, Locale locale) {
            this.storedName = storedName;
            this.locale = locale;
        }
    }

    private OcfNotificationLocale() {}

    /** Null bytes represent a missing or inaccessible app-private preference. */
    static Choice decode(byte[] bytes) {
        if (bytes == null || bytes.length > MAX_CHOICE_BYTES) return Choice.DEVICE;
        final String name;
        try {
            name = EDGE_WHITESPACE.matcher(StandardCharsets.UTF_8.newDecoder()
                    .decode(ByteBuffer.wrap(bytes)).toString()).replaceAll("");
        } catch (CharacterCodingException ignored) {
            return Choice.DEVICE;
        }
        for (Choice choice : Choice.values()) {
            if (choice.storedName.equals(name)) return choice;
        }
        return Choice.DEVICE;
    }

    static Locale resolve(
            Choice saved,
            List<Locale> preferred,
            Set<Choice> approved,
            Set<Choice> completeResources) {
        if (saved != Choice.DEVICE && approved.contains(saved)) {
            return completeResources.contains(saved) ? saved.locale : Locale.ENGLISH;
        }
        for (Locale request : preferred) {
            // Mirror the Flutter device preference policy. A scriptless
            // Mainland China or Singapore preference may safely infer Hans;
            // do not infer from bare zh, other regions or explicit Hant.
            if ("zh".equals(request.getLanguage())) {
                boolean simplified = "Hans".equals(request.getScript())
                        || (request.getScript().isEmpty()
                        && ("CN".equals(request.getCountry()) || "SG".equals(request.getCountry())));
                if (simplified && approved.contains(Choice.SIMPLIFIED_CHINESE)) {
                    return completeResources.contains(Choice.SIMPLIFIED_CHINESE)
                            ? Choice.SIMPLIFIED_CHINESE.locale : Locale.ENGLISH;
                }
                continue;
            }
            for (Choice candidate : Choice.values()) {
                Locale locale = candidate.locale;
                if (locale == null || !approved.contains(candidate)) continue;
                if (locale.getLanguage().equals(request.getLanguage())
                        && (locale.getCountry().isEmpty()
                        || locale.getCountry().equals(request.getCountry()))
                        && (locale.getScript().isEmpty()
                        || locale.getScript().equals(request.getScript()))) {
                    return completeResources.contains(candidate) ? locale : Locale.ENGLISH;
                }
            }
        }
        return Locale.ENGLISH;
    }
}
