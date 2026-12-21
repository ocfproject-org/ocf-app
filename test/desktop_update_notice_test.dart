// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/desktop_update_notice.dart';
import 'package:ocf_preview/linux_deb_update.dart';

const _source = 'ad2640ce31aa6d05d3f2d8b5d935634b2e4847de';
const _prior = '7ff20935521d40107b7708ad2035f7935bc295cf';
final _bundled = 'd' * 64;
const _root = 'https://github.com/ocfproject-org/ocf-app/releases';
const _linuxHash =
    '9234d1a4fbb33d5c68570ce756ff587ba516bdcbd66c84ca7a298681f877618f';
const _windowsHash =
    'b40e5bed8140f49d67573a7b05420ef1fb900c6452eacc1f5733ecf73be24bc6';

InstalledDesktopPreview installed({
  DesktopPackaging packaging = DesktopPackaging.githubLinuxDeb,
  bool optIn = true,
  DesktopHost host = DesktopHost.ubuntu,
  String arch = 'x64',
  String? identity,
  int build = 223,
  int? major,
  int? minor,
  int osBuild = 22631,
}) => (
  packaging: packaging,
  updateNoticesEnabled: optIn,
  host: host,
  architecture: arch,
  packageIdentity:
      identity ??
      (packaging == DesktopPackaging.githubWindowsPortable
          ? 'ocf_preview.exe'
          : 'ocf-preview'),
  build: build,
  major:
      major ?? (packaging == DesktopPackaging.githubWindowsPortable ? 10 : 24),
  minor: minor ?? (packaging == DesktopPackaging.githubWindowsPortable ? 0 : 4),
  osBuild: osBuild,
);

String _tag(int build) => 'v0.1.0-alpha.$build';

Map<String, Object?> asset(String tag, String name, int size, String sha) => {
  'name': name,
  'state': 'uploaded',
  'size': size,
  'digest': 'sha256:$sha',
  'browser_download_url': '$_root/download/$tag/$name',
};

List<int> linuxChecksum(int build) => utf8.encode(
  '$_linuxHash  ocf-preview_0.1.0-alpha.${build}_linux_amd64.deb\n',
);

List<int> windowsChecksum(int build) => utf8.encode(
  '$_windowsHash  ocf-preview_0.1.0-alpha.${build}_windows-x64.zip\n',
);

List<Map<String, Object?>> linuxAssets(int build, {List<int>? checksum}) {
  final contents = checksum ?? linuxChecksum(build);
  return [
    asset(
      _tag(build),
      'ocf-preview_0.1.0-alpha.${build}_linux_amd64.deb',
      18341762,
      _linuxHash,
    ),
    asset(
      _tag(build),
      'SHA256SUMS-linux.txt',
      contents.length,
      sha256.convert(contents).toString(),
    ),
  ];
}

List<Map<String, Object?>> windowsAssets(int build) {
  final contents = windowsChecksum(build);
  return [
    asset(
      _tag(build),
      'ocf-preview_0.1.0-alpha.${build}_windows-x64.zip',
      23297161,
      _windowsHash,
    ),
    asset(
      _tag(build),
      'SHA256SUMS-windows.txt',
      contents.length,
      sha256.convert(contents).toString(),
    ),
  ];
}

Map<String, Object?> release(int build, {List<Object?>? assets}) {
  final tag = _tag(build);
  final original =
      '# OCF App ${tag.substring(1)}\n\nTest release.\n\n'
      '## Fixes\n\n- Exact $build change.\n\n'
      'Source: $_source\nPrevious release source: $_prior\n';
  final hash = sha256.convert(utf8.encode(original));
  return {
    'id': 488575671,
    'url': 'https://api.github.com/repos/ocfproject-org/ocf-app/releases/488575671',
    'html_url': '$_root/tag/$tag',
    'target_commitish': _source,
    'tag_name': tag,
    'draft': false,
    'prerelease': true,
    'body':
        '$original\n## Desktop downloads\n'
        '- **Linux:** unsigned Debian package for Ubuntu/Pop!_OS 24.04 x86-64.\n'
        '- **Windows:** unsigned Windows 11 x64 portable ZIP.\n'
        'Older .223 information does not belong to the offered notes.\n'
        '<!-- ocf-desktop-release-source:$_source -->\n'
        '<!-- ocf-release-plan:v1 $tag $_source $_prior $hash $_bundled -->',
    'published_at': '2026-12-18T20:00:00Z',
    'assets': assets ?? [...linuxAssets(build), ...windowsAssets(build)],
  };
}

