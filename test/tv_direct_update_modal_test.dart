// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/direct_update_settings.dart';
import 'package:ocf_preview/local_preview_installer.dart';
import 'package:ocf_preview/tv_presentation.dart';
import 'package:ocf_preview/tv_route_focus.dart';

final offer = (
  asset: (
    tag: 'v0.1.0-alpha.358',
    file: 'ocf-preview_0.1.0-alpha.358_android_arm64.apk',
    platform: 'android',
    architecture: 'arm64-v8a',
    identity: 'org.ocfproject.ocf.preview',
    signerSha256: 'a' * 64,
    sha256: 'b' * 64,
    bytes: 68094264,
    build: 2358,
    minimumSystem: 24,
    prerelease: true,
  ),
  changelog: null,
);

Future<void> key(WidgetTester t, LogicalKeyboardKey k) async {
  await t.sendKeyEvent(k);
  await t.pumpAndSettle();
}

bool focused(WidgetTester t, Finder f) {
  final n = FocusManager.instance.primaryFocus;
  return n != null &&
      n is! FocusScopeNode &&
      n.rect.contains(t.getRect(f).center);
}

void main() {
  testWidgets(
    'TV update notification disappears; current modal recovers escaped background focus and selects only its action',
    (t) async {
      await t.binding.setSurfaceSize(const Size(960, 540));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final observer = TelevisionRouteFocus();
      addTearDown(observer.dispose);
      final background = FocusNode(debugLabel: 'Settings background');
      addTearDown(background.dispose);
      final pending = Completer<bool>();
      var shown = true,
          ready = false,
          launch = 0,
          install = 0,
          backgroundPressed = 0;
      await t.pumpWidget(
        MaterialApp(
          navigatorObservers: [observer],
          builder: (_, child) => TelevisionPresentation(child: child!),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, set) => Column(
                children: [
                  OutlinedButton(
                    focusNode: background,
                    onPressed: () => backgroundPressed++,
                    child: const Text('Settings main'),
                  ),
                  if (shown)
                    OutlinedButton(
                      autofocus: true,
                      onPressed: () {
                        set(() => shown = false);
                        unawaited(
                          showDirectUpdateOffer(
                            context,
                            offer,
                            (_) async => true,
                            install: (_, {cancel, onProgress}) async {
                              install++;
                              return PreviewInstallOutcome.handedOff;
                            },
                            openSourceSettings: () async {
                              launch++;
                              return true;
                            },
                            isSourceReady: () => pending.isCompleted
                                ? Future.value(ready)
                                : pending.future,
                            save: (_, {cancel, onProgress}) async =>
                                PreviewInstallOutcome.savedForManualInstall,
                          ),
                        );
                      },
                      child: const Text('Update notification'),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(focused(t, find.text('Update notification')), isTrue);
      await key(t, LogicalKeyboardKey.select);
      expect(find.text('Update 0.1.0-alpha.358 is available'), findsOneWidget);
      // The asynchronously disappearing notification/background page can reclaim
      // focus while permission preflight is still pending. Model the observed
      // escaped focus explicitly, not an Android permission change.
      background.requestFocus();
      await t.pumpAndSettle();
      pending.complete(false);
      await t.pumpAndSettle();
      final target = find.text('Open Android install settings');
      expect(target, findsOneWidget);
      expect(
        background.hasPrimaryFocus,
        isFalse,
        reason: 'A current modal must never let remote focus remain on underlying settings',
      );
      final dialog = find.byType(AlertDialog);
      expect(dialog, findsOneWidget);
      final n = FocusManager.instance.primaryFocus!;
      expect(
        t.getRect(dialog).contains(n.rect.center),
        isTrue,
        reason: 'Visible focus must belong to modal',
      );
      // Up/down may start on the safe close action; navigate to target by remote.
      for (var i = 0; i < 8 && !focused(t, target); i++) {
        await key(t, LogicalKeyboardKey.arrowUp);
      }
      expect(focused(t, target), isTrue);
      await key(t, LogicalKeyboardKey.select);
      expect(launch, 1);
      expect(install, 0);
      expect(backgroundPressed, 0);
      // Returning from Android’s permission screen is read-only. A newly
      // enabled install action receives focus, but only explicit Select runs it.
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      ready = true;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      final download = find.text('Download verified update');
      expect(download, findsOneWidget);
      expect(focused(t, download), isTrue);
      expect(install, 0);
      await key(t, LogicalKeyboardKey.select);
      expect(install, 1);
      expect(backgroundPressed, 0);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(dialog, findsNothing);
      expect(background.hasPrimaryFocus, isTrue);
    },
  );
}
