// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'custom_function_recipe.dart';
import 'personal_plan.dart';
import 'personal_takes.dart';

Never _invalid(String field) =>
    throw FormatException('Invalid custom function starter: $field.');

/// Exact neutral profile: all 58 ordinary bundled timing plans must match
/// after replacing only the three unique slot identities. The distinct
/// Energy Ball preparation profile cannot be substituted as a donor.
class CustomFunctionStarter {
  CustomFunctionStarter._(this.ref, this._sections, this._sharedPrompts);

  static const sourceSha256 =
      'fbd4553eab68d4988d7d77342c2fa47ef35e220cc15d05b6df0a26f624f7ce8c';
  static const starterId = 'ocf.starter.standard-personal-function';
  static const _slotNames = {
    'opener': 'opener',
    'function_body': 'body',
    'closer': 'closer',
  };

  factory CustomFunctionStarter.fromBundledCatalog(String source) {
    if (customFunctionDigest(source) != sourceSha256) {
      _invalid('unverified timing catalog');
    }
    // Existing exact catalog validation also checks all narration identities.
    final catalog = PersonalFunctionCatalog.decode(source);
    final decoded = jsonDecode(source) as Map<String, Object?>;
    final functions = decoded['functions'] as List<Object?>;
    String? normalized;
    var ordinaryCount = 0;
    var distinctCount = 0;
    final shared = <String>{};
    for (final raw in functions) {
      final row = raw as Map<String, Object?>;
      final slots = row['slots'] as Map<String, Object?>;
      final sections = row['sections'] as List<Object?>;
      final names = sections.map((s) => (s as Map<String, Object?>)['id']);
      if (names.contains('resonant-tuning') ||
          names.contains('guided-practice')) {
        distinctCount++;
        continue;
      }
      final slotKeys = {
        for (final e in _slotNames.entries) slots[e.key]: '@slot:' + e.value,
      };
      final transformed = <Map<String, Object?>>[];
      for (final rawSection in sections) {
        final section = rawSection as Map<String, Object?>;
        transformed.add({
          ...section,
          'events': [
            for (final rawEvent in section['events'] as List<Object?>)
              _neutralEvent(rawEvent as Map<String, Object?>, slotKeys, shared),
          ],
        });
      }
      final signature = customFunctionCanonicalJson(transformed);
      if (normalized != null && normalized != signature) {
        _invalid('ordinary starter structure mismatch');
      }
      normalized = signature;
      ordinaryCount++;
    }
    if (ordinaryCount != 58 || distinctCount != 1 || normalized == null) {
      _invalid('incomplete starter consensus');
    }
    final reference = CustomFunctionTemplateRef(
      id: starterId,
      version: 1,
      canonicalSourceRevision: decoded['upstreamCommit'] as String,
      digest: customFunctionDigest(
        customFunctionCanonicalJson({
          'catalogSha256': sourceSha256,
          'neutralSections': jsonDecode(normalized),
        }),
      ),
      locale: 'en-US',
    );
    return CustomFunctionStarter._(
      reference,
      normalized,
      Map.unmodifiable({
        for (final key in shared) key: catalog.prompts[key]!.identity(),
      }),
    );
  }

  static Map<String, Object?> _neutralEvent(
    Map<String, Object?> event,
    Map<Object?, String> slots,
    Set<String> shared,
  ) {
    final key = event['prompt'];
    if (key == null) return {...event};
    if (slots.containsKey(key)) return {...event, 'prompt': slots[key]};
    if (key is! String || !key.startsWith('hplus.shared.')) {
      _invalid('non-shared starter narration');
    }
    shared.add(key);
    return {...event};
  }

  final CustomFunctionTemplateRef ref;
  final String _sections;
  final Map<String, TakePrompt> _sharedPrompts;

  Set<String> get sharedPromptKeys => Set.unmodifiable(_sharedPrompts.keys);

  /// Exact prompt identities for the default full starter. Caller must
  /// independently verify each accepted recording's media before reporting
  /// it ready. A changed custom wording intentionally selects a new identity.
  Map<String, TakePrompt> requiredTakePrompts(CustomFunctionRecipe recipe) {
    final plan = materialize(recipe);
    return Map.unmodifiable({
      ..._sharedPrompts,
      for (final e in _slotNames.entries)
        plan.slots[e.key]!: personalPrompt(
          resource: plan.slots[e.key]!,
          locale: recipe.locale,
          sourceRevision: recipe
              .slots[CustomFunctionSlot.values.byName(e.value)]!
              .wordingSha256,
          wording:
              recipe.slots[CustomFunctionSlot.values.byName(e.value)]!.text,
        ),
    });
  }

  ({int ready, int total}) readiness(
    CustomFunctionRecipe recipe,
    Set<TakePrompt> verifiedTakes,
  ) {
    final required = requiredTakePrompts(recipe).values.toSet();
    return (
      ready: required.intersection(verifiedTakes).length,
      total: required.length,
    );
  }

  List<String> get sectionIds => List.unmodifiable(
    (jsonDecode(_sections) as List<Object?>).map(
      (section) => (section as Map<String, Object?>)['id'] as String,
    ),
  );

  /// In-memory timing/review plan only, never inserted into the official
  /// catalog or routed through its learning semantics.
  PersonalFunctionPlan materialize(CustomFunctionRecipe recipe) {
    if (!ref.matches(recipe.template)) _invalid('missing exact local starter');
    final uuid = recipe.id.substring('ocf.custom.'.length);
    final customKeys = {
      for (final slot in CustomFunctionSlot.values)
        slot.name: 'hplus.custom.' + uuid + '.' + slot.name,
    };
    final slotRefs = {
      for (final e in _slotNames.entries) e.key: customKeys[e.value]!,
    };
    final sections = jsonDecode(_sections) as List<Object?>;
    final materialized = <Map<String, Object?>>[];
    for (final raw in sections) {
      final section = raw as Map<String, Object?>;
      materialized.add({
        ...section,
        'events': [
          for (final rawEvent in section['events'] as List<Object?>)
            _materializeEvent(rawEvent as Map<String, Object?>, customKeys),
        ],
      });
    }
    return PersonalFunctionPlan.fromJson({
      'id': recipe.id,
      'title': recipe.title,
      'slots': slotRefs,
      'sections': materialized,
    });
  }

  static Map<String, Object?> _materializeEvent(
    Map<String, Object?> event,
    Map<String, String> keys,
  ) {
    final prompt = event['prompt'];
    if (prompt is String && prompt.startsWith('@slot:')) {
      final key = keys[prompt.substring('@slot:'.length)];
      if (key == null) _invalid('unknown starter slot');
      return {...event, 'prompt': key};
    }
    return {...event};
  }
}
