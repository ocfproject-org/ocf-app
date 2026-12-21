// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'desktop_update_notice.dart';
import 'installed_desktop_preview.dart';

enum DesktopNoticeCheckProblem { offline, rateLimited, unavailable }

final class DesktopNoticeCheckException implements Exception {
  const DesktopNoticeCheckException(this.problem);
  final DesktopNoticeCheckProblem problem;
}

typedef DesktopPublicResponse = ({
  int status,
  List<int> bytes,
  String? redirect,
  bool rateLimited,
});
typedef DesktopPublicGet = Future<DesktopPublicResponse> Function(
  Uri uri,
  int byteLimit,
  Duration timeLimit,
);
typedef ReadDesktopPreview = Future<InstalledDesktopPreview?> Function({
  required bool optedIn,
});

const _cdn = 'release-assets.githubusercontent.com';
const _pageSize = 5;
const _maxPages = 4;
const _timeout = Duration(seconds: 18);
const _redirects = {301, 302, 303, 307, 308};
final _page = RegExp(r'^[1-4]$');
final _exactLinuxTag = RegExp(r'^v0\.1\.0-alpha\.[1-9][0-9]{0,8}$');
const _releaseTagPath = '/repos/ocfproject-org/ocf-app/releases/tags/';
final _receiptPath = RegExp(
  r'^/ocfproject-org/ocf-app/releases/download/v0\.1\.0-alpha\.[1-9][0-9]{0,8}'
  r'/SHA256SUMS-(?:linux|windows)\.txt$',
);

bool _permitted(Uri uri) {
  if (uri.scheme != 'https' ||
      uri.userInfo.isNotEmpty ||
      uri.hasPort ||
      uri.hasFragment)
    return false;
  return switch (uri.host) {
    'api.github.com' =>
      (uri.path == '/repos/ocfproject-org/ocf-app/releases' &&
              uri.queryParametersAll.length == 2 &&
              uri.queryParametersAll['per_page']?.singleOrNull ==
                  '$_pageSize' &&
              _page.hasMatch(
                uri.queryParametersAll['page']?.singleOrNull ?? '',
              )) ||
          (!uri.hasQuery &&
              uri.path.startsWith(_releaseTagPath) &&
              _exactLinuxTag.hasMatch(
                uri.path.substring(_releaseTagPath.length),
              )),
    'github.com' => _receiptPath.hasMatch(uri.path) && !uri.hasQuery,
    _cdn => true,
    _ => false,
  };
}

Future<DesktopPublicResponse> _readMetadata(
  Uri uri,
  int byteLimit,
  Duration timeLimit,
) async {
  final client = HttpClient()
    ..connectionTimeout = timeLimit
    ..userAgent = 'OCF-Desktop-Update';
  try {
    return await (() async {
      final request = await client.getUrl(uri);
      request.followRedirects = false;
      request.headers.set(
        HttpHeaders.acceptHeader,
        uri.host == 'api.github.com'
            ? 'application/vnd.github+json'
            : 'application/octet-stream',
      );
      final response = await request.close();
      final status = response.statusCode;
      final bytes = BytesBuilder(copy: false);
      if (status == 200) {
        if (response.contentLength > byteLimit) {
          throw const FormatException('Metadata size exceeds limit');
        }
        await for (final chunk in response) {
          if (chunk.length > byteLimit - bytes.length) {
            throw const FormatException('Metadata size exceeds limit');
          }
          bytes.add(chunk);
        }
      }
      return (
        status: status,
        bytes: bytes.takeBytes(),
        redirect: response.headers.value(HttpHeaders.locationHeader),
        rateLimited:
            status == 429 ||
            (status == 403 &&
                (response.headers.value('x-ratelimit-remaining') == '0' ||
                    response.headers.value('retry-after') != null)),
      );
    })().timeout(timeLimit);
  } finally {
    client.close(force: true);
  }
}

final class DesktopPreviewNoticeChecker {
  const DesktopPreviewNoticeChecker({
    this.readInstalled = readInstalledDesktopPreview,
    this.get = _readMetadata,
    this.timeLimit = _timeout,
  });

  final ReadDesktopPreview readInstalled;
  final DesktopPublicGet get;
  final Duration timeLimit;

