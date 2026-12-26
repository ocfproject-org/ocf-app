// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_audio_preference.dart';
import 'package:ocf_preview/official_function_guide.dart';
import 'package:ocf_preview/official_page.dart';
import 'package:ocf_preview/regular_guide_preview.dart';
import 'package:ocf_preview/regular_locale_pins.dart';

class _GuideBundle extends CachingAssetBundle {
  _GuideBundle(this.files);
  final Map<String, String> files;

  @override
  Future<ByteData> load(String key) async {
    final text = files[key];
    if (text == null) throw StateError(key);
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(text)));
  }
}

class _LocalTransfer extends OfficialTransfer {
  _LocalTransfer(this.file);
  final File file;
  OfficialAudio? requested;

  @override
  Future<File> temporary(
    Directory root,
    OfficialAudio asset, {
    OfficialRecordingFormat format = OfficialRecordingFormat.mp3,
    void Function(int, int)? progress,
  }) async {
    requested = asset;
    progress?.call(1, 1);
    return file;
  }
}

void main() {
  for (final (locale, localizedTitle, admitted) in const [
    (Locale('en'), null, true),
    (Locale('es'), 'Acceso a la energía', true),
    (Locale('pt', 'BR'), 'Acesso à energia', true),
    (Locale('fr'), 'Accès à l’énergie', true),
    (Locale.fromSubtags(languageCode:'zh',scriptCode:'Hans'), '获取能量', true),
    (Locale('es'), null, false),
  ]) {
    testWidgets('Actual Browse hands off the original asset and admitted title: $locale $admitted', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(480, 920));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final root = Directory.systemTemp.createTempSync('ocf-browse-title-');
      addTearDown(() => root.deleteSync(recursive: true));
      final engine = NativeEngine(independent: true);
      addTearDown(engine.dispose);
      final copy = lookupAppLocalizations(locale);
      final files = {
        for (final path in regularEnglishAssets.keys)
          path: File(path).readAsStringSync(),
        for (final path in regularLocalizedAssets.keys)
          if (path.startsWith('assets/catalog/'))
            path: File(path.endsWith('zh-Hans.json') ? 'localization/zh-hans-regular-payload/$path' : path.contains('/browse-cues-')
              ? path.replaceFirst('assets/catalog/function-locales-draft/',
                  'localization/browse-cue-drafts/')
              : path).readAsStringSync(),
      };
      final detail = files['assets/catalog/function-guides.json']!;
      final index = files['assets/catalog/documentation-index.json']!;
      File('${root.path}/catalog-cache/documentation-index.json')
        ..createSync(recursive: true)
        ..writeAsStringSync(index);
      final regular = (await tester.runAsync(
        () => RegularGuidePreview.load(_GuideBundle(files), detail),
      ))!;
      final guides = OfficialFunctionGuides.read(
        detail, regularGuides: admitted ? regular : null,
      );
      final fixture = File('${root.path}/synthetic-test.wav')
        ..writeAsBytesSync(File('assets/starter/stereo-reference.wav').readAsBytesSync());
      final transfer = _LocalTransfer(fixture);
      await tester.runAsync(
        () => OfficialAudioPreferenceStore(root).save(OfficialRecordingFormat.flac),
      );
      OfficialAudio? startedAsset;
      String? receivedTitle;
      var starts = 0;
      var presented = 0;
      await tester.pumpWidget(MaterialApp(
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: OfficialPage(
          library: ManagedLibrary(root),
          engine: engine,
          createTransfer: () => transfer,
          loadFunctionGuides: () async => guides,
          playVerifiedOfficial: (asset, path, _) {
            starts++;
            startedAsset = asset;
            expect(path, fixture.path);
          },
          onStarted: (_, _, {temporary, metadataToken}) =>
              fail('The presentation callback should own this handoff.'),
          onPresented: (asset, mode, {temporary, metadataToken, localizedTitle}) {
            presented++;
            expect(asset, same(startedAsset));
            expect(asset, same(transfer.requested));
            expect(asset.functionId, 'OCF-FND-001');
            expect(asset.locale, 'en-US');
            expect(asset.title, 'Access to Energy');
            expect(mode, 'Original recording');
            expect(temporary?.path, fixture.path);
            receivedTitle = localizedTitle;
          },
        ),
      ));

      Future<void> until(bool Function() ready) async {
        await tester.runAsync(() async {
          for (var i = 0; i < 160 && !ready(); i++) {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            await tester.pump(const Duration(milliseconds: 30));
          }
        });
        expect(ready(), isTrue);
      }

      Future<void> reveal(Finder target) async {
        for (var i = 0; i < 40 && target.hitTestable().evaluate().isEmpty; i++) {
          await tester.drag(find.byType(ListView).first, const Offset(0, -130));
          await tester.pumpAndSettle();
        }
        expect(target.hitTestable(), findsOneWidget);
      }

      final search = find.byType(TextFormField);
      await until(() => search.evaluate().isNotEmpty);
      await tester.enterText(search, 'OCF-FND-001');
      final display = find.widgetWithText(ListTile, localizedTitle ?? 'Access to Energy');
      await until(() => display.evaluate().isNotEmpty);
      await reveal(display);
      await tester.tap(display);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, localizedTitle ?? 'Access to Energy'), findsOneWidget);
      final play = find.widgetWithText(FilledButton, copy.tabPlay);
      await until(() => play.evaluate().length == 1 &&
          tester.widget<FilledButton>(play).onPressed != null);
      await reveal(play);
      await tester.tap(play);
      await until(() => presented == 1);
      expect(starts, 1);
      expect(receivedTitle, localizedTitle);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }, skip: Platform.environment['OCF_TEST_NATIVE_LAYOUT'] != '1');
  }
}
