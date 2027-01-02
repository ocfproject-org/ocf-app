// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'desktop_guided_documents.dart';
import 'guided_native_viewport.dart';
import 'energy_bar_audio.dart';
import 'engine.dart';
import 'paths_copy.dart';
import 'paths_model.dart';
import 'paths_surface.dart';
import 'practice_fullscreen_chrome.dart';
import 'visual_guided_pacing.dart';
import 'tv_text_input.dart';

/// Native direct SAF JSON boundary for explicitly admitted guided visuals. The Android system
/// picker returns bounded UTF-8 bytes, never a filesystem path or a general
/// session intake file. The app validates the actual closed schema before save.
class PathsMapFiles {
  const PathsMapFiles();
  static const channel = MethodChannel('org.ocfproject.ocf.labs/paths-files');
  Future<PathsMap?> pick() async {
    if (guidedDesktopPlatformAvailable) return const DesktopPathsMapFiles().pick();
    final raw = await channel.invokeMethod<String>('import');
    return raw == null ? null : PathsMap.decode(raw);
  }

  Future<bool> export(PathsMap map) async {
    if (guidedDesktopPlatformAvailable) return const DesktopPathsMapFiles().export(map);
    final validated = PathsMap.decode(map.encode());
    return await channel.invokeMethod<bool>('export', validated.encode()) ==
        true;
  }
}

class PathsLabsPage extends StatefulWidget {
  const PathsLabsPage({
    super.key,
    required this.root,
    this.audio,
    this.forceLightweight = false,
    this.initialMode,
  });
  final Directory root;
  final EnergyBarAudioAccess? audio;
  final bool forceLightweight;
  final String? initialMode;
  @override
  State<PathsLabsPage> createState() => _PathsLabsPageState();
}

