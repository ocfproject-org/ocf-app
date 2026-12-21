// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/desktop_update_notice.dart';
import 'package:ocf_preview/linux_deb_update.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/linux_update_settings.dart';

import 'desktop_update_notice_test.dart' as fixture;

void main() {
  test('session reservation is exclusive and can be reused only after explicit removal', () async {
    final runtime = await Directory.systemTemp.createTemp('ocf-slot-test-');
    addTearDown(() => runtime.delete(recursive: true));
    final reservation = await reserveLinuxDebStagingSlot(runtime);
    final file = await File('${reservation.parent.path}/fixture.deb').create();
    await file.writeAsString('test bytes');
    final staged = StagedLinuxDeb(
      file,
      Uri.https('github.com'),
      reservation: reservation,
    );
    await expectLater(
      reserveLinuxDebStagingSlot(runtime),
      throwsA(LinuxDebStagingProblem.occupied),
    );
    expect(await file.readAsString(), 'test bytes');
    await staged.discard();
    expect(await file.exists(), isFalse);
    final next = await reserveLinuxDebStagingSlot(runtime);
    expect(await next.exists(), isTrue);
  });

  for (final locale in const [Locale('en'), Locale('es'), Locale('pt', 'BR')]) {
    testWidgets(
      'installed About control is localized, consent-gated and offers fallback: $locale',
      (tester) async {
        final copy = await AppLocalizations.delegate.load(locale);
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
            locale: locale,
            supportedLocales: const [
              Locale('en'),
              Locale('es'),
              Locale('pt', 'BR'),
            ],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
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
        await tester.tap(find.text(copy.linuxUpdateCheck));
        await tester.pumpAndSettle();
        expect(checks, 1);
        await tester.tap(find.text(copy.linuxUpdateNotes));
        await tester.pumpAndSettle();
        expect(find.text(offer.exactNotes), findsOneWidget);
        await tester.tap(find.text(copy.linuxUpdateClose));
        await tester.pumpAndSettle();
        await tester.tap(find.text(copy.linuxUpdateInstall));
        await tester.pumpAndSettle();
        expect(find.text(copy.linuxUpdatePrompt(offer.tag)), findsOneWidget);
        await tester.tap(find.text(copy.linuxUpdateCancel));
        await tester.pumpAndSettle();
        expect(downloads, 0);
        expect(requests, 0);
        await tester.tap(find.text(copy.linuxUpdateInstall));
        await tester.pumpAndSettle();
        await tester.tap(find.text(copy.linuxUpdateDownload));
        await tester.pumpAndSettle();
        expect(downloads, 1);
        expect(requests, 1);
        expect(find.text(staged.file.path), findsOneWidget);
        expect(find.text(copy.linuxUpdateGitHub), findsOneWidget);
        expect(find.text(copy.linuxUpdateFallback), findsOneWidget);
      },
    );
  }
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
