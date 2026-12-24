// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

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

Object? _canonicalJson(Object? value) => switch (value) {
  final Map<String, dynamic> fields => {
    for (final key in fields.keys.toList()..sort())
      key: _canonicalJson(fields[key]),
  },
  final List<dynamic> rows => rows.map(_canonicalJson).toList(),
  _ => value,
};

Future<String> _stagedDigest(_StagedClient client, String filename) async {
  final url = Uri.https('ocfproject.org', '/$filename');
  final request = await client.getUrl(url);
  request.followRedirects = false;
  final response = await request.close();
  expect(response.statusCode, HttpStatus.ok, reason: filename);
  return (await sha256.bind(response).single).toString();
}

void main() {
  test('localization preserves the pinned English projection for all 59 guides', () async {
    // Public baseline 8b39cfaa31b1fae8091d419cf847b359f2d6a79f,
    // assets/catalog/function-guides.json, canonicalized via sorted JSON
    // keys and compact UTF-8. Refresh the receipt against a separately reviewed
    // English baseline when intentionally updating English source/site pins.
    final projection = jsonDecode(
      await File('assets/catalog/function-guides.json').readAsString(),
    ) as Map<String, dynamic>;
    final guides = projection['guides'] as Map<String, dynamic>;
    expect(guides, hasLength(59));
    final ids = <String>{};
    for (final guide in guides.values.cast<Map<String, dynamic>>()) {
      for (final command
          in (guide['commands'] as List).cast<Map<String, dynamic>>()) {
        final id = command.remove('command_id');
        expect(id, matches(r'^OCF-CMD-[A-Z]{3}-[0-9]{3}-[A-Z0-9-]+$'));
        expect(ids.add(id as String), isTrue, reason: id);
      }
    }
    expect(
      sha256
          .convert(utf8.encode(jsonEncode(_canonicalJson(projection))))
          .toString(),
      '5de8051922f18df782dd15241b39ef93922440d5378cff9d6ecc392b75c0481e',
      reason: 'Apart from additive command IDs, the complete English projection must match the reviewed baseline.',
    );
  });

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

      // This staged compatibility run targets the English snapshot bundled in
      // the candidate, not arbitrary future releases. Refresh the bundle with
      // a reviewed public-site snapshot when testing a newer English release.
      for (final filename in ['catalog.json', 'documentation-index.json']) {
        final bundled = File('assets/catalog/$filename');
        final digest = await sha256.bind(bundled.openRead()).single;
        expect(
          await _stagedDigest(client, filename),
          digest.toString(),
          reason: filename,
        );
      }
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
