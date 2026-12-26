// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show LocaleStringAttribute;

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/personal_draft_catalog.dart';
import 'package:ocf_preview/personal_draft_view.dart';

const _function = 'OCF-FND-004';
const _gated = 'OCF-EXP-007';
const _reference = 'OCF-CMD-FND-001-PRIMARY';
final _revision = 'a' * 40;

class _DraftAssets extends CachingAssetBundle {
  _DraftAssets(this.locale, this.words) {
    final root = {
      'schema': 'ocf-app-personal-script-draft/v1',
      'locale': locale,
      'core_revision': _revision,
      'status': 'provisional',
      'production_authorized': false,
      'official_audio_available': false,
      'functions': [
        {
          'id': _function,
          'title': 'Recurso de teste',
          'status': 'ready-for-text-preview',
          'events': [
            {
              'event': 'opener',
              'section': 'open',
              'key': 'hplus.testing.preview',
              'locale': locale,
              'text': words,
              'revision': sha256.convert(utf8.encode(words)).toString(),
            },
          ],
        },
        {
          'id': _gated,
          'status': 'gated-external-cue',
          'command_id': _reference,
        },
      ],
    };
    bytes = Uint8List.fromList(utf8.encode(jsonEncode(root)));
  }

  final String locale;
  final String words;
  late final Uint8List bytes;
  final keys = <String>[];

  PersonalDraftLoader loader({bool invalid = false}) => PersonalDraftLoader(
    bundle: this,
    receipts: {
      locale: (
        sha256: invalid ? '0' * 64 : sha256.convert(bytes).toString(),
        coreRevision: _revision,
      ),
    },
  );

  @override
  Future<ByteData> load(String key) async {
    keys.add(key);
    expect(key, 'assets/personal/provisional/$locale.json');
    return ByteData.sublistView(bytes);
  }
}

class _ReadFailureLibrary extends ManagedLibrary {
  const _ReadFailureLibrary(super.root);

  @override
  Future<List<LocalAudio>> inspect() async =>
      throw StateError('private diagnostic sentinel');
}

