// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

typedef HelpLink = ({String label, Uri uri});
typedef HelpBlock = ({String text, List<HelpLink> links});
typedef HelpSection = ({String id, String title, List<HelpBlock> blocks});
typedef HelpArticle = ({
  String id,
  String title,
  Uri uri,
  List<HelpSection> sections,
});

final class ListeningHelp {
  ListeningHelp._(this.source, this.articles);
  final String source;
  final List<HelpArticle> articles;
  static const _asset = 'assets/help/listening-help.json';

  static Future<ListeningHelp> load() async =>
      parse(await rootBundle.loadString(_asset));

  static ListeningHelp parse(String value) {
    const bad = FormatException('Invalid bundled listening guide.');
    if (value.length > 128 * 1024) throw bad;
    final raw = jsonDecode(value);
    if (raw is! Map<String, dynamic> ||
        raw['schema'] != 1 ||
        raw['source'] is! String ||
        !RegExp(r'^[a-f0-9]{40}$').hasMatch(raw['source'] as String)) {
      throw bad;
    }
    String text(Object? value, {bool empty = false}) {
      if (value is! String ||
          value.length > 10000 ||
          (!empty && value.trim().isEmpty)) {
        throw bad;
      }
      return value;
    }

    Uri url(Object? value) {
      final uri = Uri.tryParse(text(value));
      if (uri == null ||
          uri.scheme != 'https' ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty)
        throw bad;
      return uri;
    }

    List<T> rows<T>(Object? value, T Function(Map<String, dynamic>) parse) {
      if (value is! List || value.length > 100) throw bad;
      return List.unmodifiable(
        value.map((row) {
          if (row is! Map<String, dynamic>) throw bad;
          return parse(row);
        }),
      );
    }

    final seen = <String>{};
    final articles = rows<HelpArticle>(raw['pages'], (page) {
      final id = text(page['id']);
      final uri = url(page['href']);
      if (!{'start', 'how-it-works', 'glossary'}.contains(id) ||
          !seen.add(id) ||
          uri != Uri.https('ocfproject.org', '/$id/')) {
        throw bad;
      }
      final sections = <String>{};
      return (
        id: id,
        title: text(page['title']),
        uri: uri,
        sections: rows<HelpSection>(page['sections'], (section) {
          final anchor = text(section['id'], empty: true);
          if (!RegExp(r'^[a-z0-9-]*$').hasMatch(anchor) ||
              !sections.add(anchor))
            throw bad;
          return (
            id: anchor,
            title: text(section['title'], empty: true),
            blocks: rows<HelpBlock>(
              section['blocks'],
              (block) => (
                text: text(block['text']),
                links: rows<HelpLink>(
                  block['links'],
                  (link) =>
                      (label: text(link['label']), uri: url(link['href'])),
                ),
              ),
            ),
          );
        }),
      );
    });
    if (articles.length != 3 || articles.any((page) => page.sections.isEmpty)) {
      throw bad;
    }
    return ListeningHelp._(raw['source'] as String, articles);
  }

  List<({HelpArticle article, HelpSection section})> search(String query) {
    final terms = query.toLowerCase().trim().split(RegExp(r'\s+'));
    return [
      for (final article in articles)
        for (final section in article.sections)
          if (terms.every(
            (term) => [
              article.title,
              section.title,
              ...section.blocks.map((block) => block.text),
            ].join(' ').toLowerCase().contains(term),
          ))
            (article: article, section: section),
    ];
  }

  HelpArticle? localDestination(Uri uri) {
    if (uri.hasQuery) return null;
    for (final article in articles) {
      if (article.uri == uri.removeFragment() &&
          (!uri.hasFragment ||
              article.sections.any((section) => section.id == uri.fragment))) {
        return article;
      }
    }
    return null;
  }
}

Future<bool> _external(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

class ListeningHelpPage extends StatefulWidget {
  const ListeningHelpPage({
    super.key,
    this.load = ListeningHelp.load,
    this.open = _external,
  });
  final Future<ListeningHelp> Function() load;
  final Future<bool> Function(Uri) open;

  @override
  State<ListeningHelpPage> createState() => _ListeningHelpPageState();
}

class _ListeningHelpPageState extends State<ListeningHelpPage> {
  late final snapshot = widget.load();
  String query = '';

  void _read(ListeningHelp help, HelpArticle article, [String? fragment]) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _ArticlePage(
          article: article,
          fragment: fragment,
          openOriginal: widget.open,
          openLink: (context, uri) async {
            final local = help.localDestination(uri);
            if (local != null) {
              _read(help, local, uri.hasFragment ? uri.fragment : null);
              return;
            }
            try {
              if (await widget.open(uri)) return;
            } catch (_) {
              // Some offline or restricted devices cannot open browser links.
            }
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Could not open the website.')),
              );
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Listening help')),
    body: SafeArea(
      child: FutureBuilder(
        future: snapshot,
        builder: (context, result) {
          final help = result.data;
          if (result.hasError) {
            return const Center(
              child: Text('The bundled guides could not be read.'),
            );
          }
          if (help == null)
            return const Center(child: CircularProgressIndicator());
          final searching = query.trim().isNotEmpty;
          final results = searching
              ? help.search(query)
              : const <({HelpArticle article, HelpSection section})>[];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Read these OCF guides offline. Source links to other sites open only when you tap them.',
              ),
              const SizedBox(height: 12),
              TextField(
                decoration: const InputDecoration(
                  labelText: 'Search listening help',
                ),
                onChanged: (value) => setState(() => query = value),
              ),
              if (!searching)
                for (final article in help.articles)
                  ListTile(
                    title: Text(article.title),
                    onTap: () => _read(help, article),
                  ),
              if (searching && results.isEmpty)
                const Text('No matching guide sections.'),
              for (final match in results)
                ListTile(
                  title: Text(
                    match.section.title.isEmpty
                        ? match.article.title
                        : match.section.title,
                  ),
                  subtitle: Text(match.article.title),
                  onTap: () => _read(help, match.article, match.section.id),
                ),
            ],
          );
        },
      ),
    ),
  );
}

class _ArticlePage extends StatelessWidget {
  const _ArticlePage({
    required this.article,
    this.fragment,
    required this.openLink,
    required this.openOriginal,
  });
  final HelpArticle article;
  final String? fragment;
  final Future<bool> Function(Uri) openOriginal;
  final Future<void> Function(BuildContext, Uri) openLink;

  @override
  Widget build(BuildContext context) {
    final sectionOnly = fragment != null;
    final sections = sectionOnly
        ? article.sections.where((section) => section.id == fragment)
        : article.sections;
    return Scaffold(
      appBar: AppBar(title: Text(article.title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final section in sections) ...[
              if (section.title.isNotEmpty)
                Semantics(
                  header: true,
                  child: Text(
                    section.title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              for (final block in section.blocks) ...[
                const SizedBox(height: 8),
                Text(block.text),
                if (block.links.isNotEmpty)
                  Wrap(
                    children: [
                      for (final link in block.links)
                        TextButton(
                          onPressed: () => openLink(context, link.uri),
                          child: Text(link.label),
                        ),
                    ],
                  ),
              ],
              const SizedBox(height: 16),
            ],
            TextButton.icon(
              onPressed: () async {
                // This is explicitly the original website, not an in-app link.
                try {
                  if (await openOriginal(article.uri)) return;
                } catch (_) {}
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Could not open the website.'),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.open_in_new),
              label: const Text('Open original on the OCF website'),
            ),
          ],
        ),
      ),
    );
  }
}
