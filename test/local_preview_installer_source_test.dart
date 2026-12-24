// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/direct_release_selection.dart';
import 'package:ocf_preview/local_preview_installer.dart';
import 'package:ocf_preview/preview_apk_preparation.dart';

final _bytes = [1, 2, 3, 4];
final _fingerprint = 'a' * 64;
final InstalledDirectChannel _preview = (
  directDistribution: true,
  includePrereleases: true,
  platform: 'android',
  architecture: 'arm64-v8a',
  identity: 'org.ocfproject.ocf.preview',
  signerSha256: _fingerprint,
  build: 2223,
  system: 35,
);
final DirectReleaseAsset _offer = (
  tag: 'v0.1.0-alpha.224',
  file: 'ocf-preview_0.1.0-alpha.224_android_arm64.apk',
  platform: 'android',
  architecture: 'arm64-v8a',
  identity: _preview.identity,
  signerSha256: _fingerprint,
  sha256: sha256.convert(_bytes).toString(),
  bytes: _bytes.length,
  build: 2224,
  minimumSystem: 24,
  prerelease: true,
);

void main() {
  test('denied OCF source is zero fetches; approving alone does nothing; explicit retry fetches once', () async {
    final staging = await Directory.systemTemp.createTemp('ocf-source-check-');
    addTearDown(() => staging.delete(recursive: true));
    var fetches = 0;
    var staged = 0;
    var handoffs = 0;
    var status = 'sourceNotAllowed';
    final preparation = PreviewApkPreparation(
      installed: _preview,
      stagingRoot: () async {
        staged++;
        return staging;
      },
      verifyArchive: (_, _) async => true,
      open: (uri, _) async {
        fetches++;
        expect(uri.host, 'github.com');
        return (
          status: 200,
          location: null,
          length: _bytes.length,
          bytes: Stream.value(_bytes),
          close: () {},
        );
      },
    );
    final flow = LocalPreviewInstaller.withOperations(
      _preview,
      sourceStatus: () async => status,
      prepare: (_, asset, {cancel, onProgress}) =>
          preparation.prepare(asset, cancel: cancel, onProgress: onProgress),
      handoff: (stage, asset) async {
        handoffs++;
        expect(asset, _offer);
        return 'handedOff';
      },
      cancelHandoff: (_) async {},
    );
    expect(
      await flow.prepareAndHandoff(_offer),
      PreviewInstallOutcome.sourceNotAllowed,
    );
    expect((fetches, staged, handoffs), (0, 0, 0));
    status = 'ready';
    // Returning from Android Settings is not a command to fetch or install.
    await Future<void>.delayed(Duration.zero);
    expect((fetches, staged, handoffs), (0, 0, 0));
    expect(
      await flow.prepareAndHandoff(_offer),
      PreviewInstallOutcome.handedOff,
    );
    expect((fetches, staged, handoffs), (1, 1, 1));
  });

  test('explicit manual save verifies and exports without installer permission or install handoff', () async {
    final staging = await Directory.systemTemp.createTemp('ocf-manual-save-');
    addTearDown(() => staging.delete(recursive: true));
    var verified = 0;
    var saved = 0;
    final preparation = PreviewApkPreparation(
      installed: _preview,
      stagingRoot: () async => staging,
      verifyArchive: (_, asset) async { expect(asset, _offer); verified++; return true; },
      open: (_, _) async => (status: 200, location: null, length: _bytes.length,
        bytes: Stream.value(_bytes), close: () {}),
    );
    final flow = LocalPreviewInstaller.withOperations(_preview,
      sourceStatus: () async => 'sourceNotAllowed',
      prepare: (_, asset, {cancel, onProgress}) => preparation.prepare(asset, cancel: cancel, onProgress: onProgress),
      handoff: (_, _) async => throw StateError('Manual save cannot hand off an install'),
      save: (stage, asset) async {
        expect(verified, 1);
        expect(asset, _offer);
        expect(await File('${staging.path}/$stage/payload.apk').readAsBytes(), _bytes);
        saved++;
        return 'saved';
      }, cancelHandoff: (_) async {},
    );
    expect(await flow.prepareAndHandoff(_offer), PreviewInstallOutcome.sourceNotAllowed);
    expect((verified, saved), (0, 0));
    expect(await flow.prepareAndSave(_offer), PreviewInstallOutcome.savedForManualInstall);
    expect((verified, saved), (1, 1));
    expect(await staging.list().toList(), isEmpty);
  });

  test(
    'cancelling while source capability is unresolved never starts fetching',
    () async {
      final status = Completer<String>();
      final cancel = Completer<void>();
      final flow = LocalPreviewInstaller.withOperations(
        _preview,
        sourceStatus: () => status.future,
        prepare: (_, _, {cancel, onProgress}) async =>
            throw StateError('unexpected transfer'),
        handoff: (_, _) async => throw StateError('unexpected installer'),
        cancelHandoff: (_) async {},
      );
      final attempt = flow.prepareAndHandoff(_offer, cancel: cancel.future);
      cancel.complete();
      status.complete('ready');
      expect(await attempt, PreviewInstallOutcome.cancelled);
    },
  );

  test(
    'OS cancel/retry revalidates one app-owned path on each explicit press',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-repeat-');
      addTearDown(() => root.delete(recursive: true));
      var fetches = 0;
      final checks = <(String, DirectReleaseAsset)>[];
      var source = 'ready';
      var nativeResult = 'handedOff';
      final preparation = PreviewApkPreparation(
        installed: _preview,
        stagingRoot: () async => root.listSync().length < 2 ? root : null,
        verifyArchive: (_, _) async => true,
        open: (_, _) async {
          fetches++;
          return (
            status: 200,
            location: null,
            length: _bytes.length,
            bytes: Stream.value(_bytes),
            close: () {},
          );
        },
      );
      final flow = LocalPreviewInstaller.withOperations(
        _preview,
        sourceStatus: () async => source,
        prepare: (_, asset, {cancel, onProgress}) =>
            preparation.prepare(asset, cancel: cancel, onProgress: onProgress),
        handoff: (stage, asset) async {
          checks.add((stage, asset));
          expect(
            File('${root.path}/$stage/payload.apk').readAsBytesSync(),
            _bytes,
          );
          return nativeResult;
        },
        cancelHandoff: (_) async {},
      );

      for (var attempt = 0; attempt < 3; attempt++) {
        expect(
          await flow.prepareAndHandoff(_offer),
          PreviewInstallOutcome.handedOff,
        );
      }
      expect(fetches, 1);
      expect(checks.length, 3);
      expect(checks.toSet().length, 1);
      expect(root.listSync().length, 1);

      source = 'sourceNotAllowed';
      expect(
        await flow.prepareAndHandoff(_offer),
        PreviewInstallOutcome.sourceNotAllowed,
      );
      source = 'unavailable';
      expect(
        await flow.prepareAndHandoff(_offer),
        PreviewInstallOutcome.unavailable,
      );
      expect(checks.length, 3);
      expect(fetches, 1);
      source = 'ready';

      const tag = 'v0.1.0-alpha.225';
      final DirectReleaseAsset other = (
        tag: tag,
        file: 'ocf-preview_0.1.0-alpha.225_android_arm64.apk',
        platform: _offer.platform,
        architecture: _offer.architecture,
        identity: _offer.identity,
        signerSha256: _offer.signerSha256,
        sha256: _offer.sha256,
        bytes: _offer.bytes,
        build: 2225,
        minimumSystem: _offer.minimumSystem,
        prerelease: _offer.prerelease,
      );
      expect(
        await flow.prepareAndHandoff(other),
        PreviewInstallOutcome.handedOff,
      );
      expect(fetches, 2);
      expect(checks.last.$1, isNot(checks.first.$1));
      expect(checks.last.$2, other);
      expect(root.listSync().length, 2);
      nativeResult = 'invalidPackage';
      expect(
        await flow.prepareAndHandoff(other),
        PreviewInstallOutcome.invalidPackage,
      );
      expect(checks.length, 5);
      expect(checks.last.$1, checks[3].$1);
      expect(
        root.listSync().length,
        2,
      ); // Never delete an already handed-off URI.
    },
  );

  test('Play and Labs fail before any source probe or transfer', () async {
    for (final identity in ['org.ocfproject.ocf', 'org.ocfproject.ocf.labs']) {
      final InstalledDirectChannel other = (
        directDistribution: true,
        includePrereleases: true,
        platform: 'android',
        identity: identity,
        architecture: _preview.architecture,
        signerSha256: _preview.signerSha256,
        build: _preview.build,
        system: _preview.system,
      );
      final flow = LocalPreviewInstaller.withOperations(
        other,
        sourceStatus: () async => throw StateError('unexpected probe'),
        prepare: (_, _, {cancel, onProgress}) async =>
            throw StateError('unexpected transfer'),
        handoff: (_, _) async => throw StateError('unexpected installer'),
        cancelHandoff: (_) async {},
      );
      expect(
        await flow.prepareAndHandoff(_offer),
        PreviewInstallOutcome.unavailable,
      );
    }
  });
}
