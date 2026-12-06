// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:isolate';

import 'official.dart';
import 'personal_plan.dart';
import 'template_origin.dart';

typedef OfficialTemplateSelection = ({
  TemplateOrigin origin,
  PersonalFunctionCatalog catalog,
});

class OfficialTemplateIndex {
  OfficialTemplateIndex.decode(String source)
    : _data = _object(jsonDecode(source)) {
    if (_data['schemaVersion'] != 1 || _object(_data['assets']).isEmpty) {
      throw const FormatException('Unknown official template index.');
    }
  }

  static Future<OfficialTemplateIndex> decodeInBackground(String source) =>
      Isolate.run(() => OfficialTemplateIndex.decode(source));

  final Map<String, Object?> _data;

  static Map<String, Object?> _object(Object? value) {
    if (value is! Map<String, Object?>) {
      throw const FormatException('Invalid official template index.');
    }
    return value;
  }

  TemplateOrigin? originFor(OfficialAudio offer) {
    if (offer.locale != 'en-US' ||
        offer.isPreparation ||
        _data['exportRevision'] != offer.sourceCommit ||
        _data['manifestSha'] != offer.manifestSha ||
        _data['edition'] != offer.edition ||
        _data['tag'] != offer.tag)
      return null;
    final asset = _object(_data['assets'])[offer.assetId];
    if (asset == null) return null;
    final row = _object(asset);
    if (row['functionId'] != offer.functionId) return null;
    return TemplateOrigin.fromJson({
      'title': offer.title,
      'functionId': offer.functionId,
      'edition': offer.edition,
      'locale': offer.locale,
      'assetId': offer.assetId,
      'renderRevision': row['renderRevision'],
      'manifestSha': offer.manifestSha,
    });
  }

  OfficialTemplateSelection select(OfficialAudio offer) {
    final origin = originFor(offer);
    if (origin == null) {
      throw const FormatException(
        'No matching authored template is bundled for this recording.',
      );
    }
    final exact = _object(_object(_data['catalogs'])[origin.renderRevision]);
    if (exact['upstreamCommit'] != origin.renderRevision) {
      throw const FormatException(
        'The bundled template revision is inconsistent.',
      );
    }
    final catalog = PersonalFunctionCatalog.decode(jsonEncode(exact));
    if (!catalog.functions.any((f) => f.id == origin.functionId)) {
      throw const FormatException(
        'The selected function is not in this authored template.',
      );
    }
    return (origin: origin, catalog: catalog);
  }
}
