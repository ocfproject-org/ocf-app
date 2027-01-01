// SPDX-License-Identifier: Apache-2.0
import 'dart:ui' show SemanticsAction;

import 'package:flutter/foundation.dart' show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/experimental_visual_source.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/labs_measured_stereo.dart';
import 'package:ocf_preview/labs_projectm_session.dart';
import 'package:ocf_preview/labs_projectm_viewer.dart';
import 'package:ocf_preview/tv_presentation.dart';

import 'tv_outline_pixel_probe.dart';
import 'support/projectm_fullscreen_witness.dart';

const channel = MethodChannel('org.ocfproject.ocf.labs/visualizer');
const originalMotion = bool.fromEnvironment('OCF_LABS_ORIGINAL_MOTION');
const systemBars = MethodChannel('org.ocfproject.ocf.labs/system-bars');
const motionChoice = MethodChannel('org.ocfproject.ocf.labs/original-motion');
const optionalPack = MethodChannel('org.ocfproject.ocf.labs/milkdrop');

void main() {
  test('main viewer is opt-in, independent of audio entry point', () {
    for (final playing in [true, false]) {
      expect(
        canShowEyesOpen(
          isAndroid: true,
          hasAudioEngine: true,
          hasPlayback: playing,
          enabled: true,
        ),
        playing,
      );
    }
    expect(
      canShowEyesOpen(
        isAndroid: true,
        hasAudioEngine: true,
        hasPlayback: true,
        enabled: false,
      ),
      false,
    );
    expect(
      canShowEyesOpen(
        isAndroid: false,
        hasAudioEngine: true,
        hasPlayback: true,
        enabled: true,
      ),
      false,
    );
    expect(
      canShowEyesOpen(
        isAndroid: true,
        hasAudioEngine: false,
        hasPlayback: true,
        enabled: true,
      ),
      false,
    );
  });

  late List<MethodCall> calls;
  late List<bool> enabled;
  late int taps, disposals;
  late bool acceptPreset, motionPreviouslyAccepted, rendererAvailable;
  late List<String> motionCalls;

  setUp(() {
    calls = [];
    enabled = [];
    taps = disposals = 0;
    acceptPreset = true;
    rendererAvailable = true;
    motionPreviouslyAccepted = true;
    motionCalls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(optionalPack, (call) async => null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(motionChoice, (call) async {
          motionCalls.add(call.method);
          if (call.method == 'accepted') return motionPreviouslyAccepted;
          expect(call.method, 'accept');
          motionPreviouslyAccepted = true;
          return null;
        });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return switch (call.method) {
            'open' => rendererAvailable ? 71 : null,
            'setPreset' || 'setPackPreset' => acceptPreset,
            _ => null,
          };
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(motionChoice, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(optionalPack, null);
  });

  Widget app({
    Locale locale = const Locale('en'),
    bool playing = true,
    bool reduced = false,
    bool accessible = false,
    bool experimental = false,
    bool television = false,
    double seconds = 0,
    LabsMeasuredStereoTap? Function()? openMeasured,
    bool seeking = false,
    ScrollController? scroll,
  }) {
    final inline = LabsProjectMInline(
      audioPlaying: playing,
      experimentalSources: experimental,
      positionSeconds: seconds,
      openMeasured: openMeasured,
      measuredSeeking: seeking,
      openAudio: () {
        taps++;
        return (
          enable: enabled.add,
          read: () => null,
          dispose: () => disposals++,
        );
      },
    );
    return MaterialApp(
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: reduced,
          accessibleNavigation: accessible,
          textScaler: const TextScaler.linear(2),
        ),
        child: television ? TelevisionPresentation(child: child!) : child!,
      ),
      home: Scaffold(
        body: scroll == null
            ? inline
            : SingleChildScrollView(
                controller: scroll,
                child: Column(children: [inline, const SizedBox(height: 1600)]),
              ),
      ),
    );
  }

  MethodCall? last(String method) =>
      calls.where((c) => c.method == method).lastOrNull;

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, {bool full = false}) async {
    await tap(tester, find.text('Visualizer'));
    if (full) await tap(tester, find.byTooltip('Open full screen'));
  }

  String? focusedTooltip() => FocusManager.instance.primaryFocus?.context
      ?.findAncestorWidgetOfExactType<Tooltip>()
      ?.message;

  String? focusedControl() {
    final node = FocusManager.instance.primaryFocus;
    return focusedTooltip() ?? node?.debugLabel;
  }

  String? focusedDialogChoice() {
    final context = FocusManager.instance.primaryFocus?.context;
    final option = context?.findAncestorWidgetOfExactType<SimpleDialogOption>();
    if (option?.child is Text) return (option!.child as Text).data;
    final popup = context
        ?.findAncestorWidgetOfExactType<PopupMenuItem<String>>();
    if (popup?.child is Text) return (popup!.child as Text).data;
    final rotation = context
        ?.findAncestorWidgetOfExactType<PopupMenuItem<int>>();
    if (rotation?.child is Text) return (rotation!.child as Text).data;
    return null;
  }

  Future<void> remote(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  Future<void> moveTo(WidgetTester tester, String label) async {
    for (var i = 0; i < 16 && focusedControl() != label; i++) {
      await remote(tester, LogicalKeyboardKey.arrowRight);
      expect(
        find.byKey(const Key('visualizer-tv-focused-ring')),
        findsOneWidget,
      );
    }
    expect(
      focusedControl(),
      label,
      reason: 'Every actual fullscreen control is D-pad reachable',
    );
  }

  Future<void> choose(WidgetTester tester, String label) async {
    for (var i = 0; i < 12 && focusedDialogChoice() != label; i++) {
      await remote(tester, LogicalKeyboardKey.arrowDown);
    }
    expect(
      focusedDialogChoice(),
      label,
      reason: 'Remote reaches actual menu/dialog option',
    );
    await remote(tester, LogicalKeyboardKey.select);
  }

  testWidgets(
    'TV fullscreen remote reveals and focuses an actual live control',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const capture = Key('tv-visualizer-composited-frame');
      await tester.pumpWidget(RepaintBoundary(
        key: capture, child: app(television: true, experimental: true),
      ));
      await open(tester, full: true);
      await tester.pump(const Duration(seconds: 4));
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'Eyes Open canvas');
      expect(await brightFocusEdge(tester, capture), 0,
        reason: 'The passive full-screen art must never receive a focus outline');
      expect(find.byTooltip('Exit full screen'), findsNothing);
      final before = calls.where((c) => c.method == 'setPreset').length;
      await remote(tester, LogicalKeyboardKey.select);
      expect(find.byTooltip('Exit full screen'), findsOneWidget);
      expect(
        focusedTooltip(),
        'Exit full screen',
        reason: 'First remote press must reveal and transfer focus to an actual selectable control, not the canvas',
      );
      expect(
        find.byKey(const Key('visualizer-tv-focused-ring')),
        findsOneWidget,
      );
      expect(await brightFocusEdge(tester, capture), greaterThan(0),
        reason: 'The actual visible focused control keeps its composited white outline');
      expect(calls.where((c) => c.method == 'setPreset').length, before);
      await tester.pump(const Duration(seconds: 4));
      expect(
        find.byTooltip('Exit full screen'),
        findsOneWidget,
        reason:
            'Focused actionable control never disappears beneath remote user',
      );
      await remote(tester, LogicalKeyboardKey.arrowRight);
      expect(focusedTooltip(), 'Pause visuals');
      await remote(tester, LogicalKeyboardKey.select);
      expect(focusedTooltip(), 'Resume visuals');
      expect(last('state')?.arguments['animate'], false);
      await remote(tester, LogicalKeyboardKey.select);
      expect(focusedTooltip(), 'Pause visuals');
      expect(last('state')?.arguments['animate'], true);
      final start = focusedControl();
      await remote(tester, LogicalKeyboardKey.arrowDown);
      expect(focusedControl(), isNot(start));
      expect(
        find.byKey(const Key('visualizer-tv-focused-ring')),
        findsOneWidget,
      );
      await remote(tester, LogicalKeyboardKey.arrowUp);
      expect(
        find.byKey(const Key('visualizer-tv-focused-ring')),
        findsOneWidget,
      );
      await remote(tester, LogicalKeyboardKey.arrowLeft);
      expect(
        find.byKey(const Key('visualizer-tv-focused-ring')),
        findsOneWidget,
      );
      await moveTo(tester, 'Visual source');
      await remote(tester, LogicalKeyboardKey.select);
      expect(find.text('Audio (default)'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(focusedTooltip(), 'Visual source');
      await remote(tester, LogicalKeyboardKey.select);
      await choose(tester, 'Independent signal (silent, not Focus-linked)');
      expect(focusedTooltip(), 'Visual source');
      expect(
        enabled.last,
        false,
        reason: 'Only the passive visual audio tap is disabled',
      );
      await moveTo(tester, 'Choose a visual preset');
      await remote(tester, LogicalKeyboardKey.select);
      await choose(tester, 'Orbital glow');
      expect(last('setPreset')?.arguments, {
        'textureId': 71,
        'preset': 'orbit',
      });
      expect(focusedTooltip(), 'Choose a visual preset');
      await moveTo(tester, 'Automatic preset rotation');
      await remote(tester, LogicalKeyboardKey.select);
      await choose(tester, 'Every 30 seconds');
      expect(focusedTooltip(), 'Automatic preset rotation');
      // Hide is on its own row; vertical traversal must reach it.
      await remote(tester, LogicalKeyboardKey.arrowDown);
      expect(focusedControl(), 'TV hide Visualizer controls');
      await remote(tester, LogicalKeyboardKey.select);
      expect(find.byTooltip('Exit full screen'), findsNothing);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'Eyes Open canvas');
      expect(await brightFocusEdge(tester, capture), 0,
        reason: 'Explicit Hide must also remove the stage outline');
      final count = calls.where((c) => c.method == 'setPreset').length;
      await remote(tester, LogicalKeyboardKey.arrowDown);
      expect(focusedTooltip(), 'Automatic preset rotation');
      expect(
        find.byKey(const Key('visualizer-tv-focused-ring')),
        findsOneWidget,
      );
      expect(calls.where((c) => c.method == 'setPreset').length, count);
      await remote(tester, LogicalKeyboardKey.escape);
      expect(find.byTooltip('Open full screen'), findsOneWidget);
      expect(focusedTooltip(), 'Open full screen');
      expect(calls.where((c) => c.method == 'open'), hasLength(1));
      expect(calls.where((c) => c.method == 'close'), isEmpty);
      expect(taps, 1);
      expect(disposals, 0);
    },
    skip: originalMotion,
  );

  testWidgets(
    'TV fullscreen actual original gallery and rotation use D-pad without restarting renderer',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(960, 540));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final names = ['first.milk', 'second.milk', 'third.milk'];
      int? saved;
      String? lastOriginal;
      int downloads = 0;
      messenger.setMockMethodCallHandler(optionalPack, (call) async {
        switch (call.method) {
          case 'status':
            return {'state': 'ready', 'names': names};
          case 'lastOriginal':
            return lastOriginal;
          case 'rememberOriginal':
            lastOriginal = call.arguments['name'] as String;
            return null;
          case 'originalRotation':
            return saved;
          case 'rememberOriginalRotation':
            saved = call.arguments['seconds'] as int;
            return null;
          case 'downloadOriginal':
            downloads++;
            fail('Offline cached catalog must not download');
          default:
            return null;
        }
      });
      const capture = Key('tv-visualizer-composited-frame');
      await tester.pumpWidget(RepaintBoundary(
        key: capture, child: app(television: true, experimental: true),
      ));
      await open(tester, full: true);
      await tester.pump(const Duration(seconds: 4));
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'Eyes Open canvas');
      expect(await brightFocusEdge(tester, capture), 0,
        reason: 'The passive full-screen art must never receive a focus outline');
      await remote(tester, LogicalKeyboardKey.select);
      expect(focusedTooltip(), 'Exit full screen');
      expect(await brightFocusEdge(tester, capture), greaterThan(0));
      await moveTo(tester, 'Original MilkDrop presets');
      await remote(tester, LogicalKeyboardKey.select);
      expect(find.text('Search presets'), findsOneWidget);
      String? galleryFocus() {
        final tile = FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<ListTile>();
        return tile?.title is Text ? (tile!.title as Text).data : null;
      }

      for (var i = 0; i < 12 && galleryFocus() != 'second.milk'; i++) {
        await remote(tester, LogicalKeyboardKey.arrowDown);
      }
      expect(
        galleryFocus(),
        'second.milk',
        reason: 'Actual verified gallery row receives D-pad focus',
      );
      await remote(tester, LogicalKeyboardKey.select);
      expect(last('setPackPreset')?.arguments, {
        'textureId': 71,
        'name': 'second.milk',
      });
      expect(lastOriginal, 'second.milk');
      expect(focusedTooltip(), 'Original MilkDrop presets');
      await moveTo(tester, 'Automatic preset rotation');
      await remote(tester, LogicalKeyboardKey.select);
      await choose(tester, 'Every 60 seconds');
      expect(saved, 60);
      expect(focusedTooltip(), 'Automatic preset rotation');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(focusedTooltip(), 'Open full screen');
      expect(calls.where((c) => c.method == 'open'), hasLength(1));
      expect(calls.where((c) => c.method == 'close'), isEmpty);
      expect(taps, 1);
      expect(disposals, 0);
      expect(downloads, 0);
    },
    skip: !originalMotion,
  );

  testWidgets('inline visualizer actions have accessible names', (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(app(experimental: true));
      await open(tester);
      for (final label in [
        'Open full screen',
        'Visual source',
        'Close Visualizer',
      ]) {
        final control = find.byTooltip(label);
        expect(control, findsOneWidget);
        expect(
          tester
              .getSemantics(find.bySemanticsLabel(label))
              .getSemanticsData()
              .hasAction(SemanticsAction.tap),
          isTrue,
        );
      }
      await tap(tester, find.byTooltip('Close Visualizer'));
      expect(find.text('Visualizer'), findsOneWidget);
    } finally {
      semantics.dispose();
    }
  });

  for (final (locale, opener, closer, failure) in const [
    (
      Locale('en'),
      'Visualizer',
      'Close Visualizer',
      'Visualizer could not start. Your audio was not changed.',
    ),
    (
      Locale('es'),
      'Visualizador',
      'Cerrar visualizador',
      'No se pudo iniciar el visualizador. El audio no cambió.',
    ),
    (
      Locale('pt', 'BR'),
      'Visualizador',
      'Fechar visualizador',
      'Não foi possível iniciar o visualizador. O áudio não foi alterado.',
    ),
    (
      Locale('fr'),
      'Visualiseur',
      'Fermer le visualiseur',
      'Impossible de démarrer le visualiseur. Votre audio n’a pas été modifié.',
    ),
    (
      Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
      '可视化器',
      '关闭可视化器',
      '可视化器无法启动。音频未更改。',
    ),
  ]) {
    testWidgets(
      'actual Visualizer close and failure use the current name $locale',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          await tester.pumpWidget(app(locale: locale));
          await tap(tester, find.text(opener));
          expect(find.byTooltip(closer), findsOneWidget);
          expect(
            tester
                .getSemantics(find.bySemanticsLabel(closer))
                .getSemanticsData()
                .hasAction(SemanticsAction.tap),
            isTrue,
          );
          await tap(tester, find.byTooltip(closer));
          expect(find.text(opener), findsOneWidget);
          expect(taps, 1);
          rendererAvailable = false;
          await tap(tester, find.text(opener));
          expect(find.text(failure), findsOneWidget);
          expect(find.text(opener), findsOneWidget);
          expect(
            taps,
            1,
            reason: 'failed visual startup never opens an audio tap',
          );
          expect(find.textContaining('Eyes Open'), findsNothing);
          expect(tester.takeException(), isNull);
        } finally {
          semantics.dispose();
        }
      },
    );
  }

  testWidgets('experimental visual source is off by default', (tester) async {
    await tester.pumpWidget(app());
    await open(tester);
    expect(find.byTooltip('Visual source'), findsNothing);
  });

  testWidgets('independent analysis disables passive tap; flow stops PCM', (
    tester,
  ) async {
    await tester.pumpWidget(app(experimental: true, seconds: 4));
    await open(tester);
    expect(enabled.last, isTrue);
    await tap(tester, find.byTooltip('Visual source'));
    await tap(
      tester,
      find.text('Independent signal (silent, not Focus-linked)'),
    );
    expect(enabled.last, isFalse);
    await tester.pump(const Duration(milliseconds: 70));
    expect(last('pcm')?.arguments['samples'], hasLength(1024));
    await tap(tester, find.byTooltip('Visual source'));
    await tap(tester, find.text('Smooth flow (silent)'));
    expect(enabled.last, isFalse);
    final count = calls.where((call) => call.method == 'pcm').length;
    await tester.pump(const Duration(milliseconds: 70));
    expect(calls.where((call) => call.method == 'pcm'), hasLength(count));
    await tap(tester, find.byTooltip('Open full screen'));
    expect(find.byTooltip('Exit full screen'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(disposals, 1);
  });

  testWidgets('untimed mixed playback advances silent visuals and pauses cleanly', (
    tester,
  ) async {
    Widget loop({bool playing = true}) => app(
      experimental: true,
      seconds: -1,
      playing: playing,
    );
    await tester.pumpWidget(loop());
    await open(tester);
    await tap(tester, find.byTooltip('Visual source'));
    await tap(tester, find.text('Independent signal (silent, not Focus-linked)'));
    await tester.pump(const Duration(milliseconds: 100));
    final before = last('pcm')!.arguments['samples'];
    await tester.pump(const Duration(milliseconds: 600));
    expect(last('pcm')!.arguments['samples'], isNot(equals(before)));
    await tap(tester, find.byTooltip('Visual source'));
    await tap(tester, find.text('Smooth flow (silent)'));
    double phase() => (tester.widget<CustomPaint>(find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is ExperimentalVisualFlow,
    )).painter! as ExperimentalVisualFlow).seconds;
    final start = phase();
    await tester.pump(const Duration(milliseconds: 700));
    expect(phase(), greaterThan(start));
    await tester.pumpWidget(loop(playing: false));
    await tester.pump();
    final paused = phase();
    await tester.pump(const Duration(seconds: 2));
    expect(phase(), paused);
    await tester.pumpWidget(loop());
    await tester.pump(const Duration(milliseconds: 500));
    expect(phase(), greaterThan(paused));
    expect(phase(), lessThan(paused + 1));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets(
    'manual Focus reference requires choice and replaces analysis only',
    (tester) async {
      await tester.pumpWidget(app(experimental: true, seconds: 4));
      await open(tester);
      expect(enabled.last, isTrue);
      final mode = find.text(
        'Focus profile reference (slow, not phase-synced)',
      );
      await tap(tester, find.byTooltip('Visual source'));
      await tap(tester, mode);
      expect(find.text('focus-11-gamma-theta-pink.yaml'), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(enabled.last, isTrue);
      await tap(tester, find.byTooltip('Visual source'));
      await tap(tester, mode);
      await tap(tester, find.text('focus-11-gamma-theta-pink.yaml'));
      expect(enabled.last, isFalse);
      await tester.pump(const Duration(milliseconds: 70));
      expect(last('pcm')?.arguments['samples'], hasLength(1024));
      await tap(tester, find.byTooltip('Visual source'));
      await tap(tester, find.text('Audio (default)'));
      expect(enabled.last, isTrue);
    },
  );

  testWidgets('measured UI chooses layers or labels fallback', (tester) async {
    final activity = <bool>[];
    var disposed = 0;
    LabsMeasuredStereoReading? sample;
    LabsMeasuredStereoTap openMeasured() => (
      enable: (value) {
        activity.add(value);
        return true;
      },
      read: () => sample,
      dispose: () {
        disposed++;
      },
    );
    Widget measured({bool seeking = false, bool playing = true}) => app(
      experimental: true,
      openMeasured: openMeasured,
      seeking: seeking,
      playing: playing,
    );
    await tester.pumpWidget(measured());
    await open(tester);
    expect(activity, isEmpty);
    await tap(tester, find.byTooltip('Visual source'));
    await tap(tester, find.text('Measured stereo (experimental)'));
    expect(activity, [true]);
    expect(enabled.last, isFalse);
    expect(
      find.text('Waiting for four seconds of continuous stereo audio…'),
      findsOneWidget,
    );
    expect(
      find.text('Independent visual motion (not measured or Focus-linked).'),
      findsOneWidget,
    );
    await tester.pump(const Duration(milliseconds: 70));
    expect(last('pcm')?.arguments['samples'], hasLength(1024));
    sample = const LabsMeasuredStereoReading(
      pairs: [(leftHz: 201, rightHz: 205)],
      am: (channel: 0, rateHz: 3.75),
    );
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump(const Duration(milliseconds: 70));
    expect(
      find.textContaining(
        'left 201.00 Hz, right 205.00 Hz, difference 4.00 Hz',
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining('Possible amplitude modulation: 3.75 Hz'),
      findsOneWidget,
    );
    expect(last('pcm')?.arguments['samples'], hasLength(1024));
    sample = const LabsMeasuredStereoReading(
      pairs: [(leftHz: 201, rightHz: 205), (leftHz: 333, rightHz: 336)],
    );
    await tester.pump(const Duration(milliseconds: 240));
    final emitted = last('pcm');
    expect(
      find.text(
        'Several distinct stereo pairs were measured. Choose a layer to follow.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('left 201.00 Hz'), findsNothing);
    expect(
      find.text('Independent visual motion (not measured or Focus-linked).'),
      findsOneWidget,
    );
    await tester.pump(const Duration(milliseconds: 70));
    expect(identical(last('pcm'), emitted), isFalse);
    await tap(tester, find.text('Choose measured layer'));
    sample = const LabsMeasuredStereoReading(
      pairs: [(leftHz: 201, rightHz: 205), (leftHz: 400, rightHz: 404)],
    );
    await tester.pump(const Duration(milliseconds: 240));
    await tap(tester, find.textContaining('left 333.00 Hz'));
    expect(
      find.text('Independent visual motion (not measured or Focus-linked).'),
      findsOneWidget,
    );
    expect(find.textContaining('left 333.00 Hz'), findsNothing);
    sample = const LabsMeasuredStereoReading(
      pairs: [(leftHz: 201, rightHz: 205), (leftHz: 333, rightHz: 336)],
    );
    await tester.pump(const Duration(milliseconds: 240));
    await tap(tester, find.text('Choose measured layer'));
    await tap(tester, find.textContaining('left 333.00 Hz'));
    expect(find.textContaining('left 333.00 Hz'), findsOneWidget);
    expect(
      find.text('Independent visual motion (not measured or Focus-linked).'),
      findsNothing,
    );
    sample = const LabsMeasuredStereoReading(
      pairs: [(leftHz: 333.05, rightHz: 335.95), (leftHz: 201, rightHz: 205)],
    );
    await tester.pump(const Duration(milliseconds: 240));
    expect(find.textContaining('left 333.05 Hz'), findsOneWidget);
    sample = const LabsMeasuredStereoReading(
      pairs: [(leftHz: 201, rightHz: 205)],
    );
    await tester.pump(const Duration(milliseconds: 240));
    expect(
      find.text(
        'The selected layer is no longer reliable. Choose a layer again when available.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Independent visual motion (not measured or Focus-linked).'),
      findsOneWidget,
    );
    expect(find.textContaining('left 201.00 Hz'), findsNothing);
    sample = const LabsMeasuredStereoReading(
      pairs: [(leftHz: 333, rightHz: 336)],
      ambiguous: true,
    );
    await tester.pump(const Duration(milliseconds: 240));
    expect(
      find.text('Uncertain stereo measurement. No measured layer is used.'),
      findsOneWidget,
    );
    expect(find.text('Choose measured layer'), findsNothing);
    expect(
      find.text('Independent visual motion (not measured or Focus-linked).'),
      findsOneWidget,
    );
    sample = const LabsMeasuredStereoReading();
    await tester.pump(const Duration(milliseconds: 240));
    expect(
      find.text(
        'The selected layer is no longer reliable. Choose a layer again when available.',
      ),
      findsOneWidget,
    );
    await tester.pumpWidget(measured(seeking: true));
    await tester.pump();
    expect(disposed, 1);
    expect(
      find.text('Waiting for four seconds of continuous stereo audio…'),
      findsOneWidget,
    );
    await tester.pumpWidget(measured());
    await tester.pump();
    expect(activity, [true, true]);
    await tester.pumpWidget(measured(playing: false));
    await tester.pump();
    expect(disposed, 2);
    await tester.pumpWidget(measured());
    await tester.pump();
    await tap(tester, find.byTooltip('Open full screen'));
    sample = const LabsMeasuredStereoReading(
      pairs: [(leftHz: 201, rightHz: 205)],
    );
    await tester.pump(const Duration(milliseconds: 240));
    await tester.pump();
    expect(find.textContaining('left 201.00 Hz'), findsOneWidget);
    await tester.pumpWidget(measured(seeking: true));
    await tester.pumpAndSettle();
    expect(find.textContaining('left 201.00 Hz'), findsNothing);
    expect(
      find.text('Waiting for four seconds of continuous stereo audio…'),
      findsOneWidget,
    );
    expect(disposed, 3);
    await tester.pumpWidget(measured());
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Exit full screen'));
    await tap(tester, find.byTooltip('Visual source'));
    await tap(tester, find.text('Audio (default)'));
    expect(disposed, 4);
    expect(enabled.last, isTrue);
  });

  testWidgets(
    'closing during accepted pack download does not resume rendering',
    (tester) async {
      const pack = MethodChannel('org.ocfproject.ocf.labs/milkdrop');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var phase = 'missing';
      var requested = 0;
      messenger.setMockMethodCallHandler(pack, (call) async {
        if (call.method == 'downloadOriginal') {
          requested++;
          phase = 'working';
          return true;
        }
        if (call.method == 'status')
          return {
            'state': phase,
            'names': ['Verified.milk'],
            'completedBytes': 1,
            'totalBytes': 2,
          };
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(pack, null));
      motionPreviouslyAccepted = true;
      await tester.pumpWidget(app());
      await tester.tap(find.text('Visualizer'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(requested, 1);
      await tester.tap(find.byTooltip('Close Visualizer'));
      await tester.pump();
      phase = 'ready';
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.text('Original MilkDrop presets are ready to use offline.'),
        findsOneWidget,
      );
      expect(find.byType(Texture), findsNothing);
      expect(last('setPackPreset'), isNull);
      expect(requested, 1);
      expect(disposals, 1);
    },
    skip: !originalMotion,
  );

  testWidgets('cold and cached motion need an explicit accessible choice', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 580);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const pack = MethodChannel('org.ocfproject.ocf.labs/milkdrop');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final packCalls = <String>[];
    var ready = false;
    messenger.setMockMethodCallHandler(pack, (call) async {
      packCalls.add(call.method);
      if (call.method == 'status') {
        return ready
            ? {
                'state': 'ready',
                'names': ['Old.milk', 'New.milk'],
              }
            : {'state': 'missing'};
      }
      if (call.method == 'downloadOriginal') ready = true;
      if (call.method == 'lastOriginal') return 'Old.milk';
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(pack, null));
    motionPreviouslyAccepted = false;
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(app(scroll: scroll));
    expect(calls, isEmpty);
    expect(motionCalls, isEmpty);
    expect(packCalls, isEmpty);
    await open(tester);
    expect(find.text('Original visuals can flash rapidly'), findsOneWidget);
    expect(
      tester.getRect(find.byType(AlertDialog)).width,
      lessThanOrEqualTo(320),
    );
    final decline = find.widgetWithText(TextButton, 'Not now');
    expect(tester.widget<TextButton>(decline).autofocus, true);
    expect(find.byType(Texture), findsNothing);
    expect(taps, 0);
    expect(packCalls, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Visualizer'), findsOneWidget);
    expect(motionCalls, ['accepted']);
    expect(calls, isEmpty);
    expect(packCalls, isEmpty);
    expect(enabled, isEmpty);
    expect(disposals, 0);

    // A warm/pre-existing cache and Back dismissal must not bypass disclosure.
    ready = true;
    await open(tester);
    expect(find.text('Start visuals'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(packCalls, isEmpty);
    expect(calls, isEmpty);
    expect(motionPreviouslyAccepted, false);

    ready = false;
    await open(tester);
    await tap(tester, find.text('Start visuals'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(motionCalls.where((method) => method == 'accept'), hasLength(1));
    expect(
      packCalls.where((method) => method == 'downloadOriginal'),
      hasLength(1),
    );
    expect(last('setPackPreset')?.arguments['name'], 'New.milk');
    expect(last('state')?.arguments['animate'], true);
    expect(taps, 1);
    await tap(tester, find.byTooltip('Close Visualizer'));
    expect(disposals, 1);

    // Recreate the viewer as on restart; the device choice and cache carry over.
    await tester.pumpWidget(const SizedBox.shrink());
    calls.clear();
    enabled.clear();
    await tester.pumpWidget(app(reduced: true, scroll: scroll));
    await open(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(
      packCalls.where((method) => method == 'downloadOriginal'),
      hasLength(1),
    );
    expect(motionCalls.where((method) => method == 'accept'), hasLength(1));
    expect(find.byType(Texture), findsOneWidget);
    expect(
      calls.where(
        (call) => call.method == 'state' && call.arguments['animate'] == true,
      ),
      isEmpty,
    );
    expect(enabled.where((value) => value), isEmpty);
    final selections = calls
        .where((call) => call.method == 'setPackPreset')
        .length;
    await tester.pump(const Duration(seconds: 61));
    expect(
      calls.where((call) => call.method == 'setPackPreset'),
      hasLength(selections),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }, skip: !originalMotion);

  testWidgets('without original motion, no choice is required', (tester) async {
    motionPreviouslyAccepted = false;
    await tester.pumpWidget(app());
    await open(tester);
    expect(find.byType(Texture), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(motionCalls, isEmpty);
  }, skip: originalMotion);

  testWidgets('first iOS texture identifier zero is valid through close', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return switch (call.method) {
            'open' => 0,
            'setPreset' || 'setPackPreset' => true,
            _ => null,
          };
        });
    await tester.pumpWidget(app());
    await open(tester);
    expect(tester.widget<Texture>(find.byType(Texture)).textureId, 0);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(last('close')?.arguments['id'], 0);
  });

  test('fullscreen witness never admits a replacement ID or missing audio owner', () {
    const replaced = ProjectMFullscreenWitness(allIds: [0, 1], visibleIds: [0, 1],
      inlineIds: [1], fullIds: [0], keyedIds: [0, 1], inlineCount: 1,
      viewerCount: 1, audioPlaying: true);
    expect(replaced.preservesIdentity(0), isFalse);
    const lost = ProjectMFullscreenWitness(allIds: [0], visibleIds: [0],
      inlineIds: [0], fullIds: [], keyedIds: [0], inlineCount: 1,
      viewerCount: 0, audioPlaying: false);
    expect(lost.settled(0, fullscreen: false), isFalse);
  });

  testWidgets('iOS proof bounded fullscreen exit preserves same texture through transition', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final names = List.generate(552, (i) => 'Original $i.milk');
    messenger.setMockMethodCallHandler(optionalPack, (call) async {
      return switch (call.method) {
        'status' => {'state': 'ready', 'names': names},
        'lastOriginal' => names.first,
        'originalRotation' => 0,
        'rememberOriginal' => null,
        _ => null,
      };
    });
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'open' => 0,
        'setPreset' || 'setPackPreset' => true,
        _ => null,
      };
    });
    await tester.pumpWidget(app(experimental: true));
    await open(tester);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.widget<Texture>(find.byType(Texture)).textureId, 0);
    Future<void> proofTap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.pump();
      await tester.tap(target.hitTestable());
      await tester.pump(); // Fake test clock starts the route's reverse animation.
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tap(tester, find.byTooltip('Open full screen'));
    expect(find.byTooltip('Exit full screen'), findsOneWidget);
    expect(ProjectMFullscreenWitness.inspect(tester).settled(0, fullscreen: true), isTrue);
    await proofTap(find.byTooltip('Exit full screen'));
    var witness = ProjectMFullscreenWitness.inspect(tester);
    // Reproduces the historical .single exception at the exact 200 ms exit.
    expect(witness.allIds, [0,0]);
    expect(witness.viewerCount, 1);
    expect(witness.preservesIdentity(0), isTrue);
    expect(witness.settled(0, fullscreen: false), isFalse);
    expect(() => tester.widget<Texture>(find.byType(Texture)), throwsStateError);
    for (var i=0; i<15 && !witness.settled(0, fullscreen: false); i++) {
      await tester.pump(const Duration(milliseconds: 40));
      witness = ProjectMFullscreenWitness.inspect(tester);
      expect(witness.preservesIdentity(0), isTrue);
    }
    expect(witness.settled(0, fullscreen: false), isTrue);
    expect(tester.widget<Texture>(find.byType(Texture)).textureId, 0);
    expect(find.byType(LabsProjectMViewer), findsNothing);
    expect(taps, 1);
    expect(disposals, 0);
    expect(calls.where((c) => c.method == 'open'), hasLength(1));
    expect(calls.where((c) => c.method == 'close'), isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }, skip: !originalMotion);

  testWidgets('2x layout reuses one texture and passive audio tap', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 580);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app());
    expect(calls, isEmpty);
    await open(tester);
    expect(tester.getSize(find.byType(Texture)).height, 148);
    expect(tester.widget<Texture>(find.byType(Texture)).textureId, 71);
    expect(last('open')?.arguments['preset'], 'square');
    expect(last('state')?.arguments['keepScreenOn'], false);
    await tap(tester, find.byTooltip('Open full screen'));
    expect(tester.getSize(find.byType(Texture)), const Size(320, 580));
    expect(tester.widget<Texture>(find.byType(Texture)).textureId, 71);
    expect(last('state')?.arguments['keepScreenOn'], true);
    await tap(tester, find.byTooltip('Pause visuals'));
    expect(enabled.last, false);
    expect(last('state')?.arguments['keepScreenOn'], true);
    await tap(tester, find.byTooltip('Exit full screen'));
    expect(find.byType(LabsProjectMViewer), findsNothing);
    expect(tester.widget<Texture>(find.byType(Texture)).textureId, 71);
    expect(last('state')?.arguments['keepScreenOn'], false);
    expect(find.byTooltip('Resume visuals'), findsOneWidget);
    expect(taps, 1);
    expect(calls.where((c) => c.method == 'open'), hasLength(1));
    expect(last('close'), isNull);
    await tap(tester, find.byTooltip('Close Visualizer'));
    expect(last('close')?.arguments, {'id': 71});
    expect(disposals, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('full-screen wake follows foreground and actual playback', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    expect(calls, isEmpty);
    await open(tester, full: true);

    void expectFullScreenState(bool active) {
      expect(find.byType(LabsProjectMViewer), findsOneWidget);
      expect(last('state')?.arguments, {
        'id': 71,
        'animate': active,
        'keepScreenOn': active,
      });
      expect(enabled.last, active);
    }

    try {
      expectFullScreenState(true);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expectFullScreenState(false);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expectFullScreenState(true);

      // Parent playback state, not a visualizer control, determines whether
      // full-screen rendering may keep the display awake.
      await tester.pumpWidget(app(playing: false));
      expectFullScreenState(false);
      await tester.pumpWidget(app());
      expectFullScreenState(true);

      // Resuming the app must not reacquire the display while audio is stopped.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expectFullScreenState(false);
      await tester.pumpWidget(app(playing: false));
      expectFullScreenState(false);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expectFullScreenState(false);
      await tester.pumpWidget(app());
      expectFullScreenState(true);
      expect(calls.where((call) => call.method == 'open'), hasLength(1));
      expect(taps, 1);
      expect(disposals, 0);
      expect(tester.takeException(), isNull);
    } finally {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }
  });

  testWidgets('downloaded pack never inherits built-in animation or rotation', (
    tester,
  ) async {
    const pack = MethodChannel('org.ocfproject.ocf.labs/milkdrop');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(pack, (call) async {
      expect(call.method, 'status');
      return {
        'state': 'ready',
        'names': ['Original first.milk', 'Original second.milk'],
      };
    });
    addTearDown(() => messenger.setMockMethodCallHandler(pack, null));
    await tester.pumpWidget(app());
    await open(tester);
    await tap(tester, find.byTooltip('Automatic preset rotation'));
    await tap(tester, find.text('Every 30 seconds'));
    expect(last('setPackPreset'), isNull);
    await tap(tester, find.byTooltip('Original MilkDrop presets'));
    expect(last('setPackPreset'), isNull);
    await tap(tester, find.text('Original first.milk'));
    expect(last('setPackPreset')?.arguments, {
      'textureId': 71,
      'name': 'Original first.milk',
    });
    expect(find.text('Still preview'), findsOneWidget);
    expect(find.byTooltip('Automatic preset rotation'), findsNothing);
    expect(enabled.last, false);
    await tester.pump(const Duration(seconds: 61));
    expect(calls.where((call) => call.method == 'setPackPreset'), hasLength(1));
    await tap(tester, find.byTooltip('Choose a visual preset'));
    await tap(tester, find.text('Drifting squares'));
    expect(find.byTooltip('Automatic preset rotation'), findsOneWidget);
    expect(enabled.last, true);
    await tester.pump(const Duration(seconds: 31));
    expect(last('setPreset')?.arguments['preset'], 'orbit');
  }, skip: originalMotion);

  testWidgets('automatic first-use download and all 552 shuffled originals', (
    tester,
  ) async {
    const pack = MethodChannel('org.ocfproject.ocf.labs/milkdrop');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final names = List.generate(552, (i) => 'Original $i.milk');
    String? previous = names.first;
    var downloads = 0;
    bool ready = false, failInitially = false;
    List<String> selections() => calls
        .where((call) => call.method == 'setPackPreset')
        .map((call) => call.arguments['name'] as String)
        .toList();
    messenger.setMockMethodCallHandler(pack, (call) async {
      switch (call.method) {
        case 'status':
          return ready
              ? {'state': 'ready', 'names': names}
              : {'state': failInitially ? 'error' : 'missing'};
        case 'downloadOriginal':
          downloads++;
          ready = true;
          return true;
        case 'lastOriginal':
          return previous;
        case 'rememberOriginal':
          previous = call.arguments['name'] as String;
          return null;
        default:
          throw StateError('unexpected pack method');
      }
    });
    addTearDown(() => messenger.setMockMethodCallHandler(pack, null));
    await tester.pumpWidget(app());
    await tester.pump();
    expect(downloads, 0);
    expect(selections(), isEmpty);
    await open(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(downloads, 1);
    expect(selections(), hasLength(1));
    expect(selections().first, isNot(names.first));
    expect(last('state')?.arguments['animate'], true);
    for (var i = 1; i <= names.length; i++) {
      await tester.pump(const Duration(seconds: 30));
      await tester.pump();
    }
    final played = selections();
    expect(played, hasLength(553));
    expect(played.take(552).toSet(), names.toSet());
    expect(played.take(552).toList(), isNot(names));
    expect(played[551], isNot(played[552]));
    await tap(tester, find.byTooltip('Pause visuals'));
    await tester.pump(const Duration(seconds: 31));
    expect(selections(), hasLength(553));
    final lastPicked = previous;
    await tap(tester, find.byTooltip('Close Visualizer'));
    await open(tester);
    expect(downloads, 1); // Native storage cache can reopen with no network.
    expect(selections().last, isNot(lastPicked));
    expect(selections(), hasLength(554));

    // An offline first run displays a reachable retry, not an endless spinner.
    await tap(tester, find.byTooltip('Close Visualizer'));
    ready = false;
    failInitially = true;
    await open(tester);
    expect(find.text('Retry MilkDrop setup'), findsOneWidget);
    expect(downloads, 1);
    await tap(tester, find.text('Retry MilkDrop setup'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(downloads, 2);
    expect(last('state')?.arguments['animate'], true);
  }, skip: !originalMotion);

  testWidgets('search selects a named gallery row and remembers only accepted loads', (
    tester,
  ) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final choices = ['first.milk', 'second.milk', 'third.milk'];
    String? remembered = choices.first;
    int? savedRotation;
    messenger.setMockMethodCallHandler(optionalPack, (call) async {
      switch (call.method) {
        case 'status':
          return {'state': 'ready', 'names': choices};
        case 'lastOriginal':
          return remembered;
        case 'rememberOriginal':
          remembered = call.arguments['name'] as String;
          return null;
        case 'originalRotation':
          return savedRotation;
        case 'rememberOriginalRotation':
          savedRotation = call.arguments['seconds'] as int;
          return null;
        default:
          fail('Cached original gallery must not request another download');
      }
    });

    await tester.pumpWidget(app());
    await open(tester);
    await tap(tester, find.byTooltip('Automatic preset rotation'));
    await tap(tester, find.text('Off'));
    expect(savedRotation, 0);
    final prior = remembered;
    expect(choices, contains(prior));
    final requested = choices.firstWhere((name) => name != prior);

    Future<void> select() async {
      await tap(tester, find.byTooltip('Original MilkDrop presets'));
      await tester.enterText(find.byType(TextField), requested);
      await tester.pumpAndSettle();
      final row = find.widgetWithText(ListTile, requested);
      expect(row, findsOneWidget);
      expect(tester.widget<ListTile>(row).onTap, isNotNull);
      await tap(tester, row);
      expect(find.byType(TextField), findsNothing);
      expect(last('setPackPreset')?.arguments['name'], requested);
    }

    acceptPreset = false;
    await select();
    expect(remembered, prior);
    await tester.pump(const Duration(seconds: 5));
    acceptPreset = true;
    await select();
    expect(remembered, requested);
  }, skip: !originalMotion);

  testWidgets('offline Original rotation choices survive viewer recreation', (
    tester,
  ) async {
    const pack = MethodChannel('org.ocfproject.ocf.labs/milkdrop');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final choices = ['first.milk', 'second.milk', 'third.milk'];
    int? saved;
    String? lastOriginal;
    List<MethodCall> loads() =>
        calls.where((call) => call.method == 'setPackPreset').toList();
    messenger.setMockMethodCallHandler(pack, (call) async {
      switch (call.method) {
        case 'status':
          return {'state': 'ready', 'names': choices};
        case 'lastOriginal':
          return lastOriginal;
        case 'rememberOriginal':
          lastOriginal = call.arguments['name'] as String;
          return null;
        case 'originalRotation':
          return saved;
        case 'rememberOriginalRotation':
          saved = call.arguments['seconds'] as int;
          return null;
        default:
          fail('Cached Originals must not request a download: $call');
      }
    });
    addTearDown(() => messenger.setMockMethodCallHandler(pack, null));

    Future<void> recreate() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pumpWidget(app());
      await open(tester);
    }

    await recreate();
    await tap(tester, find.byTooltip('Automatic preset rotation'));
    await tap(tester, find.text('Off'));
    expect(saved, 0);
    final beforeOff = lastOriginal;
    await recreate();
    expect(lastOriginal, isNot(beforeOff));
    expect(last('state')?.arguments['animate'], true);
    var count = loads().length;
    await tester.pump(const Duration(seconds: 121));
    expect(loads(), hasLength(count));

    await tap(tester, find.byTooltip('Automatic preset rotation'));
    await tap(tester, find.text('Every 120 seconds'));
    expect(saved, 120);
    final beforeSlow = lastOriginal;
    await recreate();
    expect(lastOriginal, isNot(beforeSlow));
    count = loads().length;
    await tester.pump(const Duration(seconds: 119));
    expect(loads(), hasLength(count));
    await tester.pump(const Duration(seconds: 2));
    expect(loads(), hasLength(count + 1));

    await tap(tester, find.byTooltip('Choose a visual preset'));
    await tap(tester, find.text('Drifting squares'));
    await tap(tester, find.byTooltip('Automatic preset rotation'));
    await tap(tester, find.text('Every 60 seconds'));
    expect(saved, 120);
    await recreate();
    expect(saved, 120);
  }, skip: !originalMotion);

  testWidgets('only full screen owns system bars and Back restores them', (
    tester,
  ) async {
    final modes = <bool>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(systemBars, (call) async {
      expect(call.method, 'immersive');
      modes.add(call.arguments as bool);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(systemBars, null));
    await tester.pumpWidget(app());
    await open(tester);
    expect(modes, isEmpty);
    await tap(tester, find.byTooltip('Open full screen'));
    expect(modes, [true]);
    await tester.pump(const Duration(seconds: 4));
    expect(find.byTooltip('Exit full screen'), findsNothing);
    await tester.tapAt(const Offset(250, 300));
    await tester.pumpAndSettle();
    expect(modes, [true]);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(modes, [true, false]);
    expect(find.byTooltip('Open full screen'), findsOneWidget);
    await tap(tester, find.byTooltip('Open full screen'));
    await tester.pumpWidget(const SizedBox());
    expect(modes, [true, false, true, false]);
  });

  testWidgets(
    'idle hides controls, touch reveals, a popup keeps them visible',
    (tester) async {
      await tester.pumpWidget(app());
      await open(tester, full: true);
      await tester.pump(const Duration(seconds: 4));
      expect(find.byTooltip('Exit full screen'), findsNothing);
      await tester.tapAt(const Offset(250, 300));
      await tester.pump();
      expect(find.byTooltip('Exit full screen'), findsOneWidget);
      await tap(tester, find.byTooltip('Choose a visual preset'));
      await tester.pump(const Duration(seconds: 4));
      expect(find.byTooltip('Exit full screen'), findsOneWidget);
      await tap(tester, find.text('Orbital glow'));
      expect(last('setPreset')?.arguments, {
        'textureId': 71,
        'preset': 'orbit',
      });
      await tester.pump(const Duration(seconds: 4));
      expect(find.byTooltip('Exit full screen'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(find.byTooltip('Exit full screen'), findsOneWidget);
    },
  );

  testWidgets(
    'manual choices work while paused and rotation follows actual playback',
    (tester) async {
      await tester.pumpWidget(app());
      await open(tester);
      expect(last('setPreset'), isNull);
      await tester.pump(const Duration(seconds: 40));
      expect(last('setPreset'), isNull);
      await tap(tester, find.byTooltip('Automatic preset rotation'));
      await tap(tester, find.text('Every 30 seconds'));
      await tester.pump(const Duration(seconds: 31));
      expect(last('setPreset')?.arguments['preset'], 'orbit');
      await tap(tester, find.byTooltip('Pause visuals'));
      await tester.pump(const Duration(seconds: 40));
      expect(calls.where((c) => c.method == 'setPreset'), hasLength(1));
      await tap(tester, find.byTooltip('Choose a visual preset'));
      await tap(tester, find.text('Flowing ribbons'));
      expect(last('setPreset')?.arguments['preset'], 'ribbons');
      await tap(tester, find.byTooltip('Resume visuals'));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 40));
      expect(calls.where((c) => c.method == 'setPreset'), hasLength(2));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 31));
      expect(last('setPreset')?.arguments['preset'], 'square');
      await tester.pumpWidget(app(playing: false));
      await tester.pump(const Duration(seconds: 40));
      expect(calls.where((c) => c.method == 'setPreset'), hasLength(3));
    },
  );

  testWidgets(
    'Reduce Motion and assisted navigation keep a reachable still view',
    (tester) async {
      await tester.pumpWidget(app(reduced: true, accessible: true));
      await open(tester, full: true);
      await tester.pump(const Duration(seconds: 5));
      expect(find.byTooltip('Exit full screen').hitTestable(), findsOneWidget);
      expect(find.text('Reduce Motion is on'), findsOneWidget);
      expect(find.byTooltip('Pause visuals'), findsNothing);
      expect(find.byTooltip('Resume visuals'), findsNothing);
      expect(last('state')?.arguments, {
        'id': 71,
        'animate': false,
        'keepScreenOn': true,
      });
      try {
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        expect(last('state')?.arguments, {
          'id': 71,
          'animate': false,
          'keepScreenOn': false,
        });
      } finally {
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pump();
      }
      expect(last('state')?.arguments, {
        'id': 71,
        'animate': false,
        'keepScreenOn': true,
      });
      expect(find.byTooltip('Pause visuals'), findsNothing);
      expect(find.byTooltip('Resume visuals'), findsNothing);
      await tap(tester, find.byTooltip('Automatic preset rotation'));
      await tap(tester, find.text('Every 30 seconds'));
      await tester.pump(const Duration(seconds: 31));
      expect(last('setPreset'), isNull);
      await tap(tester, find.byTooltip('Choose a visual preset'));
      await tap(tester, find.text('Orbital glow'));
      expect(last('setPreset')?.arguments['preset'], 'orbit');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('rejected preset does not change the selected scene', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await open(tester);
    acceptPreset = false;
    await tap(tester, find.byTooltip('Choose a visual preset'));
    await tap(tester, find.text('Orbital glow'));
    expect(find.text('Drifting squares'), findsOneWidget);
    expect(last('close'), isNull);
  });
  testWidgets('scrolling inline preview out of view suspends rendering', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(app(scroll: scroll));
    await open(tester);
    expect(last('state')?.arguments['animate'], true);
    await tap(tester, find.byTooltip('Automatic preset rotation'));
    await tap(tester, find.text('Every 30 seconds'));
    scroll.jumpTo(1000);
    await tester.pump();
    expect(last('state')?.arguments['animate'], false);
    await tester.pump(const Duration(seconds: 31));
    expect(last('setPreset'), isNull);
    scroll.jumpTo(0);
    await tester.pump();
    expect(last('state')?.arguments['animate'], true);
    await tester.pump(const Duration(seconds: 31));
    expect(last('setPreset')?.arguments['preset'], 'orbit');
  });
}
