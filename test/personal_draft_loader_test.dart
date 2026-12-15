// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/personal_draft_catalog.dart';
import 'package:ocf_preview/personal_function_page.dart';
import 'package:ocf_preview/personal_plan.dart';
import 'package:ocf_preview/personal_takes.dart';

final _revision = 'a' * 40;
const _key = 'hplus.testing.first';
const _first = 'Texto de prueba, primera instrucción.';
const _last = 'Texto de prueba, regreso.';

Map<String, Object?> _event(String id, String key, String words) => {
  'event': id,
  'section': id,
  'key': key,
  'locale': 'es',
  'text': words,
  'revision': sha256.convert(utf8.encode(words)).toString(),
};

Map<String, Object?> _catalog({String key = _key, String locale = 'es'}) => {
  'schema': 'ocf-app-personal-script-draft/v1',
  'locale': locale,
  'core_revision': _revision,
  'status': 'provisional',
  'production_authorized': false,
  'official_audio_available': false,
  'functions': [
    {
      'id': 'OCF-BOD-010',
      'title': 'Prueba A',
      'status': 'ready-for-text-preview',
      'events': [
        _event('opener', key, _first),
        _event('return', 'hplus.testing.return', _last),
      ],
    },
    {
      'id': 'OCF-FND-004',
      'title': 'Prueba B',
      'status': 'ready-for-text-preview',
      'events': [
        _event('body', 'hplus.testing.body', 'Segundo guion sintético.'),
      ],
    },
    {
      'id': 'OCF-EXP-007',
      'status': 'gated-external-cue',
      'command_id': 'OCF-CMD-FND-001-PRIMARY',
    },
  ],
};

class _OfflineBundle extends CachingAssetBundle {
  _OfflineBundle(Map<String, Object?> catalog)
    : data = Uint8List.fromList(utf8.encode(jsonEncode(catalog)));
  Uint8List data;
  final requested = <String>[];

  PersonalDraftLoader get loader => PersonalDraftLoader(
    bundle: this,
    receipts: {
      'es': (sha256: sha256.convert(data).toString(), coreRevision: _revision),
    },
  );

  @override
  Future<ByteData> load(String key) async {
    requested.add(key);
    if (key != 'assets/personal/provisional/es.json') {
      throw StateError('Unexpected load: $key');
    }
    return ByteData.sublistView(data);
  }
}

Matcher _reason(PersonalDraftFailure reason) => throwsA(
  isA<PersonalDraftUnavailable>().having((e) => e.reason, 'reason', reason),
);

