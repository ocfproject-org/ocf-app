// Complete staged source fixture; injected native receipt is never installed package evidence.
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/l10n/language_store.dart';
import 'package:ocf_preview/regular_locale_admission.dart';
import 'package:ocf_preview/regular_locale_pins.dart';
import 'package:ocf_preview/regular_guide_preview.dart';
import 'package:ocf_preview/regular_morning_cues.dart';
import 'package:ocf_preview/personal_draft_catalog.dart';
import 'package:ocf_preview/personal_plan.dart';
import 'package:ocf_preview/practice_reader.dart';
import 'package:ocf_preview/custom_function_starter.dart';

class Fixture extends CachingAssetBundle {
  Fixture(this.files);
  final Map<String,Uint8List> files;
  @override Future<ByteData> load(String key) async => ByteData.sublistView(files[key]!);
}
Object? sorted(Object? x) {
  if(x is Map<String,Object?>) return SplayTreeMap.of(x.map((k,v)=>MapEntry(k,sorted(v))));
  if(x is List) return x.map(sorted).toList();
  return x;
}
String sha(List<int> raw)=>sha256.convert(raw).toString();
const zh=Locale.fromSubtags(languageCode:'zh',scriptCode:'Hans');
const locales=[Locale('es'),Locale('pt','BR'),Locale('fr'),zh];

