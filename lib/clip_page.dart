// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'media.dart';
import 'transport_platform.dart';

double? clipTime(String input) {
  final parts = input.trim().split(':');
  if (parts.length == 1) {
    final value = double.tryParse(parts.single);
    return value != null && value.isFinite && value >= 0 ? value : null;
  }
  if (parts.length != 2 && parts.length != 3) return null;
  final seconds = double.tryParse(parts.last);
  final minutes = int.tryParse(parts[parts.length - 2]);
  final hours = parts.length == 3 ? int.tryParse(parts.first) : 0;
  if (hours == null ||
      hours < 0 ||
      minutes == null ||
      minutes < 0 ||
      (parts.length == 3 && minutes >= 60) ||
      seconds == null ||
      !seconds.isFinite ||
      seconds < 0 ||
      seconds >= 60) {
    return null;
  }
  return hours * 3600 + minutes * 60 + seconds;
}

class ClipPage extends StatefulWidget {
  const ClipPage({
    super.key,
    required this.library,
    required this.source,
    required this.engine,
  });

  final ManagedLibrary library;
  final LocalAudio source;
  final NativeEngine engine;

  @override
  State<ClipPage> createState() => _ClipPageState();
}

class _ClipPageState extends State<ClipPage> {
  final _from = TextEditingController(text: '0');
  late final _to = TextEditingController(
    text: widget.source.seconds.toStringAsFixed(6),
  );
  late final _name = TextEditingController(
    text:
        '${widget.source.title.replaceFirst(RegExp(r'\.(flac|wav|mp3)$', caseSensitive: false), '')} excerpt',
  );
  late MediaRole _role =
      widget.source.role == MediaRole.narration ||
          widget.source.role == MediaRole.affirmation
      ? MediaRole.narration
      : MediaRole.signalBed;
  Directory? _preview;
  bool _busy = false;
  String? _status;

  Future<void> _stopPreview() async {
    final folder = _preview;
    if (folder == null) return;
    widget.engine.stop();
    _preview = null;
    await folder.delete(recursive: true);
  }

  Future<void> _process({required bool save}) async {
    if (_busy) return;
    final start = clipTime(_from.text);
    final end = clipTime(_to.text);
    final title = _name.text.trim();
    final shortBy = end == null ? 1.0 : end - widget.source.seconds;
    if (start == null || end == null || end <= start || shortBy > .000001) {
      setState(
        () => _status = 'Choose a start and end within the original audio. End must be after start.',
      );
      return;
    }
    if (save && (title.isEmpty || title.length > 120)) {
      setState(() => _status = 'Enter a name up to 120 characters.');
      return;
    }
    setState(() {
      _busy = true;
      _status = save ? 'Saving excerpt…' : 'Preparing excerpt…';
    });
    Directory? folder;
    try {
      await _stopPreview();
      final parent = await Directory('${widget.library.root.path}/clip-work')
          .create(recursive: true);
      folder = await parent.createTemp('excerpt-');
      final fromPath = widget.library.pathOf(widget.source);
      final toPath = '${folder.path}/excerpt.wav';
      await NativeEngine.extractClipInBackground(fromPath, toPath, start, end);
      if (!mounted) return;
      if (save) {
        final saved = await widget.library.importFile(
          File(toPath),
          '$title.wav',
          _role,
        );
        if (mounted) Navigator.pop(context, saved);
      } else {
        await preparePlayback();
        if (!mounted) return;
        widget.engine.playFile(toPath, false, 0, 0);
        _preview = folder;
        folder = null;
        setState(() => _status = 'Excerpt preview started.');
      }
    } on FormatException catch (e) {
      if (mounted) setState(() => _status = e.message);
    } on StateError catch (e) {
      if (mounted) setState(() => _status = e.message);
    } catch (error) {
      assert(() {
        debugPrint('Excerpt worker failed: ${error.runtimeType}');
        return true;
      }());
      if (mounted)
        setState(
          () => _status =
              'Could not prepare this excerpt. Check available storage.',
        );
    } finally {
      try {
        await folder?.delete(recursive: true);
      } on FileSystemException {
        // Do not block the controls if a temporary file was already removed.
      }
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    // Stop closes the active device and decoder before removing its input.
    final folder = _preview;
    if (folder != null) {
      try {
        widget.engine.stop();
        folder.deleteSync(recursive: true);
      } catch (_) {
        // Cleanup is best effort if the OS already removed the staging area.
      }
    }
    _from.dispose();
    _to.dispose();
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('Create audio excerpt')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            widget.source.title,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'Source length: ${widget.source.seconds.toStringAsFixed(2)} seconds',
          ),
          const Text(
            'Use seconds or minutes:seconds, such as 1:30.5. The original stays unchanged.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _from,
            enabled: !_busy,
            decoration: const InputDecoration(labelText: 'Start time'),
          ),
          TextField(
            controller: _to,
            enabled: !_busy,
            decoration: const InputDecoration(labelText: 'End time'),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            children: [
              OutlinedButton(
                onPressed: _busy ? null : () => _process(save: false),
                child: const Text('Preview excerpt'),
              ),
              if (_preview != null)
                TextButton(
                  onPressed: _busy
                      ? null
                      : () async {
                          await _stopPreview();
                          if (mounted)
                            setState(() => _status = 'Preview stopped.');
                        },
                  child: const Text('Stop preview'),
                ),
            ],
          ),
          TextField(
            controller: _name,
            maxLength: 120,
            enabled: !_busy,
            decoration: const InputDecoration(labelText: 'Excerpt name'),
          ),
          DropdownButtonFormField<MediaRole>(
            initialValue: _role,
            decoration: const InputDecoration(labelText: 'Use excerpt as'),
            items: const [
              DropdownMenuItem(
                value: MediaRole.signalBed,
                child: Text('Binaural or sound bed'),
              ),
              DropdownMenuItem(
                value: MediaRole.narration,
                child: Text('Spoken clip'),
              ),
            ],
            onChanged: _busy
                ? null
                : (v) {
                    if (v != null) setState(() => _role = v);
                  },
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : () => _process(save: true),
            child: const Text('Save excerpt to library'),
          ),
          if (_busy) const LinearProgressIndicator(),
          if (_status case final status?)
            Semantics(liveRegion: true, child: Text(status)),
        ],
      ),
    ),
  );
}
