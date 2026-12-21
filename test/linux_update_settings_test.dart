// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/desktop_update_notice.dart';
import 'package:ocf_preview/linux_deb_update.dart';
import 'package:ocf_preview/linux_update_settings.dart';

import 'desktop_update_notice_test.dart' as fixture;

void main() {
  testWidgets(
    'installed About control checks, shows exact notes, and requires confirmation before fallback',
    (tester) async {
      final device = fixture.installed();
      final candidates = parseDesktopPreviewReleases(
        fixture.feed([fixture.release(224)]),
        device,
      );
      final offer = selectDesktopPreviewNotice(device, candidates, {
        candidates.single.checksum: fixture.linuxChecksum(224),
      })!;
      var checks = 0;
      var downloads = 0;
      var requests = 0;
      final staged = StagedLinuxDeb(
        File('/tmp/fixture.deb'),
        offer.releasePage,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LinuxUpdateSettings(
              probe: () async => device,
              check: () async {
                checks++;
                return offer;
              },
              stage: (seen) async {
                expect(seen, same(offer));
                downloads++;
                return staged;
              },
              openInstaller: (seen) async {
                expect(seen, same(staged));
                requests++;
                return false;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(checks, 0);
      await tester.tap(find.text('Check for GitHub preview updates'));
      await tester.pumpAndSettle();
      expect(checks, 1);
      await tester.tap(find.text('Read exact release notes'));
      await tester.pumpAndSettle();
      expect(find.text(offer.exactNotes), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Install this GitHub preview'));
      await tester.pumpAndSettle();
      expect(find.text('Download v0.1.0-alpha.224?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(downloads, 0);
      expect(requests, 0);
      await tester.tap(find.text('Install this GitHub preview'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Download and open installer'));
      await tester.pumpAndSettle();
      expect(downloads, 1);
      expect(requests, 1);
      expect(find.text(staged.file.path), findsOneWidget);
      expect(find.text('Open exact release on GitHub'), findsOneWidget);
    },
  );

  testWidgets('unmarked package does not display an actionable check', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: LinuxUpdateSettings(probe: () async => null)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Check for GitHub preview updates'), findsNothing);
  });
}