void main(){
  final fixtureRoot = Platform.environment['OCF_REGULAR_LOCALE_FIXTURES'];
  final files=<String,Uint8List>{};
  final bundle=Fixture(files);
  final loader=PersonalDraftLoader(bundle:bundle,receipts:{
    for(final tag in regularLocaleTags)
      tag:(sha256:regularLocalizedAssets['assets/personal/provisional/$tag.json']!,coreRevision:regularLocaleCoreRevision(tag))
  });
  setUpAll(() {
    if (fixtureRoot == null) return;
    for (final name in regularEnglishAssets.keys) {
      files[name] = File(name).readAsBytesSync();
    }
    for (final name in regularLocalizedAssets.keys) {
      files[name] = File('$fixtureRoot/$name').readAsBytesSync();
    }
  });
  test('all four locales: exact 59 guides, 235 prompt keys and 2556 events, 783 affirmations',() async {
    final english=await bundle.loadString('assets/personal/en-US.json');
    final timing=PersonalFunctionCatalog.decode(english);
    final details=await bundle.loadString('assets/catalog/function-guides.json');
    final guides=await RegularGuidePreview.load(bundle,details);
    final canonical=await loadPracticeCatalog(bundle:bundle);
    expect(canonical.lines,hasLength(783));
    for(final locale in locales){
      final tag=locale.toLanguageTag();
      final practice=await loadPracticeCatalog(locale:locale,bundle:bundle);
      expect(practice.lines.map((x)=>x['id']),canonical.lines.map((x)=>x['id']),reason:tag);
      final script=await loader.load(tag);
      final localized=script.matchTiming(timing);
      expect(localized.functions,hasLength(59),reason:tag);
      expect(localized.prompts,hasLength(235),reason:tag);
      expect(localized.functions.expand((x)=>x.narratedEvents),hasLength(2556),reason:tag);
      expect(script.unavailable,isEmpty);
      expect(guides.preparation(tag),isNotNull);
      for(final fn in localized.functions){ expect(guides.guide(fn.id,tag),isNotNull,reason:'$tag ${fn.id}'); }
      final choices=await loadRegularMorningCues({},locale,bundle:bundle);
      expect(choices.where((x)=>x.row['kind']=='function'),hasLength(62),reason:tag);
      expect(choices.where((x)=>x.row['kind']=='hplus'),hasLength(65),reason:tag);
      final display=await loadRegularMorningPresentation(locale,bundle:bundle,historicalDraft:(
        raw:await bundle.loadString('assets/practice/historical-morning-cues.json'),
        sha256:regularLocalizedAssets['assets/practice/historical-morning-cues.json']!,
        originalCatalogSha256:'27e7d4bc369e98f9f9d7cc3c3be5db8cee52463c3c7966921ee53e2e3e1dc0fb'
      ));
      expect(choices.every((x)=>display(x.row)!=null),isTrue,reason:tag);
      if(tag=='zh-Hans'){
        for(final x in choices){
          expect(display(x.row)!.text,startsWith('启动'));
          if(x.row['kind']=='hplus') expect(x.row['text'],startsWith('Plus'));
        }
        expect(guides.guide('OCF-EXP-007',tag)!.title,'能量球');
        expect(guides.guide('OCF-EXP-007',tag)!.cues,containsAll(['启动能量球','启动收回能量球']));
        expect(guides.preparation(tag)!.transcript,contains('启动十一状态接入通道开启'));
      }
    }
    final starter=await CustomFunctionStarter.fromAdmittedProjection(english,locale:'zh-Hans',admittedLoader:loader);
    expect(starter.sharedPromptKeys,isNotEmpty);
  }, skip: fixtureRoot == null);
  test('complete source candidate receipt all-or-nothing and exact script-specific locale', () async {
    const revision='967b03ac7e04be60c6eb8ba57dadd492bbe54829';
    final receipt={
      'schema':1,'channel':'github-preview','package':'org.ocfproject.ocf.preview',
      'status':'provisional-text','official_localized_audio_available':false,
      'locales':regularLocaleTags,'app_revision':revision,'version_name':'0.1.0-alpha.287','version_code':2287,
      'provenance':regularLocaleProvenance,'english':regularEnglishAssets,'localized':regularLocalizedAssets
    };
    final raw=Uint8List.fromList(utf8.encode('${jsonEncode(sorted(receipt))}\n'));
    final data={...files,regularLocaleReceiptPath:raw};
    Future<Map<String,String>?> native() async=>{'channel':'github-preview','package':'org.ocfproject.ocf.preview','appRevision':revision,'versionName':'0.1.0-alpha.287','versionCode':'2287','receiptSha256':sha(raw)};
    Future<RegularLocaleContent?> admit(Map<String,Uint8List> bytes,{bool enabled=true})=>resolveInstalledRegularLocales(enabled:enabled,platform:TargetPlatform.android,isWeb:false,expectedChannel:'github-preview',bundle:Fixture(bytes),readNative:native);
    final content=await admit(data);
    expect(content,isNotNull,reason:'All exact candidate readers must pass together');
    expect(content!.languageChoices,contains(OcfLanguage.simplifiedChinese));
    expect(await admit(data,enabled:false),isNull);
    expect(await admit({...data}..remove('assets/personal/provisional/zh-Hans.json')),isNull);
    expect(await admit({...data,'assets/practice/affirmations-fr.json':Uint8List.fromList([1,2,3])}),isNull);
    final previousRoot = Platform.environment['OCF_PREVIOUS_REGULAR_LOCALE_FIXTURES'];
    if (previousRoot != null) {
      final previousRaw = File('$previousRoot/$regularLocaleReceiptPath').readAsBytesSync();
      final previous = jsonDecode(utf8.decode(previousRaw)) as Map<String,Object?>;
      final previousBytes = <String,Uint8List>{...files, regularLocaleReceiptPath: previousRaw};
      for (final path in (previous['localized'] as Map).keys.cast<String>()) {
        previousBytes[path] = File('$previousRoot/$path').readAsBytesSync();
      }
      final rejected = await resolveInstalledRegularLocales(
        enabled:true,platform:TargetPlatform.linux,isWeb:false,expectedChannel:'github-linux-deb',
        bundle:Fixture(previousBytes),readNative:() async=> {
          'channel':previous['channel'] as String,'package':previous['package'] as String,
          'appRevision':previous['app_revision'] as String,'versionName':previous['version_name'] as String,
          'versionCode':'${previous['version_code']}','receiptSha256':sha(previousRaw),
      });
      expect(rejected,isNull,reason:'Actual prior three-regional-locale receipt cannot unlock four-locale product');
    }
    final choices=content.languageChoices.map((x)=>x.locale).whereType<Locale>();
    expect(OcfLanguage.resolveLocale([zh],choices),zh);
    expect(OcfLanguage.resolveLocale([const Locale.fromSubtags(languageCode:'zh',scriptCode:'Hant')],choices),const Locale('en'));
    expect(OcfLanguage.resolveLocale([const Locale('zh')],choices),const Locale('en'));
    expect(OcfLanguage.approvedChoices,[OcfLanguage.device,OcfLanguage.english]);
  }, skip: fixtureRoot == null);
}
