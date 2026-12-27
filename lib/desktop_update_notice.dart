// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'direct_update_notes.dart';

/// This is a distribution identity, not an operating-system guess. Future app
/// wiring must supply a marker from the official verified packaging job.
enum DesktopPackaging {
  githubLinuxDeb,
  githubWindowsPortable,
  store,
  developer,
  unknown,
}

enum DesktopHost { ubuntu, popOs, windowsClient, other }

typedef InstalledDesktopPreview = ({
  DesktopPackaging packaging,
  bool updateNoticesEnabled,
  DesktopHost host,
  String architecture,
  String packageIdentity,
  int build,
  int major,
  int minor,
  int osBuild,
});

/// Notices supply a link only. The repository and its own checksum files are
/// one publication trust domain, not independent signatures or install proof.
enum DesktopNoticeTrust { unsignedGitHubPreview }

const desktopPreviewInventoryMaxBytes = 512 * 1024;
const desktopPreviewChecksumMaxBytes = 512;
const desktopPreviewReleaseList =
    'https://api.github.com/repos/ocfproject-org/ocf-app/releases?per_page=5';
const _root = 'https://github.com/ocfproject-org/ocf-app/releases';
const _apiRoot = 'https://api.github.com/repos/ocfproject-org/ocf-app/releases';
const _maxInstallerBytes = 512 * 1024 * 1024;

final _tag = RegExp(r'^v0\.1\.0-alpha\.([1-9][0-9]{0,8})$');
final _plan = RegExp(
  r'^<!-- ocf-release-plan:v1 (v0\.1\.0-alpha\.[1-9][0-9]{0,8}) '
  r'([0-9a-f]{40}) ([0-9a-f]{40}) ([0-9a-f]{64}) [0-9a-f]{64} -->$',
);
final _digest = RegExp(r'^[a-f0-9]{64}$');

typedef _PlatformContract = ({
  String suffix,
  String checksum,
  String identity,
  String declaration,
});

const _contracts = <DesktopPackaging, _PlatformContract>{
  DesktopPackaging.githubLinuxDeb: (
    suffix: 'linux_amd64.deb',
    checksum: 'SHA256SUMS-linux.txt',
    identity: 'ocf-preview',
    declaration:
        '- **Linux:** unsigned Debian package for Ubuntu/Pop!_OS 24.04 x86-64.',
  ),
  DesktopPackaging.githubWindowsPortable: (
    suffix: 'windows-x64.zip',
    checksum: 'SHA256SUMS-windows.txt',
    identity: 'ocf_preview.exe',
    declaration: '- **Windows:** unsigned Windows 11 x64 portable ZIP.',
  ),
};

bool supportsDesktopPreviewNotices(InstalledDesktopPreview installed) {
  final contract = _contracts[installed.packaging];
  if (contract == null ||
      !installed.updateNoticesEnabled ||
      installed.architecture != 'x64' ||
      installed.packageIdentity != contract.identity ||
      installed.build <= 0 ||
      installed.build > 999999999)
    return false;
  return switch (installed.packaging) {
    DesktopPackaging.githubLinuxDeb =>
      (installed.host == DesktopHost.ubuntu ||
              installed.host == DesktopHost.popOs) &&
          installed.major == 24 &&
          installed.minor == 4,
    DesktopPackaging.githubWindowsPortable =>
      installed.host == DesktopHost.windowsClient &&
          installed.major == 10 &&
          installed.minor == 0 &&
          installed.osBuild >= 22000 &&
          installed.build <= 65535,
    _ => false,
  };
}

final class DesktopUpdateCandidate {
  const DesktopUpdateCandidate._({
    required this.packaging,
    required this.tag,
    required this.build,
    required this.file,
    required this.bytes,
    required this.sha256,
    required this.checksum,
    required this.checksumBytes,
    required this.checksumDigest,
    required this.exactNotes,
    required this.changelog,
    required this.installedVersion,
  });

  final DesktopPackaging packaging;
  final String tag;
  final int build;
  final String file;
  final int bytes;
  final String sha256;
  final Uri checksum;
  final int checksumBytes;
  final String checksumDigest;
  final String exactNotes;
  final String? changelog;
  final String installedVersion;
}

