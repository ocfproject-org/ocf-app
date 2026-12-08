// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_function_guide.dart';
import 'package:ocf_preview/smart.dart';

/// Test-only adapter. Production transfer code still asks for its canonical
/// HTTPS URIs and keeps its exact origin, hash and redirect checks. Never use
/// this adapter in an installed app or against any non-loopback address.
class _StagedClient implements HttpClient {
  _StagedClient(this.origin);
  final Uri origin;
  final HttpClient _inner = HttpClient()..findProxy = (_) => 'DIRECT';
  final Set<String> seen = {};

  @override
  set connectionTimeout(Duration? value) => _inner.connectionTimeout = value;

  @override
  set autoUncompress(bool value) => _inner.autoUncompress = value;

  @override
  Future<HttpClientRequest> getUrl(Uri url) {
    if (url.scheme != 'https' ||
        url.host != 'ocfproject.org' ||
        url.port != 443 ||
        url.userInfo.isNotEmpty ||
        url.hasQuery ||
        url.hasFragment) {
      throw HttpException('Not a public OCF website content URL.', uri: url);
    }
    seen.add(url.path);
    return _inner.getUrl(origin.replace(path: url.path));
  }

  @override
  void close({bool force = false}) => _inner.close(force: force);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final address = Platform.environment['OCF_STAGED_WEBSITE_URL'];
  test(
    'current production readers accept the staged website contracts',
    () async {
      final uri = Uri.parse(address!);
      expect(uri.scheme, 'http');
      expect(uri.host, '127.0.0.1');
      expect(uri.hasPort, isTrue);
      expect(uri.port, inInclusiveRange(1024, 65535));
      expect(uri.path, anyOf('', '/'));
      expect(uri.userInfo, isEmpty);
      expect(uri.hasQuery || uri.hasFragment, isFalse);
      final root = await Directory.systemTemp.createTemp('ocf-site-contract-');
      final client = _StagedClient(uri);
      final official = OfficialTransfer(client: client);
      final smart = SmartTransfer.withOfflineSealForTesting(client);
      addTearDown(() async {
        client.close(force: true);
        await root.delete(recursive: true);
      });

      final catalog = await official.refreshCatalog(root);
      final guides = await official.refreshGuides(root);
      final ready = OfficialFunctionGuides.read(
        await File('assets/catalog/function-guides.json').readAsString(),
      );
      expect(guides, hasLength(59));
      expect(guides['OCF-BOD-010']?.cues, contains('Plus Food Less'));
      expect(
        (await OfficialTransfer.cachedCatalog(root)).map((a) => a.assetId),
        catalog.map((a) => a.assetId),
      );
      expect((await OfficialTransfer.cachedGuides(root)).keys, guides.keys);
      for (final id in [
        preparationLearningId,
        'OCF-FND-001',
        'OCF-BOD-010',
        // Search Console flagged alternate edition transcript URLs. Their
        // bodies are intentional duplicates and must never redirect or drift.
        'OCF-EMG-001',
        'OCF-BOD-012',
      ]) {
        final editions = catalog.where((a) => a.functionId == id);
        expect(editions, isNotEmpty, reason: id);
        for (final audio in editions) {
          final transcript = ready.recording(audio)?.transcript;
          expect(transcript, isNotNull, reason: '$id ${audio.edition}');
          expect(await transcript!.fetch(client), isNotEmpty);
        }
      }
      await smart.catalog();
      final sealed = await smart.offlineInventory('0.3.0');
      expect(sealed.revision, smartOfflineRevision('0.3.0'));
      expect(sealed.totalBytes, smartOfflineEstimate('0.3.0')!.totalBytes);
      expect(SmartOfflineOriginals(catalog).bytes, 4853512559);
      expect(
        client.seen,
        containsAll(['/catalog.json', '/documentation-index.json']),
      );
    },
    skip: address == null ? 'Needs an isolated local website preview' : false,
  );
}
