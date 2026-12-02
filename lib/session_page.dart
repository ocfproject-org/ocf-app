// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:typed_data';

import 'desktop_file_selector.dart';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:material_ui/material_ui.dart';

import 'custom_presentation.dart';
import 'export_filename.dart';
import 'export_location.dart';
import 'media.dart';
import 'mix.dart';
import 'session_pack.dart';
import 'session_artwork.dart';
import 'timeline.dart';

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
        if (choice == null) return;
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
        if (selected == null) return;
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
        if (selected == null) return;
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
      if (accept != true || !mounted) return;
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
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sessions and portability')),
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
            if (widget.timeline == null)
              FilledButton(
                onPressed: _working ? null : _import,
                child: const Text('Open recipe JSON or session ZIP'),
              ),
            if (_working)
              const LinearProgressIndicator(
                semanticsLabel: 'Working on session file',
              ),
            if (_status != null)
              Semantics(liveRegion: true, child: Text(_status!)),
          ],
        ),
      ),
    );
  }
}
