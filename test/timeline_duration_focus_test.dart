// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_page.dart';

class _Library extends ManagedLibrary {
  _Library(super.root, this.items);
  final List<LocalAudio> items;
  @override
  Future<List<LocalAudio>> list() async => items;
}

Future<void> _waitFor(WidgetTester tester, bool Function() ready) async {
  final watch = Stopwatch()..start();
  while (!ready() && watch.elapsed < const Duration(seconds: 5)) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(ready(), isTrue);
}

void main() {
  for (final locale in const [
    Locale('en'),
    Locale('es'),
    Locale('pt', 'BR'),
    Locale('fr'),
  ]) {
    for (final fit in [false, true]) {
      testWidgets(
        '${fit ? 'voice-fit tail' : 'fixed duration'} remains focused while crossing measured bed length ($locale)',
        (tester) async {
          final root = (await tester.runAsync(
            () => Directory.systemTemp.createTemp('ocf-duration-focus-'),
          ))!;
          addTearDown(() => root.delete(recursive: true));
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(390, 960);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetViewInsets);
          final bed = LocalAudio(
            'a' * 64,
            'wav',
            'Synthetic eight-second bed',
            MediaRole.signalBed,
            8,
          );
          final voice = LocalAudio(
            'b' * 64,
            'wav',
            'Synthetic two-second voice',
            MediaRole.narration,
            2,
          );
          final items = [bed, if (fit) voice];
          final library = _Library(root, items);
          final store = TimelineStore(root);
          if (fit) {
            await tester.runAsync(
              () => store.write(
                SessionTimeline(
                  title: 'Voice-fit draft',
                  blocks: [
                    SessionSegment(
                      title: 'Fitted block',
                      bedKey: bed.key,
                      loopBed: true,
                      voices: [SegmentVoice(voice.key, 0, .7)],
                      tailFrames: 5 * timelineRate,
                    ),
                  ],
                ),
                [],
              ),
            );
          }
          final copy = await AppLocalizations.delegate.load(locale);
          await tester.pumpWidget(
            MaterialApp(
              locale: locale,
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2)),
                child: child!,
              ),
              home: TimelinePage(
                library: library,
                media: items,
                loadFocusBeds: () async => [],
              ),
            ),
          );
          Finder verticalScroll() => find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .first;
          Future<void> reveal(Finder target, {double step = 220}) async {
            if (target.evaluate().isEmpty) {
              await tester.scrollUntilVisible(
                target,
                step,
                scrollable: verticalScroll(),
              );
            }
            await tester.ensureVisible(target);
            await tester.pumpAndSettle();
          }

          if (fit) {
            final edit = find.byTooltip(copy.timelineEditBlock(1));
            await _waitFor(
              tester,
              () => find
                  .byWidgetPredicate(
                    (w) =>
                        w is TextField &&
                        w.controller?.text == 'Voice-fit draft',
                  )
                  .evaluate()
                  .isNotEmpty,
            );
            await reveal(edit);
            await tester.tap(edit.hitTestable());
            await tester.pumpAndSettle();
          } else {
            final create = find.widgetWithText(
              OutlinedButton,
              copy.timelineNewBlock,
            );
            await reveal(create);
            await _waitFor(
              tester,
              () =>
                  create.evaluate().isNotEmpty &&
                  tester.widget<OutlinedButton>(create).onPressed != null,
            );
            await tester.tap(create.hitTestable());
            await tester.pumpAndSettle();
            final source = find.widgetWithText(
              OutlinedButton,
              copy.audioSourceLibrary,
            );
            await reveal(source);
            await tester.tap(source.hitTestable());
            await tester.pumpAndSettle();
            final chosen = find.descendant(
              of: find.byType(AlertDialog),
              matching: find.text(bed.title),
            );
            await tester.tap(chosen.hitTestable());
            await tester.pumpAndSettle();
          }
          final measured = find.text(copy.segBedMeasuredLength('0:08'));
          await reveal(measured);
          expect(find.text(copy.segBedRemainingLength('0:08')), findsOneWidget);
          expect(
            find.text(copy.segBedHoldLoops),
            fit ? findsNothing : findsOneWidget,
          );
          final duration = find.byWidgetPredicate(
            (w) =>
                w is TextField &&
                w.decoration?.labelText ==
                    (fit ? copy.segTail : copy.segLength),
          );
          await reveal(duration);
          await tester.showKeyboard(duration);
          tester.view.viewInsets = const FakeViewPadding(bottom: 300);
          await tester.pumpAndSettle();
          final edit = find.descendant(
            of: duration,
            matching: find.byType(EditableText),
          );
          final originalState = tester.state<EditableTextState>(edit);
          final controller = originalState.widget.controller;
          final focus = originalState.widget.focusNode;
          expect(controller.text, fit ? '5' : '60');
          expect(focus.hasFocus, isTrue);
          expect(tester.testTextInput.isVisible, isTrue);

          // No repeated tap or showKeyboard: these are consecutive real platform
          // editing values from one IME session, matching the emulator report.
          Future<void> type(String text, {int? cursor}) async {
            final value = TextEditingValue(
              text: text,
              selection: TextSelection.collapsed(offset: cursor ?? text.length),
            );
            tester.testTextInput.updateEditingValue(value);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 20));
            expect(
              originalState.mounted,
              isTrue,
              reason: 'duration widget replaced while entering $text',
            );
            expect(
              focus.hasFocus,
              isTrue,
              reason: 'keyboard focus dropped entering $text',
            );
            expect(tester.testTextInput.isVisible, isTrue);
            expect(tester.state<EditableTextState>(edit), same(originalState));
            expect(controller.value, value);
          }

          await type('6');
          await type('60', cursor: 1);
          await type('600');
          // The warning still reacts to edits; verify both states through the
          // actual scrollable screen without touching another field.
          await type('6');
          await reveal(measured, step: -220);
          expect(find.text(copy.segBedHoldLoops), findsNothing);
          await reveal(duration);
          expect(focus.hasFocus, isTrue);
          await type('600');
          await reveal(measured, step: -220);
          expect(find.text(copy.segBedHoldLoops), findsOneWidget);
          await reveal(duration);
          expect(controller.text, '600');
          expect(focus.hasFocus, isTrue);
          tester.view.resetViewInsets();
          await tester.pumpAndSettle();
          final keep = find.widgetWithText(
            FilledButton,
            fit ? copy.segSave : copy.segKeepOrder,
          );
          await reveal(keep);
          await tester.tap(keep.hitTestable());
          await tester.pumpAndSettle();
          final save = find.widgetWithText(OutlinedButton, copy.timelineSave);
          await reveal(save);
          await tester.tap(save.hitTestable());
          await tester.pump();
          await _waitFor(
            tester,
            () => tester.widget<OutlinedButton>(save).onPressed != null,
          );
          final saved = (await tester.runAsync(store.read))!
              .timeline
              .blocks
              .single;
          expect(saved.fixedFrames, fit ? isNull : 600 * timelineRate);
          expect(saved.tailFrames, fit ? 600 * timelineRate : 0);
          expect(
            saved.voices.map((clip) => clip.audioKey),
            fit ? [voice.key] : isEmpty,
          );
          expect(saved.bedKey, bed.key);
          expect(saved.loopBed, isTrue);
          expect(saved.bedOffsetFrames, 0);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
