// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'bundled_function_guide_locales.dart';
import 'cue_prose_locales.dart';
import 'function_cue_style.dart';
import 'function_guide_locales.dart';
import 'guide_supplement_locales.dart';
import 'l10n/narration_language.dart';
import 'l10n/strings.dart';
import 'official.dart';
import 'official_transcript.dart';
import 'tv_presentation.dart';
import 'official_guides.dart';
import 'regular_guide_preview.dart';
import 'translation_report.dart';

const _spokenCueLocale = Locale('en', 'US');

typedef _GuideLink = ({String id, String reason, String? cue});
typedef _Chain = ({
  String title,
  List<_GuideLink> steps,
  List<_GuideLink> variations,
});
typedef _Revision = ({String date, String commit, String subject});
typedef _Command = ({
  String? id,
  bool primary,
  String cue,
  String usage,
  String explanation,
  String status,
  List<String> steps,
});
typedef _Guide = ({
  String title,
  String description,
  String? prior,
  String? tip,
  List<String> duration,
  List<_GuideLink> related,
  List<_Revision> history,
  List<_Command> commands,
});

class OfficialFunctionGuides {
  OfficialFunctionGuides._(
    this.source,
    this.preparation,
    this.guides,
    this.chains,
    this._editions,
    this.locales,
    this.cueLocales,
    this.supplementLocales,
    this.regularGuides,
  );

  final String source, preparation;
  final Map<String, _Guide> guides;
  final List<_Chain> chains;
  final Map<String, dynamic> _editions;
  final FunctionGuideLocales? locales;
  final CueProseLocales? cueLocales;
  final GuideSupplementLocales? supplementLocales;
  final RegularGuidePreview? regularGuides;

  OfficialGuide? regularGuide(String id, String locale, {String? sourceSnapshotSha}) =>
      sourceSnapshotSha != null && sourceSnapshotSha != regularGuideIndexSha
          ? null : regularGuides?.guide(id, locale);

  LocalizedFunctionGuide? translated(String id, String locale) {
    final match = locales?.resolve(id, locale);
    return match == null || match.contentLocale == canonicalFunctionGuideLocale
        ? null
        : match;
  }

  ({List<String> notes, OfficialTranscript? transcript})? recording(
    OfficialAudio asset,
  ) {
    final row = _editions[asset.assetId];
    if (row is! Map<String, dynamic> ||
        row['sha'] != asset.sha ||
        row['tag'] != asset.tag ||
        row['edition'] != asset.edition ||
        row['locale'] != asset.locale ||
        row['voice'] != asset.voice)
      return null;
    return (
      notes: List<String>.unmodifiable((row['notes'] as List).cast<String>()),
      transcript: OfficialTranscript.read(row['transcript']),
    );
  }

  bool contains(String id) => guides.containsKey(id);

  /// Excerpt only a complete documented sequence, never one step or an
  /// arbitrarily chosen mode from a multi-command function.
  List<String> quickSteps(String id) {
    final guide = guides[id];
    if (guide == null || guide.commands.length != 1) return const [];
    final command = guide.commands.single;
    if (command.status != 'documented' ||
        command.steps.fold(0, (length, step) => length + step.length) > 400) {
      return const [];
    }
    return command.steps;
  }

  ({String id, String title})? recommendedPrior(String id) {
    final prior = guides[id]?.prior;
    if (prior == null || prior == id) return null;
    final title = guides[prior]?.title;
    return title == null ? null : (id: prior, title: title);
  }


