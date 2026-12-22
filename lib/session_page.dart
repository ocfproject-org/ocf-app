// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:typed_data';

import 'desktop_file_selector.dart';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:material_ui/material_ui.dart';

import 'l10n/strings.dart';
import 'custom_presentation.dart';
import 'engine.dart';
import 'export_filename.dart';
import 'export_location.dart';
import 'media.dart';
import 'mix.dart';
import 'session_pack.dart';
import 'session_artwork.dart';
import 'timeline.dart';
import 'timeline_native_plan.dart';
import 'listening_help.dart';

typedef SessionSelection = ({PackRecipe recipe, Uint8List? artwork});

class SessionPage extends StatefulWidget {
  const SessionPage({
    super.key,
    required this.library,
    required this.media,
    required this.mix,
    required this.initialTitle,
    required this.extensions,
    this.initialArtwork,
    this.timeline,
  });
  final ManagedLibrary library;
  final List<LocalAudio> media;
  final MixDraft mix;
  final String initialTitle;
  final Map<String, Object?> extensions;
  final Uint8List? initialArtwork;
  final SessionTimeline? timeline;

  @override
  State<SessionPage> createState() => _SessionPageState();
}

class _SessionPageState extends State<SessionPage> {
  late final _title = TextEditingController(text: widget.initialTitle);
  late final _selected = <String>{...?widget.timeline?.sources};
  late Uint8List? _artwork = widget.initialArtwork;
  bool _working = false;
  NativeFlacExport? _audioJob;
  double? _audioProgress;
  bool _cancellingAudio = false;
  bool _preferCompact = false;
  bool get _canCompact =>
      widget.timeline != null &&
      _selected.containsAll(widget.timeline!.sources);
  String? _status;

  List<LocalAudio> get _items {
    final ids =
        widget.timeline?.sources ??
        widget.mix.files.whereType<String>().toSet();
    return widget.media.where((item) => ids.contains(item.key)).toList();
  }

  PackRecipe _recipe(Set<String> included) {
    final title = _title.text.trim();
    if (title.isEmpty || title.length > 120) {
      throw const FormatException('Enter a session name.');
    }
    final timeline = widget.timeline;
    return PackRecipe(
      title,
      widget.mix,
      _items,
      included,
      widget.extensions,
      timeline == null
          ? null
          : SessionTimeline(
              title: title,
              blocks: timeline.blocks,
              limitFrames: timeline.limitFrames,
              ending: timeline.ending,
              wakingMarkers: timeline.wakingMarkers,
              wakingTailFrames: timeline.wakingTailFrames,
              bedTransitionFrames: timeline.bedTransitionFrames,
              background: timeline.background,
              transitionCue: timeline.transitionCue,
              personalFunctionId: timeline.personalFunctionId,
            ),
    );
  }

  void _apply() {
    try {
      Navigator.of(context).pop((recipe: _recipe({}), artwork: _artwork));
    } on FormatException catch (e) {
      setState(() => _status = e.message);
    }
  }

  Future<void> _pickArtwork() async {
    setState(() {
      _working = true;
      _status = null;
    });
    File? staged;
    try {
      final File source;
      if (Platform.isAndroid) {
        final picked = await ManagedLibrary.channel
            .invokeMapMethod<String, String>('pickArtwork');
        if (picked == null) return;
        final path = picked['path'] ?? '';
        if (!path.startsWith('${widget.library.root.path}/intake/')) {
          throw const FormatException(
            'The system picker returned an unexpected file.',
          );
        }
        source = staged = File(path);
      } else {
        final picked = await desktopFileSelector().openFile(
          acceptedTypeGroups: const [
            XTypeGroup(
              label: 'Cover image',
              extensions: ['png', 'jpg', 'jpeg'],
            ),
          ],
        );
        if (picked == null) return;
        source = File(picked.path);
      }
      final cover = await normalizeLocalArtwork(source);
      if (mounted) {
        setState(() {
          _artwork = cover;
          _status = 'Cover ready. Apply it or include it in a session ZIP.';
        });
      }
    } on FormatException catch (e) {
      if (mounted) setState(() => _status = e.message);
    } catch (_) {
      if (mounted) setState(() => _status = 'Could not open that cover image.');
    } finally {
      try {
        await staged?.delete();
      } on FileSystemException {
        // The app-owned picker copy may have already been removed.
      }
      if (mounted) setState(() => _working = false);
    }
  }

  String _size(int bytes) => bytes < 1024 * 1024
      ? '${(bytes / 1024).toStringAsFixed(1)} KiB'
      : '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MiB';

