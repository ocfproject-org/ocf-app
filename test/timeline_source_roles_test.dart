// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/audio_source_chooser.dart';
import 'package:ocf_preview/l10n/timeline_options_copy.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/personal_takes.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_page.dart';

class _Library extends ManagedLibrary {
  _Library(super.root, this.items);
  final List<LocalAudio> items;
  @override
  Future<List<LocalAudio>> list() async => items;
}

Future<void> _wait(WidgetTester tester, bool Function() condition) async {
  final deadline = Stopwatch()..start();
  while (!condition() && deadline.elapsed < const Duration(seconds: 5)) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(condition(), isTrue);
}

Future<void> _tap(WidgetTester tester, Finder item) async {
  await tester.ensureVisible(item);
  await tester.tap(item);
  await tester.pumpAndSettle();
}

void main() {
  for (final locale in const [
    Locale('en'),
    Locale('es'),
    Locale('pt', 'BR'),
    Locale('fr'),
  ]) {
    testWidgets(
      'block menus filter all roles and preserve old selections ($locale)',
      (tester) async {
        final root = Directory.systemTemp.createTempSync('ocf-timeline-roles-');
        addTearDown(() => root.deleteSync(recursive: true));
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(650, 2400);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final bed = LocalAudio(
          'a' * 64,
          'wav',
          'Synthetic signal bed',
          MediaRole.signalBed,
          60,
        );
        final ambience = LocalAudio(
          'b' * 64,
          'wav',
          'Synthetic ambience',
          MediaRole.ambience,
          4,
        );
        final narrator = LocalAudio(
          'c' * 64,
          'wav',
          'Synthetic narration',
          MediaRole.narration,
          4,
        );
        final affirmation = LocalAudio(
          'd' * 64,
          'wav',
          'Synthetic affirmation',
          MediaRole.affirmation,
          3,
        );
        final complete = LocalAudio(
          'e' * 64,
          'wav',
          'Synthetic complete recording',
          MediaRole.completeRecording,
          60,
        );
        final take = LocalAudio(
          'f' * 64,
          'wav',
          'Synthetic template take',
          MediaRole.narration,
          3,
          null,
          null,
          MediaOrigin.templateTake,
        );
        final oldTake = LocalAudio(
          '1' * 64,
          'wav',
          'Synthetic old accepted take',
          MediaRole.narration,
          3,
        );
        final items = [
          bed,
          ambience,
          narrator,
          affirmation,
          complete,
          take,
          oldTake,
        ];
        final store = TimelineStore(root);
        final library = _Library(root, items);
        final legacy = SessionTimeline(
          title: 'Saved fixture',
          blocks: [
            SessionSegment(
              title: 'Legacy block',
              bedKey: complete.key,
              voices: [SegmentVoice(ambience.key, 0, .7)],
              fixedFrames: 12 * timelineRate,
            ),
          ],
        );
        await tester.runAsync(() async {
          await PersonalTakeIndex(root).accept(
            personalPrompt(
              resource: 'hplus.synthetic.test',
              locale: 'en-US',
              sourceRevision: '2' * 64,
              wording: 'Synthetic fixture',
            ),
            oldTake,
          );
          await store.write(legacy, []);
        });
        final copy = await AppLocalizations.delegate.load(locale);
        final options = TimelineOptionsCopy(locale.toLanguageTag());
        Finder chooser(String label) => find.byWidgetPredicate((widget) =>
          widget is AudioSourceChooser<({String key, int? focus})> &&
          widget.label == label);
        final bedMenu = chooser(copy.segBed);
        final voiceMenu = chooser(copy.segVoice(1));
        Finder libraryButton(Finder control) => find.descendant(
          of:control,matching:find.widgetWithText(OutlinedButton,copy.audioSourceLibrary));
        Finder dialogAudio(String title) => find.descendant(
          of:find.byType(AlertDialog),matching:find.text(title));
        Future<void> dismissDialog() => _tap(tester,find.descendant(
          of:find.byType(AlertDialog),matching:find.text(copy.cancel)));
        final edit = find.byTooltip(options.timelineEditBlock(1));
        final saveBlock = find.text(copy.segSave);
        final saveTimeline = find.text(copy.timelineSave);

        Future<void> mount() async {
          await tester.pumpWidget(
            MaterialApp(
              locale: locale,
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              home: TimelinePage(
                library: library,
                media: items,
                loadFocusBeds: () async => [],
              ),
            ),
          );
          await _wait(tester, () => edit.evaluate().isNotEmpty);
          await tester.pumpAndSettle();
        }

        Future<void> open() async {
          await _tap(tester, edit);
          await _wait(tester, () => voiceMenu.evaluate().isNotEmpty);
          // The accepted-take index is read asynchronously before new voices
          // are offered. Observe the actual eligible menu, not a fixed delay.
          await _wait(tester, () {
            final menu = tester.widget<AudioSourceChooser<({String key, int? focus})>>(voiceMenu);
            return menu.enabled && menu.libraryChoices.isNotEmpty;
          });
          await tester.pumpAndSettle();
        }

        Future<void> save() async {
          await _tap(tester, saveBlock);
          await _wait(tester, () => saveTimeline.evaluate().isNotEmpty);
          await tester.ensureVisible(saveTimeline);
          await tester.runAsync(() async => tester.tap(saveTimeline));
          await _wait(
            tester,
            () => find.text(copy.timelineDraftSaved).evaluate().isNotEmpty,
          );
          await tester.pumpAndSettle();
        }

        await mount();
        await open();
        // Old inappropriate roles remain visibly selected rather than being
        // silently reset or offered to other blocks as new valid sources.
        expect(
          find.text('${complete.title} · ${copy.libraryRoleComplete}'),
          findsOneWidget,
        );
        expect(
          find.text('${ambience.title} · ${copy.libraryRoleAmbience}'),
          findsOneWidget,
        );
        Finder gain(String label) => find.byWidgetPredicate((widget) =>
            widget is Semantics && widget.properties.label == label);
        expect(tester.getTopLeft(gain(copy.segBedVolume)).dy-
            tester.getBottomLeft(bedMenu).dy,inInclusiveRange(0,12));
        expect(tester.getTopLeft(gain(copy.segVoiceVolume(1))).dy-
            tester.getBottomLeft(voiceMenu).dy,inInclusiveRange(0,12));
        await _tap(tester, libraryButton(bedMenu));
        expect(dialogAudio(bed.title).hitTestable(), findsOneWidget);
        expect(dialogAudio(ambience.title).hitTestable(), findsOneWidget);
        for (final excluded in [narrator, affirmation, take, oldTake]) {
          expect(dialogAudio(excluded.title).hitTestable(), findsNothing);
        }
        await dismissDialog();
        await _tap(tester, libraryButton(voiceMenu));
        expect(dialogAudio(narrator.title).hitTestable(), findsOneWidget);
        expect(dialogAudio(affirmation.title).hitTestable(), findsOneWidget);
        for (final excluded in [bed, ambience, complete, take, oldTake]) {
          expect(dialogAudio(excluded.title).hitTestable(), findsNothing);
        }
        await dismissDialog();
        // Unrelated edit and save preserves both old references exactly.
        await save();
        var saved = (await tester.runAsync(store.read))!;
        expect(saved.timeline.blocks.single.bedKey, complete.key);
        expect(
          saved.timeline.blocks.single.voices.single.audioKey,
          ambience.key,
        );
        await open();
        await _tap(tester, libraryButton(bedMenu));
        await _tap(tester, dialogAudio(bed.title));
        await _tap(tester, libraryButton(voiceMenu));
        await _tap(tester, dialogAudio(narrator.title));
        await save();
        saved = (await tester.runAsync(store.read))!;
        expect(saved.timeline.blocks.single.bedKey, bed.key);
        expect(
          saved.timeline.blocks.single.voices.single.audioKey,
          narrator.key,
        );
        expect(saved.timeline.blocks.single.fixedFrames, 12 * timelineRate);
        // Fresh mount from the persisted store still shows only the new chosen roles.
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        await mount();
        await open();
        expect(find.text(bed.title), findsOneWidget);
        expect(find.text(narrator.title), findsOneWidget);
        await _tap(tester, libraryButton(bedMenu));
        expect(dialogAudio(complete.title).hitTestable(), findsNothing);
        await dismissDialog();
        await _tap(tester, libraryButton(voiceMenu));
        expect(dialogAudio(ambience.title).hitTestable(), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