class _PathsLabsPageState extends State<PathsLabsPage>
    with WidgetsBindingObserver {
  late final _store = PathsMapStore(widget.root);
  final _files = const PathsMapFiles();
  late final _clock = PathsClock(PathsMap());
  final _surface = PathsSurfaceController();
  final Stopwatch _watch = Stopwatch()..start();
  Timer? _timer, _audioTimer;
  int _last = 0;
  bool _loaded = false, _full = false, _busy = false, _foreground = true;
  bool _pickerActive = false, _audioBackgrounded = false;
  bool _audioOwned = false,
      _audioBusy = false,
      _audioReady = false,
      _audioError = false;
  EnergyBarAudioPreferences _audioPrefs = const EnergyBarAudioPreferences();
  PlaybackState _audioState = PlaybackState.stopped;
  String t(String id) => pathsCopy(context, id);
  PathsMap get _map => _clock.map;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) => _tick());
  }

  Future<void> _load() async {
    PathsMap map;
    try {
      map = await _store.load();
    } catch (_) {
      map = PathsMap();
      if (mounted) _note('failure');
    }
    final a = widget.audio;
    final prefs = a == null
        ? const EnergyBarAudioPreferences()
        : await EnergyBarAudioStore(
            widget.root,
            scene: VisualAudioScene.paths,
          ).load();
    if (!mounted) return;
    setState(() {
      _clock.map = pathsModes.contains(widget.initialMode)
          ? map.changed(last: widget.initialMode)
          : map;
      _loaded = true;
      _audioPrefs = prefs;
      _audioReady = true;
    });
  }

  void _tick() {
    final now = _watch.elapsedMicroseconds;
    final delta = _last == 0 ? 0.0 : (now - _last) / 1e6;
    _last = now;
    if (!mounted || !_foreground || !_clock.running) return;
    setState(() => _clock.advance(delta));
  }

  void _pause() {
    if (mounted) setState(() => _clock.pause());
  }

  void _toggle() {
    setState(() {
      _last = _watch.elapsedMicroseconds;
      if (_clock.running)
        _clock.pause();
      else
        _clock.play();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && !pathsGenuineBackground(state))
      return;
    _foreground = state == AppLifecycleState.resumed;
    _last = _watch.elapsedMicroseconds;
    if (_foreground) {
      _audioBackgrounded = false;
      return;
    }
    _pause();
    // Respect the same verified .18 policy for explicitly owned Paths audio.
    // Existing unrelated playback never becomes owned by opening this page;
    // transient IME/rotation and the explicit Android document picker do not
    // pause separately selected audio.
    if (!_pickerActive) _audioBackgrounded = true;
    final access = widget.audio;
    if (_audioBackgrounded &&
        _audioOwned &&
        access?.engine.state == PlaybackState.playing) {
      try {
        access!.engine.pause();
        access.changed();
        _pollAudio();
      } catch (_) {}
    }
  }

  Future<void> _apply(PathsMap next) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _store.save(next);
      if (!mounted) return;
      setState(() {
        if (_map.last != next.last) _clock.seek(0);
        _clock.change(next);
      });
    } catch (_) {
      if (mounted) _note('failure');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _note(String id) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t(id))));
  Future<void> _edit({bool backgrounds = false}) async {
    _pause();
    final value = await showModalBottomSheet<PathsMap>(
      context: context,
      isScrollControlled: true,
      builder: (_) => PathsSettingsSheet(initial: _map, slot: _clock.slot(), backgrounds: backgrounds),
    );
    if (value != null && mounted) await _apply(value);
  }

  Future<void> _file(bool importing) async {
    _pause();
    if (_busy) return;
    setState(() {
      _busy = true;
      _pickerActive = true;
    });
    try {
      if (importing) {
        final chosen = await _files.pick();
        if (chosen != null) {
          await _store.save(chosen);
          if (mounted) {
            setState(() {
              _clock.map = chosen;
              _clock.seek(0);
            });
            _note('imported');
          }
        }
      } else if (await _files.export(_map) && mounted) {
        _note('exported');
      }
    } catch (_) {
      if (mounted) _note('failure');
    } finally {
      if (mounted)
        setState(() {
          _busy = false;
          _pickerActive = false;
        });
    }
  }

  Future<void> _editAudio() async {
    final a = widget.audio;
    if (a == null || _audioOwned || _audioBusy) return;
    final value = await Navigator.of(context).push<EnergyBarAudioPreferences>(
      MaterialPageRoute(
        builder: (_) => EnergyBarAudioSettings(
          access: a,
          initial: _audioPrefs,
          scene: VisualAudioScene.paths,
        ),
      ),
    );
    if (value != null && mounted) setState(() => _audioPrefs = value);
  }

  void _pollAudio() {
    if (!mounted || !_audioOwned) return;
    try {
      final state = widget.audio!.engine.state;
      if (state != _audioState) setState(() => _audioState = state);
    } catch (_) {
      setState(() => _audioError = true);
    }
  }

  Future<void> _toggleAudio() async {
    final a = widget.audio;
    if (a == null || _audioBusy) return;
    if (_audioOwned) {
      try {
        if (a.engine.state == PlaybackState.playing) {
          a.engine.pause();
          a.changed();
        } else if (a.engine.state == PlaybackState.paused) {
          await a.resume();
        } else {
          _audioOwned = false;
          return await _toggleAudio();
        }
        _pollAudio();
      } catch (_) {
        if (mounted) setState(() => _audioError = true);
      }
      return;
    }
    if (!_audioPrefs.hasAudio) return;
    setState(() {
      _audioBusy = true;
      _audioError = false;
    });
    try {
      final resolved = await a.resolve(_audioPrefs);
      final duration = stillwaterAudioDuration(_audioPrefs, resolved.narration);
      if (!await a.start(_audioPrefs, duration, VisualAudioScene.paths)) {
        if (mounted) setState(() => _audioError = true);
        return;
      }
      if (!mounted)
        return; // App-owned audio remains independent of this route.
      setState(() {
        _audioOwned = true;
        _audioState = a.engine.state;
      });
      if (_audioBackgrounded && a.engine.state == PlaybackState.playing) {
        a.engine.pause();
        a.changed();
        _pollAudio();
      }

      _audioTimer?.cancel();
      _audioTimer = Timer.periodic(
        const Duration(milliseconds: 250),
        (_) => _pollAudio(),
      );
    } catch (_) {
      if (mounted) setState(() => _audioError = true);
    } finally {
      if (mounted) setState(() => _audioBusy = false);
    }
  }

  void _stopAudio() {
    if (!_audioOwned) return;
    // Only explicitly started Paths audio is controllable here. An existing
    // Quick Play/session does not become owned by opening this page.
    try {
      widget.audio?.engine.stop();
      widget.audio?.changed();
    } catch (_) {}
    _audioTimer?.cancel();
    setState(() {
      _audioOwned = false;
      _audioState = PlaybackState.stopped;
    });
  }

  Widget _audioControls() => widget.audio == null
      ? const SizedBox.shrink()
      : Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              children: [
                if (!_full)
                  OutlinedButton(
                    onPressed: _audioReady && !_audioOwned && !_audioBusy
                        ? _editAudio
                        : null,
                    child: Text(t('audioSettings')),
                  ),
                if (_audioOwned)
                  VisualAudioVolumeButton(access: widget.audio!, settings: _audioPrefs,
                    scene: VisualAudioScene.paths, onSaved: (value) {
                      if (mounted) setState(() => _audioPrefs = value);
                    }),
                if (!_full || _audioOwned)
                  FilledButton(
                    onPressed:
                        _audioReady &&
                            !_audioBusy &&
                            (_audioOwned || _audioPrefs.hasAudio)
                        ? _toggleAudio
                        : null,
                    child: Text(
                      t(
                        _audioOwned
                            ? (_audioState == PlaybackState.playing
                                  ? 'pauseAudio'
                                  : 'resumeAudio')
                            : 'startAudio',
                      ),
                    ),
                  ),
                if (_audioOwned)
                  OutlinedButton(
                    onPressed: _stopAudio,
                    child: Text(t('stopAudio')),
                  ),
              ],
            ),
            if (_audioError) Text(t('audioFailed')),
          ],
        );
  @override
  void dispose() {
    _timer?.cancel();
    _audioTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    // Navigation and visual playback never stop the app-owned audio. The
    // existing app player retains actual audio playback and its controls.
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded)
      return Scaffold(
        appBar: AppBar(leading: practiceDesktopLeading(context), title: Text(t('title'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    final slot = _clock.slot(), view = _map.view(slot), off = _map.off(slot);
    return PopScope(
      canPop: !_full,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _full) setState(() => _full = false);
      },
      child: PracticeFullscreenChrome(fullscreen: _full,
        builder: (context, controlsVisible) => Scaffold(
        appBar: _full
            ? null
            : AppBar(
                leading: practiceDesktopLeading(context),
                title: Text(
                  t('title'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                actions: [
                  practiceDesktopIconButton(
                    key: const Key('paths-settings'),
                    tooltip: t('settings'),
                    onPressed: _busy ? null : _edit,
                    icon: Icon(Icons.tune, semanticLabel: t('settings')),
                  ),
                  PopupMenuButton<bool>(
                    onSelected: _file,
                    itemBuilder: (_) => [
                      PopupMenuItem(value: true, child: Text(t('import'))),
                      PopupMenuItem(value: false, child: Text(t('export'))),
                    ],
                  ),
                ],
              ),
        body: SafeArea(
          top: !_full, bottom: !_full, left: !_full, right: !_full,
          child: PracticeStageLayout(fullscreen: _full, controlsVisible: controlsVisible,
            topFraction: 0, bottomFraction: _full ? .37 : .52,
            top: const SizedBox.shrink(),
            visual: KeyedSubtree(key: const Key('paths-native-stage-slot'),
                child: Stack(
                  key: const Key('paths-native-stage'),
                  fit: StackFit.expand,
                  children: [
                    if (!off)
                      PathsSurface(
                        key: const Key('paths-surface'),
                        map: _map,
                        slot: slot,
                        seconds: _clock.cumulative,
                        running: _clock.running,
                        forceLightweight: widget.forceLightweight,
                        controller: _surface,
                      )
                    else
                      ColoredBox(
                        color: Theme.of(context).colorScheme.surface,
                        child: Center(child: Text(t('off'))),
                      ),
                    if (!_full && _map.guide && !off)
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: IgnorePointer(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: .72),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Text(
                                  '${t(slot)} · ${t(view.scene.name)}\n${pathsPrompt(context, slot, view)}',
                                  key: const Key('paths-guide'),
                                  style: const TextStyle(color: Colors.white),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      top: 8 + (_full ? practiceOverlayInsets(context).top : 0),
                      right: 8 + (_full ? practiceOverlayInsets(context).right : 0),
                      child: PracticeChromeVisibility(visible: controlsVisible, child: Material(
                        color: Colors.black.withValues(alpha: .65),
                        borderRadius: BorderRadius.circular(16),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            practiceDesktopIconButton(
                              color: Colors.white,
                              key: const Key('paths-recenter'),
                              tooltip: t('recenter'),
                              onPressed: off ? null : _surface.recenter,
                              icon: Icon(Icons.center_focus_strong, semanticLabel: t('recenter')),
                            ),
                            practiceDesktopIconButton(
                              color: Colors.white,
                              key: const Key('paths-fullscreen'),
                              tooltip: t(_full ? 'exitFull' : 'full'),
                              onPressed: () => setState(() => _full = !_full),
                              icon: Icon(
                                _full
                                    ? Icons.fullscreen_exit
                                    : Icons.fullscreen,
                              ),
                            ),
                          ],
                        ),
                      )),
                    ),
                  ],
                ),
              ),
              // Keep transport usable in a compact/rotated window and large text.
              bottom: Material(
                color: Theme.of(context).scaffoldBackgroundColor.withValues(alpha: _full ? .88 : 1),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          practiceDesktopIconButton(
                            key: const Key('paths-play'),
                            tooltip: t(_clock.running ? 'pause' : 'play'),
                            onPressed: _busy ? null : _toggle,
                            icon: Icon(
                              _clock.running ? Icons.pause : Icons.play_arrow,
                              semanticLabel: t(_clock.running ? 'pause' : 'play'),
                            ),
                          ),
                          practiceDesktopIconButton(
                            key: const Key('paths-reset'),
                            tooltip: t('restart'),
                            onPressed: () => setState(() {
                              _clock.seek(0);
                              _last = _watch.elapsedMicroseconds;
                            }),
                            icon: Icon(Icons.restart_alt, semanticLabel: t('restart')),
                          ),
                          Expanded(
                            child: Slider(
                              key: const Key('paths-seek'),
                              value: _clock.position.clamp(0.0, _map.duration),
                              max: _map.duration,
                              semanticFormatterCallback: practiceClock,
                              onChanged: (v) => setState(() => _clock.seek(v)),
                            ),
                          ),
                        ],
                      ),
                      practiceDesktopClock(Text(
                        '${practiceClock(_clock.position)} / ${practiceClock(_map.duration)}',
                        key: const Key('paths-position'),
                        textAlign: TextAlign.center,
                      )),
                      if (!_full)
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 6,
                          children: [
                            OutlinedButton.icon(
                              key: const Key('paths-background'),
                              onPressed: _busy ? null : () => _edit(backgrounds: true),
                              icon: const Icon(Icons.landscape),
                              label: Text(t('background')),
                            ),
                            Text(t(_map.last)),
                            if (_map.loop) Text(t('loop')),
                          ],
                        ),
                      if (!_full)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          child: Text(
                            '${t('selfPaced')} · ${t(slot)}',
                            key: const Key('paths-practice-status'),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      _audioControls(),
                    ],
                  ),
                ),
              ),
          ),
        ),
      )),
    );
  }
}

