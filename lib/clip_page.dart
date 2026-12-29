// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:material_ui/material_ui.dart';
import 'tv_text_input.dart';

import 'clip_graph.dart';
import 'desktop_file_selector.dart';
import 'apple_portable_files.dart';
import 'engine.dart';
import 'export_filename.dart';
import 'export_location.dart';
import 'media.dart';
import 'library_action_issue.dart';
import 'l10n/app_localizations.dart';
import 'l10n/library_copy.dart';
import 'l10n/strings.dart';
import 'transport_platform.dart';
import 'timeline.dart' show timelineFramesForSeconds;
import 'listening_help.dart';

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

typedef ClipSource = ({
  String path,
  String title,
  double seconds,
  MediaRole role,
});

class ClipPage extends StatefulWidget {
  const ClipPage({
    super.key,
    required this.library,
    required this.source,
    required this.engine,
    this.trimCopy = false,
    this.appleFiles,
  });

  final ManagedLibrary library;
  final ClipSource source;
  final NativeEngine engine;
  final bool trimCopy;
  final ApplePortableFiles? appleFiles;

  @override
  State<ClipPage> createState() => _ClipPageState();
}

enum _ClipAction { library, export }

class _ClipPageState extends State<ClipPage> {
  ApplePortableFiles? get _appleFiles => widget.appleFiles ??
      (ApplePortableFiles.available ? ApplePortableFiles(widget.library.root) : null);

  final _from = TextEditingController(text: '0');
  late final _to = TextEditingController(
    text: widget.source.seconds.toStringAsFixed(6),
  );
  late final _name = TextEditingController(
    text:
        '${widget.source.title.replaceFirst(RegExp(r'\.(flac|wav|mp3|m4a|ogg)$', caseSensitive: false), '')} excerpt',
  );
  // ExpansionTile writes a bool to PageStorage. EditableText's Scrollable
  // must not restore that same key as a double, or the field fails to build.
  final _startScroll = ScrollController(keepScrollOffset: false);
  final _endScroll = ScrollController(keepScrollOffset: false);
  final _nameScroll = ScrollController(keepScrollOffset: false);
  late MediaRole _role =
      widget.source.role == MediaRole.narration ||
          widget.source.role == MediaRole.affirmation
      ? MediaRole.narration
      : MediaRole.signalBed;
  static const _columns = 176;
  static const _bands = 64;
  late double _high = widget.source.seconds;
  double _low = 0, _playhead = 0, _auditionStart = 0, _auditionEnd = 0;
  bool _busy = false, _starting = false, _auditioning = false;
  bool _spectrogram = false, _chartWorking = false, _chartFailed = false;
  Float32List? _chart;
  ClipViewport? _chartViewport;
  Timer? _chartDelay;
  int _chartRequest = 0;
  Timer? _ticker;
  String Function(AppLocalizations)? _status;

  bool get _locked => _busy || _starting;

  @override
  void initState() {
    super.initState();
    unawaited(_loadChart());
  }

  Future<void> _loadChart() async {
    if (_chartWorking || _chartDelay?.isActive == true || !mounted) return;
    _chartWorking = true;
    final request = _chartRequest;
    final path = widget.source.path;
    final low = _low, high = _high;
    final bands = _spectrogram ? _bands : 0;
    Float32List? result;
    try {
      result = await NativeEngine.clipViewInBackground(
        path,
        low,
        high,
        _columns,
        bands,
      );
    } catch (_) {
      // Editing and playback remain available for unsupported visual analysis.
    }
    _chartWorking = false;
    if (!mounted) return;
    if (request != _chartRequest) {
      unawaited(_loadChart());
      return;
    }
    setState(() {
      _chart = result;
      _chartViewport = result == null ? null : (low: low, high: high);
      _chartFailed = result == null;
    });
  }

  void _view(double span, double around, {bool? spectrum}) {
    final duration = widget.source.seconds;
    span = span.clamp(math.min(.25, duration), duration);
    final low = (around - span / 2).clamp(0.0, duration - span);
    _setViewport((low: low, high: low + span), spectrum: spectrum);
  }

