// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'tv_presentation.dart';

import 'l10n/strings.dart';

class PrivacyPolicyPage extends StatefulWidget {
  const PrivacyPolicyPage({super.key});

  @override
  State<PrivacyPolicyPage> createState() => _PrivacyPolicyPageState();
}

class _PrivacyPolicyPageState extends State<PrivacyPolicyPage> {
  String? _currentAsset;
  late Future<String> _policy;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final asset = switch (ocfStrings(context).localeName.replaceAll('_', '-')) {
      'es' => 'assets/legal/android-privacy-es.md',
      'pt-BR' => 'assets/legal/android-privacy-pt-BR.md',
      'fr' => 'assets/legal/android-privacy-fr.md',
      'zh-Hans' => 'assets/legal/android-privacy-zh-Hans.md',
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
    final showEnglishLabel =
        _currentAsset == 'assets/legal/android-privacy.md' &&
        Localizations.localeOf(context).languageCode != 'en';
    return Scaffold(
      appBar: AppBar(title: Text(copy.settingsCopyAndroidPrivacy)),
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
                child: TelevisionReaderScroll(
                  label: copy.settingsCopyAndroidPrivacy, compactFocusCue: true,
                  child: ListView(
                  primary: MediaQuery.navigationModeOf(context) == NavigationMode.directional ? true : null,
                  padding: const EdgeInsets.all(20),
                  children: [
                    if (showEnglishLabel) Text(copy.privacyEnglishPolicy),
                    for (final block in policy.trim().split('\n\n'))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: _block(context, block),
                      ),
                    Text(
                      copy.privacyWebsite('https://ocfproject.org/privacy/'),
                    ),
                  ],
                ),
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
    return televisionReadingText(context, SelectableText(text));
  }
}