final class DesktopUpdateNotice {
  const DesktopUpdateNotice._(this._candidate);
  final DesktopUpdateCandidate _candidate;

  DesktopNoticeTrust get trust => DesktopNoticeTrust.unsignedGitHubPreview;
  String get tag => _candidate.tag;
  int get build => _candidate.build;
  String get filename => _candidate.file;
  int get packageBytes => _candidate.bytes;
  String get sha256 => _candidate.sha256;
  String get exactNotes => _candidate.exactNotes;
  String? get changelog => _candidate.changelog;
  String get installedVersion => _candidate.installedVersion;
  Uri get releasePage => Uri.parse('$_root/tag/$tag');
}

typedef _Asset = ({Uri uri, int bytes, String digest});

_Asset? _asset(List<Object?> assets, String tag, String name, int max) {
  final matches = assets.whereType<Map<String, dynamic>>().where(
    (asset) => asset['name'] == name,
  );
  if (matches.length != 1) return null;
  final asset = matches.single;
  final bytes = asset['size'];
  final digest = asset['digest'];
  final url = '$_root/download/$tag/$name';
  if (asset['state'] != 'uploaded' ||
      asset['browser_download_url'] != url ||
      bytes is! int ||
      bytes <= 0 ||
      bytes > max ||
      digest is! String ||
      !digest.startsWith('sha256:') ||
      !_digest.hasMatch(digest.substring(7)))
    return null;
  return (uri: Uri.parse(url), bytes: bytes, digest: digest.substring(7));
}

/// Verify the frozen, version-headed public note prefix. Installer
/// instructions, hidden payloads and the release-history view never appear here.
String? _exactNotes(
  String tag,
  String source,
  String previous,
  String expectedDigest,
  String body,
  int downloadsIndex,
) {
  final public = body.substring(0, downloadsIndex);
  if (public.length > 16 * 1024 ||
      sha256.convert(utf8.encode(public)).toString() != expectedDigest ||
      !public.startsWith('# OCF App ${tag.substring(1)}\n\nTest release.\n') ||
      !public.endsWith(
        '\nSource: $source\nPrevious release source: $previous\n',
      )) {
    return null;
  }
  const groups = {
    '## Fixes',
    '## New features',
    '## Language updates',
    '## Installation and updates',
  };
  final changes = <String>[];
  var section = false;
  var bullets = 0;
  for (final line in const LineSplitter().convert(public).skip(3)) {
    if (line == 'Source: $source') break;
    if (line.isEmpty) continue;
    if (groups.contains(line)) {
      section = true;
      changes.add(line.substring(3));
    } else if (section &&
        line.startsWith('- ') &&
        line.length <= 300 &&
        !line.contains('/compare/')) {
      bullets++;
      changes.add(line);
    } else {
      return null;
    }
  }
  return bullets == 0 ? null : changes.join('\n');
}

