// SPDX-License-Identifier: Apache-2.0
package org.ocfproject.ocf.preview;

import java.nio.ByteBuffer;
import java.nio.charset.CharacterCodingException;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Locale;
import java.util.Set;

/** Locale selection only; callers select an isolated Resources context. */
final class OcfNotificationLocale {
    static final int MAX_CHOICE_BYTES = 40;

    enum Choice {
        DEVICE("device", null),
        ENGLISH("english", Locale.ENGLISH),
        SPANISH("spanish", Locale.forLanguageTag("es")),
        BRAZILIAN_PORTUGUESE("brazilianPortuguese", Locale.forLanguageTag("pt-BR"));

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
            name = StandardCharsets.UTF_8.newDecoder().decode(ByteBuffer.wrap(bytes))
                    .toString().trim();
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
