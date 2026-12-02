// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'clip_page.dart';
import 'custom_presentation.dart';
import 'engine.dart';
import 'focus_sweeps.dart';
import 'media.dart';
import 'local_storage.dart';
import 'storage_page.dart';
import 'mix.dart';
import 'mix_panel.dart';
import 'official_page.dart';
import 'official.dart';
import 'now_playing.dart';
import 'recording.dart';
import 'personal_function_page.dart';
import 'session_page.dart';
import 'transport_platform.dart';
import 'timeline.dart';
import 'timeline_page.dart';
import 'welcome.dart';

void main() => runApp(const OcfPreview());

class OcfPreview extends StatefulWidget {
  const OcfPreview({
    super.key,
    this.createEngine,
    this.appearance = const LocalAppearanceStore(),
    this.welcome = const LocalWelcomeStore(),
  });

  final NativeEngine Function()? createEngine;
  final AppearanceStore appearance;
  final WelcomeStore welcome;

  @override
  State<OcfPreview> createState() => _OcfPreviewState();
}

class _OcfPreviewState extends State<OcfPreview> {
  ThemeMode _themeMode = ThemeMode.system;
  bool _appearanceBusy = true;
  String? _appearanceError;

  @override
  void initState() {
    super.initState();
    unawaited(_loadAppearance());
  }

  Future<void> _loadAppearance() async {
    try {
      final mode = await widget.appearance.load();
      if (mounted) setState(() => _themeMode = mode);
    } catch (_) {
      if (mounted) {
        setState(() => _appearanceError = 'Could not load the saved theme.');
      }
    } finally {
      if (mounted) setState(() => _appearanceBusy = false);
    }
  }

