// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/listening_help.dart';
import 'package:ocf_preview/timeline_page.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/app_changelog_page.dart';

void main() {
  const locale = Locale.fromSubtags(languageCode:'zh',scriptCode:'Hans');
  final words = lookupAppLocalizations(locale);
  final english = ListeningHelp.parse(File('assets/help/listening-help.json').readAsStringSync());
  final reference = File('assets/help/listening-help-zh-Hans.json').readAsStringSync();
  test('actual reference and native help retain all stable IDs and links', () {
    final zh = english.localized(reference,tag:'zh-Hans',preparationTitle:words.guidePreparationTitle);
    expect(zh.articles.length,4);
    expect(zh.search('能量球'),isNotEmpty);
    expect(zh.search('准备学习'),isNotEmpty);
    for (final (i,a) in english.articles.indexed) {
      expect(zh.articles[i].id,a.id);
      expect(zh.articles[i].uri,a.uri);
      for (final (j,s) in a.sections.indexed) {
        expect(zh.articles[i].sections[j].id,s.id);
        final blocks=zh.articles[i].sections[j].blocks;
        for (final (k,b) in s.blocks.indexed) {
          expect(blocks[k].links.map((l)=>l.uri),b.links.map((l)=>l.uri));
          expect(blocks[k].text,isNot(contains('{{')));
        }
      }
    }
    final native = appHelpGuides(words);
    expect(native.any((x)=>x.title=='播放和计时器'),isTrue);
    expect(native.first.title,'在应用中从这里开始');
    expect(native.expand((a)=>a.sections).expand((s)=>s.blocks).every((b)=>!b.text.contains('{{')),isTrue);
    expect(words.regularLanguageHelp,contains('或简体中文时'));
  });
  Future<void> font(WidgetTester tester) async {
    await tester.runAsync(() async {
      final path=File('/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc');
      if(path.existsSync()) {
        await (FontLoader('NotoDraftCJK')..addFont(path.readAsBytes().then(ByteData.sublistView))).load();
      }
    });
  }
  Widget app(Widget child)=>MaterialApp(locale:locale,supportedLocales:const [locale],localizationsDelegates:const [AppLocalizations.delegate,...GlobalMaterialLocalizations.delegates],theme:ThemeData(fontFamily:'NotoDraftCJK'),builder:(c,w)=>MediaQuery(data:MediaQuery.of(c).copyWith(textScaler:TextScaler.linear(2)),child:w!),home:child);
  testWidgets('actual TimelinePage CJK route, 360px and 200% text', (tester) async {
    final root=(await tester.runAsync(()=>Directory.systemTemp.createTemp('ocf-zh-timeline-source-')))!;
    addTearDown(()=>root.delete(recursive:true));
    tester.view.devicePixelRatio=1;
    tester.view.physicalSize=const Size(360,900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await font(tester);
    await tester.pumpWidget(app(TimelinePage(library:ManagedLibrary(root),media:[],starter:SessionTimeline(title:'中文测试',blocks:[SessionSegment(title:'静默',voices:[],fixedFrames:2*timelineRate)]),loadFocusBeds:() async=>[])));
    for(var i=0;i<80;i++){
      await tester.runAsync(()=>Future<void>.delayed(const Duration(milliseconds:10))); await tester.pump();
    }
    expect(find.text(words.timelineTitle),findsOneWidget);
    await tester.scrollUntilVisible(find.text(words.timelineOptionalSounds),250,scrollable:find.byType(Scrollable).first);
    await tester.tap(find.text(words.timelineOptionalSounds));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text(words.audioSourceChooseFile),200,scrollable:find.byType(Scrollable).first);
    expect(find.text(words.audioSourceChooseFile),findsOneWidget);
    expect(tester.takeException(),isNull);
  });
  testWidgets('actual changelog page renders full frozen .288 and never stale fallback', (tester) async {
    tester.view.devicePixelRatio=1;
    tester.view.physicalSize=const Size(360,900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await font(tester);
    final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets',(message) async {
      final path=const StringCodec().decodeMessage(message);
      if(path=='CHANGELOG.md')return ByteData.sublistView(File('localization/zh-hans-regular-payload/frozen-alpha288-changelog.md').readAsBytesSync());
      if(path=='assets/help/release-notes-zh-Hans.json')return ByteData.sublistView(File(path!).readAsBytesSync());
      return null;
    });
    addTearDown(()=>messenger.setMockMessageHandler('flutter/assets',null));
    await tester.pumpWidget(app(const AppChangelogPage(installedVersion:'0.1.0-alpha.288')));
    await tester.runAsync(() async {
      for (var i=0;i<160 && find.text(words.clLatest).evaluate().isEmpty;i++) {
        await Future<void>.delayed(const Duration(milliseconds:15));
        await tester.pump(const Duration(milliseconds:25));
      }
    });
    await tester.pumpAndSettle();
    expect(find.text(words.settingsCopyChangelog), findsOneWidget);
    expect(find.textContaining('0.1.0-alpha.288 — 公开预发行版'),findsWidgets);
    expect(find.text(words.clEnglishNotes),findsNothing);
    expect(tester.takeException(),isNull);
  });
}
