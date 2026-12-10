// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'listening_help.dart';

enum StereoChannel {
  left('Left', 'assets/starter/stereo-check-left.wav'),
  right('Right', 'assets/starter/stereo-check-right.wav');

  const StereoChannel(this.label, this.asset);
  final String label;
  final String asset;
}

abstract interface class StereoCheckAudio {
  Future<bool> play(StereoChannel side, {required bool Function() canStart});
  void stop();
  void dispose();
}

/// Use a locally owned engine, not the session engine or Android MediaSession.
/// The assets can be replaced with authorized spoken labels, as long as each
/// clip remains a stereo file with digital silence on the opposite channel.
final class NativeStereoCheckAudio implements StereoCheckAudio {
  NativeStereoCheckAudio({required this.volume});

  final double Function() volume;
  NativeEngine? _engine;
  Directory? _temporary;
  int _generation = 0;
  bool _disposed = false;

  @override
  Future<bool> play(
    StereoChannel side, {
    required bool Function() canStart,
  }) async {
    if (_disposed || !canStart()) return false;
    stop();
    final ticket = _generation;
    final data = await rootBundle.load(side.asset);
    if (_disposed || ticket != _generation || !canStart()) return false;
    Directory? staged;
    try {
      final folder = staged = await Directory.systemTemp.createTemp(
        'ocf-stereo-check-',
      );
      final file = await File('${folder.path}/${side.name}.wav').writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      if (_disposed || ticket != _generation || !canStart()) return false;
      final engine = _engine ??= NativeEngine(independent: true);
      engine.setVolume(volume().clamp(0.0, 0.5));
      engine.playFile(file.path, false, 0, 0);
      _temporary = folder;
      staged = null;
      return true;
    } finally {
      final unused = staged;
      if (unused != null) await _discard(unused);
    }
  }

  static Future<void> _discard(Directory folder) async {
    try {
      await folder.delete(recursive: true);
    } on FileSystemException {
      // The assets are public test tones; a cleanup error must not hide
      // the playback result or prevent the user leaving this screen.
    }
  }

  @override
  void stop() {
    ++_generation;
    _engine?.stop();
    final previous = _temporary;
    _temporary = null;
    if (previous != null) unawaited(_discard(previous));
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    try {
      stop();
    } finally {
      _engine?.dispose();
      _engine = null;
    }
  }
}

class StereoCheckPage extends StatefulWidget {
  const StereoCheckPage({
    super.key,
    required this.audio,
    required this.canPlay,
    this.onToneStarted,
  });

  final StereoCheckAudio audio;
  final bool Function() canPlay;
  final ValueChanged<StereoChannel>? onToneStarted;

  @override
  State<StereoCheckPage> createState() => _StereoCheckPageState();
}

class _StereoCheckPageState extends State<StereoCheckPage>
    with WidgetsBindingObserver {
  bool _loading = false;
  bool _hasStarted = false;
  bool _foreground = true;
  int _generation = 0;
  String? _status;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  bool _canStart() =>
      mounted &&
      _foreground &&
      (ModalRoute.of(context)?.isCurrent ?? false) &&
      widget.canPlay();

  Future<void> _play(StereoChannel side) async {
    if (_loading) return;
    if (!_canStart()) {
      setState(
        () => _status = 'Stop the current session before testing stereo.',
      );
      return;
    }
    final ticket = ++_generation;
    setState(() {
      _loading = true;
      _status = null;
    });
    try {
      final started = await widget.audio.play(side, canStart: _canStart);
      if (!mounted || ticket != _generation) return;
      if (started) widget.onToneStarted?.call(side);
      setState(() {
        _hasStarted = started;
        _status = started
            ? '${side.label} tone sent. You should hear it only on the ${side.name}.'
            : 'The tone did not start. Stop any active audio and try again.';
      });
    } catch (_) {
      if (!mounted || ticket != _generation) return;
      setState(() {
        _hasStarted = false;
        _status = 'Could not play the test tone. Check your audio output and try again.';
      });
    } finally {
      if (mounted && ticket == _generation) setState(() => _loading = false);
    }
  }

  void _stop({String? status}) {
    ++_generation;
    widget.audio.stop();
    setState(() {
      _loading = false;
      _hasStarted = false;
      _status = status;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground && (_hasStarted || _loading)) _stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.audio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) {
        ++_generation;
        widget.audio.stop();
      }
    },
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Stereo check'),
        actions: [AppHelpButton(AppHelpTopic.stereo, beforeOpen: _stop)],
        leading: IconButton(
          tooltip: 'Back from stereo check',
          icon: Icon(
            Icons.adaptive.arrow_back,
            semanticLabel: 'Back from stereo check',
          ),
          onPressed: () => Navigator.maybePop(context),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text(
              'Put on your headphones or earbuds and set a comfortable volume. Play each tone in turn. You should hear Left only on your left, and Right only on your right.',
            ),
            const SizedBox(height: 16),
            for (final side in StereoChannel.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: OutlinedButton(
                  onPressed: _loading ? null : () => _play(side),
                  child: Text('Play ${side.name} tone'),
                ),
              ),
            if (_loading || _hasStarted)
              TextButton(
                onPressed: () => _stop(status: 'Stereo test stopped.'),
                child: const Text('Stop test'),
              ),
            if (_status case final status?)
              Semantics(liveRegion: true, child: Text(status)),
            const SizedBox(height: 16),
            const Text(
              'If both tones come from both sides, check whether mono audio is enabled. If they are reversed, check how you are wearing your headphones. This is an optional offline test.',
            ),
          ],
        ),
      ),
    ),
  );
}