  String _exported(
    ({bool compact, int bytes, int? fullBytes}) result,
    bool tried,
  ) {
    if (result.compact) {
      return 'Compact session exported: ${_size(result.bytes)} instead of ${_size(result.fullBytes!)}.';
    }
    if (tried) {
      return 'Session exported with full sources (${_size(result.bytes)}). No verified smaller copy was available.';
    }
    return 'Session exported.';
  }

  Future<void> _export(bool zip) async {
    setState(() {
      _working = true;
      _status = null;
    });
    Directory? temp;
    try {
      final items = _items;
      final required =
          widget.timeline?.sources.length ??
          widget.mix.files.whereType<String>().toSet().length;
      if (items.length != required) {
        throw const FormatException(
          'Restore every source before exporting the current session.',
        );
      }
      final recipe = _recipe(zip ? Set<String>.of(_selected) : {});
      Uint8List? cover = _artwork;
      if (zip && cover == null) {
        final byId = {for (final item in items) item.key: item};
        final timeline = recipe.timeline;
        final presentation = timeline == null
            ? CustomPresentation.fromMix(
                recipe.title,
                recipe.mix,
                recipe.mix.files.map((id) => byId[id]).toList(),
                recipe.mix.timer,
              )
            : CustomPresentation.fromTimeline(
                timeline,
                timeline.resolveDurations(byId),
              );
        cover = await presentation.makeCover();
        if (cover == null) {
          throw const FormatException(
            'Could not create the cover for this ZIP.',
          );
        }
      }
      final extension = zip ? 'zip' : 'json';
      final preferCompact = zip && _canCompact && _preferCompact;
      final filename = sessionExportFilename(recipe.title, zip: zip);
      if (Platform.isAndroid) {
        final parent = await Directory(
          '${widget.library.root.path}/pack-exports',
        ).create(recursive: true);
        temp = await parent.createTemp('session-');
        final output = File('${temp.path}/$filename');
        final result = await SessionPack.export(
          output,
          recipe,
          widget.library,
          zip: zip,
          artwork: cover,
          preferCompact: preferCompact,
        );
        if (!mounted) return;
        final saved = await ManagedLibrary.channel.invokeMethod<bool>(
          'saveSession',
          {'path': output.path},
        );
        if (mounted)
          setState(
            () => _status = saved == true
                ? _exported(result, preferCompact)
                : 'Export cancelled.',
          );
      } else {
        final initial = await ExportLocation(widget.library.root)
            .desktopInitial(createDefault: true);
        final choice = await desktopFileSelector().getSaveLocation(
          acceptedTypeGroups: [
            XTypeGroup(label: 'OCF session', extensions: [extension]),
          ],
          options: SaveDialogOptions(
            suggestedName: filename,
            initialDirectory: initial,
          ),
        );
        if (!mounted) return;
        if (choice == null) {
          setState(() => _status = 'Export cancelled.');
          return;
        }
        final result = await SessionPack.export(
          File(choice.path),
          recipe,
          widget.library,
          zip: zip,
          artwork: cover,
          preferCompact: preferCompact,
        );
        if (mounted) setState(() => _status = _exported(result, preferCompact));
      }
    } on FormatException catch (e) {
      if (mounted) setState(() => _status = e.message);
    } catch (_) {
      if (mounted)
        setState(
          () => _status = 'Could not finish exporting the session. Check the destination and free space.',
        );
    } finally {
      if (temp != null && await temp.exists())
        await temp.delete(recursive: true);
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _exportAudio() async {
    setState(() {
      _working = true;
      _audioProgress = null;
      _cancellingAudio = false;
      _status = null;
    });
    Directory? stage;
    try {
      final timeline = _recipe({}).timeline!;
      if (timeline.blocks.isEmpty) {
        throw const FormatException(
          'Add a block to Play order before exporting audio.',
        );
      }
      final plan = await buildNativeTimelinePlan(
        timeline,
        widget.library,
        _items,
      );
      final cover =
          _artwork ??
          await CustomPresentation.fromTimeline(
            timeline,
            plan.durations,
          ).makeCover();
      if (cover == null)
        throw const FormatException('Could not prepare the session cover.');
      await verifyPortableArtwork(cover);
      if (!mounted) return;
      final filename = timelineFlacFilename(timeline.title);
      String? destination;
      if (!Platform.isAndroid) {
        final initial = await ExportLocation(widget.library.root)
            .desktopInitial(createDefault: true);
        if (!mounted) return;
        final choice = await desktopFileSelector().getSaveLocation(
          acceptedTypeGroups: const [
            XTypeGroup(label: 'FLAC audio', extensions: ['flac']),
          ],
          options: SaveDialogOptions(
            suggestedName: filename,
            initialDirectory: initial,
          ),
        );
        if (!mounted) return;
        if (choice == null) {
          setState(() => _status = 'Audio export cancelled.');
          return;
        }
        destination = choice.path;
        if (!destination.toLowerCase().endsWith('.flac'))
          destination += '.flac';
        if (await FileSystemEntity.type(destination, followLinks: false) !=
            FileSystemEntityType.notFound) {
          throw const FormatException(
            'A file already has that name. Choose a new name.',
          );
        }
        stage = await File(destination).parent.createTemp('.ocf-export-');
      } else {
        final parent = await Directory(
          '${widget.library.root.path}/pack-exports',
        ).create(recursive: true);
        stage = await parent.createTemp('audio-');
      }
      if (!mounted) return;
      final staged = File('${stage.path}/$filename');
      // No device output is started. The worker owns its decoder instance.
      final job = NativeFlacExport();
      setState(() => _audioJob = job);
      final rendered = await job.render(
        blocks: plan.blocks,
        sweeps: plan.sweeps,
        waking: null,
        wakingWindows: plan.waking,
        bedTransitionFrames: plan.bedTransitionFrames,
        mixFlags: plan.mixFlags,
        stop: plan.stop,
        fade: plan.fade,
        path: staged.path,
        title: timeline.templateOrigin == null
            ? timeline.title
            : "${timeline.title} (Custom)",
        cover: cover,
        onProgress: (done, total) {
          if (mounted &&
              !_cancellingAudio &&
              !_audioProgressIsCurrent(done, total)) {
            setState(() => _audioProgress = done / total);
          }
        },
      );
      if (!mounted) return;
      setState(() {
        _audioJob = null;
        _audioProgress = null;
      });
      if (!rendered || _cancellingAudio) {
        setState(() => _status = 'Audio export cancelled.');
        return;
      }
      if (Platform.isAndroid) {
        final saved = await ManagedLibrary.channel.invokeMethod<bool>(
          'saveSession',
          {'path': staged.path},
        );
        if (mounted) {
          setState(
            () => _status = saved == true
                ? 'FLAC audio saved.'
                : 'Audio export cancelled.',
          );
        }
      } else {
        NativeFlacExport.publishFile(staged.path, destination!);
        setState(() => _status = 'FLAC audio saved.');
      }
    } on TimelineMixUnsupported {
      if (mounted) setState(() => _status = ocfStrings(context).timelineMixEngineUnsupported);
    } on FormatException catch (e) {
      if (mounted) setState(() => _status = e.message);
    } on PlatformException catch (e) {
      if (mounted)
        setState(() => _status = e.message ?? 'Could not save the audio.');
    } catch (_) {
      if (mounted) {
        setState(
          () => _status =
              'Could not export the audio. Check the sources and free space.',
        );
      }
    } finally {
      try {
        await stage?.delete(recursive: true);
      } on FileSystemException {
        // Never remove anything outside the app-created staging directory.
      }
      if (mounted) {
        setState(() {
          _audioJob = null;
          _audioProgress = null;
          _working = false;
        });
      }
    }
  }

  bool _audioProgressIsCurrent(int done, int total) =>
      total < 1 || _audioProgress == done / total;

  Future<void> _import() async {
    setState(() {
      _working = true;
      _status = null;
    });
    File? staged;
    PackPreview? preview;
    try {
      String path;
      String name;
      if (Platform.isAndroid) {
        final selected = await ManagedLibrary.channel
            .invokeMapMethod<String, String>('pickSession');
        if (selected == null) {
          if (mounted) setState(() => _status = 'Import cancelled.');
          return;
        }
        path = selected['path'] ?? '';
        name = selected['name'] ?? '';
        if (!path.startsWith('${widget.library.root.path}/intake/')) {
          throw const FormatException(
            'The system picker returned an unexpected file.',
          );
        }
        staged = File(path);
      } else {
        final selected = await desktopFileSelector().openFile(
          acceptedTypeGroups: const [
            XTypeGroup(label: 'OCF session', extensions: ['zip', 'json']),
          ],
        );
        if (selected == null) {
          if (mounted) setState(() => _status = 'Import cancelled.');
          return;
        }
        path = selected.path;
        name = selected.name;
      }
      final extension = name.split('.').last.toLowerCase();
      if (extension != 'zip' && extension != 'json')
        throw const FormatException('Choose a session JSON or ZIP.');
      preview = await SessionPack.preview(
        File(path),
        widget.library,
        zip: extension == 'zip',
      );
      if (!mounted) return;
      final verified = preview;
      final accept = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(verified.recipe.title),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${verified.included} verified audio file(s) in this session.',
                ),
                if (verified.recipe.timeline case final timeline?)
                  Text('${timeline.blocks.length} ordered timeline blocks'),
                if (verified.artwork case final cover?)
                  Image.memory(
                    cover,
                    width: 112,
                    height: 112,
                    semanticLabel: 'Imported session cover',
                  ),
                if (verified.missing.isNotEmpty) ...[
                  const Text(
                    'Missing sources. Add matching files in Library to relink them:',
                  ),
                  for (final item in verified.missing) Text('• ${item.title}'),
                ],
                const Text(
                  'This will open the session without starting playback.',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Import session'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (accept != true) {
        setState(() => _status = 'Import cancelled.');
        return;
      }
      await preview.install(widget.library);
      if (mounted)
        Navigator.of(context)
            .pop((recipe: preview.recipe, artwork: preview.artwork));
    } on FormatException catch (e) {
      if (mounted) setState(() => _status = e.message);
    } catch (_) {
      if (mounted)
        setState(
          () => _status = 'Could not import this session. Nothing in your library was replaced.',
        );
    } finally {
      await preview?.cancel();
      if (staged != null && await staged.exists()) await staged.delete();
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  void dispose() {
    _audioJob?.cancel();
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(ocfStrings(context).sessionsPortability),
        actions: const [AppHelpButton(AppHelpTopic.sessionFiles)],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              widget.timeline == null
                  ? 'A recipe stores your mix settings. A session ZIP carries the cover and only the audio you choose below.'
                  : 'A recipe stores the play order. Include all audio below to play the ZIP offline without the original files.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _title,
              maxLength: 120,
              enabled: !_working,
              decoration: const InputDecoration(labelText: 'Session name'),
            ),
            if (_artwork case final cover?)
              Align(
                alignment: Alignment.centerLeft,
                child: Image.memory(
                  cover,
                  width: 112,
                  height: 112,
                  semanticLabel: 'Selected session cover',
                ),
              )
            else
              const Text('Cover: generated from this session'),
            OutlinedButton(
              onPressed: _working ? null : _pickArtwork,
              child: const Text('Choose cover image'),
            ),
            if (_artwork != null)
              TextButton(
                onPressed: _working
                    ? null
                    : () => setState(() {
                        _artwork = null;
                        _status = 'This session will use a generated cover.';
                      }),
                child: const Text('Use generated cover'),
              ),
            FilledButton(
              onPressed: _working ? null : _apply,
              child: const Text('Apply to current session'),
            ),
            for (final item in _items)
              CheckboxListTile(
                value: _selected.contains(item.key),
                title: Text(item.title),
                subtitle: const Text('Include this audio in ZIP'),
                onChanged: _working
                    ? null
                    : (v) => setState(() {
                        if (v == true) {
                          _selected.add(item.key);
                        } else {
                          _selected.remove(item.key);
                        }
                      }),
              ),
            if (widget.timeline != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _preferCompact && _canCompact,
                onChanged: _working || !_canCompact
                    ? null
                    : (v) => setState(() => _preferCompact = v),
                title: const Text('Prefer a smaller session ZIP'),
                subtitle: Text(
                  _canCompact
                      ? 'Copy only used bed ranges when it preserves playback and saves space. Voice clips and beds that need a full loop stay intact. Leave off to include the full files.'
                      : 'Include all session audio to use this option.',
                ),
              ),
            OutlinedButton(
              onPressed: _working ? null : () => _export(false),
              child: const Text('Export recipe JSON'),
            ),
            OutlinedButton(
              onPressed: _working ? null : () => _export(true),
              child: const Text('Export session ZIP'),
            ),
            if (widget.timeline != null) ...[
              OutlinedButton(
                onPressed: _working ? null : _exportAudio,
                child: const Text('Export combined audio (FLAC)'),
              ),
              const Text(
                'One audio file with the session cover. Use a ZIP to keep the session editable.',
              ),
            ],
            if (_audioJob != null)
              TextButton(
                onPressed: _cancellingAudio
                    ? null
                    : () {
                        _audioJob?.cancel();
                        setState(() => _cancellingAudio = true);
                      },
                child: Text(
                  _cancellingAudio
                      ? 'Cancelling audio export…'
                      : 'Cancel audio export',
                ),
              ),
            if (widget.timeline == null)
              FilledButton(
                onPressed: _working ? null : _import,
                child: const Text('Open recipe JSON or session ZIP'),
              ),
            if (_working)
              LinearProgressIndicator(
                value: _audioProgress,
                semanticsLabel: _audioJob == null
                    ? 'Working on session file'
                    : 'Rendering combined audio',
              ),
            if (_status != null)
              Semantics(liveRegion: true, child: Text(_status!)),
          ],
        ),
      ),
    );
  }
}
