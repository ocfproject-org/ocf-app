// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
// Run only in an isolated Linux profile with the staged locale assets and
// native library, using the same opt-in as practice_native_morning_route_test.
// This test never records, plays, or saves audio.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/language_store.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/recording.dart';
import 'package:ocf_preview/practice_reader.dart';
import 'package:ocf_preview/web_backup.dart';
import 'package:ocf_preview/web_backup_store.dart';
import 'package:ocf_preview/welcome.dart';

class _WelcomeDismissed implements WelcomeStore {
  const _WelcomeDismissed();

  @override
  Future<bool> isDismissed() async => true;

  @override
  Future<void> dismiss() async {}
}

void main() {
  test('script keeps distinct official IDs with duplicate locale text and saved order', () {
    // The ordinary script builder is the same entry point that the native
    // recording route invokes. Synthetic translations here do not require
    // staging or admit a private locale payload.
    const a = 'public:p-e80ef2cef0e74d017e5c';
    const b = 'public:p-bdb961a5d38cb0821d1c';
    const personalId = 'custom:00000000-0000-4000-8000-000000000001';
    const archive = 'starter:letting-go:1';
    const personal = 'Personal wording Ω';
    final library = <String, Object?>{
      'nativeMorningAffirmations': [b, personalId, a, archive],
      'custom': [
        <String, Object?>{'id': personalId, 'text': personal},
      ],
    };
    final original = canonical(library);
    for (final (left, right, archived) in const [
      ('I feel calm', 'I am calm', 'Archived original.'),
      ('Siento calma.', 'Siento calma.', 'Archivo.'),
      ('Sinto calma.', 'Tenho calma.', 'Arquivo.'),
    ]) {
      final catalog = (
        categories: <String, String>{},
        lines: <JsonObject>[
          {'id': a, 'text': left},
          {'id': b, 'text': right},
          {'id': archive, 'text': archived, 'archived': true},
        ],
      );
      expect(morningAffirmationScript(library, catalog),
          [right, personal, left, archived].join('\n\n'));
      expect(nativeMorningAffirmations(library), [b, personalId, a, archive]);
      expect(canonical(library), original);
    }
  });

  final env = Platform.environment;
  final isolated =
      Platform.isLinux &&
      env['OCF_VERIFY_NATIVE_MORNING_ROUTE'] == '1' &&
      (env['XDG_DATA_HOME'] ?? '').startsWith('/tmp/ocf-real-morning.') &&
      (env['XDG_CONFIG_HOME'] ?? '').startsWith('/tmp/ocf-real-morning.');
  testWidgets(
    'real Morning recorder keeps repeated localized lines in exact saved ID order',
    (tester) async {
      final dispatcher = tester.binding.platformDispatcher;
      addTearDown(dispatcher.clearLocalesTestValue);
      await tester.binding.setSurfaceSize(const Size(480, 1180));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const personal = 'QA personal: á / ç 🧠';
      const archive = 'starter:letting-go:1';
      const spanishA = 'public:p-e80ef2cef0e74d017e5c';
      const spanishB = 'public:p-bdb961a5d38cb0821d1c';
      const brazilianA = 'public:p-1d55ec075d9e90fbb4bd';
      const brazilianB = 'public:p-1d2fa10f4090c5799eb9';
      late List<String> ids;
      late String savedRoot;
      await tester.runAsync(() async {
        savedRoot = (await ManagedLibrary.open()).root.path;
        final store = WebBackupStore(Directory(savedRoot));
        final custom = await store.saveCustomAffirmation(
          text: personal,
          category: 'calm',
        );
        // Reverse both duplicate pairs, with the personal line between each
        // in their respective locale. The English prompts prove ID identity.
        ids = [spanishB, brazilianB, custom, brazilianA, spanishA, archive];
        await store.saveRoutine([], [], affirmationDraft: ids);
      });

      Future<void> until(bool Function() done, String step) async {
        for (var i = 0; i < 120 && !done(); i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 30));
        }
        expect(done(), isTrue, reason: step);
      }

      Future<void> tap<T extends ButtonStyleButton>(String label) async {
        final button = find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate((child) => child is T),
        );
        await until(
          () =>
              button.evaluate().length == 1 &&
              tester.widget<T>(button).onPressed != null,
          label,
        );
        await tester.ensureVisible(button);
        await tester.pump();
        await tester.tap(button);
        await tester.pump(const Duration(milliseconds: 450));
      }

      const checks = [
        (
          Locale('es', 'MX'),
          Locale('es'),
          [
            'Siento calma.',
            'Me interesan los demás.',
            personal,
            'Me interesan las demás personas.',
            'Siento calma.',
            'Puedo cuestionar una creencia conocida sin juzgar a quien fui.',
          ],
        ),
        (
          Locale('pt', 'BR'),
          Locale('pt', 'BR'),
          [
            'Tenho calma.',
            'Tenho interesse pelas outras pessoas.',
            personal,
            'Tenho interesse pelas outras pessoas.',
            'Sinto calma.',
            'Posso questionar uma crença antiga sem julgar quem eu era.',
          ],
        ),
        (
          Locale('en'),
          Locale('en'),
          [
            'I am calm',
            'I am interested in others',
            personal,
            'I am interested in other people',
            'I feel calm',
            'I can question a familiar belief without judging my past self.',
          ],
        ),
      ];
      for (final (deviceLocale, appLocale, exactLines) in checks) {
        dispatcher.localesTestValue = [deviceLocale];
        final copy = await AppLocalizations.delegate.load(appLocale);
        late NativeEngine engine;
        await tester.pumpWidget(
          OcfPreview(
            languageChoices: OcfLanguage.values,
            welcome: const _WelcomeDismissed(),
            createEngine: () => engine = NativeEngine(),
          ),
        );
        await tap<OutlinedButton>(copy.myMorning);
        await tap<OutlinedButton>(copy.prRecord);
        await tap<FilledButton>(copy.atRecordVoice);
        final recorder = find.byType(RecordingPage);
        await until(
          () => recorder.evaluate().length == 1,
          'real recorder route',
        );
        final expected = exactLines.join('\n\n');
        expect(tester.widget<RecordingPage>(recorder).readingPrompt, expected);
        expect(find.text(expected).hitTestable(), findsOneWidget);
        expect(engine.state, PlaybackState.stopped);
        expect(find.text(copy.recRecordingLive), findsNothing);
        await tester.runAsync(() async {
          final store = WebBackupStore(Directory(savedRoot));
          expect(nativeMorningAffirmations(await store.load()), ids);
          expect(await ManagedLibrary(Directory(savedRoot)).list(), isEmpty);
        });
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 450));
        expect(tester.takeException(), isNull);
      }
    },
    skip: !isolated,
  );
}
