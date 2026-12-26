// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/audio_source_chooser.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/level_slider.dart';
import 'package:ocf_preview/library_action_issue.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/quick_play.dart';

class _DecodedLease extends QuickPlayFileLease {
  _DecodedLease(String title)
    : super.readOnly(
        LocalAudio('', 'wav', title, MediaRole.completeRecording, 2),
        '/synthetic-decoded.wav',
      );
  int closes = 0;
  @override
  Future<void> close() async => closes++;
}

void main() {
  for (final locale in const [
    Locale('en'),
    Locale('es'),
    Locale('pt', 'BR'),
    Locale('fr'),
  ]) {
    testWidgets(
      'selected audio label and adjacent layer gains are retained at narrow width ($locale)',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(350, 1000));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final copy = lookupAppLocalizations(locale);
        final source = _DecodedLease('selected-primary.m4a');
        final background = _DecodedLease('selected-background.m4a');
        final focus = LocalAudio(
          'a' * 64,
          'flac',
          'Synthetic Focus preset',
          MediaRole.signalBed,
          60,
        );
        var calls = 0;
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: QuickPlayPage(
              media: const [],
              focusPicker: (choose) => TextButton(
                onPressed: () => choose(focus),
                child: const Text('Fixture Focus 10'),
              ),
              pickExternalAudio: () async => switch (calls++) {
                0 => source,
                1 => background,
                2 => null,
                _ => throw const LibraryActionException(
                  LibraryActionIssue.unsupportedEncoding,
                  'private decoder detail',
                ),
              },
            ),
          ),
        );
        final primaryChooser = find.byKey(
          const ValueKey('quick-primary-source'),
        );
        final backgroundChooser = find.byKey(
          const ValueKey('quick-background-source'),
        );
        final primaryLevel = find.byKey(const ValueKey('quick-primary-level'));
        final backgroundLevel = find.byKey(
          const ValueKey('quick-background-level'),
        );
        Finder action(Finder chooser, String text) => find.descendant(
          of: chooser,
          matching: find.widgetWithText(OutlinedButton, text),
        );
        Future<void> tap(Finder target) async {
          await tester.ensureVisible(target);
          await tester.tap(target);
          await tester.pumpAndSettle();
        }

        AudioSourceChoice<Object>? selection(Finder target) =>
            tester.widget<AudioSourceChooser<Object>>(target).selection;
        await tap(action(primaryChooser, copy.audioSourceChooseFile));
        expect(selection(primaryChooser)?.title, source.audio.title);
        expect(selection(primaryChooser)?.kind, AudioSourceKind.file);
        expect(
          find.descendant(
            of: primaryChooser,
            matching: find.text(source.audio.title),
          ),
          findsOneWidget,
        );
        expect(
          primaryLevel,
          findsNothing,
        ); // No separate primary gain without background.
        await tap(action(backgroundChooser, copy.audioSourceChooseFile));
        expect(selection(backgroundChooser)?.title, background.audio.title);
        expect(selection(backgroundChooser)?.kind, AudioSourceKind.file);
        expect(
          find.descendant(
            of: backgroundChooser,
            matching: find.text(background.audio.title),
          ),
          findsOneWidget,
        );
        expect(
          tester.widget<LevelSlider>(primaryLevel).label,
          copy.quickSourceVolume,
        );
        expect(
          tester.widget<LevelSlider>(backgroundLevel).label,
          copy.quickBackgroundVolume,
        );
        void order() {
          final sourceEnd = tester.getBottomLeft(primaryChooser).dy;
          final sourceGain = tester.getTopLeft(primaryLevel).dy;
          final backgroundStart = tester.getTopLeft(backgroundChooser).dy;
          final backgroundEnd = tester.getBottomLeft(backgroundChooser).dy;
          final backgroundGain = tester.getTopLeft(backgroundLevel).dy;
          expect(sourceGain - sourceEnd, inInclusiveRange(0, 45));
          expect(backgroundStart, greaterThan(sourceGain));
          expect(backgroundGain - backgroundEnd, inInclusiveRange(0, 45));
        }

        order();
        tester.widget<LevelSlider>(primaryLevel).onChanged!(.33);
        tester.widget<LevelSlider>(backgroundLevel).onChanged!(.62);
        await tester.pump();
        await tap(
          action(backgroundChooser, copy.audioSourceChooseFile),
        ); // Cancel.
        expect(selection(backgroundChooser)?.value, same(background));
        await tap(
          action(backgroundChooser, copy.audioSourceChooseFile),
        ); // Decode rejected.
        expect(selection(backgroundChooser)?.value, same(background));
        expect(
          find.descendant(
            of: backgroundChooser,
            matching: find.text(copy.libraryUnsupportedEncoding),
          ),
          findsOneWidget,
        );
        expect(find.text('private decoder detail'), findsNothing);
        expect(tester.widget<LevelSlider>(backgroundLevel).value, .62);
        await tester.scrollUntilVisible(
          primaryLevel,
          -150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(tester.widget<LevelSlider>(primaryLevel).value, .33);
        expect(background.closes, 0);
        await tester.drag(find.byType(ListView).first, const Offset(0, 900));
        await tester.pumpAndSettle();
        await tap(action(primaryChooser, copy.audioSourcePresets));
        await tap(find.text('Fixture Focus 10'));
        expect(selection(primaryChooser)?.kind, AudioSourceKind.preset);
        expect(
          tester.widget<LevelSlider>(primaryLevel).label,
          copy.quickFocusBedVolume,
        );
        expect(tester.widget<LevelSlider>(primaryLevel).value, .33);
        order();
        expect(source.closes, 1);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        expect(background.closes, 1);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
