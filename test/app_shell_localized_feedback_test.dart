// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/app_shell_issue.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/app_localizations_en.dart';
import 'package:ocf_preview/l10n/app_localizations_es.dart';
import 'package:ocf_preview/l10n/app_localizations_pt.dart';
import 'package:ocf_preview/l10n/app_shell_issue_strings.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/welcome.dart';

final class _WelcomeFailure implements WelcomeStore {
  bool failed = true;
  bool dismissed = false;

  @override
  Future<bool> isDismissed() async => dismissed;

  @override
  Future<void> dismiss() async {
    if (failed) throw const FileSystemException('unsent internal exception');
    dismissed = true;
  }
}

void main() {
  const path = '/mnt/Drive Example/OCF';
  final spanish = AppLocalizationsEs();
  final portuguese = AppLocalizationsPtBr();
  final english = AppLocalizationsEn();

  test(
    'stable targeted copy is complete and keeps exact path and default text',
    () {
      for (final issue in AppShellIssueKind.values) {
        final feedback = AppShellIssue(issue, path: path);
        expect(appShellFeedback(english, feedback), feedback.english);
        expect(
          appShellFeedback(AppLocalizationsPt(), feedback),
          appShellFeedback(portuguese, feedback),
        );
        for (final copy in [spanish, portuguese]) {
          final translated = appShellFeedback(copy, feedback)!;
          expect(translated, isNot(feedback.english), reason: issue.name);
          if (feedback.english.contains(path)) {
            expect(translated, contains(path), reason: issue.name);
          }
        }
      }
      const existingNotice = 'caller-owned notice';
      expect(appShellFeedback(spanish, existingNotice), existingNotice);
      expect(appShellFeedback(portuguese, null), isNull);
      const busy = AppShellIssue(AppShellIssueKind.storageInUse);
      expect(
        appShellFeedback(english, busy),
        'OCF storage is already open in another window. Use that window or close it first.',
      );
    },
  );

  test(
    'both actual learning operation boundaries report rejected writes only',
    () async {
      for (final (kind, es, pt) in [
        (
          AppShellIssueKind.personalLearnedWriteFailed,
          'No se pudo guardar el progreso de aprendizaje de esta función.',
          'Não foi possível salvar o progresso de aprendizado desta função.',
        ),
        (
          AppShellIssueKind.officialLearnedWriteFailed,
          'No se pudo marcar como aprendida en este dispositivo la grabación completada.',
          'Não foi possível marcar a gravação concluída como aprendida neste dispositivo.',
        ),
      ]) {
        var writes = 0;
        final error = await writeAppShellLearning(() async {
          writes++;
          throw const FileSystemException(
            'synthetic privacy-sensitive file path',
          );
        }, kind);
        expect(writes, 1);
        expect(error?.kind, kind);
        expect(appShellFeedback(spanish, error), es);
        expect(appShellFeedback(portuguese, error), pt);
        expect(await writeAppShellLearning(() async { writes++; }, kind), isNull);
        expect(writes, 2);
      }
    },
  );

  final variants = [
    (
      locale: const Locale('en'),
      strings: english,
      welcome: 'Could not save your choice. Try again.',
      native: 'Native audio is unavailable on this build.',
      inUse: 'OCF storage is already open in another window. Use that window or close it first.',
      invalid: 'raw substrate format issue',
      unavailable:
          'App data folder unavailable: $path. Reconnect its drive and restart OCF.',
    ),
    (
      locale: const Locale('es'),
      strings: spanish,
      welcome: 'No se pudo guardar tu elección. Inténtalo de nuevo.',
      native: 'El audio nativo no está disponible en esta compilación.',
      inUse: 'El almacenamiento de OCF ya está abierto en otra ventana. Usa esa ventana o ciérrala primero.',
      invalid: 'No se pudo abrir el almacenamiento local de audio.',
      unavailable:
          'La carpeta de datos de la app no está disponible: $path. Vuelve a conectar su unidad y reinicia OCF.',
    ),
    (
      locale: const Locale('pt', 'BR'),
      strings: portuguese,
      welcome: 'Não foi possível salvar sua escolha. Tente de novo.',
      native: 'O áudio nativo não está disponível nesta compilação.',
      inUse: 'O armazenamento do OCF já está aberto em outra janela. Use essa janela ou feche-a primeiro.',
      invalid: 'Não foi possível abrir o armazenamento local de áudio.',
      unavailable:
          'A pasta de dados do app não está disponível: $path. Reconecte a unidade e reinicie o OCF.',
    ),
  ];

  Widget app(Locale locale, ListeningPage screen) => MaterialApp(
    locale: locale,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: screen,
  );

  for (final variant in variants) {
    testWidgets(
      '${variant.locale} startup and failed welcome save stay retryable',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(400, 1200));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final welcome = _WelcomeFailure();
        // Leave storage pending in this case so native startup can be seen independently.
        final root = Completer<ManagedLibrary>();
        final page = ListeningPage(
          createEngine: () => throw StateError('unsent audio exception'),
          openLibrary: () => root.future,
          themeMode: ThemeMode.system,
          onThemeChanged: null,
          welcome: welcome,
        );
        await tester.pumpWidget(app(variant.locale, page));
        await tester.pumpAndSettle();
        expect(find.text(variant.native), findsOneWidget);
        await tester.tap(find.text(variant.strings.dismiss));
        await tester.pumpAndSettle();
        expect(find.text(variant.welcome), findsOneWidget);
        expect(find.textContaining('unsent'), findsNothing);
        expect(welcome.dismissed, isFalse);
        welcome.failed = false;
        await tester.tap(find.text(variant.strings.dismiss));
        await tester.pumpAndSettle();
        expect(welcome.dismissed, isTrue);
        expect(find.text(variant.welcome), findsNothing);
      },
    );

    for (final (error, expected) in [
      (const ManagedStorageInUse(), variant.inUse),
      (const FormatException('raw substrate format issue'), variant.invalid),
      (
        AppShellFormatException(
          const AppShellIssue(
            AppShellIssueKind.dataFolderUnavailable,
            path: path,
          ),
        ),
        variant.unavailable,
      ),
    ]) {
      testWidgets('${variant.locale} actual shell storage failure: $expected', (
        tester,
      ) async {
        await tester.binding.setSurfaceSize(const Size(400, 1200));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final welcome = _WelcomeFailure()..dismissed = true;
        final page = ListeningPage(
          createEngine: () => throw StateError('no test sound'),
          openLibrary: () async => throw error,
          themeMode: ThemeMode.system,
          onThemeChanged: null,
          welcome: welcome,
        );
        await tester.pumpWidget(app(variant.locale, page));
        await tester.pumpAndSettle();
        expect(find.text(expected), findsOneWidget);
        if (variant.locale.languageCode != 'en') {
          expect(find.textContaining('raw substrate'), findsNothing);
          // The same stored event re-renders from its stable identifier.
          await tester.pumpWidget(app(const Locale('en'), page));
          await tester.pumpAndSettle();
          expect(find.text(expected), findsNothing);
          final restored = error is ManagedStorageInUse
              ? english.shellStorageInUse
              : error is AppShellFormatException
              ? error.issue.english
              : (error as FormatException).message;
          expect(find.text(restored), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      });
    }
  }
}
