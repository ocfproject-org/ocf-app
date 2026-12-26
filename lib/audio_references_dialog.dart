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
    this.replaceWorkingBed,
    this.replaceAll,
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
  final Future<void> Function()? replaceWorkingBed;
  final Future<void> Function()? replaceAll;
  final Future<void> Function(TimelineAudioReference reference)? editBlock;

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    return AlertDialog(
      scrollable: true,
      title: Text(heading ?? copy.libraryAudioInUse),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(explanation ?? copy.libraryAudioInUseHelp(title)),
          const SizedBox(height: 8),
          if (replaceAll case final replace?)
            OutlinedButton(
              onPressed: () async {
                Navigator.pop(context);
                await replace();
              },
              child: Text(copy.audioReplaceAll),
            ),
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
                          child: Text(copy.libraryEditReference),
                        ),
                      if (editSession == null ||
                          !(editableIds?.contains(session.id) ?? true))
                        Expanded(
                          child: Text(
                            session.imported
                                ? copy.libraryProtectedImport
                                : copy.libraryNotEditableHere,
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
          if (references.blocks.any((block) => block.timelineTitle != null))
            Text(copy.workingTimelineSeparate),
          if (replaceWorkingBed case final replace?)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () async {
                  Navigator.pop(context);
                  await replace();
                },
                child: Text(copy.workingBedSwapAction),
              ),
            ),
          for (final block in references.blocks)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(switch (block.timelineTitle) {
                      final title? => copy.libraryTimelineReference(
                        title,
                        block.index + 1,
                        block.blockTitle,
                      ),
                      null => copy.libraryPresetReference(
                        block.index + 1,
                        block.blockTitle,
                      ),
                    }),
                  ),
                  if (editBlock case final open?)
                    TextButton(
                      onPressed: () async {
                        Navigator.pop(context);
                        await open(block);
                      },
                      child: Text(copy.libraryEditBlock),
                    ),
                ],
              ),
            ),
          for (final kind in references.kinds)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(switch (kind) {
                AudioReferenceKind.acceptedTemplateTake =>
                  copy.libraryUseAcceptedTake,
                AudioReferenceKind.savedMix => copy.libraryUseSavedMix,
                AudioReferenceKind.openMix => copy.libraryUseOpenMix,
                AudioReferenceKind.workingTimelineBackground =>
                  copy.timelineBackgroundLabel,
                AudioReferenceKind.savedFocusJourney => copy.fjJourneysTitle,
              }),
            ),
          for (final item in references.opaqueOther)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(item),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(copy.libraryDone),
        ),
      ],
    );
  }
}
