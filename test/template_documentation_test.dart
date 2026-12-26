// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/appearance.dart';
import 'package:ocf_preview/custom_function_authoring_page.dart';
import 'package:ocf_preview/custom_function_starter.dart';
import 'package:ocf_preview/focus_journey.dart';
import 'package:ocf_preview/focus_journey_setup.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/custom_function_copy.dart';
import 'package:ocf_preview/l10n/focus_journey_copy.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/engine.dart' show NoiseColor;
import 'package:ocf_preview/mix_panel.dart';
import 'package:ocf_preview/official_focus_beds.dart';
import 'package:ocf_preview/template_preparation.dart';
import 'package:ocf_preview/timeline.dart';

final _captureDirectory = Platform.environment['OCF_TEMPLATE_CAPTURE_DIR'];

Future<void> _fonts(WidgetTester tester) async {
  if (_captureDirectory == null) return;
  await tester.runAsync(() async {
    final font = File(Platform.environment['OCF_TEMPLATE_CAPTURE_FONT']!);
    final loader = FontLoader('Roboto')
      ..addFont(font.readAsBytes().then(ByteData.sublistView));
    await loader.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(
        File('${font.parent.path}/MaterialIcons-Regular.otf')
            .readAsBytes()
            .then(ByteData.sublistView),
      );
    await icons.load();
    final fallback = FontLoader('CaptureFallback')
      ..addFont(
        File(Platform.environment['OCF_TEMPLATE_CAPTURE_FALLBACK_FONT']!)
            .readAsBytes()
            .then(ByteData.sublistView),
      );
    await fallback.load();
  });
}

Widget _host(GlobalKey boundary, Widget child, Brightness brightness) {
  final theme = ocfTheme(brightness);
  return RepaintBoundary(
    key: boundary,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: _captureDirectory == null
          ? theme
          : theme.copyWith(
              textTheme: theme.textTheme.apply(
                fontFamily: 'Roboto',
                fontFamilyFallback: ['CaptureFallback'],
              ),
            ),
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: child,
    ),
  );
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  if (_captureDirectory == null) return;
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!
        .buffer
        .asUint8List();
    await File('$_captureDirectory/$name.png').writeAsBytes(bytes, flush: true);
    image.dispose();
  });
}

