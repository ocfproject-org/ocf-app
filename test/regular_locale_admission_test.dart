// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/historical_morning_display.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/language_store.dart';
import 'package:ocf_preview/listening_help.dart';
import 'package:ocf_preview/official_function_guide.dart';
import 'package:ocf_preview/regular_function_transcript.dart';
import 'package:ocf_preview/morning_cue_catalog.dart';
import 'package:ocf_preview/personal_draft_catalog.dart';
import 'package:ocf_preview/personal_plan.dart';
import 'package:ocf_preview/practice_reader.dart';
import 'package:ocf_preview/regular_guide_preview.dart';
import 'package:ocf_preview/regular_locale_admission.dart';
import 'package:ocf_preview/regular_locale_pins.dart';
import 'package:ocf_preview/regular_morning_cues.dart';
import 'package:ocf_preview/web_backup.dart';

String _hash(String value) => sha256.convert(utf8.encode(value)).toString();
Object? _ordered(Object? value) => switch (value) {
  Map<String, Object?> map => SplayTreeMap<String, Object?>.from(
    map.map((key, value) => MapEntry(key, _ordered(value))),
  ),
  List<Object?> list => list.map(_ordered).toList(),
  _ => value,
};

class _Bundle extends CachingAssetBundle {
  _Bundle(this.files);
  final Map<String, String> files;
  final loads = <String, int>{};
  @override
  Future<ByteData> load(String key) async {
    loads.update(key, (count) => count + 1, ifAbsent: () => 1);
    if (!files.containsKey(key)) throw FormatException('Missing fixture: $key');
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(files[key]!)));
  }
}

class _DelayedDraftLoader extends PersonalDraftLoader {
  const _DelayedDraftLoader(this.pending);
  final Future<PersonalDraftCatalog> pending;
  @override
  Future<PersonalDraftCatalog> load(String locale) => pending;
}

class _Fixture {
  _Fixture({required this.channel}) {
    final assets = {...regularEnglishAssets, ...regularLocalizedAssets};
    files = {for (final path in assets.keys) path: 'synthetic:$path'};
    final canonical = File('assets/practice/affirmations.json').readAsStringSync();
    files['assets/practice/affirmations.json'] = canonical;
    final root = jsonDecode(canonical) as JsonObject;
    for (final tag in regularLocaleTags) {
      files['assets/practice/affirmations-$tag.json'] = jsonEncode({
        'schema': 1,
        'locale': tag,
        'sourceSha256': root['sourceSha256'],
        'entries': {
          for (final row in (root['lines'] as List).cast<JsonObject>())
            row['id'] as String: '$tag synthetic ${row['id']}',
        },
      });
    }
    final timingRaw = File('assets/personal/en-US.json').readAsStringSync();
    files['assets/personal/en-US.json'] = timingRaw;
    final timing = PersonalFunctionCatalog.decode(timingRaw);
    final plan = timing.functions.first;
    for (final tag in regularLocaleTags) {
      files['assets/personal/provisional/$tag.json'] = jsonEncode({
        'schema': 'ocf-app-personal-script-draft/v1',
        'locale': tag,
        'core_revision': regularLocaleCoreRevision(tag),
        'status': 'provisional',
        'production_authorized': false,
        'official_audio_available': false,
        'functions': [
          {
            'id': plan.id,
            'title': '$tag synthetic',
            'status': 'ready-for-text-preview',
            'events': [
              for (final event in plan.narratedEvents)
                {
                  'event': event.id,
                  'section': event.section,
                  'key': event.key,
                  'locale': tag,
                  'text': '$tag synthetic ${event.key}',
                  'revision': _hash('$tag synthetic ${event.key}'),
                },
            ],
          },
        ],
      });
    }
    english = {
      for (final path in regularEnglishAssets.keys) path: _hash(files[path]!),
    };
    localized = {
      for (final path in regularLocalizedAssets.keys) path: _hash(files[path]!),
    };
    final package = switch (channel) {
      'play' || 'fdroid' => 'org.ocfproject.ocf',
      'github-linux-deb' => 'ocf-preview',
      'github-windows-preview' => 'ocf_preview.exe',
      'apple-ios-preview' || 'apple-macos-preview' => 'org.ocfproject.ocfPreview',
      'apple-ios-production' || 'apple-macos-production' => 'org.ocfproject.ocf',
      _ => 'org.ocfproject.ocf.preview',
    };
    final code = channel == 'play' ? 23 : channel.startsWith('apple-') ? 248 : 2248;
    final version = channel == 'play' ? '0.1.0-alpha.248.1' : '0.1.0-alpha.248';
    final expected = {
      'schema': 1,
      'channel': channel,
      'package': package,
      'status': 'provisional-text',
      'official_localized_audio_available': false,
      'locales': regularLocaleTags,
      'app_revision': 'a' * 40,
      'version_name': version,
      'version_code': code,
      'provenance': regularLocaleProvenance,
      'english': english,
      'localized': localized,
    };
    files[regularLocaleReceiptPath] = '${jsonEncode(_ordered(expected))}\n';
    native = {
      'channel': channel,
      'package': package,
      'appRevision': 'a' * 40,
      'versionName': version,
      'versionCode': '$code',
      'receiptSha256': _hash(files[regularLocaleReceiptPath]!),
    };
  }
  final String channel;
  late final Map<String, String> english, localized, native, files;