  void _setViewport(
    ClipViewport view, {
    bool? spectrum,
    bool fromGesture = false,
  }) {
    if (_low == view.low && _high == view.high && spectrum == null) return;
    _chartDelay?.cancel();
    setState(() {
      if (spectrum != null && spectrum != _spectrogram) {
        _spectrogram = spectrum;
        _chart = null;
        _chartViewport = null;
      }
      _low = view.low;
      _high = view.high;
      _chartFailed = false;
      _chartRequest++;
    });
    // Repaint with correctly positioned existing samples while moving.
    // Decode the new range only when the motion settles.
    if (fromGesture) {
      _chartDelay = Timer(const Duration(milliseconds: 100), _refreshViewport);
    } else {
      _refreshViewport();
    }
  }

  void _refreshViewport() {
    _chartDelay?.cancel();
    if (_chartViewport == (low: _low, high: _high)) return;
    unawaited(_loadChart());
  }

  void _samplePlayhead() {
    if (!_auditioning || !mounted) return;
    final seconds = widget.engine.trackElapsed;
    final playing =
        widget.engine.state == PlaybackState.playing ||
        widget.engine.state == PlaybackState.paused;
    setState(() {
      if (seconds >= 0) {
        _playhead = seconds.clamp(_auditionStart, _auditionEnd);
      }
      if (!playing) {
        if (widget.engine.state == PlaybackState.expired)
          _playhead = _auditionEnd;
        _auditioning = false;
        _ticker?.cancel();
      }
    });
  }

  void _stopPreview() {
    if (!_auditioning) return;
    _samplePlayhead();
    _ticker?.cancel();
    widget.engine.stop();
    _auditioning = false;
  }