Future<void> _tap(WidgetTester t, Finder target) async {
  await t.ensureVisible(target);
  await t.tap(target);
  await t.pumpAndSettle();
}

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final words = CustomFunctionCopy(en);
  final starter = CustomFunctionStarter.fromBundledCatalog(
    File('assets/personal/en-US.json').readAsStringSync(),
  );
  final catalog = FocusJourneyBedCatalog(
    OfficialFocusBed.decode(
      File('assets/focus/official-beds.json').readAsStringSync(),
    ),
  );
  for (final theme in Brightness.values) {
    testWidgets('actual managed mix shared source controls ($theme)', (
      t,
    ) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(520, 1450);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      await _fonts(t);
      final root = Directory.systemTemp.createTempSync('ocf-docs-mix-chooser-');
      addTearDown(() => root.deleteSync(recursive: true));
      final media = [
        LocalAudio('a' * 64, 'wav', 'Sample ambience', MediaRole.ambience, 2),
        LocalAudio('b' * 64, 'wav', 'Sample Focus bed', MediaRole.signalBed, 2),
        LocalAudio('c' * 64, 'wav', 'Sample narration', MediaRole.narration, 2),
      ];
      final draft = MixDraft()..noise = NoiseColor.pink;
      for (final (i, item) in media.indexed) {
        draft.files[i] = item.key;
      }
      final boundary = GlobalKey();
      await t.pumpWidget(
        _host(
          boundary,
          Scaffold(
            appBar: AppBar(title: Text(en.tabCreate)),
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: MixPanel(
                media: media,
                draft: draft,
                active: false,
                onSave: null,
                library: ManagedLibrary(root),
              ),
            ),
          ),
          theme,
        ),
      );
      await t.pumpAndSettle();
      expect(find.text(en.audioSourceChooseFile), findsNWidgets(3));
      expect(find.text(en.audioSourceLibrary), findsAtLeastNWidgets(3));
      expect(find.text(en.audioSourcePresets), findsAtLeastNWidgets(2));
      expect(find.text('Sample ambience'), findsOneWidget);
      expect(t.takeException(), isNull);
      await _capture(t, boundary, 'mix-source-chooser-widget-${theme.name}');
    });
    testWidgets(
      'actual custom function authoring and standard block review ($theme)',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(520, 1450);
        addTearDown(t.view.resetDevicePixelRatio);
        addTearDown(t.view.resetPhysicalSize);
        await _fonts(t);
        final boundary = GlobalKey();
        await t.pumpWidget(
          _host(
            boundary,
            CustomFunctionAuthoringPage(
              starter: starter,
              copy: words.authoring,
              sectionLabel: words.section,
              takeReadinessLabel: en.pfReadyCount,
              onSave: (_) async {},
            ),
            theme,
          ),
        );
        for (final (key, value) in [
          ('name', 'Sample custom function'),
          ('description', 'An independently authored practice example.'),
          ('slot.opener', 'Welcome. Settle comfortably before beginning.'),
          ('slot.body', 'Pause and notice how you feel.'),
          ('slot.closer', 'Return your attention to your surroundings.'),
        ]) {
          final field = find.byKey(ValueKey(key));
          await t.ensureVisible(field);
          await t.enterText(field, value);
        }
        await _tap(t, find.text(en.cfAddCue));
        for (final (key, value) in [
          ('role', 'Practice reminder'),
          ('display', 'MY REMINDER'),
          ('spoken', 'My reminder'),
        ]) {
          final field = find.byKey(ValueKey('cue.custom-1.$key'));
          await t.ensureVisible(field);
          await t.enterText(field, value);
        }
        await _tap(t, find.byKey(const ValueKey('cue.custom-1.body')));
        FocusManager.instance.primaryFocus?.unfocus();
        await t.ensureVisible(find.byKey(const ValueKey('name')));
        await t.pumpAndSettle();
        expect(find.text(en.cfCommunity), findsOneWidget);
        expect(find.text('Sample custom function'), findsOneWidget);
        expect(t.takeException(), isNull);
        await _capture(
          t,
          boundary,
          'custom-function-authoring-widget-${theme.name}',
        );
        await _tap(t, find.text(en.cfReview));
        expect(find.text(en.cfOrderedSections), findsOneWidget);
        expect(find.text(en.pfBlockOpenFocusEleven), findsOneWidget);
        expect(find.text('MY REMINDER'), findsAtLeastNWidgets(1));
        expect(t.takeException(), isNull);
        await _capture(
          t,
          boundary,
          'custom-function-review-widget-${theme.name}',
        );
      },
    );

    testWidgets(
      'actual journey source widget shows full preparation, progression and end fade ($theme)',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(520, 1450);
        addTearDown(t.view.resetDevicePixelRatio);
        addTearDown(t.view.resetPhysicalSize);
        await _fonts(t);
        final guide = LocalAudio(
          'a' * 64,
          'wav',
          'Sample local narration',
          MediaRole.narration,
          20,
        );
        final initial = FocusJourneyDraft.starter(
          title: 'Sample Focus journey',
          target: 18,
          catalog: catalog,
        );
        final draft = FocusJourneyDraft(
          title: initial.title,
          preparation: PreparationPlan([
            for (final part in PreparationPart.values)
              PreparationStep(
                part: part,
                option: PreparationOption.full,
                mode: PreparationMode.guided,
                clips: [PreparationClip(audioKey: guide.key)],
                durationFrames: 30 * timelineRate,
              ),
          ]),
          holds: initial.holds,
          preparationBeds: {
            PreparationPart.comfort: JourneyPreparationBed(
              bed: catalog.preferred(10)!,
              level: 10,
              gain: .35,
            ),
          },
          background: TimelineBackground.rainFieldV1,
          endFadeFrames: 5 * timelineRate,
        );
        final customBackground = LocalAudio(
          'b' * 64,
          'wav',
          'Sample continuous background',
          MediaRole.ambience,
          2,
        );
        final media = <String, LocalAudio>{
          guide.key: guide,
          customBackground.key: customBackground,
          for (final level in catalog.availableLevels)
            for (final bed in catalog.choicesFor(level))
              bed.key: LocalAudio(
                bed.sha,
                'flac',
                bed.title,
                MediaRole.signalBed,
                bed.seconds.toDouble(),
              ),
        };
        final boundary = GlobalKey();
        final journeyWords = FocusJourneyCopy(en);
        await t.pumpWidget(
          _host(
            boundary,
            FocusJourneySetupPage(
              initial: draft,
              catalog: catalog,
              library: media,
              copy: journeyWords.label,
              validationCopy: journeyWords.validation,
              onSaveDraft: (_) async {},
              onContinue: (_) {},
              onPickAudio: (_) async => null,
            ),
            theme,
          ),
        );
        await t.pumpAndSettle();
        expect(find.text(en.fjPreparation), findsOneWidget);
        expect(find.text(en.fjGuided), findsAtLeastNWidgets(1));
        expect(find.text(en.fjPreparationBed), findsNWidgets(6));
        expect(find.text(en.audioSourceChooseFile), findsNWidgets(17));
        expect(t.takeException(), isNull);
        await _capture(
          t,
          boundary,
          'focus-journey-preparation-widget-${theme.name}',
        );
        await t.ensureVisible(find.text(en.fjProgression));
        await t.pumpAndSettle();
        expect(draft.holds.map((h) => h.level), [10, 12, 15, 18]);
        expect(find.byKey(const ValueKey('journey-target')), findsOneWidget);
        expect(t.takeException(), isNull);
        await _capture(
          t,
          boundary,
          'focus-journey-progression-widget-${theme.name}',
        );
        await t.ensureVisible(find.byKey(const ValueKey('journey-background')));
        await t.pumpAndSettle();
        expect(find.text(en.quickRainField), findsAtLeastNWidgets(1));
        expect(find.byKey(const ValueKey('journey-end-fade')), findsOneWidget);
        expect(t.takeException(), isNull);
        await _capture(
          t,
          boundary,
          'focus-journey-sounds-widget-${theme.name}',
        );
        final backgroundChooser = find.byKey(
          const ValueKey('journey-background'),
        );
        await _tap(
          t,
          find.descendant(
            of: backgroundChooser,
            matching: find.text(en.audioSourceLibrary),
          ),
        );
        await _tap(
          t,
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text(customBackground.title),
          ),
        );
        expect(
          find.descendant(
            of: backgroundChooser,
            matching: find.text(customBackground.title),
          ),
          findsOneWidget,
        );
        await t.ensureVisible(backgroundChooser);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        await _capture(
          t,
          boundary,
          'journey-custom-background-widget-${theme.name}',
        );
      },
    );
  }
}
