// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'l10n/app_localizations.dart';
import 'l10n/strings.dart';
import 'listening_help.dart';
import 'level_slider.dart';
import 'media.dart';
import 'official_focus_beds.dart';
import 'quick_play_ambience.dart';

enum QuickBackground {
  none,
  pink,
  brown,
  white,
  rain,
  ocean,
  sweepingPink,
  rainFieldV1,
  oceanFieldV1,
  seaFieldV1,
  customFile;

  String label(AppLocalizations copy) => switch (this) {
    QuickBackground.none => copy.quickNoBackground,
    QuickBackground.pink => copy.quickPinkNoise,
    QuickBackground.brown => copy.quickBrownNoise,
    QuickBackground.white => copy.quickWhiteNoise,
    QuickBackground.rain => copy.quickRain,
    QuickBackground.ocean => copy.quickOcean,
    QuickBackground.sweepingPink => copy.quickSweepingPinkNoise,
    QuickBackground.rainFieldV1 => copy.quickRainField,
    QuickBackground.oceanFieldV1 => copy.quickOceanField,
    QuickBackground.seaFieldV1 => copy.quickSeaField,
    QuickBackground.customFile => copy.quickCustomBackground,
  };

  /// System media-session and lock-screen metadata must never expose a
  /// custom background's user-selected title or filename. Only the
  /// localized generic background label crosses the platform boundary.
  String systemSubtitle(String title, AppLocalizations copy) =>
      this == QuickBackground.none ? title : '$title · ${label(copy)}';

  /// The focused and mini-player are app-local, where the selected title
  /// is useful and intentionally shown to the listener.
  String appendTo(String title, AppLocalizations copy, {String? customTitle}) =>
      this == QuickBackground.customFile && customTitle != null
          ? '$title · $customTitle'
          : systemSubtitle(title, copy);

  NoiseColor? get noise => switch (this) {
    QuickBackground.pink => NoiseColor.pink,
    QuickBackground.brown => NoiseColor.brown,
    QuickBackground.white => NoiseColor.white,
    QuickBackground.sweepingPink => NoiseColor.sweepingPink,
    _ => null,
  };

  String? get asset => switch (this) {
    QuickBackground.rain => rainAmbienceAsset,
    QuickBackground.ocean => oceanAmbienceAsset,
    QuickBackground.rainFieldV1 => rainFieldV1Asset,
    QuickBackground.oceanFieldV1 => oceanFieldV1Asset,
    QuickBackground.seaFieldV1 => seaFieldV1Asset,
    _ => null,
  };
}

const _quickPlayMaxEndDelay = Duration(hours: 24);

bool validQuickPlayEnd(DateTime now, DateTime end) =>
    end.isAfter(now) && end.difference(now) <= _quickPlayMaxEndDelay;

/// Resolve a selected clock minute to an exact instant. During fall-back a
/// minute can occur twice; take its earliest occurrence still in the future.
DateTime? nextQuickPlayEnd(DateTime now, int hour, int minute) {
  if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
  for (var day = 0; day <= 1; day++) {
    final wall = DateTime.utc(now.year, now.month, now.day + day, hour, minute);
    if (now.isUtc) {
      if (wall.isAfter(now)) return validQuickPlayEnd(now, wall) ? wall : null;
      continue;
    }
    final offsets = {
      wall.subtract(_quickPlayMaxEndDelay).toLocal().timeZoneOffset,
      wall.toLocal().timeZoneOffset,
      wall.add(_quickPlayMaxEndDelay).toLocal().timeZoneOffset,
    };
    final occurrences =
        offsets.map((offset) => wall.subtract(offset).toLocal()).where((local) {
          return local.year == wall.year &&
              local.month == wall.month &&
              local.day == wall.day &&
              local.hour == hour &&
              local.minute == minute;
        }).toList()..sort();
    if (occurrences.isEmpty &&
        (day == 1 || hour * 60 + minute > now.hour * 60 + now.minute)) {
      return null; // A skipped spring-forward minute must not silently move.
    }
    for (final end in occurrences) {
      if (end.isAfter(now)) return validQuickPlayEnd(now, end) ? end : null;
    }
  }
  return null;
}

