// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'about.dart';
import 'l10n/app_localizations.dart';
import 'l10n/strings.dart';

// Public contacts also listed by the app's privacy policy and project links.
const translationSupportEmail = 'ocf-app@ocfproject.org';
final translationCommunityDiscord = Uri.https('discord.gg', '/kxW8bKbqr');

typedef LaunchTranslationDestination = Future<bool> Function(Uri);
typedef CopyTranslationTemplate = Future<void> Function(String);

Future<bool> _launch(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);
Future<void> _copy(String text) => Clipboard.setData(ClipboardData(text: text));

/// Fixed public surface IDs distinguish different text for the same function.
enum TranslationSurface {
  guide('function-guide'),
  guideIndex('function-guide-index'),
  readingScript('reading-script'),
  preparationScript('preparation-script'),
  help('app-language-help'),
  helpDirectory('listening-help');

  const TranslationSurface(this.id);
  final String id;
}

/// Construct only when the exact viewed content resolved to a provisional pack.
class TranslationReviewScope {
  const TranslationReviewScope._(this.locale, this.contextId, this.surface);
  final String locale;
  final String contextId;
  final TranslationSurface surface;
  static final _functionId = RegExp(r'^OCF-[A-Z]{3}-[0-9]{3}$');
  static final _appVersion = RegExp(
    r'^[0-9]+\.[0-9]+\.[0-9]+(?:[+.-][A-Za-z0-9.+-]+)?$',
  );

  static TranslationReviewScope? forView({
    required String locale,
    required String? resolvedLocale,
    required bool provisional,
    required String contextId,
    required TranslationSurface surface,
  }) {
    if (!provisional ||
        locale != resolvedLocale ||
        (locale != 'es' && locale != 'pt-BR' && locale != 'fr' && locale != 'zh-Hans')) {
      return null;
    }
    final valid = switch (surface) {
      TranslationSurface.guide || TranslationSurface.readingScript =>
        _functionId.hasMatch(contextId),
      TranslationSurface.preparationScript => contextId == 'preparation-learning',
      TranslationSurface.help => contextId == 'app-language',
      TranslationSurface.guideIndex => contextId == 'function-guide-index',
      TranslationSurface.helpDirectory => contextId == 'listening-help',
    };
    if (!valid) return null;
    return TranslationReviewScope._(locale, contextId, surface);
  }

  String template(AppLocalizations copy, String? appVersion) {
    final version =
        appVersion != null &&
            appVersion.length <= 64 &&
            _appVersion.hasMatch(appVersion)
        ? appVersion
        : copy.translationReportUnknown;
    return '${copy.translationReportLanguage}: $locale\n'
        '${copy.translationReportReference}: $contextId\n'
        '${copy.translationReportSurface}: ${surface.id}\n'
        '${copy.translationReportVersion}: $version\n\n'
        '${copy.translationReportCorrection}:\n';
  }

  Uri emailDraft(AppLocalizations copy, String template) => Uri(
    scheme: 'mailto',
    path: translationSupportEmail,
    query:
        'subject=${Uri.encodeComponent('OCF · ${copy.translationReportReport}')}'
        '&body=${Uri.encodeComponent(template)}',
  );
}

class TranslationReportEntry extends StatelessWidget {
  const TranslationReportEntry({
    super.key,
    required this.scope,
    this.showLabel = true,
    this.loadBuild = AppBuildInfo.load,
    this.launch = _launch,
    this.copy = _copy,
  });

  final TranslationReviewScope? scope;
  final bool showLabel;
  final Future<AppBuildInfo> Function() loadBuild;
  final LaunchTranslationDestination launch;
  final CopyTranslationTemplate copy;

  @override
  Widget build(BuildContext context) {
    final value = scope;
    if (value == null ||
        value.locale != Localizations.localeOf(context).toLanguageTag()) {
      return const SizedBox.shrink();
    }
    final copy = ocfStrings(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showLabel)
          Text(
            copy.translationReportLabel,
            style: Theme.of(context).textTheme.labelMedium,
          ),
        TextButton.icon(
          icon: const Icon(Icons.translate),
          label: Text(copy.translationReportReport),
          onPressed: () => Navigator.push<void>(
            context,
            MaterialPageRoute(
              builder: (_) => _TranslationReportPage(
                scope: value,
                loadBuild: loadBuild,
                launch: launch,
                copy: this.copy,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TranslationReportPage extends StatefulWidget {
  const _TranslationReportPage({
    required this.scope,
    required this.loadBuild,
    required this.launch,
    required this.copy,
  });
  final TranslationReviewScope scope;
  final Future<AppBuildInfo> Function() loadBuild;
  final LaunchTranslationDestination launch;
  final CopyTranslationTemplate copy;

  @override
  State<_TranslationReportPage> createState() => _TranslationReportPageState();
}

class _TranslationReportPageState extends State<_TranslationReportPage> {
  late final Future<AppBuildInfo> _build = Future.sync(widget.loadBuild);
  String? _feedback;

  Future<void> _launchChecked(Uri uri, String failure) async {
    try {
      if (await widget.launch(uri)) return;
    } catch (_) {
      // Mail application or browser may not be installed.
    }
    if (mounted) setState(() => _feedback = failure);
  }

  Future<void> _copyTemplate(String text) async {
    final copy = ocfStrings(context);
    var message = copy.translationReportCopied;
    try {
      await widget.copy(text);
    } catch (_) {
      message = copy.translationReportCopyFailure;
    }
    if (mounted) setState(() => _feedback = message);
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    return Scaffold(
      appBar: AppBar(title: Text(copy.translationReportReport)),
      body: SafeArea(
        child: FutureBuilder<AppBuildInfo>(
          future: _build,
          builder: (context, snapshot) {
            final template = widget.scope.template(copy, snapshot.data?.version);
            final ready = snapshot.connectionState == ConnectionState.done;
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(copy.translationReportPrivacy),
                const SizedBox(height: 16),
                const SelectableText(translationSupportEmail),
                const SizedBox(height: 8),
                SelectableText(template),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonal(
                      onPressed: ready
                          ? () => _launchChecked(
                              widget.scope.emailDraft(copy, template),
                              copy.translationReportEmailFailure,
                            )
                          : null,
                      child: Text(copy.translationReportDraftButton),
                    ),
                    OutlinedButton(
                      onPressed: ready ? () => _copyTemplate(template) : null,
                      child: Text(copy.translationReportCopyButton),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SelectableText(translationCommunityDiscord.toString()),
                TextButton(
                  onPressed: () => _launchChecked(
                    translationCommunityDiscord,
                    copy.translationReportDiscordFailure,
                  ),
                  child: Text(copy.translationReportDiscordButton),
                ),
                if (_feedback case final text?)
                  Semantics(liveRegion: true, child: Text(text)),
              ],
            );
          },
        ),
      ),
    );
  }
}
