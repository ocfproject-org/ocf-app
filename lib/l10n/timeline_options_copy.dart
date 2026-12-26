// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'app_localizations.dart';

/// Compatibility accessor for callers using a language tag. The canonical
/// ARB catalog owns all translated values.
class TimelineOptionsCopy {
  const TimelineOptionsCopy(this.language);
  final String language;
  AppLocalizations get _copy => lookupAppLocalizations(switch (language) {
    'es' => const Locale('es'),
    'pt-BR' => const Locale('pt', 'BR'),
    'fr' => const Locale('fr'),
    'zh-Hans' => const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
    _ => const Locale('en'),
  });

  String timelineTemplate(String title) => _copy.timelineTemplate(title);
  String get timelineIntro => _copy.timelineIntro;
  String get timelineImported => _copy.timelineImported;
  String get timelineCustomCopy => _copy.timelineCustomCopy;
  String get timelineName => _copy.timelineName;
  String get timelineLimit => _copy.timelineLimit;
  String get timelineLimitExample => _copy.timelineLimitExample;
  String get timelineLimitHelp => _copy.timelineLimitHelp;
  String get timelineEnding => _copy.timelineEnding;
  String get timelineNoSignal => _copy.timelineNoSignal;
  String get timelineLeaveAsleep => _copy.timelineLeaveAsleep;
  String get timelineWakingSignal => _copy.timelineWakingSignal;
  String get timelineWakingTail => _copy.timelineWakingTail;
  String get timelineTimeFormat => _copy.timelineTimeFormat;
  String get timelineWakingHelp => _copy.timelineWakingHelp;
  String get timelineLegacyHelp => _copy.timelineLegacyHelp;
  String get timelineUseLastDuration => _copy.timelineUseLastDuration;
  String get timelineWakingReturnComplete => _copy.timelineWakingReturnComplete;
  String get timelineCloserStarts => _copy.timelineCloserStarts;
  String get timelineCloserEnds => _copy.timelineCloserEnds;
  String get timelineMarkerExample => _copy.timelineMarkerExample;
  String get timelinePortability => _copy.timelinePortability;
  String get timelineOrder => _copy.timelineOrder;
  String get timelineSetLevels => _copy.timelineSetLevels;
  String get timelineNoBlocks => _copy.timelineNoBlocks;
  String timelineTotal(String duration) => _copy.timelineTotal(duration);
  String timelineNumberedBlock(int number, String title) => _copy.timelineNumberedBlock(number, title);
  String timelineMoveUp(int number) => _copy.timelineMoveUp(number);
  String timelineMoveDown(int number) => _copy.timelineMoveDown(number);
  String timelineEditBlock(int number) => _copy.timelineEditBlock(number);
  String timelineRemoveBlock(int number) => _copy.timelineRemoveBlock(number);
  String get timelineReusable => _copy.timelineReusable;
  String get timelineSavedStay => _copy.timelineSavedStay;
  String get timelineEditsLocal => _copy.timelineEditsLocal;
  String get timelineBrowseSaved => _copy.timelineBrowseSaved;
  String get timelineNewBlock => _copy.timelineNewBlock;
  String get timelineNoMedia => _copy.timelineNoMedia;
  String timelineEditSaved(String title) => _copy.timelineEditSaved(title);
  String timelineAddedNumber(String title, int number) => _copy.timelineAddedNumber(title, number);
  String timelineAddSaved(String title) => _copy.timelineAddSaved(title);
  String timelineRemoveSaved(String title) => _copy.timelineRemoveSaved(title);
}
