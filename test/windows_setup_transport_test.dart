// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/windows_setup_update.dart';

const _version = '0.1.0-alpha.283';
const _installed = '0.1.0-alpha.279';
const _name = 'ocf-preview_${_version}_windows-x64-setup.exe';
const _setup =
    'https://github.com/ocfproject-org/ocf-app/releases/download/v$_version/$_name';
const _publicSha =
    '242dab8a70d7157e420660eebe14afd6f2343183304ad8aea3a5ef1d823ccac3';
const _publicBytes = 21351157;

Map<String, Object?> _release() => {
  'draft': false,
  'published_at': '2026-12-25T14:05:00Z',
  'tag_name': 'v$_version',
  'body': '## Fixes\n- Exact release note.',
  'assets': [
    {
      'name': _name,
      'state': 'uploaded',
      'browser_download_url': _setup,
      'size': _publicBytes,
      'digest': 'sha256:$_publicSha',
    },
    {
      'name': '$_name.sha256',
      'state': 'uploaded',
      'browser_download_url': '$_setup.sha256',
      'size': 117,
    },
  ],
};

final _inventoryBytes = utf8.encode(jsonEncode([_release()]));

/// Test-only transport mapping: the production adapter still validates the
/// exact HTTPS GitHub origin and redirect before these real loopback requests.
/// No production URL override, alternate provider or credential is introduced.
class _LoopbackClient implements HttpClient {
  _LoopbackClient(this.inner, this.server, this.requests);
  final HttpClient inner;
  final HttpServer server;
  final List<Uri> requests;

  @override
  set connectionTimeout(Duration? value) => inner.connectionTimeout = value;
  @override
  set autoUncompress(bool value) => inner.autoUncompress = value;
  @override
  Future<HttpClientRequest> getUrl(Uri url) {
    requests.add(url);
    return inner.getUrl(
      Uri(
        scheme: 'http',
        host: server.address.address,
        port: server.port,
        path: '/${url.host}${url.path}',
        queryParameters: url.queryParameters.isEmpty
            ? null
            : url.queryParameters,
      ),
    );
  }

  @override
  void close({bool force = false}) => inner.close(force: force);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _LoopbackOverrides extends HttpOverrides {
  _LoopbackOverrides(this.server);
  final HttpServer server;
  final requests = <Uri>[];
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      _LoopbackClient(super.createHttpClient(context), server, requests);
}

class _RealOverrides extends HttpOverrides {}

Future<List<int>> _readBytes(HttpClientResponse response) async =>
    response.fold(<int>[], (bytes, chunk) => bytes..addAll(chunk));

Future<HttpServer> _serve(void Function(HttpRequest) handler) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    handler(request);
    await request.response.close();
  });
  addTearDown(() => server.close(force: true));
  return server;
}

