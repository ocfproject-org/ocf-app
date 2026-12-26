// SPDX-License-Identifier: Apache-2.0

final _priorityMarkedLatin = RegExp(
  r'[a-z][\u0300\u0301\u0302\u0303\u0308\u0327]+',
);

/// Search-only accent tolerance for reviewed Spanish, Brazilian Portuguese and French
/// titles/descriptions. Do not strip marks from other scripts, conflate ñ
/// with n, or use the result for display, spoken cues or recording keys.
String foldPriorityGuideSearch(String text, {bool french = false}) =>
    (french ? text.replaceAll(RegExp("[Œœ]"), "oe").replaceAll(RegExp("[Ææ]"), "ae") : text)
    .toLowerCase()
    .replaceAllMapped(_priorityMarkedLatin, (match) {
      final chars = match[0]!;
      return chars[0] == 'n' && chars.contains('\u0303') ? 'ñ' : chars[0];
    })
    .replaceAll(RegExp('[àáâãä]'), 'a')
    .replaceAll(RegExp('[èéêë]'), 'e')
    .replaceAll(RegExp('[ìíîï]'), 'i')
    .replaceAll(RegExp('[òóôõö]'), 'o')
    .replaceAll(RegExp('[ùúûü]'), 'u')
    .replaceAll('ç', 'c');