/// Parse bounded pages from the exact public repository only. A candidate is
/// not an offer until its small published SHA256SUMS file also agrees.
List<DesktopUpdateCandidate> parseDesktopPreviewReleases(
  List<int> response,
  InstalledDesktopPreview installed,
) {
  if (!supportsDesktopPreviewNotices(installed) ||
      response.length > desktopPreviewInventoryMaxBytes) {
    return const [];
  }
  final Object? raw;
  try {
    raw = jsonDecode(utf8.decode(response));
  } on FormatException {
    return const [];
  }
  if (raw is! List<Object?> || raw.length > 20) return const [];

  final contract = _contracts[installed.packaging]!;
  final matches = <DesktopUpdateCandidate>[];
  final seen = <String>{};
  final duplicates = <String>{};
  for (final release in raw.whereType<Map<String, dynamic>>()) {
    final tag = release['tag_name'];
    if (tag is! String) continue;
    final alpha = _tag.firstMatch(tag);
    if (alpha == null) continue;
    if (!seen.add(tag)) duplicates.add(tag);
    // The frozen v1 desktop plan explicitly uses the numeric alpha as build
    // ordinal (packaging/plan-main-release.py), not an untrusted APK/file name.
    final build = int.parse(alpha[1]!);
    if (build <= installed.build ||
        (installed.packaging == DesktopPackaging.githubWindowsPortable &&
            build > 65535))
      continue;
    final id = release['id'];
    final published = release['published_at'];
    final body = release['body'];
    final assets = release['assets'];
    if (id is! int ||
        id <= 0 ||
        release['url'] != '$_apiRoot/$id' ||
        release['html_url'] != '$_root/tag/$tag' ||
        release['draft'] != false ||
        release['prerelease'] is! bool ||
        published is! String ||
        DateTime.tryParse(published) == null ||
        body is! String ||
        assets is! List<Object?> ||
        assets.length > 64)
      continue;

    final lines = const LineSplitter().convert(body);
    final plans = lines.where(
      (row) => row.startsWith('<!-- ocf-release-plan:'),
    );
    if (plans.length != 1) continue;
    final plan = _plan.firstMatch(plans.single);
    if (plan == null ||
        plan[1] != tag ||
        plan[2] == plan[3] ||
        release['target_commitish'] != plan[2])
      continue;
    final sources = lines.where(
      (row) => row.startsWith('<!-- ocf-desktop-release-source:'),
    );
    if (sources.length != 1 ||
        sources.single != '<!-- ocf-desktop-release-source:${plan[2]} -->') {
      continue;
    }
    final downloads = body.indexOf('\n## Desktop downloads\n');
    if (downloads < 0 ||
        !lines.any((line) => line.startsWith(contract.declaration)))
      continue;
    final notes = _exactNotes(
      tag,
      plan[2]!,
      plan[3]!,
      plan[4]!,
      body,
      downloads,
    );
    if (notes == null) continue;
    final file = 'ocf-preview_${tag.substring(1)}_${contract.suffix}';
    final package = _asset(assets, tag, file, _maxInstallerBytes);
    final receipt = _asset(
      assets,
      tag,
      contract.checksum,
      desktopPreviewChecksumMaxBytes,
    );
    if (package == null || receipt == null) continue;
    matches.add(
      DesktopUpdateCandidate._(
        packaging: installed.packaging,
        tag: tag,
        build: build,
        file: file,
        bytes: package.bytes,
        sha256: package.digest,
        checksum: receipt.uri,
        checksumBytes: receipt.bytes,
        checksumDigest: receipt.digest,
        exactNotes: notes,
        changelog: verifiedPublishedReleaseHistory(tag, body),
        installedVersion: "0.1.0-alpha.${installed.build}",
      ),
    );
  }
  return List.unmodifiable(
    matches.where((row) => !duplicates.contains(row.tag)),
  );
}

/// Select only when the platform checksum receipt is exactly the published
/// bytes and matches the asset digest. Never expose the asset URL for execution.
DesktopUpdateNotice? selectDesktopPreviewNotice(
  InstalledDesktopPreview installed,
  Iterable<DesktopUpdateCandidate> candidates,
  Map<Uri, List<int>> publishedChecksums,
) {
  if (!supportsDesktopPreviewNotices(installed)) return null;
  final valid = <int, DesktopUpdateCandidate>{};
  final ambiguous = <int>{};
  for (final candidate in candidates) {
    if (candidate.packaging != installed.packaging ||
        candidate.build <= installed.build)
      continue;
    final receipt = publishedChecksums[candidate.checksum];
    if (receipt == null ||
        receipt.length != candidate.checksumBytes ||
        sha256.convert(receipt).toString() != candidate.checksumDigest)
      continue;
    final String line;
    try {
      line = utf8.decode(receipt);
    } on FormatException {
      continue;
    }
    if (line != '${candidate.sha256}  ${candidate.file}\n') continue;
    final earlier = valid[candidate.build];
    if (earlier != null &&
        (earlier.sha256 != candidate.sha256 ||
            earlier.checksumDigest != candidate.checksumDigest ||
            earlier.bytes != candidate.bytes ||
            earlier.exactNotes != candidate.exactNotes)) {
      ambiguous.add(candidate.build);
    }
    valid[candidate.build] = candidate;
  }
  final builds =
      valid.keys.where((number) => !ambiguous.contains(number)).toList()
        ..sort();
  return builds.isEmpty ? null : DesktopUpdateNotice._(valid[builds.last]!);
}
