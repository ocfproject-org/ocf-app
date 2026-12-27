// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n/language_store.dart';
import 'l10n/strings.dart';

class AppChangelogPage extends StatefulWidget {
  const AppChangelogPage({super.key, this.installedVersion});

  final String? installedVersion;

  @override
  State<AppChangelogPage> createState() => _AppChangelogPageState();
}

class _AppChangelogPageState extends State<AppChangelogPage> {
  Future<List<ReleaseNote>>? _notes;
  String? _tag;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The app-root resolver supplies the admitted locale. Use the existing
    // language registry to derive its asset tag, never an OS preference.
    final active = Localizations.localeOf(context);
    final choice = OcfLanguage.values
        .where((language) => language.locale == active)
        .firstOrNull;
    final next = choice == OcfLanguage.english
        ? null
        : choice?.locale?.toLanguageTag();
    if (_notes == null || _tag != next) {
      _tag = next;
      _notes = _load(next);
    }
  }

  Future<List<ReleaseNote>> _load(String? tag) async {
    final source = parseReleaseNotes(
      await rootBundle.loadString('CHANGELOG.md', cache: false),
    );
    return localizedReleaseNotes(source, tag);
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    final showEnglishLabel =
        Localizations.localeOf(context).languageCode != 'en';
    return Scaffold(
      appBar: AppBar(title: Text(copy.settingsCopyChangelog)),
      body: SafeArea(
        child: FutureBuilder<List<ReleaseNote>>(
          future: _notes,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: TextButton(
                  onPressed: () => setState(() => _notes = _load(_tag)),
                  child: Text(copy.clOpenError),
                ),
              );
            }
            final notes = snapshot.data;
            if (notes == null ||
                snapshot.connectionState != ConnectionState.done) {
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
            final recent = notes.isNotEmpty && notes.first.isMaintenance
                ? notes.skip(1).where((note) => !note.isMaintenance).firstOrNull
                : null;
            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (showEnglishLabel && _tag == null && notes.isNotEmpty)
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
                    if (recent != null) ...[
                      _heading(context, copy.clRecentChanges),
                      _release(
                        context,
                        recent,
                        installed: recent == installed,
                        initiallyExpanded: true,
                      ),
                    ],
                    if (notes.length > 1) ...[
                      _heading(context, copy.clOlder),
                      for (final note
                          in notes.skip(1).where((note) => note != recent))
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
    ReleaseNote note, {
    required bool installed,
    required bool initiallyExpanded,
  }) => ExpansionTile(
    title: Text(note.title),
    subtitle: installed ? Text(ocfStrings(context).clInstalled) : null,
    initiallyExpanded: initiallyExpanded,
    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
    expandedCrossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (_tag != null && !note.hasTranslation)
        Text(ocfStrings(context).clEnglishNotes),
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

class ReleaseNote {
  const ReleaseNote(
    this.title,
    this.blocks, {
    this.hasTranslation = false,
    this.sourceMaintenance = false,
  });

  final String title;
  final List<String> blocks;
  final bool hasTranslation;
  final bool sourceMaintenance;
  bool get isMaintenance =>
      sourceMaintenance ||
      (blocks.lastOrNull ==
              "• Maintenance release. No user-facing app changes." &&
          blocks.where((block) => block.startsWith("• ")).length == 1);

  ReleaseNote translated(Object? entry) {
    if (entry is! Map<String, dynamic>) return this;
    final title = entry['title'];
    final blocks = entry['blocks'];
    final dateIndex = this.title.lastIndexOf(' · ');
    if (title is! String ||
        !title.startsWith('$version ') ||
        (dateIndex != -1 && !title.endsWith(this.title.substring(dateIndex))) ||
        blocks is! List ||
        blocks.length != this.blocks.length ||
        blocks.any((item) => item is! String || item.trim().isEmpty)) {
      return this;
    }
    final sourceSha256 = sha256
        .convert(utf8.encode(jsonEncode([this.title, ...this.blocks])))
        .toString();
    if (entry['source_sha256'] != sourceSha256) return this;
    return ReleaseNote(
      title,
      List<String>.unmodifiable(blocks.cast<String>()),
      hasTranslation: true,
      sourceMaintenance: isMaintenance,
    );
  }

  String get version => title.split(' ').first;
}

/// Read the changelog's release headings, paragraphs and hyphen bullets.
/// Introductory text and Unreleased notes are not release entries.
List<ReleaseNote> parseReleaseNotes(String markdown) {
  final notes = <ReleaseNote>[];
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
      notes.add(ReleaseNote(title, blocks));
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

Future<List<ReleaseNote>> localizedReleaseNotes(
  List<ReleaseNote> source,
  String? tag,
) async {
  if (tag == null) return source;
  try {
    final data = jsonDecode(
      await rootBundle.loadString(
        'assets/help/release-notes-$tag.json',
        cache: false,
      ),
    );
    if (data is Map<String, dynamic> &&
        data['schema'] == 1 &&
        data['locale'] == tag &&
        data['notes'] is Map<String, dynamic>) {
      final entries = data['notes'] as Map<String, dynamic>;
      return [
        for (final note in source) note.translated(entries[note.version]),
      ];
    }
  } on FormatException {
    // Never associate an invalid translation with a published release.
  } on FlutterError {
    // Packs are optional for development builds. Keep exact English visible.
  }
  return source;
}
