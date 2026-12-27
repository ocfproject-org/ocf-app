// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/about.dart';
import 'package:ocf_preview/direct_release_selection.dart';
import 'package:ocf_preview/direct_update_notes.dart';
import 'package:ocf_preview/direct_update_preferences.dart';
import 'package:ocf_preview/direct_update_settings.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/local_preview_installer.dart';

final _fingerprint = 'a' * 64;
const _tag = 'v0.1.0-alpha.224';
const _history = '''
## Unreleased
Unreleased detail

## 0.1.0-alpha.225 — release
Future detail

## 0.1.0-alpha.224 — release
- Only the target detail

## 0.1.0-alpha.223 — release
Previous .223 detail

## 0.1.0-alpha.222 — release
Previous .222 detail
''';

InstalledDirectChannel installed({bool direct = true, bool labs = false}) => (
  directDistribution: direct,
  includePrereleases: true,
  platform: 'android',
  architecture: 'arm64-v8a',
  identity: labs ? 'org.ocfproject.ocf.labs' : 'org.ocfproject.ocf.preview',
  signerSha256: _fingerprint,
  build: 2222,
  system: 35,
);

DirectReleaseAsset offer() => (
  tag: _tag,
  platform: 'android',
  identity: installed().identity,
  architecture: installed().architecture,
  file: 'ocf-preview_0.1.0-alpha.224_android_arm64.apk',
  signerSha256: _fingerprint,
  sha256: _fingerprint,
  bytes: 32 * 1024 * 1024,
  build: 2224,
  minimumSystem: 24,
  prerelease: true,
);

Widget host(Widget child) => MaterialApp(
  home: Scaffold(body: ListView(children: [child])),
);

