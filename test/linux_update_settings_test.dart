// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/desktop_update_notice.dart';
import 'package:ocf_preview/linux_deb_update.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/linux_update_settings.dart';

import 'desktop_update_notice_test.dart' as fixture;

void main() {
  test('DEB writes cover TLS chunk and fixed-buffer seams without accepting short or oversized payloads', () async {
    final dir = await Directory.systemTemp.createTemp('ocf-deb-write-');
    addTearDown(() => dir.delete(recursive: true));
    final file = await File('${dir.path}/download.deb').create();
    final contents = List.generate(512 * 1024 + 73, (i) => i % 251);
    final chunks = [
      contents.sublist(0, 7),
      contents.sublist(7, 512 * 1024 + 45),
      <int>[],
      contents.sublist(512 * 1024 + 45),
    ].cast<List<int>>();
    Future<void> write(int size) => writeLinuxDebDownload(
      Stream.fromIterable(chunks),
      file,
      expectedBytes: size,
      remaining: () => const Duration(seconds: 5),
    );
    await write(contents.length);
    expect(await file.readAsBytes(), contents);
    await expectLater(write(contents.length - 1), throwsFormatException);
    await expectLater(write(contents.length + 1), throwsFormatException);
  });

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
      reservationGeneration: await reservation.readAsString(),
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
    await file.writeAsString('replacement generation');
    await expectLater(
      staged.discard(),
      throwsA(LinuxDebStagingProblem.occupied),
    );
    expect(await file.readAsString(), 'replacement generation');
  });

  test('recover revalidates real Debian metadata and bytes; stale, missing or corrupted files cannot reopen', () async {
    final runtime = await Directory.systemTemp.createTemp('ocf-deb-recover-');
    addTearDown(() => runtime.delete(recursive: true));
    final payload = Directory('${runtime.path}/payload/DEBIAN');
    await payload.create(recursive: true);
    final control = File('${payload.path}/control');
    Future<void> build(File output, int build) async {
      await control.writeAsString(
        'Package: ocf-preview\nVersion: 0.1.0~alpha.$build-1\n'
        'Architecture: amd64\nMaintainer: OCF Test <test@example.invalid>\n'
        'Description: Safe synthetic package, never installed\n',
      );
      final process = await Process.run('/usr/bin/dpkg-deb', [
        '--build',
        payload.parent.path,
        output.path,
      ]);
      expect(process.exitCode, 0, reason: process.stderr as String);
    }

    final slot = await reserveLinuxDebStagingSlot(runtime);
    final file = File(
      '${slot.parent.path}/ocf-preview_0.1.0-alpha.224_linux_amd64.deb',
    );
    final receipt = File('${slot.parent.path}/verified.json');
    Future<void> journal() async {
      final bytes = await file.readAsBytes();
      await receipt.writeAsString(
        jsonEncode({
          'schema': 1,
          'generation': await slot.readAsString(),
          'build': 224,
          'bytes': bytes.length,
          'sha256': sha256.convert(bytes).toString(),
        }),
      );
    }

    Future<StagedLinuxDeb?> recover([int build = 223]) =>
        recoverLinuxDebStagingFrom(
          runtime,
          probe: () async => fixture.installed(build: build),
        );

    await build(file, 224);
    expect(
      await recover(),
      isNull,
      reason: 'Incomplete download is not recoverable.',
    );
    await journal();
    final chosen = (await recover())!;
    expect(chosen.file.path, file.path);
    expect(chosen.canReopen, true);
    expect(chosen.releasePage.path, endsWith('/v0.1.0-alpha.224'));
    final device = fixture.installed();
    expect(
      await recoverLinuxDebStagingFrom(
        runtime,
        probe: () async => device,
        publisher: (tag) async {
          expect(tag, 'v0.1.0-alpha.224');
          return null;
        },
      ),
      isNull,
      reason: 'A local journal does not authorize reopening.',
    );
    final artifact = await file.readAsBytes();
    final digest = sha256.convert(artifact).toString();
    const tag = 'v0.1.0-alpha.224';
    const name = 'ocf-preview_0.1.0-alpha.224_linux_amd64.deb';
    final checksum = utf8.encode('$digest  $name\n');
    final offers = parseDesktopPreviewReleases(
      fixture.feed([
        fixture.release(
          224,
          assets: [
            fixture.asset(tag, name, artifact.length, digest),
            fixture.asset(
              tag,
              'SHA256SUMS-linux.txt',
              checksum.length,
              sha256.convert(checksum).toString(),
            ),
          ],
        ),
      ]),
      device,
    );
    final offered = selectDesktopPreviewNotice(device, offers, {
      offers.single.checksum: checksum,
    })!;
    final checked = await recoverLinuxDebStagingFrom(
      runtime,
      probe: () async => device,
      publisher: (seen) async {
        expect(seen, tag);
        return offered;
      },
    );
    expect(checked?.file.path, file.path);
    final stale = (await recover(224))!;
    expect(stale.canReopen, false);
    expect(await stale.requestSystemInstaller(), false);
    final bytes = await file.readAsBytes();
    bytes[bytes.length - 1] ^= 1;
    await file.writeAsBytes(bytes);
    expect(await recover(), isNull);
    await build(file, 225);
    await journal();
    expect(
      await recover(),
      isNull,
      reason: 'A matching checksum is not enough.',
    );
    final elsewhere = File('${runtime.path}/elsewhere.deb');
    await build(elsewhere, 224);
    await file.delete();
    await Link(file.path).create(elsewhere.path);
    await journal();
    expect(await recover(), isNull);
    await Link(file.path).delete();
    await build(file, 224);
    await journal();
    await (await recover())!.discard();
    expect(await file.exists(), false);
    expect(await receipt.exists(), false);
    expect(await slot.exists(), false);
  }, skip: !Platform.isLinux);

  testWidgets(
    'Settings reopens a recovered package only after a fresh local recheck',
    (tester) async {
      final copy = await AppLocalizations.delegate.load(const Locale('en'));
      var recoveries = 0;
      var requests = 0;
      var changed = false;
      final restored = StagedLinuxDeb(
        File('/run/user/1000/example.deb'),
        Uri.https('github.com'),
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: LinuxUpdateSettings(
              probe: () async => fixture.installed(),
              check: () async => throw StateError('unexpected release check'),
              stage: (_) async => throw StateError('unexpected download'),
              recover: () async => restored,
              reverify: () async {
                recoveries++;
                return changed ? null : restored;
              },
              openInstaller: (seen) async {
                expect(seen, same(restored));
                requests++;
                return true;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(recoveries, 0);
      expect(requests, 0);
      expect(find.text(restored.file.path), findsNothing);
      await tester.tap(find.text(copy.linuxUpdateReopen));
      await tester.pumpAndSettle();
      expect(recoveries, 1);
      expect(requests, 1);
      expect(find.text(copy.linuxUpdateSent), findsOneWidget);
      changed = true;
      await tester.tap(find.text(copy.linuxUpdateReopen));
      await tester.pumpAndSettle();
      expect(recoveries, 2);
      expect(requests, 1);
      expect(find.text(copy.linuxUpdateReopenFailed), findsOneWidget);
      expect(find.text(restored.file.path), findsNothing);
      expect(find.text(copy.linuxUpdateCopy), findsNothing);
    },
  );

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
                recover: () async => null,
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
