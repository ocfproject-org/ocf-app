// SPDX-License-Identifier: Apache-2.0

final _version = RegExp(
  r'^\d{1,8}\.\d{1,8}\.\d{1,8}(?:-(?:alpha|beta|rc)\.\d{1,8})?$',
);
final _heading = RegExp(r'^## (?:v)?(\S+)');

/// Use the project's version-headed changelog, not a GitHub-generated
/// cumulative comparison body. Missing or ambiguous entries are unavailable.
String? exactDirectUpdateNotes(String tag, String changelog) {
  final target = tag.startsWith('v') ? tag.substring(1) : tag;
  if (!_version.hasMatch(target) || changelog.length > 512 * 1024) return null;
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