  Future<void> _chooseTheme(ThemeMode? value) async {
    if (value == null || _appearanceBusy || value == _themeMode) return;
    final previous = _themeMode;
    setState(() {
      _themeMode = value;
      _appearanceBusy = true;
      _appearanceError = null;
    });
    try {
      await widget.appearance.save(value);
    } catch (_) {
      if (mounted) {
        setState(() {
          _themeMode = previous;
          _appearanceError = 'Could not save the theme. Try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _appearanceBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'OCF Preview',
    theme: ocfTheme(Brightness.light),
    darkTheme: ocfTheme(Brightness.dark),
    themeMode: _themeMode,
    home: ListeningPage(
      createEngine: widget.createEngine,
      themeMode: _themeMode,
      onThemeChanged: _appearanceBusy ? null : _chooseTheme,
      appearanceError: _appearanceError,
      welcome: widget.welcome,
    ),
  );
}

class ListeningPage extends StatefulWidget {
  const ListeningPage({
    super.key,
    this.createEngine,
    required this.themeMode,
    required this.onThemeChanged,
    this.appearanceError,
    this.welcome = const LocalWelcomeStore(),
  });
  final NativeEngine Function()? createEngine;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode?>? onThemeChanged;
  final String? appearanceError;
  final WelcomeStore welcome;

  @override
  State<ListeningPage> createState() => _ListeningPageState();
}

class _ListeningPageState extends State<ListeningPage> {
  NativeEngine? _engine;
  ManagedLibrary? _library;
  List<LocalAudio> _media = [];
  String? _selected;
  bool _repeat = false;
  bool _importing = false;
  bool _preparing = false;
  bool _useMix = false;
  int _tab = 0;
  bool _showCreateSetup = false;
  bool _showWelcome = false;
  bool _welcomeBusy = false;
  bool _tourOpen = false;
  String? _welcomeError;
  String _packTitle = 'My OCF session';
  Uint8List? _packArtwork;
  Map<String, Object?> _packExtensions = {};
  MixDraft _mix = MixDraft();
  Timer? _refresh;
  String? _error;
  NoiseColor _noise = NoiseColor.pink;
  double _volume = .4;
  int _seconds = 0;
  bool _fade = false;
  PlaybackState _state = PlaybackState.stopped;
  int _remaining = -1;
  double _elapsed = -1, _trackDuration = -1;
  int _seekStatus = 0;
  String _playingTitle = 'Session';
  String _playingMode = 'Local audio';
  bool _playingOfficial = false;

  File? _temporaryOfficialAudio;
  OfficialTransfer? _artworkTransfer;
  Uint8List? _playingArtwork;
  CustomPresentation? _playingCustom;
  Future<Uint8List?>? _generatedCover;

  void _clearArtwork() {
    _artworkTransfer?.cancel();
    _artworkTransfer = null;
    _playingArtwork = null;
    _playingCustom = null;
    _generatedCover = null;
  }

  Future<void> _loadArtwork(OfficialAudio asset) async {
    final transfer = OfficialTransfer();
    _artworkTransfer = transfer;
    try {
      final art = await transfer.fetchArtwork(asset);
      if (mounted && identical(_artworkTransfer, transfer) && art != null) {
        setState(() => _playingArtwork = art);
      }
    } on Exception {
      // Missing artwork must not alter playback or the offline experience.
    } finally {
      transfer.close();
      if (identical(_artworkTransfer, transfer)) _artworkTransfer = null;
    }
  }

  void _officialStarted(OfficialAudio asset, String mode, {File? temporary}) {
    _temporaryOfficialAudio = temporary;
    if (!mounted) return;
    setState(() {
      _tab = 0;
      _clearArtwork();
      _playingTitle = asset.title;
      _playingMode = mode;
      _playingOfficial = true;
    });
    _read();
    if (_state == PlaybackState.playing || _state == PlaybackState.paused) {
      unawaited(_loadArtwork(asset));
    }
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _newSession() {
    final engine = _engine;
    if (engine == null) return;
    final browse = _playingOfficial;
    _control((engine) => engine.stop());
    if (engine.state == PlaybackState.playing ||
        engine.state == PlaybackState.paused)
      return;
    if (browse) _official();
  }

  @override
  void initState() {
    super.initState();
    unawaited(_loadLibrary());
    unawaited(_loadWelcome());
    try {
      _engine = (widget.createEngine?.call() ?? NativeEngine())
        ..setVolume(_volume);
      _refresh = Timer.periodic(
        const Duration(milliseconds: 150),
        (_) => _read(),
      );
    } catch (error) {
      _error = 'Native audio is unavailable on this build.';
    }
  }

  Future<void> _loadWelcome() async {
    try {
      final dismissed = await widget.welcome.isDismissed();
      if (mounted && !dismissed) setState(() => _showWelcome = true);
    } on Exception {
      // A local storage failure must not block normal use.
    }
  }

  Future<void> _dismissWelcome() async {
    if (_welcomeBusy || !_showWelcome) return;
    setState(() {
      _welcomeBusy = true;
      _welcomeError = null;
    });
    try {
      await widget.welcome.dismiss();
      if (mounted) setState(() => _showWelcome = false);
    } on Exception {
      if (mounted) {
        setState(
          () => _welcomeError = 'Could not save your choice. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _welcomeBusy = false);
    }
  }

  Future<void> _openWelcome() async {
    if (_tourOpen || _welcomeBusy) return;
    _tourOpen = true;
    try {
      final finished = await Navigator.of(context)
          .push<bool>(MaterialPageRoute(builder: (_) => const WelcomePage()));
      if (mounted && finished == true) await _dismissWelcome();
    } finally {
      _tourOpen = false;
    }
  }

  Future<void> _loadLibrary() async {
    try {
      final library = await ManagedLibrary.open();
      final existing = await library.list();
      if (_engine?.state != PlaybackState.playing &&
          _engine?.state != PlaybackState.paused) {
        unawaited(
          officialCacheAccess.use(
            () => OfficialTransfer.pruneAbandonedTemporary(library.root),
          ),
        );
      }
      MixDraft? saved;
      try {
        saved = await MixDraft.load(library.root);
      } on Object {
        /* Keep originals. */
      }
      if (mounted)
        setState(() {
          _library = library;
          _media = existing;
          if (saved != null) {
            _mix = saved;
            _useMix = true;
            _seconds = saved.timer;
            _fade = saved.fade;
            _volume = saved.master;
            _engine?.setVolume(_volume);
          }
        });
    } on ManagedStorageInUse {
      if (mounted)
        setState(() {
          _error = 'OCF storage is already open in another window. Use that window or close it first.';
        });
    } catch (_) {
      if (mounted)
        setState(() => _error = 'Local audio storage could not be opened.');
    }
  }

  static String _roleName(MediaRole role) => switch (role) {
    MediaRole.ambience => 'Ambience',
    MediaRole.narration => 'Narration',
    MediaRole.affirmation => 'Affirmation',
    MediaRole.signalBed => 'Signal bed',
    MediaRole.completeRecording => 'Complete recording',
  };

  Future<void> _addAudio() async {
    final library = _library;
    if (library == null || _importing) return;
    final role = await showDialog<MediaRole>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('What kind of audio is this?'),
        children: [
          for (final role in MediaRole.values)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, role),
              child: Text(_roleName(role)),
            ),
        ],
      ),
    );
    if (role == null || !mounted) return;
    setState(() {
      _importing = true;
      _error = null;
    });
    try {
      final imported = await library.pickAndImport(role);
      if (imported == null) return;
      final media = await library.list();
      if (mounted)
        setState(() {
          _media = media;
          _selected = imported.key;
          _repeat = false;
        });
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted)
        setState(
          () => _error = 'Could not import audio. Check the file and available storage, then try again.',
        );
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  LocalAudio? get _source {
    for (final item in _media) {
      if (item.key == _selected) return item;
    }
    return null;
  }

  Future<void> _excerpt(LocalAudio source) async {
    final library = _library;
    final engine = _engine;
    if (library == null || engine == null) return;
    final saved = await Navigator.of(context).push<LocalAudio>(
      MaterialPageRoute(
        builder: (_) =>
            ClipPage(library: library, source: source, engine: engine),
      ),
    );
    if (saved == null || !mounted) return;
    final media = await library.list();
    if (mounted) setState(() => _media = media);
  }

  Future<void> _timeline({
    SessionSelection? imported,
    SessionTimeline? starter,
  }) async {
    final library = _library;
    final engine = _engine;
    if (engine == null || library == null || _preparing) return;
    final selection = await Navigator.of(context).push<TimelinePlayback>(
      MaterialPageRoute(
        builder: (_) => TimelinePage(
          library: library,
          media: _media,
          imported: imported,
          starter: starter,
        ),
      ),
    );
    if (selection == null || !mounted) return;
    final chosen = selection.timeline;
    setState(() {
      _preparing = true;
      _error = null;
    });
    try {
      final catalog = {for (final item in _media) item.key: item};
      final durations = chosen.resolveDurations(catalog);
      final sweeps = await resolveFocusSweepAssets(
        library.root,
        chosen.resolveSweeps(durations),
      );
      if (!mounted) return;
      String path(String key) => library.pathOf(catalog[key]!);
      final plan = [
        for (final (i, block) in chosen.blocks.indexed)
          (
            bed: block.bedKey == null ? null : path(block.bedKey!),
            frames: durations[i],
            bedGain: block.bedGain,
            bedOffset: block.bedOffsetFrames,
            bedWindowStart: block.bedWindowStart,
            bedOriginalFrames: block.bedOriginalFrames,
            bedRepeat: block.loopBed,
            voices: [
              for (final voice in block.voices)
                (
                  path: path(voice.audioKey),
                  startFrame: voice.startFrame,
                  gain: voice.gain,
                ),
            ],
          ),
      ];
      await preparePlayback();
      if (!mounted) return;
      final limit = chosen.limitFrames / timelineRate;
      // A limit longer than the assembly should not label a natural ending as
      // a timer expiry; a shorter limit uses the normal device-clock fade.
      final total = durations.fold<int>(0, (sum, length) => sum + length);
      final cutoff = chosen.limitFrames < total ? limit : 0.0;
      engine.playTimeline(
        plan,
        cutoff,
        cutoff <= 1 ? cutoff : 1,
        sweeps: sweeps,
        wakingC1: chosen.resolveWakingC1(durations),
      );
      _clearArtwork();
      _playingOfficial = false;
      _playingTitle = chosen.title;
      _playingMode = 'Custom timeline';
      final custom = CustomPresentation.fromTimeline(chosen, durations);
      _playingCustom = custom;
      _playingArtwork = selection.artwork;
      if (_playingArtwork == null) {
        _generatedCover = custom.makeCover().onError<Exception>((_, _) => null);
      }
      _read();
    } on FormatException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _preparing = false);
    }
  }

  Future<void> _saveMix() async {
    final library = _library;
    if (library == null) return;
    try {
      if (!_mix.offset.isFinite || !_mix.gap.isFinite) {
        throw const FormatException(
          'Check the spoken clip timing before saving.',
        );
      }
      _mix.timer = _seconds;
      _mix.fade = _fade;
      _mix.master = _volume;
      await _mix.save(library.root);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Mix saved on this device.')),
        );
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not save the mix.');
    }
  }

  void _playMix(NativeEngine engine, double fade) {
    final library = _library;
    if (library == null) throw StateError('Local storage is not available.');
    final inputs = <String?>[];
    final resolved = <LocalAudio?>[];
    double spokenLength = 0;
    for (var lane = 0; lane < _mix.files.length; lane++) {
      final id = _mix.files[lane];
      if (id == null) {
        inputs.add(null);
        resolved.add(null);
        continue;
      }
      final matches = _media.where((item) => item.key == id).toList();
      if (matches.length != 1)
        throw StateError(
          'A mix source is missing. Add it again or turn that layer off.',
        );
      resolved.add(matches.single);
      inputs.add(library.pathOf(matches.single));
      if (lane == 2) spokenLength = matches.single.seconds;
    }
    if (inputs.every((file) => file == null) && _mix.noise == null) {
      throw StateError('Choose at least one layer before playing the mix.');
    }
    if (spokenLength > 0 &&
        (!_mix.offset.isFinite || (_mix.repeats[2] && !_mix.gap.isFinite))) {
      throw StateError('Check the spoken clip timing before playing.');
    }
    engine.playMix(
      files: inputs,
      gains: List.generate(4, _mix.gain),
      noise: _mix.noise,
      loopMask: _mix.loopMask,
      stopAfter: _seconds.toDouble(),
      fade: fade,
      speechOffset: spokenLength > 0 ? _mix.offset : 0,
      speechLength: spokenLength,
      speechGap: spokenLength > 0 && _mix.repeats[2] ? _mix.gap : 0,
      ambienceCrossfade: _mix.ambienceCrossfade,
    );
    final custom = CustomPresentation.fromMix(
      _playingTitle,
      _mix,
      resolved,
      _seconds,
    );
    _playingCustom = custom;
    _playingArtwork = _packArtwork;
    if (_packArtwork == null) {
      _generatedCover = custom.makeCover().onError<Exception>((_, _) => null);
    }
  }

  Future<void> _personalFunction() async {
    final library = _library;
    final engine = _engine;
    if (library == null || engine == null || _preparing) return;
    final assembled = await Navigator.of(context).push<SessionTimeline>(
      MaterialPageRoute(
        builder: (_) => PersonalFunctionPage(library: library, engine: engine),
      ),
    );
    if (!mounted) return;
    final media = await library.list();
    if (!mounted) return;
    setState(() => _media = media);
    if (assembled != null) await _timeline(starter: assembled);
  }

  Future<void> _record() async {
    final library = _library;
    final engine = _engine;
    if (library == null || engine == null) return;
    final item = await Navigator.of(context).push<LocalAudio>(
      MaterialPageRoute(
        builder: (_) => RecordingPage(library: library, engine: engine),
      ),
    );
    if (item == null) return;
    final media = await library.list();
    if (mounted) setState(() => _media = media);
  }

  void _official() {
    final library = _library;
    final engine = _engine;
    if (library == null || engine == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OfficialPage(
          library: library,
          engine: engine,
          onStarted: _officialStarted,
        ),
      ),
    );
  }

