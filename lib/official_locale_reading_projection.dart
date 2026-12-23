// SPDX-License-Identifier: Apache-2.0
//
// Read-only projection of the admitted v1 data subset. Not a publisher,
// endpoint, current-screen selector, recorder plan or activation policy.
import 'official.dart';
import 'official_locale_pack.dart';
import 'official_locale_snapshot_store.dart';

/// The existing Audio verifier must return an independently admitted offer
/// from the exact inventory revision requested, not manufacture one from a
/// locale reference. This boundary does not itself authenticate an inventory.
typedef ResolveLocaleReadingRecording = ({
  String audioRevision,
  OfficialAudio offer,
})? Function(
  String audioRevision,
  String functionId,
  LocalePackAudio reference,
);

/// A real existing recording, alongside a reading in another locale/version.
/// The reading is canonical source text, not a claim that this recording
/// contains matching audio or speech timing (even when languages match).
final class OfficialLocaleReadingRecording {
  const OfficialLocaleReadingRecording._(this.offer, this.readingLocale);

  final OfficialAudio offer;
  final String readingLocale;
  String get recordingLocale => offer.locale;
}

/// A genuine text-only function remains a catalog row even without audio.
/// Do not use a fabricated OfficialAudio to route to a transcript.
final class OfficialLocaleReadingDetail {
  const OfficialLocaleReadingDetail._(
    this._function,
    this.locale,
    this.recordings,
  );

  final LocalePackFunction _function;
  final String locale;
  final List<OfficialLocaleReadingRecording> recordings;

  String get id => _function.id;
  String get title => _function.title;
  List<LocalePackCommand> get commands => _function.commands;
  List<LocalePackParagraph> get transcript => _function.transcript;
  bool get hasRecordings => recordings.isNotEmpty;

  /// A command ID addresses its source text, not an activation role. The
  /// v1 payload lacks role and full historical provenance, so this result
  /// must not be used to generate or rewrite a persisted My Morning row.
  LocalePackCommand? command(String commandId) {
    for (final value in commands) {
      if (value.id == commandId) return value;
    }
    return null;
  }
}

/// One captured, immutable snapshot for a reading route. Search, detail,
/// commands, transcript and recording presentation use exactly this object.
/// Capture again only for an explicit route refresh or a new route.
///
/// The v1 source cannot supply guide descriptions/procedure/category, cue
/// roles, canonical Preparation Learning timing, affirmations or personal
/// recording schedules. This class deliberately cannot replace those
/// existing product routes, and never offers a new recorder or audio on the
/// basis of prose alone. It is not installed in the shipped application.
final class OfficialLocaleReadingProjection {
  OfficialLocaleReadingProjection._(
    this._snapshot,
    this.locale,
    this._details,
  );

  final OfficialLocaleSnapshot _snapshot;
  final String locale;
  final Map<String, OfficialLocaleReadingDetail> _details;

  int get sequence => _snapshot.sequence;
  String get coreRevision => _snapshot.coreRevision;
  String get audioRevision => _snapshot.audioRevision;
  Iterable<OfficialLocaleReadingDetail> get entries => _details.values;

  /// Fail closed if an admitted ref has no matching independently verified
  /// offer from this exact Audio revision. Freeze each offer with its route
  /// entry at capture; future inventory changes cannot alter this projection.
  static OfficialLocaleReadingProjection capture(
    OfficialLocaleSnapshot snapshot, {
    required String locale,
    required ResolveLocaleReadingRecording resolveRecording,
  }) {
    final pack = snapshot.forLocale(locale);
    final details = <String, OfficialLocaleReadingDetail>{};
    for (final function in pack.functions.values) {
      final recordings = <OfficialLocaleReadingRecording>[];
      for (final reference in function.audio) {
        final resolution = resolveRecording(
          snapshot.audioRevision, function.id, reference,
        );
        if (resolution == null ||
            resolution.audioRevision != snapshot.audioRevision ||
            resolution.offer.assetId != reference.assetId ||
            resolution.offer.functionId != function.id ||
            resolution.offer.edition != reference.edition ||
            resolution.offer.locale != reference.locale) {
          throw const FormatException(
            'Locale reading recording does not match verified inventory.',
          );
        }
        recordings.add(
          OfficialLocaleReadingRecording._(resolution.offer, locale),
        );
      }
      details[function.id] = OfficialLocaleReadingDetail._(
        function, locale, List.unmodifiable(recordings),
      );
    }
    return OfficialLocaleReadingProjection._(
      snapshot, locale, Map.unmodifiable(details),
    );
  }

  Iterable<OfficialLocaleReadingDetail> search(String query) =>
      _snapshot.search(locale, query.trim()).map(
        (function) => _details[function.id]!,
      );

  OfficialLocaleReadingDetail? detail(String functionId) =>
      _details[functionId];

  ({OfficialLocaleReadingDetail detail, LocalePackCommand command})? cue(
    String functionId,
    String commandId,
  ) {
    final detail = _details[functionId];
    final command = detail?.command(commandId);
    return command == null ? null : (detail: detail!, command: command);
  }
}