  static Future<OfficialFunctionGuides> load({RegularGuidePreview? regularGuides}) async {
    final raw = await rootBundle.loadString(
      'assets/catalog/function-guides.json',
    );
    FunctionGuideLocales? locales;
    try {
      locales = await loadBundledFunctionGuideLocales(rootBundle);
    } catch (_) {
      // Locale assets are optional; the canonical function guide still opens.
    }
    CueProseLocales? cueLocales;
    try {
      cueLocales = await CueProseLocales.load(rootBundle, raw);
    } catch (_) {
      // The canonical guide stays readable if optional locale files fail.
    }
    GuideSupplementLocales? supplementLocales;
    try {
      supplementLocales = await GuideSupplementLocales.load(rootBundle, raw);
    } catch (_) {
      // English guides remain available if optional locale assets fail.
    }
    return OfficialFunctionGuides.read(
      raw,
      regularGuides: regularGuides,
      locales: locales,
      cueLocales: cueLocales,
      supplementLocales: supplementLocales,
    );
  }

  static OfficialFunctionGuides read(
    String raw, {
    FunctionGuideLocales? locales,
    CueProseLocales? cueLocales,
    GuideSupplementLocales? supplementLocales,
    RegularGuidePreview? regularGuides,
  }) {
    final data = jsonDecode(raw) as Map<String, dynamic>;
    if (data['schema'] != 1) {
      throw const FormatException('Unsupported function guide bundle.');
    }
    List<T> convert<T>(dynamic rows, T Function(Map<String, dynamic>) read) =>
        List.unmodifiable(
          (rows as List).cast<Map<String, dynamic>>().map(read),
        );
    List<_GuideLink> links(dynamic rows) => convert(
      rows,
      (row) => (
        id: row['id'] as String,
        reason: row['reason'] as String,
        cue: row['cue'] as String?,
      ),
    );
    final guides = (data['guides'] as Map<String, dynamic>).map((id, obj) {
      final guide = obj as Map<String, dynamic>;
      final commands = convert<_Command>(
        guide['commands'],
        (row) => (
          id: row['command_id'] as String?,
          primary: row['primary'] as bool,
          cue: row['cue'] as String,
          usage: row['usage'] as String,
          explanation: row['explanation'] as String,
          status: row['status'] as String,
          steps: List<String>.unmodifiable(
            (row['steps'] as List).cast<String>(),
          ),
        ),
      );
      final history = convert<_Revision>(guide['history'], (row) {
        final commit = row['commit'] as String;
        if (!RegExp(r'^[a-f0-9]{40}$').hasMatch(commit)) {
          throw const FormatException('Invalid guide revision.');
        }
        return (
          date: row['date'] as String,
          commit: commit,
          subject: row['subject'] as String,
        );
      });
      return MapEntry(id, (
        title: guide['title'] as String,
        description: guide['description'] as String,
        prior: guide['prior'] as String?,
        tip: guide['tip'] as String?,
        duration: List<String>.unmodifiable(
          (guide['duration'] as List).cast<String>(),
        ),
        related: links(guide['related']),
        history: history,
        commands: commands,
      ));
    });
    final chains = convert<_Chain>(
      data['chains'],
      (row) => (
        title: row['title'] as String,
        steps: links(row['steps']),
        variations: links(row['variations']),
      ),
    );
    for (final chain in chains) {
      for (final link in [...chain.steps, ...chain.variations]) {
        if (link.cue == null) continue;
        final matches = guides[link.id]?.commands
            .where((command) => command.cue == link.cue)
            .length;
        if (matches != 1) {
          throw const FormatException('Invalid function chain cue override.');
        }
      }
    }
    return OfficialFunctionGuides._(
      data['source'] as String,
      data['preparation'] as String,
      Map.unmodifiable(guides),
      chains,
      Map.unmodifiable(data['editions'] as Map<String, dynamic>),
      locales?.sourceCommit == data['source'] ? locales : null,
      cueLocales,
      supplementLocales?.matches(raw) == true ? supplementLocales : null,
      regularGuides,
    );
  }
}

class OfficialFunctionGuidePage extends StatelessWidget {
  const OfficialFunctionGuidePage({
    super.key,
    required this.content,
    required this.hasRecording,
    required this.preparationId,
    this.preparationAcknowledged = false,
    this.learnedFunctions = const {},
    this.id,
    this.stackCue,
  });