  Future<void> _audition(double from, double to) async {
    if (_locked) return;
    final offset = timelineFramesForSeconds(from);
    final frames = timelineFramesForSeconds(to) - offset;
    if (frames < 2) return;
    setState(() {
      _starting = true;
      _status = null;
    });
    try {
      _stopPreview();
      await preparePlayback(
        title: widget.source.title,
        subtitle: ocfStrings(context).sessionUiTrimPreview,
      );
      if (!mounted) return;
      widget.engine.playFileExcerpt(widget.source.path, from, to);
      _auditionStart = from;
      _auditionEnd = to;
      _playhead = from;
      _auditioning = true;
      _ticker = Timer.periodic(
        const Duration(milliseconds: 90),
        (_) => _samplePlayhead(),
      );
    } catch (_) {
      if (mounted) _status = (copy) => copy.clipCouldNotPlay;
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  bool get _playing =>
      _auditioning && widget.engine.state == PlaybackState.playing;

  void _movePlayhead(double at) {
    if (_locked) return;
    if (_playing) {
      unawaited(_audition(at, widget.source.seconds));
    } else {
      _stopPreview();
      setState(() => _playhead = at);
    }
  }

  void _togglePlayback() {
    if (_locked) return;
    if (_playing) {
      _samplePlayhead();
      _ticker?.cancel();
      widget.engine.stop();
      setState(() => _auditioning = false);
    } else {
      final end = widget.source.seconds;
      unawaited(_audition(_playhead >= end ? 0 : _playhead, end));
    }
  }

  RangeValues get _visibleSelection => RangeValues(
    _selection.start.clamp(_low, _high),
    _selection.end.clamp(_low, _high),
  );

  void _dragSelection(RangeValues range) {
    final before = _visibleSelection;
    if (range.start != before.start) _mark(range.start, start: true);
    if (range.end != before.end) _mark(range.end, start: false);
  }

  void _mark(double at, {required bool start}) {
    final selection = _selection;
    final limited = start
        ? math.min(at, selection.end)
        : math.max(at, selection.start);
    setState(() => (start ? _from : _to).text = _rangeTime(limited));
  }

  Future<void> _process(_ClipAction action) async {
    if (_locked) return;
    final start = clipTime(_from.text);
    final end = clipTime(_to.text);
    final title = _name.text.trim();
    final shortBy = end == null ? 1.0 : end - widget.source.seconds;
    if (start == null || end == null || end <= start || shortBy > .000001) {
      setState(() => _status = (copy) => copy.clipInvalidRange);
      return;
    }
    if (title.isEmpty || title.length > 120) {
      setState(() => _status = (copy) => copy.clipNameLimit);
      return;
    }
    setState(() {
      _busy = true;
      _status = (copy) => switch (action) {
        _ClipAction.library => copy.clipSaving,
        _ClipAction.export => copy.clipExporting,
      };
    });
    Directory? folder;
    try {
      _stopPreview();
      String? destination;
      final exporting = action == _ClipAction.export;
      final filename = exporting ? clipWavFilename(title) : 'excerpt.wav';
      if (exporting && !Platform.isAndroid && _appleFiles == null) {
        final initial = await ExportLocation(widget.library.root)
            .desktopInitial(createDefault: true);
        if (!mounted) return;
        final selection = await desktopFileSelector().getSaveLocation(
          acceptedTypeGroups: [
            XTypeGroup(
              label: ocfStrings(context).clipWav,
              extensions: const ['wav'],
            ),
          ],
          options: SaveDialogOptions(
            suggestedName: filename,
            initialDirectory: initial,
          ),
        );
        if (!mounted) return;
        if (selection == null) {
          setState(() => _status = (copy) => copy.clipCanceled);
          return;
        }
        destination = selection.path;
        if (!destination.toLowerCase().endsWith('.wav')) {
          destination += '.wav';
        }
        if (await FileSystemEntity.type(destination, followLinks: false) !=
            FileSystemEntityType.notFound) {
          throw const FormatException(
            'A file already has that name. Choose a new name.',
          );
        }
        folder = await File(destination).parent.createTemp('.ocf-excerpt-');
      } else {
        final work = exporting ? 'pack-exports' : 'clip-work';
        final parent = await Directory('${widget.library.root.path}/$work')
            .create(recursive: true);
        folder = await parent.createTemp('excerpt-');
      }
      final fromPath = widget.source.path;
      final toPath = '${folder.path}/$filename';
      await NativeEngine.extractClipInBackground(fromPath, toPath, start, end);
      if (!mounted) return;
      if (exporting) {
        final bool saved;
        if (_appleFiles != null) {
          saved = await _appleFiles!.save(File(toPath));
        } else if (Platform.isAndroid) {
          saved =
              await ManagedLibrary.channel.invokeMethod<bool>('saveSession', {
                'path': toPath,
              }) ==
              true;
        } else {
          // Uses the same no-replace publication primitive as timeline export.
          NativeFlacExport.publishFile(toPath, destination!);
          saved = true;
        }
        if (mounted) {
          setState(
            () =>
                _status = (copy) => saved ? copy.clipSaved : copy.clipCanceled,
          );
        }
      } else {
        final saved = await widget.library.importFile(
          File(toPath),
          '$title.wav',
          _role,
          origin: MediaOrigin.excerpt,
        );
        if (mounted) Navigator.pop(context, saved);
      }
    } on FormatException catch (e) {
      if (mounted)
        setState(
          () => _status = (copy) {
            if (copy.localeName == 'en') return e.message;
            if (e is LibraryActionException)
              return libraryActionMessage(copy, e);
            return e.message ==
                    'A file already has that name. Choose a new name.'
                ? copy.clipFileExists
                : copy.clipSaveFailed;
          },
        );
    } on PlatformException catch (e) {
      if (mounted)
        setState(
          () => _status = (copy) => copy.localeName == 'en'
              ? e.message ?? copy.clipSaveFailed
              : copy.clipSaveFailed,
        );
    } on StateError catch (e) {
      if (mounted)
        setState(
          () =>
              _status = (copy) =>
                  copy.localeName == 'en' ? e.message : copy.clipSaveFailed,
        );
    } catch (error) {
      assert(() {
        debugPrint('Excerpt worker failed: ${error.runtimeType}');
        return true;
      }());
      if (mounted) setState(() => _status = (copy) => copy.clipPrepareFailed);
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
    _chartDelay?.cancel();
    _ticker?.cancel();
    if (_auditioning) widget.engine.stop();
    _from.dispose();
    _to.dispose();
    _name.dispose();
    _startScroll.dispose();
    _endScroll.dispose();
    _nameScroll.dispose();
    super.dispose();
  }

  RangeValues get _selection {
    final duration = widget.source.seconds;
    final start = (clipTime(_from.text) ?? 0).clamp(0.0, duration);
    final end = (clipTime(_to.text) ?? duration).clamp(0.0, duration);
    return start <= end ? RangeValues(start, end) : RangeValues(end, start);
  }

  String _rangeTime(double seconds) => seconds
      .toStringAsFixed(6)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');

  Widget _workspace(BuildContext context, double height) {
    final copy = ocfStrings(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.source.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(copy.clipPosition(_playhead.toStringAsFixed(2))),
        const SizedBox(height: 8),
        Semantics(
          container: true,
          label: copy.clipPlot,
          hint: copy.clipPlotHelp,
          child: ClipGraph(
            key: const Key('trim-graph'),
            height: height,
            low: _low,
            high: _high,
            start: _selection.start,
            end: _selection.end,
            playhead: _playhead,
            columns: _columns,
            bands: _spectrogram ? _bands : 0,
            values: _chart,
            valueLow: _chartViewport?.low,
            valueHigh: _chartViewport?.high,
            duration: widget.source.seconds,
            onViewportChanged: _locked
                ? null
                : (view) => _setViewport(view, fromGesture: true),
            onViewportEnd: _refreshViewport,
            onPlay: _locked ? null : _movePlayhead,
            onStart: _locked ? null : (at) => _mark(at, start: true),
            onEnd: _locked ? null : (at) => _mark(at, start: false),
          ),
        ),
        Text(
          copy.clipViewRange(
            _rangeTime(_low),
            _rangeTime(_high),
            _chart == null
                ? (_chartFailed ? copy.clipUnavailable : copy.clipReading)
                : (_spectrogram
                      ? copy.clipSpectrumDetail
                      : copy.clipStereoWave),
          ),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        RangeSlider(
          min: _low,
          max: _high,
          values: _visibleSelection,
          labels: RangeLabels(
            _rangeTime(_selection.start),
            _rangeTime(_selection.end),
          ),
          semanticFormatterCallback: (seconds) =>
              copy.clipSeconds(_rangeTime(seconds)),
          onChanged: _locked ? null : _dragSelection,
        ),
        Text(
          copy.clipMarks(
            _rangeTime(_selection.start),
            _rangeTime(_selection.end),
          ),
        ),
      ],
    );
  }

  void _previewSelection() {
    final start = clipTime(_from.text), end = clipTime(_to.text);
    if (start == null ||
        end == null ||
        end <= start ||
        end > widget.source.seconds + .000001) {
      setState(() => _status = (copy) => copy.clipInvalidPreview);
      return;
    }
    unawaited(_audition(start, end.clamp(start, widget.source.seconds)));
  }

  List<Widget> _controls() {
    final copy = ocfStrings(context);
    return [
      Wrap(
        spacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          IconButton.filled(
            tooltip: _playing ? copy.clipPause : copy.clipFromPlayhead,
            onPressed: _locked ? null : _togglePlayback,
            icon: Icon(
              _playing ? Icons.pause : Icons.play_arrow,
              semanticLabel: _playing ? copy.clipPause : copy.clipFromPlayhead,
            ),
          ),
          OutlinedButton(
            onPressed: _locked ? null : _previewSelection,
            child: Text(copy.clipPreview),
          ),
          IconButton(
            tooltip: copy.clipZoomIn,
            onPressed: () => _view((_high - _low) / 2, _playhead),
            icon: Icon(Icons.zoom_in, semanticLabel: copy.clipZoomIn),
          ),
          IconButton(
            tooltip: copy.clipZoomOut,
            onPressed: () => _view((_high - _low) * 2, _playhead),
            icon: Icon(Icons.zoom_out, semanticLabel: copy.clipZoomOut),
          ),
          PopupMenuButton<String>(
            tooltip: copy.clipTools,
            icon: Icon(Icons.adaptive.more, semanticLabel: copy.clipTools),
            onSelected: (action) => switch (action) {
              'earlier' => _view(_high - _low, _low),
              'later' => _view(_high - _low, _high),
              'fit' => _view(widget.source.seconds, widget.source.seconds / 2),
              'view' => _view(
                _high - _low,
                (_high + _low) / 2,
                spectrum: !_spectrogram,
              ),
              'start' => _mark(_playhead, start: true),
              'end' => _mark(_playhead, start: false),
              _ => null,
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'earlier', child: Text(copy.clipEarlier)),
              PopupMenuItem(value: 'later', child: Text(copy.clipLater)),
              PopupMenuItem(value: 'fit', child: Text(copy.clipFit)),
              PopupMenuItem(
                value: 'view',
                child: Text(
                  _spectrogram ? copy.clipWaveform : copy.clipSpectrogram,
                ),
              ),
              PopupMenuItem(value: 'start', child: Text(copy.clipSetStart)),
              PopupMenuItem(value: 'end', child: Text(copy.clipSetEnd)),
            ],
          ),
        ],
      ),
      ExpansionTile(
        key: const PageStorageKey('trim-precise'),
        tilePadding: EdgeInsets.zero,
        title: Text(copy.clipPrecise),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: Semantics(
              label: copy.clipHead,
              child: Slider(
                value: _playhead.clamp(0.0, widget.source.seconds),
                max: widget.source.seconds,
                label: copy.clipSeconds(_rangeTime(_playhead)),
                semanticFormatterCallback: (seconds) =>
                    copy.clipSeconds(_rangeTime(seconds)),
                onChanged: _locked || _playing ? null : _movePlayhead,
              ),
            ),
          ),
          for (final (label, controller, scroll) in [
            (copy.clipStart, _from, _startScroll),
            (copy.clipEnd, _to, _endScroll),
          ])
            televisionTextField(
              controller: controller,
              scrollController: scroll,
              autocorrect: false,
              enableSuggestions: false,
              onChanged: (_) => setState(() {}),
              enabled: !_locked,
              decoration: InputDecoration(labelText: label),
            ),
          Text(copy.clipTimeExample),
        ],
      ),
      ExpansionTile(
        key: const PageStorageKey('trim-output'),
        tilePadding: EdgeInsets.zero,
        title: Text(copy.clipDetails),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          televisionTextField(
            controller: _name,
            scrollController: _nameScroll,
            maxLength: 120,
            enabled: !_locked,
            decoration: InputDecoration(labelText: copy.clipExcerptName),
          ),
          DropdownButtonFormField<MediaRole>(
            isExpanded: true,
            initialValue: _role,
            decoration: InputDecoration(labelText: copy.clipRole),
            items: [
              DropdownMenuItem(
                value: MediaRole.signalBed,
                child: Text(copy.clipBed),
              ),
              DropdownMenuItem(
                value: MediaRole.narration,
                child: Text(copy.recSpokenClip),
              ),
            ],
            onChanged: _locked
                ? null
                : (v) {
                    if (v != null) setState(() => _role = v);
                  },
          ),
        ],
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          FilledButton(
            onPressed: _locked ? null : () => _process(_ClipAction.library),
            child: Text(
              widget.trimCopy ? copy.clipSaveTrim : copy.clipSaveLibrary,
            ),
          ),
          OutlinedButton.icon(
            onPressed: _locked ? null : () => _process(_ClipAction.export),
            icon: const Icon(Icons.download),
            label: Text(copy.clipExport),
          ),
        ],
      ),
      if (_busy) const LinearProgressIndicator(),
      if (_status case final status?)
        Semantics(liveRegion: true, child: Text(status(copy))),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    return PopScope(
      canPop: !_locked,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.trimCopy ? copy.clipTrim : copy.clipCreate),
          actions: [AppHelpButton(AppHelpTopic.trim, enabled: !_locked)],
        ),
        body: SafeArea(
          top: false,
          child: LayoutBuilder(
            builder: (context, size) {
              final wide =
                  size.maxWidth >= 620 &&
                  size.maxWidth > size.maxHeight &&
                  size.maxHeight >= 250;
              const padding = EdgeInsets.all(16);
              if (wide) {
                return Row(
                  key: const Key('trim-landscape'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 3,
                      child: ListView(
                        key: const PageStorageKey('trim-waveform-pane'),
                        padding: padding,
                        children: [
                          _workspace(
                            context,
                            (size.maxHeight - 140).clamp(128.0, 460.0),
                          ),
                        ],
                      ),
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(
                      flex: 2,
                      child: ListView(
                        key: const PageStorageKey('trim-controls-pane'),
                        padding: padding,
                        children: _controls(),
                      ),
                    ),
                  ],
                );
              }
              return ListView(
                key: const PageStorageKey('trim-portrait'),
                padding: padding,
                children: [
                  _workspace(
                    context,
                    (size.maxHeight * .40).clamp(164.0, 360.0),
                  ),
                  const SizedBox(height: 12),
                  ..._controls(),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
