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
import 'package:ocf_preview/personal_draft_catalog.dart';
import 'package:ocf_preview/personal_function_page.dart';
import 'package:ocf_preview/personal_plan.dart';
import 'package:ocf_preview/recording.dart';
import 'package:ocf_preview/shared_voice_setup.dart';

class _Bundle extends CachingAssetBundle {
  _Bundle(this.tag, Map<String, Object?> pack)
    : bytes = Uint8List.fromList(utf8.encode(jsonEncode(pack)));
  final String tag;
  final Uint8List bytes;

  @override
  Future<ByteData> load(String key) async {
    if (key != 'assets/personal/provisional/$tag.json') {
      throw StateError(key);
    }
    return ByteData.sublistView(bytes);
  }
}

void main() {
  final catalog = PersonalFunctionCatalog.decode(
    File('assets/personal/en-US.json').readAsStringSync(),
  );
  final plan = catalog.functions.singleWhere((p) => p.id == 'OCF-BOD-003');
  final opener = plan.slots['opener']!;
  for (final (locale, tag, title) in const [
    (Locale('en'), 'en-US', null),
    (Locale('es'), 'es', 'Función de prueba'),
    (Locale('pt', 'BR'), 'pt-BR', 'Função de teste'),
  ]) {
    testWidgets('Real guided recorder seeds the source locale name: $tag', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(430, 950));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final root = Directory.systemTemp.createTempSync('ocf-guided-name-');
      addTearDown(() => root.deleteSync(recursive: true));
      final library = ManagedLibrary(root);
      final engine = NativeEngine(independent: true);
      addTearDown(engine.dispose);
      final copy = lookupAppLocalizations(locale);
      final sourceRevision = 'a' * 40;
      final bundle = title == null ? null : _Bundle(tag, {
        'schema': 'ocf-app-personal-script-draft/v1',
        'locale': tag,
        'core_revision': sourceRevision,
        'status': 'provisional',
        'production_authorized': false,
        'official_audio_available': false,
        'functions': [
          {
            'id': plan.id,
            'title': title,
            'status': 'ready-for-text-preview',
            'events': [
              for (final event in plan.narratedEvents)
                {
                  'event': event.id,
                  'section': event.section,
                  'key': event.key,
                  'locale': tag,
                  'text': 'Synthetic $tag: ${event.key}',
                  'revision': sha256.convert(
                    utf8.encode('Synthetic $tag: ${event.key}'),
                  ).toString(),
                },
            ],
          },
        ],
      });
      final loader = bundle == null ? null : PersonalDraftLoader(
        bundle: bundle,
        receipts: {
          tag: (
            sha256: sha256.convert(bundle.bytes).toString(),
            coreRevision: sourceRevision,
          ),
        },
      );

      Widget app(Widget page) => MaterialApp(
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('es'), Locale('pt', 'BR')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: page,
      );

      Future<void> until(bool Function() ready) async {
        for (var i = 0; i < 160 && !ready(); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await tester.pump(const Duration(milliseconds: 30));
        }
        expect(ready(), isTrue,
          reason: tester.widgetList<Text>(find.byType(Text))
              .map((item) => item.data).whereType<String>().join(' | '));
      }

      Future<void> reveal(Finder target) async {
        for (var i = 0; i < 30 && target.hitTestable().evaluate().isEmpty; i++) {
          await tester.drag(find.byType(Scrollable).first, const Offset(0, -150));
          await tester.pumpAndSettle();
        }
        expect(target.hitTestable(), findsOneWidget);
      }

      await tester.runAsync(() async {
        final activeCatalog = loader == null
            ? catalog
            : (await loader.load(tag)).matchTiming(catalog);
        final expectedPrompt = activeCatalog.prompts[opener]!;
        await tester.pumpWidget(app(PersonalFunctionPage(
          library: library, engine: engine, editableDraftLoader: loader,
        )));
        await until(() => find.text(copy.pfSetupHelp).evaluate().isNotEmpty);
        await reveal(find.text(copy.pfTemplate));
        final openerTile = find.widgetWithText(ListTile, copy.pfOpener);
        await reveal(openerTile);
        await tester.tap(openerTile);
        await tester.pumpAndSettle();
        final record = find.widgetWithText(FilledButton, copy.pfOpenRecorder);
        await reveal(record);
        await tester.tap(record);
        await tester.pumpAndSettle();
        final personal = tester.widget<RecordingPage>(find.byType(RecordingPage));
        expect(personal.guided!.name, '${title ?? plan.title}: ${copy.pfOpener}');
        expect(personal.guided!.prompt, expectedPrompt.identity());
        expect(personal.guided!.wording, expectedPrompt.text);
        await tester.pumpWidget(const SizedBox.shrink());

        await tester.pumpWidget(app(Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => openSharedVoiceSetup(
                context, library, engine, draftLoader: loader,
              ),
              child: const Text('Open shared rehearsal'),
            ),
          ),
        )));
        await tester.tap(find.text('Open shared rehearsal'));
        await tester.pump();
        final shared = reusableVoicePrompts(activeCatalog).first;
        final next = find.widgetWithIcon(FilledButton, Icons.mic_none);
        await until(() => next.evaluate().isNotEmpty &&
            tester.widget<FilledButton>(next).onPressed != null);
        final page = tester.element(find.byType(SharedVoiceSetupPage));
        final expectedName = sharedVoiceDisplayLabel(page, shared, 1);
        await reveal(next);
        await tester.tap(next);
        await tester.pumpAndSettle();
        final guided = tester.widget<RecordingPage>(find.byType(RecordingPage));
        expect(guided.guided!.name, expectedName);
        expect(guided.guided!.prompt, shared.identity());
        expect(guided.guided!.wording, shared.text);
        if (tag == 'en-US') expect(expectedName, sharedVoiceLabel(shared));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }, skip: Platform.environment['OCF_TEST_NATIVE_LAYOUT'] != '1');
  }
}
