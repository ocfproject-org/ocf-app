// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/offline_editions.dart';
import 'package:ocf_preview/offline_editions_page.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_focus_beds.dart';

import 'offline_edition_reopen_test.dart'
    show install, flac, syntheticPack, tickUntil;

class FakeSharedBeds extends OfflineEditionFocusBeds {
  FakeSharedBeds(Directory root)
    : super(
        ManagedLibrary(root),
        OfficialFocusBed.decode(
          jsonEncode({
            'schema': 1,
            'beds': [
              for (final level in [10, 11])
                {
                  'level': level,
                  'tag': 'focus-beds-0.3.0',
                  'bytes': 1048576,
                  'sha256': (level == 10 ? 'a' : 'b') * 64,
                  'seconds': 1200,
                },
            ],
          }),
        ),
      );
  bool roleConflict = false;
  final calls = <int>[];
  final saved = <int>{10};

  @override
  Future<List<OfficialFocusBed>> missing() async =>
      beds.where((bed) => !saved.contains(bed.level)).toList();

  @override
  Future<LocalAudio> install(
    OfficialFocusBed bed,
    OfficialTransfer transfer,
    void Function(int, int) progress,
  ) async {
    calls.add(bed.level);
    if (roleConflict)
      throw OfficialFocusBedRoleConflict(bed, MediaRole.narration);
    saved.add(bed.level);
    progress(bed.bytes, bed.bytes);
    return LocalAudio(bed.sha, 'flac', bed.title, MediaRole.signalBed, 1200);
  }
}

class NoOriginalNetwork extends OfficialTransfer {
  @override
  Future<void> verifyEditionManifest(
    List<OfficialAudio> pack, {
    OfficialRecordingFormat format = OfficialRecordingFormat.mp3,
  }) async =>
      fail('Supplying shared beds must not re-fetch original manifests');
}

