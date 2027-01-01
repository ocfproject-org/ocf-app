// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'experimental_visual_source.dart';
import 'l10n/strings.dart';
import 'labs_measured_stereo.dart';
import 'labs_milkdrop_gallery.dart';
import 'labs_projectm_viewer.dart';
import 'visual_focus_reference.dart';

const labsProjectMEnabled =
    bool.fromEnvironment('OCF_PRIVATE_LABS') ||
    bool.fromEnvironment('OCF_MAIN_PROJECTM_ANDROID');
const mainLinuxEyesOpen = bool.fromEnvironment('OCF_MAIN_PROJECTM_LINUX');

// This is deliberately not an ordinary production iOS capability. The
// separate native proof package must include and verify all three layers.
const iosProjectMProofEnabled =
    bool.fromEnvironment('OCF_IOS_PROJECTM_PROOF') &&
    bool.fromEnvironment('OCF_IOS_PROJECTM_ANALYSIS_PROOF') &&
    labsOriginalMotion &&
    experimentalVisualSourcesEnabled;

Future<bool> detectIOSProjectMProof({
  bool enabled = iosProjectMProofEnabled,
}) async {
  if (!enabled) return false;
  try {
    return await _renderer.invokeMethod<bool>('available')
            .timeout(const Duration(seconds: 2)) ==
        true;
  } on Object {
    return false;
  }
}


/// Availability is tied to a packaged backend and active OCF playback, not
/// the listening entry point. Audio and rendering never depend on each other.
bool canShowEyesOpen({
  required bool isAndroid,
  required bool hasAudioEngine,
  required bool hasPlayback,
  bool enabled = labsProjectMEnabled,
  bool hasLinuxBackend = false,
  bool hasIOSBackend = false,
}) =>
    ((enabled && isAndroid) || hasLinuxBackend || hasIOSBackend) &&
    hasAudioEngine &&
    hasPlayback;
const _renderer = MethodChannel('org.ocfproject.ocf.labs/visualizer');
const _presets = ['square', 'orbit', 'ribbons'];
Object? _rendererHandlerOwner;

typedef LabsVisualAudio = ({
  void Function(bool) enable,
  Float32List? Function() read,
  VoidCallback dispose,
});

/// The inline tile owns the texture and passive audio tap. Full screen shows
/// the same texture instead of opening another renderer or restarting audio.
class LabsProjectMInline extends StatefulWidget {
  const LabsProjectMInline({
    super.key,
    required this.audioPlaying,
    required this.openAudio,
    this.positionSeconds = 0,
    this.readPositionSeconds,
    this.experimentalSources = experimentalVisualSourcesEnabled,
    this.openMeasured,
    this.measuredSeeking = false,
  });

  final bool audioPlaying;
  final double positionSeconds;
  final double Function()? readPositionSeconds;
  final bool experimentalSources;
  final LabsMeasuredStereoTap? Function()? openMeasured;
  final bool measuredSeeking;
  final LabsVisualAudio Function() openAudio;

  @override
  State<LabsProjectMInline> createState() => _LabsProjectMInlineState();
}

