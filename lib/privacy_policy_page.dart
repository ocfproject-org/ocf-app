// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class PrivacyPolicyPage extends StatefulWidget {
  const PrivacyPolicyPage({super.key});

  @override
  State<PrivacyPolicyPage> createState() => _PrivacyPolicyPageState();
}

class _PrivacyPolicyPageState extends State<PrivacyPolicyPage> {
  static const _asset = 'assets/legal/android-privacy.md';
  late Future<String> _policy = rootBundle.loadString(_asset);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Android app privacy policy')),
    body: SafeArea(
      child: FutureBuilder<String>(
        future: _policy,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(
                  () => _policy = rootBundle.loadString(_asset, cache: false),
                ),
                child: const Text('Could not open the policy. Try again'),
              ),
            );
          }
          final policy = snapshot.data;
          if (policy == null) {
            return const Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Opening privacy policy',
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
                  for (final block in policy.trim().split('\n\n'))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: _block(context, block),
                    ),
                  const Text('Website: https://ocfproject.org/privacy/'),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );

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
