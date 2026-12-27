// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'android_update_inventory.dart';
import 'direct_release_selection.dart';
import 'direct_update_notes.dart';

enum DirectUpdateCheckProblem { offline, rateLimited, unavailable, cancelled }

final class DirectUpdateCheckException implements Exception {
  const DirectUpdateCheckException(this.problem);
  final DirectUpdateCheckProblem problem;
}

typedef DirectUpdateOffer = ({DirectReleaseAsset asset, String? changelog});
typedef PublicUpdateResponse = ({
  int status,
  List<int> body,
  String? location,
  bool rateLimited,
});
typedef PublicUpdateGet = Future<PublicUpdateResponse> Function(
  Uri uri,
  int maxBytes,
  Duration timeout,
);

const _pageSize = 5;
const _pageCount = 4;
const _operationLimit = Duration(seconds: 18);
const _receiptHost = 'release-assets.githubusercontent.com';
const _contentTypes = {
  'api.github.com': 'application/vnd.github+json',
  'github.com': 'application/octet-stream',
  _receiptHost: 'application/octet-stream',
};

bool _safeHttps(Uri uri) =>
    uri.scheme == 'https' &&
    !uri.hasPort &&
    uri.userInfo.isEmpty &&
    !uri.hasFragment &&
    _contentTypes.containsKey(uri.host);

Future<PublicUpdateResponse> _readPublicUpdateMetadata(
  Uri uri,
  int maxBytes,
  Duration timeout, {
  Future<void>? cancel,
}) async {
  if (!_safeHttps(uri)) throw const FormatException('Invalid update endpoint');
  final http = HttpClient()
    ..connectionTimeout = timeout
    ..userAgent = 'OCF-Direct-Update';
  cancel?.then((_) => http.close(force: true));
  try {
    return await (() async {
      final request = await http.getUrl(uri);
      request.followRedirects = false;
      request.headers.set(HttpHeaders.acceptHeader, _contentTypes[uri.host]!);
      final response = await request.close();
      final status = response.statusCode;
      final rateLimited =
          status == 429 ||
          (status == 403 &&
              (response.headers.value('x-ratelimit-remaining') == '0' ||
                  response.headers.value('retry-after') != null));
      final location = response.headers.value(HttpHeaders.locationHeader);
      final body = BytesBuilder(copy: false);
      if (status == 200) {
        if (response.contentLength > maxBytes) {
          throw const FormatException('Update metadata exceeds size limit');
        }
        await for (final chunk in response) {
          if (chunk.length > maxBytes - body.length) {
            throw const FormatException('Update metadata exceeds size limit');
          }
          body.add(chunk);
        }
      }
      return (
        status: status,
        body: body.takeBytes(),
        location: location,
        rateLimited: rateLimited,
      );
    })().timeout(timeout);
  } finally {
    http.close(force: true);
  }
}

final class AndroidPreviewUpdateChecker {
  const AndroidPreviewUpdateChecker({
    this.get,
    this.operationLimit = _operationLimit,
  });
  final PublicUpdateGet? get;
  final Duration operationLimit;