List<int> feed(List<Object?> releases) => utf8.encode(jsonEncode(releases));

void main() {
  test(
    'Debian staging requires a newer exact installed channel and consent',
    () async {
      final device = installed();
      final row = parseDesktopPreviewReleases(
        feed([release(224)]),
        device,
      ).single;
      final offer = selectDesktopPreviewNotice(
        device,
        [row],
        {row.checksum: linuxChecksum(224)},
      )!;
      expect(linuxDebNoticeMatches(device, offer), isTrue);
      for (final wrong in [
        null,
        installed(build: 224),
        installed(build: 225),
        installed(optIn: false),
        installed(arch: 'arm64'),
        installed(identity: 'ocf'),
        installed(packaging: DesktopPackaging.store),
      ]) {
        expect(linuxDebNoticeMatches(wrong, offer), isFalse);
      }
      var probed = false;
      await expectLater(
        stageConfirmedLinuxDeb(
          offer,
          confirmed: false,
          probe: () async {
            probed = true;
            return device;
          },
        ),
        throwsStateError,
      );
      expect(probed, isFalse);
      await expectLater(
        stageConfirmedLinuxDeb(offer, confirmed: true, probe: () async => null),
        throwsStateError,
      );
    },
  );

  test(
    'Debian binary metadata must exactly match identity, version and ABI',
    () {
      expect(
        linuxDebMetadataMatches('ocf-preview\t0.1.0~alpha.224-1\tamd64\n', 224),
        isTrue,
      );
      for (final invalid in [
        'ocf\t0.1.0~alpha.224-1\tamd64\n',
        'ocf-preview\t0.1.0~alpha.223-1\tamd64\n',
        'ocf-preview\t0.1.0~alpha.224-1\tarm64\n',
        'ocf-preview\t0.1.0~alpha.224-1\tamd64\ntrailing',
      ]) {
        expect(linuxDebMetadataMatches(invalid, 224), isFalse);
      }
    },
  );

  test('Alpha.224 desktop package fixtures produce distinct unsigned link-only offers', () {
    final inventory = feed([release(224)]);
    for (final (device, receipt, filename, size) in [
      (installed(), linuxChecksum(224), '_linux_amd64.deb', 18341762),
      (
        installed(
          packaging: DesktopPackaging.githubWindowsPortable,
          host: DesktopHost.windowsClient,
        ),
        windowsChecksum(224),
        '_windows-x64.zip',
        23297161,
      ),
    ]) {
      final row = parseDesktopPreviewReleases(inventory, device).single;
      expect(row.checksum.host, 'github.com');
      final offer = selectDesktopPreviewNotice(
        device,
        [row],
        {row.checksum: receipt},
      )!;
      expect(offer.trust, DesktopNoticeTrust.unsignedGitHubPreview);
      expect(offer.filename, endsWith(filename));
      expect(offer.packageBytes, size);
      expect(offer.releasePage, Uri.parse('$_root/tag/v0.1.0-alpha.224'));
      expect(offer.exactNotes, 'Fixes\n- Exact 224 change.');
      expect(offer.exactNotes, isNot(contains('.223')));
    }
  });

  test(
    'without verified packaging and affirmative opt-in no notices are eligible',
    () {
      final inventory = feed([release(224)]);
      for (final device in [
        installed(optIn: false),
        installed(packaging: DesktopPackaging.developer),
        installed(packaging: DesktopPackaging.store),
        installed(packaging: DesktopPackaging.unknown),
        installed(host: DesktopHost.other),
        installed(host: DesktopHost.windowsClient),
        installed(host: DesktopHost.ubuntu, major: 22),
        installed(host: DesktopHost.ubuntu, minor: 10),
        installed(arch: 'arm64'),
        installed(identity: 'some-other-package'),
        installed(build: 224),
        installed(
          packaging: DesktopPackaging.githubWindowsPortable,
          host: DesktopHost.windowsClient,
          osBuild: 19045,
        ),
      ]) {
        expect(
          parseDesktopPreviewReleases(inventory, device),
          isEmpty,
          reason: '$device',
        );
      }
      expect(
        parseDesktopPreviewReleases(
          inventory,
          installed(host: DesktopHost.popOs),
        ),
        hasLength(1),
      );
    },
  );

  test('wrong package URLs and ambiguous or incomplete publisher metadata fail closed', () {
    final row = release(224);
    final assets = linuxAssets(224);
    for (final edit in <Map<String, Object?>>[
      {'draft': true},
      {'target_commitish': 'main'},
      {'html_url': 'https://example.com/releases/tag/v0.1.0-alpha.224'},
      {
        'url':
            'https://api.github.com/repos/foreign/ocf-app/releases/488575671',
      },
      {
        'body': (row['body'] as String).replaceFirst(
          'Exact 224',
          'Changed 224',
        ),
      },
      {
        'body': (row['body'] as String).replaceFirst(
          'Ubuntu/Pop!_OS 24.04',
          'Unsupported distro',
        ),
      },
      {
        'assets': [...assets, assets.first],
      },
      {
        'assets': [assets[0]],
      },
      {
        'assets': [
          {...assets[0], 'name': 'ocf-preview_0.1.0-alpha.224_linux_arm64.deb'},
          assets[1],
        ],
      },
      {
        'assets': [
          {...assets[0], 'state': 'new'},
          assets[1],
        ],
      },
      {
        'assets': [
          {...assets[0], 'digest': null},
          assets[1],
        ],
      },
      {
        'assets': [
          {...assets[0], 'browser_download_url': 'https://example.org/ocf.deb'},
          assets[1],
        ],
      },
      {
        'assets': [
          assets[0],
          {
            ...assets[1],
            'browser_download_url': 'https://example.org/SHA256SUMS-linux.txt',
          },
        ],
      },
    ]) {
      expect(
        parseDesktopPreviewReleases(
          feed([
            {...row, ...edit},
          ]),
          installed(),
        ),
        isEmpty,
        reason: '$edit',
      );
    }
    expect(parseDesktopPreviewReleases(feed([row, row]), installed()), isEmpty);
    expect(parseDesktopPreviewReleases([255], installed()), isEmpty);
    expect(
      parseDesktopPreviewReleases(
        List.filled(desktopPreviewInventoryMaxBytes + 1, 32),
        installed(),
      ),
      isEmpty,
    );
  });

  test('platform receipt must agree with advertised checksum bytes and desktop package digest', () {
    final platform = installed();
    final withoutAgreement = utf8.encode(
      '${'c' * 64}  ocf-preview_0.1.0-alpha.224_linux_amd64.deb\n',
    );
    final parsed = parseDesktopPreviewReleases(
      feed([
        release(224, assets: linuxAssets(224, checksum: withoutAgreement)),
      ]),
      platform,
    ).single;
    expect(selectDesktopPreviewNotice(platform, [parsed], {}), isNull);
    expect(
      selectDesktopPreviewNotice(
        platform,
        [parsed],
        {parsed.checksum: withoutAgreement},
      ),
      isNull,
      reason: 'Valid receipt asset digest but installer digest disagrees',
    );
    expect(
      selectDesktopPreviewNotice(
        platform,
        [parsed],
        {parsed.checksum: linuxChecksum(224)},
      ),
      isNull,
      reason: 'Valid installer digest but advertised receipt digest disagrees',
    );
  });

  test('newer Windows-only or unverified releases cannot replace selected Linux entry', () {
    final device = installed();
    final rows = parseDesktopPreviewReleases(
      feed([
        release(226, assets: windowsAssets(226)),
        release(225),
        release(224),
      ]),
      device,
    );
    expect(rows.map((row) => row.build), [225, 224]);
    final target = rows.last;
    expect(
      selectDesktopPreviewNotice(device, rows, {
        target.checksum: linuxChecksum(224),
      })?.build,
      224,
    );
  });
}
