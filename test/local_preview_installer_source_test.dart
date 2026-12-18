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