  /// A single manual lookup. No tokens/telemetry, APK bytes, jobs or retries.
  Future<DirectUpdateOffer?> check(
    InstalledDirectChannel installed, {
    Future<void>? cancel,
  }) async {
    if (!supportsAndroidPreviewUpdates(installed)) return null;
    final elapsed = Stopwatch()..start();
    var stopped = false;
    cancel?.then((_) => stopped = true);
    Future<PublicUpdateResponse> fetch(Uri uri, int maxBytes) async {
      if (stopped)
        throw const DirectUpdateCheckException(
          DirectUpdateCheckProblem.cancelled,
        );
      if (!_safeHttps(uri))
        throw const FormatException('Invalid update endpoint');
      final remaining = operationLimit - elapsed.elapsed;
      if (remaining <= Duration.zero) throw TimeoutException('Update check');
      final injected = get;
      final request = injected == null
          ? _readPublicUpdateMetadata(uri, maxBytes, remaining, cancel: cancel)
          : injected(uri, maxBytes, remaining);
      final result =
          await (cancel == null
                  ? request
                  : Future.any([
                      cancel.then<PublicUpdateResponse>((_) {
                        throw const DirectUpdateCheckException(
                          DirectUpdateCheckProblem.cancelled,
                        );
                      }),
                      request,
                    ]))
              .timeout(remaining);
      if (result.rateLimited || result.status == 429) {
        throw const DirectUpdateCheckException(
          DirectUpdateCheckProblem.rateLimited,
        );
      }
      if (result.body.length > maxBytes) {
        throw const FormatException('Update metadata exceeds size limit');
      }
      return result;
    }

    try {
      final candidates = <DirectReleaseAsset>[];
      final metadata = <String, Map<String, dynamic>>{};
      final duplicates = <String>{};
      final releases = <AndroidUpdateRelease>[];
      for (var page = 1; page <= _pageCount; page++) {
        final listUrl = Uri.parse(
          androidReleaseInventoryUrl,
        ).replace(queryParameters: {'per_page': '$_pageSize', 'page': '$page'});
        final list = await fetch(listUrl, androidInventoryMaxBytes);
        if (list.status != 200) {
          throw const FormatException('Release inventory unavailable');
        }
        final json = jsonDecode(utf8.decode(list.body));
        if (json is! List<Object?> || json.length > _pageSize) {
          throw const FormatException('Invalid release inventory');
        }
        releases.addAll(parseAndroidUpdateReleases(list.body, installed));
        for (final entry in json.whereType<Map<String, dynamic>>()) {
          final tag = entry['tag_name'];
          if (tag is! String) continue;
          if (metadata.containsKey(tag)) duplicates.add(tag);
          metadata[tag] = entry;
        }
        if (json.length < _pageSize) break;
      }

      for (final release in releases) {
        if (duplicates.contains(release.tag)) continue;
        PublicUpdateResponse response;
        try {
          response = await fetch(release.receipt.uri, release.receipt.bytes);
          if ({301, 302, 303, 307, 308}.contains(response.status)) {
            final location = response.location;
            final redirect = location == null ? null : Uri.tryParse(location);
            if (redirect == null ||
                !_safeHttps(redirect) ||
                redirect.host != _receiptHost) {
              continue;
            }
            response = await fetch(redirect, release.receipt.bytes);
          }
        } on FormatException {
          // Malformed / oversized receipt is not eligible. Other releases
          // may still contain a compatible verified receipt.
          continue;
        }
        if (response.status >= 500 || response.status == 403) {
          throw const FormatException('Release receipt unavailable');
        }
        if (response.status != 200) continue;
        final asset = verifyAndroidUpdateReceipt(
          release,
          response.body,
          installed,
        );
        if (asset != null) candidates.add(asset);
      }

      final asset = newerDirectRelease(installed, candidates);
      if (asset == null) return null;
      return (
        asset: asset,
        changelog: verifiedPublishedReleaseHistory(asset.tag, metadata[asset.tag]?['body']) ??
            _notes(asset.tag, metadata[asset.tag]?['body']),
      );
    } on SocketException {
      throw const DirectUpdateCheckException(DirectUpdateCheckProblem.offline);
    } on TimeoutException {
      throw const DirectUpdateCheckException(DirectUpdateCheckProblem.offline);
    } on IOException {
      throw const DirectUpdateCheckException(
        DirectUpdateCheckProblem.unavailable,
      );
    } on FormatException {
      throw const DirectUpdateCheckException(
        DirectUpdateCheckProblem.unavailable,
      );
    }
  }
}

final _source = RegExp(r'^Source: [0-9a-f]{40}$');
const _maintenanceNote = '- Maintenance release. No user-facing app changes.';
const _maintenanceHeading = '## Installation and updates';
const _noteHeadings = {
  '## New features',
  '## Fixes',
  '## Language updates',
  _maintenanceHeading,
};

/// Only the project generator's version-bound sections, ending before the
/// source and packaging footer. Reject free-form/cumulative GitHub notes.
String? _notes(String tag, Object? body) {
  if (body is! String) return null;
  final lines = const LineSplitter().convert(body);
  final version = tag.substring(1);
  if (lines.isEmpty || lines.first != '# OCF App $version') return null;
  final sourceIndex = lines.indexWhere(_source.hasMatch, 1);
  if (sourceIndex < 0) return null;
  final noteLines = lines.sublist(1, sourceIndex);
  if (noteLines.contains(_maintenanceNote)) {
    // Historical maintenance releases had no section heading. Accept only
    // the generator's exact standalone message, never a mixed changelog.
    final content = noteLines.where((line) => line.isNotEmpty).join('\n');
    if (content != 'Test release.\n$_maintenanceNote' &&
        content != 'Test release.\n$_maintenanceHeading\n$_maintenanceNote') {
      return null;
    }
    return '## $version\n\nInstallation and updates\n\n$_maintenanceNote';
  }
  final output = <String>[];
  var section = false;
  var bullets = 0;
  var chars = 0;
  for (final line in noteLines) {
    if (line.isEmpty || (!section && line == 'Test release.')) continue;
    if (_noteHeadings.contains(line)) {
      section = true;
      output.add('\n${line.substring(3)}\n');
      continue;
    }
    if (!section || !line.startsWith('- ') || line.length > 300) return null;
    if (line.contains('**Full Changelog**') || line.contains('/compare/')) {
      return null;
    }
    chars += line.length + 1;
    if (chars > 12 * 1024) return null;
    bullets++;
    output.add(line);
  }
  return bullets == 0 ? null : '## $version\n${output.join('\n')}';
}
