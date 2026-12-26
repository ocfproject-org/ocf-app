// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/appearance.dart';
import 'package:ocf_preview/audio_source_chooser.dart';
import 'package:ocf_preview/focus_journey.dart';
import 'package:ocf_preview/interval_cue_settings.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/timeline_options_copy.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/native_backup_archive.dart';
import 'package:ocf_preview/native_backup_snapshot.dart';
import 'package:ocf_preview/quick_play.dart';
import 'package:ocf_preview/quick_play_favorites.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/template_preparation.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_native_plan.dart';
import 'package:ocf_preview/timeline_page.dart';
import 'package:ocf_preview/timeline_reusable_blocks.dart';

final bed = LocalAudio(
  'a' * 64,
  'wav',
  'Synthetic bed',
  MediaRole.signalBed,
  1,
);
final sound = LocalAudio(
  'b' * 64,
  'wav',
  'Synthetic short reminder',
  MediaRole.ambience,
  .1,
);
final long = LocalAudio('c' * 64, 'wav', 'Long sound', MediaRole.ambience, 60);
IntervalFocusCue cue() => IntervalFocusCue(
  minutes: 1,
  kind: IntervalCueKind.audioFile,
  audioKey: sound.key,
  gain: .5,
);
SessionSegment block({IntervalFocusCue? reminder}) => SessionSegment(
  title: 'Focus',
  bedKey: bed.key,
  loopBed: true,
  voices: [],
  fixedFrames: 61 * timelineRate,
  intervalCue: reminder,
);

class FixtureLibrary extends ManagedLibrary {
  const FixtureLibrary(super.root);
  @override
  Future<List<LocalAudio>> list() async => [bed, sound, long];
}

Future<void> ready(WidgetTester tester, bool Function() predicate) async {
  final timer = Stopwatch()..start();
  while (!predicate() && timer.elapsed < const Duration(seconds: 5)) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(predicate(), isTrue);
}