int? quickPlayDurationSeconds(String hours, String minutes) {
  final h = int.tryParse(hours.trim());
  final m = int.tryParse(minutes.trim());
  if (h == null || m == null || h < 0 || h > 24 || m < 0 || m >= 60) {
    return null;
  }
  final seconds = h * 3600 + m * 60;
  return seconds > 0 && seconds <= 86400 ? seconds : null;
}

/// An ephemeral playback request, never written to the mix or session store.
/// Explicit favorite saves persist only a portable configuration, not leases.
class QuickPlayRequest {
  const QuickPlayRequest({
    required this.source,
    required this.loop,
    required this.background,
    required this.backgroundGain,
    this.primaryGain = 1,
    this.isFocusSource = false,
    required this.durationSeconds,
    required this.endAt,
    this.externalFile,
    this.focusBed,
    this.backgroundFile,
    this.backgroundExternalFile,
    this.loopBackground = true,
  });

  final LocalAudio source;
  final QuickPlayFileLease? externalFile;
  final LocalAudio? backgroundFile;
  final QuickPlayFileLease? backgroundExternalFile;
  final bool loopBackground;
  final OfficialFocusBed? focusBed;
  final bool loop;
  final QuickBackground background;
  final double backgroundGain;
  final double primaryGain;
  final bool isFocusSource;
  final int? durationSeconds;
  final DateTime? endAt;

  QuickPlayRequest withLevels(double primary, double backgroundLevel) =>
      QuickPlayRequest(
        source: source, externalFile: externalFile, focusBed: focusBed,
        loop: loop, background: background, backgroundFile: backgroundFile,
        backgroundExternalFile: backgroundExternalFile,
        loopBackground: loopBackground, backgroundGain: backgroundLevel,
        primaryGain: primary, isFocusSource: isFocusSource,
        durationSeconds: durationSeconds, endAt: endAt,
      );

  bool get hasBackground => background != QuickBackground.none;
  LocalAudio? get customBackground => background == QuickBackground.customFile
      ? backgroundExternalFile?.audio ?? backgroundFile
      : null;
  bool get hasFileBackground => background.asset != null || customBackground != null;
  bool get repeatFileBackground => hasFileBackground &&
      (background != QuickBackground.customFile || loopBackground);

  // Quick Play source uses the existing lane 0; natural file uses lane 1
  // and generated noise lane 3. No-background playback stays at unity.
  List<double> get nativeGains => [
    hasBackground ? primaryGain : 1,
    hasFileBackground ? backgroundGain : 0,
    0,
    background.noise == null ? 0 : backgroundGain,
  ];

  double get audioTimeLimit {
    final limit = durationSeconds?.toDouble();
    if (loop) return limit ?? 0;
    return limit != null && limit < source.seconds ? limit : source.seconds;
  }

  double get audioFadeSeconds {
    final limit = audioTimeLimit;
    if (limit == 0) return endAt == null ? 0 : 3;
    return limit < 3 ? limit : 3;
  }
}

/// Ask for the favorite name and explicitly disclose copying any temporary
/// picker files. Neither accepting nor dismissing this dialog plays audio.
Future<String?> askQuickPlayFavoriteName(
  BuildContext context,
  QuickPlayRequest selection, {
  String? initialName,
}) async {
  final copy = ocfStrings(context);
  final title = selection.focusBed?.displaySelectionTitle(copy, selection.source.title) ??
      selection.source.title;
  var name = initialName ??
      (title.length > 120 ? title.substring(0, 120) : title);
  final needsCopy = selection.externalFile != null ||
      selection.backgroundExternalFile != null;
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(copy.quickSaveFavorite),
      content: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            initialValue: name,
            onChanged: (value) => name = value,
            maxLength: 120,
            decoration: InputDecoration(labelText: copy.quickFavoriteName),
          ),
          if (needsCopy) Text(copy.quickFavoriteCopyFiles),
        ],
      )),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(MaterialLocalizations.of(dialogContext).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: () {
            final text = name.trim();
            if (text.isNotEmpty) Navigator.of(dialogContext).pop(text);
          },
          child: Text(copy.quickSaveFavorite),
        ),
      ],
    ),
  );
}

