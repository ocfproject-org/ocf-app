// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/labs_projectm_session.dart';
import 'package:ocf_preview/macos_original_gallery_backend.dart';
import 'package:ocf_preview/macos_original_pack_store.dart';

void main() {
  macOSDeclineWidget();
  test(
    'macOS gallery cannot honor staged bytes or a key before consent',
    () async {
      final scratch = await Directory.systemTemp.createTemp('ocf-mac-gallery-');
      addTearDown(() => scratch.delete(recursive: true));
      final root = Directory('${scratch.path}/profile');
      final store = MacOSOriginalPackStore(root);
      final gallery = MacOSOriginalGalleryBackend(store);
      await Directory('${root.path}/.milkdrop-ocf-original-v1')
          .create(recursive: true);
      expect(await gallery.invoke('accepted'), isFalse);
      expect((await gallery.invoke('status') as Map)['state'], 'missing');
      expect(
        await gallery.invoke('verifySelection', {'name': 'fake.milk'}),
        isNull,
      );
      await expectLater(
        gallery.invoke('downloadOriginal'),
        throwsA(isA<PlatformException>()),
      );
      await gallery.invoke('accept');
      expect(await gallery.invoke('accepted'), isTrue);
      expect((await gallery.invoke('status') as Map)['state'], 'error');
      expect(
        await gallery.invoke('verifySelection', {'name': 'fake.milk'}),
        isFalse,
      );
    },
  );

  test('macOS rotation persists across recreation; history cannot write an arbitrary path', () async {
    final scratch = await Directory.systemTemp.createTemp('ocf-mac-pref-');
    addTearDown(() => scratch.delete(recursive: true));
    final store = MacOSOriginalPackStore(scratch);
    final gallery = MacOSOriginalGalleryBackend(store);
    await gallery.invoke('rememberOriginalRotation', {'seconds': 30});
    expect(await store.readPreference('rotation'), isNull);
    await gallery.invoke('accept');
    await gallery.invoke('rememberOriginalRotation', {'seconds': 0});
    await gallery.invoke('rememberOriginalRotation', {'seconds': 5});
    await gallery.invoke('rememberOriginal', {'name': '../unknown.milk'});
    final restarted = MacOSOriginalGalleryBackend(
      MacOSOriginalPackStore(scratch),
    );
    expect(await restarted.invoke('accepted'), isTrue);
    expect(await restarted.invoke('originalRotation'), 0);
    expect(await restarted.invoke('lastOriginal'), isNull);
  });
}

// Run the real shared viewer against the macOS controller and a mock platform
// texture. No CGL/GPU or physical playback is inferred from this widget test.
void macOSDeclineWidget() {
  testWidgets(
    'macOS viewer decline never opens renderer or writes consent',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final scratch = Directory.systemTemp.createTempSync('ocf-mac-widget-');
      addTearDown(() => scratch.deleteSync(recursive: true));
      const files = MethodChannel('org.ocfproject.ocf.preview/files');
      const texture = MethodChannel('org.ocfproject.ocf.labs/visualizer');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final textureCalls = <String>[];
      messenger.setMockMethodCallHandler(files, (call) async {
        expect(call.method, 'appData');
        return scratch.path;
      });
      messenger.setMockMethodCallHandler(texture, (call) async {
        textureCalls.add(call.method);
        return null;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(files, null);
        messenger.setMockMethodCallHandler(texture, null);
      });
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: LabsProjectMInline(
              audioPlaying: false,
              openAudio: () =>
                  throw StateError('declined viewer opened audio tap'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Eyes Open'));
      final dialog = find.text('Original visuals can flash rapidly');
      for (var i = 0; i < 30 && dialog.evaluate().isEmpty; ++i) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 25));
      }
      expect(dialog, findsOneWidget);
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(textureCalls, isEmpty);
      expect(scratch.listSync(), isEmpty);
    },
    skip:
        !(const bool.fromEnvironment('OCF_MAIN_PROJECTM_MACOS')) ||
        !(const bool.fromEnvironment('OCF_LABS_ORIGINAL_MOTION')),
  );
}
