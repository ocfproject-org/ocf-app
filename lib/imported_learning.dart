// SPDX-License-Identifier: Apache-2.0
import 'official.dart';
import 'web_backup.dart';

enum LearnedLabel {
  exactRecording('Learned recording'),
  personalFunction('Learned with your Personal Function'),
  anotherEdition('Another edition in learned history'),
  guide('Guide in learned history');

  const LearnedLabel(this.text);
  final String text;

  bool get countsAsLearned => this == exactRecording || this == personalFunction;
}

enum OfficialBrowseFilter {
  all,
  unlearned,
  learned,
  todo,
  favorite,
  noCompletions,
  completedOnce,
  repeated;

  bool get isPractice => switch (this) {
    OfficialBrowseFilter.noCompletions ||
    OfficialBrowseFilter.completedOnce ||
    OfficialBrowseFilter.repeated => true,
    _ => false,
  };

  /// Offers are newest-first. Learned deliberately surfaces the marked
  /// edition; Not learned asks whether the default matching edition is marked.
  OfficialAudio? pick(
    Iterable<OfficialAudio> matches,
    Map<String, LearnedLabel> labels,
    ImportedLearning? library,
  ) {
    if (this == OfficialBrowseFilter.unlearned ||
        this == OfficialBrowseFilter.noCompletions) {
      final latest = matches.firstOrNull;
      return latest != null && includes(latest, labels, library)
          ? latest
          : null;
    }
    return matches
        .where((offer) => includes(offer, labels, library))
        .firstOrNull;
  }

  bool includes(
    OfficialAudio offer,
    Map<String, LearnedLabel> labels,
    ImportedLearning? library,
  ) => switch (this) {
    OfficialBrowseFilter.all => true,
    OfficialBrowseFilter.unlearned =>
      !(labels[offer.assetId]?.countsAsLearned ?? false),
    OfficialBrowseFilter.learned =>
      labels[offer.assetId]?.countsAsLearned ?? false,
    OfficialBrowseFilter.todo => library?.hasFlag(offer, 'todo') ?? false,
    OfficialBrowseFilter.favorite =>
      library?.hasFlag(offer, 'favorite') ?? false,
    OfficialBrowseFilter.noCompletions =>
      library?.completedPractices(offer) == 0,
    OfficialBrowseFilter.completedOnce =>
      library?.completedPractices(offer) == 1,
    OfficialBrowseFilter.repeated =>
      (library?.completedPractices(offer) ?? 0) >= 2,
  };
}

JsonObject nativeLearningMark(OfficialAudio offer) => {
  'subject': offer.isPreparation ? 'preparation:ocf' : offer.functionId,
  'edition': offer.edition,
  'locale': offer.locale,
  'asset': offer.assetId,
  'sha256': offer.sha,
};

class ImportedLearning {
  ImportedLearning(JsonObject? library)
    : _records = (library?['records'] as List? ?? []).cast<JsonObject>(),
      _practiceEnabled = nativePracticeConsent(library ?? {}) != null,
      _flags = {
        for (final row
            in (library?['flags'] as List? ?? []).whereType<JsonObject>())
          if (row['subject'] is String && row['kind'] is String)
            (row['subject'] as String, row['kind'] as String),
      } {
    final learned = nativeLearnedRows(library ?? {});
    final practices = nativePracticeEvents(library ?? {});
    _native = learned.map(canonical).toSet();
    _personal = nativePersonalLearnedIds(library ?? {});
    _practiceCounts = _countPractices(practices);
    _nativePreparation =
        learned.any((row) => row['subject'] == _ocfPrep) ||
        practices.any(
          (row) => (row['recording'] as JsonObject)['subject'] == _ocfPrep,
        );
  }
  final List<JsonObject> _records;
  late final Set<String> _native, _personal;
  bool hasPersonalMark(String id) => _personal.contains(id);
  late final Map<String, int> _practiceCounts;
  final bool _practiceEnabled;
  late final bool _nativePreparation;

  /// This only controls recurring help. It does not mark a different
  /// recording or edition as learned.
  bool get preparationAcknowledged =>
      _nativePreparation ||
      _records.any(
        (row) => row['subject'] == _ocfPrep || row['subject'] == _externalPrep,
      );