void main() {
  test(
    'localized narration keeps exact authored timing and rejects drift',
    () async {
      final timing = PersonalFunctionCatalog.decode(
        File('assets/personal/en-US.json').readAsStringSync(),
      );
      final original = timing.functions.singleWhere(
        (plan) => plan.id == 'OCF-BOD-003',
      );
      final ordered = original.narratedEvents.toList();
      final root = _catalog();
      final spoken = [
        for (final event in ordered)
          _event(event.id, event.key, 'Texto de prueba: ${event.key}')
            ..['section'] = event.section,
      ];
      final gated = (root['functions'] as List).last;
      root['functions'] = [
        {
          'id': original.id,
          'title': 'Función de prueba',
          'status': 'ready-for-text-preview',
          'events': spoken,
        },
        gated,
      ];
      final draft = await _OfflineBundle(root).loader.load('es');
      final result = draft.matchTiming(timing, requestedId: original.id);
      final localized = result.functions.single;
      expect(localized.title, 'Función de prueba');
      expect(localized.id, original.id);
      expect(result.upstream, timing.upstream);
      expect(localized.slots, original.slots);
      expect(localized.narratedEvents, ordered);
      expect(
        result.prompts.values.every((prompt) => prompt.locale == 'es'),
        isTrue,
      );
      expect(
        timing.prompts.values.every((prompt) => prompt.locale == 'en-US'),
        isTrue,
      );
      final lengths = {for (final key in original.promptKeys) key: 2400};
      expect(localized.place(lengths), original.place(lengths));
      expect(
        () => draft.matchTiming(timing, requestedId: 'OCF-EXP-007'),
        _reason(PersonalDraftFailure.gatedReference),
      );
      spoken.first['section'] = 'unexpected-section';
      final drifted = await _OfflineBundle(root).loader.load('es');
      expect(
        () => drifted.matchTiming(timing, requestedId: original.id),
        _reason(PersonalDraftFailure.timingMismatch),
      );
    },
  );

  test(
    'shared prompt revision cannot differ even with a new asset receipt',
    () async {
      Map<String, Object?> fixture(String revision) {
        final draft = _catalog();
        final rows = draft['functions'] as List<Map<String, Object?>>;
        rows[1]['events'] = [
          _event('body', _key, _first)..['revision'] = revision,
        ];
        return draft;
      }

      final digest = sha256.convert(utf8.encode(_first)).toString();
      final accepted = await _OfflineBundle(fixture(digest)).loader.load('es');
      expect(
        accepted.require('OCF-BOD-010').events.first.prompt,
        same(accepted.require('OCF-FND-004').events.single.prompt),
      );
      await expectLater(
        _OfflineBundle(fixture('b' * 64)).loader.load('es'),
        _reason(PersonalDraftFailure.invalid),
      );
    },
  );

  test(
    'exact offline draft opens two stable IDs in source event order',
    () async {
      final bundle = _OfflineBundle(_catalog());
      final draft = await bundle.loader.load('es');
      expect(draft.require('OCF-BOD-010').events.map((e) => e.id), [
        'opener',
        'return',
      ]);
      expect(draft.require('OCF-FND-004').events.single.prompt.locale, 'es');
      expect(draft.require('OCF-BOD-010').events.first.prompt.text, _first);
      expect(
        () => draft.require('OCF-EXP-007'),
        _reason(PersonalDraftFailure.gatedReference),
      );
      expect(
        () => draft.require('OCF-FND-003'),
        _reason(PersonalDraftFailure.functionUnavailable),
      );
      await expectLater(
        bundle.loader.load('es-MX'),
        _reason(PersonalDraftFailure.notBundled),
      );
      await expectLater(
        bundle.loader.load('en-US'),
        _reason(PersonalDraftFailure.notBundled),
      );
      expect(bundle.requested, ['assets/personal/provisional/es.json']);
    },
  );

  test(
    'altered bytes, wrong language, held keys and unshipped locale fail closed',
    () async {
      final bundle = _OfflineBundle(_catalog());
      final loader = bundle.loader;
      bundle.data[0] = 32;
      await expectLater(
        loader.load('es'),
        _reason(PersonalDraftFailure.invalid),
      );
      await expectLater(
        _OfflineBundle(_catalog(locale: 'en-US')).loader.load('es'),
        _reason(PersonalDraftFailure.invalid),
      );
      for (final id in ['gateway', 'synccreation']) {
        await expectLater(
          _OfflineBundle(_catalog(key: 'hplus.optional.affirmation.$id')).loader
              .load('es'),
          _reason(PersonalDraftFailure.invalid),
        );
      }
      await expectLater(
        const PersonalDraftLoader().load('es'),
        _reason(PersonalDraftFailure.notBundled),
      );
    },
  );

  testWidgets(
    'normal entry opens exact Spanish preview and leaves English and takes unchanged',
    (tester) async {
      final root = Directory.systemTemp.createTempSync('ocf-draft-loader-');
      addTearDown(() => root.deleteSync(recursive: true));
      final engine = NativeEngine();
      addTearDown(engine.dispose);
      final media = LocalAudio(
        'e' * 64,
        'wav',
        'Fixture',
        MediaRole.narration,
        1,
      );
      final folder = Directory('${root.path}/media')..createSync();
      File('${folder.path}/${media.key}')
          .writeAsStringSync('synthetic inert test marker');
      File('${folder.path}/${media.key}.json')
          .writeAsStringSync(jsonEncode(media.toJson()));
      final bundle = _OfflineBundle(_catalog());
      final loader = bundle.loader;
      final catalog = await loader.load('es');
      final exactTake = catalog
          .require('OCF-BOD-010')
          .events
          .first
          .prompt
          .identity();
      await tester.runAsync(() async {
        final index = PersonalTakeIndex(root);
        await index.accept(exactTake, media);
        final other = catalog
            .require('OCF-FND-004')
            .events
            .single
            .prompt
            .identity();
        await index.accept((
          resource: other.resource,
          locale: 'en-US',
          sourceRevision: other.sourceRevision,
          wordingRevision: other.wordingRevision,
        ), media);
      });
      final index = File('${root.path}/personal-accepted-takes.json');
      final before = index.readAsBytesSync();

      Future<void> show(String language) async {
        await tester.runAsync(() async {
          await tester.pumpWidget(
            MaterialApp(
              locale: Locale(language),
              supportedLocales: const [Locale('en'), Locale('es')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: PersonalFunctionPage(
                engine: engine,
                library: ManagedLibrary(root),
                draftLoader: loader,
              ),
            ),
          );
          for (var i = 0; i < 45; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 8));
            await tester.pump();
          }
        });
        await tester.pumpAndSettle();
      }

      await show('es');
      expect(find.text(_first), findsOneWidget);
      expect(
        tester.getTopLeft(find.text(_first)).dy,
        lessThan(tester.getTopLeft(find.text(_last)).dy),
      );
      expect(find.text('opener · Saved take'), findsOneWidget);
      final select = tester.widget<DropdownButton<String>>(
        find.byType(DropdownButton<String>),
      );
      select.onChanged!('OCF-FND-004');
      await tester.pumpAndSettle();
      expect(find.text('Segundo guion sintético.'), findsOneWidget);
      expect(find.textContaining('Saved take'), findsNothing);
      select.onChanged!('OCF-EXP-007');
      await tester.pumpAndSettle();
      expect(find.textContaining('OCF-CMD-FND-001-PRIMARY'), findsOneWidget);
      expect(find.text(_first), findsNothing);
      final reads = bundle.requested.length;

      await show('en');
      expect(find.textContaining('Provisional text only'), findsNothing);
      expect(find.text('My Comfort'), findsOneWidget);
      expect(bundle.requested.length, reads);
      expect(index.readAsBytesSync(), before);
    },
    skip: Platform.environment['OCF_TEST_PERSONAL_DRAFT_UI'] != '1',
  );
}