class QuickPlayPage extends StatefulWidget {
  const QuickPlayPage({
    super.key,
    required this.media,
    required this.focusPicker,
    this.pickExternalAudio,
    this.now = DateTime.now,
    this.pickTime,
    this.downloadStatus,
    this.initialSelection,
    this.initialFavoriteName,
    this.saveFavorite,
  });

  final List<LocalAudio> media;
  final Widget Function(
    void Function(LocalAudio, {OfficialFocusBed? bed}) choose,
  ) focusPicker;
  final Future<QuickPlayFileLease?> Function()? pickExternalAudio;
  final DateTime Function() now;
  final Future<TimeOfDay?> Function(BuildContext, TimeOfDay)? pickTime;
  final Widget? downloadStatus;
  final QuickPlayRequest? initialSelection;
  final String? initialFavoriteName;
  final Future<void> Function(String name, QuickPlayRequest request)? saveFavorite;

  @override
  State<QuickPlayPage> createState() => _QuickPlayPageState();
}

enum _QuickSource { focus, file }

enum _QuickEnd { duration, wall, manual }

class _QuickPlayPageState extends State<QuickPlayPage> {
  final _hours = TextEditingController(text: '1');
  final _minutes = TextEditingController(text: '0');
  List<LocalAudio> get _media => widget.media;
  var _sourceKind = _QuickSource.focus;
  var _end = _QuickEnd.duration;
  var _background = QuickBackground.none;
  var _backgroundGain = .25;
  var _primaryGain = 1.0;
  var _loop = true;
  var _loopBackground = true;
  var _importing = false;
  var _savingFavorite = false;
  LocalAudio? _focus;
  OfficialFocusBed? _focusBed;
  LocalAudio? _file;
  QuickPlayFileLease? _externalFile;
  LocalAudio? _backgroundFile;
  QuickPlayFileLease? _backgroundExternalFile;
  DateTime? _endAt;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialSelection;
    if (initial == null) return;
    _sourceKind = initial.isFocusSource ? _QuickSource.focus : _QuickSource.file;
    if (initial.isFocusSource) {
      _focus = initial.source;
      _focusBed = initial.focusBed;
    } else {
      _file = initial.source;
    }
    _loop = initial.loop;
    _background = initial.background;
    _backgroundFile = initial.backgroundFile;
    _backgroundGain = initial.backgroundGain;
    _primaryGain = initial.primaryGain;
    _loopBackground = initial.loopBackground;
    _endAt = initial.endAt;
    if (_endAt != null) {
      _end = _QuickEnd.wall;
    } else if (initial.durationSeconds case final seconds?) {
      _hours.text = (seconds ~/ 3600).toString();
      _minutes.text = (seconds % 3600 ~/ 60).toString();
    } else {
      _end = _QuickEnd.manual;
    }
  }

  LocalAudio? get _source => _sourceKind == _QuickSource.focus
      ? _focus
      : _externalFile?.audio ?? _file;

  LocalAudio? get _customBackground => _backgroundExternalFile?.audio ?? _backgroundFile;

  void _clearExternal({QuickPlayFileLease? replacing}) {
    final file = _externalFile;
    _externalFile = null;
    if (file != null && !identical(file, _backgroundExternalFile) &&
        !identical(file, replacing)) unawaited(file.close());
  }

  void _clearBackground({QuickPlayFileLease? replacing}) {
    final file = _backgroundExternalFile;
    _backgroundExternalFile = null;
    _backgroundFile = null;
    if (file != null && !identical(file, _externalFile) &&
        !identical(file, replacing)) unawaited(file.close());
  }

  @override
  void dispose() {
    _clearExternal();
    _clearBackground();
    _hours.dispose();
    _minutes.dispose();
    super.dispose();
  }

  Future<void> _selectFile({bool background = false}) async {
    final copy = ocfStrings(context);
    setState(() {
      _importing = true;
      _error = null;
    });
    try {
      final item = await widget.pickExternalAudio?.call();
      if (item == null) return;
      if (!mounted) {
        await item.close();
        return;
      }
      setState(() {
        if (background) {
          _clearBackground(replacing: item);
          _backgroundExternalFile = item;
        } else {
          _clearExternal(replacing: item);
          _externalFile = item;
          _file = null;
        }
      });
    } catch (_) {
      if (mounted) setState(() => _error = background
          ? copy.quickBackgroundOpenFailed : copy.quickImportFailed);
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _selectTime() async {
    final copy = ocfStrings(context);
    final initial = TimeOfDay.fromDateTime(
      _endAt ?? widget.now().add(const Duration(hours: 1)),
    );
    final answer =
        await (widget.pickTime?.call(context, initial) ??
            showTimePicker(context: context, initialTime: initial));
    if (answer == null || !mounted) return;
    final end = nextQuickPlayEnd(widget.now(), answer.hour, answer.minute);
    setState(() {
      _endAt = end;
      _error = end == null ? copy.quickInvalidEnd : null;
    });
  }

  QuickPlayRequest? _validatedSelection() {
    final copy = ocfStrings(context);
    final source = _source;
    final duration = _end == _QuickEnd.duration
        ? quickPlayDurationSeconds(_hours.text, _minutes.text)
        : null;
    final endAt = _end == _QuickEnd.wall ? _endAt : null;
    final now = widget.now();
    if (source == null) {
      setState(() => _error = copy.quickChooseSource);
      return null;
    }
    if (_background == QuickBackground.customFile && _customBackground == null) {
      setState(() => _error = copy.quickChooseBackground);
      return null;
    }
    if (_end == _QuickEnd.duration && duration == null) {
      setState(() => _error = copy.quickInvalidDuration);
      return null;
    }
    if (_end == _QuickEnd.wall &&
        (endAt == null || !validQuickPlayEnd(now, endAt))) {
      setState(() => _error = copy.quickInvalidEnd);
      return null;
    }
    final external = _sourceKind == _QuickSource.file ? _externalFile : null;
    final custom = _background == QuickBackground.customFile;
    final externalBackground = custom ? _backgroundExternalFile : null;
    return QuickPlayRequest(
      source: source,
      externalFile: external,
      focusBed: _sourceKind == _QuickSource.focus ? _focusBed : null,
      loop: _loop,
      background: _background,
      backgroundFile: custom ? _backgroundFile : null,
      backgroundExternalFile: externalBackground,
      loopBackground: _loopBackground,
      backgroundGain: _backgroundGain,
      primaryGain: _background == QuickBackground.none ? 1 : _primaryGain,
      isFocusSource: _sourceKind == _QuickSource.focus,
      durationSeconds: duration,
      endAt: endAt,
    );
  }

  void _submit() {
    final selection = _validatedSelection();
    if (selection == null) return;
    // Both independent transient leases transfer to the parent route, which
    // starts playback or closes them if the request cannot start.
    _externalFile = null;
    _backgroundExternalFile = null;
    Navigator.of(context).pop(selection);
  }

  Future<void> _saveFavorite() async {
    final selection = _validatedSelection();
    if (selection == null || widget.saveFavorite == null) return;
    final copy = ocfStrings(context);
    final chosen = await askQuickPlayFavoriteName(
      context, selection, initialName: widget.initialFavoriteName,
    );
    if (chosen == null || !mounted) return;
    setState(() {
      _importing = true;
      _savingFavorite = true;
      _error = null;
    });
    try {
      await widget.saveFavorite!(chosen, selection);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(copy.quickFavoriteSaved)),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _error = copy.prFavoriteFailed);
    } finally {
      if (mounted) setState(() {
        _importing = false;
        _savingFavorite = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    final source = _source;
    final chosen = _endAt;
    final format = MaterialLocalizations.of(context);
    final deadlineLabel = chosen == null
        ? copy.quickPickTime
        : '${format.formatMediumDate(chosen)} · ${format.formatTimeOfDay(TimeOfDay.fromDateTime(chosen), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context))}';
    Widget minutesField(TextEditingController controller, String label) =>
        SizedBox(
          width: 120,
          child: TextField(
            controller: controller,
            decoration: InputDecoration(labelText: label),
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(2),
            ],
          ),
        );
    final page = Scaffold(
      appBar: AppBar(
        title: Text(copy.quickPlay),
        actions: const [AppHelpButton(AppHelpTopic.quickPlay)],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Text(copy.quickPlayHelp),
          if (widget.downloadStatus case final status?) status,
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(copy.quickFocus),
                selected: _sourceKind == _QuickSource.focus,
                onSelected: _importing
                    ? null
                    : (_) => setState(() {
                        _clearExternal();
                        _sourceKind = _QuickSource.focus;
                        _error = null;
                      }),
              ),
              ChoiceChip(
                label: Text(copy.quickAudioFile),
                selected: _sourceKind == _QuickSource.file,
                onSelected: _importing ||
                        (_media.isEmpty && widget.pickExternalAudio == null)
                    ? null
                    : (_) => setState(() {
                        _sourceKind = _QuickSource.file;
                        _error = null;
                      }),
              ),
            ],
          ),
          if (_sourceKind == _QuickSource.focus)
            widget.focusPicker(
              (value, {bed}) => setState(() {
                _focus = value;
                _focusBed = bed;
                _error = null;
              }),
            )
          else ...[
            if (_media.isNotEmpty)
              DropdownButtonFormField<String>(
                key: ValueKey(_file?.key),
                isExpanded: true,
                initialValue: _file?.key,
                decoration: InputDecoration(labelText: copy.quickLibrary),
                items: [
                  for (final item in _media)
                    DropdownMenuItem(
                      value: item.key,
                      child: Text(item.title, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: _importing
                    ? null
                    : (id) => setState(() {
                        _clearExternal();
                        _file = _media
                            .where((item) => item.key == id)
                            .firstOrNull;
                        _error = null;
                      }),
              ),
            if (_externalFile case final external?)
              Text(external.audio.title, overflow: TextOverflow.ellipsis),
            if (widget.pickExternalAudio != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  onPressed: _importing ? null : _selectFile,
                  icon: const Icon(Icons.folder_open_outlined),
                  label: Text(copy.quickImport),
                ),
              ),
          ],
          if (source != null && _sourceKind == _QuickSource.focus)
            Text(_focusBed?.displaySelectionTitle(copy, source.title) ?? source.title),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(copy.quickLoop),
            value: _loop,
            onChanged: (value) => setState(() {
              _loop = value;
              if (!value && _end == _QuickEnd.manual) {
                _end = _QuickEnd.duration;
                _error = null;
              }
            }),
          ),
          DropdownButtonFormField<QuickBackground>(
            initialValue: _background,
            isExpanded: true,
            decoration: InputDecoration(labelText: copy.quickBackground),
            items: [
              for (final value in QuickBackground.values)
                if (value != QuickBackground.customFile ||
                    _media.isNotEmpty || widget.pickExternalAudio != null)
                  DropdownMenuItem(value: value, child: Text(value.label(copy))),
            ],
            onChanged: _importing ? null : (value) {
              if (value != null) setState(() {
                if (value != QuickBackground.customFile) _clearBackground();
                _background = value;
                _error = null;
              });
            },
          ),
          if (_background == QuickBackground.customFile) ...[
            const SizedBox(height: 8),
            if (_media.isNotEmpty)
              DropdownButtonFormField<String>(
                key: ValueKey(_backgroundFile?.key == null
                    ? 'quick-background-library'
                    : 'quick-background-library-${_backgroundFile!.key}'),
                isExpanded: true,
                initialValue: _backgroundFile?.key,
                decoration: InputDecoration(labelText: copy.quickBackgroundLibrary),
                items: [
                  for (final item in _media)
                    DropdownMenuItem(value: item.key,
                      child: Text(item.title, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: _importing ? null : (id) => setState(() {
                  _clearBackground();
                  _backgroundFile = _media.where((item) => item.key == id).firstOrNull;
                  _error = null;
                }),
              ),
            if (widget.pickExternalAudio != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  onPressed: _importing ? null : () => _selectFile(background: true),
                  icon: const Icon(Icons.folder_open_outlined),
                  label: Text(copy.quickOpenBackground),
                ),
              ),
            if (_customBackground case final audio?)
              Row(children: [
                Expanded(child: Text(audio.title, overflow: TextOverflow.ellipsis)),
                IconButton(
                  tooltip: copy.quickClearBackground,
                  onPressed: _importing ? null : () => setState(() {
                    _clearBackground();
                    _error = null;
                  }),
                  icon: const Icon(Icons.close),
                ),
              ]),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(copy.quickLoopBackground),
              subtitle: Text(copy.quickLoopBackgroundHelp),
              value: _loopBackground,
              onChanged: _importing ? null : (v) => setState(() => _loopBackground = v),
            ),
          ],
          if (_background != QuickBackground.none) ...[
            const SizedBox(height: 8),
            QuickPlayLevelControls(
              isFocusSource: _sourceKind == _QuickSource.focus,
              primaryGain: _primaryGain,
              backgroundGain: _backgroundGain,
              onPrimary: (value) => setState(() => _primaryGain = value),
              onBackground: (value) => setState(() => _backgroundGain = value),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(copy.quickDuration),
                selected: _end == _QuickEnd.duration,
                onSelected: (_) => setState(() {
                  _end = _QuickEnd.duration;
                  _error = null;
                }),
              ),
              ChoiceChip(
                label: Text(copy.quickEndAt),
                selected: _end == _QuickEnd.wall,
                onSelected: (_) => setState(() {
                  _end = _QuickEnd.wall;
                  _error = null;
                }),
              ),
              if (_loop)
                ChoiceChip(
                  label: Text(copy.quickUntilStopped),
                  selected: _end == _QuickEnd.manual,
                  onSelected: (_) => setState(() {
                    _end = _QuickEnd.manual;
                    _error = null;
                  }),
                ),
            ],
          ),
          if (_end == _QuickEnd.duration)
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                minutesField(_hours, copy.quickHours),
                minutesField(_minutes, copy.quickMinutes),
              ],
            )
          else if (_end == _QuickEnd.wall)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                onPressed: _selectTime,
                icon: const Icon(Icons.schedule),
                label: Text(deadlineLabel),
              ),
            ),
          if (_error case final error?) ...[
            const SizedBox(height: 12),
            Semantics(liveRegion: true, child: Text(error)),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_savingFavorite) ...[
                const LinearProgressIndicator(),
                Semantics(liveRegion: true, child: Text(copy.quickFavoriteSaving)),
              ],
              if (widget.saveFavorite != null)
                OutlinedButton.icon(
                  key: const ValueKey('quick-save-favorite'),
                  onPressed: _importing ? null : _saveFavorite,
                  icon: const Icon(Icons.favorite_border),
                  label: Text(copy.quickSaveFavorite),
                ),
              FilledButton.icon(
                onPressed: _importing ? null : _submit,
                icon: const Icon(Icons.play_arrow),
                label: Text(copy.quickStart),
              ),
            ],
          ),
        ),
      ),
    );
    return PopScope(
      canPop: !_savingFavorite,
      child: AbsorbPointer(absorbing: _savingFavorite, child: page),
    );
  }
}

/// Shared accessible source/background controls used by setup and the
/// focused Now Playing route, independent of the global master volume.
class QuickPlayLevelControls extends StatelessWidget {
  const QuickPlayLevelControls({
    super.key,
    required this.isFocusSource,
    required this.primaryGain,
    required this.backgroundGain,
    required this.onPrimary,
    required this.onBackground,
  });

  final bool isFocusSource;
  final double primaryGain, backgroundGain;
  final ValueChanged<double>? onPrimary, onBackground;

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    Widget level(
      String label,
      double value,
      ValueChanged<double>? changed,
      Key key,
    ) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Row(
            children: [
              Expanded(child: Text(label)),
              Text(levelDisplay(value)),
            ],
          ),
        ),
        LevelSlider(
          key: key,
          label: label,
          value: value,
          semanticPercent: copy.playerPercentSpoken,
          onChanged: changed,
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        level(
          isFocusSource ? copy.quickFocusBedVolume : copy.quickSourceVolume,
          primaryGain,
          onPrimary,
          const ValueKey('quick-primary-level'),
        ),
        level(
          copy.quickBackgroundVolume,
          backgroundGain,
          onBackground,
          const ValueKey('quick-background-level'),
        ),
      ],
    );
  }
}