void main() {
  test(
    'GitHub identity inventory does not accidentally request gzip',
    () async {
      final encodings = <String?>[];
      final server = await _serve((request) {
        final encoding = request.headers.value(
          HttpHeaders.acceptEncodingHeader,
        );
        encodings.add(encoding);
        // GitHub actually gzip-compresses its release inventory when requested.
        if (encoding == 'gzip') {
          request.response.headers.set(
            HttpHeaders.contentEncodingHeader,
            'gzip',
          );
          request.response.add(gzip.encode(_inventoryBytes));
        } else {
          request.response.add(_inventoryBytes);
        }
      });
      final overrides = _LoopbackOverrides(server);
      final offer = await HttpOverrides.runWithHttpOverrides(
        () => readWindowsSetupInventory(_installed),
        overrides,
      );
      expect(encodings, ['identity']);
      expect(
        overrides.requests.single,
        Uri.parse(
          'https://api.github.com/repos/ocfproject-org/ocf-app/releases?per_page=10',
        ),
      );
      expect(offer?.version, _version);
      expect(offer?.inventoryDigest, _publicSha);
      expect(offer?.size, _publicBytes);
      expect(offer?.notes, 'Fixes\n• Exact release note.');
    },
  );

  test(
    'metadata server ignoring identity fails closed before JSON decode',
    () async {
      final encodings = <String?>[];
      final server = await _serve((request) {
        encodings.add(request.headers.value(HttpHeaders.acceptEncodingHeader));
        request.response.headers.set(HttpHeaders.contentEncodingHeader, 'gzip');
        request.response.add(gzip.encode(_inventoryBytes));
      });
      await expectLater(
        HttpOverrides.runWithHttpOverrides(
          () => readWindowsSetupInventory(_installed),
          _LoopbackOverrides(server),
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'Unexpected release content encoding',
          ),
        ),
      );
      expect(encodings, ['identity']);
    },
  );

  test(
    'explicit identity encoding is accepted; metadata still bounded',
    () async {
      final server = await _serve((request) {
        request.response.headers.set(
          HttpHeaders.contentEncodingHeader,
          'identity',
        );
        request.response.add(_inventoryBytes);
      });
      final offer = await HttpOverrides.runWithHttpOverrides(
        () => readWindowsSetupInventory(_installed),
        _LoopbackOverrides(server),
      );
      expect(offer?.version, _version);
      final over = await _serve((request) {
        request.response.add(List<int>.filled(1024 * 1024 + 1, 0x20));
      });
      await expectLater(
        HttpOverrides.runWithHttpOverrides(
          () => readWindowsSetupInventory(_installed),
          _LoopbackOverrides(over),
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'Release metadata too large',
          ),
        ),
      );
    },
  );

  test('installer and checksum use identity on both allowed redirect hops', () async {
    final actual = <int>[0, 1, 127, 255, 31, 139, 8, 0];
    final digest = sha256.convert(actual).toString();
    final receipt = utf8.encode('$digest  $_name\n');
    final encodings = <String?>[];
    final server = await _serve((request) {
      encodings.add(request.headers.value(HttpHeaders.acceptEncodingHeader));
      if (request.uri.path.startsWith('/github.com/')) {
        request.response.statusCode = HttpStatus.found;
        request.response.headers.set(
          HttpHeaders.locationHeader,
          'https://release-assets.githubusercontent.com/${request.uri.path.endsWith('.sha256') ? 'receipt' : 'setup'}',
        );
      } else {
        request.response.add(
          request.uri.path.endsWith('/receipt') ? receipt : actual,
        );
      }
    });
    final overrides = _LoopbackOverrides(server);
    final delivered = await HttpOverrides.runWithHttpOverrides(
      () => transferWindowsSetupForTest(
        Uri.parse(_setup),
        _readBytes,
        asset: true,
      ),
      overrides,
    );
    final deliveredReceipt = await HttpOverrides.runWithHttpOverrides(
      () => transferWindowsSetupForTest(
        Uri.parse('$_setup.sha256'),
        _readBytes,
        asset: true,
      ),
      overrides,
    );
    expect(delivered, actual);
    expect(sha256.convert(delivered).toString(), digest);
    expect(deliveredReceipt, receipt);
    expect(encodings, List.filled(4, 'identity'));
    expect(overrides.requests.map((uri) => uri.host), [
      'github.com',
      'release-assets.githubusercontent.com',
      'github.com',
      'release-assets.githubusercontent.com',
    ]);
    final row = _release();
    ((row['assets'] as List).first as Map)['digest'] = 'sha256:$digest';
    final offer = selectWindowsSetup([row], _installed)!;
    expect(
      parseWindowsSetupReceipt(utf8.decode(deliveredReceipt), offer),
      digest,
    );
    expect(
      () => parseWindowsSetupReceipt('${'0' * 64}  $_name', offer),
      throwsFormatException,
    );
  });

  test(
    'encoded installer response and untrusted redirect fail before consumption',
    () async {
      var consumed = false;
      Future<List<int>> consume(HttpClientResponse response) async {
        consumed = true;
        return _readBytes(response);
      }

      final encoded = await _serve((request) {
        request.response.headers.set(HttpHeaders.contentEncodingHeader, 'gzip');
        request.response.add(gzip.encode([1, 2, 3]));
      });
      await expectLater(
        HttpOverrides.runWithHttpOverrides(
          () => transferWindowsSetupForTest(
            Uri.parse(_setup),
            consume,
            asset: true,
          ),
          _LoopbackOverrides(encoded),
        ),
        throwsFormatException,
      );
      expect(consumed, isFalse);
      final redirect = await _serve((request) {
        request.response.statusCode = HttpStatus.found;
        request.response.headers.set(
          HttpHeaders.locationHeader,
          'https://untrusted.invalid/installer.exe',
        );
      });
      final overrides = _LoopbackOverrides(redirect);
      await expectLater(
        HttpOverrides.runWithHttpOverrides(
          () => transferWindowsSetupForTest(
            Uri.parse(_setup),
            consume,
            asset: true,
          ),
          overrides,
        ),
        throwsFormatException,
      );
      expect(consumed, isFalse);
      expect(overrides.requests.map((uri) => uri.host), ['github.com']);
    },
  );

  test(
    'ordinary update guard still prevents network from non-installed app',
    () async {
      final server = await _serve(
        (request) => request.response.add(_inventoryBytes),
      );
      final overrides = _LoopbackOverrides(server);
      expect(
        await HttpOverrides.runWithHttpOverrides(
          () => checkWindowsSetup(_installed),
          overrides,
        ),
        isNull,
      );
      expect(overrides.requests, isEmpty);
    },
  );

  test(
    'actual public Alpha.283 fixed inventory path (opt-in, metadata only)',
    () async {
      final offer = await HttpOverrides.runWithHttpOverrides(
        () => readWindowsSetupInventory(_installed),
        _RealOverrides(),
      );
      expect(
        offer?.version,
        _version,
        reason:
            'Pinned public offer changed; do not substitute another release.',
      );
      expect(offer?.inventoryDigest, _publicSha);
      expect(offer?.size, _publicBytes);
      expect(offer?.url.toString(), _setup);
      expect(
        offer?.notes,
        contains(
          'Restore translation feedback actions for the Function Guide index',
        ),
      );
      // No APK/Setup bytes, no staging, no publisher or OS approval involved.
    },
    skip: Platform.environment['OCF_VERIFY_PUBLIC_WINDOWS_METADATA'] != '1',
  );
}
