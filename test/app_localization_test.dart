// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/adaptive_shell.dart';
import 'package:ocf_preview/appearance.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/language_store.dart';
import 'package:ocf_preview/l10n/strings.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/native_backup_files.dart';
import 'package:ocf_preview/welcome.dart';

class _Appearance implements AppearanceStore {
  @override
  Future<ThemeMode> load() async => ThemeMode.system;
  @override
  Future<void> save(ThemeMode mode) async {}
}

class _Welcome implements WelcomeStore {
  @override
  Future<bool> isDismissed() async => true;
  @override
  Future<void> dismiss() async {}
}

class _Language implements LanguageStore {
  _Language(this.stored);
  OcfLanguage stored;
  @override
  Future<OcfLanguage> load() async => stored;
  @override
  Future<void> save(OcfLanguage choice) async => stored = choice;
}

class _DelayedLanguage extends _Language {
  _DelayedLanguage(super.stored);
  final read = Completer<OcfLanguage>();
  int writes = 0;

  @override
  Future<OcfLanguage> load() => read.future;
  @override
  Future<void> save(OcfLanguage choice) async {
    writes++;
    await super.save(choice);
  }
}

void main() {
  test('Spanish and Brazilian Portuguese cover every English UI key', () async {
    Map<String, dynamic> resource(String locale) =>
        jsonDecode(File('lib/l10n/app_$locale.arb').readAsStringSync())
            as Map<String, dynamic>;
    Set<String> keys(Map<String, dynamic> values) =>
        values.keys.where((key) => !key.startsWith('@')).toSet();
    final english = keys(resource('en'));
    expect(keys(resource('es')), containsAll(english));
    expect(
      keys({...resource('pt'), ...resource('pt_BR')}),
      containsAll(english),
    );
    final en = await AppLocalizations.delegate.load(const Locale('en'));
    final es = await AppLocalizations.delegate.load(const Locale('es'));
    final pt = await AppLocalizations.delegate.load(const Locale('pt', 'BR'));
    expect(
      es.helpPreviewUpdatesScreenshot,
      resource('es')['helpPreviewUpdatesScreenshot'],
    );
    expect(
      pt.helpPreviewUpdatesScreenshot,
      resource('pt')['helpPreviewUpdatesScreenshot'],
    );
    expect(
      es.helpPreviewUpdatesScreenshot,
      isNot(en.helpPreviewUpdatesScreenshot),
    );
    expect(
      pt.helpPreviewUpdatesScreenshot,
      isNot(en.helpPreviewUpdatesScreenshot),
    );
  });

  test(
    'Spanish draft delegate preserves placeholders and block plurals',
    () async {
      final es = await AppLocalizations.delegate.load(const Locale('es'));
      expect(
        es.acceptedTakePrompt('Preparación', 'es'),
        'Indicación: Preparación · es',
      );
      expect(
        es.savedBedSwapCount(0),
        'No hay bloques que se puedan cambiar juntos.',
      );
      expect(es.savedBedSwapCount(1), 'Cambiará 1 bloque');
      expect(es.savedBedSwapCount(3), 'Cambiarán 3 bloques');
      expect(es.savedBedSwapBlock(2, 'Pausa'), 'Bloque 2: Pausa');
    },
  );

  test(
    'Brazilian Portuguese draft delegate preserves placeholders and plurals',
    () async {
      final pt = await AppLocalizations.delegate.load(const Locale('pt', 'BR'));
      expect(
        pt.acceptedTakePrompt('Preparação', 'pt-BR'),
        'Trecho: Preparação · pt-BR',
      );
      expect(
        pt.savedBedSwapCount(0),
        'Nenhum bloco pode ser alterado em conjunto.',
      );
      expect(pt.savedBedSwapCount(1), '1 bloco será alterado');
      expect(pt.savedBedSwapCount(3), '3 blocos serão alterados');
      expect(pt.savedBedSwapBlock(2, 'Pausa'), 'Bloco 2: Pausa');
    },
  );

  test('regional approval does not spill into another region', () {
    const baseline = [Locale('en')];
    const futureApproved = [Locale('en'), Locale('es'), Locale('pt', 'BR')];
    expect(OcfLanguage.resolveLocale(null, baseline), const Locale('en'));
    expect(
      OcfLanguage.resolveLocale([const Locale('pt', 'BR')], baseline),
      const Locale('en'),
    );
    expect(
      OcfLanguage.resolveLocale([const Locale('pt', 'PT')], futureApproved),
      const Locale('en'),
    );
    expect(
      OcfLanguage.resolveLocale([const Locale('pt')], futureApproved),
      const Locale('en'),
    );
    expect(
      OcfLanguage.resolveLocale([const Locale('pt', 'BR')], futureApproved),
      const Locale('pt', 'BR'),
    );
    expect(
      OcfLanguage.resolveLocale([
        const Locale('pt', 'PT'),
        const Locale('es', 'MX'),
      ], futureApproved),
      const Locale('es'),
    );
  });

  test('Simplified device inference is explicit, receipt-scoped and ordered', () {
    const hans = Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans');
    const admitted = [Locale('en'), Locale('es'), Locale('pt','BR'), Locale('fr'), hans];
    const baseline = [Locale('en')];
    for (final request in const [
      hans,
      Locale('zh','CN'),
      Locale('zh','SG'),
      Locale.fromSubtags(languageCode:'zh',scriptCode:'Hans',countryCode:'CN'),
    ]) {
      expect(OcfLanguage.resolveLocale([request], admitted), hans);
      expect(OcfLanguage.resolveLocale([request], baseline), const Locale('en'));
      expect(OcfLanguage.resolveLocale([request,const Locale('fr','CA')],baseline),const Locale('en'));
    }
    for (final request in const [
      Locale('zh'), Locale('zh','TW'), Locale('zh','HK'), Locale('zh','MO'),
      Locale.fromSubtags(languageCode:'zh',scriptCode:'Hant'),
      Locale.fromSubtags(languageCode:'zh',scriptCode:'Hant',countryCode:'CN'),
    ]) {
      expect(OcfLanguage.resolveLocale([request], admitted),const Locale('en'));
      expect(OcfLanguage.resolveLocale([request,const Locale('es','MX')],admitted),const Locale('es'));
      expect(OcfLanguage.resolveLocale([request,const Locale('pt','BR')],admitted),const Locale('pt','BR'));
      expect(OcfLanguage.resolveLocale([request,const Locale('fr','CA')],admitted),const Locale('fr'));
    }
    expect(OcfLanguage.resolveLocale([const Locale('es','MX'),const Locale('zh','CN')],admitted),const Locale('es'));
    expect(OcfLanguage.resolveLocale([const Locale('zh','CN'),const Locale('es','MX')],admitted),hans);
    expect(OcfLanguage.resolveLocale([const Locale('zh')],const [Locale('en'),Locale('zh'),hans]),const Locale('en'));
  });

  test('language preference is local, atomic, and drafts cannot resolve as approved', () async {
    final root = Directory.systemTemp.createTempSync('ocf-l10n-');
    addTearDown(() => root.deleteSync(recursive: true));
    final store = LocalLanguageStore(root: root);
    expect(await store.load(), OcfLanguage.device);
    await store.save(OcfLanguage.english);
    expect(await LocalLanguageStore(root: root).load(), OcfLanguage.english);
    await store.save(OcfLanguage.spanish);
    expect((await store.load()).approvedOrDevice, OcfLanguage.device);
    expect(
      OcfLanguage.brazilianPortuguese.approvedOrDevice,
      OcfLanguage.device,
    );
    await store.save(OcfLanguage.simplifiedChinese);
    expect(await LocalLanguageStore(root:root).load(),OcfLanguage.simplifiedChinese);
    expect(OcfLanguage.simplifiedChinese.approvedOrDevice,OcfLanguage.device);
    expect(OcfLanguage.supportedLocales, [const Locale('en')]);
    expect(root.listSync().length, 1);
  });

  testWidgets(
    'production stays in English on Spanish and Portuguese devices even with draft preference',
    (tester) async {
      final dispatcher = tester.binding.platformDispatcher;
      dispatcher.localesTestValue = const [Locale('es', 'MX')];
      addTearDown(dispatcher.clearLocalesTestValue);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(403, 897);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final language = _Language(OcfLanguage.brazilianPortuguese);
      await tester.pumpWidget(
        OcfPreview(
          appearance: _Appearance(),
          language: language,
          welcome: _Welcome(),
          createEngine: () =>
              throw StateError('No engine needed for locale validation'),
        ),
      );
      await tester.pumpAndSettle();
      final listen = find.text('Browse official recordings');
      expect(listen, findsOneWidget);
      expect(
        Localizations.localeOf(tester.element(listen)),
        const Locale('en'),
      );
      expect(find.text('Explorar grabaciones oficiales'), findsNothing);
      expect(find.text('Explorar gravações oficiais'), findsNothing);
      dispatcher.localesTestValue = const [Locale('pt', 'BR')];
      await tester.pumpAndSettle();
      expect(
        Localizations.localeOf(tester.element(listen)),
        const Locale('en'),
      );
      dispatcher.localesTestValue = const [Locale('pt', 'PT')];
      await tester.pumpAndSettle();
      expect(
        Localizations.localeOf(tester.element(listen)),
        const Locale('en'),
      );
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();
      expect(find.text('Build a Personal Function'), findsOneWidget);
      expect(find.textContaining('Nutricia'), findsNothing);
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      final selector = find.byType(DropdownButton<OcfLanguage>);
      expect(selector, findsOneWidget);
      expect(find.text('App language'), findsOneWidget);
      final dropdown = tester.widget<DropdownButton<OcfLanguage>>(selector);
      expect(dropdown.value, OcfLanguage.device);
      expect(dropdown.items!.map((item) => item.value), [
        OcfLanguage.device,
        OcfLanguage.english,
      ]);
      await tester.ensureVisible(selector);
      await tester.tap(selector);
      await tester.pumpAndSettle();
      await tester.tap(find.text('English').last);
      await tester.pumpAndSettle();
      expect(language.stored, OcfLanguage.english);
      expect(
        tester.widget<DropdownButton<OcfLanguage>>(selector).value,
        OcfLanguage.english,
      );
      expect(find.text('Appearance'), findsOneWidget);
    },
  );

  testWidgets('private app Settings follow device and retain explicit override', (
    tester,
  ) async {
    final dispatcher = tester.binding.platformDispatcher;
    dispatcher.localesTestValue = const [Locale('es', 'MX')];
    addTearDown(dispatcher.clearLocalesTestValue);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(403, 897);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final language = _Language(OcfLanguage.device);

    Future<void> openApp() async {
      await tester.pumpWidget(
        OcfPreview(
          appearance: _Appearance(),
          language: language,
          languageChoices: OcfLanguage.values,
          welcome: _Welcome(),
          createEngine: () => throw StateError('No engine needed'),
        ),
      );
      await tester.pumpAndSettle();
    }

    final selector = find.byType(DropdownButton<OcfLanguage>);
    Future<void> choose(String text, OcfLanguage choice) async {
      await Scrollable.ensureVisible(tester.element(selector), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(selector);
      await tester.pumpAndSettle();
      await tester.tap(find.text(text).last);
      await tester.pumpAndSettle();
      expect(language.stored, choice);
      expect(tester.widget<DropdownButton<OcfLanguage>>(selector).value, choice);
    }

    await openApp();
    expect(find.text('Explorar grabaciones oficiales'), findsOneWidget);
    await tester.tap(find.text('Ajustes'));
    await tester.pumpAndSettle();
    await choose('Português (Brasil)', OcfLanguage.brazilianPortuguese);
    expect(find.text('Configurações'), findsOneWidget);
    await choose('English', OcfLanguage.english);
    expect(find.text('App language'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await openApp();
    expect(find.text('Browse official recordings'), findsOneWidget);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    final deviceLabel = (await AppLocalizations.delegate.load(const Locale('en'))).systemLanguage;
    await choose(deviceLabel, OcfLanguage.device);
    expect(find.text('Ajustes'), findsOneWidget);
    dispatcher.localesTestValue = const [Locale('pt', 'PT')];
    await tester.pumpAndSettle();
    expect(find.text('App language'), findsOneWidget);
  });

  testWidgets('Settings safely follows Chinese region and retains explicit Hans choice', (tester) async {
    final dispatcher = tester.binding.platformDispatcher;
    const hans = Locale.fromSubtags(languageCode:'zh',scriptCode:'Hans');
    dispatcher.localesTestValue = const [Locale('zh','CN')];
    addTearDown(dispatcher.clearLocalesTestValue);
    tester.view.devicePixelRatio=1;
    tester.view.physicalSize=const Size(403,897);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final language=_Language(OcfLanguage.device);
    Future<void> openApp() async {
      await tester.pumpWidget(OcfPreview(
        appearance:_Appearance(),language:language,languageChoices:OcfLanguage.values,
        welcome:_Welcome(),createEngine:()=>throw StateError('No engine needed'),
      ));
      await tester.pumpAndSettle();
    }
    final zh=lookupAppLocalizations(hans);
    await openApp();
    expect(find.text(zh.browseOfficial),findsOneWidget);
    dispatcher.localesTestValue=const [Locale('zh','SG')];
    await tester.pumpAndSettle();
    expect(find.text(zh.browseOfficial),findsOneWidget);
    dispatcher.localesTestValue=const [Locale('zh','TW'),Locale('es','MX')];
    await tester.pumpAndSettle();
    final es=lookupAppLocalizations(const Locale('es'));
    expect(find.text(es.browseOfficial),findsOneWidget);
    await tester.tap(find.text(es.tabSettings));
    await tester.pumpAndSettle();
    final selector=find.byType(DropdownButton<OcfLanguage>);
    await Scrollable.ensureVisible(tester.element(selector),alignment:0.5);
    await tester.pumpAndSettle();
    await tester.tap(selector);
    await tester.pumpAndSettle();
    // Unmarked trial uses the exact Chinese label from the current selector.
    await tester.tap(find.text('简体中文（暂定）').last);
    await tester.pumpAndSettle();
    expect(language.stored,OcfLanguage.simplifiedChinese);
    expect(find.text(zh.languageLabel),findsOneWidget);
    dispatcher.localesTestValue=const [Locale('fr','CA')];
    await tester.pumpAndSettle();
    expect(find.text(zh.languageLabel),findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await openApp();
    expect(find.text(zh.browseOfficial),findsOneWidget);
    expect(language.stored,OcfLanguage.simplifiedChinese);
  });

  for (final (device, choice, before, after, create, settings, personal) in [
    (
      const Locale('es', 'MX'),
      OcfLanguage.english,
      'Explorar grabaciones oficiales',
      'Browse official recordings',
      'Create',
      'Settings',
      'Build a Personal Function',
    ),
    (
      const Locale('en'),
      OcfLanguage.brazilianPortuguese,
      'Browse official recordings',
      'Explorar gravações oficiais',
      'Criar',
      'Configurações',
      'Criar uma função pessoal',
    ),
  ]) {
    testWidgets('first interactive frame honors saved ${choice.name}', (
      tester,
    ) async {
      final dispatcher = tester.binding.platformDispatcher;
      dispatcher.localesTestValue = [device];
      addTearDown(dispatcher.clearLocalesTestValue);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(403, 897);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final language = _DelayedLanguage(choice);

      Future<void> launch() => tester.pumpWidget(
        OcfPreview(
          appearance: _Appearance(),
          language: language,
          languageChoices: OcfLanguage.values,
          welcome: _Welcome(),
          createEngine: () => throw StateError('No engine needed'),
        ),
      );

      await launch();
      await tester.pump(const Duration(milliseconds: 90));
      expect(find.byType(AdaptiveShell), findsNothing);
      expect(find.text(before), findsNothing);
      language.read.complete(choice);
      await tester.pump();
      expect(find.text(before), findsNothing);
      expect(find.text(after), findsOneWidget);
      await tester.tap(find.text(create));
      await tester.pumpAndSettle();
      expect(find.text(personal), findsOneWidget);
      expect(find.textContaining('Nutricia'), findsNothing);
      await tester.tap(find.text(settings));
      await tester.pumpAndSettle();
      final selector = find.byType(DropdownButton<OcfLanguage>);
      await tester.scrollUntilVisible(
        selector,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        tester.widget<DropdownButton<OcfLanguage>>(selector).value,
        choice,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await launch();
      await tester.pumpAndSettle();
      expect(find.text(before), findsNothing);
      expect(find.text(after), findsOneWidget);
      expect(language.writes, 0);
    });
  }

  for (final failure in [
    'timeout',
    'read error',
    'restore blocked',
    'no override',
  ]) {
    testWidgets('startup falls back to device locale: $failure', (
      tester,
    ) async {
      final dispatcher = tester.binding.platformDispatcher;
      dispatcher.localesTestValue = const [Locale('es', 'MX')];
      addTearDown(dispatcher.clearLocalesTestValue);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(403, 897);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final language = _DelayedLanguage(OcfLanguage.english);
      await tester.pumpWidget(
        OcfPreview(
          appearance: _Appearance(),
          language: language,
          languageChoices: OcfLanguage.values,
          welcome: _Welcome(),
          createEngine: () => throw StateError('No engine needed'),
        ),
      );

      if (failure == 'timeout') {
        await tester.pump(const Duration(milliseconds: 1999));
        expect(find.byType(AdaptiveShell), findsNothing);
        await tester.pump(const Duration(milliseconds: 1));
      } else if (failure == 'no override') {
        language.read.complete(OcfLanguage.device);
      } else {
        language.read.completeError(
          failure == 'read error'
              ? StateError('fake read error')
              : const BackupRecoveryBlocked(),
        );
      }
      await tester.pumpAndSettle();
      expect(find.text('Explorar grabaciones oficiales'), findsOneWidget);
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      final selector = find.byType(DropdownButton<OcfLanguage>);
      await tester.scrollUntilVisible(
        selector,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        tester.widget<DropdownButton<OcfLanguage>>(selector).value,
        OcfLanguage.device,
      );
      final readFailed = failure == 'timeout' || failure == 'read error';
      expect(
        tester
            .widget<ListeningPage>(find.byType(ListeningPage))
            .languageReadFailed,
        readFailed,
      );
      final error = find.text(
        'No se pudo leer el idioma guardado de la aplicación.',
      );
      if (readFailed) {
        await tester.scrollUntilVisible(
          error,
          100,
          scrollable: find.byType(Scrollable).first,
        );
      }
      expect(error, readFailed ? findsOneWidget : findsNothing);
      if (failure == 'timeout') {
        language.read.complete(OcfLanguage.english);
        await tester.pumpAndSettle();
        expect(find.text('Ajustes'), findsOneWidget);
        expect(find.text('Settings'), findsNothing);
      }
      expect(language.writes, 0);
    });
  }

  testWidgets(
    'private draft fixture loads Spanish mobile UI and Brazilian Portuguese desktop UI',
    (tester) async {
      Future<void> launch(Locale locale, Size size) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            supportedLocales: const [
              Locale('en'),
              Locale('es'),
              Locale('pt', 'BR'),
            ],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: Scaffold(
              body: AdaptiveShell(
                selectedIndex: 0,
                onSelected: (_) {},
                transport: const SizedBox.shrink(),
                content: Builder(
                  builder: (context) {
                    final text = ocfStrings(context);
                    return Column(
                      children: [
                        Text(text.browseOfficial),
                        Text(text.savedTakes(1)),
                        Text(text.savedTakes(3)),
                        Text(text.browseCount(1)),
                        Text(text.browseCount(2)),
                        Text(text.browsePlayEdition('Nutricia', '0.3.0')),
                        Text(text.detailOriginal('FLAC', 12.5)),
                        Text(
                          text.detailEditionIdentity('0.3.0', 'en-US', 'Mike'),
                        ),
                        Text(text.detailCopyWithoutConversion('MP3')),
                        Text(
                          MaterialLocalizations.of(context).cancelButtonLabel,
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await launch(const Locale('es'), const Size(403, 897));
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('Ajustes'), findsOneWidget);
      expect(find.text('Explorar grabaciones oficiales'), findsOneWidget);
      expect(find.text('1 toma guardada'), findsOneWidget);
      expect(find.text('3 tomas guardadas'), findsOneWidget);
      expect(find.text('1 sesión'), findsOneWidget);
      expect(find.text('2 sesiones'), findsOneWidget);
      expect(find.text('Reproducir Nutricia, edición 0.3.0'), findsOneWidget);
      expect(find.text('Grabación original · FLAC · 12,5 MB'), findsOneWidget);
      expect(find.text('Edición 0.3.0 · en-US · Mike'), findsOneWidget);
      expect(
        find.text('Copia el MP3 original sin convertirlo.'),
        findsOneWidget,
      );
      expect(find.text('Cancelar', findRichText: true), findsOneWidget);
      await launch(const Locale('pt', 'BR'), const Size(1040, 760));
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.text('Configurações'), findsOneWidget);
      expect(find.text('Explorar gravações oficiais'), findsOneWidget);
      expect(find.text('1 tomada salva'), findsOneWidget);
      expect(find.text('3 tomadas salvas'), findsOneWidget);
      expect(find.text('1 sessão'), findsOneWidget);
      expect(find.text('2 sessões'), findsOneWidget);
      expect(find.text('Reproduzir Nutricia, edição 0.3.0'), findsOneWidget);
      expect(find.text('Gravação original · FLAC · 12,5 MB'), findsOneWidget);
      expect(find.text('Edição 0.3.0 · en-US · Mike'), findsOneWidget);
      expect(
        find.text('Copie o MP3 original sem convertê-lo.'),
        findsOneWidget,
      );
    },
  );
}