  final OfficialFunctionGuides content;
  final String? id, stackCue;
  final Set<String> hasRecording;
  final Set<String> learnedFunctions;
  final String preparationId;
  final bool preparationAcknowledged;

  Future<void> _openGuide(
    BuildContext context,
    String id, {
    String? stackCue,
  }) async {
    final picked = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => OfficialFunctionGuidePage(
          content: content,
          id: id,
          stackCue: stackCue,
          hasRecording: hasRecording,
          learnedFunctions: learnedFunctions,
          preparationId: preparationId,
          preparationAcknowledged: preparationAcknowledged,
        ),
      ),
    );
    // A recording button can jump back to the official audio browser from
    // any depth. Ordinary Back still returns to the previous guide or chain.
    if (context.mounted && picked != null) Navigator.pop(context, picked);
  }

  ({String text, Locale? locale}) _sourceTitle(
    BuildContext context,
    String id,
  ) {
    final uiTag = Localizations.localeOf(context).toLanguageTag();
    final regular = content.regularGuide(id, uiTag);
    if (regular != null) {
      return (text: regular.title, locale: narrationLanguage(uiTag));
    }
    final reviewed = content.translated(id, uiTag);
    if (reviewed != null) {
      return (
        text: reviewed.guide.title,
        locale: narrationLanguage(reviewed.contentLocale),
      );
    }
    final canonical = content.guides[id];
    return (
      text: canonical?.title ?? id,
      locale: canonical == null ? null : _spokenCueLocale,
    );
  }

  String _title(BuildContext context, String id) =>
      _sourceTitle(context, id).text;

  Widget _linkTitle(BuildContext context, String id, int? number) {
    final title = _sourceTitle(context, id);
    if (number == null) return Text(title.text, locale: title.locale);
    final numbered = ocfStrings(context).guideNumberedEntry(number, title.text);
    // Preserve the existing localized numbering. Only the known source
    // title, not the interface's surrounding text, receives its locale.
    final start = numbered.lastIndexOf(title.text);
    if (title.locale == null || start < 0) return Text(numbered);
    return Text.rich(TextSpan(children: [
      TextSpan(text: numbered.substring(0, start)),
      TextSpan(text: title.text, locale: title.locale),
      TextSpan(text: numbered.substring(start + title.text.length)),
    ]));
  }

  Widget _link(
    BuildContext context,
    _GuideLink link, {
    int? titleNumber,
    Locale? reasonLocale,
    bool showCue = false,
    bool showLearned = false,
  }) {
    final linkCommand = showCue
        ? content.guides[link.id]?.commands.where((command) =>
            link.cue == null ? command.primary : command.cue == link.cue).firstOrNull
        : null;
    final localCue = content.regularGuides?.displayCue(
      linkCommand?.id, Localizations.localeOf(context).toLanguageTag());
    final cue = showCue ? localCue ?? link.cue ?? linkCommand?.cue : null;
    final cueLocale = localCue == null
        ? _spokenCueLocale
        : narrationLanguage(Localizations.localeOf(context).toLanguageTag());
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: showLearned
          ? _learnedIndicator(context, learnedFunctions.contains(link.id))
          : null,
      title: _linkTitle(context, link.id, titleNumber),
      subtitle: cue == null
          ? (link.reason.isEmpty
                ? null
                : Text(link.reason, locale: reasonLocale))
          : Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: cue,
                    style: functionCueStyle(context),
                    locale: cueLocale,
                  ),
                  if (link.reason.isNotEmpty)
                    TextSpan(text: ' · ${link.reason}', locale: reasonLocale),
                ],
              ),
            ),
      trailing: const Icon(Icons.chevron_right),
      onTap: !content.contains(link.id)
          ? null
          : () => _openGuide(context, link.id, stackCue: link.cue),
    );
  }

  Widget _learnedIndicator(BuildContext context, bool learned) {
    final l10n = ocfStrings(context);
    return Tooltip(
      message: learned ? l10n.browseLearned : l10n.browseUnlearned,
      child: Icon(
        learned ? Icons.check_circle : Icons.radio_button_unchecked,
        size: 18,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ocfStrings(context);
    final uiLocale = Localizations.localeOf(context);
    final uiLanguage = uiLocale.languageCode;
    final uiTag = uiLocale.toLanguageTag();
    final guide = content.guides[id];
    final localized = id == null
        ? null
        : content.translated(
            id!,
            Localizations.localeOf(context).toLanguageTag(),
          );
    final regularGuide = id == null ? null : content.regularGuide(id!, uiTag);
    final regularBadge = content.regularGuides?.badge(uiTag);
    final commands = [
      if (stackCue != null)
        ...?guide?.commands.where((command) => command.cue == stackCue),
      ...?guide?.commands.where((command) => command.cue != stackCue),
    ];
    ({LocalizedCueProse text, String locale})? resolvedProse(_Command command) {
      final regular = content.regularGuides?.prose(command.id, uiTag);
      return regular != null
          ? (text: regular, locale: uiTag)
          : content.cueLocales?.resolveWithLocale(command.id, uiTag);
    }
    final prose = {
      for (final command in commands) command: resolvedProse(command),
    };
    Locale? proseLocale(_Command command) => prose[command] == null
        ? _spokenCueLocale
        : narrationLanguage(prose[command]!.locale);
    final regularSupplement = content.regularGuides?.supplemental(uiTag);
    final reviewedSupplement = regularSupplement == null
        ? content.supplementLocales?.resolveWithLocale(uiTag)
        : null;
    final supplement = regularSupplement ??
        reviewedSupplement?.fields ?? const <String, String>{};
    final supplementTag = regularSupplement != null
        ? uiTag
        : reviewedSupplement?.locale;
    Locale? supplementLocale(String address) => supplement.containsKey(address)
        ? narrationLanguage(supplementTag)
        : _spokenCueLocale;
    final guideAddress = '/guides/$id';
    _GuideLink translatedLink(_GuideLink link, String address) => (
      id: link.id,
      reason: supplement[address] ?? link.reason,
      cue: link.cue,
    );
    final anyLocalized =
        regularGuide != null ||
        localized != null ||
        prose.values.any((v) => v != null) ||
        supplement.keys.any((address) => address.startsWith('$guideAddress/'));
    final localPreparation = content.regularGuides?.preparationInstructions(uiTag);
    final closeCue = id == 'OCF-FND-001'
        ? content.regularGuides?.displayCue('OCF-CMD-FND-001-ACCESS-CLOSE', uiTag)
        : null;
    final styles = Theme.of(context).textTheme;
    final functions = content.guides.entries.toList()
      ..sort(
        (a, b) => _title(context, a.key).compareTo(_title(context, b.key)),
      );
    final chains = content.chains.indexed.where(
      (entry) =>
          guide == null ||
          [
            ...entry.$2.steps,
            ...entry.$2.variations,
          ].any((step) => step.id == id),
    );
    return Scaffold(
      appBar: AppBar(
        bottom: regularBadge == null ? null : PreferredSize(
          preferredSize: const Size.fromHeight(24),
          child: Padding(padding: const EdgeInsets.all(4), child: Text(regularBadge)),
        ),
        title: guide == null
            ? Text(l10n.guideIndexTitle)
            : Text(
                _title(context, id!),
                locale: _sourceTitle(context, id!).locale,
              ),
      ),
      body: SafeArea(
        top: false,
        child: TelevisionReaderScroll(
          label: guide == null ? l10n.guideIndexTitle : _title(context, id!),
          autofocus: guide != null, compactFocusCue: true,
          child: TelevisionReadingSelectionArea(
          child: ListView(
            primary: MediaQuery.navigationModeOf(context) == NavigationMode.directional ? true : null,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              if (id == null && regularBadge != null)
                TranslationReportEntry(
                  scope: TranslationReviewScope.forView(
                    locale: uiTag,
                    resolvedLocale: uiTag,
                    provisional: true,
                    contextId: 'function-guide-index',
                    surface: TranslationSurface.guideIndex,
                  ),
                  showLabel: false,
                ),
              if (guide != null) ...[
                Text(
                  regularGuide?.description ?? localized?.guide.description ?? guide.description,
                  locale: regularGuide != null
                      ? narrationLanguage(uiTag)
                      : localized != null
                          ? narrationLanguage(localized.contentLocale)
                          : _spokenCueLocale,
                ),
                if (uiLanguage != 'en' && regularGuide == null)
                  Text(
                    !anyLocalized
                        ? l10n.guideEnglishOnly
                        : l10n.guideEnglishProse,
                  ),
                if (regularGuide != null)
                  TranslationReportEntry(
                    scope: TranslationReviewScope.forView(
                      locale: uiTag,
                      resolvedLocale: uiTag,
                      provisional: true,
                      contextId: id!,
                      surface: TranslationSurface.guide,
                    ),
                    showLabel: false,
                  ),
                const SizedBox(height: 16),
                Text(l10n.guideHowTo, style: styles.titleLarge),
                for (final command in commands) ...[
                  const SizedBox(height: 12),
                  Text(
                    command.cue == stackCue
                        ? l10n.guideStackCue
                        : command.primary
                        ? l10n.guidePrimaryCue
                        : l10n.guideSecondaryCue,
                    style: styles.titleMedium,
                  ),
                  Text(
                    content.regularGuides?.displayCue(command.id, uiTag) ?? command.cue,
                    style: functionCueStyle(context, styles.titleSmall),
                    locale: content.regularGuides?.displayCue(command.id, uiTag) != null
                        ? narrationLanguage(uiTag) : _spokenCueLocale,
                  ),
                  if (command.usage.isNotEmpty)
                    Text(
                      prose[command]?.text.usage ?? command.usage,
                      locale: proseLocale(command),
                    ),
                  if (command.explanation.isNotEmpty)
                    Text(
                      prose[command]?.text.explanation ?? command.explanation,
                      locale: proseLocale(command),
                    ),
                  if (command.status == 'documented')
                    for (final (index, step)
                        in (prose[command]?.text.steps ?? command.steps).indexed)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '${index + 1}. $step',
                          locale: proseLocale(command),
                        ),
                      )
                  else
                    Text(
                      command.status == 'review-pending'
                          ? l10n.guideStepsPending
                          : l10n.guideStepsAbsent,
                    ),
                ],
                if (closeCue != null) ...[
                  const SizedBox(height: 12),
                  Text(l10n.guideSecondaryCue, style: styles.titleMedium),
                  Text(
                    closeCue,
                    style: functionCueStyle(context, styles.titleSmall),
                    locale: narrationLanguage(uiTag),
                  ),
                ],
                if (guide.duration.isNotEmpty)
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text(l10n.guideDuration),
                    children: [
                      for (final (index, line) in guide.duration.indexed)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            supplement['$guideAddress/duration/$index'] ?? line,
                            locale: supplementLocale('$guideAddress/duration/$index'),
                          ),
                        ),
                    ],
                  ),
                if (guide.tip case final tip?) ...[
                  const SizedBox(height: 12),
                  Text(l10n.guideAphantasia, style: styles.titleMedium),
                  Text(
                    supplement['$guideAddress/tip'] ?? tip,
                    locale: supplementLocale('$guideAddress/tip'),
                  ),
                ],
                const SizedBox(height: 16),
              ],
              ExpansionTile(
                key: const PageStorageKey('guide-preparation-disclosure-v1'),
                tilePadding: EdgeInsets.zero,
                title: Text(
                  preparationAcknowledged
                      ? l10n.guidePreparationTitle
                      : l10n.guidePreparationFirst,
                  style: styles.titleLarge,
                ),
                initiallyExpanded: !preparationAcknowledged,
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    localPreparation ?? content.preparation,
                    locale: localPreparation == null
                        ? _spokenCueLocale
                        : narrationLanguage(uiTag),
                  ),
                  if (hasRecording.contains(preparationId))
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => Navigator.pop(context, preparationId),
                        child: Text(l10n.guideOpenPreparation),
                      ),
                    ),
                ],
              ),
              if (guide case final guide?) ...[
                if (guide.prior case final prior?) ...[
                  Text(l10n.guidePrior, style: styles.titleLarge),
                  _link(context, (
                    id: prior,
                    cue: null,
                    reason: l10n.guideEnergyPrior,
                  )),
                ],
                const SizedBox(height: 12),
                Text(l10n.guideRelated, style: styles.titleLarge),
                if (guide.related.isEmpty)
                  Text(l10n.guideNoRelated)
                else ...[
                  Text(l10n.guideRelatedOptional),
                  for (final (index, link) in guide.related.indexed)
                    _link(
                      context,
                      translatedLink(
                        link,
                        '$guideAddress/related/$index/reason',
                      ),
                      reasonLocale: supplementLocale('$guideAddress/related/$index/reason'),
                    ),
                ],
              ],
              if (chains.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(l10n.guideChains, style: styles.titleLarge),
                Text(l10n.guideChainDescription),
                for (final (chainIndex, chain) in chains)
                  ExpansionTile(
                    key: PageStorageKey(chain.title),
                    leading: chain.steps.isNotEmpty &&
                            chain.steps.every(
                              (step) => learnedFunctions.contains(step.id),
                            )
                        ? _learnedIndicator(context, true)
                        : null,
                    title: Text(
                      supplement['/chains/$chainIndex/title'] ?? chain.title,
                      locale: supplementLocale('/chains/$chainIndex/title'),
                    ),
                    tilePadding: EdgeInsets.zero,
                    children: [
                      for (final (index, link) in chain.steps.indexed)
                        _link(
                          context,
                          translatedLink(
                            link,
                            '/chains/$chainIndex/steps/$index/reason',
                          ),
                          showCue: true,
                          showLearned: true,
                          titleNumber: index + 1,
                          reasonLocale: supplementLocale('/chains/$chainIndex/steps/$index/reason'),
                        ),
                      for (final (index, link) in chain.variations.indexed)
                        _link(
                          context,
                          translatedLink(
                            link,
                            '/chains/$chainIndex/variations/$index/reason',
                          ),
                          reasonLocale: supplementLocale('/chains/$chainIndex/variations/$index/reason'),
                          showLearned: true,
                        ),
                    ],
                  ),
              ],
              if (guide != null) ...[
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text(l10n.guideHistory),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.guideHistoryNotes(content.source.substring(0, 12)),
                    ),
                    if (guide.history.isEmpty) Text(l10n.guideNoHistory),
                    for (final revision in guide.history)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(revision.subject),
                        subtitle: Text(
                          '${revision.date} · ${revision.commit.substring(0, 12)}',
                        ),
                      ),
                  ],
                ),
                if (hasRecording.contains(id))
                  FilledButton(
                    onPressed: () => Navigator.pop(context, id),
                    child: Text(l10n.guideOpenRecordings),
                  )
                else
                  Text(l10n.guideNoRecordings),
              ] else ...[
                const SizedBox(height: 16),
                Text(l10n.guideAll, style: styles.titleLarge),
                for (final entry in functions)
                  _link(context, (id: entry.key, reason: '', cue: null)),
              ],
            ],
          ),
        ),
        ),
      ),
    );
  }
}
