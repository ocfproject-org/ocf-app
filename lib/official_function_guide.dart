// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'official.dart';
import 'official_transcript.dart';

typedef _GuideLink = ({String id, String reason, String? cue});
typedef _Chain = ({
  String title,
  List<_GuideLink> steps,
  List<_GuideLink> variations,
});
typedef _Revision = ({String date, String commit, String subject});
typedef _Command = ({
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
  );

  final String source, preparation;
  final Map<String, _Guide> guides;
  final List<_Chain> chains;
  final Map<String, dynamic> _editions;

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

  static Future<OfficialFunctionGuides> load() async =>
      OfficialFunctionGuides.read(
        await rootBundle.loadString('assets/catalog/function-guides.json'),
      );

  static OfficialFunctionGuides read(String raw) {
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
    this.id,
    this.stackCue,
  });

  final OfficialFunctionGuides content;
  final String? id, stackCue;
  final Set<String> hasRecording;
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
          preparationId: preparationId,
          preparationAcknowledged: preparationAcknowledged,
        ),
      ),
    );
    // A recording button can jump back to the official audio browser from
    // any depth. Ordinary Back still returns to the previous guide or chain.
    if (context.mounted && picked != null) Navigator.pop(context, picked);
  }

  Widget _link(
    BuildContext context,
    _GuideLink link, {
    String? title,
    bool showCue = false,
  }) {
    final cue = showCue
        ? link.cue ??
              content.guides[link.id]?.commands
                  .where((command) => command.primary)
                  .firstOrNull
                  ?.cue
        : null;
    final subtitle = [
      ?cue,
      if (link.reason.isNotEmpty) link.reason,
    ].join(' · ');
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title ?? content.guides[link.id]?.title ?? link.id),
      subtitle: subtitle.isEmpty ? null : Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: !content.contains(link.id)
          ? null
          : () => _openGuide(context, link.id, stackCue: link.cue),
    );
  }

  @override
  Widget build(BuildContext context) {
    final guide = content.guides[id];
    final commands = [
      if (stackCue != null)
        ...?guide?.commands.where((command) => command.cue == stackCue),
      ...?guide?.commands.where((command) => command.cue != stackCue),
    ];
    final styles = Theme.of(context).textTheme;
    final functions = content.guides.entries.toList()
      ..sort((a, b) => a.value.title.compareTo(b.value.title));
    final chains = guide == null
        ? content.chains
        : content.chains.where(
            (chain) => [
              ...chain.steps,
              ...chain.variations,
            ].any((step) => step.id == id),
          );
    return Scaffold(
      appBar: AppBar(title: Text(guide?.title ?? 'Function guides')),
      body: SafeArea(
        top: false,
        child: SelectionArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              if (guide != null) ...[
                Text(guide.description),
                const SizedBox(height: 16),
                Text('How to use this function', style: styles.titleLarge),
                for (final command in commands) ...[
                  const SizedBox(height: 12),
                  Text(
                    command.cue == stackCue
                        ? 'Selected stack cue'
                        : command.primary
                        ? 'Primary activation'
                        : 'Secondary command',
                    style: styles.titleMedium,
                  ),
                  Text(command.cue, style: styles.titleSmall),
                  if (command.usage.isNotEmpty) Text(command.usage),
                  if (command.explanation.isNotEmpty) Text(command.explanation),
                  if (command.status == 'documented')
                    for (final (index, step) in command.steps.indexed)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('${index + 1}. $step'),
                      )
                  else
                    Text(
                      command.status == 'review-pending'
                          ? 'No activation steps are published for this command.'
                          : 'No activation steps are specified. Don’t infer a procedure from the cue.',
                    ),
                ],
                if (guide.duration.isNotEmpty)
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: const Text('Use and duration'),
                    children: [
                      for (final line in guide.duration)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(line),
                        ),
                    ],
                  ),
                if (guide.tip case final tip?) ...[
                  const SizedBox(height: 12),
                  Text('Aphantasia-friendly tip', style: styles.titleMedium),
                  Text(tip),
                ],
                const SizedBox(height: 16),
              ],
              ExpansionTile(
                key: const PageStorageKey('guide-preparation-disclosure-v1'),
                tilePadding: EdgeInsets.zero,
                title: Text(
                  preparationAcknowledged
                      ? 'Preparation Learning'
                      : 'Preparation first',
                  style: styles.titleLarge,
                ),
                initiallyExpanded: !preparationAcknowledged,
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(content.preparation),
                  if (hasRecording.contains(preparationId))
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => Navigator.pop(context, preparationId),
                        child: const Text('Open Preparation Learning'),
                      ),
                    ),
                ],
              ),
              if (guide case final guide?) ...[
                if (guide.prior case final prior?) ...[
                  Text('Optional prior practice', style: styles.titleLarge),
                  _link(context, (
                    id: prior,
                    cue: null,
                    reason: 'If you already know it, you can use it during Energy Ball. You can also learn Energy Ball on its own.',
                  )),
                ],
                const SizedBox(height: 12),
                Text('Explore related practices', style: styles.titleLarge),
                if (guide.related.isEmpty)
                  const Text(
                    'No related practice is listed. You can choose this one independently.',
                  )
                else ...[
                  const Text(
                    'These links are optional, one-way suggestions, not prerequisites.',
                  ),
                  for (final link in guide.related) _link(context, link),
                ],
              ],
              if (chains.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text('Function Chains', style: styles.titleLarge),
                const Text(
                  'Optional sequences. You can use the whole chain or choose individual practices. Nothing plays automatically.',
                ),
                for (final chain in chains)
                  ExpansionTile(
                    key: PageStorageKey(chain.title),
                    title: Text(chain.title),
                    tilePadding: EdgeInsets.zero,
                    children: [
                      for (final (index, link) in chain.steps.indexed)
                        _link(
                          context,
                          link,
                          showCue: true,
                          title:
                              '${index + 1}. ${content.guides[link.id]?.title ?? link.id}',
                        ),
                      for (final link in chain.variations) _link(context, link),
                    ],
                  ),
              ],
              if (guide != null) ...[
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text('Function change history'),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Up to five canonical-file source revisions through ${content.source.substring(0, 12)}. This does not include older or shared-file changes, and it does not establish that a new recording was published.',
                    ),
                    if (guide.history.isEmpty)
                      const Text(
                        'No source revision records are available at this revision.',
                      ),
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
                    child: const Text('Open available recordings'),
                  )
                else
                  const Text(
                    'No published recording is listed in this app’s catalog.',
                  ),
              ] else ...[
                const SizedBox(height: 16),
                Text('All function guides', style: styles.titleLarge),
                for (final entry in functions)
                  _link(context, (id: entry.key, reason: '', cue: null)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
