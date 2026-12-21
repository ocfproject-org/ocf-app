// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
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

  testWidgets('About update action never stages or executes before consent', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('ocf-install-test-');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    var checked = 0, staged = 0, opened = 0;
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
                return true;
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
    await tester.pump(const Duration(milliseconds: 400));
    expect(checked, 1);
    expect(staged, 0);
    expect(opened, 0);
    await tester.tap(find.widgetWithText(FilledButton, 'Download setup'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('This installer is unsigned'), findsOneWidget);
    expect(staged, 1);
    expect(opened, 0);
    await tester.runAsync(() async {
      await tester.tap(find.text('Cancel'));
      await tester.pump(const Duration(milliseconds: 400));
      for (var i = 0; i < 30 && dir.existsSync(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    expect(opened, 0);
    expect(dir.existsSync(), isFalse);
  });
}

const utf8Bytes = [102, 105, 120, 116, 117, 114, 101];
