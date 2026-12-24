// SPDX-License-Identifier: Apache-2.0
// Dedicated non-public test entrypoint. Product runs use lib/main.dart.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:ocf_preview/main.dart' as app;

final _api = Uri.parse(
  'https://api.github.com/repos/ocfproject-org/ocf-app/releases?per_page=10',
);
const _name = 'ocf-preview_0.1.0-alpha.274_windows-x64-setup.exe';
final _setup = Uri.parse(
  'https://github.com/ocfproject-org/ocf-app/releases/download/v0.1.0-alpha.274/$_name',
);
final _sidecar = Uri.parse('$_setup.sha256');

Future<void> main() async {
  if (!Platform.isWindows ||
      const String.fromEnvironment('OCF_APP_VERSION') != '0.1.0-alpha.273') {
    throw StateError('Fixture entrypoint is only for private Windows A.');
  }
  final input = Platform.environment['OCF_PRIVATE_TEST_SETUP_B'];
  if (input == null) throw StateError('Missing synthetic setup input.');
  final file = File(input);
  final size = await file.length();
  final digest = (await sha256.bind(file.openRead()).first).toString();
  final receipt = utf8.encode('$digest  $_name\n');
  final inventory = utf8.encode(
    jsonEncode([
      {
        'draft': false,
        'published_at': '2026-01-01',
        'tag_name': 'v0.1.0-alpha.274',
        'body':
            '<!-- ${'x' * 20000} -->\n## Fixes\n- Synthetic B update note.\n'
            '## Desktop downloads\nIgnored fixture metadata.',
        'assets': [
          {
            'state': 'uploaded',
            'name': _name,
            'size': size,
            'digest': 'sha256:$digest',
            'browser_download_url': _setup.toString(),
          },
          {
            'state': 'uploaded',
            'name': '$_name.sha256',
            'size': receipt.length,
            'browser_download_url': _sidecar.toString(),
          },
        ],
      },
    ]),
  );
  await HttpOverrides.runZoned(
    app.main,
    createHttpClient: (_) => _FixtureClient({
      _api: () => _FixtureResponse(inventory.length, Stream.value(inventory)),
      _sidecar: () => _FixtureResponse(receipt.length, Stream.value(receipt)),
      _setup: () => _FixtureResponse(size, file.openRead()),
    }),
  );
}

class _FixtureClient implements HttpClient {
  _FixtureClient(this._responses);
  final Map<Uri, _FixtureResponse Function()> _responses;
  @override
  set autoUncompress(bool value) {}
  @override
  set connectionTimeout(Duration? value) {}
  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    final response = _responses[url];
    if (response == null)
      throw StateError('Other HTTP is forbidden in A fixture.');
    return _FixtureRequest(response);
  }

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FixtureRequest implements HttpClientRequest {
  _FixtureRequest(this.respond);
  final _FixtureResponse Function() respond;

  @override
  set followRedirects(bool value) {}

  @override
  HttpHeaders get headers => _Headers();

  @override
  Future<HttpClientResponse> close() async => respond();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Headers implements HttpHeaders {
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FixtureResponse extends Stream<List<int>> implements HttpClientResponse {
  _FixtureResponse(this.contentLength, this.body);

  @override
  final int contentLength;
  final Stream<List<int>> body;

  @override
  int get statusCode => 200;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => body.listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
