// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'complete_text_preview.dart';
import 'function_text_preview.dart';
import 'l10n/narration_language.dart';
import 'l10n/strings.dart';

const functionTextPreviewEnabled = bool.fromEnvironment(
  'OCF_PROVISIONAL_TEXT_PREVIEW',
);

class FunctionTextPreviewPanel extends StatelessWidget {
  const FunctionTextPreviewPanel({super.key, required this.functionId});

  final String functionId;

  static const _sources = {
    'OCF-BOD-010': {
      'es': (
        name: 'Español',
        asset: 'assets/previews/nutricia-es.json',
        digest:
            '414693964cb132c909d9bf286175a463daa3fb3872caacb3cc48e2d1511dd681',
      ),
      'pt-BR': (
        name: 'Português (Brasil)',
        asset: 'assets/previews/nutricia-pt-BR.json',
        digest:
            'f00b506a86c196651d8859c06dca75a2d17c7197dda970a3ccf003c11074fbd6',
      ),
    },
  };
  static const _commandIds = {
    'OCF-BOD-010': {'OCF-CMD-BOD-010-PRIMARY', 'OCF-CMD-BOD-010-FOOD-LESS'},
  };

  Future<void> _show(BuildContext context, String locale) async {
    final source = _sources[functionId]![locale]!;
    try {
      final bytes = await rootBundle.load(source.asset);
      final preview = FunctionTextPreview.read(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        expectedLocale: locale,
        expectedFunctionId: functionId,
        expectedPayloadSha256: source.digest,
        expectedCommandIds: _commandIds[functionId]!,
      );
      if (!context.mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (context) {
            final s = ocfStrings(context);
            final theme = Theme.of(context).textTheme;
            final language = narrationLanguage(locale);
            return Scaffold(
              appBar: AppBar(title: Text(s.previewTextTitle)),
              body: SafeArea(
                child: SelectionArea(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(s.previewTextNotice),
                      const SizedBox(height: 12),
                      Text.rich(
                        TextSpan(
                          text: '${preview.title} · ${source.name}',
                          locale: language,
                        ),
                        style: theme.titleLarge,
                      ),
                      Text.rich(
                        TextSpan(text: preview.description, locale: language),
                      ),
                      for (final cue in preview.cues) ...[
                        const SizedBox(height: 16),
                        Text.rich(
                          TextSpan(text: cue.display, locale: language),
                          style: theme.titleMedium,
                        ),
                        if (cue.spoken != cue.display)
                          Text.rich(
                            TextSpan(
                              text: '${s.previewTextSpoken}: ',
                              children: [
                                TextSpan(text: cue.spoken, locale: language),
                              ],
                            ),
                          ),
                      ],
                      const SizedBox(height: 16),
                      Text(s.previewTextScript, style: theme.titleLarge),
                      for (final section in preview.sections) ...[
                        const SizedBox(height: 12),
                        Text.rich(
                          TextSpan(text: section.text, locale: language),
                        ),
                        if (section.repetitions > 1)
                          Text('×${section.repetitions}'),
                      ],
                      const SizedBox(height: 16),
                      Text(s.previewTextNoAudio),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      );
    } on FormatException {
      if (context.mounted) _unavailable(context);
    } on FlutterError {
      if (context.mounted) _unavailable(context);
    }
  }

  Future<void> _showFullSpanish(BuildContext context) async {
    try {
      final bytes = await rootBundle.load(nativeScriptPreviewAsset);
      final preview = CompleteTextPreview.read(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        expectedDigest: nativeScriptPreviewDigest,
      );
      if (!context.mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (context) {
            final s = ocfStrings(context);
            return Scaffold(
              appBar: AppBar(title: Text(s.previewFullSpanishTitle)),
              body: SafeArea(
                child: SelectionArea(
                  child: SingleChildScrollView(
                    key: const ValueKey('full-spanish-script-scroll'),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(s.previewFullSpanishNotice),
                        for (final paragraph in preview.paragraphs)
                          Padding(
                            padding: const EdgeInsets.only(top: 16),
                            child: Semantics(
                              container: true,
                              child: Text.rich(
                                TextSpan(
                                  text: paragraph,
                                  locale: narrationLanguage('es'),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );
    } on FormatException {
      if (context.mounted) _unavailable(context);
    } on FlutterError {
      if (context.mounted) _unavailable(context);
    }
  }

  void _unavailable(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ocfStrings(context).previewTextUnavailable)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sources = _sources[functionId];
    if (sources == null) return const SizedBox.shrink();
    final s = ocfStrings(context);
    return ExpansionTile(
      title: Text(s.previewTextTitle),
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(s.previewTextNotice),
        ),
        if (functionId == 'OCF-BOD-010')
          ListTile(
            title: Text(s.previewFullSpanishTitle),
            onTap: () => _showFullSpanish(context),
          ),
        for (final entry in sources.entries)
          ListTile(
            title: Text(entry.value.name),
            onTap: () => _show(context, entry.key),
          ),
      ],
    );
  }
}
