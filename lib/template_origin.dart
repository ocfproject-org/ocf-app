// SPDX-License-Identifier: Apache-2.0

class TemplateOrigin {
  factory TemplateOrigin.fromJson(Map<String, Object?> json) {
    String field(String name, RegExp pattern) {
      final value = json[name];
      if (value is! String || !pattern.hasMatch(value)) {
        throw const FormatException('Invalid official template provenance.');
      }
      return value;
    }

    final title = json['title'];
    if (title is! String || title.trim().isEmpty || title.trim().length > 120) {
      throw const FormatException('Invalid official template title.');
    }
    return TemplateOrigin._(
      title.trim(),
      field('functionId', RegExp(r'^OCF-[A-Z]{3}-[0-9]{3}$')),
      field('edition', RegExp(r'^\d{1,4}\.\d{1,4}\.\d{1,4}$')),
      field('locale', RegExp(r'^[a-z]{2,3}-[A-Z]{2}$')),
      field('assetId', RegExp(r'^asset-[a-f0-9]{64}$')),
      field('renderRevision', RegExp(r'^[a-f0-9]{40}$')),
      field('manifestSha', RegExp(r'^[a-f0-9]{64}$')),
    );
  }

  const TemplateOrigin._(
    this.title,
    this.functionId,
    this.edition,
    this.locale,
    this.assetId,
    this.renderRevision,
    this.manifestSha,
  );

  final String title,
      functionId,
      edition,
      locale,
      assetId,
      renderRevision,
      manifestSha;

  String get label => '$title · $edition · $locale';

  Map<String, Object?> toJson() => {
    'title': title,
    'functionId': functionId,
    'edition': edition,
    'locale': locale,
    'assetId': assetId,
    'renderRevision': renderRevision,
    'manifestSha': manifestSha,
  };
}
