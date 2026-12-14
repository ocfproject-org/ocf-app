// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n/strings.dart';

class AppChangelogPage extends StatefulWidget {
  const AppChangelogPage({super.key, this.installedVersion});

  final String? installedVersion;

  @override
  State<AppChangelogPage> createState() => _AppChangelogPageState();
}

class _AppChangelogPageState extends State<AppChangelogPage> {
  late Future<List<_ReleaseNote>> _notes = _load();

  Future<List<_ReleaseNote>> _load() async => _parseReleaseNotes(
    await rootBundle.loadString('CHANGELOG.md', cache: false),
  );

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    final showEnglishLabel =
        Localizations.localeOf(context).languageCode != 'en';
    return Scaffold(
      appBar: AppBar(title: Text(copy.settingsCopyChangelog)),
      body: SafeArea(
        child: FutureBuilder<List<_ReleaseNote>>(
          future: _notes,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: TextButton(
                  onPressed: () => setState(() => _notes = _load()),
                  child: Text(copy.clOpenError),
                ),
              );
            }
            final notes = snapshot.data;
            if (notes == null) {
              return Center(
                child: CircularProgressIndicator(
                  semanticsLabel: copy.clOpening,
                ),
              );
            }
            final installedVersion = widget.installedVersion;
            final installed = installedVersion == null
                ? null
                : notes
                      .where((note) => note.version == installedVersion)
                      .firstOrNull;
            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (showEnglishLabel && notes.isNotEmpty)
                      Text(copy.clEnglishNotes),
                    if (installedVersion != null)
                      Text(copy.clInstalledVersion(installedVersion)),
                    if (installedVersion != null && installed == null)
                      Text(copy.clNoInstalledNotes),
                    if (notes.isEmpty) Text(copy.clNoNotes),
                    if (notes.isNotEmpty) ...[
                      _heading(context, copy.clLatest),
                      _release(
                        context,
                        notes.first,
                        installed: notes.first == installed,
                        initiallyExpanded: true,
                      ),
                    ],
                    if (notes.length > 1) ...[
                      _heading(context, copy.clOlder),
                      for (final note in notes.skip(1))
                        _release(
                          context,
                          note,
                          installed: note == installed,
                          initiallyExpanded: note == installed,
                        ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _heading(BuildContext context, String label) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 4),
    child: Semantics(
      header: true,
      child: Text(label, style: Theme.of(context).textTheme.titleMedium),
    ),
  );

  Widget _release(
    BuildContext context,
    _ReleaseNote note, {
    required bool installed,
    required bool initiallyExpanded,
  }) => ExpansionTile(
    title: Text(note.title),
    subtitle: installed ? Text(ocfStrings(context).clInstalled) : null,
    initiallyExpanded: initiallyExpanded,
    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
    expandedCrossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final block in note.blocks)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _formattedBlock(block),
        ),
    ],
  );

  Widget _formattedBlock(String block) {
    final parts = block.split('**');
    if (parts.length.isEven) return Text(block);
    return Text.rich(
      TextSpan(
        children: [
          for (final (index, part) in parts.indexed)
            TextSpan(
              text: part,
              style: index.isOdd
                  ? const TextStyle(fontWeight: FontWeight.bold)
                  : null,
            ),
        ],
      ),
    );
  }
}

class _ReleaseNote {
  const _ReleaseNote(this.title, this.blocks);

  final String title;
  final List<String> blocks;

  String get version => title.split(' ').first;
}

/// Read the changelog's release headings, paragraphs and hyphen bullets.
/// Introductory text and Unreleased notes are not release entries.
List<_ReleaseNote> _parseReleaseNotes(String markdown) {
  final notes = <_ReleaseNote>[];
  String? title;
  var blocks = <String>[];
  var buffer = <String>[];

  void finishBlock() {
    if (buffer.isEmpty) return;
    blocks.add(buffer.join(' '));
    buffer = [];
  }

  void finishRelease() {
    finishBlock();
    if (title != null && blocks.isNotEmpty) {
      notes.add(_ReleaseNote(title, blocks));
    }
    blocks = [];
  }

  for (final line in markdown.split('\n')) {
    if (line.startsWith('## ')) {
      finishRelease();
      final heading = line.substring(3).trim();
      title = heading.toLowerCase() == 'unreleased' ? null : heading;
    } else if (title != null) {
      final content = line.trim();
      if (content.isEmpty) {
        finishBlock();
      } else if (content.startsWith('- ')) {
        finishBlock();
        buffer.add('• ${content.substring(2)}');
      } else {
        buffer.add(content);
      }
    }
  }
  finishRelease();
  return notes;
}
