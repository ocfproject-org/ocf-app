// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'l10n/strings.dart';

bool usesAppleLegalPages(TargetPlatform platform) =>
    platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;

// Only these documents have an adopted, publicly verified translation.
// The app's separate provisional Chinese reading/UI locale does not imply
// that a Chinese legal translation has been adopted.
String appleLegalLocale(String locale) => switch (locale.replaceAll('_', '-')) {
  'es' => 'es',
  'pt-BR' => 'pt-BR',
  'fr' => 'fr',
  _ => 'en',
};

bool _chineseUi(String locale) =>
    locale.replaceAll('_', '-').split('-').first == 'zh';

String applePrivacyTitle(String locale) => _chineseUi(locale)
    ? 'Apple 应用隐私政策'
    : switch (appleLegalLocale(locale)) {
        'es' => 'Política de privacidad de la app para Apple',
        'pt-BR' => 'Política de privacidade do app para Apple',
        'fr' => 'Politique de confidentialité de l’app Apple',
        _ => 'Apple app privacy policy',
      };

String appleSupportTitle(String locale) => _chineseUi(locale)
    ? 'Apple 应用支持'
    : switch (appleLegalLocale(locale)) {
        'es' => 'Ayuda de la app para Apple',
        'pt-BR' => 'Suporte do app para Apple',
        'fr' => 'Assistance de l’app Apple',
        _ => 'Apple app support',
      };

String? appleLegalFallbackNotice(String locale) =>
    _chineseUi(locale) ? '此文档提供经批准的英语版本；简体中文版本尚未发布。' : null;

// These are interface messages only, not translations of the legal documents.
String _supportLoading(String locale) => _chineseUi(locale)
    ? '正在打开 Apple 支持信息'
    : switch (appleLegalLocale(locale)) {
        'es' => 'Abriendo la información de ayuda de Apple',
        'pt-BR' => 'Abrindo as informações de suporte para Apple',
        'fr' => 'Ouverture des informations d’assistance Apple',
        _ => 'Opening Apple support information',
      };

String _supportOpenError(String locale) => _chineseUi(locale)
    ? '无法打开支持信息。请重试'
    : switch (appleLegalLocale(locale)) {
        'es' => 'No se pudo abrir la información de ayuda. Inténtalo de nuevo',
        'pt-BR' =>
          'Não foi possível abrir as informações de suporte. Tente novamente',
        'fr' => 'Impossible d’ouvrir les informations d’assistance. Réessayez',
        _ => 'Could not open the support information. Try again',
      };

String appleLegalAsset(String locale, {required bool support}) {
  final language = appleLegalLocale(locale);
  final suffix = language == 'en' ? '' : '-$language';
  final kind = support ? 'support' : 'privacy';
  return 'assets/legal/apple-$kind$suffix.md';
}

Uri appleLegalUri(String locale, {required bool support}) {
  final language = appleLegalLocale(locale);
  final prefix = language == 'en' ? '' : '${language.toLowerCase()}/';
  final kind = support ? 'support' : 'privacy';
  return Uri.https('ocfproject.org', '/${prefix}apple-$kind/');
}

Future<bool> _openInBrowser(Uri url) =>
    launchUrl(url, mode: LaunchMode.externalApplication);

/// Offline projection of the exact adopted public Apple documents.
/// The published scope remains prospective, and no Apple Store availability
/// or covered signed build is implied. No network request occurs on entry.
class AppleLegalPage extends StatefulWidget {
  const AppleLegalPage({
    super.key,
    this.support = false,
    this.open = _openInBrowser,
  });

  final bool support;
  final Future<bool> Function(Uri) open;

  @override
  State<AppleLegalPage> createState() => _AppleLegalPageState();
}

class _AppleLegalPageState extends State<AppleLegalPage> {
  String? _asset;
  late Future<String> _document;

  void _load() {
    final next = appleLegalAsset(
      ocfStrings(context).localeName,
      support: widget.support,
    );
    if (next != _asset) {
      _asset = next;
      _document = rootBundle.loadString(next);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  @override
  void didUpdateWidget(AppleLegalPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.support != widget.support) _load();
  }

  Future<void> _launch(Uri url) async {
    final copy = ocfStrings(context);
    try {
      if (await widget.open(url)) return;
    } catch (_) {
      // The exact selectable URL and Copy action remain available.
    }
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(copy.projectLinksBrowserFailed)));
    }
  }

  Future<void> _copy(Uri url) async {
    final copy = ocfStrings(context);
    String message;
    try {
      await Clipboard.setData(ClipboardData(text: url.toString()));
      message = copy.projectLinksCopied;
    } catch (_) {
      message = copy.projectLinksCopyFailed;
    }
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    final locale = copy.localeName;
    final title = widget.support
        ? appleSupportTitle(locale)
        : applePrivacyTitle(locale);
    final fallback = appleLegalFallbackNotice(locale);
    final url = appleLegalUri(locale, support: widget.support);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (fallback != null) Text(fallback),
                const SizedBox(height: 8),
                SelectableText(copy.privacyWebsite(url.toString())),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton.icon(
                      icon: const Icon(Icons.open_in_new),
                      label: Text(copy.projectLinksOpen(title)),
                      onPressed: () => _launch(url),
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.copy_outlined),
                      label: Text(copy.projectLinksCopy(title)),
                      onPressed: () => _copy(url),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                FutureBuilder<String>(
                  future: _document,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.done &&
                        snapshot.hasError) {
                      return TextButton(
                        onPressed: () => setState(
                          () => _document = rootBundle.loadString(
                            _asset!,
                            cache: false,
                          ),
                        ),
                        child: Text(
                          widget.support
                              ? _supportOpenError(locale)
                              : copy.privacyOpenError,
                        ),
                      );
                    }
                    final text = snapshot.data;
                    if (snapshot.connectionState != ConnectionState.done ||
                        text == null) {
                      return Center(
                        child: CircularProgressIndicator(
                          semanticsLabel: widget.support
                              ? _supportLoading(locale)
                              : copy.privacyOpening,
                        ),
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final block in text.trim().split('\n\n'))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: _block(context, block),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _block(BuildContext context, String block) {
    final heading = block.startsWith('# ');
    final plainHeading = RegExp(r'^\*\*([^*]+)\*\*$').firstMatch(block);
    if (heading || plainHeading != null) {
      return Semantics(
        header: true,
        child: Text(
          heading ? block.substring(2) : plainHeading!.group(1)!,
          style: heading
              ? Theme.of(context).textTheme.headlineSmall
              : Theme.of(context).textTheme.titleMedium,
        ),
      );
    }
    // Present the actual approved words and link destinations offline, without
    // rewording them or making requests to arbitrary services on page load.
    final text = block
        .replaceAllMapped(RegExp(r'\[([^\]]+)\]\(([^)]+)\)'), (match) {
          final label = match.group(1)!;
          final url = match.group(2)!;
          return url == 'mailto:$label' ? label : '$label ($url)';
        })
        .replaceAll('**', '')
        .replaceAll('\n- ', '\n• ')
        .replaceAll(RegExp(r'\n(?!• )\s*'), ' ');
    return SelectableText(text);
  }
}
