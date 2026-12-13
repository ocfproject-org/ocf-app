// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'l10n/strings.dart';
import 'recording_removal.dart';

class AudioReferencesDialog extends StatelessWidget {
  const AudioReferencesDialog({
    super.key,
    required this.title,
    required this.references,
    this.editSession,
    this.editBlock,
    this.editableIds,
    this.bedReplacementIds = const {},
    this.replaceBed,
    this.heading,
    this.explanation,
  });

  final String title;
  final String? heading;
  final String? explanation;
  final AudioInUse references;
  final Future<void> Function(String id)? editSession;
  final Set<String>? editableIds;
  final Set<String> bedReplacementIds;
  final Future<void> Function(String id)? replaceBed;
  final Future<void> Function(TimelineAudioReference reference)? editBlock;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(heading ?? 'Audio is still in use'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            explanation ??
                '“$title” was not deleted. Remove or replace it in the items below where editing is available.',
          ),
          const SizedBox(height: 8),
          for (final session in references.sessions)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(session.title)),
                      if (editSession case final open?
                          when editableIds?.contains(session.id) ?? true)
                        TextButton(
                          onPressed: () async {
                            Navigator.pop(context);
                            await open(session.id);
                          },
                          child: const Text('Edit'),
                        ),
                      if (editSession == null ||
                          !(editableIds?.contains(session.id) ?? true))
                        Expanded(
                          child: Text(
                            session.imported
                                ? 'Protected imported session'
                                : 'Cannot be edited here',
                          ),
                        ),
                    ],
                  ),
                  if (replaceBed case final replace?
                      when bedReplacementIds.contains(session.id))
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: () async {
                          Navigator.pop(context);
                          await replace(session.id);
                        },
                        child: Text(ocfStrings(context).savedBedSwapAction),
                      ),
                    ),
                ],
              ),
            ),
          for (final block in references.blocks)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(child: Text(timelineAudioReferenceLabel(block))),
                  if (editBlock case final open?)
                    TextButton(
                      onPressed: () async {
                        Navigator.pop(context);
                        await open(block);
                      },
                      child: const Text('Edit block'),
                    ),
                ],
              ),
            ),
          for (final item in references.other)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(item),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ],
    );
  }
}
