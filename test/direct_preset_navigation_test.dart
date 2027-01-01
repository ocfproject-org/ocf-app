// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/audio_source_chooser.dart';
import 'package:ocf_preview/audio_replacement_page.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/mix_panel.dart';
import 'package:ocf_preview/official_focus_beds.dart';
import 'package:ocf_preview/quick_play.dart';
import 'package:ocf_preview/tv_presentation.dart';

class _EmptyLibrary extends ManagedLibrary {
  _EmptyLibrary() : super(Directory.systemTemp);
  @override
  Future<List<LocalAudio>> list() async => [];
}

final _bed = OfficialFocusBed.decode('''{"schema":1,"beds":[
{"level":10,"tag":"focus-beds-0.3.0","bytes":100,"sha256":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa","seconds":1200}
]}''').single;
final _audio = LocalAudio(
  _bed.sha,
  'flac',
  'Verified synthetic bed',
  MediaRole.signalBed,
  1200,
);
Finder _preset({bool background = false}) => find.descendant(
  of: find.byKey(
    ValueKey(background ? 'quick-background-source' : 'quick-primary-source'),
  ),
  matching: find.widgetWithText(OutlinedButton, 'Presets'),
);

Future<void> _awaitActualCatalog(WidgetTester tester) async {
  final row = find.text('Focus 10 · Farfield');
  for (var i = 0; i < 80 && row.evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 25));
  }
  expect(row, findsOneWidget);
  await tester.pumpAndSettle();
}

