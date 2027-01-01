// SPDX-License-Identifier: Apache-2.0
// Only an admitted complete text projection is passed to this reader.
import 'package:material_ui/material_ui.dart';

import 'l10n/narration_language.dart';
import 'personal_draft_catalog.dart';
import 'translation_report.dart';
import 'tv_presentation.dart';

class RegularFunctionTranscriptPage extends StatefulWidget {
  const RegularFunctionTranscriptPage({
    super.key,
    required this.id,
    required this.title,
    required this.locale,
    required this.loader,
  });

  final String id, title, locale;
  final PersonalDraftLoader loader;

  @override
  State<RegularFunctionTranscriptPage> createState() => _RegularFunctionTranscriptPageState();
}

class _RegularFunctionTranscriptPageState extends State<RegularFunctionTranscriptPage> {
  late Future<String> _transcript;

  @override
  void initState() {
    super.initState();
    _transcript = _read();
  }

  Future<String> _read() async {
    final draft = await widget.loader.load(widget.locale);
    if (draft.locale != widget.locale) {
      throw const PersonalDraftUnavailable(PersonalDraftFailure.invalid);
    }
    return draft.require(widget.id).events.map((event) => event.prompt.text).join('\n\n');
  }

  @override
  Widget build(BuildContext context) {
    final spanish = widget.locale == 'es';
    final french = widget.locale == 'fr';
    final chinese = widget.locale == 'zh-Hans';
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: TelevisionReaderScroll(
        label: widget.title, compactFocusCue: true,
        child: FutureBuilder<String>(
        future: _transcript,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ListView(
              primary: MediaQuery.navigationModeOf(context) == NavigationMode.directional ? true : null,
              padding: const EdgeInsets.all(24),
              children: [
                Text(chinese ? "无法打开本地化引导脚本。" : spanish ? 'No se pudo abrir el guion localizado.' : french ? 'Impossible d’ouvrir le texte guidé localisé.' : 'Não foi possível abrir o roteiro localizado.'),
                TextButton(
                  onPressed: () => setState(() => _transcript = _read()),
                  child: Text(chinese ? "重试" : spanish ? 'Volver a intentar' : french ? 'Réessayer' : 'Tentar novamente'),
                ),
              ],
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView(
            primary: MediaQuery.navigationModeOf(context) == NavigationMode.directional ? true : null,
            padding: const EdgeInsets.all(24),
            children: [
              Text(chinese ? "暂定翻译的完整引导脚本，不含时间标记。官方录音及其对应版本的文字稿仍为英语。" : spanish
                  ? 'Guion completo provisional, sin marcas de tiempo. La grabación oficial y su transcripción de edición siguen en inglés.'
                  : french ? 'Texte guidé complet provisoire, sans repères temporels. L’enregistrement officiel et sa transcription d’édition restent en anglais.' : 'Roteiro completo provisório, sem marcações de tempo. A gravação oficial e a transcrição da edição continuam em inglês.'),
              TranslationReportEntry(
                scope: TranslationReviewScope.forView(
                  locale: widget.locale,
                  resolvedLocale: widget.locale,
                  provisional: true,
                  contextId: widget.id,
                  surface: TranslationSurface.readingScript,
                ),
                showLabel: false,
              ),
              const SizedBox(height: 16),
              Semantics(
                localeForSubtree: narrationLanguage(widget.locale),
                child: televisionReadingText(context, SelectableText(snapshot.requireData)),
              ),
            ],
          );
        },
      ),
      ),
    );
  }
}