void main() {
  testWidgets(
    'owned provisional headings and states use EN, ES and pt-BR without fallback, recording or writes',
    (tester) async {

      final root = Directory.systemTemp.createTempSync(
        'ocf-preview-translated-',
      );
      addTearDown(() => root.deleteSync(recursive: true));
      await tester.binding.setSurfaceSize(const Size(320, 620));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final fixtures = [
        (
          ui: const Locale('en'),
          contentLocale: 'es',
          title: 'Personal Function script preview',
          readOnly: 'Provisional text only. Recording and playback are not available in this preview.',
          invalid: 'The local script preview could not be verified.',
          unavailable:
              'This function has no script preview in the selected language.',
          notBundled: 'No Personal Function script preview is bundled for this language.',
          readFailed: 'Could not read local scripts or saved takes. No data was changed.',
          gate:
              'This script preview is unavailable. Referenced spoken cue $_reference has not cleared the Core source checks for this language.',
          words: 'Contenido provisional sin audio.',
        ),
        (
          ui: const Locale('es'),
          contentLocale: 'es',
          title: 'Vista previa del guion de la función personal',
          readOnly: 'Solo texto provisional. No se puede grabar ni reproducir audio en esta vista previa.',
          invalid: 'No se pudo verificar la vista previa local del guion.',
          unavailable: 'Esta función no tiene vista previa del guion en el idioma seleccionado.',
          notBundled: 'Este idioma no incluye vistas previas de guiones de funciones personales.',
          readFailed: 'No se pudieron leer los guiones locales o las tomas guardadas. No se modificaron los datos.',
          gate:
              'Esta vista previa del guion no está disponible. La señal hablada $_reference aún no ha pasado las comprobaciones de la fuente de Core para este idioma.',
          words: 'Contenido provisional sin audio.',
        ),
        (
          ui: const Locale('pt', 'BR'),
          contentLocale: 'pt-BR',
          title: 'Prévia do roteiro da função pessoal',
          readOnly: 'Apenas texto provisório. Não é possível gravar nem reproduzir áudio nesta prévia.',
          invalid: 'Não foi possível verificar a prévia local do roteiro.',
          unavailable:
              'Esta função não tem prévia do roteiro no idioma selecionado.',
          notBundled:
              'Este idioma não inclui prévias de roteiros de funções pessoais.',
          readFailed: 'Não foi possível ler os roteiros locais ou as tomadas salvas. Nenhum dado foi alterado.',
          gate:
              'Esta prévia do roteiro não está disponível. O comando falado $_reference ainda não passou pelas verificações da fonte do Core para este idioma.',
          words: 'Conteúdo provisório sem áudio.',
        ),
      ];

      for (final row in fixtures) {
        final assets = _DraftAssets(row.contentLocale, row.words);
        Future<void> show(
          String locale,
          String id,
          PersonalDraftLoader loader, {
          bool readFailure = false,
        }) async {
          await tester.runAsync(() async {
            await tester.pumpWidget(
              MaterialApp(
                locale: row.ui,
                supportedLocales: const [
                  Locale('en'),
                  Locale('es'),
                  Locale('pt', 'BR'),
                ],
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  ...GlobalMaterialLocalizations.delegates,
                ],
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: const TextScaler.linear(2)),
                  child: child!,
                ),
                home: PersonalDraftView(
                  key: ValueKey((locale, id, loader, readFailure)),
                  locale: locale,
                  requestedId: id,
                  loader: loader,
                  library: readFailure
                      ? _ReadFailureLibrary(root)
                      : ManagedLibrary(root),
                ),
              ),
            );
            for (var i = 0; i < 75; i++) {
              await Future<void>.delayed(const Duration(milliseconds: 5));
              await tester.pump();
              if (find.byType(CircularProgressIndicator).evaluate().isEmpty)
                break;
            }
          });
          await tester.pumpAndSettle();
          expect(find.widgetWithText(AppBar, row.title), findsOneWidget);
          expect(find.byType(FilledButton), findsNothing);
          expect(find.byType(OutlinedButton), findsNothing);
        }

        await show(row.contentLocale, _function, assets.loader());
        expect(find.text(row.readOnly), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text(row.words),
          100,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text(row.words), findsOneWidget);
        final label = tester.getSemantics(find.text(row.words)).getSemanticsData().attributedLabel;
        final sourceLocale = row.contentLocale == 'es'
            ? const Locale('es') : const Locale('pt', 'BR');
        expect(label.attributes.whereType<LocaleStringAttribute>().any(
          (attribute) => attribute.locale == sourceLocale &&
            label.string.substring(attribute.range.start, attribute.range.end) == row.words,
        ), isTrue);
        expect(tester.widget<Text>(find.text(row.readOnly)).locale, isNull);
        await show(row.contentLocale, _gated, assets.loader());
        await tester.scrollUntilVisible(
          find.text(row.gate),
          100,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text(row.gate), findsOneWidget);
        expect(find.text(row.words), findsNothing);
        await show(row.contentLocale, 'OCF-FND-099', assets.loader());
        expect(find.text(row.unavailable), findsOneWidget);
        await show(row.contentLocale, _function, assets.loader(invalid: true));
        expect(find.text(row.invalid), findsOneWidget);
        await show(
          row.contentLocale,
          _function,
          assets.loader(),
          readFailure: true,
        );
        expect(find.text(row.readFailed), findsOneWidget);
        expect(
          find.textContaining('private diagnostic sentinel'),
          findsNothing,
        );
        final countBefore = assets.keys.length;
        await show('pt-PT', _function, assets.loader());
        expect(find.text(row.notBundled), findsOneWidget);
        expect(assets.keys.length, countBefore);
        expect(root.listSync(), isEmpty);
      }
    },
  );
}
