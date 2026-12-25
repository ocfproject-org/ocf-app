// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/mix_panel.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_import.dart';
import 'package:ocf_preview/quick_play.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_native_plan.dart';
import 'package:ocf_preview/timeline_page.dart';

const _capability = 'ocf.background.stereo-sweeping-pink.v1';
const _locales = [Locale('en'), Locale('es'), Locale('pt', 'BR')];
final _hold = SessionSegment(
  title: 'Hold',
  voices: [],
  fixedFrames: 12 * timelineRate,
);
final _bed = LocalAudio(
  'a' * 64,
  'flac',
  'Synthetic bed',
  MediaRole.signalBed,
  30,
);

MaterialApp _host(Locale locale, Widget home) => MaterialApp(
  locale: locale,
  supportedLocales: _locales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  home: home,
);

Future<void> _wait(WidgetTester tester, bool Function() ready) async {
  final watch = Stopwatch()..start();
  while (!ready() && watch.elapsed < const Duration(seconds: 5)) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(ready(), isTrue);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

SessionTimeline _sweepTimeline() => SessionTimeline(
  title: 'Sweeping pink',
  blocks: [_hold, _hold],
  background: TimelineBackground.sweepingPink,
  transitionCue: TimelineTransitionCue.chime,
  bedTransitionFrames: 48000,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('serialization and ABI mapping reject unsupported or mismatched backgrounds', () async {
    expect(NoiseColor.values.map((n) => n.name).toList(), [
      'white',
      'pink',
      'brown',
      'rain',
      'ocean',
      'sweepingPink',
    ]);
    expect(NoiseColor.values.map((n) => n.nativeCode).toList(), [
      0,
      1,
      2,
      -1,
      -1,
      3,
    ]);
    expect(TimelineBackground.values.map((n) => n.nativeMixFlag).toList(), [
      1,
      2,
      3,
      0,
      0,
      4,
    ]);
    expect(QuickBackground.sweepingPink.noise, NoiseColor.sweepingPink);
    expect(QuickBackground.sweepingPink.asset, isNull);

    final mix = MixDraft()..noise = NoiseColor.sweepingPink;
    mix.gains[3] = .52;
    mix.muted[3] = true;
    final encoded = mix.encode();
    expect(encoded['schemaVersion'], 3);
    expect(encoded['noise'], 'sweepingPink');
    expect(MixDraft.decode(encoded).encode(), encoded);
    for (final old in [1, 2]) {
      expect(
        () => MixDraft.decode({...encoded, 'schemaVersion': old}),
        throwsFormatException,
      );
    }
    expect(
      () => MixDraft.decode({...encoded, 'noise': 'pink'}),
      throwsFormatException,
    );
    final recipe = PackRecipe('Sweep mix', mix, [], {}).encode();
    expect(recipe['requiredCapabilities'], ['ocf.mix.v1', _capability]);
    expect(PackRecipe.decode(recipe).mix.encode(), encoded);
    expect(
      () => PackRecipe.decode({
        ...recipe,
        'requiredCapabilities': ['ocf.mix.v1'],
      }),
      throwsFormatException,
    );
    expect(
      () => PackRecipe.decode({...recipe, 'mix': MixDraft().encode()}),
      throwsFormatException,
    );

    final timeline = _sweepTimeline();
    final json = timeline.toJson();
    expect(json['schemaVersion'], 12);
    expect(json['background'], 'sweepingPink');
    expect(SessionTimeline.fromJson(json).toJson(), json);
    for (final old in [1, 9, 10, 11]) {
      expect(
        () => SessionTimeline.fromJson({...json, 'schemaVersion': old}),
        throwsFormatException,
      );
    }
    expect(
      () => SessionTimeline.fromJson({...json, 'background': 'rain'}),
      throwsFormatException,
    );
    expect(
      () => SessionTimeline.fromJson({...json, 'background': 'pink'}),
      throwsFormatException,
    );
    final timelineRecipe = PackRecipe(
      timeline.title,
      MixDraft()..noise = null,
      [],
      {},
      {},
      timeline,
    ).encode();
    expect(timelineRecipe['requiredCapabilities'], [
      'ocf.timeline.v1',
      'ocf.timeline.bed-transition.v1',
      _capability,
    ]);
    expect(PackRecipe.decode(timelineRecipe).timeline!.toJson(), json);
    expect(
      () => PackRecipe.decode({
        ...timelineRecipe,
        'requiredCapabilities': [
          'ocf.timeline.v1',
          'ocf.timeline.bed-transition.v1',
        ],
      }),
      throwsFormatException,
    );

    final root = await Directory.systemTemp.createTemp('ocf-sweeping-pink-');
    addTearDown(() => root.delete(recursive: true));
    final source = await Directory('${root.path}/source').create();
    final target = await Directory('${root.path}/target').create();
    final work = await Directory('${root.path}/work').create();
    await mix.save(source);
    await TimelineStore(source).write(timeline, []);
    expect((await MixDraft.load(source))!.encode(), encoded);
    expect((await TimelineStore(source).read()).timeline.toJson(), json);
    final plan = await buildNativeTimelinePlan(
      timeline,
      ManagedLibrary(source),
      [],
    );
    expect(plan.mixFlags, 0x14);
    expect(plan.ambiencePath, isNull);
    expect(plan.durations, [12 * timelineRate, 12 * timelineRate]);
    expect(plan.stop, 0);
    final backup = await prepareNativeBackup(source: source, workParent: work);
    try {
      final restore = await prepareNativeRestore(
        archive: backup.file,
        target: target,
        workParent: work,
      );
      try {
        expect(restore.unresolvedMedia, 0);
        await restore.apply();
        expect((await MixDraft.load(target))!.encode(), encoded);
        expect((await TimelineStore(target).read()).timeline.toJson(), json);
        expect(
          await Directory('${target.path}/cache/quick-play-ambience').exists(),
          isFalse,
        );
      } finally {
        await restore.dispose();
      }
    } finally {
      await backup.dispose();
    }
  });

  for (final locale in _locales) {
    testWidgets(
      'Quick Play and custom mix surface the real sweeping option: $locale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 950));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final copy = await AppLocalizations.delegate.load(locale);
        QuickPlayRequest? result;
        await tester.pumpWidget(
          _host(
            locale,
            Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await Navigator.of(context).push<QuickPlayRequest>(
                    MaterialPageRoute(
                      builder: (_) => QuickPlayPage(
                        media: const [],
                        focusPicker: (choose) => TextButton(
                          onPressed: () => choose(_bed),
                          child: const Text('Select synthetic bed'),
                        ),
                      ),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        );
        await _tap(tester, find.text('Open'));
        await _tap(tester, find.text('Select synthetic bed'));
        await _tap(tester, find.text(copy.quickNoBackground));
        await _tap(
          tester,
          find.text(copy.quickSweepingPinkNoise).hitTestable().last,
        );
        await _tap(tester, find.text(copy.quickStart));
        expect(result!.source, _bed);
        expect(result!.background, QuickBackground.sweepingPink);
        expect(result!.background.noise!.nativeCode, 3);
        final draft = MixDraft();
        await tester.pumpWidget(
          _host(
            locale,
            Scaffold(
              body: SingleChildScrollView(
                child: MixPanel(
                  media: const [],
                  draft: draft,
                  active: false,
                  onSave: null,
                ),
              ),
            ),
          ),
        );
        final noise = find.widgetWithText(
          DropdownButtonFormField<int>,
          copy.mixUiGenerated,
        );
        await _tap(tester, noise);
        await _tap(
          tester,
          find.text(copy.quickSweepingPinkNoise).hitTestable().last,
        );
        expect(draft.noise, NoiseColor.sweepingPink);
        expect(draft.encode()['schemaVersion'], 3);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Timeline UI saves and reopens the actual sweeping option: $locale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 1500));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final root = (await tester.runAsync(
          () => Directory.systemTemp.createTemp('ocf-sweep-ui-'),
        ))!;
        addTearDown(() => root.delete(recursive: true));
        final store = TimelineStore(root);
        final before = SessionTimeline(
          title: 'Saved timeline',
          blocks: [_hold, _hold],
        );
        await tester.runAsync(() => store.write(before, []));
        final library = ManagedLibrary(root);
        final copy = await AppLocalizations.delegate.load(locale);
        final save = find.widgetWithText(OutlinedButton, copy.timelineSave);
        final noise = find.widgetWithText(
          DropdownButtonFormField<int>,
          copy.timelineBackgroundLabel,
        );
        Future<void> mount() async {
          await tester.pumpWidget(
            _host(locale, TimelinePage(library: library, media: const [])),
          );
          await _wait(
            tester,
            () =>
                save.evaluate().isNotEmpty &&
                tester.widget<OutlinedButton>(save).onPressed != null,
          );
          await _tap(tester, find.text(copy.timelineOptionalSounds));
        }

        await mount();
        expect(tester.state<FormFieldState<int>>(noise).value, -1);
        await _tap(tester, noise);
        await _tap(
          tester,
          find.text(copy.quickSweepingPinkNoise).hitTestable().last,
        );
        await tester.ensureVisible(save);
        await tester.tap(save);
        await tester.pump();
        await _wait(
          tester,
          () => tester.widget<OutlinedButton>(save).onPressed != null,
        );
        final saved = (await tester.runAsync(() => store.read()))!.timeline;
        expect(saved.background, TimelineBackground.sweepingPink);
        expect(saved.toJson()['schemaVersion'], 12);
        expect(
          saved.blocks.map((b) => b.toJson()),
          before.blocks.map((b) => b.toJson()),
        );
        await tester.pumpWidget(const SizedBox());
        await mount();
        expect(
          tester.state<FormFieldState<int>>(noise).value,
          TimelineBackground.sweepingPink.index,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  test('paced native engine accepts the new mapping, pauses and exports exact frame count', () async {
    final root = await Directory.systemTemp.createTemp('ocf-sweep-native-');
    addTearDown(() => root.delete(recursive: true));
    final plan = await buildNativeTimelinePlan(
      _sweepTimeline(),
      ManagedLibrary(root),
      [],
    );
    final engine = NativeEngine(independent: true);
    addTearDown(engine.dispose);
    engine.playNoise(NoiseColor.sweepingPink, 4, 1);
    expect(engine.state, PlaybackState.playing);
    engine.pause();
    expect(engine.state, PlaybackState.paused);
    engine.resume();
    engine.stop();
    engine.playMix(
      files: const [null, null, null],
      gains: const [0, 0, 0, .35],
      noise: NoiseColor.sweepingPink,
      loopMask: 0,
      stopAfter: 4,
      fade: 1,
      speechOffset: 0,
      speechLength: 0,
      speechGap: 0,
      ambienceCrossfade: 0,
    );
    expect(engine.state, PlaybackState.playing);
    engine.pause();
    expect(engine.state, PlaybackState.paused);
    engine.resume();
    engine.stop();
    engine.playTimeline(
      plan.blocks,
      0,
      0,
      bedTransitionFrames: plan.bedTransitionFrames,
      mixFlags: plan.mixFlags,
    );
    for (var i = 0; i < 100 && engine.timelineElapsed <= 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(engine.timelineElapsed, greaterThan(0));
    engine.pause();
    final stopped = engine.timelineElapsed;
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(engine.timelineElapsed, stopped);
    engine.resume();
    engine.stop();
    final cover = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jQ1sAAAAASUVORK5CYII=',
    );
    Future<List<int>> export(String name, int flags) async {
      final output = File('${root.path}/$name.flac');
      final marks = <(int, int)>[];
      expect(
        await NativeFlacExport().render(
          blocks: plan.blocks,
          sweeps: plan.sweeps,
          waking: null,
          stop: 0,
          fade: 0,
          bedTransitionFrames: plan.bedTransitionFrames,
          mixFlags: flags,
          path: output.path,
          title: 'Identical',
          cover: cover,
          onProgress: (written, total) => marks.add((written, total)),
        ),
        isTrue,
      );
      expect(marks.last, (24 * timelineRate, 24 * timelineRate));
      final bytes = await output.readAsBytes();
      expect(ascii.decode(bytes.take(4).toList()), 'fLaC');
      return bytes;
    }

    final sweeping = await export('sweeping', plan.mixFlags);
    expect(await export('repeat', plan.mixFlags), sweeping);
    expect(await export('pink', 0x12), isNot(sweeping));
  }, skip: Platform.environment['OCF_FADE_PACED_NULL'] != '1');
}
