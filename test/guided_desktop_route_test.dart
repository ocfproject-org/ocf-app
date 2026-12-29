// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/desktop_guided_viewport.dart';
import 'package:ocf_preview/guided_native_viewport.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'shared guided desktop route requires both build marks and native readiness',
    (tester) async {
      if (!Platform.isLinux && !Platform.isWindows) return;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      Object ready = false;
      final capabilityCalls = <String>[];
      String nativeMode = 'capability';
      const expectedMode = desktopGuidedHostProduction
          ? 'productionCapability'
          : 'capability';
      messenger.setMockMethodCallHandler(desktopGuidedHostChannel, (
        call,
      ) async {
        if (call.method == 'capability' ||
            call.method == 'productionCapability') {
          capabilityCalls.add(call.method);
          return call.method == nativeMode ? ready : false;
        }
        if (call.method == 'create') return {'id': 1, 'textureId': 2};
        return true;
      });
      addTearDown(
        () =>
            messenger.setMockMethodCallHandler(desktopGuidedHostChannel, null),
      );
      expect(await initializeDesktopGuidedViewport(), false);
      expect(guidedDesktopPlatformAvailable, false);
      ready = true;
      const admitted =
          bool.fromEnvironment('OCF_MAIN_GUIDED_VISUALS') &&
          desktopGuidedHostMarked;
      // A proof-native bool must never admit production Dart, nor vice versa.
      if (admitted && desktopGuidedHostProduction) {
        expect(await initializeDesktopGuidedViewport(), false);
      }
      nativeMode = expectedMode;
      expect(await initializeDesktopGuidedViewport(), admitted);
      expect(guidedDetailedPlatformAvailable, admitted);
      expect(
        capabilityCalls,
        List.filled(
          admitted ? (desktopGuidedHostProduction ? 3 : 2) : 0,
          expectedMode,
        ),
      );
      if (admitted) {
        int? id;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 320,
                height: 200,
                child: GuidedNativeViewport(
                  viewType: 'org.ocfproject.ocf.labs/stillwater',
                  creationParams: const {'locale': 'en'},
                  onCreated: (value) => id = value,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(find.byType(DesktopGuidedViewport), findsOneWidget);
        expect(find.byType(Texture), findsOneWidget);
        expect(id, 1);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }
      ready = 'true';
      expect(await initializeDesktopGuidedViewport(), false);
      ready = false;
      expect(await initializeDesktopGuidedViewport(), false);
      expect(guidedDetailedPlatformAvailable, false);
    },
  );
}
