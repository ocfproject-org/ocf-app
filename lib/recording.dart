// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'media.dart';
import 'personal_takes.dart';
import 'recorded_signal.dart';
import 'transport_platform.dart';

class RecordingPage extends StatefulWidget {
  const RecordingPage({
    super.key,
    required this.library,
    required this.engine,
    this.guided,
  });
  final ({String name, String wording, TakePrompt prompt})? guided;
  final ManagedLibrary library;
  final NativeEngine engine;

  @override
  State<RecordingPage> createState() => _RecordingPageState();
}

class _RecordingPageState extends State<RecordingPage> {
  late final NativeRecorder _recorder = NativeRecorder();
  late final _title = TextEditingController(text: widget.guided?.name);
  final _note = TextEditingController();
  Directory? _folder;
  File? _take;
  bool _busy = false,
      _recording = false,
      _audition = false,
      _affirmation = false;
  bool _finalized = false;
  bool _auditioned = false;
  bool _auditionPaused = false;
  String? _error;
  Timer? _poll;
  double _auditionElapsed = 0;
  double _auditionDuration = 0;

  String _clock(double seconds) {
    final whole = seconds.floor();
    return '${whole ~/ 60}:${(whole % 60).toString().padLeft(2, '0')}';
  }

  Future<void> _begin() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    Directory? folder;
    try {
      if (Platform.isAndroid &&
          await ManagedLibrary.channel.invokeMethod<bool>(
                'requestMicrophone',
              ) !=
              true) {
        if (mounted)
          setState(
            () => _error = 'Microphone permission was not granted. Playback is still available.',
          );
        return;
      }
      if (!mounted) return;
      final root = await Directory(
        '${widget.library.root.path}/recording-drafts',
      ).create(recursive: true);
      folder = await root.createTemp('take-');
      if (!mounted) {
        await folder.delete();
        return;
      }
      final take = File('${folder.path}/original.wav');
      widget.engine.stop();
      _recorder.start(take.path);
      setState(() {
        _folder = folder;
        _take = take;
        _finalized = false;
        _auditioned = false;
        _recording = true;
      });
    } catch (_) {
      if (folder != null && await folder.exists())
        await folder.delete(recursive: true);
      if (mounted)
        setState(
          () => _error =
              'Could not start recording. Check the microphone and free space.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _stop() {
    String? error;
    try {
      _recorder.finish();
    } catch (_) {
      error = 'Recording did not finish cleanly. Your draft was kept.';
    }
    setState(() {
      _recording = false;
      _finalized = error == null;
      _error = error;
    });
  }

  Future<void> _play() async {
    final take = _take;
    if (take == null || !_finalized) return;
    if (_audition) {
      _poll?.cancel();
      widget.engine.stop();
      setState(() {
        _audition = false;
        _auditionPaused = false;
      });
      return;
    }
    setState(() => _busy = true);
    try {
      await preparePlayback();
      if (!mounted) return;
      widget.engine.playFile(take.path, false, 0, 0);
      setState(() {
        _audition = true;
        _auditionPaused = false;
        _auditionElapsed = 0;
        _auditionDuration = 0;
        _auditioned = false;
        _error = null;
      });
      _poll?.cancel();
      _poll = Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (widget.engine.state == PlaybackState.stopped ||
            widget.engine.state == PlaybackState.failed) {
          _poll?.cancel();
          if (mounted) {
            final played =
                widget.engine.state == PlaybackState.stopped &&
                widget.engine.trackCompleted;
            setState(() {
              _audition = false;
              _auditionPaused = false;
              _auditioned = played;
              if (!played) _error = 'This draft did not play successfully.';
            });
          }
        } else if (mounted && widget.guided != null) {
          final seconds = widget.engine.trackElapsed;
          final duration = widget.engine.trackDuration;
          if (seconds >= 0 && duration > 0) {
            setState(() {
              _auditionElapsed = seconds;
              _auditionDuration = duration;
            });
          }
        }
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not play this recording.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toggleAuditionPause() {
    try {
      if (_auditionPaused) {
        widget.engine.resume();
      } else {
        widget.engine.pause();
      }
      setState(() => _auditionPaused = !_auditionPaused);
    } catch (_) {
      setState(() => _error = 'Could not pause or resume this audition.');
    }
  }

  Future<void> _save() async {
    final take = _take;
    if (take == null || !_finalized || _audition) return;
    final guided = widget.guided;
    if (guided != null && !_auditioned) return;
    final name = _title.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Give this recording a name first.');
      return;
    }
    setState(() => _busy = true);
    try {
      _poll?.cancel();
      widget.engine.stop();
      if (guided != null && !await recordingHasSignal(take)) {
        throw const FormatException(
          'No microphone signal was captured. Check microphone access and try again. Your previous take is unchanged.',
        );
      }
      final item = await widget.library.saveRecording(
        take,
        name,
        _affirmation ? MediaRole.affirmation : MediaRole.narration,
        _affirmation && _note.text.trim().isNotEmpty ? _note.text.trim() : null,
        preserveDraft: guided != null,
      );
      if (guided != null) {
        await PersonalTakeIndex(widget.library.root).accept(
          guided.prompt,
          item,
          wording: guided.prompt.sourceRevision == guided.prompt.wordingRevision
              ? null
              : guided.wording,
        );
      }
      final folder = _folder;
      // Acceptance is durable before cleaning the discarded staging copy.
      if (folder != null) {
        try {
          await folder.delete(recursive: true);
        } on FileSystemException {
          // The final library copy already exists; avoid reporting a failed save.
        }
      }
      _folder = null;
      _take = null;
      if (mounted) Navigator.of(context).pop(item);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted)
        setState(
          () => _error = 'Could not save this recording. Check the free space. The local draft was kept.',
        );
    } finally {
      if (mounted)
        setState(() {
          _busy = false;
          _audition = false;
        });
    }
  }

  Future<void> _discard() async {
    final folder = _folder;
    if (folder == null) return;
    _poll?.cancel();
    widget.engine.stop();
    await folder.delete(recursive: true);
    if (mounted)
      setState(() {
        _folder = null;
        _take = null;
        _finalized = false;
        _auditioned = false;
        _audition = false;
        _error = null;
      });
  }

  @override
  void dispose() {
    _poll?.cancel();
    if (_audition) widget.engine.stop();
    if (_recording) {
      try {
        _recorder.finish();
      } catch (_) {
        /* The local draft remains. */
      }
    }
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final guided = widget.guided;
    return PopScope(
      canPop: !_busy && !_recording && _take == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy && mounted) {
          setState(
            () => _error =
                'Stop, then save or discard your draft before leaving.',
          );
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.guided?.name ?? 'Record a spoken clip'),
        ),
        body: guided != null
            ? GuidedRecordingLayout(
                wording: guided.wording,
                controls: _controls(),
              )
            : ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const Text(
                    'Recordings stay on this device. Use headphones for auditioning.',
                  ),
                  const SizedBox(height: 16),
                  ..._controls(),
                ],
              ),
      ),
    );
  }

  List<Widget> _controls() => [
    if (_take == null || _recording)
      FilledButton(
        onPressed: _busy
            ? null
            : _recording
            ? _stop
            : _begin,
        child: Text(_recording ? 'Stop recording' : 'Record'),
      ),
    if (_recording)
      Semantics(liveRegion: true, child: Text('Recording microphone')),
    if (_take != null && !_recording) ...[
      OutlinedButton(
        onPressed: _busy || !_finalized ? null : _play,
        child: Text(_audition ? 'Stop audition' : 'Audition recording'),
      ),
      if (widget.guided == null)
        TextField(
          controller: _title,
          maxLength: 120,
          decoration: const InputDecoration(labelText: 'Clip name'),
        ),
      if (widget.guided == null)
        SwitchListTile(
          title: const Text('This clip is an affirmation'),
          value: _affirmation,
          onChanged: _busy ? null : (v) => setState(() => _affirmation = v),
        ),
      if (_affirmation)
        TextField(
          controller: _note,
          maxLength: 4096,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Affirmation text or note (optional)',
          ),
        ),
      if (widget.guided != null && _finalized)
        if (_audition) ...[
          OutlinedButton(
            onPressed: _busy ? null : _toggleAuditionPause,
            child: Text(_auditionPaused ? 'Resume audition' : 'Pause audition'),
          ),
          LinearProgressIndicator(
            value: _auditionDuration <= 0
                ? null
                : (_auditionElapsed / _auditionDuration).clamp(0.0, 1.0),
            semanticsLabel: 'Recording audition progress',
            semanticsValue: _auditionDuration <= 0
                ? 'Starting'
                : '${_clock(_auditionElapsed)} of ${_clock(_auditionDuration)}',
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 8),
            child: Text(
              _auditionDuration <= 0
                  ? 'Starting audition…'
                  : '${_clock(_auditionElapsed)} / ${_clock(_auditionDuration)}',
            ),
          ),
        ] else
          Semantics(
            liveRegion: true,
            child: Text(
              _auditioned
                  ? 'Audition complete. You can accept this take.'
                  : 'Play the draft to the end to enable Accept this take.',
            ),
          ),
      FilledButton(
        onPressed:
            _busy ||
                !_finalized ||
                _audition ||
                (widget.guided != null && !_auditioned)
            ? null
            : _save,
        child: Text(
          widget.guided == null ? 'Save recording' : 'Accept this take',
        ),
      ),
      OutlinedButton(
        onPressed: _busy ? null : _discard,
        child: const Text('Discard this draft'),
      ),
    ],
    if (_error != null) Semantics(liveRegion: true, child: Text(_error!)),
  ];
}

/// The script can be arbitrarily long without moving the transport out of
/// reach. Keep the controls scrollable at narrow heights/large text sizes.
class GuidedRecordingLayout extends StatelessWidget {
  const GuidedRecordingLayout({
    super.key,
    required this.wording,
    required this.controls,
  });

  final String wording;
  final List<Widget> controls;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: LayoutBuilder(
      builder: (context, bounds) => Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              key: const Key('guided-recording-script'),
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Read this prompt at your own pace.',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  SelectableText(wording),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: bounds.maxHeight * .58),
            child: SingleChildScrollView(
              key: const Key('guided-recording-controls'),
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: controls,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
