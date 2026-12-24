// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'l10n/strings.dart';

final _sourceUri = Uri.https('github.com', '/ocfproject-org/ocf-app');
final _issuesUri = Uri.https('github.com', '/ocfproject-org/ocf-app/issues');
final _discordUri = Uri.https('discord.gg', '/kxW8bKbqr');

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
    final copy = ocfStrings(context);
    try {
      if (await open(uri)) return;
    } catch (_) {
      // Keep the URL and Copy action available without a browser.
    }
    if (context.mounted) {
      final messenger = ScaffoldMessenger.of(context);
      messenger.removeCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(content: Text(copy.projectLinksBrowserFailed)),
      );
    }
  }

  Future<void> _copy(BuildContext context, Uri uri) async {
    final copy = ocfStrings(context);
    String message;
    try {
      await Clipboard.setData(ClipboardData(text: uri.toString()));
      message = copy.projectLinksCopied;
    } catch (_) {
      message = copy.projectLinksCopyFailed;
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    final discord = (
      label: copy.settingsCopyDiscord,
      description: copy.projectLinksDiscordDetails,
      uri: _discordUri,
    );
    final links = [
      (
        label: copy.projectLinksSourceLabel,
        description: copy.projectLinksSourceDetails,
        uri: _sourceUri,
      ),
      (
        label: copy.projectLinksIssuesLabel,
        description: copy.projectLinksIssuesDetails,
        uri: _issuesUri,
      ),
      discord,
    ];
    // English has always used lower-case link names in its action labels.
    String actionLabel(String label) =>
        copy.localeName == 'en' ? label.toLowerCase() : label;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          communityOnly ? copy.settingsCopyDiscord : copy.settingsCopySource,
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            for (final link in communityOnly ? [discord] : links) ...[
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
                    label: Text(copy.projectLinksOpen(actionLabel(link.label))),
                    onPressed: () => _launch(context, link.uri),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.copy_outlined),
                    label: Text(copy.projectLinksCopy(actionLabel(link.label))),
                    onPressed: () => _copy(context, link.uri),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
            if (!communityOnly) Text(copy.projectLinksReport),
          ],
        ),
      ),
    );
  }
}