class _LabsProjectMInlineState extends State<LabsProjectMInline>
    with WidgetsBindingObserver {
  final _changes = ValueNotifier(0);
  final _menuOpen = ValueNotifier(false);
  final _textureKey = const ValueKey('labs-projectm-texture');
  final _inlineBounds = GlobalKey(debugLabel: 'Eyes Open inline viewport');
  final _fullscreenEntryFocus = FocusNode(debugLabel: 'TV Visualizer fullscreen entry');
  ScrollPosition? _scroll;
  bool _inlineVisible = true, _visibilityQueued = false;
  Route<void>? _fullScreen;
  Timer? _frames, _rotation, _flowFrames;
  LabsVisualAudio? _audio;
  int? _texture;
  int _seconds = 0;
  int _packSeconds = 30;
  List<String> _packNames = const [];
  List<String> _packDeck = [];
  final _shuffleRandom = math.Random();
  bool _preparingOriginals = false, _originalSetupFailed = false;
  double? _originalProgress;
  String _preset = _presets.first;
  String? _packPreset;
  bool _loadingPackStill = false;
  bool _galleryAvailable = false;
  bool _originalMotionAccepted = false;
  bool get _canUsePack => !labsOriginalMotion || _originalMotionAccepted;
  bool _opening = false, _failed = false, _held = false;
  bool _foreground = true, _reduced = false;
  bool _running = false, _keepScreenOn = false;
  bool _pcmBusy = false, _presetBusy = false;
  ExperimentalVisualSource _source = ExperimentalVisualSource.audio;
  double _flowPosition = 0;
  // Mixed/looped playback may have neither a seekable track nor timeline clock.
  // Keep a visual-only elapsed clock while a source is actively rendering.
  double _untrackedVisualPosition = 0;
  VisualFocusReference? _reference;
  final _referenceClock = Stopwatch();
  final _measuredClock = Stopwatch();
  LabsMeasuredStereoTap? _measuredTap;
  LabsMeasuredStereoReading? _measurement;
  MeasuredStereoPair? _selectedMeasuredPair;
  Timer? _measuredPoll;
  bool _measuredUnavailable = false;

  void _refreshMeasuredFullscreen() {
    if (_fullScreen == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _fullScreen != null) _changes.value++;
    });
  }

  void _syncMeasured(bool shouldRun) {
    if (!shouldRun) {
      final hadStatus = _measurement != null || _measuredUnavailable;
      _measuredPoll?.cancel();
      _measuredPoll = null;
      _measuredTap?.dispose();
      _measuredTap = null;
      _measurement = null;
      _measuredUnavailable = false;
      _measuredClock
        ..stop()
        ..reset();
      if (hadStatus) _refreshMeasuredFullscreen();
      return;
    }
    if (_measuredPoll != null || _measuredUnavailable) return;
    final tap = widget.openMeasured?.call();
    if (tap == null || !tap.enable(true)) {
      tap?.dispose();
      _measuredUnavailable = true;
      _refreshMeasuredFullscreen();
      return;
    }
    _measuredTap = tap;
    _measuredClock.start();
    _measuredPoll = Timer.periodic(const Duration(milliseconds: 220), (_) {
      final reading = tap.read();
      if (!mounted || !identical(_measuredTap, tap)) return;
      if (identical(reading, _measurement)) return;
      _measurement = reading;
      _changed();
    });
  }

  MeasuredStereoPair? get _activeMeasuredPair =>
      _measurement?.pairForSelection(_selectedMeasuredPair);

  String _measuredPairLabel(BuildContext context, MeasuredStereoPair pair) =>
      ocfStrings(context).labsMeasuredCandidate(
        pair.leftHz.toStringAsFixed(2),
        pair.rightHz.toStringAsFixed(2),
        (pair.rightHz - pair.leftHz).abs().toStringAsFixed(2),
      );

  String _measuredStatus(BuildContext context) {
    final words = ocfStrings(context);
    if (_measuredUnavailable) return words.labsMeasuredUnavailable;
    final value = _measurement;
    if (value == null) return words.labsMeasuredWaiting;
    if (value.ambiguous) return words.labsMeasuredAmbiguous;
    final pair = _activeMeasuredPair;
    if (pair == null) {
      if (_selectedMeasuredPair != null) return words.labsMeasuredLayerLost;
      if (value.pairs.length > 1 && value.selectablePairs.isNotEmpty) {
        return words.labsMeasuredMultiple;
      }
      return words.labsMeasuredNoSignal;
    }
    final candidate = _measuredPairLabel(context, pair);
    final am = value.am;
    if (am == null) return candidate;
    return '$candidate\n${words.labsMeasuredModulation(am.rateHz.toStringAsFixed(2))}';
  }

  Future<void> _chooseMeasuredLayer() async {
    if (_menuOpen.value) return;
    final choices =
        _measurement?.selectablePairs ?? const <MeasuredStereoPair>[];
    if (choices.isEmpty) return;
    final words = ocfStrings(context);
    _setMenuOpen(true);
    final choice = await showDialog<MeasuredStereoPair>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(words.labsMeasuredChooseLayer),
        children: [
          for (final pair in choices)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(pair),
              child: Text(_measuredPairLabel(context, pair)),
            ),
        ],
      ),
    );
    if (!mounted) return;
    _setMenuOpen(false);
    if (choice == null || _source != ExperimentalVisualSource.measured) return;
    // Recheck after the dialog; never drive from a stale snapshot.
    final current = _measurement?.pairForSelection(choice);
    if (current == null) return;
    _selectedMeasuredPair = current;
    _changed();
  }

  double get _playbackPosition =>
      widget.readPositionSeconds?.call() ?? widget.positionSeconds;

  double get _visualPosition {
    final position = _playbackPosition;
    return position.isFinite && position >= 0
        ? position
        : _untrackedVisualPosition;
  }

  Future<void> _showVisualSources() async {
    if (_menuOpen.value) return;
    final words = ocfStrings(context);
    _setMenuOpen(true);
    final source = await showDialog<ExperimentalVisualSource>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(words.labsVisualSource),
        children: [
          for (final (source, label) in [
            (ExperimentalVisualSource.audio, words.labsVisualSourceAudio),
            (
              ExperimentalVisualSource.independent,
              words.labsVisualSourceIndependent,
            ),
            (
              ExperimentalVisualSource.reference,
              words.labsVisualSourceReference,
            ),
            if (widget.openMeasured != null)
              (
                ExperimentalVisualSource.measured,
                words.labsVisualSourceMeasured,
              ),
            (ExperimentalVisualSource.flow, words.labsVisualSourceFlow),
          ])
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(source),
              child: Text(label),
            ),
        ],
      ),
    );
    if (!mounted) return;
    _setMenuOpen(false);
    if (source != null) await _chooseSource(source);
  }

  Future<void> _chooseSource(ExperimentalVisualSource source) async {
    if (source == ExperimentalVisualSource.reference) {
      final words = ocfStrings(context);
      _setMenuOpen(true);
      final profile = await showDialog<VisualFocusReference>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(words.labsVisualSourceReference),
          children: [
            for (final profile in visualFocusReferences)
              SimpleDialogOption(
                onPressed: () => Navigator.of(context).pop(profile),
                child: Text(profile.id),
              ),
          ],
        ),
      );
      if (!mounted) return;
      _setMenuOpen(false);
      if (profile == null) return;
      _reference = profile;
      _referenceClock.reset();
    }
    if (!mounted) return;
    _setSource(source);
  }

  void _setSource(ExperimentalVisualSource source) {
    if (_source != source) {
      _untrackedVisualPosition = 0;
      _selectedMeasuredPair = null;
    }
    _source = source;
    _flowPosition = _visualPosition;
    _audio?.enable(_running && source == ExperimentalVisualSource.audio);
    _sync();
    _changed();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
    if (!labsOriginalMotion) unawaited(_checkGallery());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scroll = Scrollable.maybeOf(context)?.position;
    if (_scroll != scroll) {
      _scroll?.removeListener(_scheduleVisibility);
      _scroll = scroll;
      _scroll?.addListener(_scheduleVisibility);
    }
    _scheduleVisibility();
    final reduce =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.reduceMotionOf(context);
    if (reduce != _reduced) {
      _reduced = reduce;
      _sync();
    }
  }

  @override
  void didUpdateWidget(covariant LabsProjectMInline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.measuredSeeking && !oldWidget.measuredSeeking) {
      _selectedMeasuredPair = null;
    }
    if (oldWidget.audioPlaying != widget.audioPlaying ||
        oldWidget.measuredSeeking != widget.measuredSeeking)
      _sync();
    if (_source == ExperimentalVisualSource.flow &&
        widget.audioPlaying &&
        _foreground &&
        !_reduced &&
        !_held &&
        (_fullScreen != null || _inlineVisible) &&
        oldWidget.positionSeconds != widget.positionSeconds) {
      _flowPosition = _visualPosition;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _fullScreen != null) _changes.value++;
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  void _scheduleVisibility() {
    if (_visibilityQueued) return;
    _visibilityQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _visibilityQueued = false;
      if (!mounted) return;
      final scroll = _scroll;
      final box = _inlineBounds.currentContext?.findRenderObject();
      final viewport = RenderAbstractViewport.maybeOf(box);
      var visible = true;
      if (scroll != null &&
          scroll.hasViewportDimension &&
          scroll.hasPixels &&
          box != null &&
          viewport != null) {
        final start = viewport.getOffsetToReveal(box, 0).offset;
        final end =
            viewport.getOffsetToReveal(box, 1).offset +
            scroll.viewportDimension;
        visible =
            end > scroll.pixels &&
            start < scroll.pixels + scroll.viewportDimension;
      }
      if (_inlineVisible == visible) return;
      _inlineVisible = visible;
      _sync();
    });
  }

  Future<void> _checkGallery() async {
    final available = await labsMilkDropGalleryAvailable();
    if (!mounted || !available) return;
    _galleryAvailable = true;
    _changed();
  }

  Future<void> _chooseFromPack(BuildContext context) async {
    if (!_canUsePack ||
        !_galleryAvailable ||
        _texture == null ||
        _menuOpen.value ||
        _preparingOriginals)
      return;
    _setMenuOpen(true);
    try {
      final name = await showLabsMilkDropGallery(
        context,
        closeReaderBeforeRemove: iosProjectMProofEnabled &&
                !kIsWeb &&
                defaultTargetPlatform == TargetPlatform.iOS &&
                _fullScreen == null
            ? _closeReaderForRemoval
            : null,
      );
      if (!mounted || name == null) return;
      if (labsOriginalMotion) {
        final names = await labsOriginalPresetNames();
        if (!mounted) return;
        _packNames = names;
        _resetDeck(name, omit: true);
      }
      if (!await _selectPack(name) && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(labsMilkDropLoadFailure(context))),
        );
      }
    } finally {
      _setMenuOpen(false);
    }
  }

  void _setMenuOpen(bool open) {
    if (!mounted) return;
    _menuOpen.value = open;
    _armRotation();
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    _changes.value++;
  }

  Future<void> _open() async {
    if (_opening || _texture != null) return;
    _opening = true;
    _failed = false;
    _changed();
    int? id;
    try {
      if (!_canUsePack) {
        final stored = await labsOriginalMotionAccepted();
        if (!mounted) return;
        if (!stored && !await askLabsOriginalMotion(context)) return;
        if (!mounted) return;
        _originalMotionAccepted = true;
        if (!stored) await rememberLabsOriginalMotionChoice();
        if (!mounted) return;
        await _checkGallery();
        if (!mounted) return;
      }
      final viewport = MediaQuery.sizeOf(context);
      final scale = math.min(
        MediaQuery.devicePixelRatioOf(context),
        1080 / math.max(viewport.width, viewport.height),
      );
      _rendererHandlerOwner = this;
      _renderer.setMethodCallHandler((call) async {
        if (call.method == 'surfaceFailed' &&
            (_texture == null || call.arguments == _texture) &&
            mounted) {
          _failed = true;
          _sync();
          _changed();
        }
      });
      id = await _renderer.invokeMethod<int>('open', {
        'width': (viewport.width * scale).round().clamp(1, 1080),
        'height': (viewport.height * scale).round().clamp(1, 1080),
        'preset': _preset,
      });
      if (!mounted) {
        if (id != null) await _closeTexture(id);
        return;
      }
      if (id == null) throw StateError('projectM did not return a texture');
      _audio = widget.openAudio();
      _texture = id;
      _scheduleVisibility();
      if (labsOriginalMotion && _galleryAvailable) {
        unawaited(_startOriginals(id));
      } else {
        _sync();
      }
    } catch (_) {
      if (id != null) await _closeTexture(id);
      if (mounted) _failed = true;
    } finally {
      _opening = false;
      _changed();
    }
  }

  Future<void> _closeTexture(int id) async {
    try {
      await _renderer.invokeMethod<void>('close', {'id': id});
    } catch (_) {
      // Activity destruction also closes its surface and worker.
    }
  }

  Future<bool> _closeReaderForRemoval() async {
    final id = _texture;
    _close(closeNative: false);
    _changed();
    if (id == null) return true;
    try {
      await _renderer.invokeMethod<void>('close', {'id': id});
      return true;
    } on Object {
      return false;
    }
  }

  void _close({bool closeNative = true}) {
    final id = _texture;
    _texture = null;
    _source = ExperimentalVisualSource.audio;
    _selectedMeasuredPair = null;
    _reference = null;
    _referenceClock.reset();
    _held = false;
    _failed = false;
    _packPreset = null;
    _loadingPackStill = false;
    _packDeck = [];
    _preparingOriginals = false;
    _originalSetupFailed = false;
    _sync();
    _audio?.dispose();
    _audio = null;
    if (identical(_rendererHandlerOwner, this)) {
      _rendererHandlerOwner = null;
      _renderer.setMethodCallHandler(null);
    }
    if (id != null && closeNative) unawaited(_closeTexture(id));
  }

  void _sync() {
    final available = _texture != null && !_failed;
    final playing = available && _foreground && widget.audioPlaying;
    final running =
        _source != ExperimentalVisualSource.flow &&
        playing &&
        (_fullScreen != null || _inlineVisible) &&
        !_reduced &&
        !_held &&
        !_loadingPackStill &&
        !_preparingOriginals &&
        !_originalSetupFailed &&
        (_packPreset == null || labsOriginalMotion);
    final renderFlow =
        _source == ExperimentalVisualSource.flow &&
        playing &&
        (_fullScreen != null || _inlineVisible) &&
        !_reduced &&
        !_held;
    if (!renderFlow) {
      _flowFrames?.cancel();
      _flowFrames = null;
    } else if (_flowFrames == null) {
      var previousTick = 0;
      _flowFrames = Timer.periodic(const Duration(milliseconds: 33), (timer) {
        _untrackedVisualPosition += (timer.tick - previousTick) * .033;
        previousTick = timer.tick;
        final position = _visualPosition;
        if (position == _flowPosition) return;
        _flowPosition = position;
        _changed();
      });
    }
    if (_source == ExperimentalVisualSource.reference &&
        running &&
        !_menuOpen.value) {
      _referenceClock.start();
    } else {
      _referenceClock.stop();
    }
    _syncMeasured(
      _source == ExperimentalVisualSource.measured &&
          running &&
          !widget.measuredSeeking,
    );
    final keepScreenOn = playing && _fullScreen != null;
    if (_running == running && _keepScreenOn == keepScreenOn) return;
    if (_running != running) {
      _running = running;
      _audio?.enable(running && _source == ExperimentalVisualSource.audio);
      _frames?.cancel();
      if (running) {
        var previousTick = 0;
        _frames = Timer.periodic(const Duration(milliseconds: 33), (timer) {
          if (_source == ExperimentalVisualSource.independent ||
              _source == ExperimentalVisualSource.measured) {
            _untrackedVisualPosition += (timer.tick - previousTick) * .033;
          }
          previousTick = timer.tick;
          unawaited(_frame());
        });
      }
      _armRotation();
    }
    _keepScreenOn = keepScreenOn;
    final id = _texture;
    if (id == null) return;
    unawaited(
      _renderer
          .invokeMethod<void>('state', {
            'id': id,
            'animate': running,
            'keepScreenOn': keepScreenOn,
          })
          .catchError((Object _) {}),
    );
  }

  Future<void> _frame() async {
    if (!_running || _pcmBusy) return;
    final id = _texture;
    final pair = _activeMeasuredPair;
    final pcm = switch (_source) {
      ExperimentalVisualSource.measured =>
        pair == null || widget.measuredSeeking
            ? independentVisualPcm(_untrackedVisualPosition)
            : measuredVisualPcm(
                _measuredClock.elapsedMicroseconds / 1000000,
                (pair.rightHz - pair.leftHz).abs(),
              ),
      ExperimentalVisualSource.independent => independentVisualPcm(
        _visualPosition,
      ),
      ExperimentalVisualSource.reference =>
        _reference?.analysisFrame(
              _referenceClock.elapsedMicroseconds / 1000000,
            ) ??
            independentVisualPcm(_visualPosition),
      ExperimentalVisualSource.audio => _audio?.read(),
      ExperimentalVisualSource.flow => null,
    };
    if (id == null || pcm == null || pcm.isEmpty) return;
    _pcmBusy = true;
    try {
      await _renderer.invokeMethod<void>('pcm', {'id': id, 'samples': pcm});
    } catch (_) {
      if (mounted && _texture == id) {
        _failed = true;
        _sync();
        _changed();
      }
    } finally {
      _pcmBusy = false;
    }
  }

  void _armRotation() {
    _rotation?.cancel();
    if (!_running || _menuOpen.value || _presetBusy) return;
    if (_packPreset != null) {
      if (!labsOriginalMotion || _packSeconds == 0 || _packNames.length < 2) {
        return;
      }
      _rotation = Timer(Duration(seconds: _packSeconds), () {
        if (_packDeck.isEmpty) _resetDeck(_packPreset);
        if (_packDeck.isNotEmpty)
          unawaited(_selectPack(_packDeck.removeLast()));
      });
      return;
    }
    if (_seconds == 0) return;
    _rotation = Timer(Duration(seconds: _seconds), () {
      unawaited(
        _select(_presets[(_presets.indexOf(_preset) + 1) % _presets.length]),
      );
    });
  }

  Future<void> _select(String preset) async {
    final id = _texture;
    if (id == null || _failed || !_presets.contains(preset)) return;
    if (_presetBusy || (_packPreset == null && preset == _preset)) {
      _armRotation();
      return;
    }
    _presetBusy = true;
    try {
      final accepted = await _renderer.invokeMethod<bool>('setPreset', {
        'textureId': id,
        'preset': preset,
      });
      if (accepted == true && mounted && _texture == id) {
        _preset = preset;
        _originalSetupFailed = false;
        _packPreset = null;
        _sync();
        _changed();
      }
    } catch (_) {
      // A rejected preset leaves the current scene and audio unchanged.
    } finally {
      _presetBusy = false;
      _armRotation();
    }
  }

  void _resetDeck(String? previous, {bool omit = false}) {
    _packDeck = _packNames.where((name) => !omit || name != previous).toList()
      ..shuffle(_shuffleRandom);
    if (_packDeck.length > 1 && _packDeck.last == previous) {
      final last = _packDeck.length - 1;
      final other = _shuffleRandom.nextInt(last);
      _packDeck[last] = _packDeck[other];
      _packDeck[other] = previous!;
    }
  }

  Future<void> _startOriginals(int id, {bool retry = false}) async {
    if (!_canUsePack || _preparingOriginals) return;
    _preparingOriginals = true;
    _originalSetupFailed = false;
    _originalProgress = null;
    _sync();
    _changed();
    bool active() => mounted && _texture == id && !_failed;
    final pack = await prepareLabsOriginals(
      active: active,
      retry: retry,
      onDownloadCompleted: labsOriginalDownloadNotice(context),
      progress: (value) {
        if (!active() || value == _originalProgress) return;
        _originalProgress = value;
        _changed();
      },
    );
    if (!active()) return;
    var selected = false;
    if (pack != null && pack.names.isNotEmpty) {
      _packNames = pack.names;
      _packSeconds = pack.rotationSeconds ?? _packSeconds;
      _resetDeck(pack.last);
      if (_packDeck.isEmpty) _resetDeck(null);
      final first = _packDeck.removeLast();
      // Android can report the texture ID before its render surface is ready.
      for (var attempt = 0; active() && attempt < 4; attempt++) {
        selected = await _selectPack(first);
        if (selected || !active()) break;
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
    }
    if (!active()) return;
    _preparingOriginals = false;
    _originalSetupFailed = !selected;
    _sync();
    _armRotation();
    _changed();
  }

  Future<bool> _selectPack(String name) async {
    final id = _texture;
    if (id == null || !_canUsePack || _failed || _presetBusy) {
      _armRotation();
      return false;
    }
    _presetBusy = true;
    _loadingPackStill = true;
    _sync();
    try {
      final accepted = await _renderer.invokeMethod<bool>('setPackPreset', {
        'textureId': id,
        'name': name,
      });
      if (accepted != true || !mounted || _texture != id) return false;
      _packPreset = name;
      _originalSetupFailed = false;
      if (labsOriginalMotion) unawaited(rememberLabsOriginal(name));
      _changed();
      return true;
    } catch (_) {
      return false;
    } finally {
      _presetBusy = false;
      _loadingPackStill = false;
      if (mounted) _sync();
      _armRotation();
    }
  }

  Future<void> _showFullScreen() async {
    if (_fullScreen != null || _texture == null) return;
    final route = MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (context) => ValueListenableBuilder(
        valueListenable: _changes,
        builder: (context, _, _) => LabsProjectMViewer(
          texture: _surface(context),
          controls: _controls(context, full: true),
          menuOpen: _menuOpen,
          showControlsLabel: ocfStrings(context).labsShowVisualControls,
        ),
      ),
    );
    _fullScreen = route;
    _sync();
    _changed();
    await Navigator.of(context).push(route);
    if (!mounted) return;
    _fullScreen = null;
    _sync();
    _changed();
    if (MediaQuery.navigationModeOf(context) == NavigationMode.directional) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _fullscreenEntryFocus.context != null) {
          _fullscreenEntryFocus.requestFocus();
        }
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scroll?.removeListener(_scheduleVisibility);
    _fullscreenEntryFocus.dispose();
    _close();
    _frames?.cancel();
    _rotation?.cancel();
    final route = _fullScreen;
    if (route?.isActive == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route!.isActive) route.navigator?.removeRoute(route);
        _changes.dispose();
        _menuOpen.dispose();
      });
    } else {
      _changes.dispose();
      _menuOpen.dispose();
    }
    super.dispose();
  }

  Widget _surface(BuildContext context) {
    final id = _texture;
    if (_preparingOriginals || _originalSetupFailed) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: _preparingOriginals
              ? SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(labsOriginalGettingReady(context)),
                      LinearProgressIndicator(value: _originalProgress),
                    ],
                  ),
                )
              : TextButton(
                  onPressed: id == null
                      ? null
                      : () => _startOriginals(id, retry: true),
                  child: Text(labsOriginalRetry(context)),
                ),
        ),
      );
    }
    if (_failed) {
      return Center(
        child: Text(
          ocfStrings(context).labsVisualFailed,
          textAlign: TextAlign.center,
        ),
      );
    }
    if (_source == ExperimentalVisualSource.flow) {
      return CustomPaint(
        painter: ExperimentalVisualFlow(_flowPosition),
        child: const SizedBox.expand(),
      );
    }
    return id == null
        ? const SizedBox.expand()
        : Texture(key: _textureKey, textureId: id);
  }

  Widget _controls(BuildContext context, {required bool full}) {
    final words = ocfStrings(context);
    final names = {
      'square': words.labsPresetSquares,
      'orbit': words.labsPresetOrbit,
      'ribbons': words.labsPresetRibbons,
    };
    final colors = Theme.of(context).colorScheme;
    final menuStyle = IconButton.styleFrom(
      backgroundColor: colors.secondaryContainer,
      foregroundColor: colors.onSecondaryContainer,
    );
    final television = MediaQuery.navigationModeOf(context) == NavigationMode.directional;
    Widget withTvCue(Widget child) {
      if (!full || !television) return child;
      final label = switch (child) {
        IconButton() => child.tooltip,
        PopupMenuButton<String>() => child.tooltip,
        PopupMenuButton<int>() => child.tooltip,
        TextButton() => words.labsMeasuredChooseLayer,
        _ => null,
      };
      return label == null ? child : VisualizerTvControl(
        key: ValueKey(child is IconButton &&
            (label == words.labsPauseVisuals || label == words.labsResumeVisuals)
            ? 'visualizer-pause-toggle' : label),
        label: label,
        showLabel: child is! TextButton,
        child: child,
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        IconButton.filledTonal(
          focusNode: !full && television ? _fullscreenEntryFocus : null,
          tooltip: full ? words.labsExitFullScreen : words.labsEnterFullScreen,
          onPressed: full ? () => Navigator.of(context).pop() : _showFullScreen,
          icon: Icon(
            full ? Icons.fullscreen_exit : Icons.fullscreen,
            semanticLabel: full
                ? words.labsExitFullScreen
                : words.labsEnterFullScreen,
          ),
        ),
        if (_packPreset != null && !labsOriginalMotion)
          Chip(label: Text(labsMilkDropStillLabel(context)))
        else if (_reduced)
          Chip(label: Text(words.labsReduceMotion))
        else
          IconButton.filledTonal(
            tooltip: _held ? words.labsResumeVisuals : words.labsPauseVisuals,
            onPressed: () {
              _held = !_held;
              _sync();
              _changed();
            },
            icon: Icon(
              _held ? Icons.play_arrow : Icons.pause,
              semanticLabel: _held
                  ? words.labsResumeVisuals
                  : words.labsPauseVisuals,
            ),
          ),
        if (widget.experimentalSources)
          IconButton.filledTonal(
            tooltip: words.labsVisualSource,
            icon: Icon(
              Icons.auto_awesome_outlined,
              semanticLabel: words.labsVisualSource,
            ),
            onPressed: () => unawaited(_showVisualSources()),
          ),
        if (_source != ExperimentalVisualSource.flow)
          PopupMenuButton<String>(
            tooltip: words.labsSelectPreset,
            initialValue: _packPreset == null ? _preset : null,
            icon: Icon(
              Icons.palette_outlined,
              semanticLabel: words.labsSelectPreset,
            ),
            style: menuStyle,
            onOpened: () => _setMenuOpen(true),
            onCanceled: () => _setMenuOpen(false),
            onSelected: (preset) {
              if (!mounted) return;
              _setMenuOpen(false);
              unawaited(_select(preset));
            },
            itemBuilder: (_) => [
              for (final preset in _presets)
                PopupMenuItem(value: preset, child: Text(names[preset]!)),
            ],
          ),
        if (_galleryAvailable && _source != ExperimentalVisualSource.flow)
          IconButton.filledTonal(
            tooltip: labsMilkDropGalleryLabel(context),
            onPressed: _preparingOriginals
                ? null
                : () => unawaited(_chooseFromPack(context)),
            icon: Icon(
              Icons.collections_outlined,
              semanticLabel: labsMilkDropGalleryLabel(context),
            ),
          ),
        if (_source != ExperimentalVisualSource.flow &&
            (_packPreset == null || labsOriginalMotion))
          PopupMenuButton<int>(
            tooltip: words.labsPresetRotation,
            initialValue: _packPreset == null ? _seconds : _packSeconds,
            icon: Icon(
              Icons.timer_outlined,
              semanticLabel: words.labsPresetRotation,
            ),
            style: menuStyle,
            onOpened: () => _setMenuOpen(true),
            onCanceled: () => _setMenuOpen(false),
            onSelected: (seconds) {
              if (!mounted) return;
              _setMenuOpen(false);
              if (_packPreset == null) {
                _seconds = seconds;
              } else {
                _packSeconds = seconds;
                unawaited(rememberLabsOriginalRotation(seconds));
              }
              _armRotation();
              _changed();
            },
            itemBuilder: (_) => [
              for (final seconds in labsOriginalRotationIntervals)
                PopupMenuItem(
                  value: seconds,
                  child: Text(
                    seconds == 0
                        ? words.labsRotationOff
                        : words.labsRotationSeconds(seconds),
                  ),
                ),
            ],
          ),
        if (_source == ExperimentalVisualSource.measured) ...[
          Text(_measuredStatus(context)),
          if (_activeMeasuredPair == null || widget.measuredSeeking)
            Text(words.labsMeasuredFallback),
          if ((_measurement?.selectablePairs.isNotEmpty ?? false) &&
              (_measurement!.reliablePair == null ||
                  _selectedMeasuredPair != null))
            TextButton(
              style: full && television ? TextButton.styleFrom(foregroundColor: Colors.white) : null,
              onPressed: _chooseMeasuredLayer,
              child: Text(words.labsMeasuredChooseLayer),
            ),
        ],
        if (!full) ...[
          Text(
            _source == ExperimentalVisualSource.flow
                ? words.labsVisualSourceFlow
                : _packPreset ?? names[_preset]!,
          ),
          IconButton(
            tooltip: words.labsCloseVisual,
            onPressed: () {
              _close();
              _changed();
            },
            icon: Icon(Icons.close, semanticLabel: words.labsCloseVisual),
          ),
        ],
      ].map(withTvCue).toList(growable: false),
    );
  }

  @override
  Widget build(BuildContext context) {
    final words = ocfStrings(context);
    if (_texture == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FilledButton.tonalIcon(
            onPressed: _opening ? null : _open,
            icon: const Icon(Icons.visibility),
            label: Text(words.labsOpenEyesOpen),
          ),
          if (_failed) Text(words.labsVisualFailed),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          key: _inlineBounds,
          height: 148,
          width: double.infinity,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: ColoredBox(
              color: const Color(0xff0e1320),
              child: _fullScreen == null
                  ? (_preparingOriginals || _originalSetupFailed
                        ? _surface(context)
                        : ExcludeSemantics(child: _surface(context)))
                  : const SizedBox.expand(),
            ),
          ),
        ),
        _controls(context, full: false),
      ],
    );
  }
}
