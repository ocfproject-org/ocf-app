// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:typed_data';

import 'desktop_file_selector.dart';
import 'apple_portable_files.dart';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'l10n/session_ui_copy.dart';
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
    this.fileSelector = desktopFileSelector,
    this.appleFiles,
  });
  final ManagedLibrary library;
  final List<LocalAudio> media;
  final MixDraft mix;
  final String initialTitle;
  final Map<String, Object?> extensions;
  final Uint8List? initialArtwork;
  final SessionTimeline? timeline;
  final FileSelectorPlatform Function() fileSelector;
  final ApplePortableFiles? appleFiles;

  @override
  State<SessionPage> createState() => _SessionPageState();
}

class _SessionPageState extends State<SessionPage> {
  ApplePortableFiles? get _appleFiles => widget.appleFiles ??
      (ApplePortableFiles.available ? ApplePortableFiles(widget.library.root) : null);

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
      widget.timeline!.arrangement == null &&
      _selected.containsAll(widget.timeline!.sources);
  String Function(AppLocalizations)? _status;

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
    final graph = timeline?.arrangement;
    if (graph != null) {
      final settings = graph.settings;
      final renamed = graph.withSettings(SessionTimeline(
        title: title, blocks: [], limitFrames: settings.limitFrames,
        ending: settings.ending, wakingMarkers: settings.wakingMarkers,
        wakingTailFrames: settings.wakingTailFrames,
        bedTransitionFrames: settings.bedTransitionFrames,
        endFadeFrames: settings.endFadeFrames,
        background: settings.background, backgroundAudioKey: settings.backgroundAudioKey, transitionCue: settings.transitionCue,
        personalFunctionId: settings.personalFunctionId,
      ));
      return PackRecipe(title, widget.mix, _items, included, widget.extensions,
        SessionTimeline.fromArrangement(renamed));
    }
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
              endFadeFrames: timeline.endFadeFrames,
              background: timeline.background, backgroundAudioKey: timeline.backgroundAudioKey,
              transitionCue: timeline.transitionCue,
              personalFunctionId: timeline.personalFunctionId,
            ),
    );
  }

  void _apply() {
    try {
      Navigator.of(context).pop((recipe: _recipe({}), artwork: _artwork));
    } on FormatException catch (e) {
      setState(
        () =>
            _status = (copy) =>
                sessionUiError(copy, e.message, copy.sessionUiNeedName),
      );
    }
  }

  Future<void> _pickArtwork() async {
    final copy = ocfStrings(context);
    setState(() {
      _working = true;
      _status = null;
    });
    File? staged;
    try {
      final File source;
      if (_appleFiles != null) {
        final picked = await _appleFiles!.pick(ApplePortableKind.artwork);
        if (picked == null) return;
        source = staged = picked.file;
      } else if (Platform.isAndroid) {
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
        final picked = await widget.fileSelector().openFile(
          acceptedTypeGroups: [
            XTypeGroup(
              label: copy.sessionUiCoverImage,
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
          _status = (copy) => copy.sessionUiCoverReady;
        });
      }
    } on FormatException catch (e) {
      if (mounted)
        setState(
          () => _status = (copy) =>
              sessionUiError(copy, e.message, copy.sessionUiCoverOpenFailed),
        );
    } catch (_) {
      if (mounted)
        setState(() => _status = (copy) => copy.sessionUiCoverOpenFailed);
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

  String Function(AppLocalizations) _exported(
    ({bool compact, int bytes, int? fullBytes}) result,
    bool tried,
  ) {
    if (result.compact) {
      return (copy) => copy.sessionUiCompactExported(
        _size(result.bytes),
        _size(result.fullBytes!),
      );
    }
    if (tried) {
      return (copy) => copy.sessionUiFullExported(_size(result.bytes));
    }
    return (copy) => copy.sessionUiExported;
  }

  Future<void> _export(bool zip) async {
    final copy = ocfStrings(context);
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
      if (Platform.isAndroid || _appleFiles != null) {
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
        final saved = _appleFiles != null
            ? await _appleFiles!.save(output)
            : await ManagedLibrary.channel.invokeMethod<bool>('saveSession', {'path': output.path});
        if (mounted)
          setState(
            () => _status = saved == true
                ? _exported(result, preferCompact)
                : (copy) => copy.sessionUiExportCancelled,
          );
      } else {
        final initial = await ExportLocation(widget.library.root)
            .desktopInitial(createDefault: true);
        final choice = await widget.fileSelector().getSaveLocation(
          acceptedTypeGroups: [
            XTypeGroup(label: copy.sessionUiFileType, extensions: [extension]),
          ],
          options: SaveDialogOptions(
            suggestedName: filename,
            initialDirectory: initial,
          ),
        );
        if (!mounted) return;
        if (choice == null) {
          setState(() => _status = (copy) => copy.sessionUiExportCancelled);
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
      if (mounted)
        setState(
          () =>
              _status = (copy) =>
                  sessionUiError(copy, e.message, copy.sessionUiExportFailed),
        );
    } catch (_) {
      if (mounted)
        setState(() => _status = (copy) => copy.sessionUiExportFailed);
    } finally {
      if (temp != null && await temp.exists())
        await temp.delete(recursive: true);
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _exportAudio() async {
    final copy = ocfStrings(context);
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
      if (!Platform.isAndroid && _appleFiles == null) {
        final initial = await ExportLocation(widget.library.root)
            .desktopInitial(createDefault: true);
        if (!mounted) return;
        final choice = await widget.fileSelector().getSaveLocation(
          acceptedTypeGroups: [
            XTypeGroup(label: copy.sessionUiFlacType, extensions: ['flac']),
          ],
          options: SaveDialogOptions(
            suggestedName: filename,
            initialDirectory: initial,
          ),
        );
        if (!mounted) return;
        if (choice == null) {
          setState(() => _status = (copy) => copy.sessionUiAudioCancelled);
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
        ambiencePath: plan.ambiencePath,
        endFadeFrames: plan.endFadeFrames,
        joins: plan.joins,
        intervals: plan.intervals,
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
        setState(() => _status = (copy) => copy.sessionUiAudioCancelled);
        return;
      }
      if (Platform.isAndroid || _appleFiles != null) {
        final saved = _appleFiles != null
            ? await _appleFiles!.save(staged)
            : await ManagedLibrary.channel.invokeMethod<bool>('saveSession', {'path': staged.path});
        if (mounted) {
          setState(
            () => _status = saved == true
                ? (copy) => copy.sessionUiFlacSaved
                : (copy) => copy.sessionUiAudioCancelled,
          );
        }
      } else {
        NativeFlacExport.publishFile(staged.path, destination!);
        setState(() => _status = (copy) => copy.sessionUiFlacSaved);
      }
    } on TimelineMixUnsupported {
      if (mounted)
        setState(() => _status = (copy) => copy.timelineMixEngineUnsupported);
    } on FormatException catch (e) {
      if (mounted)
        setState(
          () => _status = (copy) =>
              sessionUiError(copy, e.message, copy.sessionUiAudioExportFailed),
        );
    } on PlatformException catch (e) {
      if (mounted)
        setState(
          () => _status = (copy) =>
              sessionUiError(copy, e.message, copy.sessionUiAudioSaveFailed),
        );
    } catch (_) {
      if (mounted) {
        setState(() => _status = (copy) => copy.sessionUiAudioExportFailed);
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
    final copy = ocfStrings(context);
    setState(() {
      _working = true;
      _status = null;
    });
    File? staged;
    PackPreview? preview;
    try {
      String path;
      String name;
      if (_appleFiles != null) {
        final selected = await _appleFiles!.pick(ApplePortableKind.session);
        if (selected == null) {
          if (mounted) setState(() => _status = (copy) => copy.sessionUiImportCancelled);
          return;
        }
        staged = selected.file;
        path = selected.file.path;
        name = selected.name;
      } else if (Platform.isAndroid) {
        final selected = await ManagedLibrary.channel
            .invokeMapMethod<String, String>('pickSession');
        if (selected == null) {
          if (mounted)
            setState(() => _status = (copy) => copy.sessionUiImportCancelled);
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
        final selected = await widget.fileSelector().openFile(
          acceptedTypeGroups: [
            XTypeGroup(
              label: copy.sessionUiFileType,
              extensions: ['zip', 'json'],
            ),
          ],
        );
        if (selected == null) {
          if (mounted)
            setState(() => _status = (copy) => copy.sessionUiImportCancelled);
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
                Text(copy.sessionUiVerifiedFiles(verified.included)),
                if (verified.recipe.timeline case final timeline?)
                  Text(copy.sessionUiOrderedBlocks(timeline.blocks.length)),
                if (verified.artwork case final cover?)
                  Image.memory(
                    cover,
                    width: 112,
                    height: 112,
                    semanticLabel: copy.sessionUiImportedCover,
                  ),
                if (verified.missing.isNotEmpty) ...[
                  Text(copy.sessionUiRelinkSources),
                  for (final item in verified.missing) Text('• ${item.title}'),
                ],
                Text(copy.sessionUiNoAutoPlay),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(copy.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(copy.sessionUiImport),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (accept != true) {
        setState(() => _status = (copy) => copy.sessionUiImportCancelled);
        return;
      }
      await preview.install(widget.library);
      if (mounted)
        Navigator.of(context)
            .pop((recipe: preview.recipe, artwork: preview.artwork));
    } on FormatException catch (e) {
      if (mounted)
        setState(
          () =>
              _status = (copy) =>
                  sessionUiError(copy, e.message, copy.sessionUiImportFailed),
        );
    } catch (_) {
      if (mounted)
        setState(() => _status = (copy) => copy.sessionUiImportFailed);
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
    final copy = ocfStrings(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(copy.sessionsPortability),
        actions: const [AppHelpButton(AppHelpTopic.sessionFiles)],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              widget.timeline == null
                  ? copy.sessionUiMixRecipe
                  : copy.sessionUiTimelineRecipe,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _title,
              maxLength: 120,
              enabled: !_working,
              decoration: InputDecoration(labelText: copy.savedMixName),
            ),
            if (_artwork case final cover?)
              Align(
                alignment: Alignment.centerLeft,
                child: Image.memory(
                  cover,
                  width: 112,
                  height: 112,
                  semanticLabel: copy.sessionUiSelectedCover,
                ),
              )
            else
              Text(copy.sessionUiGeneratedCover),
            OutlinedButton(
              onPressed: _working ? null : _pickArtwork,
              child: Text(copy.sessionUiChooseCover),
            ),
            if (_artwork != null)
              TextButton(
                onPressed: _working
                    ? null
                    : () => setState(() {
                        _artwork = null;
                        _status = (copy) => copy.sessionUiWillGenerateCover;
                      }),
                child: Text(copy.sessionUiUseGeneratedCover),
              ),
            FilledButton(
              onPressed: _working ? null : _apply,
              child: Text(copy.sessionUiApply),
            ),
            for (final item in _items)
              CheckboxListTile(
                value: _selected.contains(item.key),
                title: Text(item.title),
                subtitle: Text(copy.sessionUiInclude),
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
                title: Text(copy.sessionUiPreferCompact),
                subtitle: Text(
                  _canCompact
                      ? copy.sessionUiCompactHelp
                      : copy.sessionUiNeedFullAudio,
                ),
              ),
            OutlinedButton(
              onPressed: _working ? null : () => _export(false),
              child: Text(copy.sessionUiExportJson),
            ),
            OutlinedButton(
              onPressed: _working ? null : () => _export(true),
              child: Text(copy.sessionUiExportZip),
            ),
            if (widget.timeline != null) ...[
              OutlinedButton(
                onPressed: _working ? null : _exportAudio,
                child: Text(copy.sessionUiExportFlac),
              ),
              Text(copy.sessionUiFlacHelp),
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
                      ? copy.sessionUiAudioCancelling
                      : copy.sessionUiCancelAudio,
                ),
              ),
            if (widget.timeline == null)
              FilledButton(
                onPressed: _working ? null : _import,
                child: Text(copy.sessionUiOpenPack),
              ),
            if (_working)
              LinearProgressIndicator(
                value: _audioProgress,
                semanticsLabel: _audioJob == null
                    ? copy.sessionUiWorking
                    : copy.sessionUiRendering,
              ),
            if (_status != null)
              Semantics(liveRegion: true, child: Text(_status!(copy))),
          ],
        ),
      ),
    );
  }
}
