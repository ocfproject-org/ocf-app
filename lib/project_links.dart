// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

final _discord = (
  label: 'OCF Community Discord',
  description: 'Meet other listeners, ask questions, and share ideas.',
  uri: Uri.https('discord.gg', '/kxW8bKbqr'),
);

final _links = [
  (
    label: 'App source code',
    description: 'Read the code or contribute a change on GitHub.',
    uri: Uri.https('github.com', '/ocfproject-org/ocf-app'),
  ),
  (
    label: 'Issues and feature requests',
    description: 'Report a bug or discuss an improvement for the app.',
    uri: Uri.https('github.com', '/ocfproject-org/ocf-app/issues'),
  ),
  _discord,
];

Future<bool> _openInBrowser(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

class ProjectLinksPage extends StatelessWidget {
  const ProjectLinksPage({
    super.key,
    this.open = _openInBrowser,
    this.communityOnly = false,
  });

  final Future<bool> Function(Uri) open;
  final bool communityOnly;

  Future<void> _launch(BuildContext context, Uri uri) async {
    try {
      if (await open(uri)) return;
    } catch (_) {
      // Keep the URL and Copy action available without a browser.
    }
    if (context.mounted) {
      final messenger = ScaffoldMessenger.of(context);
      messenger.removeCurrentSnackBar();
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Could not open a browser. Copy the link to open it yourself.',
          ),
        ),
      );
    }
  }

  Future<void> _copy(BuildContext context, Uri uri) async {
    String message;
    try {
      await Clipboard.setData(ClipboardData(text: uri.toString()));
      message = 'Link copied.';
    } catch (_) {
      message = 'Could not copy the link. The address is shown above.';
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        communityOnly ? _discord.label : 'Source code and contribute',
      ),
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          for (final link in communityOnly ? [_discord] : _links) ...[
            Semantics(
              header: true,
              child: Text(
                link.label,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            Text(link.description),
            const SizedBox(height: 6),
            SelectableText(link.uri.toString()),
            Wrap(
              spacing: 8,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.open_in_new),
                  label: Text('Open ${link.label.toLowerCase()}'),
                  onPressed: () => _launch(context, link.uri),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.copy_outlined),
                  label: Text('Copy ${link.label.toLowerCase()} link'),
                  onPressed: () => _copy(context, link.uri),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
          if (!communityOnly)
            const Text(
              'For a bug report, include the app version, what you expected, and what happened. Leave out private recordings and other personal information.',
            ),
        ],
      ),
    ),
  );
}
