// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/appearance.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/play_favorites_page.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_page.dart';
import 'package:ocf_preview/web_backup_store.dart';

final _captureDirectory = Platform.environment['OCF_COMMUNITY_CAPTURE_DIR'];

Future<void> _loadCaptureFonts(WidgetTester tester) async {
  if (_captureDirectory == null) return;
  await tester.runAsync(() async {
    final font = File(Platform.environment['OCF_COMMUNITY_CAPTURE_FONT']!);
    final loader = FontLoader('Roboto')
      ..addFont(font.readAsBytes().then(ByteData.sublistView));
    await loader.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(File('${font.parent.path}/MaterialIcons-Regular.otf')
          .readAsBytes().then(ByteData.sublistView));
    await icons.load();
    final fallback = FontLoader('CaptureFallback')
      ..addFont(File(Platform.environment['OCF_COMMUNITY_CAPTURE_FALLBACK_FONT']!)
          .readAsBytes().then(ByteData.sublistView));
    await fallback.load();
  });
}

Widget _host(GlobalKey boundary, Widget child, Brightness brightness) {
  final theme = ocfTheme(brightness);
  return RepaintBoundary(
    key: boundary,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: _captureDirectory == null ? theme : theme.copyWith(
        textTheme: theme.textTheme.apply(
          fontFamily: 'Roboto', fontFamilyFallback: ['CaptureFallback'])),
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates,
      ],
      home: child,
    ),
  );
}

Future<void> _wait(WidgetTester tester, bool Function() predicate) async {
  final timer = Stopwatch()..start();
  while (!predicate() && timer.elapsed < const Duration(seconds: 5)) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
    await tester.pump();
  }
  expect(predicate(), isTrue);
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  if (_captureDirectory == null) return;
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    await File('$_captureDirectory/$name.png').writeAsBytes(bytes, flush: true);
    image.dispose();
  });
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('actual Favorites source widget renders both collections ($brightness)', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(430, 530);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await _loadCaptureFonts(tester);
      final root = (await tester.runAsync(() => Directory.systemTemp.createTemp('ocf-favorites-docs-')))!;
      addTearDown(() => root.delete(recursive: true));
      final shelf = MorningSessionStore(ManagedLibrary(root));
      late MorningSession saved;
      await tester.runAsync(() async {
        saved = await shelf.saveTimeline(SessionTimeline(
          title: 'Evening fixture timeline',
          blocks: [SessionSegment(title: 'Quiet hold', voices: const [], fixedFrames: 60 * timelineRate)],
        ));
        await shelf.favorite(saved.id, true);
        await WebBackupStore(root).setBrowseFlag('OCF-FND-002', 'favorite', true);
      });
      final boundary = GlobalKey();
      await tester.pumpWidget(_host(boundary, PlayFavoritesPage(
        load: () => loadPlayFavorites(shelf),
        openOfficial: (_) async {}, openTimeline: (_) async {},
        removeOfficial: (_) async {}, removeTimeline: (_) async {},
        openQuickPlay: (_) async {}, removeQuickPlay: (_) async {},
      ), brightness));
      await _wait(tester, () => find.byKey(ValueKey('favorite-official-OCF-FND-002')).evaluate().length == 1 &&
        find.byKey(ValueKey('favorite-timeline-${saved.id}')).evaluate().length == 1);
      expect(find.text('Favorites'), findsOneWidget);
      expect(find.text('Evening fixture timeline'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _capture(tester,boundary,'community-favorites-widget-${brightness.name}');
    });
    testWidgets('actual timeline source widget shows new options and natural fade ($brightness)', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(490, 1450);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await _loadCaptureFonts(tester);
      final root=(await tester.runAsync(() => Directory.systemTemp.createTemp('ocf-community-docs-')))!;
      addTearDown(() => root.delete(recursive: true));
      final library=ManagedLibrary(root);
      final hold=SessionSegment(title:'Silent fixture', voices:const [], fixedFrames:30*timelineRate);
      final store=TimelineStore(root);
      await tester.runAsync(() => store.write(SessionTimeline(
        title:'Community fixture', blocks:[hold,hold],
        background:TimelineBackground.sweepingPink, endFadeFrames:5*timelineRate,
      ),[]));
      final boundary=GlobalKey();
      await tester.pumpWidget(_host(boundary,
        TimelinePage(library:library,media:const [], loadFocusBeds:() async=>[]),brightness));
      final copy=lookupAppLocalizations(const Locale('en'));
      final fade=find.byWidgetPredicate((w)=>w is DropdownMenu<int> && (w.label as Text?)?.data==copy.timelineEndFadeLabel);
      await _wait(tester,()=>fade.evaluate().length==1 && tester.widget<DropdownMenu<int>>(fade).enabled);
      expect(tester.widget<DropdownMenu<int>>(fade).initialSelection,5*timelineRate);
      await tester.ensureVisible(find.text(copy.timelineOptionalSounds));
      await tester.tap(find.text(copy.timelineOptionalSounds));
      await tester.pumpAndSettle();
      expect(find.text(copy.quickSweepingPinkNoise),findsOneWidget);
      await _capture(tester,boundary,'community-timeline-fade-widget-${brightness.name}');
      final menu=find.descendant(of:find.byKey(const ValueKey('timeline-background')),matching:find.widgetWithText(OutlinedButton,copy.audioSourcePresets));
      await tester.ensureVisible(menu);
      await tester.tap(menu);
      await tester.pumpAndSettle();
      for (final label in [copy.quickSweepingPinkNoise,copy.quickRainField,copy.quickOceanField,copy.quickSeaField]) {
        expect(find.descendant(of:find.byType(AlertDialog),matching:find.text(label)),findsOneWidget);
      }
      expect(tester.takeException(),isNull);
      await _capture(tester,boundary,'community-background-menu-widget-${brightness.name}');
    });
  }
}
