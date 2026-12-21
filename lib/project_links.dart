// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'l10n/strings.dart';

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

const _projectCopy = {
  'es': (
    source: 'Código fuente de la app',
    sourceDetails: 'Lee el código o contribuye con un cambio en GitHub.',
    issues: 'Problemas y propuestas',
    issueDetails: 'Informa de un error o comenta una mejora para la app.',
    discordDetails: 'Conoce a otras personas, haz preguntas y comparte ideas.',
    open: 'Abrir',
    copy: 'Copiar enlace:',
    failed: 'No se pudo abrir el navegador. Copia el enlace para abrirlo por tu cuenta.',
    copied: 'Enlace copiado.',
    copyFailed: 'No se pudo copiar el enlace. La dirección aparece arriba.',
    report: 'Al informar de un error, indica la versión de la app, qué esperabas y qué ocurrió. No incluyas grabaciones privadas ni otros datos personales.',
  ),
  'pt-BR': (
    source: 'Código-fonte do app',
    sourceDetails: 'Leia o código ou contribua com uma alteração no GitHub.',
    issues: 'Problemas e sugestões',
    issueDetails: 'Relate um erro ou discuta uma melhoria para o app.',
    discordDetails:
        'Conheça outras pessoas, faça perguntas e compartilhe ideias.',
    open: 'Abrir',
    copy: 'Copiar link:',
    failed: 'Não foi possível abrir o navegador. Copie o link para abrir por conta própria.',
    copied: 'Link copiado.',
    copyFailed: 'Não foi possível copiar o link. O endereço aparece acima.',
    report: 'Ao relatar um erro, informe a versão do app, o que você esperava e o que aconteceu. Não inclua gravações privadas nem outras informações pessoais.',
  ),
};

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
    final copy =
        _projectCopy[ocfStrings(context).localeName.replaceAll('_', '-')];
    try {
      if (await open(uri)) return;
    } catch (_) {
      // Keep the URL and Copy action available without a browser.
    }
    if (context.mounted) {
      final messenger = ScaffoldMessenger.of(context);
      messenger.removeCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            copy?.failed ??
                'Could not open a browser. Copy the link to open it yourself.',
          ),
        ),
      );
    }
  }

  Future<void> _copy(BuildContext context, Uri uri) async {
    final copy =
        _projectCopy[ocfStrings(context).localeName.replaceAll('_', '-')];
    String message;
    try {
      await Clipboard.setData(ClipboardData(text: uri.toString()));
      message = copy?.copied ?? 'Link copied.';
    } catch (_) {
      message =
          copy?.copyFailed ??
          'Could not copy the link. The address is shown above.';
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    final translation = _projectCopy[copy.localeName.replaceAll('_', '-')];
    final links = translation == null
        ? _links
        : [
            (
              label: translation.source,
              description: translation.sourceDetails,
              uri: _links[0].uri,
            ),
            (
              label: translation.issues,
              description: translation.issueDetails,
              uri: _links[1].uri,
            ),
            (
              label: copy.settingsCopyDiscord,
              description: translation.discordDetails,
              uri: _discord.uri,
            ),
          ];
    return Scaffold(
      appBar: AppBar(
        title: Text(
          communityOnly
              ? links.last.label
              : (translation == null
                    ? 'Source code and contribute'
                    : copy.settingsCopySource),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            for (final link in communityOnly ? [links.last] : links) ...[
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
                    label: Text(
                      translation == null
                          ? 'Open ${link.label.toLowerCase()}'
                          : '${translation.open} ${link.label}',
                    ),
                    onPressed: () => _launch(context, link.uri),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.copy_outlined),
                    label: Text(
                      translation == null
                          ? 'Copy ${link.label.toLowerCase()} link'
                          : '${translation.copy} ${link.label}',
                    ),
                    onPressed: () => _copy(context, link.uri),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
            if (!communityOnly)
              Text(
                translation?.report ?? 'For a bug report, include the app version, what you expected, and what happened. Leave out private recordings and other personal information.',
              ),
          ],
        ),
      ),
    );
  }
}