  Future<AssetBundle?> verify({
    bool enabled = true,
    TargetPlatform platform = TargetPlatform.android,
    bool web = false,
    String? expectedChannel,
  }) => verifyRegularLocaleAssets(
    enabled: enabled,
    platform: platform,
    isWeb: web,
    expectedChannel: expectedChannel ?? channel,
    bundle: _Bundle(files),
    readNative: () async => native,
    english: english,
    localized: localized,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('exact installed channel and complete pair admit all fixture bytes', () async {
    for (final channel in ['github-preview', 'play', 'fdroid']) {
      final fixture = _Fixture(channel: channel);
      final admitted = await fixture.verify();
      expect(admitted, isNotNull, reason: channel);
      final bundle = admitted!;
      // The same admitted immutable asset reader feeds actual practice and
      // personal recording plan models, not an English-text substitution.
      final en = await loadPracticeCatalog(bundle: bundle);
      final timing = PersonalFunctionCatalog.decode(
        await bundle.loadString('assets/personal/en-US.json'),
      );
      final original = timing.functions.first;
      for (final locale in const [Locale('es'), Locale('pt', 'BR'), Locale('fr'), Locale.fromSubtags(languageCode:'zh',scriptCode:'Hans')]) {
        final tag = locale.toLanguageTag();
        final catalog = await loadPracticeCatalog(locale: locale, bundle: bundle);
        expect(catalog.lines.map((line) => line['id']), en.lines.map((line) => line['id']));
        final id = catalog.lines.first['id'] as String;
        expect(
          morningAffirmationScript({
            'favorites': [id, 'local:custom'],
            'custom': [{'id': 'local:custom', 'category': 'calm', 'text': 'My wording'}],
          }, catalog),
          '$tag synthetic $id\n\nMy wording',
        );
        final plan = await PersonalDraftLoader(
          bundle: bundle,
          receipts: {
            tag: (sha256: fixture.localized['assets/personal/provisional/$tag.json']!,
                  coreRevision: regularLocaleCoreRevision(tag)),
          },
        ).load(tag);
        final localized = plan.matchTiming(timing, requestedId: original.id);
        expect(localized.functions.single.id, original.id);
        expect(localized.functions.single.narratedEvents.map((event) => event.id),
               original.narratedEvents.map((event) => event.id));
        expect(localized.prompts.values.every((prompt) => prompt.text.startsWith('$tag synthetic ')), isTrue);
      }
      final raw = await bundle.loadString('assets/practice/affirmations-es.json');
      fixture.files['assets/practice/affirmations-es.json'] = 'mutated after verification';
      expect(await bundle.loadString('assets/practice/affirmations-es.json'), raw);
    }
  });

  test('no channel substitution, native marker absence or platform fallback', () async {
    final fixture = _Fixture(channel: 'github-preview');
    expect(await fixture.verify(enabled: false), isNull);
    expect(await fixture.verify(platform: TargetPlatform.linux), isNull);
    expect(await fixture.verify(web: true), isNull);
    expect(await fixture.verify(expectedChannel: 'play'), isNull);
    for (final key in fixture.native.keys.toList()) {
      final original = fixture.native.remove(key)!;
      expect(await fixture.verify(), isNull, reason: key);
      fixture.native[key] = original;
    }
    fixture.native['package'] = 'org.ocfproject.ocf.labs';
    expect(await fixture.verify(), isNull);
  });

  test('F-Droid native receipt is distinct from same-package Play and Preview', () async {
    final fdroid = _Fixture(channel: 'fdroid');
    final play = _Fixture(channel: 'play');
    expect(await fdroid.verify(), isNotNull);
    expect(await fdroid.verify(expectedChannel: 'play'), isNull);
    expect(await fdroid.verify(expectedChannel: 'github-preview'), isNull);
    expect(await play.verify(expectedChannel: 'fdroid'), isNull);
  });

  test('desktop native channels admit only their own paired native receipt', () async {
    for (final (platform, channel) in [
      (TargetPlatform.linux, 'github-linux-deb'),
      (TargetPlatform.windows, 'github-windows-preview'),
    ]) {
      final fixture = _Fixture(channel: channel);
      expect(await fixture.verify(platform: platform), isNotNull);
      expect(await fixture.verify(), isNull);
      expect(await fixture.verify(platform: TargetPlatform.macOS), isNull);
      expect(await fixture.verify(platform: TargetPlatform.iOS), isNull);
      expect(await fixture.verify(platform: platform, web: true), isNull);
      expect(await fixture.verify(platform: platform, enabled: false), isNull);
      final other = platform == TargetPlatform.linux
          ? TargetPlatform.windows : TargetPlatform.linux;
      expect(await fixture.verify(platform: other), isNull);
      fixture.native['receiptSha256'] = '0' * 64;
      expect(await fixture.verify(platform: platform), isNull);
    }
  });

  test('Apple native channels require their exact platform, bundle and build', () async {
    for (final (platform, channel) in [
      (TargetPlatform.macOS, 'apple-macos-preview'),
      (TargetPlatform.iOS, 'apple-ios-preview'),
      (TargetPlatform.iOS, 'apple-ios-production'),
      (TargetPlatform.macOS, 'apple-macos-production'),
    ]) {
      final fixture = _Fixture(channel: channel);
      expect(await fixture.verify(platform: platform), isNotNull);
      final other = platform == TargetPlatform.macOS
          ? TargetPlatform.iOS : TargetPlatform.macOS;
      expect(await fixture.verify(platform: other), isNull);
      expect(await fixture.verify(platform: TargetPlatform.android), isNull);
      expect(await fixture.verify(platform: TargetPlatform.linux), isNull);
      expect(await fixture.verify(platform: platform, web: true), isNull);
      expect(await fixture.verify(platform: platform, enabled: false), isNull);
      fixture.native['package'] = 'org.ocfproject.ocfPreview.other';
      expect(await fixture.verify(platform: platform), isNull);
      fixture.native['package'] = channel.endsWith('-production') ? 'org.ocfproject.ocfPreview' : 'org.ocfproject.ocf';
      expect(await fixture.verify(platform: platform), isNull);
      fixture.native['package'] = channel.endsWith('-production') ? 'org.ocfproject.ocf' : 'org.ocfproject.ocfPreview';
      fixture.native['versionCode'] = '249';
      expect(await fixture.verify(platform: platform), isNull);
    }
  });

  test('missing, corrupt or partial data fails atomically, even with valid native proof', () async {
    final fixture = _Fixture(channel: 'play');
    for (final path in [...regularEnglishAssets.keys, ...regularLocalizedAssets.keys, regularLocaleReceiptPath]) {
      final original = fixture.files.remove(path)!;
      expect(await fixture.verify(), isNull, reason: path);
      fixture.files[path] = 'corrupt';
      expect(await fixture.verify(), isNull, reason: path);
      fixture.files[path] = original;
    }
    fixture.localized.remove('assets/practice/historical-morning-cues.json');
    expect(await fixture.verify(), isNull);
  });

  test('actual pinned provisional guide and historical display preserve originals', () async {
    final files = {
      for (final path in regularEnglishAssets.keys) path: File(path).readAsStringSync(),
      for (final path in regularLocalizedAssets.keys)
        if (path.startsWith('assets/catalog/'))
          path: File(path.endsWith('zh-Hans.json') ? 'localization/zh-hans-regular-payload/$path' : path.contains('/browse-cues-')
            ? path.replaceFirst('assets/catalog/function-locales-draft/', 'localization/browse-cue-drafts/')
            : path).readAsStringSync(),
    };
    final guides = await RegularGuidePreview.load(
      _Bundle(files), files['assets/catalog/function-guides.json']!,
    );
    expect(guides.displayCue('OCF-CMD-FND-001-PRIMARY', 'es'), 'Activa tu energía');
    expect(guides.displayCue('OCF-CMD-FND-001-PRIMARY', 'pt-BR'), 'Ative a energização');
    expect(guides.preparation('es')?.title, 'Aprendizaje de preparación');
    expect(guides.preparation('pt-BR')?.title, 'Aprendizado de preparação');
    expect(guides.guide('OCF-FND-001', 'en-US'), isNull);
    expect(guides.displayCue('OCF-CMD-FND-001-PRIMARY', 'en-US'), isNull);

    final raw = File('localization/zh-hans-regular-payload/assets/practice/historical-morning-cues.json').readAsStringSync();
    final original = parseMorningCues(files['assets/practice/morning-cues.json']!, const {});
    final row = original.firstWhere((choice) => choice.row['kind'] == 'hplus').row;
    final saved = jsonEncode(row);
    for (final tag in regularLocaleTags) {
      final presentation = historicalMorningDisplay(
        raw,
        locale: tag,
        payloadSha256: regularLocalizedAssets['assets/practice/historical-morning-cues.json']!,
        originalCatalogSha256: '27e7d4bc369e98f9f9d7cc3c3be5db8cee52463c3c7966921ee53e2e3e1dc0fb',
        originals: original,
      );
      expect(presentation(row)?.text, startsWith(const {'es': 'Activa: ', 'pt-BR': 'Ative: ', 'fr': 'Active : ', 'zh-Hans': '启动'}[tag]!));
      expect(presentation(row)?.label, contains(row['text']));
      expect(presentation({...row, 'text': 'my changed text'}), isNull);
      expect(presentation({'kind': 'custom', 'text': row['text']}), isNull);
      expect(jsonEncode(row), saved);
    }
  });

  for (final locale in const [Locale('es'), Locale('pt', 'BR'), Locale('fr'), Locale.fromSubtags(languageCode:'zh',scriptCode:'Hans'), Locale('en')]) {
    final tag = locale.toLanguageTag();
    final copy = lookupAppLocalizations(locale);

    Widget app(Widget page) => MaterialApp(
      locale: locale,
      localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: page,
    );

    testWidgets('actual guide report follows resolved content: $tag', (t) async {
      final files = {
        for (final path in regularEnglishAssets.keys) path: File(path).readAsStringSync(),
        for (final path in regularLocalizedAssets.keys)
          if (path.startsWith('assets/catalog/'))
            path: File(path.endsWith('zh-Hans.json') ? 'localization/zh-hans-regular-payload/$path' : path.contains('/browse-cues-')
              ? path.replaceFirst('assets/catalog/function-locales-draft/', 'localization/browse-cue-drafts/')
              : path).readAsStringSync(),
      };
      final detail = files['assets/catalog/function-guides.json']!;
      final regular = await t.runAsync(() =>
        RegularGuidePreview.load(_Bundle(files), detail));
      expect(regular, isNotNull);
      for (final admitted in [false, true]) {
        for (final id in <String?>[null, 'OCF-FND-001']) {
          await t.pumpWidget(const SizedBox.shrink());
          await t.pumpWidget(app(OfficialFunctionGuidePage(
            content: OfficialFunctionGuides.read(detail, regularGuides: admitted ? regular : null),
            id: id,
            preparationId: 'preparation-learning',
            hasRecording: const {},
          )));
          await t.pumpAndSettle();
          final report = find.text(copy.translationReportReport);
          if (!admitted || tag == 'en') {
            expect(report, findsNothing);
          } else {
            expect(report, findsOneWidget);
            await t.tap(report);
            await t.pumpAndSettle();
            expect(find.textContaining(id == null ? 'function-guide-index' : 'OCF-FND-001', findRichText: true), findsOneWidget);
          }
        }
      }
    });

    testWidgets('Help directory report follows actual resolved translation: $tag', (t) async {
      final raw = File('assets/help/listening-help.json').readAsStringSync();
      final localized = tag == 'en'
          ? ''
          : File('assets/help/listening-help-$tag.json').readAsStringSync();
      final report = find.text(copy.translationReportReport);
      for (final (admitted, valid) in [(false, true), (true, false), (true, true)]) {
        await t.pumpWidget(const SizedBox.shrink());
        await t.pumpWidget(app(ListeningHelpPage(
          load: () async => ListeningHelp.parse(raw),
          loadReference: (_) async => valid ? localized : '{}',
          regularLocaleAvailable: admitted,
        )));
        await t.pumpAndSettle();
        if (!admitted || !valid || tag == 'en') {
          expect(report, findsNothing);
        } else {
          expect(report, findsOneWidget);
          await t.tap(report);
          await t.pumpAndSettle();
          expect(find.textContaining('listening-help', findRichText: true), findsOneWidget);
          await t.tap(find.byType(BackButton));
          await t.pumpAndSettle();
          expect(report, findsOneWidget);
          await t.enterText(find.byType(TextField), 'query');
          await t.pumpAndSettle();
          expect(report, findsNothing);
        }
      }
    });

    testWidgets('actual Help article report requires admitted matching locale: $tag', (t) async {
      final raw = File('assets/help/listening-help.json').readAsStringSync();
      for (final admitted in [false, true]) {
        await t.pumpWidget(const SizedBox.shrink());
        await t.pumpWidget(app(ListeningHelpPage(
          load: () async => ListeningHelp.parse(raw),
          regularLocaleAvailable: admitted,
        )));
        await t.pumpAndSettle();
        final article = find.text(copy.languageLabel);
        if (!admitted) {
          expect(article, findsNothing);
          continue;
        }
        await t.tap(article);
        await t.pumpAndSettle();
        expect(find.text(copy.regularLanguageHelp), findsOneWidget);
        final report = find.text(copy.translationReportReport);
        if (tag == 'en') {
          expect(report, findsNothing);
        } else {
          expect(report, findsOneWidget);
          await t.tap(report);
          await t.pumpAndSettle();
          expect(find.textContaining('app-language-help', findRichText: true), findsOneWidget);
        }
      }
    });

    if (tag != 'en') {
      testWidgets('reading script report appears after valid load only: $tag', (t) async {
        final fixture = _Fixture(channel: 'play');
        final timing = PersonalFunctionCatalog.decode(
          fixture.files['assets/personal/en-US.json']!,
        );
        final original = timing.functions.first;
        final bundle = (await t.runAsync(fixture.verify))!;
        final loader = PersonalDraftLoader(
          bundle: bundle,
          receipts: {
            tag: (sha256: fixture.localized['assets/personal/provisional/$tag.json']!,
                  coreRevision: regularLocaleCoreRevision(tag)),
          },
        );
        final report = find.text(copy.translationReportReport);
        Future<void> show(PersonalDraftLoader selected, String requestedTag) async {
          await t.pumpWidget(const SizedBox.shrink());
          await t.pumpWidget(app(RegularFunctionTranscriptPage(
            id: original.id,
            title: original.title,
            locale: requestedTag,
            loader: selected,
          )));
        }

        await show(const PersonalDraftLoader(receipts: {}), tag);
        await t.pumpAndSettle();
        expect(report, findsNothing);
        await show(loader, tag == 'es' ? 'pt-BR' : 'es');
        await t.pumpAndSettle();
        expect(report, findsNothing);
        final pending = Completer<PersonalDraftCatalog>();
        await show(_DelayedDraftLoader(pending.future), tag);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(report, findsNothing);
        final resolved = (await t.runAsync(() => loader.load(tag)))!;
        pending.complete(resolved);
        await t.pumpAndSettle();
        final events = resolved.require(original.id).events;
        expect(
          events.map((event) => (event.id, event.section, event.prompt.key)),
          original.narratedEvents.map((event) => (event.id, event.section, event.key)),
        );
        final reader = find.byType(SelectableText);
        expect(reader, findsOneWidget);
        expect(
          t.widget<SelectableText>(reader).data,
          original.narratedEvents
              .map((event) => '$tag synthetic ${event.key}')
              .join('\n\n'),
        );
        expect(report, findsOneWidget);
        await t.tap(report);
        await t.pumpAndSettle();
        expect(find.textContaining('reading-script', findRichText: true), findsOneWidget);
      });
    }
  }

  final directory = Platform.environment['OCF_REGULAR_LOCALE_FIXTURES'];
  test('ordinary morning admission reuses verified projections and preserves all locale displays', () async {
    final files = <String, String>{
      morningEnglishPath: File(morningEnglishPath).readAsStringSync(),
      for (final tag in regularLocaleTags)
        'assets/practice/morning-cues-$tag.json': File('$directory/assets/practice/morning-cues-$tag.json').readAsStringSync(),
    };
    const historicalPath = 'assets/practice/historical-morning-cues.json';
    final historical = (
      raw: File('$directory/$historicalPath').readAsStringSync(),
      sha256: regularLocalizedAssets[historicalPath]!,
      originalCatalogSha256: '27e7d4bc369e98f9f9d7cc3c3be5db8cee52463c3c7966921ee53e2e3e1dc0fb',
    );
    final bundle = _Bundle(files);
    final batch = await loadRegularMorningAdmissions(bundle: bundle, historicalDraft: historical);
    expect(batch.keys, orderedEquals(regularLocaleTags));
    expect(bundle.loads, {for (final path in files.keys) path: 1});
    final originals = parseMorningCues(files[morningEnglishPath]!, const {});
    for (final tag in regularLocaleTags) {
      final locale = OcfLanguage.values.singleWhere((value) => value.locale?.toLanguageTag() == tag).locale!;
      final singleBundle = _Bundle(files);
      final expected = await loadRegularMorningCues(const {}, locale, bundle: singleBundle);
      final single = await loadRegularMorningPresentation(locale, bundle: singleBundle, historicalDraft: historical);
      expect(batch[tag]!.choices.map((choice) => jsonEncode(choice.row)), orderedEquals(expected.map((choice) => jsonEncode(choice.row))));
      expect(batch[tag]!.choices.map((choice) => (choice.title, choice.text, choice.group)), orderedEquals(expected.map((choice) => (choice.title, choice.text, choice.group))));
      for (final row in [
        ...originals,
        for (final verified in batch.values) ...verified.choices,
      ]) {
        expect(batch[tag]!.presentation(row.row), single(row.row));
      }
    }
    final corrupt = {...files, 'assets/practice/morning-cues-es.json': '{}'};
    await expectLater(loadRegularMorningAdmissions(bundle: _Bundle(corrupt), historicalDraft: historical), throwsFormatException);
  }, skip: directory == null ? 'Supply the exact admitted staged payload.' : false);

  test('actual full ordinary pair admits all 59 personal scripts and 783 affirmations for all nine channels', () async {
    final files = <String, String>{
      for (final path in regularEnglishAssets.keys) path: File(path).readAsStringSync(),
      for (final path in regularLocalizedAssets.keys) path: File('$directory/$path').readAsStringSync(),
    };
    final timing = PersonalFunctionCatalog.decode(files['assets/personal/en-US.json']!);
    for (final (platform, channel, package) in [
      (TargetPlatform.android, 'github-preview', 'org.ocfproject.ocf.preview'),
      (TargetPlatform.android, 'play', 'org.ocfproject.ocf'),
      (TargetPlatform.android, 'fdroid', 'org.ocfproject.ocf'),
      (TargetPlatform.linux, 'github-linux-deb', 'ocf-preview'),
      (TargetPlatform.windows, 'github-windows-preview', 'ocf_preview.exe'),
      (TargetPlatform.macOS, 'apple-macos-preview', 'org.ocfproject.ocfPreview'),
      (TargetPlatform.iOS, 'apple-ios-preview', 'org.ocfproject.ocfPreview'),
      (TargetPlatform.iOS, 'apple-ios-production', 'org.ocfproject.ocf'),
      (TargetPlatform.macOS, 'apple-macos-production', 'org.ocfproject.ocf'),
    ]) {
      final code = channel == 'play' ? 23 : channel.startsWith('apple-') ? 248 : 2248;
      final version = channel == 'play' ? '0.1.0-alpha.248.1' : '0.1.0-alpha.248';
      final expected = {
        'schema': 1, 'channel': channel, 'package': package, 'status': 'provisional-text',
        'official_localized_audio_available': false, 'locales': regularLocaleTags,
        'app_revision': 'a' * 40, 'version_name': version, 'version_code': code,
        'provenance': regularLocaleProvenance, 'english': regularEnglishAssets,
        'localized': regularLocalizedAssets,
      };
      final marker = '${jsonEncode(_ordered(expected))}\n';
      files[regularLocaleReceiptPath] = marker;
      final content = await resolveInstalledRegularLocales(
        enabled: true, platform: platform, isWeb: false,
        expectedChannel: channel, bundle: _Bundle(files),
        readNative: () async => {
          'channel': channel, 'package': package, 'appRevision': 'a' * 40,
          'versionName': version, 'versionCode': '$code', 'receiptSha256': _hash(marker),
        },
      );
      expect(content, isNotNull);
      expect(content!.languageChoices, OcfLanguage.values);
      final supported = content.languageChoices.map((e)=>e.locale).whereType<Locale>();
      expect(OcfLanguage.resolveLocale([const Locale.fromSubtags(languageCode:'zh',scriptCode:'Hans')],supported), const Locale.fromSubtags(languageCode:'zh',scriptCode:'Hans'));
      expect(OcfLanguage.resolveLocale([const Locale('zh','CN')],supported), const Locale.fromSubtags(languageCode:'zh',scriptCode:'Hans'));
      expect(OcfLanguage.resolveLocale([const Locale('zh','SG')],supported), const Locale.fromSubtags(languageCode:'zh',scriptCode:'Hans'));
      expect(OcfLanguage.resolveLocale([const Locale('zh','TW'),const Locale('es','MX')],supported), const Locale('es'));
      expect(OcfLanguage.resolveLocale([const Locale('zh','HK')],supported), const Locale('en'));
      expect(OcfLanguage.resolveLocale([const Locale.fromSubtags(languageCode:'zh',scriptCode:'Hant')],supported), const Locale('en'));
      for (final locale in const [Locale('es'), Locale('pt', 'BR'), Locale('fr'), Locale.fromSubtags(languageCode:'zh',scriptCode:'Hans')]) {
        expect((await content.practice(locale)).lines, hasLength(783));
        final tag = locale.toLanguageTag();
        final draft = await content.transcript(tag);
        expect(draft.functions.keys.toSet(), timing.functions.map((p) => p.id).toSet());
        expect(draft.functions, hasLength(59));
        for (final plan in timing.functions) {
          final events = draft.require(plan.id).events;
          expect(
            events.map((event) => (event.id, event.section, event.prompt.key)),
            plan.narratedEvents.map((event) => (event.id, event.section, event.key)),
          );
          expect(events.every((event) =>
              event.prompt.locale == tag && event.prompt.text.trim().isNotEmpty), isTrue);
        }
        final rows = await content.morning(const {}, locale);
        expect(rows, hasLength(127));
        final present = await content.presentation(locale);
        expect(rows.every((row) => present(row.row) != null), isTrue);
      }
    }
  }, skip: directory == null ? 'Supply the exact admitted staged payload.' : false);

  // Unlike the synthetic model and eight-channel compatibility fixtures above,
  // this reader consumes the actual ordinary staging receipt and exact assets.
  // Native identity is injected only for the source fixture; no installed
  // package or physical audio is asserted by this widget test.
  for (final locale in const [Locale('es'), Locale('pt', 'BR'), Locale('fr'), Locale.fromSubtags(languageCode:'zh',scriptCode:'Hans')]) {
    final tag = locale.toLanguageTag();
    testWidgets('actual staged Function reader renders the complete script: $tag', (t) async {
      final path = directory!;
      final files = <String, String>{
        for (final asset in regularEnglishAssets.keys) asset: File(asset).readAsStringSync(),
        for (final asset in regularLocalizedAssets.keys)
          asset: File('$path/$asset').readAsStringSync(),
        regularLocaleReceiptPath: File('$path/$regularLocaleReceiptPath').readAsStringSync(),
      };
      final marker = files[regularLocaleReceiptPath]!;
      final metadata = jsonDecode(marker) as Map<String, Object?>;
      final git = Process.runSync('git', ['rev-parse', 'HEAD']);
      expect(git.exitCode, 0);
      final revision = (git.stdout as String).trim();
      expect(metadata['app_revision'], revision);
      final channel = metadata['channel'] as String;
      final platform = switch (channel) {
        'github-preview' || 'play' || 'fdroid' => TargetPlatform.android,
        'github-linux-deb' => TargetPlatform.linux,
        'github-windows-preview' => TargetPlatform.windows,
        'apple-ios-preview' || 'apple-ios-production' => TargetPlatform.iOS,
        'apple-macos-preview' || 'apple-macos-production' => TargetPlatform.macOS,
        _ => throw FormatException('Unexpected staged channel: $channel'),
      };
      final content = await t.runAsync(() => resolveInstalledRegularLocales(
        enabled: true, platform: platform, isWeb: false,
        expectedChannel: channel, bundle: _Bundle(files),
        readNative: () async => {
          'channel': channel,
          'package': metadata['package'] as String,
          'appRevision': revision,
          'versionName': metadata['version_name'] as String,
          'versionCode': (metadata['version_code'] as int).toString(),
          'receiptSha256': _hash(marker),
        },
      ));
      expect(content, isNotNull);
      final timing = PersonalFunctionCatalog.decode(files['assets/personal/en-US.json']!);
      final original = timing.functions.firstWhere((p) => p.id == 'OCF-EXP-005');
      final admitted = content!;
      final draft = (await t.runAsync(() => admitted.transcript(tag)))!;
      final script = draft.require(original.id);
      expect(
        script.events.map((event) => (event.id, event.section, event.prompt.key)),
        original.narratedEvents.map((event) => (event.id, event.section, event.key)),
      );
      expect(script.events.every((event) =>
          event.prompt.locale == tag && event.prompt.text.trim().isNotEmpty), isTrue);
      await t.pumpWidget(MaterialApp(
        locale: locale,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: RegularFunctionTranscriptPage(
          id: original.id, title: script.title, locale: tag, loader: admitted.personal,
        ),
      ));
      await t.pumpAndSettle();
      final reader = find.byType(SelectableText);
      expect(reader, findsOneWidget);
      expect(t.widget<SelectableText>(reader).data,
          script.events.map((event) => event.prompt.text).join('\n\n'));
      expect(t.takeException(), isNull);
    }, skip: directory == null);
  }
}
