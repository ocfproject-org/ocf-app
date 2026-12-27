// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'direct_update_notes.dart';
import 'app_changelog_page.dart';
import 'l10n/language_store.dart';
import 'l10n/strings.dart';

/// Shared presentation for verified direct-update offers across platforms.
class UpdateNotesView extends StatefulWidget {
  const UpdateNotesView({
    super.key,
    required this.targetTag,
    this.installedVersion,
    this.changelog,
    this.fallbackTargetNotes,
  });
  final String targetTag;
  final String? installedVersion;
  final String? changelog;
  final String? fallbackTargetNotes;

  @override
  State<UpdateNotesView> createState() => _UpdateNotesViewState();
}

class _UpdateNotesViewState extends State<UpdateNotesView> {
  Future<List<ReleaseNote>>? _translations;
  String? _locale;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active = Localizations.localeOf(context);
    final locale = OcfLanguage.values
        .where((language) => language.locale == active)
        .firstOrNull
        ?.locale
        ?.toLanguageTag();
    if (_locale != locale) {
      _locale = locale;
      _loadTranslations();
    }
  }

  @override
  void didUpdateWidget(UpdateNotesView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.changelog != widget.changelog) _loadTranslations();
  }

  void _loadTranslations() {
    _translations = _locale == null || _locale == 'en'
        ? null
        : localizedReleaseNotes(
            parseReleaseNotes(widget.changelog ?? ''),
            _locale,
          );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<ReleaseNote>>(
    future: _translations,
    builder: (context, snapshot) =>
        _buildNotes(context, snapshot.data ?? const []),
  );

  Widget _buildNotes(BuildContext context, List<ReleaseNote> translations) {
    final copy = ocfStrings(context);
    final history = updateHistory(
      widget.targetTag,
      widget.installedVersion,
      widget.changelog,
    );
    final changes = history.changes;
    final other = history.other;
    final fallback = widget.fallbackTargetNotes;
    final foreign = Localizations.localeOf(context).languageCode != 'en';
    Widget chapter(UpdateChapter entry) {
      final note = translations
          .where((note) => note.version == entry.version && note.hasTranslation)
          .firstOrNull;
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                copy.directUpdateWhatsNew(entry.version),
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            const SizedBox(height: 6),
            if (foreign && note == null) Text(copy.clEnglishNotes),
            Text(note?.blocks.join('\n\n') ?? entry.notes),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (history.complete)
          Semantics(
            header: true,
            child: Text(
              copy.directUpdateChangesSince(widget.installedVersion!),
            ),
          )
        else
          Text(copy.directUpdateHistoryIncomplete),
        for (final entry in changes) chapter(entry),
        if (changes.isEmpty && other.isNotEmpty) chapter(other.first),
        if (other.length > (changes.isEmpty ? 1 : 0))
          ExpansionTile(
            title: Text(copy.directUpdateOtherNotes),
            children: [
              for (final entry in other.skip(changes.isEmpty ? 1 : 0))
                chapter(entry),
            ],
          ),
        if (changes.isEmpty && other.isEmpty) ...[
          if (foreign && fallback != null) Text(copy.clEnglishNotes),
          Text(fallback ?? copy.directUpdateNotesMissing),
        ],
      ],
    );
  }
}
