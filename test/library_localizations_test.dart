// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/audio_references_dialog.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/recording_removal.dart';

const _locales = [Locale('en'), Locale('es'), Locale('pt', 'BR')];
const _delegates = [
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];

Future<void> _reveal(
  WidgetTester tester,
  Finder finder, {
  Finder? scrollable,
}) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      90,
      scrollable: scrollable ?? find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  expect(finder.hitTestable(), findsOneWidget);
}

void main() {
  testWidgets(
    'audio reference dialog localizes action labels and never renames session or block identifiers',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 620));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      List<String> selected = [];
      for (final locale in _locales) {
        final copy = await AppLocalizations.delegate.load(locale);
        final actual = 'Session ⌘ ${locale.toLanguageTag()}';
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(locale),
            locale: locale,
            supportedLocales: _locales,
            localizationsDelegates: _delegates,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => AudioReferencesDialog(
                      title: 'Raw personal title',
                      references: AudioInUse(
                        {},
                        [
                          (id: 'editable-id', title: actual, imported: false),
                          (
                            id: 'protected-id',
                            title: 'Private imported copy',
                            imported: true,
                          ),
                        ],
                        kinds: {AudioReferenceKind.savedMix},
                        blocks: [
                          (
                            timelineTitle: null,
                            index: 2,
                            blockTitle: 'Raw preset',
                            recipe: 'opaque',
                          ),
                        ],
                      ),
                      editableIds: const {'editable-id'},
                      editSession: (id) async => selected.add(id),
                    ),
                  ),
                  child: const Text('Fixture'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Fixture'));
        await tester.pumpAndSettle();
        expect(find.text(copy.libraryAudioInUse), findsOneWidget);
        expect(
          find.text(copy.libraryAudioInUseHelp('Raw personal title')),
          findsOneWidget,
        );
        final scroll = find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(Scrollable),
            )
            .first;
        await _reveal(
          tester,
          find.text(copy.libraryProtectedImport),
          scrollable: scroll,
        );
        expect(find.text('Private imported copy'), findsOneWidget);
        await _reveal(
          tester,
          find.text(copy.libraryPresetReference(3, 'Raw preset')),
          scrollable: scroll,
        );
        await _reveal(
          tester,
          find.text(copy.libraryUseSavedMix),
          scrollable: scroll,
        );
        final edit = find.widgetWithText(TextButton, copy.libraryEditReference);
        await _reveal(tester, edit, scrollable: scroll);
        await tester.tap(edit);
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);
      }
      expect(selected, ['editable-id', 'editable-id', 'editable-id']);
    },
  );

  final isolated = Platform.environment['OCF_LOCALIZED_LIBRARY_FIXTURE'];
  testWidgets(
    'actual localized Library renames metadata, cancels protected deletion and deletes only confirmed standalone audio',
    (tester) async {
      expect(Platform.environment['XDG_DATA_HOME'], '$isolated/data');
      expect(Platform.environment['XDG_CONFIG_HOME'], '$isolated/config');
      final data = Directory('$isolated/data/ocf-preview');
      final media = Directory('${data.path}/media');
      // Use a short desktop fixture so it follows the real Library navigation,
      // while still exercising large-text menus and both confirmation actions.
      await tester.binding.setSurfaceSize(const Size(950, 750));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      for (final (i, locale) in _locales.indexed) {
        final copy = await AppLocalizations.delegate.load(locale);
        await tester.runAsync(() async {
          await media.create(recursive: true);
          final bytes = [91, i];
          final item = LocalAudio(
            sha256.convert(bytes).toString(),
            'wav',
            'Own title $i',
            MediaRole.ambience,
            1.0,
          );
          final audio = File('${media.path}/${item.key}')
            ..writeAsBytesSync(bytes);
          final metadata = File('${audio.path}.json')
            ..writeAsStringSync(jsonEncode(item.toJson()));
          final source = File('$isolated/untouched-$i.wav')
            ..writeAsBytesSync(bytes);
          final changedTitle = 'Renamed Ω $i';
          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey(locale),
              locale: locale,
              supportedLocales: _locales,
              localizationsDelegates: _delegates,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2)),
                child: child!,
              ),
              home: const ListeningPage(
                themeMode: ThemeMode.system,
                onThemeChanged: null,
              ),
            ),
          );
          final deadline = DateTime.now().add(const Duration(seconds: 6));
          final browse = find.widgetWithText(FilledButton, copy.browseOfficial);
          while (DateTime.now().isBefore(deadline)) {
            await Future<void>.delayed(const Duration(milliseconds: 25));
            await tester.pump();
            if (browse.evaluate().isNotEmpty &&
                tester.widget<FilledButton>(browse).onPressed != null)
              break;
          }
          expect(tester.widget<FilledButton>(browse).onPressed, isNotNull);
          await tester.tap(find.text(copy.tabLibrary).last);
          await tester.pumpAndSettle();
          expect(find.text(item.title), findsOneWidget);
          expect(find.text(copy.libraryRoleAmbience), findsOneWidget);
          Future<void> action(String title, String label) async {
            final options = find.byTooltip(copy.libraryRecordingOptions(title));
            await _reveal(tester, options);
            await tester.tap(options);
            await tester.pumpAndSettle();
            await tester.tap(find.text(label));
            await tester.pumpAndSettle();
          }

          Future<void> until(String step, bool Function() ready) async {
            for (var n = 0; n < 120; n++) {
              await Future<void>.delayed(const Duration(milliseconds: 12));
              await tester.pump();
              if (ready()) return;
            }
            fail('Library update did not finish: $step for $locale');
          }

          await action(item.title, copy.libraryRenameMenu);
          expect(find.text(copy.libraryRenameTitle), findsOneWidget);
          await tester.enterText(find.byType(TextField), changedTitle);
          await tester.pumpAndSettle();
          await tester.tap(
            find.widgetWithText(FilledButton, copy.libraryRenameAction),
          );
          await until(
            'rename',
            () =>
                (jsonDecode(metadata.readAsStringSync()) as Map)['title'] ==
                changedTitle,
          );
          await tester.pumpAndSettle();
          expect(audio.readAsBytesSync(), bytes);
          expect(
            jsonDecode(metadata.readAsStringSync())['title'],
            changedTitle,
          );
          await action(changedTitle, copy.libraryDeleteMenu);
          expect(
            find.text(copy.libraryDeleteWarning(changedTitle)),
            findsOneWidget,
          );
          await tester.tap(find.widgetWithText(TextButton, copy.cancel));
          await tester.pumpAndSettle();
          expect(audio.existsSync(), isTrue);

          final savedMix = MixDraft()..files[0] = item.key;
          await savedMix.save(data);
          await action(changedTitle, copy.libraryDeleteMenu);
          await tester.tap(
            find.widgetWithText(TextButton, copy.libraryRemoveTitle),
          );
          await until(
            'saved mix blocks removal',
            () => find.text(copy.libraryAudioInUse).evaluate().isNotEmpty,
          );
          expect(audio.readAsBytesSync(), bytes);
          expect(find.text(copy.libraryUseSavedMix), findsOneWidget);
          await tester.tap(find.widgetWithText(TextButton, copy.libraryDone));
          await tester.pumpAndSettle();
          savedMix.files[0] = null;
          await savedMix.save(data);

          await action(changedTitle, copy.libraryDeleteMenu);
          await tester.tap(
            find.widgetWithText(TextButton, copy.libraryRemoveTitle),
          );
          await until('confirmed deletion', () => !audio.existsSync());
          expect(source.readAsBytesSync(), bytes);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
        });
        expect(tester.takeException(), isNull);
      }
    },
    skip: isolated == null,
  );
}
