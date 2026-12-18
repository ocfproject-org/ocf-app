// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/about.dart';
import 'package:ocf_preview/direct_release_selection.dart';
import 'package:ocf_preview/direct_update_notes.dart';
import 'package:ocf_preview/direct_update_preferences.dart';
import 'package:ocf_preview/direct_update_settings.dart';

final _fingerprint = 'a' * 64;
const _tag = 'v0.1.0-alpha.225';
const _history = '''
## Unreleased
Unreleased detail

## 0.1.0-alpha.226 — release
Future detail

## 0.1.0-alpha.225 — release
- Only the target detail

## 0.1.0-alpha.224 — release
Previous detail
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
  file: 'ocf-preview_0.1.0-alpha.225_android_arm64.apk',
  signerSha256: _fingerprint,
  sha256: _fingerprint,
  bytes: 32 * 1024 * 1024,
  build: 2225,
  minimumSystem: 24,
  prerelease: true,
);

Widget host(Widget child) => MaterialApp(
  home: Scaffold(body: ListView(children: [child])),
);

void main() {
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
    expect(find.textContaining('Previous detail'), findsNothing);
    expect(find.textContaining('Future detail'), findsNothing);
    expect(find.text('Download size: 32 MiB'), findsOneWidget);
    expect(find.text('Full changelog'), findsOneWidget);
    await tester.tap(find.text('Open GitHub release'));
    await tester.pumpAndSettle();
    expect(opened.single, directReleasePage(offer()));
    expect(find.text('Update 0.1.0-alpha.225 is available'), findsOneWidget);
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