void main() {
  testWidgets(
    'real chooser defaults to customization, adds only missing shared beds, and can opt out',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(600, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final root = Directory.systemTemp.createTempSync(
        'ocf-edition-focus-regression',
      );
      addTearDown(() => root.deleteSync(recursive: true));
      final pack = syntheticPack();
      final (audio, receipt) = install(root, pack, flac);
      final original = audio.readAsBytesSync();
      final receiptBytes = receipt.readAsBytesSync();
      final shared = FakeSharedBeds(root);
      var environmentCalls = 0;
      var online = true;
      var unmetered = true;
      final checkbox = find.widgetWithText(
        CheckboxListTile,
        'Include Focus beds for offline customization',
      );
      Future<void> open(Key key) => tester.pumpWidget(
        MaterialApp(
          home: OfflineEditionsPage(
            key: key,
            root: root,
            packs: [pack],
            preferredFormat: flac,
            hasSmartPlay: (_) => false,
            supplementFor: (_, _, _) => null,
            createTransfer: NoOriginalNetwork.new,
            focusBeds: shared,
            environment: () async {
              environmentCalls++;
              return (available: 1000000000, validated: online, unmetered: unmetered);
            },
          ),
        ),
      );
      await open(const ValueKey(1));
      await tickUntil(tester, find.text('Add Focus beds'));
      expect(tester.widget<CheckboxListTile>(checkbox).value, isTrue);
      expect(
        find.text('Original recordings already downloaded.'),
        findsOneWidget,
      );
      expect(find.text('Downloaded and verified.'), findsNothing);
      expect(find.text('1.0 MiB of Focus beds still needed.'), findsOneWidget);
      expect(environmentCalls, 0);

      await tester.ensureVisible(checkbox);
      await tester.tap(checkbox);
      await tickUntil(tester, find.text('Downloaded and verified.'));
      expect(find.text('Add Focus beds'), findsNothing);
      expect(environmentCalls, 0);
      await tester.tap(checkbox);
      await tickUntil(tester, find.text('Add Focus beds'));
      shared.roleConflict = true;
      await tester.tap(find.text('Add Focus beds'));
      await tickUntil(
        tester,
        find.textContaining(
          'Focus 11 · Farfield: This Library recording is marked Narration',
        ),
      );
      expect(shared.calls, [11]);
      expect(shared.saved, {10});
      expect(audio.readAsBytesSync(), original);
      expect(receipt.readAsBytesSync(), receiptBytes);
      // Back and reopening the chooser must not hide why the parked request
      // still says Add Focus beds. Reopening itself cannot fetch anything.
      await tester.pumpWidget(const SizedBox.shrink());
      await open(const ValueKey(2));
      await tickUntil(tester, find.text('Add Focus beds'));
      expect(
        find.textContaining(
          'Focus 11 · Farfield: This Library recording is marked Narration',
        ),
        findsOneWidget,
      );
      expect(shared.calls, [11]);

      // Unchecking Focus must never silently resume the original bed job.
      await tester.ensureVisible(checkbox);
      await tester.tap(checkbox);
      await tester.pump();
      final optionsMismatch = find.widgetWithText(
        FilledButton, 'Resume or repair edition',
      );
      expect(tester.widget<FilledButton>(optionsMismatch).onPressed, isNull);
      final restore = find.widgetWithText(
        OutlinedButton, 'Restore paused download options',
      );
      await tickUntil(tester, find.byWidgetPredicate(
        (w) => w is OutlinedButton && w.onPressed != null &&
            w.child is Text && (w.child! as Text).data == 'Restore paused download options',
      ));
      await tester.tap(restore);
      await tickUntil(tester, find.text('Add Focus beds'));
      expect(tester.widget<CheckboxListTile>(checkbox).value, isTrue);
      expect(shared.calls, [11]);

      // The parked FLAC failure is not a failure of the MP3 selection.
      final format = find.byWidgetPredicate(
        (widget) => widget is DropdownButton<OfficialRecordingFormat> &&
            widget.onChanged != null,
      );
      await tester.ensureVisible(format);
      await tester.tap(format);
      await tester.pumpAndSettle();
      await tester.runAsync(() => tester.tap(find.text('MP3').last));
      await tester.pump(const Duration(milliseconds: 400));
      await tickUntil(tester, format);
      expect(find.text('Resume or repair edition'), findsOneWidget);
      expect(find.textContaining('Focus 11 · Farfield:'), findsNothing);
      expect(shared.calls, [11]);

      await tester.ensureVisible(format);
      await tester.tap(format);
      await tester.pumpAndSettle();
      await tester.runAsync(() => tester.tap(find.text('FLAC').last));
      await tickUntil(tester, find.text('Add Focus beds'));
      expect(find.textContaining('Focus 11 · Farfield:'), findsOneWidget);

      // A different unsuccessful condition replaces the previous reason and
      // never starts a bed fetch. A later allowed retry fetches only Focus 11.
      shared.roleConflict = false;
      online = false;
      await tester.tap(find.text('Add Focus beds'));
      final offline = find.text(
        'Connect to a network with internet access to continue.',
      );
      await tickUntil(tester, offline);
      expect(find.textContaining('Focus 11 · Farfield:'), findsNothing);
      expect(shared.calls, [11]);
      online = true;
      unmetered = false;
      await tickUntil(tester, find.text('Add Focus beds'));
      await tester.tap(find.text('Add Focus beds'));
      await tickUntil(tester, find.text(
        'Use an unmetered network or choose Allow a metered download.',
      ));
      expect(offline, findsNothing);
      expect(shared.calls, [11]);
      unmetered = true;
      await tickUntil(tester, find.text('Add Focus beds'));
      await tester.tap(find.text('Add Focus beds'));
      await tickUntil(
        tester,
        find.text('Focus beds are ready for offline customization.'),
      );
      expect(shared.calls, [11, 11]);
      expect(environmentCalls, greaterThan(0));
      expect(audio.readAsBytesSync(), original);
      expect(receipt.readAsBytesSync(), receiptBytes);

      await open(const ValueKey(3));
      await tickUntil(
        tester,
        find.text('Focus beds are ready for offline customization.'),
      );
      expect(find.text('Add Focus beds'), findsNothing);
      expect(find.text('Download this edition'), findsNothing);
      expect(shared.calls, [11, 11]);
    },
  );

  for (final startsAllowed in [false, true]) {
    testWidgets(
      'parked FLAC retry uses the current metered choice (initial $startsAllowed)',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(600, 1400));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final root = Directory.systemTemp.createTempSync('ocf-metered-retry-');
        addTearDown(() => root.deleteSync(recursive: true));
        final pack = syntheticPack();
        final (audio, receipt) = install(root, pack, flac);
        final audioBytes = audio.readAsBytesSync();
        final receiptBytes = receipt.readAsBytesSync();
        final beds = FakeSharedBeds(root);
        var online = !startsAllowed;
        var calls = 0;
        Future<void> open(Key key) async {
          await tester.pumpWidget(MaterialApp(
            home: OfflineEditionsPage(
              key: key,
              root: root,
              packs: [pack],
              preferredFormat: flac,
              hasSmartPlay: (_) => false,
              supplementFor: (_, _, _) => null,
              createTransfer: NoOriginalNetwork.new,
              showAndroidMeteredOptionForTest: true,
              focusBeds: beds,
              environment: () async {
                calls++;
                return (available: null, validated: online, unmetered: false);
              },
            ),
          ));
        }

        final start = find.text('Add Focus beds');
        final toggle = find.widgetWithText(
          SwitchListTile,
          'Allow a metered download',
        );
        final meteredError = find.text(
          'Use an unmetered network or choose Allow a metered download.',
        );
        final offline = find.text(
          'Connect to a network with internet access to continue.',
        );
        final complete = find.text(
          'Focus beds are ready for offline customization.',
        );
        Future<void> toggleMetered() async {
          await tester.ensureVisible(toggle);
          await tester.tap(toggle);
          await tester.pump();
        }

        await open(const ValueKey('initial'));
        await tickUntil(tester, start);
        expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
        if (startsAllowed) await toggleMetered();
        await tester.tap(start);
        await tickUntil(tester, startsAllowed ? offline : meteredError);
        expect(beds.calls, isEmpty);
        expect(calls, 1);
        online = true;
        if (startsAllowed) {
          // Explicitly turn off the same parked request's permission.
          await toggleMetered();
          expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
          await tester.tap(start);
          await tickUntil(tester, meteredError);
          expect(beds.calls, isEmpty);
          expect(calls, 2);
          await tester.pumpWidget(const SizedBox.shrink());
          await open(const ValueKey('reopened'));
          await tickUntil(tester, start);
          expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
          await tester.tap(start);
          await tickUntil(tester, find.byWidgetPredicate(
            (w) => w is FilledButton && calls >= 3,
          ));
          await tickUntil(tester, meteredError);
          expect(beds.calls, isEmpty);
        }
        final format = find.byWidgetPredicate(
          (w) => w is DropdownButton<OfficialRecordingFormat> && w.onChanged != null,
        );
        Future<void> chooseFormat(String label) async {
          await tickUntil(tester, format);
          await tester.ensureVisible(format);
          await tester.tap(format);
          await tester.pumpAndSettle();
          await tester.runAsync(() => tester.tap(find.text(label).last));
          await tester.pump(const Duration(milliseconds: 400));
          await tickUntil(tester, format);
        }
        await chooseFormat('MP3');
        await toggleMetered();
        final wrongSelection = find.byWidgetPredicate(
          (w) => w is FilledButton && w.onPressed == null,
        );
        expect(wrongSelection, findsOneWidget);
        final beforeWrongSelection = calls;
        await tester.tap(wrongSelection);
        await tester.pump();
        expect(calls, beforeWrongSelection);
        expect(beds.calls, isEmpty);
        await chooseFormat('FLAC');
        expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
        await toggleMetered();
        await tester.tap(start);
        await tickUntil(tester, complete);
        expect(beds.saved, {10, 11});
        expect(beds.calls, [11]);
        expect(audio.readAsBytesSync(), audioBytes);
        expect(receipt.readAsBytesSync(), receiptBytes);
      },
    );
  }

  test(
    'selection receipt preserves playback only or full customization',
    () async {
      final root = Directory.systemTemp.createTempSync('ocf-focus-receipt');
      addTearDown(() => root.deleteSync(recursive: true));
      final store = OfflineEditionStore(root);
      for (final include in [true, false]) {
        final selection = (
          tag: 'audio-0.3.0',
          manifest: 'fixture',
          format: flac,
          smartRevision: null as String?,
          focusBeds: include,
        );
        await store.rememberDownload(selection);
        expect(await store.pendingDownload(), selection);
      }
      final pending = File('${root.path}/official-editions/pending.json');
      final previous = jsonDecode(pending.readAsStringSync()) as Map;
      previous.remove('focusBeds');
      pending.writeAsStringSync(jsonEncode(previous));
      expect((await store.pendingDownload())?.focusBeds, isFalse);
    },
  );
}