/// All assignments and travel recipes are edited as a local draft. There is
/// no automatic write when a sheet is dismissed.
class PathsSettingsSheet extends StatefulWidget {
  const PathsSettingsSheet({
    super.key,
    required this.initial,
    required this.slot,
    this.backgrounds = false,
  });
  final PathsMap initial;
  final String slot;
  final bool backgrounds;
  @override
  State<PathsSettingsSheet> createState() => _PathsSettingsSheetState();
}

class _PathsSettingsSheetState extends State<PathsSettingsSheet> {
  late PathsMap _map = widget.initial;
  late String _slot = widget.slot;
  bool _more = false;
  late bool _backgrounds = widget.backgrounds;
  String t(String id) => pathsCopy(context, id);
  void _change(PathsMap m) => setState(() => _map = m);
  PathsRecipe get _view => _map.view(_slot);
  void _recipe(PathsRecipe v) => _change(_map.assign(_slot, v));
  Widget _chip(String id, bool selected, VoidCallback action) => ChoiceChip(
    label: Text(t(id)),
    selected: selected,
    onSelected: (_) => action(),
  );
  Widget _flag(String id, bool value, ValueChanged<bool> action) =>
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(t(id)),
        value: value,
        onChanged: action,
      );
  Widget _select(
    String caption,
    String selected,
    Iterable<String> choices,
    ValueChanged<String> action,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(t(caption), style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 4),
      InputDecorator(
        decoration: const InputDecoration(border: OutlineInputBorder()),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: selected,
            isExpanded: true,
            itemHeight: null,
            items: [
              for (final k in choices)
                DropdownMenuItem(value: k, child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(t(k)),
                )),
            ],
            onChanged: (v) {
              if (v != null) action(v);
            },
          ),
        ),
      ),
    ],
  );
  Iterable<String> get _known => [
    'free',
    ...pathsPrepSlots,
    ...pathsFeaturedLevels.map((n) => 'focus.$n'),
  ];
  Iterable<String> get _display => _more
      ? pathsSlots
      : _known.contains(_slot)
      ? _known
      : [..._known, _slot];
  @override
  Widget build(BuildContext context) => SafeArea(
    child: FractionallySizedBox(
      heightFactor: .93,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    t('settings'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ),
              TextButton(
                key: const Key('paths-apply-map'),
                onPressed: () => Navigator.of(context).pop(_map),
                child: Text(t('done')),
              ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    ChoiceChip(
                      key: const Key('paths-practice-tab'),
                      label: Text(t('practiceTab')),
                      selected: !_backgrounds,
                      onSelected: (_) => setState(() => _backgrounds = false),
                    ),
                    ChoiceChip(
                      key: const Key('paths-backgrounds-tab'),
                      label: Text(t('assignments')),
                      selected: _backgrounds,
                      onSelected: (_) => setState(() => _backgrounds = true),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (!_backgrounds) ...[
                Text(t('selfPaced'), style: Theme.of(context).textTheme.titleMedium),
                Text(t('syncUnavailable')),
                const SizedBox(height: 12),
                _select('practice', _map.last, [
                  'prep',
                  'journey',
                  ..._display,
                  if (!_display.contains(_map.last) &&
                      !['prep', 'journey'].contains(_map.last))
                    _map.last,
                ], (v) => setState(() {
                  _map = _map.changed(last: v);
                  _slot = PathsClock(_map).slot();
                })),
                const SizedBox(height: 12),
                Text(
                  t('duration'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Wrap(
                  spacing: 5,
                  children: [
                    for (final m in [1, 5, 10, 15, 20, 30, 60])
                      ChoiceChip(
                        key: ValueKey('paths-duration-$m'),
                        label: Text('$m ${t('minutes')}'),
                        selected: _map.duration == m * 60,
                        onSelected: (_) =>
                            _change(_map.changed(duration: m * 60.0)),
                      ),
                  ],
                ),
                televisionTextFormField(
                  initialValue: (_map.duration / 60).toStringAsFixed(2),
                  decoration: InputDecoration(labelText: t('minutes')),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onFieldSubmitted: (v) {
                    final m = double.tryParse(v);
                    if (m != null && m.isFinite && m >= .25 && m <= 180)
                      _change(_map.changed(duration: m * 60));
                  },
                ),
                _flag('loop', _map.loop, (v) => _change(_map.changed(loop: v))),
                _flag(
                  'guide',
                  _map.guide,
                  (v) => _change(_map.changed(guide: v)),
                ),
                Text(t('chooseAudioNote')),
                ],
                if (_backgrounds) ...[
                Text(t('editSlotNote')),
                const SizedBox(height: 8),
                _select(
                  'assignments',
                  _slot,
                  _display,
                  (v) => setState(() => _slot = v),
                ),
                _flag('extra', _more, (v) => setState(() => _more = v)),
                Text(
                  t('background'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  children: [
                    _chip(
                      'off',
                      _map.off(_slot),
                      () => _change(_map.setOff(_slot)),
                    ),
                    for (final scene in PathsScene.values)
                      _chip(
                        scene.name,
                        !_map.off(_slot) && _view.scene == scene,
                        () => _recipe(_view.withChanges(scene: scene)),
                      ),
                  ],
                ),
                Wrap(
                  spacing: 6,
                  children: [
                    OutlinedButton(
                      onPressed: () => _change(_map.resetSlot(_slot)),
                      child: Text(t('resetSlot')),
                    ),
                    OutlinedButton(
                      key: const Key('paths-pin-prep'),
                      onPressed: () => _change(
                        _map.prepPin == null
                            ? _map.changed(prepPin: _view)
                            : _map.changed(clearPrep: true),
                      ),
                      child: Text(
                        t(_map.prepPin == null ? 'pinPrep' : 'unpin'),
                      ),
                    ),
                    OutlinedButton(
                      key: const Key('paths-pin-focus'),
                      onPressed: () => _change(
                        _map.focusPin == null
                            ? _map.changed(focusPin: _view)
                            : _map.changed(clearFocus: true),
                      ),
                      child: Text(
                        t(_map.focusPin == null ? 'pinFocus' : 'unpin'),
                      ),
                    ),
                  ],
                ),
                ExpansionTile(
                  key: const Key('paths-motion-lighting'),
                  title: Text(t('motionColor')),
                  initiallyExpanded: false,
                  children: [
                if (_view.scene.walking) ...[
                  Text(
                    '${t('walking')} · ${_view.speed.toStringAsFixed(2)} m/s',
                  ),
                  Slider(
                    value: _view.speed,
                    max: 1.6,
                    divisions: 32,
                    onChanged: (v) => _recipe(_view.withChanges(speed: v)),
                  ),
                  OutlinedButton(
                    key: const Key('paths-stationary'),
                    onPressed: () => _recipe(_view.withChanges(speed: 0)),
                    child: Text(t('stand')),
                  ),
                ] else
                  Text(t('stand')),
                Text('${t('water')} · ${_view.flow.toStringAsFixed(2)}×'),
                Slider(
                  value: _view.flow,
                  max: 1.5,
                  divisions: 30,
                  onChanged: (v) => _recipe(_view.withChanges(flow: v)),
                ),
                Text(
                  t('lighting'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  children: [
                    for (final id in [
                      'natural',
                      'follow',
                      if (_view.scene.rainbow) 'rainbow',
                      ...pathsColorHex.keys,
                      'custom',
                    ])
                      _chip(
                        id,
                        _view.light == id,
                        () => _recipe(_view.withChanges(light: id)),
                      ),
                  ],
                ),
                if (_view.light == 'custom') ...[
                  Container(
                    height: 36,
                    decoration: BoxDecoration(
                      color: Color(
                        int.parse(_view.hex.substring(1), radix: 16) |
                            0xff000000,
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  for (final (channel, shift) in [
                    ('red', 16),
                    ('green', 8),
                    ('blue', 0),
                  ]) ...[
                    Text(t(channel)),
                    Slider(
                      key: ValueKey('paths-custom-$channel'),
                      value:
                          ((int.parse(_view.hex.substring(1), radix: 16) >>
                                      shift) &
                                  255)
                              .toDouble(),
                      max: 255,
                      divisions: 255,
                      onChanged: (value) {
                        final old = int.parse(
                          _view.hex.substring(1),
                          radix: 16,
                        );
                        final next =
                            (old & ~(255 << shift)) | (value.round() << shift);
                        _recipe(
                          _view.withChanges(
                            hex: '#${next.toRadixString(16).padLeft(6, '0')}',
                            light: 'custom',
                          ),
                        );
                      },
                    ),
                  ],
                ],
                televisionTextFormField(
                  key: ValueKey('paths-hex-$_slot-${_view.hex}'),
                  initialValue: _view.hex,
                  decoration: InputDecoration(labelText: t('hex')),
                  onFieldSubmitted: (s) {
                    var hex = s.trim();
                    if (!hex.startsWith('#')) hex = '#$hex';
                    if (RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(hex))
                      _recipe(_view.withChanges(hex: hex, light: 'custom'));
                  },
                ),
                  ],
                ),
                ],
                if (!_backgrounds)
                ExpansionTile(
                  key: const Key('paths-advanced'),
                  title: Text(t('advanced')),
                  children: [
                _flag('sway', _map.sway, (v) => _change(_map.changed(sway: v))),
                _flag(
                  'reduce',
                  _map.reduced,
                  (v) => _change(_map.changed(reduced: v)),
                ),
                _select('quality', _map.resolution, [
                  'eco',
                  'normal',
                  'high',
                ], (v) => _change(_map.changed(resolution: v))),
                ExpansionTile(
                  title: Text(t('timing')),
                  children: [
                    Text(t('timingNote')),
                    for (var i = 0; i < 6; i++)
                      televisionTextFormField(
                        key: ValueKey('paths-weight-$i-${_map.weights[i]}'),
                        initialValue: '${_map.weights[i]}',
                        decoration: InputDecoration(
                          labelText: t(pathsPrepSlots[i]),
                        ),
                        keyboardType: TextInputType.number,
                        onFieldSubmitted: (v) {
                          final n = int.tryParse(v);
                          if (n != null && n >= 1 && n <= 999) {
                            final weights = [..._map.weights];
                            weights[i] = n;
                            _change(_map.changed(weights: weights));
                          }
                        },
                      ),
                    OutlinedButton(
                      onPressed: () =>
                          _change(_map.changed(weights: pathsDefaultWeights)),
                      child: Text(t('resetTiming')),
                    ),
                  ],
                ),
                  ],
                ),
                Text(t('private')),
                Text(t('audioNote')),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
