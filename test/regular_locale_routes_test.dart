// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show LocaleStringAttribute;

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/appearance.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/historical_morning_display.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/language_store.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/morning_cue_catalog.dart';
import 'package:ocf_preview/official_function_guide.dart';
import 'package:ocf_preview/official_page.dart';
import 'package:ocf_preview/personal_function_page.dart';
import 'package:ocf_preview/personal_plan.dart';
import 'package:ocf_preview/practice_reader.dart';
import 'package:ocf_preview/recording.dart';
import 'package:ocf_preview/regular_function_transcript.dart';
import 'package:ocf_preview/regular_guide_preview.dart';
import 'package:ocf_preview/regular_locale_admission.dart';
import 'package:ocf_preview/regular_locale_pins.dart';
import 'package:ocf_preview/settings_dropdown.dart';
import 'package:ocf_preview/shared_voice_setup.dart';
import 'package:ocf_preview/web_backup.dart';
import 'package:ocf_preview/web_backup_store.dart';
import 'package:ocf_preview/welcome.dart';

String digest(String raw) => sha256.convert(utf8.encode(raw)).toString();

class RouteBundle extends CachingAssetBundle {
  RouteBundle(this.files);
  final Map<String, String> files;
  @override
  Future<ByteData> load(String key) async {
    final raw = files[key];
    if (raw == null) throw FormatException('Missing fixture: $key');
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(raw)));
  }
}

class DenyHttp extends HttpOverrides {
  int attempts = 0;
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    attempts++;
    throw StateError('Network disabled in regular locale route verification');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // These checked-in canonical guide/history files are available in ordinary CI.
  // The complete generated personal/affirmation/Morning pair is intentionally
  // supplied separately by the exact regular locale staging helper.
  test('all pinned guide and historical cue identities stay complete in four regional locales', () async {
    final files = <String, String>{
      for (final path in regularEnglishAssets.keys) path: File(path).readAsStringSync(),
      for (final path in regularLocalizedAssets.keys)
        if (path.startsWith('assets/catalog/'))
          path: File(path.endsWith('zh-Hans.json') ? 'localization/zh-hans-regular-payload/$path' : path.contains('/browse-cues-')
            ? path.replaceFirst('assets/catalog/function-locales-draft/', 'localization/browse-cue-drafts/')
            : path).readAsStringSync(),
    };
    final guides = await RegularGuidePreview.load(
      RouteBundle(files), files['assets/catalog/function-guides.json']!,
    );
    final original = OfficialFunctionGuides.read(files['assets/catalog/function-guides.json']!);
    final morning = parseMorningCues(files['assets/practice/morning-cues.json']!, const {});
    final historical = morning.where((row) => row.row['kind'] == 'hplus').toList();
    expect(historical, hasLength(65));
    final before = canonical(historical.map((row) => row.row).toList());
    final historyRaw = File('localization/zh-hans-regular-payload/assets/practice/historical-morning-cues.json').readAsStringSync();
    expect(original.guides, hasLength(59));
    for (final locale in regularLocaleTags) {
      var commands = 0;
      for (final entry in original.guides.entries) {
        final translated = guides.guide(entry.key, locale)!;
        expect(translated.title.trim(), isNotEmpty);
        expect(translated.description.trim(), isNotEmpty);
        for (final command in entry.value.commands) {
          expect(guides.displayCue(command.id, locale), isNotEmpty);
          final prose = guides.prose(command.id, locale)!;
          expect(prose.steps.length, command.steps.length);
          if (command.usage.isNotEmpty) expect(prose.usage, isNotEmpty);
          if (command.explanation.isNotEmpty) expect(prose.explanation, isNotEmpty);
          commands++;
        }
        expect(guides.guide(entry.key, 'en-US'), isNull);
      }
      expect(commands, 73);
      expect(guides.supplemental(locale), hasLength(264));
      expect(guides.preparation(locale)?.transcript, isNotEmpty);
      expect(guides.preparationInstructions(locale), isNotEmpty);
      final resolve = historicalMorningDisplay(
        historyRaw,
        locale: locale,
        payloadSha256: regularLocalizedAssets['assets/practice/historical-morning-cues.json']!,
        originalCatalogSha256: '27e7d4bc369e98f9f9d7cc3c3be5db8cee52463c3c7966921ee53e2e3e1dc0fb',
        originals: morning,
      );
      for (final row in historical) {
        final displayed = resolve(row.row)!;
        expect(displayed.text, startsWith(switch(locale) { 'es' => 'Activa: ', 'pt-BR' => 'Ative: ', 'fr' => 'Active : ', 'zh-Hans' => '启动', _ => throw StateError(locale), }));
        expect(displayed.label, contains(row.row['text']));
        expect(resolve({...row.row, 'text': 'custom'}), isNull);
      }
    }
    expect(canonical(historical.map((row) => row.row).toList()), before);
    for (final entry in regularEnglishAssets.entries) {
      expect(sha256.convert(File(entry.key).readAsBytesSync()).toString(), entry.value);
    }
  });

