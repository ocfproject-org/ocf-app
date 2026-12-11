// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/appearance.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/imported_learning.dart';
import 'package:ocf_preview/web_backup_store.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/welcome.dart';

void main() {
  final sandbox = Platform.environment['OCF_TEST_OFFICIAL_FINISH'];
  testWidgets(
    'natural completion returns to browse and opens a different function',
    (tester) async {
      final expected = Directory('$sandbox/ocf-preview');
      expect(Platform.environment['XDG_DATA_HOME'], sandbox);
      final fixtures = Platform.environment['OCF_MEDIA_FIXTURES'];
      final audio = File('$fixtures/test.mp3').readAsBytesSync();
      final input = jsonDecode(
        File('assets/catalog/catalog.json').readAsStringSync(),
      ) as Map<String, Object?>;
      final release = (input['releases'] as List).first as Map<String, Object?>;
      final function = (release['functions'] as List)
          .cast<Map<String, Object?>>()
          .singleWhere((f) => f['function_id'] == 'OCF-PRF-004');
      final session =
          (function['sessions'] as List).first as Map<String, Object?>;
      final asset = (session['assets'] as List)
          .cast<Map<String, Object?>>()
          .singleWhere((a) => a['format'] == 'mp3');
      asset['size_bytes'] = audio.length;
      asset['sha256'] = sha256.convert(audio).toString();
      final catalog = jsonEncode(input);
      final light = OfficialAudio.browse(utf8.encode(catalog))
          .firstWhere((a) => a.functionId == 'OCF-PRF-004');
      final cache = Directory('${expected.path}/catalog-cache')
        ..createSync(recursive: true);
      File('${cache.path}/catalog.json').writeAsStringSync(catalog);
      final pinned = OfficialTransfer.pinnedPath(expected, light);
      pinned.parent.createSync(recursive: true);
      pinned.writeAsBytesSync(audio);
      File('${expected.path}/welcome-v1-dismissed').writeAsStringSync('1\n');
      final store = WebBackupStore(expected);
      await tester.runAsync(() => store.setPracticeCounting(true));
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(403, 897);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Future<void> until(String step, bool Function() ready) async {
        await tester.runAsync(() async {
          for (var i = 0; i < 120 && !ready(); i++) {
            await Future<void>.delayed(const Duration(milliseconds: 25));
            await tester.pump(const Duration(milliseconds: 40));
          }
        });
        final errors = tester.takeException();
        expect(errors, isNull, reason: step);
        expect(ready(), isTrue, reason: step);
      }

      bool visible(Finder f) => f.evaluate().isNotEmpty;
      late NativeEngine engine;
      await tester.pumpWidget(
        OcfPreview(
          createEngine: () => engine = NativeEngine(),
          appearance: LocalAppearanceStore(root: expected),
          welcome: LocalWelcomeStore(root: expected),
        ),
      );
      final browse = find.widgetWithText(
        FilledButton,
        'Browse official recordings',
      );
      await until(
        'browse enabled',
        () => tester.widget<FilledButton>(browse).onPressed != null,
      );
      await tester.tap(browse);
      await until('catalog loaded', () => visible(find.byType(TextFormField)));
      await tester.enterText(find.byType(TextFormField), 'OCF-PRF-004');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Light Foot'));
      final play = find.widgetWithText(FilledButton, 'Play');
      await until('play enabled', () =>
          visible(play) && tester.widget<FilledButton>(play).onPressed != null);
      await tester.tap(play);
      await until('player opened', () => visible(find.text('Now playing')));
      expect(engine.state, PlaybackState.playing);
      await until(
        'playback ended and player closed',
        () =>
            (engine.state == PlaybackState.expired ||
                engine.state == PlaybackState.stopped) &&
            !visible(find.text('Now playing')),
      );

      await tester.runAsync(() async {
        for (var i = 0; i < 50; i++) {
          final observed = ImportedLearning(await store.load());
          if (observed.completedPractices(light) == 1) break;
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        final observed = ImportedLearning(await store.load());
        expect(observed.completedPractices(light), 1);
        expect(observed.hasNativeMark(light), isFalse);
      });
      await until(
        'count visible on the same recording',
        () => visible(find.textContaining('1 completed listen')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back to sessions'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'OCF-SLP-002');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Sleep'));
      await until(
        'Sleep controls shown',
        () => visible(find.widgetWithText(FilledButton, 'Play')),
      );
      await tester.pumpAndSettle();
      final sleepPlay = find.widgetWithText(FilledButton, 'Play');
      expect(tester.widget<FilledButton>(sleepPlay).onPressed, isNotNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    skip: sandbox == null,
  );
}