  bool get showsPracticeFilters =>
      _practiceEnabled || _practiceCounts.isNotEmpty;

  static Map<String, int> _countPractices(List<JsonObject> events) {
    final counts = <String, int>{};
    for (final event in events) {
      counts.update(
        canonical(event['recording']),
        (n) => n + 1,
        ifAbsent: () => 1,
      );
    }
    return counts;
  }

  int completedPractices(OfficialAudio offer) =>
      _practiceCounts[canonical(nativeLearningMark(offer))] ?? 0;
  bool hasNativeMark(OfficialAudio offer) =>
      _native.contains(canonical(nativeLearningMark(offer)));
  bool hasImportedMark(OfficialAudio offer) {
    final subject = offer.isPreparation ? _ocfPrep : offer.functionId;
    return _records.any(
      (row) => row['subject'] == subject && _recordMatches(row, offer),
    );
  }

  final Set<(String, String)> _flags;
  bool hasFlag(OfficialAudio offer, String kind) => _flags.contains((
    offer.isPreparation ? _ocfPrep : offer.functionId,
    kind,
  ));
  static const _ocfPrep = 'preparation:ocf';
  static const _externalPrep = 'preparation:human-plus';

  bool get externalPreparation =>
      _records.any((row) => row['subject'] == _externalPrep);

  Map<String, List<JsonObject>> _subjects() {
    final out = <String, List<JsonObject>>{};
    for (final record in _records) {
      final subject = record['subject'];
      if (subject is! String || subject == _externalPrep) continue;
      out
          .putIfAbsent(
            subject == _ocfPrep ? preparationLearningId : subject,
            () => [],
          )
          .add(record);
    }
    return out;
  }

  Map<String, LearnedLabel> labelsFor(List<OfficialAudio> offers) {
    final subjects = _subjects();
    final exact = <String, OfficialAudio>{};
    for (final offer in offers) {
      if (hasNativeMark(offer) ||
          (subjects[offer.functionId]?.any(
                (mark) => _recordMatches(mark, offer),
              ) ??
              false)) {
        exact[offer.assetId] = offer;
      }
    }
    final prior = <(String, String, String), Set<String>>{};
    for (final offer in exact.values) {
      if (offer.stableVoiceId case final voice?) {
        prior
            .putIfAbsent((offer.functionId, offer.locale, voice), () => {})
            .add(offer.edition);
      }
    }
    final result = <String, LearnedLabel>{};
    for (final offer in offers) {
      if (exact.containsKey(offer.assetId)) {
        result[offer.assetId] = LearnedLabel.exactRecording;
      } else if (hasPersonalMark(offer.functionId)) {
        result[offer.assetId] = LearnedLabel.personalFunction;
      } else if (offer.stableVoiceId != null &&
          (prior[(offer.functionId, offer.locale, offer.stableVoiceId!)]?.any(
                (edition) => edition != offer.edition,
              ) ??
              false)) {
        result[offer.assetId] = LearnedLabel.anotherEdition;
      } else if (subjects[offer.functionId]?.any(
            (mark) =>
                mark['recording'] == null &&
                mark['guide'] is JsonObject &&
                (mark['guide'] as JsonObject)['locale'] == offer.locale,
          ) ??
          false) {
        result[offer.assetId] = LearnedLabel.guide;
      }
    }
    return result;
  }

  static bool _recordMatches(JsonObject mark, OfficialAudio offer) {
    final data = mark['recording'];
    if (data is! JsonObject ||
        data['tag'] != offer.tag ||
        data['edition'] != offer.edition ||
        data['locale'] != offer.locale)
      return false;
    final assets = data['assets'];
    if (assets is! List) return false;
    final sibling = offer.flacSibling;
    return assets.whereType<JsonObject>().any(
      (asset) =>
          (asset['format'] == 'mp3' &&
              asset['id'] == offer.assetId &&
              asset['sha256'] == offer.sha) ||
          (sibling != null &&
              offer.stableVoiceId != null &&
              data['voice'] == offer.stableVoiceId &&
              asset['format'] == 'flac' &&
              asset['id'] == sibling.id &&
              asset['sha256'] == sibling.sha),
    );
  }
}
