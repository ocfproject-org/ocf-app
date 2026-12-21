// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/desktop_update_notice.dart';
import 'package:ocf_preview/desktop_update_transport.dart';
import 'package:ocf_preview/installed_desktop_preview.dart';

const _desktopTag = 'v0.1.0-alpha.224';
const _filename = 'ocf-preview_0.1.0-alpha.224_linux_amd64.deb';
const _release = 'https://github.com/ocfproject-org/ocf-app/releases';
const _receipt = '$_release/download/$_desktopTag/SHA256SUMS-linux.txt';
final _sha = 'a' * 64;
final _checksum = utf8.encode('$_sha  $_filename\n');
const _linux = (
  platform: 'linux',
  architecture: 'x64',
  executable: '/usr/lib/ocf-preview/ocf_preview',
  osRelease: 'ID=pop\nVERSION_ID="24.04"\n',
  dpkgRecord: 'installed\tocf-preview\t0.1.0~alpha.223-1\tamd64\n',
  windows: null,
);

InstalledDesktopPreview? _installed({
  String marker = desktopGithubLinuxDebMarker,
  String version = '0.1.0-alpha.223',
  String build = '223',
  bool optedIn = true,
  DesktopDistributionProbe probe = _linux,
}) => identifyDesktopPreview(
  marker: marker,
  version: version,
  build: build,
  optedIn: optedIn,
  probe: probe,
);

List<int> _receiptFor(int build) =>
    utf8.encode('$_sha  ocf-preview_0.1.0-alpha.${build}_linux_amd64.deb\n');

Map<String, Object?> _releaseBody([int build = 224]) {
  final tag = 'v0.1.0-alpha.$build';
  final filename = 'ocf-preview_0.1.0-alpha.${build}_linux_amd64.deb';
  final receipt = '$_release/download/$tag/SHA256SUMS-linux.txt';
  final checksum = _receiptFor(build);
  final commit = 'a' * 40;
  final prior = 'b' * 40;
  final exact =
      '# OCF App 0.1.0-alpha.$build\n\nTest release.\n\n## Fixes\n\n- Exact change.\n\n'
      'Source: $commit\nPrevious release source: $prior\n';
  final digest = sha256.convert(utf8.encode(exact));
  return {
    'id': build,
    'url':
        'https://api.github.com/repos/ocfproject-org/ocf-app/releases/$build',
    'html_url': '$_release/tag/$tag',
    'tag_name': tag,
    'target_commitish': commit,
    'draft': false,
    'prerelease': true,
    'published_at': '2026-12-18T23:00:00Z',
    'body':
        '$exact\n## Desktop downloads\n'
        '- **Linux:** unsigned Debian package for Ubuntu/Pop!_OS 24.04 x86-64.\n'
        '<!-- ocf-desktop-release-source:$commit -->\n'
        '<!-- ocf-release-plan:v1 $tag $commit $prior $digest ${'f' * 64} -->',
    'assets': [
      {
        'name': filename,
        'state': 'uploaded',
        'size': 235000,
        'digest': 'sha256:$_sha',
        'browser_download_url': '$_release/download/$tag/$filename',
      },
      {
        'name': 'SHA256SUMS-linux.txt',
        'state': 'uploaded',
        'size': checksum.length,
        'digest': 'sha256:${sha256.convert(checksum)}',
        'browser_download_url': receipt,
      },
    ],
  };
}

DesktopPublicResponse _reply({
  int status = 200,
  List<int> bytes = const [],
  String? redirect,
  bool limited = false,
}) => (status: status, bytes: bytes, redirect: redirect, rateLimited: limited);

final _inventory = utf8.encode(jsonEncode([_releaseBody()]));

