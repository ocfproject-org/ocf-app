// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/stereo_prompt.dart';
import 'package:ocf_preview/welcome.dart';
import 'package:ocf_preview/windows_setup_update.dart';
import 'package:ocf_preview/windows_setup_update_action.dart';

Map<String, Object?> release(int n) {
  final version = '0.1.0-alpha.$n';
  final name = 'ocf-preview_${version}_windows-x64-setup.exe';
  final url =
      'https://github.com/ocfproject-org/ocf-app/releases/download/v$version/$name';
  return {
    'draft': false,
    'published_at': '2026-12-22',
    'tag_name': 'v$version',
    'body': 'Only this release',
    'assets': [
      {
        'name': name,
        'state': 'uploaded',
        'browser_download_url': url,
        'size': 8,
      },
      {
        'name': '$name.sha256',
        'state': 'uploaded',
        'browser_download_url': '$url.sha256',
        'size': 110,
      },
    ],
  };
}

void main() {
  test('marker exact and only newer published setup accepted', () {
    expect(matchesWindowsSetupChannel(windowsSetupChannel), isTrue);
    expect(
      matchesWindowsSetupChannel({...windowsSetupChannel, 'extra': 1}),
      isFalse,
    );
    final draft = release(247)..['draft'] = true;
    final malicious = release(248);
    ((malicious['assets'] as List).first as Map)['browser_download_url'] =
        'https://wrong.example/setup.exe';
    final offer = selectWindowsSetup([
      release(245),
      draft,
      malicious,
      release(246),
    ], '0.1.0-alpha.245')!;
    expect(offer.number, 246);
    expect(offer.notes, 'Only this release');
    expect(
      parseWindowsSetupReceipt('${'a' * 64}  ${offer.name}\n', offer),
      'a' * 64,
    );
    expect(
      () => parseWindowsSetupReceipt('${'a' * 64}  wrong.exe', offer),
      throwsFormatException,
    );
    expect(selectWindowsSetup([release(245)], '0.1.0-alpha.245'), isNull);
  });

  test('offered release excerpt strips large metadata and older entries', () {
    const version = '0.1.0-alpha.246';
    final body =
        '<!-- ${'m' * 20000} -->\n# OCF App $version\n'
        'Test release.\n## New features\n- **New** detail.\n'
        '## Fixes\n- Another detail.\nSource: private hash\n'
        '## Desktop downloads\nDo not include';
    final excerpt = windowsSetupNotesExcerpt(body, version);
    expect(excerpt, 'New features\n• New detail.\nFixes\n• Another detail.');
    expect(excerpt, isNot(contains('private hash')));
    expect(
      windowsSetupNotesExcerpt(
        '## Fixes\n- ${'a' * 2500}',
        version,
      ).runes.length,
      lessThanOrEqualTo(1100),
    );
    expect(
      windowsSetupNotesExcerpt(
        '## Fixes\n- Latest\n## 0.1.0-alpha.245\n- Old',
        version,
      ),
      'Fixes\n• Latest',
    );
  });

  test('published Alpha.247 maintenance note is visible without metadata', () {
    final row = release(247)
      ..['body'] = '# OCF App 0.1.0-alpha.247\n\n'
          'Test release.\n\n'
          '- Maintenance release. No user-facing app changes.\n\n'
          'Source: 26fe7ade4106cdd4c9662d9685bcaaefaec92efe\n'
          'Previous release source: c812a5412f312c127ab607e979e4b1250be20f06\n'
          '## Desktop downloads\n'
          'Only packages listed under Assets are available.\n';
    final offer = selectWindowsSetup([row], '0.1.0-alpha.246')!;
    expect(offer.notes, '• Maintenance release. No user-facing app changes.');
  });

  test('rejects mismatched, duplicate, malformed and non-setup assets', () {
    for (final mutate in <void Function(Map<String, Object?>)>[
      (row) => row['published_at'] = null,
      (row) => row['tag_name'] = 'v0.1.0-alpha.246.1',
      (row) => row['tag_name'] = 'v0.1.0-alpha.244',
      (row) => (row['assets'] as List).removeLast(),
      (row) => (row['assets'] as List).add((row['assets'] as List).first),
      (row) => ((row['assets'] as List).first as Map)['name'] =
          'ocf-preview_0.1.0-alpha.246_windows-x64.zip',
      (row) => ((row['assets'] as List).first as Map)['size'] = 0,
      (row) => ((row['assets'] as List).last as Map)['size'] = 513,
      (row) => ((row['assets'] as List).last as Map)['browser_download_url'] =
          'https://github.com/other/app/releases/download/fake/file.sha256',
      (row) =>
          ((row['assets'] as List).first as Map)['digest'] = 'sha512:deadbeef',
    ]) {
      final row = release(246);
      mutate(row);
      expect(selectWindowsSetup([row], '0.1.0-alpha.245'), isNull);
    }
    final row = release(246);
    ((row['assets'] as List).first as Map)['digest'] = 'sha256:${'a' * 64}';
    final offer = selectWindowsSetup([row], '0.1.0-alpha.245')!;
    expect(
      () => parseWindowsSetupReceipt('${'b' * 64}  ${offer.name}', offer),
      throwsFormatException,
    );
  });

  test(
    'staging reclamation requires aged exact receipt and installed version',
    () {
      final now = DateTime.utc(2026, 12, 22);
      final valid = {
        'schema': 1,
        'version': 246,
        'size': 123456,
        'sha256': 'a' * 64,
        'created': now.subtract(const Duration(days: 2)).millisecondsSinceEpoch,
      };
      Object? read(Object? data, {int installed = 246}) =>
          readWindowsSetupStagingReceipt(data, installed: installed, now: now);
      expect(read(valid), isNotNull);
      expect(read(valid, installed: 245), isNull);
      expect(
        read({
          ...valid,
          'created': now
              .subtract(const Duration(hours: 23))
              .millisecondsSinceEpoch,
        }),
        isNull,
      );
      expect(read({...valid, 'sha256': 'bad'}), isNull);
      expect(read({...valid, 'path': 'unexpected'}), isNull);
    },
  );

  test(
    'staged setup must still be a regular file of exact size and hash',
    () async {
      final dir = Directory.systemTemp.createTempSync('ocf-setup-bytes-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/fixture.exe')
        ..writeAsStringSync('fixture');
      final digest = sha256.convert(utf8Bytes).toString();
      expect(await StagedWindowsSetup(file, digest, 7).stillVerified(), isTrue);
      expect(
        await StagedWindowsSetup(file, digest, 8).stillVerified(),
        isFalse,
      );
      file.writeAsStringSync('changed');
      expect(
        await StagedWindowsSetup(file, digest, 7).stillVerified(),
        isFalse,
      );
      file.deleteSync();
      expect(
        await StagedWindowsSetup(file, digest, 7).stillVerified(),
        isFalse,
      );
    },
  );

  testWidgets('About update action never stages or executes before consent', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('ocf-install-test-');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    var checked = 0, staged = 0, opened = 0;
    final pending = Completer<bool>();
    final offer = selectWindowsSetup([release(246)], '0.1.0-alpha.245')!;
    Future<void> mount(bool eligible) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [AppLocalizations.delegate],
          home: Scaffold(
            body: WindowsSetupUpdateAction(
              eligible: eligible,
              version: '0.1.0-alpha.245',
              check: (_) async {
                checked++;
                return offer;
              },
              stage: (offer, _) async {
                staged++;
                final file = File('${dir.path}/fixture.exe')
                  ..writeAsStringSync('fixture');
                return StagedWindowsSetup(
                  file,
                  sha256.convert(utf8Bytes).toString(),
                  7,
                );
              },
              open: (_) async {
                opened++;
                return pending.future;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await mount(false);
    expect(find.text('Check for Windows updates'), findsNothing);
    expect(checked, 0);
    await mount(true);
    await tester.tap(find.text('Check for Windows updates'));
    await tester.pumpAndSettle();
    expect(checked, 1);
    expect(staged, 0);
    expect(opened, 0);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(staged, 0);
    expect(opened, 0);
    await tester.tap(find.text('Check for Windows updates'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Download setup'));
    await tester.pumpAndSettle();
    expect(find.textContaining('This installer is unsigned'), findsOneWidget);
    expect(staged, 1);
    expect(opened, 0);
    await tester.runAsync(() async {
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      for (
        var i = 0;
        i < 30 && File('${dir.path}/fixture.exe').existsSync();
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    expect(opened, 0);
    expect(File('${dir.path}/fixture.exe').existsSync(), isFalse);
    final clipboard = tester.binding.defaultBinaryMessenger;
    String? copied;
    clipboard.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => clipboard.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.tap(find.text('Check for Windows updates'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Download setup'));
    await tester.pumpAndSettle();
    expect(copied, isNull);
    await tester.runAsync(() async {
      await tester.tap(find.text('Copy installer path'));
      for (var i = 0; i < 30 && copied == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pumpAndSettle();
    expect(copied, '${dir.path}/fixture.exe');
    expect(find.textContaining('Installer path copied'), findsOneWidget);
    expect(find.text('Open Windows setup'), findsNothing);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(File(copied!).existsSync(), isTrue);
    expect(opened, 0);
    await tester.tap(find.text('Check for Windows updates'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Download setup'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Open Windows setup'));
      for (var i = 0; i < 30 && opened == 0; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(find.textContaining('Waiting for Windows'), findsOneWidget);
    expect(find.textContaining('Check the taskbar'), findsOneWidget);
    expect(find.textContaining('keep using OCF'), findsOneWidget);
    expect(find.text('Cancel'), findsNothing);
    expect(find.text('Dismiss'), findsOneWidget);
    // An OS prompt may outlast the foreground dialog. Elapsed time is not
    // evidence of failure and must never unlock a second installer.
    await tester.pump(const Duration(seconds: 90));
    expect(opened, 1);
    expect(find.text('Open Windows setup'), findsNothing);
    expect(find.text('Copy installer path'), findsNothing);
    expect(find.text('Dismiss'), findsOneWidget);
    await tester.tap(find.text('Dismiss'));
    await tester.pumpAndSettle();
    final counts = (checked, staged, opened);
    await tester.tap(find.text('Check for Windows updates'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Waiting for Windows'), findsOneWidget);
    expect(find.text('Dismiss'), findsOneWidget);
    expect(find.text('Download setup'), findsNothing);
    expect(find.text('Copy installer path'), findsNothing);
    expect((checked, staged, opened), counts);
    await tester.runAsync(() async {
      pending.complete(false);
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pumpAndSettle();
    expect(find.text('Copy installer path'), findsOneWidget);
    expect(find.text('Open Windows setup'), findsNothing);
  });
  testWidgets(
    'ordinary Settings About excludes a portable or unsupported runner',
    (tester) async {
      final dir = Directory.systemTemp.createTempSync('ocf-setup-settings-');
      addTearDown(() => dir.deleteSync(recursive: true));
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: ListeningPage(
            themeMode: ThemeMode.light,
            onThemeChanged: (_) {},
            welcome: LocalWelcomeStore(root: dir),
            stereoPrompt: LocalStereoPromptStore(root: dir),
            createEngine: () => throw StateError('not needed for Settings'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings').last);
      await tester.pumpAndSettle();
      expect(find.text('About OCF'), findsOneWidget);
      expect(find.text('Check for Windows updates'), findsNothing);
    },
  );

  testWidgets(
    'moving focus can dispose About launcher without losing consent',
    (tester) async {
      final showLauncher = ValueNotifier(true);
      addTearDown(showLauncher.dispose);
      final offer = selectWindowsSetup([release(246)], '0.1.0-alpha.245')!;
      var staged = false;
      var opened = false;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [AppLocalizations.delegate],
          home: Scaffold(
            body: ValueListenableBuilder<bool>(
              valueListenable: showLauncher,
              builder: (_, show, _) => show
                  ? WindowsSetupUpdateAction(
                      eligible: true,
                      version: '0.1.0-alpha.245',
                      check: (_) async => offer,
                      stage: (_, _) async {
                        staged = true;
                        throw const FormatException('synthetic staged failure');
                      },
                      open: (_) async {
                        opened = true;
                        return true;
                      },
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Check for Windows updates'));
      await tester.pumpAndSettle();
      showLauncher.value = false;
      await tester.pumpAndSettle();
      expect(staged, isFalse);
      await tester.tap(find.widgetWithText(FilledButton, 'Download setup'));
      await tester.pumpAndSettle();
      expect(staged, isTrue);
      expect(
        find.textContaining('Could not verify the Windows update'),
        findsOneWidget,
      );
      expect(opened, isFalse);
    },
  );

  testWidgets(
    'verification failure exposes fallback but never opens it automatically',
    (tester) async {
      var openedSetup = false, openedRelease = false;
      final offer = selectWindowsSetup([release(246)], '0.1.0-alpha.245')!;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [AppLocalizations.delegate],
          home: Scaffold(
            body: WindowsSetupUpdateAction(
              eligible: true,
              version: '0.1.0-alpha.245',
              check: (_) async => offer,
              stage: (_, _) async =>
                  throw const FormatException('hash mismatch'),
              open: (_) async {
                openedSetup = true;
                return true;
              },
              openReleasePage: () async {
                openedRelease = true;
                return true;
              },
            ),
          ),
        ),
      );
      await tester.tap(find.text('Check for Windows updates'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Download setup'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Could not verify the Windows update'),
        findsOneWidget,
      );
      expect(openedSetup, isFalse);
      expect(openedRelease, isFalse);
      await tester.tap(find.text('GitHub'));
      expect(openedRelease, isTrue);
      expect(openedSetup, isFalse);
    },
  );
}

const utf8Bytes = [102, 105, 120, 116, 117, 114, 101];