  Future<void> _sessions() async {
    final library = _library;
    if (library == null) return;
    _mix.timer = _seconds;
    _mix.fade = _fade;
    _mix.master = _volume;
    final selection = await Navigator.of(context).push<SessionSelection>(
      MaterialPageRoute(
        builder: (_) => SessionPage(
          library: library,
          media: _media,
          mix: _mix,
          initialTitle: _packTitle,
          initialArtwork: _packArtwork,
          extensions: _packExtensions,
        ),
      ),
    );
    if (selection == null || !mounted) return;
    final recipe = selection.recipe;
    final media = await library.list();
    if (recipe.timeline != null) {
      if (!mounted) return;
      setState(() {
        _media = media;
        _tab = 2;
        _showCreateSetup = false;
      });
      await _timeline(imported: selection);
      return;
    }
    final draft = recipe.mix;
    if (mounted)
      setState(() {
        _media = media;
        _mix = draft;
        _packTitle = recipe.title;
        _packArtwork = selection.artwork;
        _packExtensions = recipe.extensions;
        _useMix = true;
        _tab = 2;
        _showCreateSetup = true;
        _seconds = draft.timer;
        _fade = draft.fade;
        _volume = draft.master;
        _engine?.setVolume(_volume);
      });
  }

  Future<void> _starter() async {
    final library = _library;
    if (library == null) return;
    setState(() {
      _importing = true;
      _error = null;
    });
    Directory? temp;
    try {
      final root = await library.root.create(recursive: true);
      temp = await root.createTemp('.starter-');
      final bytes = await rootBundle.load(
        'assets/starter/stereo-reference.wav',
      );
      final source = await File('${temp.path}/reference.wav').writeAsBytes(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        flush: true,
      );
      final item = await library.importFile(
        source,
        'Synthetic stereo reference.wav',
        MediaRole.ambience,
      );
      final media = await library.list();
      if (mounted)
        setState(() {
          _media = media;
          _selected = item.key;
          _repeat = false;
          _useMix = false;
          _tab = 2;
          _showCreateSetup = true;
        });
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not load the starter sound.');
    } finally {
      if (temp != null && await temp.exists())
        await temp.delete(recursive: true);
      if (mounted) setState(() => _importing = false);
    }
  }