Uint8List wave(int frames, int left, int right) {
  final data = ByteData(44 + frames * 4);
  void label(int at, String s) {
    for (final (i, c) in s.codeUnits.indexed) data.setUint8(at + i, c);
  }

  label(0, 'RIFF');
  data.setUint32(4, 36 + frames * 4, Endian.little);
  label(8, 'WAVE');
  label(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 2, Endian.little);
  data.setUint32(24, 48000, Endian.little);
  data.setUint32(28, 192000, Endian.little);
  data.setUint16(32, 4, Endian.little);
  data.setUint16(34, 16, Endian.little);
  label(36, 'data');
  data.setUint32(40, frames * 4, Endian.little);
  for (var i = 0; i < frames; i++) {
    data.setInt16(44 + i * 4, left, Endian.little);
    data.setInt16(46 + i * 4, right, Endian.little);
  }
  return data.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'old recipe unchanged, new interval capability and linked override strict',
    () async {
      final off = SessionTimeline(title: 'Focus', blocks: [block()]);
      expect(off.toJson()['schemaVersion'], 1);
      expect(SessionTimeline.fromJson(off.toJson()).toJson(), off.toJson());
      final on = SessionTimeline(
        title: 'Focus',
        blocks: [block(reminder: cue())],
      );
      expect(on.toJson()['schemaVersion'], 18);
      expect(on.sources, {bed.key, sound.key});
      expect(SessionTimeline.fromJson(on.toJson()).toJson(), on.toJson());
      expect(
        () => SessionTimeline.fromJson({...on.toJson(), 'schemaVersion': 1}),
        throwsFormatException,
      );
      expect(
        () => IntervalFocusCue(minutes: 0, kind: IntervalCueKind.gong),
        throwsFormatException,
      );
      expect(
        () => block(
          reminder: IntervalFocusCue(
            minutes: 1,
            kind: IntervalCueKind.audioFile,
            audioKey: long.key,
          ),
        ).resolveFrames({bed.key: bed, long.key: long}),
        throwsFormatException,
      );
      final recipe = PackRecipe(
        on.title,
        MixDraft(),
        [bed, sound],
        {bed.key, sound.key},
        {},
        on,
      ).encode();
      expect(
        recipe['requiredCapabilities'],
        contains('ocf.timeline.interval-cue.v1'),
      );
      expect(PackRecipe.decode(recipe).timeline!.sources, on.sources);
      expect(
        () => PackRecipe.decode({
          ...recipe,
          'requiredCapabilities': (recipe['requiredCapabilities'] as List)
              .where((e) => e != 'ocf.timeline.interval-cue.v1')
              .toList(),
        }),
        throwsFormatException,
      );
      final graph = ReusableTimeline.fromLegacy(on);
      final placement = graph.placements.single;
      final second = TimelinePlacement(
        id: 'placement-two',
        definitionId: placement.definitionId,
        fixedFrames: 61 * timelineRate,
        overrideIntervalCue: true,
      );
      final linked = SessionTimeline.fromArrangement(
        graph.addPlacement(second),
      );
      expect(linked.toJson()['schemaVersion'], 19);
      final restored = SessionTimeline.fromJson(linked.toJson());
      expect(restored.blocks.first.intervalCue!.audioKey, sound.key);
      expect(restored.blocks.last.intervalCue, isNull);
      expect(restored.sources, contains(sound.key));
      final overrideGraph = graph.replacePlacement(
        TimelinePlacement(
          id: placement.id,
          definitionId: placement.definitionId,
          fixedFrames: 61 * timelineRate,
          overrideIntervalCue: true,
          intervalCue: cue(),
        ),
      );
      expect(
        () => overrideGraph.replaceDefinition(
          ReusableBlockDefinition.fromSegment(
            placement.definitionId,
            SessionSegment(
              title: 'No bed',
              voices: [],
              fixedFrames: 61 * timelineRate,
            ),
          ),
        ),
        throwsFormatException,
      );

      final root = await Directory.systemTemp.createTemp('ocf-reminder-store-');
      addTearDown(() => root.delete(recursive: true));
      final store = TimelineStore(root);
      await store.write(linked, [block(reminder: cue())]);
      final saved = await store.read();
      expect(saved.timeline.toJson(), linked.toJson());
      expect(saved.presets.single.intervalCue!.minutes, 1);
      final draft = FocusJourneyDraft(
        title: 'Focus journey',
        preparation: PreparationPlan.full(),
        holds: [
          FocusJourneyHold(
            level: 10,
            durationFrames: 61 * timelineRate,
            bed: JourneyBedReference(
              audioKey: bed.key,
              origin: JourneyBedOrigin.local,
            ),
            intervalCue: cue(),
          ),
        ],
      );
      expect(
        draft.requiredCapabilities,
        contains('ocf.timeline.interval-cue.v1'),
      );
      expect(draft.sources, contains(sound.key));
      expect(
        FocusJourneyDraft.decode(draft.encode())
            .holds
            .single
            .intervalCue!
            .audioKey,
        sound.key,
      );
      final favorite = QuickPlayFavorite(
        name: 'Focus',
        sourceKey: bed.key,
        focusSource: false,
        loop: true,
        background: 'none',
        primaryGain: 1,
        backgroundGain: 0,
        loopBackground: true,
        intervalCue: cue(),
      );
      expect(QuickPlayFavorite.fromJson(favorite.toJson()).mediaKeys, {
        bed.key,
        sound.key,
      });
    },
  );

  test('actual native v9 FLAC export retains original stereo cue at elapsed minute', () async {
    final root = await Directory.systemTemp.createTemp('ocf-interval-flac-');
    addTearDown(() => root.delete(recursive: true));
    final lib = ManagedLibrary(root);
    final bFile = await File('${root.path}/bed.wav')
        .writeAsBytes(wave(48000, 0, 0));
    final cFile = await File('${root.path}/cue.wav')
        .writeAsBytes(wave(4800, 16384, -8192));
    final b = await lib.importFile(bFile, 'bed.wav', MediaRole.signalBed);
    final c = await lib.importFile(cFile, 'cue.wav', MediaRole.ambience);
    final timeline = SessionTimeline(
      title: 'Cue proof',
      blocks: [
        SessionSegment(
          title: 'Focus',
          bedKey: b.key,
          loopBed: true,
          voices: [],
          fixedFrames: 61 * timelineRate,
          intervalCue: IntervalFocusCue(
            minutes: 1,
            kind: IntervalCueKind.audioFile,
            audioKey: c.key,
            gain: .5,
          ),
        ),
      ],
    );
    final plan = await buildNativeTimelinePlan(timeline, lib, [b, c]);
    expect(plan.intervals.single.periodFrames, 60 * timelineRate);
    final output = File('${root.path}/render.flac');
    expect(
      await NativeFlacExport().render(
        blocks: plan.blocks,
        sweeps: plan.sweeps,
        waking: null,
        stop: 0,
        fade: 0,
        intervals: plan.intervals,
        path: output.path,
        title: 'Cue',
        cover: base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jQ1sAAAAASUVORK5CYII=',
        ),
        onProgress: (_, __) {},
      ),
      isTrue,
    );
    expect(
      NativeEngine.fileDuration(output.path, inspect: true),
      closeTo(61, .001),
    );
    Future<(double, double)> extract(double at) async {
      final sample = File('${root.path}/sample-$at.wav');
      await NativeEngine.extractClipInBackground(
        output.path,
        sample.path,
        at,
        at + .001,
      );
      final bytes = await sample.readAsBytes();
      final data = ByteData.sublistView(bytes);
      for (var p = 12; p + 8 < bytes.length;) {
        final key = ascii.decode(bytes.sublist(p, p + 4));
        final size = data.getUint32(p + 4, Endian.little);
        if (key == 'data')
          return (
            data.getFloat32(p + 8, Endian.little),
            data.getFloat32(p + 12, Endian.little),
          );
        p += 8 + size + size % 2;
      }
      throw StateError('No PCM');
    }

    expect(await extract(59.99), (0.0, 0.0));
    final middle = await extract(60.05);
    expect(middle.$1, closeTo(.0375, .00001));
    expect(middle.$2, closeTo(-.01875, .00001));
    expect(await extract(60.15), (0.0, 0.0));
    final pack = File('${root.path}/reminder.zip');
    final recipe = PackRecipe(
      timeline.title,
      MixDraft(),
      [b, c],
      {b.key, c.key},
      {},
      timeline,
    );
    await SessionPack.export(pack, recipe, lib, zip: true);
    final recipient = ManagedLibrary(Directory('${root.path}/recipient'));
    final preview = await SessionPack.preview(pack, recipient, zip: true);
    expect(preview.recipe.timeline!.blocks.single.intervalCue!.audioKey, c.key);
    await preview.install(recipient);
    final installed = await recipient.list();
    expect(installed.map((e) => e.key), containsAll([b.key, c.key]));
    final installedCue = installed.singleWhere((e) => e.key == c.key);
    expect(
      await File(recipient.pathOf(installedCue)).readAsBytes(),
      await File(lib.pathOf(c)).readAsBytes(),
    );
    await TimelineStore(root).write(timeline, []);
    final work = await Directory.systemTemp.createTemp('ocf-interval-backup-');
    addTearDown(() => work.delete(recursive: true));
    final snapshot = await NativeBackupSnapshot.capture(
      source: root,
      workParent: work,
    );
    expect(snapshot.inventory.entries.keys, contains('media/${c.key}'));
    final archive = await NativeBackupArchive.write(
      payload: snapshot.stage,
      inventory: snapshot.inventory,
      workParent: work,
    );
    final restored = await NativeBackupArchive.read(
      archive: archive,
      workParent: work,
    );
    final restoredTimeline = (await TimelineStore(
      restored.stage,
    ).read()).timeline;
    expect(restoredTimeline.blocks.single.intervalCue!.audioKey, c.key);
    final restoredCue = await ManagedLibrary(restored.stage).list();
    expect(restoredCue.map((e) => e.key), contains(c.key));
  }, skip: Platform.environment['OCF_TEST_NATIVE_LAYOUT'] != '1');

  testWidgets(
    'compact disabled reminder and accessible expanded form at 200% text',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 720);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      IntervalFocusCue? v;
      final semantics = tester.ensureSemantics();

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, update) => ListView(
                children: [
                  IntervalCueSettings(
                    value: v,
                    media: [sound, long],
                    onChanged: (next) => update(() => v = next),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      final toggle = find.widgetWithText(SwitchListTile, 'Interval reminder');
      expect(tester.getSize(toggle).height, lessThan(125));
      expect(find.byKey(const ValueKey('interval-cue-source')), findsNothing);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(v!.kind, IntervalCueKind.gong);
      final interval = find.byKey(const ValueKey('interval-minutes-5'));
      await tester.scrollUntilVisible(
        interval,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(interval);
      await tester.pumpAndSettle();
      expect(interval.hitTestable(), findsOneWidget);
      await tester.tap(interval);
      await tester.pumpAndSettle();
      final next = find.text('6').hitTestable();
      if (next.evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          next,
          100,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pumpAndSettle();
      }
      await tester.tap(next.last);
      await tester.pumpAndSettle();
      expect(v!.minutes, 6);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    },
  );

  for (final locale in const [
    Locale('en'),
    Locale('es'),
    Locale('pt', 'BR'),
    Locale('fr'),
  ]) {
    testWidgets(
      'actual block and Quick Play editor persist optional reminder ($locale)',
      (tester) async {
        final root = Directory.systemTemp.createTempSync(
          'ocf-interval-editor-',
        );
        addTearDown(() => root.deleteSync(recursive: true));
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(650, 2400);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final store = TimelineStore(root);
        await tester.runAsync(
          () => store.write(
            SessionTimeline(title: 'Focus', blocks: [block()]),
            [],
          ),
        );
        final copy = await AppLocalizations.delegate.load(locale);
        final options = TimelineOptionsCopy(locale.toLanguageTag());
        final delegates = [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ];
        final capture = locale.languageCode == 'en'
            ? Platform.environment['OCF_INTERVAL_CAPTURE']
            : null;
        final boundary = GlobalKey();
        if (capture != null) {
          final fonts = Platform.environment['OCF_INTERVAL_FONTS']!;
          await tester.runAsync(() async {
            for (final (family, file) in [
              ('Roboto', 'Roboto-Regular.ttf'),
              ('Ahem', 'Roboto-Regular.ttf'),
              ('MaterialIcons', 'MaterialIcons-Regular.otf'),
            ]) {
              await (FontLoader(family)..addFont(
                    File('$fonts/$file')
                        .readAsBytes()
                        .then(ByteData.sublistView),
                  ))
                  .load();
            }
          });
        }
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: capture == null
                  ? null
                  : ocfTheme(Brightness.dark).copyWith(
                      textTheme: ocfTheme(Brightness.dark).textTheme
                          .apply(fontFamily: 'Roboto'),
                    ),
              locale: locale,
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: delegates,
              home: TimelinePage(
                library: FixtureLibrary(root),
                media: [bed, sound, long],
                loadFocusBeds: () async => [],
              ),
            ),
          ),
        );
        final edit = find.byTooltip(options.timelineEditBlock(1));
        await ready(tester, () => edit.evaluate().isNotEmpty);
        await tester.ensureVisible(edit);
        await tester.tap(edit);
        await tester.pumpAndSettle();
        final editor = find.byType(IntervalCueSettings);
        await ready(tester, () => editor.evaluate().isNotEmpty);
        expect(tester.widget<IntervalCueSettings>(editor).value, isNull);
        final toggle = find.descendant(
          of: editor,
          matching: find.byType(SwitchListTile),
        );
        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(
          tester.widget<IntervalCueSettings>(editor).value!.kind,
          IntervalCueKind.gong,
        );
        final menu = find.byKey(const ValueKey('interval-cue-source'));
        await ready(
          tester,
          () => tester
              .widget<AudioSourceChooser<String>>(menu)
              .libraryChoices
              .isNotEmpty,
        );
        final libraryButton = find.descendant(
          of: menu,
          matching: find.widgetWithText(
            OutlinedButton,
            copy.audioSourceLibrary,
          ),
        );
        await tester.ensureVisible(libraryButton);
        await tester.tap(libraryButton);
        await tester.pumpAndSettle();
        final dialog = find.byType(AlertDialog);
        expect(
          find.descendant(of: dialog, matching: find.text(long.title)),
          findsNothing,
        );
        await tester.tap(
          find.descendant(of: dialog, matching: find.text(sound.title)),
        );
        await tester.pumpAndSettle();
        expect(
          tester.widget<IntervalCueSettings>(editor).value!.audioKey,
          sound.key,
        );
        if (capture != null) {
          tester.view.physicalSize = const Size(490, 950);
          await tester.pumpAndSettle();
          await tester.ensureVisible(editor);
          await tester.pumpAndSettle();
          await tester.runAsync(() async {
            final render =
                boundary.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await render.toImage(pixelRatio: 1);
            await File(capture).writeAsBytes(
              (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
                  .asUint8List(),
            );
            image.dispose();
          });
          tester.view.physicalSize = const Size(650, 2400);
          await tester.pumpAndSettle();
        }
        final saveBlock = find.text(copy.segSave);
        await tester.ensureVisible(saveBlock);
        await tester.tap(saveBlock);
        await tester.pumpAndSettle();
        final saved = find.text(copy.timelineSave);
        await ready(tester, () => saved.evaluate().isNotEmpty);
        await tester.ensureVisible(saved);
        await tester.runAsync(() => tester.tap(saved));
        await ready(
          tester,
          () => find.text(copy.timelineDraftSaved).evaluate().isNotEmpty,
        );
        expect(
          (await tester.runAsync(store.read))!
              .timeline
              .blocks
              .single
              .intervalCue!
              .audioKey,
          sound.key,
        );
        QuickPlayRequest? request;
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: delegates,
            home: Builder(
              builder: (context) => TextButton(
                child: const Text('Open Quick Play'),
                onPressed: () async {
                  request = await Navigator.of(context).push<QuickPlayRequest>(
                    MaterialPageRoute(
                      builder: (_) => QuickPlayPage(
                        media: [bed, sound, long],
                        focusPicker: (choose) => TextButton(
                          child: const Text('Select synthetic bed'),
                          onPressed: () => choose(bed),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open Quick Play'));
        await tester.pumpAndSettle();
        final preset = find.descendant(
          of: find.byKey(const ValueKey('quick-primary-source')),
          matching: find.widgetWithText(
            OutlinedButton,
            copy.audioSourcePresets,
          ),
        );
        await tester.ensureVisible(preset);
        await tester.tap(preset);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Select synthetic bed'));
        await tester.pumpAndSettle();
        final quick = find.byType(IntervalCueSettings);
        final quickToggle = find.descendant(
          of: quick,
          matching: find.byType(SwitchListTile),
        );
        await tester.ensureVisible(quickToggle);
        await tester.tap(quickToggle);
        await tester.pumpAndSettle();
        expect(tester.widget<IntervalCueSettings>(quick).value!.minutes, 5);
        await tester.tap(find.text(copy.quickStart));
        await tester.pumpAndSettle();
        expect(request!.intervalCue!.kind, IntervalCueKind.gong);
      },
    );
  }
}
