// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_audio_preference.dart';
import 'package:ocf_preview/official_page.dart';

Future<void> _wait(WidgetTester tester, bool Function() ready) =>
    tester.runAsync(() async {
      for (var i = 0; i < 160 && !ready(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pump(const Duration(milliseconds: 24));
      }
      expect(ready(), isTrue);
    });

void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('ocf-official-format-');
    addTearDown(() => root.deleteSync(recursive: true));
  });

  test(
    'FLAC default, MP3 survives a new store, unknown value resets to FLAC',
    () async {
      final store = OfficialAudioPreferenceStore(root);
      expect(await store.load(), OfficialRecordingFormat.flac);
      await store.save(OfficialRecordingFormat.mp3);
      expect(
        await OfficialAudioPreferenceStore(root).load(),
        OfficialRecordingFormat.mp3,
      );
      File('${root.path}/official-audio-format-v1.txt')
          .writeAsStringSync('garbage');
      expect(
        await OfficialAudioPreferenceStore(root).load(),
        OfficialRecordingFormat.flac,
      );
    },
  );

  testWidgets('native Settings control writes the chosen format', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: OfficialAudioPreferenceSetting(root: root)),
      ),
    );
    final selector = find.byType(DropdownButton<OfficialRecordingFormat>);
    await _wait(
      tester,
      () =>
          tester
              .widget<DropdownButton<OfficialRecordingFormat>>(selector)
              .value !=
          null,
    );
    expect(
      tester.widget<DropdownButton<OfficialRecordingFormat>>(selector).value,
      OfficialRecordingFormat.flac,
    );
    await tester.tap(selector);
    await tester.pumpAndSettle();
    await tester.tap(find.text('MP3').last);
    await _wait(
      tester,
      () =>
          tester
              .widget<DropdownButton<OfficialRecordingFormat>>(selector)
              .value ==
          OfficialRecordingFormat.mp3,
    );
    await tester.runAsync(() async {
      expect(
        await OfficialAudioPreferenceStore(root).load(),
        OfficialRecordingFormat.mp3,
      );
    });
  });

  for (final (preferred, hasSavedFlac, offersFlac, packed, corrupt) in const [
    (OfficialRecordingFormat.flac, false, true, false, false),
    (OfficialRecordingFormat.flac, true, true, false, false),
    (OfficialRecordingFormat.flac, true, true, true, false),
    (OfficialRecordingFormat.flac, true, true, false, true),
    (OfficialRecordingFormat.flac, false, false, false, false),
    (OfficialRecordingFormat.mp3, true, true, false, false),
  ]) {
    testWidgets(
      'Browse ${preferred.label}: FLAC offered=$offersFlac, saved=$hasSavedFlac, packed=$packed, corrupt=$corrupt; playback and copy are explicit',
      (tester) async {
        final fixtures = <OfficialRecordingFormat, List<int>>{
          for (final format in OfficialRecordingFormat.values)
            format: File(
              'test/fixtures/official-encoding/official.${format.extension}',
            ).readAsBytesSync(),
        };
        // Keep the regular catalog shape but pin compact exact-byte recording
        // fixtures for this optional native layout test. No download is needed.
        final catalog = jsonDecode(
          File('assets/catalog/catalog.json').readAsStringSync(),
        );
        final release = (catalog['releases'] as List).first;
        final function = (release['functions'] as List).firstWhere(
          (row) => row['function_id'] == 'OCF-FND-001',
        );
        final session = (function['sessions'] as List).first;
        if (!offersFlac)
          (session['assets'] as List).removeWhere(
            (asset) => asset['format'] == 'flac',
          );
        for (final asset in session['assets'] as List) {
          final format = OfficialRecordingFormat.values.firstWhere(
            (format) => format.extension == asset['format'],
          );
          asset['size_bytes'] = fixtures[format]!.length;
          asset['sha256'] = sha256.convert(fixtures[format]!).toString();
        }
        final bytes = utf8.encode(jsonEncode(catalog));
        final offer = OfficialAudio.browse(bytes)
            .firstWhere((offer) => offer.functionId == 'OCF-FND-001');
        final cached = File('${root.path}/catalog-cache/catalog.json');
        cached.parent.createSync(recursive: true);
        cached.writeAsBytesSync(bytes);
        // A legacy MP3 is always present so neither a preferred FLAC nor a
        // copy-format override can be implemented by silently falling back.
        final saved = [
          OfficialRecordingFormat.mp3,
          if (hasSavedFlac) OfficialRecordingFormat.flac,
        ];
        for (final format in saved) {
          final edition = OfficialTransfer.editionPath(root, offer.tag);
          final inPack = packed && format == OfficialRecordingFormat.flac;
          final path = inPack
              ? OfficialTransfer.editionAudioPath(edition, offer, format: format)
              : OfficialTransfer.pinnedPath(root, offer, format: format);
          path.parent.createSync(recursive: true);
          final content = [...fixtures[format]!];
          if (corrupt && format == OfficialRecordingFormat.flac) {
            content[0] ^= 1;
          }
          path.writeAsBytesSync(content);
          if (inPack) {
            OfficialTransfer.editionReadyPath(edition, format)
                .writeAsStringSync('verified fixture');
          }
        }
        if (preferred == OfficialRecordingFormat.mp3) {
          await tester.runAsync(
            () => OfficialAudioPreferenceStore(root).save(preferred),
          );
        }
        String? playedPath, playedId;
        final engine = NativeEngine();
        addTearDown(engine.dispose);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(403, 897);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            home: OfficialPage(
              library: ManagedLibrary(root),
              engine: engine,
              onStarted: (_, _, {temporary, metadataToken}) {},
              playVerifiedOfficial: (item, path, _) {
                playedId = item.assetId;
                playedPath = path;
              },
            ),
          ),
        );
        await _wait(
          tester,
          () => find.text('Search sessions').evaluate().isNotEmpty,
        );
        await tester.enterText(find.byType(TextFormField), 'OCF-FND-001');
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ListTile, 'Access to Energy'));
        final keep = find.widgetWithText(OutlinedButton, 'Keep offline');
        final play = find.widgetWithText(FilledButton, 'Play');
        final preferredIsSaved =
            preferred == OfficialRecordingFormat.mp3 || (hasSavedFlac && !corrupt);
        final offlineLabel = find.text('${preferred.label} saved for offline listening.');
        await _wait(
          tester,
          () => preferredIsSaved
              ? offlineLabel.evaluate().isNotEmpty
              : keep.evaluate().isNotEmpty &&
                  (tester.widget<OutlinedButton>(keep).onPressed != null ||
                      find.textContaining('FLAC is not available').evaluate().isNotEmpty),
        );
        expect(keep, preferredIsSaved ? findsNothing : findsOneWidget);
        expect(offlineLabel, preferredIsSaved ? findsOneWidget : findsNothing);
        expect(play, findsOneWidget);
        expect(find.textContaining('Keep FLAC offline'), findsNothing);
        expect(find.textContaining('Keep MP3 offline'), findsNothing);
        expect(find.textContaining('Playing will fetch'), findsNothing);
        expect(find.textContaining('Original recording ·'), findsNothing);
        final more = find.text('More recording details');
        await tester.ensureVisible(more);
        await tester.pumpAndSettle();
        await tester.tap(more.hitTestable());
        await tester.pumpAndSettle();
        expect(find.textContaining('Saved on this device:'), findsNothing);
        expect(find.text('Play saved MP3 instead'), findsNothing);
        if (!preferredIsSaved) {
          expect(
            tester.widget<OutlinedButton>(keep).onPressed,
            offersFlac ? isNotNull : isNull,
          );
        }
        expect(
          tester.widget<FilledButton>(play).onPressed,
          offersFlac ? isNotNull : isNull,
        );
        if (preferredIsSaved) {
          await tester.ensureVisible(play);
          await tester.pumpAndSettle();
          await tester.tap(play.hitTestable());
          await _wait(tester, () => playedPath != null);
          expect(playedPath, endsWith('.${preferred.extension}'));
          expect(playedId, offer.assetId);
          if (packed) {
            final packedPath = OfficialTransfer.editionAudioPath(
              OfficialTransfer.editionPath(root, offer.tag), offer,
              format: preferred,
            );
            expect(playedPath, packedPath.path);
            expect(
              OfficialTransfer.pinnedPath(root, offer, format: preferred).existsSync(),
              isFalse,
            );
          }
          await _wait(tester, () => find.text('Cancel').evaluate().isEmpty);
        }
        final legacyMp3 = OfficialTransfer.pinnedPath(
          root, offer, format: OfficialRecordingFormat.mp3,
        );
        expect(legacyMp3.readAsBytesSync(), fixtures[OfficialRecordingFormat.mp3]);
        final copy = find.text('Copy recording to a folder');
        await tester.ensureVisible(copy);
        await tester.pumpAndSettle();
        await tester.tap(copy);
        final dialog = find.byType(AlertDialog);
        await _wait(tester, () => dialog.evaluate().isNotEmpty);
        await tester.pumpAndSettle();
        final select = find.descendant(
          of: dialog,
          matching: find.byType(DropdownButton<OfficialRecordingFormat>),
        );
        final choose = find.widgetWithText(FilledButton, 'Choose folder');
        expect(
          tester.widget<DropdownButton<OfficialRecordingFormat>>(select).value,
          preferred,
        );
        if (!preferredIsSaved) {
          final downloadAndCopy = find.widgetWithText(
            FilledButton,
            'Download and copy',
          );
          expect(
            tester.widget<FilledButton>(downloadAndCopy).onPressed,
            offersFlac ? isNotNull : isNull,
          );
          await tester.tap(select);
          await tester.pumpAndSettle();
          await tester.tap(find.text('MP3').last);
          await tester.pumpAndSettle();
          expect(tester.widget<FilledButton>(choose).onPressed, isNotNull);
        } else {
          expect(tester.widget<FilledButton>(choose).onPressed, isNotNull);
        }
        await tester.tap(
          find.descendant(of: dialog, matching: find.text('Cancel')),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          expect(await OfficialAudioPreferenceStore(root).load(), preferred);
        });
      },
      skip: Platform.environment['OCF_TEST_NATIVE_LAYOUT'] != '1',
    );
  }
}