  Widget _otherTab(bool active, bool enabled) {
    final ready = enabled && !active && !_importing && _library != null;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        if (_tab == 0) ...[
          Text('Listen', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          const Text('Choose an official OCF recording and start listening.'),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: ready ? _official : null,
            icon: const Icon(Icons.library_music_outlined),
            label: const Text('Browse official recordings'),
          ),
          const SizedBox(height: 20),
          const Text(
            'Use Library for audio you added, or Create to build a custom session.',
          ),
          if (_showWelcome) ...[
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('New to OCF?'),
                    const Text(
                      'See where to listen, create and change settings.',
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        TextButton(
                          onPressed: _welcomeBusy ? null : _openWelcome,
                          child: const Text('Take a quick tour'),
                        ),
                        TextButton(
                          onPressed: _welcomeBusy ? null : _dismissWelcome,
                          child: const Text('Dismiss'),
                        ),
                      ],
                    ),
                    if (_welcomeError case final error?)
                      Semantics(liveRegion: true, child: Text(error)),
                  ],
                ),
              ),
            ),
          ],
        ] else if (_tab == 1) ...[
          Text('Library', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: ready ? _addAudio : null,
            child: const Text('Add WAV, FLAC, or MP3'),
          ),
          OutlinedButton(
            onPressed: ready ? _starter : null,
            child: const Text('Add synthetic stereo reference'),
          ),
          OutlinedButton(
            onPressed: ready ? _official : null,
            child: const Text('Official OCF audio'),
          ),
          for (final item in _media)
            ListTile(
              title: Text(item.title),
              subtitle: Text(
                '${_roleName(item.role)} · ${item.extension.toUpperCase()}',
              ),
              trailing: IconButton(
                onPressed: ready ? () => _excerpt(item) : null,
                tooltip: 'Create excerpt from ${item.title}',
                icon: const Icon(Icons.content_cut),
              ),
              onTap: ready
                  ? () => setState(() {
                      _selected = item.key;
                      _useMix = false;
                      _repeat = false;
                      _tab = 2;
                      _showCreateSetup = true;
                    })
                  : null,
            ),
          if (_media.isEmpty)
            const Text('Your imported or recorded audio appears here.'),
        ] else if (_tab == 2) ...[
          Text('Create', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          const Text(
            'Mix a sound bed with your own audio, build a timeline, or open a saved session.',
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: ready
                ? () => setState(() {
                    _useMix = true;
                    _showCreateSetup = true;
                  })
                : null,
            icon: const Icon(Icons.tune),
            label: const Text('Build a custom mix'),
          ),
          OutlinedButton.icon(
            onPressed: ready && !_preparing ? _timeline : null,
            icon: const Icon(Icons.view_timeline_outlined),
            label: const Text('Build a session timeline'),
          ),
          OutlinedButton(
            onPressed: ready
                ? () => setState(() {
                    _useMix = false;
                    _showCreateSetup = true;
                  })
                : null,
            child: const Text('Play local audio or noise'),
          ),
          OutlinedButton.icon(
            onPressed: ready && !_preparing ? _personalFunction : null,
            icon: const Icon(Icons.record_voice_over_outlined),
            label: const Text('Build a Personal Function'),
          ),
          OutlinedButton(
            onPressed: ready ? _record : null,
            child: const Text('Record a spoken clip'),
          ),
          OutlinedButton(
            onPressed: ready ? _sessions : null,
            child: const Text('Import or export a session'),
          ),
        ] else ...[
          Text('Settings', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _openWelcome,
              icon: const Icon(Icons.help_outline),
              label: const Text('Open quick tour'),
            ),
          ),
          const Text(
            'Appearance',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          Semantics(
            label: 'App theme',
            child: DropdownButton<ThemeMode>(
              value: widget.themeMode,
              isExpanded: true,
              onChanged: widget.onThemeChanged,
              items: const [
                DropdownMenuItem(
                  value: ThemeMode.system,
                  child: Text('System'),
                ),
                DropdownMenuItem(value: ThemeMode.light, child: Text('Light')),
                DropdownMenuItem(value: ThemeMode.dark, child: Text('Dark')),
              ],
            ),
          ),
          const Text('System follows your device’s light or dark setting.'),
          if (widget.appearanceError case final error?)
            Semantics(liveRegion: true, child: Text(error)),
          const SizedBox(height: 16),
          const Text(
            'Local storage and privacy',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const Text(
            'No account, analytics, ads or automatic uploads. Recordings, imported files and mixes stay on this device. Checking or downloading a public OCF recording uses the network only when you ask.',
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: ready
                ? () {
                    final root = _library!.root;
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => StoragePage(
                          root: root,
                          playbackBusy: () =>
                              _preparing ||
                              _engine?.state == PlaybackState.playing ||
                              _engine?.state == PlaybackState.paused,
                        ),
                      ),
                    );
                  }
                : null,
            child: const Text('Manage local storage'),
          ),
          const Text(
            'Exporting recipe JSON shares settings and audio references. Exporting a session ZIP includes its cover and only the audio you select. Review personal covers and notes before sharing.',
          ),
          const SizedBox(height: 8),
          const Text(
            'Generic noise and synthetic test tones are not OCF or Farfield profiles. Downloaded official tracks play as complete recordings.',
          ),
          if (Platform.isLinux || Platform.isWindows)
            const Text(
              'On desktop, closing the window stops playback and exits.',
            ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: ready ? _sessions : null,
            child: const Text('Open session import and export'),
          ),
          TextButton(
            onPressed: () => showLicensePage(
              context: context,
              applicationName: 'OCF Preview',
            ),
            child: const Text('Open-source licenses'),
          ),
        ],
        if (_importing)
          const LinearProgressIndicator(
            semanticsLabel: 'Copying audio to this device',
          ),
        if (_error != null) Semantics(liveRegion: true, child: Text(_error!)),
      ],
    );
  }

  Future<void> _playButton(LocalAudio? source) async {
    if (_preparing) return;
    if (_state == PlaybackState.playing) {
      _control((engine) => engine.pause());
      return;
    }
    setState(() {
      _preparing = true;
      _error = null;
    });
    try {
      await preparePlayback();
      if (!mounted) return;
      _control((engine) {
        if (_state == PlaybackState.paused) {
          engine.resume();
          return;
        }
        _playingTitle = _useMix
            ? _packTitle
            : source?.title ?? 'Generated stereo noise';
        _playingMode = _useMix ? 'Custom mix' : 'Local audio';
        _playingOfficial = false;
        _tab = 2;
        _showCreateSetup = true;
        final fade = _fade && _seconds > 0
            ? (_seconds < 3 ? _seconds.toDouble() : 3.0)
            : 0.0;
        if (_useMix) {
          _playMix(engine, fade);
        } else if (source != null) {
          engine.playFile(
            _library!.pathOf(source),
            _repeat,
            _seconds.toDouble(),
            fade,
          );
        } else {
          engine.playNoise(_noise, _seconds.toDouble(), fade);
        }
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _preparing = false);
    }
  }

  void _read() {
    final engine = _engine;
    if (engine == null || !mounted) return;
    final state = engine.state;
    final remaining = engine.remaining.ceil();
    final trackElapsed = engine.trackElapsed;
    final nativeElapsed = trackElapsed < 0
        ? engine.timelineElapsed
        : trackElapsed;
    // Avoid flooding accessibility with sub-second slider changes. Paused
    // seeks still show the exact native position, including short clips.
    final elapsed = state == PlaybackState.playing
        ? nativeElapsed.floorToDouble()
        : nativeElapsed;
    final duration = engine.playbackDuration;
    final seekStatus = engine.seekStatus;
    if (state != PlaybackState.playing && state != PlaybackState.paused) {
      _clearArtwork();
      final temporary = _temporaryOfficialAudio;
      _temporaryOfficialAudio = null;
      if (temporary != null) {
        unawaited(OfficialTransfer.discardTemporary(temporary));
      }
    }
    if (state != _state ||
        remaining != _remaining ||
        elapsed != _elapsed ||
        duration != _trackDuration ||
        seekStatus != _seekStatus) {
      setState(() {
        _state = state;
        _remaining = remaining;
        _elapsed = elapsed;
        _trackDuration = duration;
        if (seekStatus == 2 && _seekStatus != 2) {
          _error = 'Could not seek. Playback position was not changed.';
        }
        _seekStatus = seekStatus;
      });
    }
  }

  void _control(void Function(NativeEngine) action) {
    final engine = _engine;
    if (engine == null) return;
    try {
      setState(() => _error = null);
      action(engine);
      _read();
    } catch (error) {
      setState(() => _error = error.toString());
      _read();
    }
  }

  @override
  void dispose() {
    _refresh?.cancel();
    _clearArtwork();
    _engine?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active =
        _preparing ||
        _state == PlaybackState.playing ||
        _state == PlaybackState.paused;
    final status = switch (_state) {
      PlaybackState.stopped => 'Stopped',
      PlaybackState.playing => 'Playing',
      PlaybackState.paused => 'Paused',
      PlaybackState.expired => 'Timer ended',
      PlaybackState.failed =>
        'Playback stopped. A source could not be decoded.',
    };
    final timers = <int, String>{
      0: 'Off',
      10: '10 seconds (test)',
      60: '1 minute',
      300: '5 minutes',
      900: '15 minutes',
      1800: '30 minutes',
      3600: '1 hour',
      10800: '3 hours',
      28800: '8 hours',
    };
    timers.putIfAbsent(_seconds, () => '$_seconds seconds');
    final time = _remaining < 0
        ? ''
        : ' · ${_remaining ~/ 60}:${(_remaining % 60).toString().padLeft(2, '0')} remaining';

    final enabled = _engine != null;
    final source = _source;
    if (_state == PlaybackState.playing || _state == PlaybackState.paused) {
      return Scaffold(
        appBar: AppBar(title: const Text('Now playing')),
        body: NowPlayingPanel(
          title: _playingTitle,
          mode: _playingMode,
          artwork: _playingArtwork,
          generatedCover: _generatedCover,
          details: _playingCustom?.layers ?? const [],
          timerLabel: _playingCustom?.timerLabel,
          paused: _state == PlaybackState.paused,
          preparing: _preparing,
          remaining: _remaining,
          elapsed: _elapsed.floor(),
          position: _elapsed,
          duration: _trackDuration,
          seeking: _seekStatus == 1,
          onSeek: _preparing || _seekStatus == 1 || _trackDuration <= 0
              ? null
              : (seconds) => _control((engine) => engine.seekTo(seconds)),
          volume: _volume,
          onVolume: (value) {
            _engine?.setVolume(value);
            setState(() => _volume = value);
          },
          onToggle: _preparing ? null : () => _playButton(source),
          onStop: _preparing ? null : () => _control((engine) => engine.stop()),
          onNewSession: _preparing ? null : _newSession,
          error: _error,
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('OCF Preview'),
        leading: _tab == 2 && _showCreateSetup
            ? IconButton(
                onPressed: active
                    ? null
                    : () => setState(() => _showCreateSetup = false),
                tooltip: 'Back to Create',
                icon: const Icon(Icons.arrow_back),
              )
            : null,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (value) => setState(() {
          if (value != _tab) _showCreateSetup = false;
          _tab = value;
        }),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.play_arrow), label: 'Play'),
          NavigationDestination(
            icon: Icon(Icons.library_music_outlined),
            label: 'Library',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle_outline),
            label: 'Create',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            label: 'Settings',
          ),
        ],
      ),
      body: _tab != 2 || !_showCreateSetup
          ? SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: _otherTab(active, enabled),
                ),
              ),
            )
          : SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: ListView(
                    padding: const EdgeInsets.all(24),
                    children: [
                      Text(
                        _useMix ? 'Custom mix' : 'Local playback',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Local audio and stereo noise. No account or connection required.',
                      ),
                      const SizedBox(height: 20),
                      OutlinedButton.icon(
                        onPressed:
                            enabled &&
                                !active &&
                                !_importing &&
                                _library != null
                            ? _addAudio
                            : null,
                        icon: const Icon(Icons.audio_file_outlined),
                        label: Text(
                          _importing
                              ? 'Importing audio…'
                              : 'Add WAV, FLAC, or MP3',
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed:
                            enabled &&
                                !active &&
                                !_importing &&
                                _library != null
                            ? _record
                            : null,
                        icon: const Icon(Icons.mic_none),
                        label: const Text('Record a spoken clip'),
                      ),
                      OutlinedButton.icon(
                        onPressed:
                            enabled &&
                                !active &&
                                !_importing &&
                                _library != null
                            ? _official
                            : null,
                        icon: const Icon(Icons.download_outlined),
                        label: const Text('Official OCF audio'),
                      ),
                      OutlinedButton.icon(
                        onPressed:
                            enabled &&
                                !active &&
                                !_importing &&
                                _library != null
                            ? _sessions
                            : null,
                        icon: const Icon(Icons.folder_open),
                        label: const Text('Sessions and portability'),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Mix multiple layers'),
                        value: _useMix,
                        onChanged: enabled && !active && _library != null
                            ? (value) => setState(() => _useMix = value)
                            : null,
                      ),
                      if (_useMix)
                        MixPanel(
                          media: _media,
                          draft: _mix,
                          active: active,
                          onGain: (i, value) => _engine?.setGain(i, value),
                          onSave: _saveMix,
                        ),
                      if (!_useMix && _media.isNotEmpty)
                        DropdownButtonFormField<String>(
                          key: ValueKey(_selected),
                          isExpanded: true,
                          initialValue: source?.key ?? '',
                          decoration: const InputDecoration(
                            labelText: 'Audio source',
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: '',
                              child: Text('Generated noise'),
                            ),
                            for (final item in _media)
                              DropdownMenuItem(
                                value: item.key,
                                child: Text(
                                  item.title,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: enabled && !active && !_importing
                              ? (id) => setState(() {
                                  _selected = id == '' ? null : id;
                                  _repeat = false;
                                })
                              : null,
                        ),
                      if (!_useMix && source != null)
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Repeat whole recording'),
                          subtitle: Text(_roleName(source.role)),
                          value: _repeat,
                          onChanged: enabled && !active
                              ? (v) => setState(() => _repeat = v)
                              : null,
                        ),
                      if (!_useMix && source == null)
                        DropdownButtonFormField<NoiseColor>(
                          initialValue: _noise,
                          decoration: const InputDecoration(
                            labelText: 'Noise color',
                          ),
                          items: NoiseColor.values
                              .map(
                                (n) => DropdownMenuItem(
                                  value: n,
                                  child: Text(
                                    '${n.name[0].toUpperCase()}${n.name.substring(1)} noise',
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: enabled && !active
                              ? (n) => setState(() => _noise = n!)
                              : null,
                        ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<int>(
                        initialValue: _seconds,
                        decoration: const InputDecoration(
                          labelText: 'Stop after',
                        ),
                        items: timers.entries
                            .map(
                              (e) => DropdownMenuItem(
                                value: e.key,
                                child: Text(e.value),
                              ),
                            )
                            .toList(),
                        onChanged: enabled && !active
                            ? (s) => setState(() => _seconds = s!)
                            : null,
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Fade out before timer ends'),
                        value: _fade && _seconds > 0,
                        onChanged: enabled && !active && _seconds > 0
                            ? (v) => setState(() => _fade = v)
                            : null,
                      ),
                      Semantics(
                        label: 'Output volume',
                        child: Slider(
                          value: _volume,
                          semanticFormatterCallback: (v) =>
                              '${(v * 100).round()} percent',
                          onChanged: enabled
                              ? (v) {
                                  _engine?.setVolume(v);
                                  setState(() => _volume = v);
                                }
                              : null,
                        ),
                      ),
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          FilledButton(
                            onPressed: enabled && !_preparing
                                ? () => _playButton(source)
                                : null,
                            child: Text(switch (_state) {
                              PlaybackState.playing => 'Pause',
                              PlaybackState.paused => 'Resume',
                              _ => 'Play',
                            }),
                          ),
                          OutlinedButton(
                            onPressed: active
                                ? () => _control((engine) => engine.stop())
                                : null,
                            child: const Text('Stop'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Semantics(
                        liveRegion: true,
                        child: Text(_preparing ? 'Preparing playback' : status),
                      ),
                      if (time.isNotEmpty) Text(time.substring(3)),
                      if (_error != null)
                        Semantics(liveRegion: true, child: Text(_error!)),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