void main() {
  for (final tv in [false, true]) {
    testWidgets(
      'one ${tv ? "TV Select" : "touch tap"} opens actual catalog; cancel and select',
      (tester) async {
        await tester.binding.setSurfaceSize(
          tv ? const Size(1280, 720) : const Size(390, 820),
        );
        addTearDown(() => tester.binding.setSurfaceSize(null));
        int calls = 0, saves = 0;
        await tester.pumpWidget(
          MaterialApp(
            builder: (_, child) =>
                tv ? TelevisionPresentation(child: child!) : child!,
            home: QuickPlayPage(
              media: const [],
              chooseFocus: (context) async {
                calls++;
                final picked = await pickOfficialFocusBed(
                  context,
                  library: _EmptyLibrary(),
                  load: () async => [_bed],
                  searchable: true,
                  save: (bed, transfer, progress) async {
                    saves++;
                    return _audio;
                  },
                );
                return picked == null
                    ? null
                    : (audio: picked.$2, bed: picked.$1);
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        final primary = _preset();
        final node = tester.widget<OutlinedButton>(primary).focusNode!;
        Future<void> open() async {
          await tester.ensureVisible(primary);
          if (tv) {
            // Establish the remote's selected real button, then operate it only
            // via D-pad/Select. No simulated touch on the TV path.
            node.requestFocus();
            await tester.pumpAndSettle();
            expect(node.hasPrimaryFocus, isTrue);
            await tester.sendKeyEvent(LogicalKeyboardKey.select);
          } else {
            await tester.tap(primary);
          }
          await tester.pumpAndSettle();
          expect(find.byType(AlertDialog), findsNothing);
          expect(find.byType(TextField), findsOneWidget);
          expect(find.text(_bed.title), findsOneWidget);
        }

        await open();
        expect(calls, 1);
        expect(saves, 0);
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(saves, 0);
        expect(find.text(_audio.title), findsNothing);
        if (tv) expect(node.hasPrimaryFocus, isTrue);
        await open();
        if (tv) {
          final row = find.widgetWithText(ListTile, _bed.title);
          bool onRow() =>
              FocusManager.instance.primaryFocus?.context
                  ?.findAncestorWidgetOfExactType<ListTile>() ==
              tester.widget<ListTile>(row);
          for (var i = 0; i < 12 && !onRow(); i++) {
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
            await tester.pumpAndSettle();
          }
          expect(onRow(), isTrue);
          await tester.sendKeyEvent(LogicalKeyboardKey.select);
        } else {
          await tester.tap(find.text(_bed.title));
        }
        await tester.pumpAndSettle();
        expect(saves, 1);
        expect(calls, 2);
        expect(find.byType(QuickPlayPage), findsOneWidget);
        if (tv) expect(node.hasPrimaryFocus, isTrue);
        expect(find.text(_audio.title), findsOneWidget);
        await open();
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text(_audio.title), findsOneWidget);
        expect(saves, 1);
        expect(calls, 3);
        if (tv) expect(node.hasPrimaryFocus, isTrue);
        // Real background alternatives must remain a choice dialog.
        final background = _preset(background: true);
        await tester.ensureVisible(background);
        await tester.tap(background);
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('Pink noise'), findsOneWidget);
        expect(find.text('White noise'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(saves, 1);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('searchable queued download stays independent of selection', (
    tester,
  ) async {
    final queue = QuickPresetDownloads(android: false);
    addTearDown(queue.dispose);
    final pending = Completer<LocalAudio>();
    int saves = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: QuickPlayPage(
          media: const [],
          chooseFocus: (context) async {
            final picked = await pickOfficialFocusBed(
              context,
              library: _EmptyLibrary(),
              load: () async => [_bed],
              searchable: true,
              quickDownloads: queue,
              save: (bed, transfer, progress) async {
                saves++;
                return pending.future;
              },
            );
            return picked == null ? null : (audio: picked.$2, bed: picked.$1);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(_preset());
    await tester.pumpAndSettle();
    await tester.tap(find.text(_bed.title));
    await tester.pump();
    expect(saves, 1);
    expect(queue.busy, isTrue);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(queue.busy, isTrue);
    expect(find.text(_audio.title), findsNothing);
    pending.complete(_audio);
    await tester.pumpAndSettle();
    expect(queue.busy, isFalse);
    expect(find.text(_audio.title), findsNothing);
    expect(saves, 1);
  });

  testWidgets(
    'recorded Mix sole catalog opens directly; ambience options remain real',
    (tester) async {
      final draft = MixDraft();
      await tester.runAsync(loadQuickPlayFocusBeds);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: MixPanel(
                media: const [],
                library: _EmptyLibrary(),
                draft: draft,
                active: false,
                onSave: () async {},
              ),
            ),
          ),
        ),
      );
      final lanes = find.byType(AudioSourceChooser<String>);
      final recorded = find.descendant(
        of: lanes.at(1),
        matching: find.widgetWithText(OutlinedButton, 'Presets'),
      );
      await tester.ensureVisible(recorded);
      await tester.tap(recorded);
      await _awaitActualCatalog(tester);
      expect(find.byType(AlertDialog), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(draft.files[1], isNull);
      final ambience = find.descendant(
        of: lanes.at(0),
        matching: find.widgetWithText(OutlinedButton, 'Presets'),
      );
      await tester.ensureVisible(ambience);
      await tester.tap(ambience);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.textContaining('Rain'), findsWidgets);
      expect(find.textContaining('Ocean'), findsWidgets);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(draft.files[0], isNull);
    },
  );

  testWidgets(
    'signal-only replacement opens direct list and cancel does not review',
    (tester) async {
      await tester.runAsync(loadQuickPlayFocusBeds);
      var reviews = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: AudioReplacementPage(
            original: _audio,
            choices: const [],
            library: _EmptyLibrary(),
            review: (_) async {
              reviews++;
              throw StateError('Never review on cancel');
            },
            apply: (_) async => throw StateError('Never apply on cancel'),
          ),
        ),
      );
      final preset = find.widgetWithText(OutlinedButton, 'Presets');
      await tester.ensureVisible(preset);
      await tester.tap(preset);
      await _awaitActualCatalog(tester);
      expect(find.byType(AlertDialog), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(reviews, 0);
    },
  );

  testWidgets('loading catalog back leaves initiating choice unchanged', (
    tester,
  ) async {
    final pending = Completer<List<OfficialFocusBed>>();
    int saves = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: QuickPlayPage(
          media: const [],
          chooseFocus: (context) async {
            final picked = await pickOfficialFocusBed(
              context,
              library: _EmptyLibrary(),
              load: () => pending.future,
              searchable: true,
              save: (bed, transfer, progress) async {
                saves++;
                return _audio;
              },
            );
            return picked == null ? null : (audio: picked.$2, bed: picked.$1);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(_preset());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    pending.complete([_bed]);
    await tester.pumpAndSettle();
    expect(find.byType(QuickPlayPage), findsOneWidget);
    expect(saves, 0);
  });
}