void main() {
  test('exact restart check requests only the stored tag and verifies its receipt', () async {
    final seen = <String>[];
    var build = 224;
    var validReceipt = true;
    final checker = DesktopPreviewNoticeChecker(
      readInstalled: ({required optedIn}) async => _installed(optedIn: optedIn),
      get: (uri, limit, timeout) async {
        seen.add(uri.toString());
        if (uri.host == 'api.github.com') {
          return _reply(bytes: utf8.encode(jsonEncode(_releaseBody(build))));
        }
        return _reply(bytes: validReceipt ? _checksum : [1, 2, 3]);
      },
    );
    const api =
        'https://api.github.com/repos/ocfproject-org/ocf-app/releases/tags/$_desktopTag';
    expect(
      await checker.checkNow(optedIn: true, exactLinuxTag: _desktopTag),
      isNotNull,
    );
    expect(seen, [api, _receipt]);
    seen.clear();
    build = 225;
    expect(
      await checker.checkNow(optedIn: true, exactLinuxTag: _desktopTag),
      isNull,
    );
    expect(seen, [api]);
    seen.clear();
    build = 224;
    validReceipt = false;
    expect(
      await checker.checkNow(optedIn: true, exactLinuxTag: _desktopTag),
      isNull,
    );
    expect(seen, [api, _receipt]);
    seen.clear();
    expect(
      await checker.checkNow(optedIn: true, exactLinuxTag: 'force/path'),
      isNull,
    );
    expect(seen, isEmpty);
  });

  test('Linux requires marked build, dpkg identity/path, matching alpha and OS floor', () {
    expect(_installed()?.packaging, DesktopPackaging.githubLinuxDeb);
    expect(_installed()?.host, DesktopHost.popOs);
    expect(_installed(marker: ''), isNull);
    expect(_installed(marker: 'store'), isNull);
    expect(_installed(marker: desktopGithubWindowsZipMarker), isNull);
    expect(_installed(optedIn: false), isNull);
    expect(_installed(build: '225'), isNull);
    expect(_installed(version: '0.1.0+223'), isNull);
    expect(
      _installed(
        probe: (
          platform: 'linux',
          architecture: 'x64',
          executable: '/tmp/ocf_preview',
          osRelease: _linux.osRelease,
          dpkgRecord: _linux.dpkgRecord,
          windows: null,
        ),
      ),
      isNull,
    );
    for (final (os, package, arch) in [
      ('ID=ubuntu\nVERSION_ID="22.04"\n', _linux.dpkgRecord, 'x64'),
      ('ID=debian\nVERSION_ID="24.04"\n', _linux.dpkgRecord, 'x64'),
      ('ID=pop\nID=ubuntu\nVERSION_ID=24.04\n', _linux.dpkgRecord, 'x64'),
      (_linux.osRelease, null, 'x64'),
      (
        _linux.osRelease,
        'installed\tocf-preview\t0.1.0~alpha.222-1\tamd64\n',
        'x64',
      ),
      (_linux.osRelease, _linux.dpkgRecord, 'arm64'),
    ]) {
      expect(
        _installed(
          probe: (
            platform: 'linux',
            architecture: arch,
            executable: _linux.executable,
            osRelease: os,
            dpkgRecord: package,
            windows: null,
          ),
        ),
        isNull,
      );
    }
  });

  test(
    'Windows rejects Server, Windows 10, emulation and renamed/wrong packages',
    () {
      InstalledDesktopPreview? windows({
        int ntBuild = 22631,
        bool client = true,
        bool native = true,
        String filename = r'C:\Apps\OCF\ocf_preview.exe',
      }) => _installed(
        marker: desktopGithubWindowsZipMarker,
        probe: (
          platform: 'windows',
          architecture: 'x64',
          executable: filename,
          osRelease: null,
          dpkgRecord: null,
          windows: (
            major: 10,
            minor: 0,
            build: ntBuild,
            workstation: client,
            nativeX64: native,
          ),
        ),
      );
      expect(windows()?.packaging, DesktopPackaging.githubWindowsPortable);
      expect(windows(ntBuild: 19045), isNull);
      expect(windows(client: false), isNull);
      expect(windows(native: false), isNull);
      expect(windows(filename: r'C:\Apps\OCF\other.exe'), isNull);
    },
  );

  test('unchecked/default builds never probe HTTP, and opt-out never reads identity', () async {
    var reads = 0;
    var requests = 0;
    final checker = DesktopPreviewNoticeChecker(
      readInstalled: ({required optedIn}) async {
        reads++;
        return _installed(marker: 'default', optedIn: optedIn);
      },
      get: (_, _, _) async {
        requests++;
        throw StateError('Unexpected HTTP request');
      },
    );
    expect(await checker.checkNow(optedIn: false), isNull);
    expect((reads, requests), (0, 0));
    expect(await checker.checkNow(optedIn: true), isNull);
    expect((reads, requests), (1, 0));
    // The real compiled test/source target carries no reserved marker.
    expect(await readInstalledDesktopPreview(optedIn: true), isNull);
  });

  test('each explicit check only requests canonical release inventory and small checksum', () async {
    final endpoints = <Uri>[];
    final checker = DesktopPreviewNoticeChecker(
      readInstalled: ({required optedIn}) async => _installed(optedIn: optedIn),
      get: (uri, limit, timeout) async {
        endpoints.add(uri);
        expect(timeout, greaterThan(Duration.zero));
        if (uri.host == 'api.github.com') {
          expect(uri.queryParameters, {'per_page': '5', 'page': '1'});
          expect(limit, desktopPreviewInventoryMaxBytes);
          return _reply(bytes: _inventory);
        }
        expect(uri.toString(), _receipt);
        expect(limit, _checksum.length);
        return _reply(bytes: _checksum);
      },
    );
    final notice = await checker.checkNow(optedIn: true);
    expect(endpoints, hasLength(2));
    expect(notice?.build, 224);
    expect(notice?.exactNotes, 'Fixes\n- Exact change.');
    expect(notice?.releasePage, Uri.parse('$_release/tag/$_desktopTag'));
    expect(endpoints.any((e) => e.path.endsWith('.deb')), isFalse);
  });

  test(
    'four full pages allow an independently verified older receipt',
    () async {
      final pages = <int>[];
      final receipts = <String>[];
      final checker = DesktopPreviewNoticeChecker(
        readInstalled: ({required optedIn}) async => _installed(
          version: '0.1.0-alpha.224',
          build: '224',
          probe: (
            platform: _linux.platform,
            architecture: _linux.architecture,
            executable: _linux.executable,
            osRelease: _linux.osRelease,
            dpkgRecord: _linux.dpkgRecord.replaceAll('223', '224'),
            windows: null,
          ),
        ),
        get: (uri, _, _) async {
          if (uri.host == 'api.github.com') {
            final page = int.parse(uri.queryParameters['page']!);
            pages.add(page);
            final body = <Object?>[
              if (page == 1) _releaseBody(225),
              if (page == 2) _releaseBody(226),
            ];
            while (body.length < 5) {
              body.add({'tag_name': 'unrelated-${page}-${body.length}'});
            }
            return _reply(bytes: utf8.encode(jsonEncode(body)));
          }
          receipts.add(uri.host == 'github.com' ? uri.pathSegments[4] : 'cdn');
          if (uri.pathSegments.contains('v0.1.0-alpha.226')) {
            return _reply(
              status: 302,
              redirect: 'https://release-assets.githubusercontent.com/receipt',
            );
          }
          if (uri.host == 'release-assets.githubusercontent.com') {
            return _reply(status: 503);
          }
          return _reply(bytes: _receiptFor(225));
        },
      );
      final notice = await checker.checkNow(optedIn: true);
      expect(pages, [1, 2, 3, 4]);
      expect(receipts, ['v0.1.0-alpha.226', 'cdn', 'v0.1.0-alpha.225']);
      expect(notice?.build, 225);
      expect(notice?.releasePage, Uri.parse('$_release/tag/v0.1.0-alpha.225'));
      expect(notice?.exactNotes, 'Fixes\n- Exact change.');
    },
  );

  test(
    'unavailable receipts are not up-to-date and rate limits stop immediately',
    () async {
      for (final (firstStatus, limited, expected, requested) in [
        (503, false, DesktopNoticeCheckProblem.unavailable, 2),
        (403, false, DesktopNoticeCheckProblem.unavailable, 2),
        (403, true, DesktopNoticeCheckProblem.rateLimited, 1),
      ]) {
        var receipts = 0;
        final checker = DesktopPreviewNoticeChecker(
          readInstalled: ({required optedIn}) async => _installed(),
          get: (uri, _, _) async {
            if (uri.host == 'api.github.com') {
              return _reply(
                bytes: utf8.encode(
                  jsonEncode([_releaseBody(225), _releaseBody(224)]),
                ),
              );
            }
            return ++receipts == 1
                ? _reply(status: firstStatus, limited: limited)
                : _reply(status: 404);
          },
        );
        await expectLater(
          checker.checkNow(optedIn: true),
          throwsA(
            isA<DesktopNoticeCheckException>().having(
              (e) => e.problem,
              'problem',
              expected,
            ),
          ),
        );
        expect(receipts, requested);
      }
    },
  );

  test(
    'receipt accepts one GitHub CDN hop but no arbitrary or insecure redirect',
    () async {
      for (final url in [
        'https://release-assets.githubusercontent.com/reviewed-checksum',
        'https://example.org/arbitrary',
        'http://release-assets.githubusercontent.com/cleartext',
      ]) {
        var requests = 0;
        final checker = DesktopPreviewNoticeChecker(
          readInstalled: ({required optedIn}) async => _installed(),
          get: (uri, _, _) async {
            requests++;
            if (uri.host == 'api.github.com') return _reply(bytes: _inventory);
            if (uri.host == 'github.com')
              return _reply(status: 302, redirect: url);
            return _reply(bytes: _checksum);
          },
        );
        final notice = await checker.checkNow(optedIn: true);
        final expected = url.startsWith('https://release-assets.');
        expect(notice != null, expected);
        expect(requests, expected ? 3 : 2);
      }
    },
  );

  test(
    'offline and rate limited are distinct from a compatible release',
    () async {
      for (final category in [
        DesktopNoticeCheckProblem.offline,
        DesktopNoticeCheckProblem.rateLimited,
      ]) {
        final checker = DesktopPreviewNoticeChecker(
          readInstalled: ({required optedIn}) async => _installed(),
          get: (_, _, _) async {
            if (category == DesktopNoticeCheckProblem.offline) {
              throw const SocketException('No route');
            }
            return _reply(status: 403, limited: true);
          },
        );
        await expectLater(
          checker.checkNow(optedIn: true),
          throwsA(
            isA<DesktopNoticeCheckException>().having(
              (e) => e.problem,
              'problem',
              category,
            ),
          ),
        );
      }
    },
  );
}
