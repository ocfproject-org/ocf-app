// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/custom_function_recipe.dart';
import 'package:ocf_preview/custom_function_starter.dart';
import 'package:ocf_preview/personal_draft_catalog.dart';
import 'package:ocf_preview/personal_plan.dart';

const _revision = '0123456789abcdef0123456789abcdef01234567';

class _Bundle extends CachingAssetBundle {
  _Bundle(this.locale, Map<String, Object?> projection)
    : bytes = Uint8List.fromList(utf8.encode(jsonEncode(projection)));
  final String locale;
  Uint8List bytes;
  final loads = <String>[];

  PersonalDraftLoader loader() => PersonalDraftLoader(
    bundle: this,
    receipts: {
      locale: (
        sha256: sha256.convert(bytes).toString(),
        coreRevision: _revision,
      ),
    },
  );

  @override
  Future<ByteData> load(String key) async {
    loads.add(key);
    if (key != 'assets/personal/provisional/$locale.json') {
      throw StateError('Unexpected localized projection path');
    }
    return ByteData.sublistView(bytes);
  }
}

void main() {
  final source = File('assets/personal/en-US.json').readAsStringSync();
  final english = CustomFunctionStarter.fromBundledCatalog(source);
  final timing = PersonalFunctionCatalog.decode(source);
  final neutral = timing.functions
      .where((plan) => !plan.sections.contains('guided-practice'))
      .toList();

  Map<String, Object?> projection(String locale) => {
    'schema': 'ocf-app-personal-script-draft/v1',
    'locale': locale,
    'core_revision': _revision,
    'status': 'provisional',
    'production_authorized': false,
    'official_audio_available': false,
    'functions': [
      for (final plan in neutral)
        {
          'id': plan.id,
          'title': 'Synthetic ' + locale,
          'status': 'ready-for-text-preview',
          'events': [
            for (final event in plan.narratedEvents)
              {
                'event': event.id,
                'section': event.section,
                'key': event.key,
                'text': 'Synthetic $locale: ${event.key}',
                'locale': locale,
                'revision': customFunctionDigest(
                  'Synthetic $locale: ${event.key}',
                ),
              },
          ],
        },
    ],
  };

  CustomFunctionRecipe makeRecipe(CustomFunctionStarter starter) =>
      CustomFunctionRecipe.create(
        title: 'Synthetic custom',
        template: starter.ref,
        slots: {
          for (final slot in CustomFunctionSlot.values)
            slot: CustomFunctionWording(
              'Own ${starter.ref.locale}: ${slot.name}',
              [],
            ),
        },
        cues: [],
      );

  for (final locale in ['es', 'pt-BR', 'fr']) {
    test(
      'receipt verified synthetic $locale projection keeps all exact neutral timings',
      () async {
        final bundle = _Bundle(locale, projection(locale));
        final localized = await CustomFunctionStarter.fromAdmittedProjection(
          source,
          locale: locale,
          admittedLoader: bundle.loader(),
        );
        expect(bundle.loads, ['assets/personal/provisional/$locale.json']);
        expect(localized.ref.locale, locale);
        expect(localized.ref.digest, isNot(english.ref.digest));
        expect(localized.ref.canonicalSourceRevision, _revision);
        expect(localized.sectionIds, english.sectionIds);
        final recipe = makeRecipe(localized);
        final prompts = localized.recordingPrompts(recipe);
        expect(
          prompts.values.every((p) => p.identity.locale == locale),
          isTrue,
        );
        expect(
          prompts.values
              .where((p) => p.slot == null)
              .every(
                (p) =>
                    p.wording.startsWith('Synthetic $locale: ') &&
                    p.identity.wordingRevision ==
                        customFunctionDigest(p.wording),
              ),
          isTrue,
        );
        expect(
          prompts.values
              .where((p) => p.slot != null)
              .every((p) => p.wording.startsWith('Own $locale: ')),
          isTrue,
        );
        final template = localized.materialize(recipe);
        final en = english.materialize(makeRecipe(english));
        expect(
          template
              .place({for (final key in template.promptKeys) key: 2400})
              .map((p) => (p.event, p.start, p.end, p.gain)),
          en
              .place({for (final key in en.promptKeys) key: 2400})
              .map((p) => (p.event, p.start, p.end, p.gain)),
        );
        expect(() => english.materialize(recipe), throwsFormatException);
        expect(
          CustomFunctionRecipe.decode(recipe.encode()).template
              .matches(localized.ref),
          isTrue,
        );
        expect(
          localized
              .readiness(
                recipe,
                english.requiredTakePrompts(makeRecipe(english)).values.toSet(),
              )
              .ready,
          0,
        );
      },
    );
  }

  test('wrong receipt, missing counterpart, drift and unadmitted locale fail closed', () async {
    final bundle = _Bundle('es', projection('es'));
    final pinned = bundle.loader();
    bundle.bytes = Uint8List.fromList([...bundle.bytes, 32]);
    await expectLater(
      CustomFunctionStarter.fromAdmittedProjection(
        source,
        locale: 'es',
        admittedLoader: pinned,
      ),
      throwsA(isA<PersonalDraftUnavailable>()),
    );
    final missing = projection('fr');
    (missing['functions'] as List<Object?>).removeLast();
    await expectLater(
      CustomFunctionStarter.fromAdmittedProjection(
        source,
        locale: 'fr',
        admittedLoader: _Bundle('fr', missing).loader(),
      ),
      throwsFormatException,
    );
    final drift = projection('pt-BR');
    final first =
        (drift['functions'] as List<Object?>).first as Map<String, Object?>;
    final events = first['events'] as List<Object?>;
    (events.first as Map<String, Object?>)['section'] = 'unmatched';
    await expectLater(
      CustomFunctionStarter.fromAdmittedProjection(
        source,
        locale: 'pt-BR',
        admittedLoader: _Bundle('pt-BR', drift).loader(),
      ),
      throwsFormatException,
    );
    await expectLater(
      CustomFunctionStarter.fromAdmittedProjection(
        source,
        locale: 'fr',
        admittedLoader: const PersonalDraftLoader(),
      ),
      throwsFormatException,
    );
    await expectLater(
      CustomFunctionStarter.fromAdmittedProjection(
        source,
        locale: 'en-US',
        admittedLoader: const PersonalDraftLoader(),
      ),
      throwsFormatException,
    );
    expect(english.ref.locale, 'en-US');
  });
}
