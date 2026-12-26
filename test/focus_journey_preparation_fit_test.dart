// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/focus_journey.dart';
import 'package:ocf_preview/focus_journey_setup.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/focus_journey_copy.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/official_focus_beds.dart';
import 'package:ocf_preview/template_preparation.dart';
import 'package:ocf_preview/timeline.dart';

int f(num seconds) => timelineFramesForSeconds(seconds.toDouble());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final short = LocalAudio(
    'a' * 64,
    'wav',
    'Short guide',
    MediaRole.narration,
    3.125,
  );
  final long = LocalAudio(
    'b' * 64,
    'flac',
    'Long guide',
    MediaRole.narration,
    12.75,
  );
  final recorded = LocalAudio(
    'c' * 64,
    'wav',
    'Recorded guide',
    MediaRole.narration,
    5.5,
  );

  late FocusJourneyBedCatalog catalog;
  late Map<String, LocalAudio> library;
  setUpAll(() async {
    final beds = await loadTimelineFocusBeds();
    catalog = FocusJourneyBedCatalog(beds);
    library = {
      for (final audio in [short, long, recorded]) audio.key: audio,
      for (final bed in beds)
        bed.key: LocalAudio(
          bed.sha,
          'flac',
          bed.title,
          MediaRole.signalBed,
          bed.seconds.toDouble(),
        ),
    };
  });
  PreparationStep step(PreparationPart part, {LocalAudio? audio, int? fixed}) =>
      PreparationStep(
        part: part,
        option: PreparationOption.full,
        mode: PreparationMode.guided,
        durationFrames: fixed,
        clips: [if (audio != null) PreparationClip(audioKey: audio.key)],
      );

  FocusJourneyDraft draft({int? fixed}) => FocusJourneyDraft(
    title: 'Fit to voice',
    preparation: PreparationPlan([
      for (final part in PreparationPart.values)
        if (part == PreparationPart.comfort)
          step(part, audio: fixed == null ? null : short, fixed: fixed)
        else if (part == PreparationPart.box)
          step(part, audio: short)
        else if (part == PreparationPart.relaxation)
          PreparationStep(
            part: part,
            option: PreparationOption.short,
            mode: PreparationMode.silent,
            durationFrames: f(8),
          )
        else
          PreparationStep(
            part: part,
            option: PreparationOption.off,
            mode: PreparationMode.omitted,
          ),
    ]),
    holds: [
      FocusJourneyHold(
        level: 10,
        durationFrames: f(60),
        bed: catalog.preferred(10),
      ),
    ],
  );

  Future<void> tap(WidgetTester t, Finder target) async {
    await t.ensureVisible(target);
    await t.pumpAndSettle();
    await t.tap(target);
    await t.pumpAndSettle();
  }

  testWidgets(
    'actual library/file/record selection fits, manual survives, reset and cold reopen retain exact review duration',
    (t) async {
      await t.binding.setSurfaceSize(const Size(720, 1100));
      addTearDown(() => t.binding.setSurfaceSize(null));
      FocusJourneyDraft? saved;
      FocusJourneyCompilation? reviewed;
      Future<void> show(FocusJourneyDraft initial) async {
        await t.pumpWidget(
          MaterialApp(
            home: FocusJourneySetupPage(
              initial: initial,
              catalog: catalog,
              library: library,
              onSaveDraft: (value) => saved = value,
              onContinue: (value) => reviewed = value,
              onPickAudio: (role) async {
                expect(role, MediaRole.narration);
                return (audio: short, library: library, shared: null);
              },
              onRecordLocal: (wanted) async => (
                step: step(wanted.part, audio: recorded, fixed: f(90)),
                library: library,
                shared: null,
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
      }

      final chooser = find.byKey(const ValueKey('prep-clip-body-comfort'));
      final field = find.byKey(
        const ValueKey('prep-duration-body-comfort-full-guided'),
      );
      final automatic = find.byKey(
        const ValueKey('prep-fitted-duration-body-comfort'),
      );
      final reset = find.byKey(
        const ValueKey('prep-fit-duration-body-comfort'),
      );
      Future<void> chooseLibrary(LocalAudio item) async {
        await tap(
          t,
          find.descendant(
            of: chooser,
            matching: find.widgetWithText(OutlinedButton, 'Library'),
          ),
        );
        await tap(t, find.widgetWithText(ListTile, item.title));
      }

      String textOf(Finder finder) => t.widget<Text>(finder).data!;
      String entered() =>
          t.widget<TextFormField>(field).controller?.text ??
          t
              .widget<EditableText>(
                find.descendant(of: field, matching: find.byType(EditableText)),
              )
              .controller
              .text;

      await show(draft());
      expect(textOf(automatic), 'Fit duration to voice');
      await chooseLibrary(long);
      expect(textOf(automatic), 'Fit duration to voice · 12.75 s');
      await tap(
        t,
        find.descendant(
          of: chooser,
          matching: find.widgetWithText(OutlinedButton, 'Choose file'),
        ),
      );
      expect(textOf(automatic), 'Fit duration to voice · 3.125 s');
      await t.ensureVisible(field);
      await t.enterText(field, '20');
      await t.pumpAndSettle();
      expect(reset, findsOneWidget);
      await chooseLibrary(long);
      expect(entered(), '20');
      await tap(t, find.byKey(const ValueKey('prep-record-body-comfort')));
      expect(entered(), '20');
      await tap(t, find.text('Save editable draft'));
      expect(saved!.preparation.steps.first.durationFrames, f(20));
      expect(
        saved!.preparation.steps.first.clips.single.audioKey,
        recorded.key,
      );

      // Old and intentionally fixed numbers remain exact after cold reopen.
      final reopened = FocusJourneyDraft.decode(saved!.encode());
      await t.pumpWidget(const SizedBox());
      await show(reopened);
      expect(entered(), '20');
      await tap(t, reset);
      expect(entered(), '');
      expect(textOf(automatic), 'Fit duration to voice · 5.5 s');
      await chooseLibrary(long);
      expect(textOf(automatic), 'Fit duration to voice · 12.75 s');
      await tap(t, find.text('Save editable draft'));
      expect(saved!.preparation.steps.first.durationFrames, isNull);
      expect(saved!.preparation.steps[2].durationFrames, f(8));
      final persisted = FocusJourneyDraft.decode(saved!.encode());
      await t.pumpWidget(const SizedBox());
      await show(persisted);
      expect(textOf(automatic), 'Fit duration to voice · 12.75 s');
      await tap(t, find.text('Review journey'));
      await tap(t, find.text('Continue with reviewed timeline'));
      expect(reviewed!.timeline.blocks.map((b) => b.fixedFrames), [
        f(12.75),
        f(3.125),
        f(8),
        f(60),
      ]);
      expect(reviewed!.stopFrame, f(83.875));
    },
  );

  test(
    'existing localized fit label is available in every supported locale',
    () {
      for (final locale in [
        const Locale('en'),
        const Locale('es'),
        const Locale('pt', 'BR'),
        const Locale('fr'),
        const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
      ]) {
        final copy = lookupAppLocalizations(locale);
        expect(
          FocusJourneyCopy(copy).label('fitDuration', 'missing'),
          copy.segFit,
        );
      }
    },
  );
}
