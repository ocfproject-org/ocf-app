// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'complete_text_preview.dart';
import 'function_text_preview.dart';
import 'function_catalog_preview.dart';
import 'l10n/strings.dart';
import 'personal_function_page.dart' show spanishPersonalRecordingPreview;

const functionTextPreviewEnabled = bool.fromEnvironment(
  'OCF_PROVISIONAL_TEXT_PREVIEW',
);

class FunctionTextPreviewPanel extends StatelessWidget {
  const FunctionTextPreviewPanel({
    super.key,
    required this.functionId,
    this.onRecordDraft,
  });

  final String functionId;
  final Future<void> Function(String functionId, String locale)? onRecordDraft;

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
    try {
      final useCatalog =
          (spanishCatalogPreviewEnabled && locale == 'es') ||
          (ptBrCatalogPreviewEnabled && locale == 'pt-BR');
      final portuguese = useCatalog && locale == 'pt-BR';
      final source = _sources[functionId]?[locale];
      final FunctionTextPreview preview;
      var canRecord = false;
      if (useCatalog) {
        final catalog = await FunctionCatalogPreview.load(locale);
        preview = catalog.function(functionId);
        canRecord =
            !kReleaseMode &&
            catalog.canSelfRecord(functionId) &&
            (portuguese
                ? ptBrPersonalRecordingPreview
                : spanishPersonalRecordingPreview);
      } else {
        if (source == null) throw const FormatException('Unknown preview.');
        final bytes = await rootBundle.load(source.asset);
        preview = FunctionTextPreview.read(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
          expectedLocale: locale,
          expectedFunctionId: functionId,
          expectedPayloadSha256: source.digest,
          expectedCommandIds: _commandIds[functionId]!,
        );
      }
      final language = portuguese
          ? 'Português (Brasil)'
          : (useCatalog ? 'Español' : source!.name);
      if (!context.mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (context) {
            final s = ocfStrings(context);
            final theme = Theme.of(context).textTheme;
            return Scaffold(
              appBar: AppBar(title: Text(s.previewTextTitle)),
              body: SafeArea(
                child: SelectionArea(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        portuguese
                            ? 'Apenas texto provisório. A gravação e os comandos oficiais não mudam.'
                            : s.previewTextNotice,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '${preview.title} · $language',
                        style: theme.titleLarge,
                      ),
                      Text(preview.description),
                      if (useCatalog) ...[
                        ..._paragraphs('Usos', preview.uses),
                        ..._paragraphs(
                          portuguese ? 'Quando usar' : 'Cuándo usarla',
                          preview.triggerConditions,
                        ),
                        ..._paragraphs(
                          portuguese
                              ? 'Notas de segurança'
                              : 'Notas de seguridad',
                          preview.safetyNotes,
                        ),
                        ..._paragraphs(
                          portuguese
                              ? 'Funções relacionadas'
                              : 'Funciones relacionadas',
                          [
                            for (final related in preview.relatedFunctions)
                              '${related.id} · ${related.text}',
                          ],
                        ),
                      ],
                      for (final cue in preview.cues) ...[
                        const SizedBox(height: 16),
                        Text(cue.display, style: theme.titleMedium),
                        if (cue.spoken != cue.display)
                          Text('${s.previewTextSpoken}: ${cue.spoken}'),
                        if (useCatalog) ...[
                          Text(cue.label),
                          Text(cue.explanation),
                          Text(cue.usage),
                          for (var i = 0; i < cue.steps.length; i++)
                            Text('${i + 1}. ${cue.steps[i]}'),
                        ],
                      ],
                      const SizedBox(height: 16),
                      Text(s.previewTextScript, style: theme.titleLarge),
                      for (final section in preview.sections) ...[
                        const SizedBox(height: 12),
                        Text(section.text),
                        if (section.repetitions > 1)
                          Text('×${section.repetitions}'),
                      ],
                      const SizedBox(height: 16),
                      Text(
                        portuguese
                            ? 'Não há áudio oficial traduzido.'
                            : s.previewTextNoAudio,
                      ),
                      if (canRecord && onRecordDraft != null)
                        OutlinedButton.icon(
                          onPressed: () => onRecordDraft!(functionId, locale),
                          icon: const Icon(Icons.mic_none),
                          label: Text(
                            portuguese
                                ? 'Gravar minha própria sessão'
                                : 'Grabar mi propia sesión',
                          ),
                        ),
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

  Iterable<Widget> _paragraphs(String title, List<String> text) sync* {
    if (text.isEmpty) return;
    yield const SizedBox(height: 12);
    yield Text(title, style: const TextStyle(fontWeight: FontWeight.bold));
    for (final row in text) {
      yield Text(row);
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
                            child: Text(paragraph),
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
    if (sources == null &&
        !spanishCatalogPreviewEnabled &&
        !ptBrCatalogPreviewEnabled) {
      return const SizedBox.shrink();
    }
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
        if (spanishCatalogPreviewEnabled)
          ListTile(
            title: const Text('Español · borrador'),
            onTap: () => _show(context, 'es'),
          ),
        if (ptBrCatalogPreviewEnabled)
          ListTile(
            title: const Text('Português (Brasil) · rascunho'),
            onTap: () => _show(context, 'pt-BR'),
          ),
        if (sources != null)
          for (final entry in sources.entries)
            if ((!spanishCatalogPreviewEnabled || entry.key != 'es') &&
                (!ptBrCatalogPreviewEnabled || entry.key != 'pt-BR'))
              ListTile(
                title: Text(entry.value.name),
                onTap: () => _show(context, entry.key),
              ),
      ],
    );
  }
}