  testWidgets('all five ordinary Settings routes, four provisional languages then unchanged English', (t) async {

    final source = Platform.environment['OCF_ROUTE_SOURCE'];
    final fixtureRoot = Platform.environment['OCF_REGULAR_LOCALE_FIXTURES'];
    final profile = Platform.environment['XDG_DATA_HOME'];
    expect(source, matches(RegExp(r'^[0-9a-f]{40}$')));
    expect(fixtureRoot, isNotNull);
    // Never open the real profile, even when someone directly enables the test.
    expect(profile, matches(RegExp(r'^/tmp/ocf-regular-locale-routes\.[A-Za-z0-9]+/data$')));
    final scratch = Directory(profile!).parent.path;
    for (final (variable, leaf) in [
      ('XDG_DATA_HOME', 'data'),
      ('XDG_CONFIG_HOME', 'config'),
      ('XDG_RUNTIME_DIR', 'runtime'),
    ]) {
      final expected = '$scratch/$leaf';
      expect(Platform.environment[variable], expected);
      expect(FileSystemEntity.typeSync(expected, followLinks: false),
          FileSystemEntityType.directory);
      expect(Directory(expected).resolveSymbolicLinksSync(), expected);
    }
    expect(Directory('$scratch/config/ocf-preview-bootstrap').existsSync(), isFalse);
    final appRoot = Directory('$profile/ocf-preview');
    expect(appRoot.existsSync(), isFalse);
    appRoot.createSync(recursive: true);
    final enFile = File('assets/personal/en-US.json');
    final enBytes = enFile.readAsBytesSync();
    final timing = PersonalFunctionCatalog.decode(utf8.decode(enBytes));
    final files = <String, String>{
      for (final path in regularEnglishAssets.keys) path: File(path).readAsStringSync(),
      for (final path in regularLocalizedAssets.keys) path: File('$fixtureRoot/$path').readAsStringSync(),
    };
    final marker = File('$fixtureRoot/$regularLocaleReceiptPath').readAsStringSync();
    files[regularLocaleReceiptPath] = marker;
    final receipt = jsonDecode(marker) as JsonObject;
    expect(receipt['channel'], 'github-linux-deb');
    expect(receipt['app_revision'], source);
    final admitted = (await t.runAsync(() => resolveInstalledRegularLocales(
      enabled: true,
      platform: TargetPlatform.linux,
      isWeb: false,
      expectedChannel: 'github-linux-deb',
      bundle: RouteBundle(files),
      readNative: () async => {
        'channel': 'github-linux-deb',
        'package': 'ocf-preview',
        'appRevision': source!,
        'versionName': receipt['version_name'] as String,
        'versionCode': '${receipt['version_code']}',
        'receiptSha256': digest(marker),
      },
    )))!;
    final loader = admitted.personal;
    expect(admitted.languageChoices, OcfLanguage.values);
    File('${appRoot.path}/welcome-v1-dismissed').writeAsStringSync('1\n');
    File('${appRoot.path}/app-language-v1.txt').writeAsStringSync('english\n');
    final publishedCache=Directory('${appRoot.path}/catalog-cache')..createSync(recursive:true);
    for(final file in ['catalog.json','documentation-index.json']){
      File('assets/catalog/$file').copySync('${publishedCache.path}/$file');
    }
    final previousHttp=HttpOverrides.current;
    final offline=DenyHttp();
    HttpOverrides.global=offline;
    addTearDown(() => HttpOverrides.global=previousHttp);
    await t.runAsync(() async {
      final cjkFont = File('/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc');
      if (cjkFont.existsSync()) await (FontLoader('Ahem')..addFont(cjkFont.readAsBytes().then(ByteData.sublistView))).load();
    });
    t.view.devicePixelRatio=1;
    t.view.physicalSize=const Size(420,910);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    Future<void> until(String step,bool Function() ready) async {
      await t.runAsync(() async {
        for(var i=0;i<160&&!ready();i++) {
          await Future<void>.delayed(const Duration(milliseconds:25));
          await t.pump(const Duration(milliseconds:35));
        }
      });
      expect(t.takeException(),isNull,reason:step);
      expect(ready(),true,reason:step);
    }
    Future<void> settle() async {
      await t.runAsync(() async {
        for(var i=0;i<12;i++){
          await Future<void>.delayed(const Duration(milliseconds:15));
          await t.pump(const Duration(milliseconds:32));
        }
      });
    }
    Future<void> reveal(Finder node) async {
      if(node.hitTestable().evaluate().isEmpty) {
        final scroll=find.byType(Scrollable).first;
        await t.scrollUntilVisible(node,115,scrollable:scroll,maxScrolls:35);
      }
      await t.ensureVisible(node);
      await settle();
    }
    Future<void> tap(Finder node) async {
      await reveal(node);
      await t.tap(node.hitTestable());
      await settle();
    }
    Finder destination(String label) => find.byWidgetPredicate(
      (w) => w is NavigationDestination && w.label == label,
    );
    Future<void> selectDestination(String label) async {
      final tab = destination(label);
      await until('navigation destination ready', () => tab.evaluate().isNotEmpty);
      await tap(tab);
    }
    Future<void> exitRoute(Type page) async {
      Navigator.of(t.element(find.byType(page))).pop();
      await settle();
    }
    final en=await AppLocalizations.delegate.load(const Locale('en'));
    var copy=en;
    const favoriteId='public:p-639146321c5e181db5f6';
    final store=WebBackupStore(appRoot);
    await t.runAsync(()=>store.setAffirmationFavorite(favoriteId,true));
    final englishPracticeDigest=sha256.convert(File('assets/practice/affirmations.json').readAsBytesSync()).toString();
    expect(englishPracticeDigest, regularEnglishAssets['assets/practice/affirmations.json']);
    final englishRows = (await t.runAsync(() => admitted.morning(const {}, const Locale('en'))))!;
    final modern = englishRows.where((row) => row.row['kind'] == 'function').toList();
    final historical = englishRows.where((row) => row.row['kind'] == 'hplus').toList();
    expect(modern, hasLength(62));
    expect(historical, hasLength(65));
    final seeded = [
      newMorningCue(modern.singleWhere((row) => row.row['command'] == 'OCF-CMD-FND-001-PRIMARY')),
      newMorningCue(historical.first),
    ];
    await t.runAsync(() => store.saveRoutine(const [], seeded));
    for (final locale in const [Locale('es'), Locale('pt', 'BR'), Locale('fr'), Locale.fromSubtags(languageCode:'zh',scriptCode:'Hans')]) {
      final rows = (await t.runAsync(() => admitted.morning(const {}, locale)))!;
      expect(rows.where((row) => row.row['kind'] == 'function').map((row) =>
        (row.row['subject'], row.row['command'])).toSet(),
        modern.map((row) => (row.row['subject'], row.row['command'])).toSet());
      expect(rows.where((row) => row.row['kind'] == 'hplus').map((row) => canonical(row.row)),
        historical.map((row) => canonical(row.row)));
      final presentation = (await t.runAsync(() => admitted.presentation(locale)))!;
      expect(rows.every((row) => presentation(row.row) != null), isTrue);
      expect(seeded.every((row) => presentation(row) != null), isTrue);
    }
    String? originalEnglishPractice;
    await t.pumpWidget(OcfPreview(
      createEngine: NativeEngine.new,
      language: LocalLanguageStore(root:appRoot),
      appearance: LocalAppearanceStore(root:appRoot),
      welcome: LocalWelcomeStore(root:appRoot),
      languageChoices: admitted.languageChoices,
      personalDraftLoader: loader,
      regularLocales: admitted,
    ));
    Future<void> switchLanguage(OcfLanguage choice,String label) async {
      await selectDestination(copy.tabSettings);
      final language=find.byType(SettingsDropdown<OcfLanguage>);
      await reveal(language);
      final button=find.descendant(of:language,matching:find.byType(DropdownButton<OcfLanguage>));
      await until('language selector ready',()=>button.evaluate().isNotEmpty&&t.widget<DropdownButton<OcfLanguage>>(button).onChanged!=null);
      await t.tap(button);
      await settle();
      await t.tap(find.text(label).last);
      await until('verified saved override '+choice.name,()=>find.text(label).evaluate().isNotEmpty&&
        File('${appRoot.path}/app-language-v1.txt').readAsStringSync()==choice.name+'\n' &&
        t.widget<MaterialApp>(find.byType(MaterialApp)).locale==choice.locale);
      copy=await AppLocalizations.delegate.load(choice.locale!);
      expect(destination(copy.tabSettings), findsOneWidget);
    }

    Locale scriptLanguage(String locale) => switch (locale) {
      'en-US' => const Locale('en', 'US'),
      'es' => const Locale('es'),
      'pt-BR' => const Locale('pt', 'BR'),
      'fr' => const Locale('fr'),
      'zh-Hans' => const Locale.fromSubtags(languageCode:'zh',scriptCode:'Hans'),
      _ => throw StateError('Unexpected source locale'),
    };
    void expectSourceLabel(Finder node, String text, Locale locale) {
      final label = t.getSemantics(node).getSemanticsData().attributedLabel;
      expect(label.attributes.whereType<LocaleStringAttribute>().any(
        (attribute) => attribute.locale == locale &&
          label.string.substring(attribute.range.start, attribute.range.end) == text,
      ), isTrue, reason: 'exact $locale source-label attribute');
    }
    void expectSourceWording(Finder field, String text, Locale? locale) {
      final data = t.getSemantics(field).getSemanticsData();
      final value = data.attributedValue;
      expect(value.string, text);
      final attributes = value.attributes.whereType<LocaleStringAttribute>();
      if (locale == null) {
        expect(attributes, isEmpty, reason: 'arbitrary edited wording has no declared language');
      } else {
        expect(attributes.any((attribute) => attribute.locale == locale &&
            attribute.range.start == 0 && attribute.range.end == text.length), isTrue,
            reason: 'known source wording has exact language metadata');
      }
      // The actual field label remains localized UI text, never source-tagged.
      expect(data.attributedLabel.string, contains(copy.pfWords));
      expect(data.attributedLabel.attributes.whereType<LocaleStringAttribute>(), isEmpty);
    }
    String? englishEditorHash;
    Future<void> verifyPlan(String locale) async {
      final preExpected=locale=='en-US' ? timing : (await t.runAsync(()=>loader.load(locale)))!.matchTiming(timing);
      await selectDestination(copy.tabCreate);
      final route=find.widgetWithText(OutlinedButton,copy.buildPersonalFunction);
      await until('native engine ready '+locale,()=>route.evaluate().isNotEmpty&&t.widget<OutlinedButton>(route).onPressed!=null);
      await tap(route);
      await until('Personal Function assets load '+locale,()=>find.text(copy.pfSetupHelp).evaluate().isNotEmpty);
      await tap(find.widgetWithText(ListTile,copy.pfTemplate));
      final search=find.widgetWithText(TextField,copy.pfSearch);
      await t.enterText(search,'OCF-BOD-003');
      await settle();
      final plan=preExpected.functions.singleWhere((p)=>p.id=='OCF-BOD-003');
      await tap(find.text(plan.title).last);
      await until('selected exact function id '+locale,()=>find.text(plan.title).evaluate().isNotEmpty);
      await tap(find.widgetWithText(ListTile,copy.pfOpener));
      final wanted=preExpected.prompts[plan.slots['opener']]!;
      final fieldNode=find.byWidgetPredicate((w)=>w is TextField&&w.decoration?.labelText==copy.pfWords);
      await until('exact wording editor opens '+locale,()=>fieldNode.evaluate().isNotEmpty);
      final field=t.widget<TextField>(fieldNode);
      final visible=field.controller!.text;
      if(locale=='en-US') {
        final found=sha256.convert(utf8.encode(visible)).toString();
        if(englishEditorHash==null) {
          englishEditorHash=found;
          expect(visible.isNotEmpty,true);
        } else {
          expect(found,englishEditorHash,reason:'actual English editor before/after locale switch');
        }
      } else {
        expect(visible==wanted.text,true,reason:'immutable prompt wording '+locale);
      }
      final expectedWordingLocale = scriptLanguage(locale);
      expectSourceWording(fieldNode, visible, expectedWordingLocale);
      // Exercise the ordinary editor's exact save/reopen/restore path; edited
      // content is deliberately untagged until the immutable source is restored.
      final custom = 'QA editable wording – ${locale}';
      await t.enterText(fieldNode, custom);
      t.testTextInput.hide();
      await settle();
      expectSourceWording(fieldNode, custom, null);
      await tap(find.widgetWithText(OutlinedButton,copy.pfUseWords));
      await until('edited wording returned to setup '+locale,()=>find.byType(PersonalFunctionPage).evaluate().isNotEmpty);
      await tap(find.widgetWithText(ListTile,copy.pfOpener));
      await until('reopen edited wording '+locale,()=>fieldNode.evaluate().isNotEmpty);
      expect(t.widget<TextField>(fieldNode).controller!.text, custom);
      expectSourceWording(fieldNode, custom, null);
      await tap(find.widgetWithText(TextButton,copy.pfRestore));
      expect(t.widget<TextField>(fieldNode).controller!.text, visible);
      expectSourceWording(fieldNode, visible, expectedWordingLocale);
      await tap(find.widgetWithText(FilledButton,copy.pfOpenRecorder));
      final recorder=t.widget<RecordingPage>(find.byType(RecordingPage));
      expect(recorder.guided!.prompt.locale,locale);
      expect(t.widget<GuidedRecordingLayout>(find.byType(GuidedRecordingLayout)).wordingLocale,expectedWordingLocale);
      expect(recorder.guided!.prompt==wanted.identity(),true,reason:'guided identity '+locale);
      await exitRoute(RecordingPage);
      await until('recorder returned to Personal Function '+locale,()=>find.byType(PersonalFunctionPage).evaluate().isNotEmpty);
      await exitRoute(PersonalFunctionPage);

      if(locale!='en-US') {
        await tap(find.widgetWithText(OutlinedButton,copy.sharedVoice));
        final page=find.byType(SharedVoiceSetupPage);
        await until('shared setup opens '+locale,()=>page.evaluate().isNotEmpty);
        final instance=t.widget<SharedVoiceSetupPage>(page);
        final progress=(await t.runAsync(instance.load))!;
        for(final key in ['hplus.shared.focus11.open.prepare','hplus.shared.focus11.close']) {
          final exact=progress.prompts.singleWhere((p)=>p.key==key);
          expect(exact.text==preExpected.prompts[key]!.text,true,reason:'localized shared state '+key);
          expect(exact.locale,locale);
        }
        final group=find.text(copy.sharedVoiceIndividual);
        await until('shared setup renders '+locale,()=>group.evaluate().isNotEmpty);
        await tap(group);
        final key='hplus.shared.focus11.open.prepare';
        final p=progress.prompts.singleWhere((p)=>p.key==key);
        final display=sharedVoiceDisplayLabel(t.element(page),p,progress.prompts.indexOf(p)+1);
        await tap(find.widgetWithText(ListTile,display));
        final shared=t.widget<RecordingPage>(find.byType(RecordingPage));
        expect(shared.guided!.prompt==p.identity(),true,reason:'shared state recorder '+locale);
        expect(t.widget<GuidedRecordingLayout>(find.byType(GuidedRecordingLayout)).wordingLocale,expectedWordingLocale);
        await exitRoute(RecordingPage);
        await exitRoute(SharedVoiceSetupPage);
      }
    }

    Future<void> verifyPractice(String locale,Locale expectedLocale) async {
      final exact=(await t.runAsync(()=>admitted.practice(expectedLocale)))!;
      final expected=exact.lines.singleWhere((r)=>r['id']==favoriteId)['text'] as String;
      if(locale=='en-US'){
        originalEnglishPractice??=expected;
        expect(expected==originalEnglishPractice,true,reason:'English practice wording before/after');
      }else{
        expect(expected!=originalEnglishPractice,true,reason:'no English wording fallback '+locale);
      }
      Finder visibleText(String text)=>find.byWidgetPredicate((w)=>(w is SelectableText&&w.data==text)||(w is Text&&w.data==text));
      await selectDestination(copy.tabPlay);
      final affirmations=find.widgetWithText(OutlinedButton,copy.affirmations);
      await until('Affirmations native app route ready '+locale,()=>affirmations.evaluate().isNotEmpty&&t.widget<OutlinedButton>(affirmations).onPressed!=null);
      await tap(affirmations);
      final search=find.byWidgetPredicate((w)=>w is TextField&&w.decoration?.labelText==copy.prSearch);
      await until('Affirmations search loaded '+locale,()=>search.evaluate().isNotEmpty&&find.text(copy.prLoading).evaluate().isEmpty);
      expect(find.text(copy.prOfflineCatalogError),findsNothing);
      await t.enterText(search,expected);
      t.testTextInput.hide();
      await settle();
      await reveal(visibleText(expected));
      expect(visibleText(expected).hitTestable().evaluate().isNotEmpty,true,reason:'localized exact Affirmations row '+locale);
      if(locale!='en-US') expect(visibleText(originalEnglishPractice!).evaluate().isEmpty,true,reason:'no English row in localized Affirmations');
      await exitRoute(PracticeReader);
      final morning=find.widgetWithText(OutlinedButton,copy.myMorning);
      await tap(morning);
      await until('My Morning displays favorite '+locale,()=>find.text(copy.prMorningAffirmations).evaluate().isNotEmpty);
      final display = (await t.runAsync(() => admitted.presentation(expectedLocale)))!;
      for (final row in seeded) {
        final actual = display(row)?.text ??
            (row['kind'] == 'hplus' ? row['text'] as String :
              (((row['guide'] as JsonObject)['snapshot'] as JsonObject)['fields'] as JsonObject)
                ['command.${row['command']}.spoken_cue'] as String);
        await reveal(visibleText(actual));
        expect(visibleText(actual).hitTestable(), findsOneWidget,
          reason: 'saved cue presented in $locale');
      }
      await reveal(visibleText(expected));
      expect(visibleText(expected).hitTestable().evaluate().isNotEmpty,true,reason:'same stable favorite reads localized My Morning wording '+locale);
      expect(find.text(copy.prOfflineCatalogError),findsNothing);
      if(locale!='en-US') expect(visibleText(originalEnglishPractice!).evaluate().isEmpty,true,reason:'no English favorite in localized My Morning');
      await exitRoute(PracticeReader);
      final saved=(await t.runAsync(store.load))!;
      expect(saved['favorites'],contains(favoriteId));
      expect(canonical(saved['routine']), canonical(seeded));
    }

    final baselineGuideHash=sha256.convert(File('assets/catalog/function-guides.json').readAsBytesSync()).toString();
    Future<void> verifyGuide(String locale) async {
      const id='OCF-FND-001';
      final content=(await t.runAsync(() => OfficialFunctionGuides.load(regularGuides: admitted.guides)))!;
      final original=content.guides[id]!;
      final localized=content.regularGuide(id,locale);
      expect(content.translated(id,locale),isNull,reason:'reviewed status stays gated');
      final foreign=locale!='en-US';
      expect(localized!=null,foreign);
      expect(content.regularGuide(id,'pt-PT'),isNull);
      expect(content.regularGuide(id,locale,sourceSnapshotSha:'0'*64),isNull);
      final title=localized?.title??original.title;
      final description=localized?.description??original.description;
      final badge=content.regularGuides?.badge(locale);
      final expected=foreign ? content.regularGuides!.prose(original.commands.first.id,locale)! : null;
      final cue=content.regularGuides?.displayCue(original.commands.first.id, locale) ?? original.commands.first.cue;
      final usage=expected?.usage??original.commands.first.usage;
      final detail=foreign?content.regularGuides!.supplemental(locale):null;

      await selectDestination(copy.tabPlay);
      final browse=find.widgetWithText(FilledButton,copy.browseOfficial);
      await until('Official Browse ready '+locale,()=>browse.evaluate().isNotEmpty&&t.widget<FilledButton>(browse).onPressed!=null);
      await tap(browse);
      final index=find.widgetWithText(OutlinedButton,copy.guideIndexButton);
      await until('real Official Browse exposes Guide '+locale,()=>index.evaluate().isNotEmpty);
      await tap(index);
      await until('guide index route opened '+locale,()=>find.byType(OfficialFunctionGuidePage).evaluate().isNotEmpty);
      await t.pump(const Duration(milliseconds:650));
      final row=find.widgetWithText(ListTile,title);
      await reveal(row);
      await tap(row);
      await until('selected actual guide details '+locale,()=>find.byType(OfficialFunctionGuidePage).evaluate().length==1&&
        t.widget<OfficialFunctionGuidePage>(find.byType(OfficialFunctionGuidePage)).id==id);
      expect(find.text(description).evaluate().isNotEmpty,true,reason:'exact rendered guide description '+locale);
      expectSourceLabel(find.text(description), description, scriptLanguage(locale));
      await reveal(find.text(cue).first);
      expect(find.text(cue).evaluate().isNotEmpty,true,reason:'official guide cue presentation '+locale);
      expectSourceLabel(find.text(cue).first, cue, scriptLanguage(locale));
      if(usage.isNotEmpty){
        expect(find.text(usage).evaluate().isNotEmpty,true,reason:'exact rendered usage '+locale);
        expectSourceLabel(find.text(usage), usage, scriptLanguage(locale));
      }
      if(badge!=null) expect(find.text(badge),findsOneWidget);
      if(foreign && original.duration.isNotEmpty){
        final duration=find.text(copy.guideDuration);
        await tap(duration);
        final localized=detail!['/guides/$id/duration/0']!;
        await reveal(find.text(localized));
        expect(find.text(localized).evaluate().isNotEmpty,true,reason:'localized supplemental duration '+locale);
        expectSourceLabel(find.text(localized), localized, scriptLanguage(locale));
      }
      final details=find.byWidgetPredicate((w)=>w is OfficialFunctionGuidePage&&w.id==id);
      final nav=Navigator.of(t.element(details));
      nav.pop();
      await t.pump();
      await t.pump(const Duration(milliseconds:650));
      expect(find.byWidgetPredicate((w)=>w is OfficialFunctionGuidePage&&w.id==null),findsOneWidget);
      nav.pop();
      await t.pump();
      await t.pump(const Duration(milliseconds:650));
      // Exercise the ordinary Browse recording detail, not only the guide
      // index. The full function script is separate from edition transcripts.
      final browseSearch = find.byWidgetPredicate((w) =>
          w is TextField && w.decoration?.labelText == copy.browseSearch);
      await reveal(browseSearch);
      await t.enterText(browseSearch, id);
      t.testTextInput.hide();
      await settle();
      final recordings = find.widgetWithText(ListTile, title);
      await until('exact Browse recording after ID search '+locale,
          () => recordings.evaluate().isNotEmpty);
      await tap(recordings.first);
      final fullRead = find.widgetWithText(OutlinedButton, locale == 'es'
          ? 'Leer el guion completo en español' : locale == 'fr' ? 'Lire le texte guidé complet en français' : locale == 'zh-Hans' ? '阅读完整简体中文引导脚本' : 'Ler o roteiro completo em português');
      if (foreign) {
        final draft = (await t.runAsync(() => loader.load(locale)))!;
        expect(draft.functions.keys.toSet(), timing.functions.map((p) => p.id).toSet());
        for (final plan in timing.functions) {
          final supplied = draft.require(plan.id).events;
          expect(supplied.map((e) => (e.id, e.section, e.prompt.key)),
              plan.narratedEvents.map((e) => (e.id, e.section, e.key)));
          expect(supplied.every((e) => e.prompt.locale == locale && e.prompt.text.isNotEmpty), isTrue);
        }
        expect(find.text(copy.officialEnglishRecording), findsOneWidget);
        await until('full provisional function script action '+locale,
            () => fullRead.evaluate().isNotEmpty);
        await tap(fullRead);
        final page = find.byType(RegularFunctionTranscriptPage);
        await until('ordinary full script reader '+locale, () => page.evaluate().isNotEmpty);
        expect(t.widget<RegularFunctionTranscriptPage>(page).id, id);
        expect(t.widget<RegularFunctionTranscriptPage>(page).locale, locale);
        final text = draft.require(id).events.map((e) => e.prompt.text).join('\n\n');
        final fullScript = find.descendant(of: page, matching: find.byWidgetPredicate((w) =>
            w is SelectableText && w.data == text));
        await until('exact full untimed localized script '+locale, () => fullScript.evaluate().isNotEmpty);
        expect(t.widget<SelectableText>(fullScript).enableInteractiveSelection, isTrue);
        expect(t.getSemantics(fullScript).getSemanticsData().locale, scriptLanguage(locale));
        Navigator.of(t.element(page)).pop();
        await settle();
      } else {
        expect(find.text('Leer el guion completo en español'), findsNothing);
        expect(find.text('Ler o roteiro completo em português'), findsNothing);
        expect(find.byType(RegularFunctionTranscriptPage), findsNothing);
      }
      await tap(find.byTooltip(copy.browseBack));
      if (foreign) {
        // Reopen the list before Preparation so its original scroll-position
        // assertion is independent of the extra recording-detail journey.
        await exitRoute(OfficialPage);
        await selectDestination(copy.tabPlay);
        await until('reopen Official Browse '+locale, () => browse.evaluate().isNotEmpty&&t.widget<FilledButton>(browse).onPressed!=null);
        await tap(browse);
        await until('reopened locale Browse list '+locale, () => index.evaluate().isNotEmpty);
        final prep = admitted.guides.preparation(locale)!;
        final prepRow = find.widgetWithText(ListTile, prep.title);
        await tap(prepRow.first);
        final read = find.widgetWithText(OutlinedButton, locale == 'es'
          ? 'Leer el guion en español' : locale == 'fr' ? 'Lire le texte guidé en français' : locale == 'zh-Hans' ? '阅读简体中文引导脚本' : 'Ler o roteiro em português');
        await until('preparation script route '+locale, () => read.evaluate().isNotEmpty);
        await tap(read);
        final script = find.byWidgetPredicate((w) =>
            w is SelectableText && w.data == prep.transcript);
        await until('exact preparation transcript '+locale, () => script.evaluate().isNotEmpty);
        Navigator.of(t.element(script)).pop();
        await settle();
      }
      await exitRoute(OfficialPage);
    }

    await verifyPlan('en-US');
    await verifyGuide('en-US');
    await verifyPractice('en-US',const Locale('en'));
    final pinnedState = File('${appRoot.path}/website-library.json').readAsBytesSync();
    await switchLanguage(OcfLanguage.spanish,'Español (provisional)');
    await verifyPlan('es');
    await verifyGuide('es');
    await verifyPractice('es',const Locale('es'));
    await switchLanguage(OcfLanguage.brazilianPortuguese,'Português (Brasil, provisório)');
    await verifyPlan('pt-BR');
    await verifyGuide('pt-BR');
    await verifyPractice('pt-BR',const Locale('pt','BR'));
    await switchLanguage(OcfLanguage.french,'Français (provisoire)');
    await verifyPlan('fr');
    await verifyGuide('fr');
    await verifyPractice('fr',const Locale('fr'));
    await switchLanguage(OcfLanguage.simplifiedChinese,'简体中文（暂定）');
    await verifyPlan('zh-Hans');
    await verifyGuide('zh-Hans');
    await verifyPractice('zh-Hans',const Locale.fromSubtags(languageCode:'zh',scriptCode:'Hans'));
    await switchLanguage(OcfLanguage.english,'English');
    await verifyPlan('en-US');
    await verifyPractice('en-US',const Locale('en'));
    expect(sha256.convert(File('assets/practice/affirmations.json').readAsBytesSync()).toString(),englishPracticeDigest);
    await verifyGuide('en-US');
    expect(sha256.convert(File('assets/catalog/function-guides.json').readAsBytesSync()).toString(),baselineGuideHash);
    expect(sha256.convert(enFile.readAsBytesSync()).toString(), regularEnglishAssets['assets/personal/en-US.json']);
    for (final entry in regularEnglishAssets.entries) {
      expect(sha256.convert(File(entry.key).readAsBytesSync()).toString(), entry.value,
          reason: 'English asset remains exact: ${entry.key}');
    }
    expect(File('${appRoot.path}/website-library.json').readAsBytesSync(), pinnedState,
        reason: 'language and read-only routes must not rewrite stored practice data');
    expect(offline.attempts,0);
    await t.pumpWidget(const SizedBox.shrink());
  }, skip: Platform.environment['OCF_REGULAR_LOCALE_ROUTES'] != '1');
}