  /// A caller may invoke this only from an explicit manual check. It reads
  /// metadata and tiny checksums exclusively, without reporting local system
  /// information or attempting to download, extract or execute packages.
  Future<DesktopUpdateNotice?> checkNow({
    required bool optedIn,
    String? exactLinuxTag,
  }) async {
    if (!optedIn) return null;
    final installed = await readInstalled(optedIn: optedIn);
    if (installed == null || !supportsDesktopPreviewNotices(installed)) {
      return null;
    }
    if (exactLinuxTag != null &&
        (installed.packaging != DesktopPackaging.githubLinuxDeb ||
            !_exactLinuxTag.hasMatch(exactLinuxTag)))
      return null;
    final watch = Stopwatch()..start();
    Future<DesktopPublicResponse> fetch(Uri endpoint, int size) async {
      if (!_permitted(endpoint))
        throw const FormatException('Untrusted metadata link');
      final remaining = timeLimit - watch.elapsed;
      if (remaining <= Duration.zero)
        throw TimeoutException('Check for update');
      final response = await get(endpoint, size, remaining).timeout(remaining);
      if (response.status == 429 || response.rateLimited) {
        throw const DesktopNoticeCheckException(
          DesktopNoticeCheckProblem.rateLimited,
        );
      }
      if (response.bytes.length > size) {
        throw const FormatException('Metadata size exceeds limit');
      }
      return response;
    }

    try {
      final inventory = <DesktopUpdateCandidate>[];
      final seen = <String>{};
      final duplicates = <String>{};
      if (exactLinuxTag != null) {
        final response = await fetch(
          Uri.https('api.github.com', '$_releaseTagPath$exactLinuxTag'),
          desktopPreviewInventoryMaxBytes,
        );
        if (response.status != 200) return null;
        final release = jsonDecode(utf8.decode(response.bytes));
        if (release is! Map<String, dynamic> ||
            release['tag_name'] != exactLinuxTag) {
          return null;
        }
        inventory.addAll(
          parseDesktopPreviewReleases(
            utf8.encode(jsonEncode([release])),
            installed,
          ),
        );
      } else {
        for (var page = 1; page <= _maxPages; page++) {
          final uri = Uri.parse(desktopPreviewReleaseList).replace(
            queryParameters: {'per_page': '$_pageSize', 'page': '$page'},
          );
          final response = await fetch(uri, desktopPreviewInventoryMaxBytes);
          if (response.status != 200)
            throw const FormatException('No release list');
          final json = jsonDecode(utf8.decode(response.bytes));
          if (json is! List<Object?> || json.length > _pageSize) {
            throw const FormatException('Invalid release list');
          }
          for (final release in json.whereType<Map<String, dynamic>>()) {
            final tag = release['tag_name'];
            if (tag is String && !seen.add(tag)) duplicates.add(tag);
          }
          inventory.addAll(
            parseDesktopPreviewReleases(response.bytes, installed),
          );
          if (json.length < _pageSize) break;
        }
      }
      inventory.removeWhere((item) => duplicates.contains(item.tag));
      inventory.sort((a, b) => b.build.compareTo(a.build));

      // A duplicate tag has already been removed above and each accepted v1
      // tag has a distinct build ordinal. Stop after first verified receipt.
      var receiptUnavailable = false;
      for (final candidate in inventory) {
        DesktopPublicResponse response;
        try {
          response = await fetch(candidate.checksum, candidate.checksumBytes);
          if (_redirects.contains(response.status)) {
            final raw = response.redirect;
            final redirect = raw == null ? null : Uri.tryParse(raw);
            if (redirect == null ||
                redirect.host != _cdn ||
                !_permitted(redirect))
              continue;
            response = await fetch(redirect, candidate.checksumBytes);
          }
        } on FormatException {
          // Broken metadata for one asset cannot confer a download offer.
          continue;
        }
        if (response.status >= 500 || response.status == 403) {
          // A failure on one asset is not a release-list or rate-limit failure.
          // A different candidate still needs its own fully verified receipt.
          receiptUnavailable = true;
          continue;
        }
        if (response.status != 200) continue;
        final notice = selectDesktopPreviewNotice(
          installed,
          [candidate],
          {candidate.checksum: response.bytes},
        );
        if (notice != null) return notice;
      }
      if (receiptUnavailable) {
        throw const DesktopNoticeCheckException(
          DesktopNoticeCheckProblem.unavailable,
        );
      }
      return null;
    } on SocketException {
      throw const DesktopNoticeCheckException(
        DesktopNoticeCheckProblem.offline,
      );
    } on TimeoutException {
      throw const DesktopNoticeCheckException(
        DesktopNoticeCheckProblem.offline,
      );
    } on IOException {
      throw const DesktopNoticeCheckException(
        DesktopNoticeCheckProblem.unavailable,
      );
    } on FormatException {
      throw const DesktopNoticeCheckException(
        DesktopNoticeCheckProblem.unavailable,
      );
    }
  }
}
