// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform, visibleForTesting;

import 'apple_legal_pages.dart';

import 'package:material_ui/material_ui.dart';

import 'l10n/strings.dart';

class PrivacyPolicyPage extends StatefulWidget {
  const PrivacyPolicyPage({
    super.key,
    this.support = false,
    this.platform,
    this.reviewDraft = false,
  });

  final bool support;
  final TargetPlatform? platform;

  /// Only used in source review tests, never passed by the real About page.
  @visibleForTesting
  final bool reviewDraft;

  @override
  State<PrivacyPolicyPage> createState() => _PrivacyPolicyPageState();
}

class _PrivacyPolicyPageState extends State<PrivacyPolicyPage> {
  bool get _apple =>
      usesAppleLegalPages(widget.platform ?? defaultTargetPlatform);
  String? _currentAsset;
  late Future<String> _policy;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_apple && !appleLegalPagesApproved && !widget.reviewDraft) return;
    final locale = ocfStrings(context).localeName;
    final asset = _apple
        ? appleLegalAsset(locale, support: widget.support)
        : switch (locale.replaceAll('_', '-')) {
            'es' => 'assets/legal/android-privacy-es.md',
            'pt-BR' => 'assets/legal/android-privacy-pt-BR.md',
            'fr' => 'assets/legal/android-privacy-fr.md',
            _ => 'assets/legal/android-privacy.md',
          };
    if (_currentAsset != asset) {
      _currentAsset = asset;
      _policy = rootBundle.loadString(asset);
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    final title = _apple
        ? widget.support
              ? appleSupportTitle(copy.localeName)
              : applePrivacyTitle(copy.localeName)
        : copy.settingsCopyAndroidPrivacy;
    if (_apple && !appleLegalPagesApproved && !widget.reviewDraft) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text(appleLegalPending(copy.localeName)),
          ),
        ),
      );
    }
    final showEnglishLabel =
        _currentAsset == 'assets/legal/android-privacy.md' &&
        Localizations.localeOf(context).languageCode != 'en';
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: FutureBuilder<String>(
          future: _policy,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.done &&
                snapshot.hasError) {
              return Center(
                child: TextButton(
                  onPressed: () => setState(
                    () => _policy = rootBundle.loadString(
                      _currentAsset!,
                      cache: false,
                    ),
                  ),
                  child: Text(copy.privacyOpenError),
                ),
              );
            }
            final policy = snapshot.data;
            if (policy == null ||
                snapshot.connectionState != ConnectionState.done) {
              return Center(
                child: CircularProgressIndicator(
                  semanticsLabel: copy.privacyOpening,
                ),
              );
            }
            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    if (showEnglishLabel) Text(copy.privacyEnglishPolicy),
                    if (_apple && !appleLegalPagesApproved)
                      Text(appleLegalPending(copy.localeName)),
                    for (final block in policy.trim().split('\n\n'))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: _block(context, block),
                      ),
                    if (!_apple || appleLegalPagesApproved)
                      Text(
                        copy.privacyWebsite(
                          _apple
                              ? appleLegalUrl(
                                  copy.localeName,
                                  support: widget.support,
                                )
                              : 'https://ocfproject.org/privacy/',
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _block(BuildContext context, String block) {
    if (block.startsWith('# ')) {
      return Semantics(
        header: true,
        child: Text(
          block.substring(2),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
      );
    }
    if (block.startsWith('## ')) {
      return Semantics(
        header: true,
        child: Text(
          block.substring(3),
          style: Theme.of(context).textTheme.titleMedium,
        ),
      );
    }
    final text = block
        .replaceAll('\n', ' ')
        .replaceAllMapped(
          RegExp(r'\[([^\]]+)\]\(mailto:[^)]+\)'),
          (match) => match.group(1)!,
        );
    return SelectableText(text);
  }
}