void main() {
  test('target heading and honest release history label are localized', () {
    final expected = {
      const Locale('en'): ('What’s new in', 'Release history on GitHub'),
      const Locale('es'): (
        'Novedades de la versión',
        'Historial de versiones en GitHub',
      ),
      const Locale('pt'): (
        'Novidades da versão',
        'Histórico de versões no GitHub',
      ),
      const Locale('pt', 'BR'): (
        'Novidades da versão',
        'Histórico de versões no GitHub',
      ),
    };
    for (final entry in expected.entries) {
      final l10n = lookupAppLocalizations(entry.key);
      expect(
        l10n.directUpdateWhatsNew('0.1.0-alpha.224'),
        '${entry.value.$1} 0.1.0-alpha.224',
      );
      expect(l10n.directUpdateReleaseHistory, entry.value.$2);
    }
  });

  test(
    'target notes exclude both older and newer sections and fail closed',
    () {
      expect(
        exactDirectUpdateNotes(_tag, _history),
        '- Only the target detail',
      );
      expect(exactDirectUpdateNotes(_tag, 'Cumulative changes only'), isNull);
      expect(exactDirectUpdateNotes(_tag, '$_history\n$_history'), isNull);
      expect(exactDirectUpdateNotes('v0.1.0-alpha.22', _history), isNull);
    },
  );

  test('both preferences persist independently in app-local storage', () async {
    final root = await Directory.systemTemp.createTemp('ocf-settings-test-');
    addTearDown(() => root.delete(recursive: true));
    final store = LocalDirectUpdatePreferenceStore(root: root);
    expect(await store.load(), (
      automaticallyCheck: false,
      showNotifications: false,
    ));
    await Future.wait([
      store.set(DirectUpdatePreference.automaticallyCheck, true),
      store.set(DirectUpdatePreference.showNotifications, true),
    ]);
    expect(await store.load(), (
      automaticallyCheck: true,
      showNotifications: true,
    ));
    await store.set(DirectUpdatePreference.automaticallyCheck, false);
    expect(await LocalDirectUpdatePreferenceStore(root: root).load(), (
      automaticallyCheck: false,
      showNotifications: true,
    ));
    await store.set(DirectUpdatePreference.showNotifications, false);
    expect(await store.load(), (
      automaticallyCheck: false,
      showNotifications: false,
    ));
  });

  testWidgets('manual check with both off, target only, and GitHub action', (
    tester,
  ) async {
    final prefs = _MemoryPreferences();
    final opened = <Uri>[];
    var checks = 0;
    await tester.pumpWidget(
      host(
        DirectUpdateSettings(
          installed: installed(),
          preferences: prefs,
          check: () async {
            checks++;
            return (asset: offer(), changelog: _history);
          },
          openLink: (uri) async {
            opened.add(uri);
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(checks, 0);
    await tester.tap(find.text('Show update notifications'));
    await tester.pumpAndSettle();
    expect(await prefs.load(), (
      automaticallyCheck: false,
      showNotifications: true,
    ));
    await tester.tap(find.text('Automatically check for updates'));
    await tester.pumpAndSettle();
    expect(await prefs.load(), (
      automaticallyCheck: true,
      showNotifications: true,
    ));
    await tester.tap(find.text('Show update notifications'));
    await tester.pumpAndSettle();
    expect(await prefs.load(), (
      automaticallyCheck: true,
      showNotifications: false,
    ));
    await tester.tap(find.text('Automatically check for updates'));
    await tester.pumpAndSettle();
    expect(checks, 0);
    await tester.tap(find.text('Check now'));
    await tester.pumpAndSettle();
    expect(checks, 1);
    expect(find.textContaining('Only the target detail'), findsOneWidget);
    expect(find.textContaining('Previous .223 detail'), findsNothing);
    expect(find.textContaining('Previous .222 detail'), findsNothing);
    expect(find.textContaining('0.1.0-alpha.223'), findsNothing);
    expect(find.textContaining('0.1.0-alpha.222'), findsNothing);
    expect(find.text('What’s new in 0.1.0-alpha.224'), findsOneWidget);
    expect(find.textContaining('Future detail'), findsNothing);
    expect(find.text('Download size: 32 MiB'), findsOneWidget);
    expect(find.text('Release history on GitHub'), findsOneWidget);
    await tester.tap(find.text('Open GitHub release'));
    await tester.pumpAndSettle();
    expect(opened.single, directReleasePage(offer()));
    final offerRow = find.text('Update 0.1.0-alpha.224 is available');
    expect(offerRow, findsOneWidget);
    await tester.tap(offerRow);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Release history on GitHub'));
    await tester.pumpAndSettle();
    expect(
      opened.last,
      Uri.https('github.com', '/ocfproject-org/ocf-app/releases'),
    );
    expect(checks, 1);
  });

  testWidgets('manual offer displays skipped release changes without already installed or future notes', (tester) async {
    await tester.pumpWidget(host(DirectUpdateSettings(
      installed: installed(), installedVersion: '0.1.0-alpha.222',
      preferences: _MemoryPreferences(),
      check: () async => (asset: offer(), changelog: _history),
      openLink: (_) async => true,
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check now'));
    await tester.pumpAndSettle();
    expect(find.text('Changes since 0.1.0-alpha.222'), findsOneWidget);
    expect(find.textContaining('Only the target detail'), findsOneWidget);
    expect(find.textContaining('Previous .223 detail'), findsOneWidget);
    expect(find.textContaining('Previous .222 detail'), findsNothing);
    expect(find.textContaining('Future detail'), findsNothing);
    expect(find.text('Release history on GitHub'), findsOneWidget);
  });

  testWidgets('permission settings return never starts an install automatically', (
    tester,
  ) async {
    var installCalls = 0;
    var settingsCalls = 0;
    var statusCalls = 0;
    var sourceReady = false;
    var settingsCanOpen = true;
    await tester.pumpWidget(
      host(
        DirectUpdateSettings(
          installed: installed(),
          preferences: _MemoryPreferences(),
          check: () async => (asset: offer(), changelog: _history),
          install: (asset, {cancel, onProgress}) async {
            installCalls++;
            return sourceReady
                ? PreviewInstallOutcome.handedOff
                : PreviewInstallOutcome.sourceNotAllowed;
          },
          openSourceSettings: () async {
            settingsCalls++;
            return settingsCanOpen;
          },
          isSourceReady: () async {
            statusCalls++;
            return sourceReady;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check now'));
    await tester.pumpAndSettle();
    final download = find.text('Download verified update');
    final settings = find.text('Open Android install settings');
    // Read-only preflight makes scoped permission the primary action before
    // any attempted download. Opening the offer cannot launch Settings.
    expect(settings, findsOneWidget);
    expect(download, findsNothing);
    expect(statusCalls, 1);
    expect(settingsCalls, 0);
    expect(installCalls, 0);

    // A failed settings launch leaves the ordinary denial and retry usable.
    settingsCanOpen = false;
    await tester.ensureVisible(settings);
    await tester.tap(settings);
    await tester.pumpAndSettle();
    expect(find.textContaining('Couldn’t open Android install settings'), findsOneWidget);
    expect(statusCalls, 2);
    expect(installCalls, 0);

    // Back from Settings without granting permission.
    settingsCanOpen = true;
    await tester.tap(settings);
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(statusCalls, 3);
    expect(installCalls, 0);
    expect(settings, findsOneWidget);

    // Returning after a grant rechecks, but only a fresh tap downloads.
    await tester.tap(settings);
    await tester.pumpAndSettle();
    sourceReady = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(settingsCalls, 3);
    expect(statusCalls, 4);
    expect(installCalls, 0);
    expect(settings, findsNothing);
    expect(find.textContaining('Android now allows OCF Preview'), findsOneWidget);
    await tester.ensureVisible(download);
    await tester.tap(download);
    await tester.pumpAndSettle();
    expect(installCalls, 1);
    expect(find.textContaining('Android will ask you to confirm'), findsOneWidget);
  });

  testWidgets('Play, Labs, and production without checker expose no controls', (
    tester,
  ) async {
    final prefs = _MemoryPreferences();
    for (final identity in [installed(direct: false), installed(labs: true)]) {
      await tester.pumpWidget(
        host(
          DirectUpdateSettings(
            key: UniqueKey(),
            installed: identity,
            preferences: prefs,
            check: () async =>
                throw StateError('Unexpected direct update check'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Check now'), findsNothing);
      expect(find.byType(SwitchListTile), findsNothing);
    }
    await tester.pumpWidget(host(const AppBuildInfoCard()));
    await tester.pumpAndSettle();
    expect(find.text('Check now'), findsNothing);
    expect(prefs.loads, 0);
  });
}

class _MemoryPreferences implements DirectUpdatePreferenceStore {
  bool automatic = false;
  bool notifications = false;
  int loads = 0;

  @override
  Future<DirectUpdatePreferences> load() async {
    loads++;
    return (automaticallyCheck: automatic, showNotifications: notifications);
  }

  @override
  Future<void> set(DirectUpdatePreference preference, bool value) async {
    switch (preference) {
      case DirectUpdatePreference.automaticallyCheck:
        automatic = value;
      case DirectUpdatePreference.showNotifications:
        notifications = value;
    }
  }
}
