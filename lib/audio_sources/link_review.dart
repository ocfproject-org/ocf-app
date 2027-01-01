// SPDX-License-Identifier: Apache-2.0

/// Local recognition only. Implementations must not perform IO or decode keys.
abstract interface class SourceLinkRecognizer {
  String get providerId;
  SourceAccessRequirement? recognize(Uri link);
}

enum SourceAccessRequirement { embeddedKey, separateKey, password }

/// Ephemeral review input: deliberately has no serialization API. Do not pass
/// this object, its label, or its URI to diagnostics, backups or saved recipes.
class SourceLinkReview {
  SourceLinkReview._(this.providerId, this._link, this.requirement, this.label);

  final String providerId;
  final Uri _link;
  final SourceAccessRequirement requirement;
  String? label;

  /// Only hand to a provider after explicit user review/confirmation.
  Uri get sensitiveLink => _link;

  @override
  String toString() => 'SourceLinkReview(<redacted>)';
}

/// Recognition registry, not a listing or transfer adapter. There is no default
/// registration: availability must eventually be gated by the private bridge.
class SourceLinkRegistry {
  SourceLinkRegistry(Iterable<SourceLinkRecognizer> recognizers)
      : _recognizers = List.unmodifiable(recognizers) {
    final ids = <String>{};
    for (final recognizer in _recognizers) {
      if (!ids.add(recognizer.providerId)) {
        throw ArgumentError('Duplicate source provider');
      }
    }
  }

  final List<SourceLinkRecognizer> _recognizers;
  static final _url = RegExp(r'''https://[^\s<>"']+''', caseSensitive: false);

  /// Ignores unrelated text. A label is either text immediately before a URL
  /// on the same line or the immediately preceding non-URL line. Review edits
  /// remain local. Repeated exact URLs produce one review row.
  List<SourceLinkReview> parse(String message) {
    final result = <SourceLinkReview>[];
    final seen = <Uri>{};
    String? preceding;
    for (final line in message.split(RegExp(r'\r?\n'))) {
      final matches = _url.allMatches(line).toList();
      if (matches.isEmpty) {
        preceding = line.trim().isEmpty ? null : line.trim();
        continue;
      }
      for (var i = 0; i < matches.length; i++) {
        final match = matches[i];
        final text = match.group(0)!.replaceFirst(RegExp(r'[.,;:)\]}]+$'), '');
        // Uri normalizes an explicit default port (:443) away. Check the raw
        // authority first, before normalization can erase prohibited syntax.
        final authority = RegExp(r'^https://([^/?#]+)', caseSensitive: false)
            .firstMatch(text)?.group(1);
        if (authority == null || authority.contains(':') ||
            authority.contains('@') || authority.contains('%') ||
            authority.contains('\\')) continue;
        final link = Uri.tryParse(text);
        if (link == null || link.scheme != 'https' ||
            link.userInfo.isNotEmpty || link.hasPort || link.hasQuery) continue;
        for (final recognizer in _recognizers) {
          final requirement = recognizer.recognize(link);
          if (requirement == null) continue;
          if (seen.add(link)) {
            final prefix = i == 0 ? line.substring(0, match.start).trim() : '';
            result.add(SourceLinkReview._(recognizer.providerId, link,
                requirement, i == 0 ? (prefix.isEmpty ? preceding : prefix) : null));
          }
          break;
        }
      }
      preceding = null;
    }
    return List.unmodifiable(result);
  }
}

/// Local syntax recognition only; this is NOT an SDK adapter. A password
/// wrapper is a candidate, not proof of a folder. After confirmation the SDK
/// must decode it and validate the target as a folder before login.
class MegaFolderLinkRecognizer implements SourceLinkRecognizer {
  const MegaFolderLinkRecognizer();

  @override
  String get providerId => 'mega';

  @override
  SourceAccessRequirement? recognize(Uri link) {
    if (link.scheme != 'https' || link.host != 'mega.nz' ||
        link.userInfo.isNotEmpty || link.hasPort || link.hasQuery) return null;
    if (link.path == '/' &&
        RegExp(r'^P![A-Za-z0-9_-]+$').hasMatch(link.fragment)) {
      return SourceAccessRequirement.password;
    }
    if (!RegExp(r'^/folder/[A-Za-z0-9_-]{8}$').hasMatch(link.path)) return null;
    if (link.fragment.isEmpty) return SourceAccessRequirement.separateKey;
    if (!RegExp(r'^[A-Za-z0-9_-]{22}$').hasMatch(link.fragment)) return null;
    return SourceAccessRequirement.embeddedKey;
  }
}

/// Keys and passwords are distinct opaque input fields. No password is ever
/// treated as a missing key. Actual validation belongs to the official SDK.
class SourceAccessInput {
  const SourceAccessInput({this.key, this.password});
  final String? key;
  final String? password;

  bool supplies(SourceAccessRequirement requirement) => switch (requirement) {
    SourceAccessRequirement.embeddedKey => true,
    SourceAccessRequirement.separateKey => key?.isNotEmpty ?? false,
    SourceAccessRequirement.password => password?.isNotEmpty ?? false,
  };

  @override
  String toString() => 'SourceAccessInput(<redacted>)';
}
