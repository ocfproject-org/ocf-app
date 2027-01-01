// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/audio_sources/link_review.dart';

// Synthetic syntax only; never contacted and not a controlled live share.
const folder = 'https://mega.nz/folder/00000000';
const keyed = '$folder#0000000000000000000000';

class _SecondRecognizer implements SourceLinkRecognizer {
  @override
  String get providerId => 'synthetic';

  @override
  SourceAccessRequirement? recognize(Uri link) =>
      link.host == 'source.invalid' && link.path == '/folder/example'
          ? SourceAccessRequirement.password : null;
}

void main() {
  late SourceLinkRegistry registry;
  setUp(() {
    registry = SourceLinkRegistry([
      const MegaFolderLinkRecognizer(), _SecondRecognizer(),
    ]);
  });

  test('parses multiple providers and editable immediately preceding labels', () {
    final rows = registry.parse('Synthetic label\n$keyed\n'
        'Second label https://source.invalid/folder/example\nUnrelated text');
    expect(rows, hasLength(2));
    expect(rows.first.providerId, 'mega');
    expect(rows.first.label, 'Synthetic label');
    expect(rows.first.requirement, SourceAccessRequirement.embeddedKey);
    expect(rows.last.providerId, 'synthetic');
    expect(rows.last.label, 'Second label');
    rows.first.label = 'Edited';
    expect(rows.first.label, 'Edited');
  });

  test('single link, duplicate and enclosing punctuation', () {
    expect(registry.parse(keyed).single.sensitiveLink.toString(), keyed);
    expect(registry.parse('<$keyed>\n$keyed'), hasLength(1));
    expect(registry.parse('($folder).').single.sensitiveLink.toString(), folder);
  });

  test('blank line and previous URL do not become labels', () {
    expect(registry.parse('Old label\n\n$folder').single.label, isNull);
    final rows = registry.parse('$folder\nhttps://source.invalid/folder/example');
    expect(rows.last.label, isNull);
  });

  test('rejects malformed links, file links, credentials and lookalike hosts', () {
    for (final input in [
      'http://mega.nz/folder/00000000',
      'https://mega.nz.evil.invalid/folder/00000000',
      'https://user@mega.nz/folder/00000000',
      'https://mega.nz:443/folder/00000000',
      '$folder?secret=synthetic',
      '$folder#short',
      'https://mega.nz/file/00000000',
      'https://mega.nz/folder/short',
      'https://mega.nz/#P!',
      'https://mega.nz/#P!synthetic%2F',
      'unrelated text',
    ]) {
      expect(registry.parse(input), isEmpty, reason: input);
    }
  });

  test('raw authority rejects explicit ports before URI normalization', () {
    final cases = <String, String>{
      'mega.nz:443': 'explicit default port normalizes away',
      'mega.nz:0443': 'zero-padded default port normalizes away',
      'mega.nz:8443': 'non-default port',
      'mega.nz:': 'empty explicit port',
      'mega.nz%3a443': 'encoded authority delimiter',
      'user@mega.nz': 'userinfo',
    };
    for (final entry in cases.entries) {
      expect(registry.parse('https://${entry.key}/folder/00000000'),
          isEmpty, reason: entry.value);
    }
    expect(registry.parse(folder), hasLength(1), reason: 'canonical authority');
    expect(registry.parse('HTTPS://MEGA.NZ/folder/00000000'), hasLength(1),
        reason: 'case-insensitive scheme and host remain supported');
  });

  test('missing key cannot be satisfied by password', () {
    final requirement = registry.parse(folder).single.requirement;
    expect(requirement, SourceAccessRequirement.separateKey);
    expect(const SourceAccessInput(password: 'synthetic').supplies(requirement), isFalse);
    expect(const SourceAccessInput(key: 'synthetic').supplies(requirement), isTrue);
    expect(const SourceAccessInput(key: 'synthetic')
        .supplies(SourceAccessRequirement.password), isFalse);
    expect(const SourceAccessInput(password: 'synthetic')
        .supplies(SourceAccessRequirement.password), isTrue);
  });

  test('password wrapper reaches review without claiming a folder target', () {
    final row = registry.parse('Synthetic wrapper\n'
        'https://mega.nz/#P!synthetic').single;
    expect(row.requirement, SourceAccessRequirement.password);
    expect(row.label, 'Synthetic wrapper');
    expect(const SourceAccessInput(key: 'synthetic').supplies(row.requirement),
        isFalse);
    expect(const SourceAccessInput(password: 'synthetic')
        .supplies(row.requirement), isTrue);
    expect(row.toString(), 'SourceLinkReview(<redacted>)');
  });

  test('debug representations redact input and edited labels', () {
    final row = registry.parse('Sensitive synthetic label\n$keyed').single;
    expect(row.toString(), 'SourceLinkReview(<redacted>)');
    expect(const SourceAccessInput(key: 'synthetic', password: 'synthetic').toString(),
        'SourceAccessInput(<redacted>)');
  });

  test('registry rejects ambiguous provider IDs without echoing inputs', () {
    expect(() => SourceLinkRegistry([
      const MegaFolderLinkRecognizer(), const MegaFolderLinkRecognizer(),
    ]), throwsArgumentError);
  });

  test('review collection is immutable and no providers means no recognition', () {
    expect(() => registry.parse(folder).clear(), throwsUnsupportedError);
    expect(SourceLinkRegistry([]).parse(folder), isEmpty);
  });
}
