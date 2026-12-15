// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/personal_takes.dart';
import 'package:ocf_preview/personal_draft_catalog.dart';
import 'package:ocf_preview/personal_function_page.dart';
import 'package:ocf_preview/personal_plan.dart';
import 'package:ocf_preview/recording.dart';

const _locales = [Locale('en'), Locale('es'), Locale('pt', 'BR')];

Widget _host(Locale locale, Widget home) => MaterialApp(
  locale: locale,
  supportedLocales: _locales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(textScaler: const TextScaler.linear(2)),
    child: child!,
  ),
  home: home,
);

void main() {
  testWidgets(
    'Spanish candidate uses the normal editor and guided recorder without English prompts',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final root = Directory.systemTemp.createTempSync('ocf-personal-locale-');
      addTearDown(() => root.deleteSync(recursive: true));
      final engine = NativeEngine();
      addTearDown(engine.dispose);
      final catalog = PersonalFunctionCatalog.decode(
        File('assets/personal/en-US.json').readAsStringSync(),
      );
      final plan = catalog.functions.firstWhere((p) => p.id == 'OCF-BOD-003');
      final openerKey = plan.slots['opener']!;
      final openerText = List.filled(
        24,
        'Este es el inicio exacto de la prueba.',
      ).join(' ');
      final packFile =
          Platform.environment['OCF_TEST_FULL_SPANISH_PERSONAL_PACK'];
      final packBytes = packFile == null
          ? null
          : File(packFile).readAsBytesSync();
      final pack = packBytes == null
          ? null
          : jsonDecode(utf8.decode(packBytes)) as Map<String, Object?>;
      final coreRevision = pack == null
          ? 'a' * 40
          : pack['core_revision']! as String;
      final bundle = _ScriptBundle(
        pack ??
            {
              'schema': 'ocf-app-personal-script-draft/v1',
              'locale': 'es',
              'core_revision': coreRevision,
              'status': 'provisional',
              'production_authorized': false,
              'official_audio_available': false,
              'functions': [
                {
                  'id': plan.id,
                  'title': 'Función de prueba',
                  'status': 'ready-for-text-preview',
                  'events': [
                    for (final step in plan.narratedEvents)
                      {
                        'event': step.id,
                        'section': step.section,
                        'key': step.key,
                        'locale': 'es',
                        'text': step.key == openerKey
                            ? openerText
                            : 'Prueba: ${step.key}',
                        'revision': sha256
                            .convert(
                              utf8.encode(
                                step.key == openerKey
                                    ? openerText
                                    : 'Prueba: ${step.key}',
                              ),
                            )
                            .toString(),
                      },
                  ],
                },
              ],
            },
      );
      final loader = PersonalDraftLoader(
        bundle: bundle,
        receipts: {
          'es': (
            sha256: sha256.convert(bundle.bytes).toString(),
            coreRevision: coreRevision,
          ),
        },
      );
      final copy = await AppLocalizations.delegate.load(const Locale('es'));
      await tester.runAsync(() async {
        final check = await loader.load('es');
        final candidate = check.matchTiming(catalog);
        expect(candidate.functions.length, pack == null ? 1 : 58);
        final exact = candidate.functions.firstWhere(
          (item) => item.id == plan.id,
        );
        final expected = candidate.prompts[openerKey]!;
        final sourceEvents = check.require(plan.id).events;
        expect(
          sourceEvents.firstWhere((e) => e.prompt.key == openerKey).prompt,
          same(expected),
        );
        if (pack != null) {
          expect(expected.text, isNot(openerText));
          expect(
            candidate.prompts.values.every((prompt) => prompt.locale == 'es'),
            isTrue,
          );
          expect(
            check.unavailable['OCF-EXP-007']!.reason,
            PersonalDraftFailure.gatedReference,
          );
        }
        await tester.pumpWidget(
          _host(
            const Locale('es'),
            PersonalFunctionPage(
              library: ManagedLibrary(root),
              engine: engine,
              editableDraftLoader: loader,
            ),
          ),
        );
        for (
          var n = 0;
          n < 80 && find.text(copy.pfSetupHelp).evaluate().isEmpty;
          n++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump();
        }
        await _reveal(tester, find.text(copy.pfTemplate));
        expect(find.text(exact.title), findsWidgets);
        final opener = find.widgetWithText(ListTile, copy.pfOpener);
        await _reveal(tester, opener);
        await tester.tap(opener);
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          expected.text,
        );
        final record = find.widgetWithText(FilledButton, copy.pfOpenRecorder);
        expect(record.hitTestable(), findsOneWidget);
        await tester.tap(record);
        await tester.pumpAndSettle();
        final page = tester.widget<RecordingPage>(find.byType(RecordingPage));
        expect(page.guided!.wording, expected.text);
        expect(page.guided!.prompt.locale, 'es');
        expect(page.guided!.prompt.resource, openerKey);
        expect(find.text(catalog.prompts[openerKey]!.text), findsNothing);
        if (Platform.environment['OCF_TEST_SPANISH_SYNTHETIC_CAPTURE'] == '1') {
          expect(pack, isNotNull);
          expect(
            Platform.environment['PULSE_SERVER'],
            startsWith('unix:/tmp/ocf-es-full.'),
          );
          expect(Platform.environment['PULSE_SOURCE'], 'ocf_mic.monitor');
          Future<void> until(bool Function() check, String step) async {
            for (var i = 0; i < 260 && !check(); i++) {
              await Future<void>.delayed(const Duration(milliseconds: 20));
              await tester.pump(const Duration(milliseconds: 30));
            }
            expect(
              check(),
              isTrue,
              reason:
                  '$step | ' +
                  tester
                      .widgetList<Text>(find.byType(Text))
                      .map((w) => w.data)
                      .whereType<String>()
                      .join(' | '),
            );
          }

          Future<void> press(String words) async {
            final button = find.ancestor(
              of: find.text(words),
              matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
            );
            await until(
              () =>
                  button.evaluate().length == 1 &&
                  tester.widget<ButtonStyleButton>(button).onPressed != null,
              words,
            );
            await tester.ensureVisible(button);
            await tester.pump();
            expect(button.hitTestable(), findsOneWidget);
            await tester.tap(button);
            await tester.pump();
          }

          await press(copy.recRecord);
          await until(
            () => find.text(copy.recRecordingLive).evaluate().isNotEmpty,
            'native recording started',
          );
          await Future<void>.delayed(const Duration(milliseconds: 2600));
          await press(copy.recStop);
          await tester.pump(const Duration(milliseconds: 450));
          await press(copy.recAudition);
          await until(
            () => engine.trackElapsed > 0.1,
            'native audition advanced',
          );
          await until(
            () => engine.trackCompleted,
            'native audition reached EOF',
          );
          await press(copy.recAccept);
          await until(
            () => find.byType(RecordingPage).evaluate().isEmpty,
            'accepted take returned to setup',
          );
          final saved = await PersonalTakeIndex(root).entries();
          expect(saved.keys.single, expected.identity());
          expect(saved.keys.single.locale, 'es');
          final audio = (await page.library.list()).single;
          expect(audio.key, saved.values.single.audio);
          expect(audio.role, MediaRole.narration);
          expect(audio.seconds, greaterThan(0.5));
          expect(audio.sha256, hasLength(64));
          expect(saved[catalog.prompts[openerKey]!.identity()], isNull);
        } else {
          expect(root.listSync(), isEmpty);
        }
        expect(tester.takeException(), isNull);
      });
    },
    skip: Platform.environment['OCF_TEST_PERSONAL_ASSEMBLY_LOCALES'] != '1',
  );

  for (final (locale, heading, hint, empty) in const [
    (
      Locale('en'),
      'Choose a function',
      'Search functions',
      'No matching functions',
    ),
    (
      Locale('es'),
      'Elegir una función',
      'Buscar funciones',
      'No hay funciones que coincidan',
    ),
    (
      Locale('pt', 'BR'),
      'Escolher uma função',
      'Buscar funções',
      'Nenhuma função encontrada',
    ),
  ]) {
    testWidgets(
      'chooser displays $locale chrome and returns original identity',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 620));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final catalog = PersonalFunctionCatalog.decode(
          File('assets/personal/en-US.json').readAsStringSync(),
        );
        final original = catalog.functions.singleWhere(
          (f) => f.id == 'OCF-EXP-007',
        );
        PersonalFunctionPlan? selected;
        await tester.pumpWidget(
          _host(
            locale,
            Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    selected = await Navigator.of(context)
                        .push<PersonalFunctionPlan>(
                          MaterialPageRoute(
                            builder: (_) => PersonalFunctionPicker(
                              functions: catalog.functions,
                              selectedId: 'OCF-BOD-003',
                            ),
                          ),
                        );
                  },
                  child: const Text('Go'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Go'));
        await tester.pumpAndSettle();
        expect(find.text(heading), findsOneWidget);
        expect(find.text(hint), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'missing-id');
        await tester.pumpAndSettle();
        expect(find.text(empty), findsOneWidget);
        await tester.enterText(find.byType(TextField), ' ocf-exp-007 ');
        await tester.pumpAndSettle();
        await tester.tap(find.text(original.title));
        await tester.pumpAndSettle();
        expect(selected, same(original));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'English normal setup hands the exact edited script and identity to the recorder without recording',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final root = Directory.systemTemp.createTempSync('ocf-personal-locale-');
      addTearDown(() => root.deleteSync(recursive: true));
      final engine = NativeEngine();
      addTearDown(engine.dispose);
      final catalog = PersonalFunctionCatalog.decode(
        File('assets/personal/en-US.json').readAsStringSync(),
      );
      final starter = catalog.functions.singleWhere(
        (f) => f.id == 'OCF-BOD-003',
      );
      final prompt = catalog.prompts[starter.slots['opener']]!;
      await tester.runAsync(() async {
        await tester.pumpWidget(
          _host(
            const Locale('en'),
            PersonalFunctionPage(library: ManagedLibrary(root), engine: engine),
          ),
        );
        for (
          var n = 0;
          n < 80 && find.text('Function template').evaluate().isEmpty;
          n++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump();
        }
        expect(find.text('Personal Function'), findsOneWidget);
        expect(find.text('Function template'), findsOneWidget);
        final name = find.widgetWithText(TextField, 'Session name');
        await tester.scrollUntilVisible(
          name,
          88,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          tester.widget<TextField>(name).controller!.text,
          'My ${starter.title}',
        );
        final opener = find.widgetWithText(ListTile, 'Function opener');
        await _reveal(tester, opener);
        await tester.tap(opener);
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          prompt.text,
        );
        const edited = 'Synthetic wording Ω — preserve exact UTF-8.';
        await tester.enterText(find.byType(TextField), edited);
        tester.testTextInput.hide();
        final record = find.widgetWithText(FilledButton, 'Open recorder');
        await _reveal(tester, record);
        await tester.tap(record);
        await tester.pumpAndSettle();
        final next = tester.widget<RecordingPage>(find.byType(RecordingPage));
        expect(next.guided!.name, '${starter.title}: Function opener');
        expect(next.guided!.wording, edited);
        expect(next.guided!.prompt, prompt.identity(edited));
        expect(find.text(edited), findsOneWidget);
        expect(root.listSync(), isEmpty);
        expect(tester.takeException(), isNull);
      });
    },
    skip: Platform.environment['OCF_TEST_PERSONAL_ASSEMBLY_LOCALES'] != '1',
  );
}

Future<void> _reveal(WidgetTester tester, Finder target) async {
  for (var n = 0; n < 30 && target.hitTestable().evaluate().isEmpty; n++) {
    await tester.drag(find.byType(ListView).first, const Offset(0, -125));
    await tester.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget);
}

class _ScriptBundle extends CachingAssetBundle {
  _ScriptBundle(Map<String, Object?> value)
    : bytes = Uint8List.fromList(utf8.encode(jsonEncode(value)));

  final Uint8List bytes;

  @override
  Future<ByteData> load(String key) async {
    if (key != 'assets/personal/provisional/es.json') throw StateError(key);
    return ByteData.sublistView(bytes);
  }
}
