// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/direct_update_settings.dart';
import 'package:ocf_preview/local_preview_installer.dart';

final _offer = (
  asset: (
    tag: 'v0.1.0-alpha.224',
    file: 'ocf-preview_0.1.0-alpha.224_android_arm64.apk',
    platform: 'android',
    architecture: 'arm64-v8a',
    identity: 'org.ocfproject.ocf.preview',
    signerSha256: 'a' * 64,
    sha256: 'b' * 64,
    bytes: 200,
    build: 2224,
    minimumSystem: 24,
    prerelease: true,
  ),
  changelog: '## 0.1.0-alpha.224\n- Only this build',
);

Widget host({
  RequestPreviewInstall? install,
  RequestPreviewInstall? save,
  Future<bool> Function()? openDownloads,
  Future<bool> Function(Uri)? openLink,
}) => MaterialApp(
  home: Scaffold(
    body: Builder(
      builder: (context) => TextButton(
        onPressed: () =>
            showDirectUpdateOffer(context, _offer, openLink, install: install, save: save, openDownloads: openDownloads),
        child: const Text('Details'),
      ),
    ),
  ),
);

void main() {
  testWidgets('builds with no installer offer expose only GitHub actions', (
    tester,
  ) async {
    await tester.pumpWidget(host(openLink: (_) async => true));
    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();
    expect(find.text('Open GitHub release'), findsOneWidget);
    expect(find.text('Download verified update'), findsNothing);
  });

  testWidgets(
    'only an explicit tap starts download; progress and cancel are visible',
    (tester) async {
      var started = 0;
      var cancelled = false;
      await tester.pumpWidget(
        host(
          openLink: (_) async => true,
          install: (asset, {cancel, onProgress}) async {
            started++;
            expect(asset, _offer.asset);
            onProgress?.call(100, 200);
            await cancel;
            cancelled = true;
            return PreviewInstallOutcome.cancelled;
          },
        ),
      );
      await tester.tap(find.text('Details'));
      await tester.pumpAndSettle();
      expect(started, 0);
      await tester.tap(find.text('Download verified update'));
      await tester.pump();
      expect(started, 1);
      expect(find.text('Downloading update… 50%'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      await tester.tap(find.text('Cancel download'));
      await tester.pumpAndSettle();
      expect(cancelled, isTrue);
      expect(find.text('Update download cancelled.'), findsOneWidget);
      expect(find.text('Open GitHub release'), findsOneWidget);
    },
  );

  testWidgets(
    'unapproved source reports a clean stop and retains GitHub fallback',
    (tester) async {
      final opened = <Uri>[];
      await tester.pumpWidget(
        host(
          install: (_, {cancel, onProgress}) async =>
              PreviewInstallOutcome.sourceNotAllowed,
          openLink: (uri) async {
            opened.add(uri);
            return true;
          },
        ),
      );
      await tester.tap(find.text('Details'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Download verified update'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Nothing was installed'), findsOneWidget);
      await tester.tap(find.text('Open GitHub release'));
      await tester.pumpAndSettle();
      expect(
        opened.single.path,
        '/ocfproject-org/ocf-app/releases/tag/v0.1.0-alpha.224',
      );
    },
  );

  testWidgets('manual save and opening Downloads each require explicit taps', (tester) async {
    var installs = 0;
    var saves = 0;
    var opens = 0;
    await tester.pumpWidget(host(
      install: (_, {cancel, onProgress}) async {
        installs++;
        return PreviewInstallOutcome.sourceNotAllowed;
      },
      save: (asset, {cancel, onProgress}) async {
        expect(asset, _offer.asset);
        saves++;
        return PreviewInstallOutcome.savedForManualInstall;
      },
      openDownloads: () async { opens++; return false; },
    ));
    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();
    expect(find.text('Save verified APK to Downloads'), findsNothing);
    await tester.tap(find.text('Download verified update'));
    await tester.pumpAndSettle();
    expect((installs, saves, opens), (1, 0, 0));
    await tester.ensureVisible(find.text('Save verified APK to Downloads'));
    await tester.tap(find.text('Save verified APK to Downloads'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Verified APK saved to Downloads'), findsOneWidget);
    expect((installs, saves, opens), (1, 1, 0));
    expect(find.text('Update installed'), findsNothing);
    await tester.ensureVisible(find.text('Open Downloads'));
    await tester.tap(find.text('Open Downloads'));
    await tester.pumpAndSettle();
    expect((installs, saves, opens), (1, 1, 1));
    expect(find.textContaining('Open the Files app and choose Downloads'), findsOneWidget);
  });

  testWidgets(
    'successful handoff describes Android confirmation, not installation',
    (tester) async {
      final release = Completer<void>();
      await tester.pumpWidget(
        host(
          install: (_, {cancel, onProgress}) async {
            onProgress?.call(200, 200);
            await release.future;
            return PreviewInstallOutcome.handedOff;
          },
        ),
      );
      await tester.tap(find.text('Details'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Download verified update'));
      await tester.pump();
      expect(find.text('Verifying the downloaded APK…'), findsOneWidget);
      release.complete();
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Android will ask you to confirm'),
        findsOneWidget,
      );
      expect(find.text('Update installed'), findsNothing);
    },
  );
}
