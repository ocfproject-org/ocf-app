// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/direct_update_settings.dart';
import 'package:ocf_preview/android_update_transport.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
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
  Future<bool> Function()? openSourceSettings,
  Future<bool> Function()? isSourceReady,
  DirectUpdateOffer? offer,
  Future<bool> Function(Uri)? openLink,
}) => MaterialApp(
  home: Scaffold(
    body: Builder(
      builder: (context) => TextButton(
        onPressed: () =>
            showDirectUpdateOffer(context, offer ?? _offer, openLink, install: install, save: save, openDownloads: openDownloads, openSourceSettings: openSourceSettings, isSourceReady: isSourceReady),
        child: const Text('Details'),
      ),
    ),
  ),
);

void main() {
  test('permission instructions are translated in all admitted locales', () {
    final expected = {'en': 'Check permission again', 'es': 'Volver a comprobar el permiso',
      'pt': 'Verificar novamente a permissão', 'fr': 'Vérifier à nouveau l’autorisation', 'zh': '重新检查安装权限'};
    for (final entry in expected.entries) {
      final copy = lookupAppLocalizations(Locale(entry.key));
      expect(copy.directInstallCheckPermission, entry.value);
      expect(copy.directInstallPermissionHint, isNotEmpty);
      expect(copy.directInstallCheckingPermission, isNotEmpty);
    }
     expect(lookupAppLocalizations(const Locale('pt', 'BR')).directInstallCheckPermission, 'Verificar a permissão novamente');
    expect(lookupAppLocalizations(const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans')).directInstallCheckPermission, '重新检查安装权限');
  });

  testWidgets('Preview denied permission preflight, manual fallback and explicit recheck without lifecycle', (tester) async {
    var ready = false, installCalls = 0, saveCalls = 0, settingsCalls = 0, statusCalls = 0;
    await tester.pumpWidget(host(offer: _offer,
      openLink: (_) async => true,
      install: (_, {cancel, onProgress}) async { installCalls++; return PreviewInstallOutcome.handedOff; },
      save: (_, {cancel, onProgress}) async { saveCalls++; return PreviewInstallOutcome.savedForManualInstall; },
      openDownloads: () async => true,
      openSourceSettings: () async { settingsCalls++; return true; },
      isSourceReady: () async { statusCalls++; return ready; },
    ));
    await tester.tap(find.text('Details')); await tester.pumpAndSettle();
    expect((statusCalls, settingsCalls, installCalls, saveCalls), (1, 0, 0, 0));
    expect(find.textContaining('Android has not approved OCF Preview'), findsOneWidget);
    expect(find.text('Download verified update'), findsNothing);
    final save = find.text('Save verified APK to Downloads');
    final settings = find.text('Open Android install settings');
    final recheck = find.text('Check permission again');
    await tester.ensureVisible(save); await tester.tap(save); await tester.pumpAndSettle();
    expect(saveCalls, 1); expect(installCalls, 0); expect(find.text('Open Downloads'), findsOneWidget);
    await tester.ensureVisible(settings); await tester.tap(settings); await tester.pumpAndSettle();
    expect(settingsCalls, 1); expect(installCalls, 0);
    // No lifecycle event: a deliberate read-only recheck clears the pending
    // state and permits another explicit settings tap, never a loop.
    await tester.ensureVisible(recheck); await tester.tap(recheck); await tester.pumpAndSettle();
    expect(statusCalls, 2); expect(settingsCalls, 1); expect(installCalls, 0);
    await tester.tap(settings); await tester.pumpAndSettle();
    ready = true;
    await tester.ensureVisible(recheck); await tester.tap(recheck); await tester.pumpAndSettle();
    expect(statusCalls, 3); expect(settingsCalls, 2); expect(installCalls, 0);
    expect(settings, findsNothing);
    final download = find.text('Download verified update');
    await tester.ensureVisible(download); await tester.tap(download); await tester.pumpAndSettle();
    expect(installCalls, 1); expect(find.textContaining('Android will ask you to confirm'), findsOneWidget);
  });
  testWidgets('ready source preflight is read-only and later denial is explicit', (tester) async {
    var checks = 0, installs = 0, launches = 0;
    await tester.pumpWidget(host(
      isSourceReady: () async { checks++; return true; },
      openSourceSettings: () async { launches++; return true; },
      install: (_, {cancel, onProgress}) async {
        installs++; return PreviewInstallOutcome.sourceNotAllowed;
      },
    ));
    await tester.tap(find.text('Details')); await tester.pumpAndSettle();
    expect((checks, installs, launches), (1, 0, 0));
    expect(find.text('Open Android install settings'), findsNothing);
    await tester.tap(find.text('Download verified update')); await tester.pumpAndSettle();
    expect((installs, launches), (1, 0));
    expect(find.text('Open Android install settings'), findsOneWidget);
    expect(find.text('Download verified update'), findsNothing);
  });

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
