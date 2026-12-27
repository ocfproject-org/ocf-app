// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

final _version = RegExp(
  r'^\d{1,8}\.\d{1,8}\.\d{1,8}(?:-(?:alpha|beta|rc|labs)\.\d{1,8})?$',
);
final _heading = RegExp(r'^## (?:v)?(\S+)');

/// Use the project's version-headed changelog, not a GitHub-generated
/// cumulative comparison body. Missing or ambiguous entries are unavailable.
String? exactDirectUpdateNotes(String tag, String changelog) {
  final target = tag.startsWith('v') ? tag.substring(1) : tag;
  if (!_version.hasMatch(target) || changelog.length > 1024 * 1024) return null;
  final lines = <String>[];
  var matches = 0;
  var inTarget = false;
  for (final line in changelog.split('\n')) {
    if (line.startsWith('## ')) {
      inTarget = _heading.firstMatch(line)?.group(1) == target;
      if (inTarget) matches++;
    } else if (inTarget) {
      lines.add(line);
    }
  }
  final result = lines.join('\n').trim();
  return matches == 1 && result.isNotEmpty && result.length <= 16 * 1024
      ? result
      : null;
}

const _maxHistory = 1024 * 1024;
final _plan = RegExp(
  r'^<!-- ocf-release-plan:v1 (v0\.1\.0-alpha\.[1-9][0-9]{0,8}) ([a-f0-9]{40}) ([a-f0-9]{40}) ([a-f0-9]{64}) ([a-f0-9]{64}) -->$',
);
final _snapshot = RegExp(
  r'^<!-- ocf-bundled-changelog:v1 ([A-Za-z0-9+/=]+) -->$',
);

class _BoundedHistorySink implements Sink<List<int>> {
  final bytes = BytesBuilder(copy: false);
  @override
  void add(List<int> data) {
    if (data.length > _maxHistory - bytes.length) {
      throw const FormatException('Oversized release history');
    }
    bytes.add(data);
  }

  @override
  void close() {}
}

/// Read the immutable bundled history from the selected release's own
/// frozen plan, never from mutable main or an unrelated release.
String? verifiedPublishedReleaseHistory(String tag, Object? body) {
  if (body is! String || body.length > 128 * 1024) return null;
  final lines = body.split('\n');
  final plans = lines
      .where((s) => s.startsWith('<!-- ocf-release-plan:v1'))
      .toList();
  final snapshots = lines
      .where((s) => s.startsWith('<!-- ocf-bundled-changelog:v1'))
      .toList();
  if (plans.length != 1 ||
      snapshots.length != 1 ||
      snapshots.single.length > 48000)
    return null;
  final plan = _plan.firstMatch(plans.single);
  final snapshot = _snapshot.firstMatch(snapshots.single);
  if (plan == null || snapshot == null || plan[1] != tag || plan[2] == plan[3])
    return null;
  final index = body.indexOf('\n## Desktop downloads\n');
  if (index < 0) return null;
  final publicNotes = body.substring(0, index);
  if (!publicNotes.startsWith('# OCF App ${tag.substring(1)}\n') ||
      !publicNotes.endsWith(
        '\nSource: ${plan[2]}\nPrevious release source: ${plan[3]}\n',
      ) ||
      sha256.convert(utf8.encode(publicNotes)).toString() != plan[4])
    return null;
  try {
    final sink = _BoundedHistorySink();
    final stream = ZLibDecoder().startChunkedConversion(sink);
    stream.add(base64.decode(snapshot[1]!));
    stream.close();
    final bytes = sink.bytes.takeBytes();
    if (sha256.convert(bytes).toString() != plan[5]) return null;
    final history = utf8.decode(bytes);
    return exactDirectUpdateNotes(tag, history) == null ? null : history;
  } on FormatException {
    return null;
  } on Exception {
    return null;
  }
}

typedef UpdateChapter = ({String version, String notes});
typedef UpdateHistory = ({
  List<UpdateChapter> changes,
  List<UpdateChapter> other,
  bool complete,
});
final _numberedVersion = RegExp(
  r'^(\d+\.\d+\.\d+-(?:alpha|beta|rc|labs)\.)(\d+)$',
);

bool maintenanceReleaseNotes(String notes) {
  final normalized = _normalizedNotes(notes);
  return normalized == '- Maintenance release. No user-facing app changes.' ||
      normalized ==
          'Installation and updates\n- Maintenance release. No user-facing app changes.';
}

String _normalizedNotes(String notes) => notes
    .split('\n')
    .map((line) => line.trim())
    .where((line) => line.isNotEmpty && line != 'Test release.')
    .join('\n');

UpdateHistory updateHistory(
  String targetTag,
  String? installedVersion,
  String? markdown,
) {
  final target = targetTag.startsWith('v') ? targetTag.substring(1) : targetTag;
  final targetMatch = _numberedVersion.firstMatch(target);
  final baselineMatch = _numberedVersion.firstMatch(installedVersion ?? '');
  final exact = exactDirectUpdateNotes(target, markdown ?? '');
  UpdateHistory fallback() => (
    changes: exact == null ? [] : [(version: target, notes: exact)],
    other: [],
    complete: false,
  );
  if (targetMatch == null ||
      baselineMatch == null ||
      targetMatch[1] != baselineMatch[1] ||
      exact == null)
    return fallback();
  final upper = int.parse(targetMatch[2]!);
  final lower = int.parse(baselineMatch[2]!);
  if (lower >= upper) return fallback();
  final byBuild = <int, UpdateChapter>{};
  final hits = <int>{};
  int? build;
  String? version;
  var lines = <String>[];
  void finish() {
    final number = build;
    if (number == null) return;
    final notes = lines.join('\n').trim();
    if (notes.isNotEmpty && notes.length <= 16 * 1024) {
      byBuild[number] = (version: version!, notes: notes);
    }
  }

  for (final line in markdown!.split('\n')) {
    if (line.startsWith('## ')) {
      finish();
      build = null;
      lines = [];
      version = _heading.firstMatch(line)?.group(1);
      final match = _numberedVersion.firstMatch(version ?? '');
      if (match == null || match[1] != targetMatch[1]) continue;
      final number = int.parse(match[2]!);
      if (number > upper) continue;
      if (!hits.add(number)) return fallback();
      build = number;
    } else if (build != null) {
      lines.add(line);
    }
  }
  finish();
  final builds = byBuild.keys.toList()..sort();
  final seen = <String>{};
  final changes = <UpdateChapter>[];
  final other = <UpdateChapter>[];
  for (final build in builds) {
    final chapter = byBuild[build]!;
    final novel = seen.add(_normalizedNotes(chapter.notes));
    if (build <= lower) continue;
    if (!novel || maintenanceReleaseNotes(chapter.notes)) {
      other.add(chapter);
    } else {
      changes.add(chapter);
    }
  }
  return (
    changes: changes.reversed.toList(),
    other: other.reversed.toList(),
    complete:
        byBuild.containsKey(lower) &&
        hits.where((build) => build >= lower).every(byBuild.containsKey),
  );
}
