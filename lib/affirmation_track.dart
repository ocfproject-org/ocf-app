// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'l10n/library_copy.dart';
import 'l10n/practice_surface_copy.dart';
import 'l10n/strings.dart';
import 'library_action_issue.dart';
import 'media.dart';
import 'navigation_path.dart';
import 'timeline.dart';

bool _canUseAsVoice(LocalAudio clip) => switch (clip.role) {
  MediaRole.affirmation ||
  MediaRole.narration ||
  MediaRole.completeRecording => true,
  MediaRole.signalBed || MediaRole.ambience => false,
};

SessionTimeline buildAffirmationTrack({
  required String title,
  required LocalAudio voice,
  LocalAudio? bed,
  double voiceGain = .85,
  double bedGain = .35,
}) {
  if (!_canUseAsVoice(voice)) {
    throw const FormatException('Choose an affirmation recording.');
  }
  if (bed != null &&
      bed.role != MediaRole.signalBed &&
      bed.role != MediaRole.ambience) {
    throw const FormatException('Choose a sound bed or ambience recording.');
  }
  final track = SessionTimeline(
    title: title,
    blocks: [
      SessionSegment(
        title: title,
        bedKey: bed?.key,
        loopBed: bed != null,
        bedGain: bedGain,
        voices: [SegmentVoice(voice.key, 0, voiceGain)],
      ),
    ],
  );
  track.resolveDurations({voice.key: voice, if (bed != null) bed.key: bed});
  return track;
}

/// Report a saved track accurately even when pinning it separately failed.
class AffirmationTrackPinFailure implements Exception {
  const AffirmationTrackPinFailure();
}

enum _ScriptSource { none, morning, custom }

class AffirmationTrackPage extends StatefulWidget {
  const AffirmationTrackPage({
    super.key,
    required this.loadMedia,
    required this.recordVoice,
    required this.loadMorningScript,
    this.initialScript,
    this.useMorningByDefault = false,
    this.importVoice,
    required this.importBed,
    required this.preview,
    required this.save,
  });

  final Future<List<LocalAudio>> Function() loadMedia;
  final Future<LocalAudio?> Function(String? script) recordVoice;
  final Future<String?> Function() loadMorningScript;
  final String? initialScript;
  final bool useMorningByDefault;
  final Future<LocalAudio?> Function()? importVoice;
  final Future<LocalAudio?> Function() importBed;
  final Future<void> Function(SessionTimeline timeline) preview;
  final Future<void> Function(SessionTimeline timeline, bool pin) save;

  @override
  State<AffirmationTrackPage> createState() => _AffirmationTrackPageState();
}

class _AffirmationTrackPageState extends State<AffirmationTrackPage> {
  final _title = TextEditingController();
  bool _titleInitialized = false;
  late final _script = TextEditingController(text: widget.initialScript);
  late _ScriptSource _scriptSource = widget.initialScript != null
      ? _ScriptSource.custom
      : widget.useMorningByDefault
      ? _ScriptSource.morning
      : _ScriptSource.none;
  List<LocalAudio> _media = [];
  String? _voice;
  String? _bed;
  bool _busy = false;
  late bool _pin = widget.useMorningByDefault;
  double _voiceGain = .85, _bedGain = .35;
  String? _status;

  @override
  void initState() {
    super.initState();
    _perform(_reload);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_titleInitialized) {
      _titleInitialized = true;
      _title.text = ocfStrings(context).prPersonal;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _script.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final media = await widget.loadMedia();
    if (!mounted) return;
    setState(() {
      _media = media;
      if (!media.any((row) => row.key == _voice && _canUseAsVoice(row))) {
        _voice = null;
      }
      if (!media.any((row) => row.key == _bed && _isBed(row))) _bed = null;
    });
  }

  bool _isBed(LocalAudio x) =>
      x.role == MediaRole.signalBed || x.role == MediaRole.ambience;

  Future<void> _perform(Future<void> Function() work) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      await work();
    } on AffirmationTrackPinFailure {
      if (mounted) {
        setState(() =>
            _status = PracticeSurfaceCopy(ocfStrings(context)).trackSavedNotPinned);
      }
    } on LibraryActionException catch (e) {
      if (mounted) {
        final copy = ocfStrings(context);
        setState(() => _status = PracticeSurfaceCopy(copy).hasLocalizedCopy
            ? libraryActionMessage(copy, e)
            : e.message);
      }
    } on FormatException catch (e) {
      if (mounted) {
        setState(() =>
            _status = PracticeSurfaceCopy(ocfStrings(context)).trackError(e.message));
      }
    } catch (_) {
      if (mounted) setState(() => _status = ocfStrings(context).atFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  SessionTimeline _track() {
    final voice = _media.where((row) => row.key == _voice).firstOrNull;
    final bed = _media.where((row) => row.key == _bed).firstOrNull;
    if (voice == null || (_bed != null && bed == null)) {
      throw FormatException(ocfStrings(context).atChooseVoiceAndBed);
    }
    return buildAffirmationTrack(
      title: _title.text,
      voice: voice,
      bed: bed,
      voiceGain: _voiceGain,
      bedGain: _bedGain,
    );
  }

  Widget _level(String label, double gain, ValueChanged<double> change) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$label: ${(gain * 100).round()}%'),
          Slider(
            value: gain,
            divisions: 20,
            onChanged: _busy ? null : (value) => setState(() => change(value)),
            semanticFormatterCallback: (value) =>
                '$label ${(value * 100).round()}%',
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    final voices = _media.where(_canUseAsVoice);
    final beds = _media.where(_isBed);
    return Scaffold(
      appBar: AppBar(
        title: Text(ocfStrings(context).atHeading),
        leading: NamedPageBack(ocfStrings(context).prBack),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            NavigationPath([
              copy.tabPlay,
              copy.affirmations,
              ocfStrings(context).atBreadcrumb,
            ]),
            Text(ocfStrings(context).atDescription),
            const SizedBox(height: 12),
            TextField(
              controller: _title,
              enabled: !_busy,
              maxLength: 120,
              decoration: InputDecoration(
                labelText: ocfStrings(context).atTrackName,
              ),
            ),
            Text(copy.atReuseVoice),
            DropdownButtonFormField<String>(
              key: ValueKey(('voice', _voice)),
              initialValue: _voice,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: ocfStrings(context).atVoiceClip,
              ),
              items: [
                for (final voice in voices)
                  DropdownMenuItem(
                    value: voice.key,
                    child: Text(voice.title, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _voice = value),
            ),
            if (widget.importVoice case final importVoice?)
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => _perform(() async {
                        final clip = await importVoice();
                        if (clip == null || !mounted) return;
                        await _reload();
                        if (mounted &&
                            _media.any(
                              (row) =>
                                  row.key == clip.key && _canUseAsVoice(row),
                            )) {
                          setState(() => _voice = clip.key);
                        }
                      }),
                icon: const Icon(Icons.audio_file_outlined),
                label: Text(copy.atImportVoice),
              ),
            DropdownButtonFormField<_ScriptSource>(
              initialValue: _scriptSource,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: copy.affirmationRecorderScript,
              ),
              items: [
                DropdownMenuItem(
                  value: _ScriptSource.none,
                  child: Text(copy.affirmationRecorderNoScript),
                ),
                DropdownMenuItem(
                  value: _ScriptSource.morning,
                  child: Text(copy.affirmationRecorderMorning),
                ),
                DropdownMenuItem(
                  value: _ScriptSource.custom,
                  child: Text(copy.affirmationRecorderCustom),
                ),
              ],
              onChanged: _busy
                  ? null
                  : (value) {
                      if (value != null) setState(() => _scriptSource = value);
                    },
            ),
            if (_scriptSource == _ScriptSource.custom)
              TextField(
                controller: _script,
                enabled: !_busy,
                minLines: 3,
                maxLines: 7,
                decoration: InputDecoration(
                  labelText: copy.affirmationRecorderEnterScript,
                ),
              ),
            FilledButton.icon(
              onPressed: _busy
                  ? null
                  : () => _perform(() async {
                      final script = switch (_scriptSource) {
                        _ScriptSource.none => null,
                        _ScriptSource.morning =>
                          await widget.loadMorningScript(),
                        _ScriptSource.custom => _script.text,
                      };
                      if (!mounted) return;
                      if (_scriptSource == _ScriptSource.morning &&
                          (script == null || script.trim().isEmpty)) {
                        throw FormatException(
                          copy.affirmationRecorderEmptyMorning,
                        );
                      }
                      final clip = await widget.recordVoice(
                        script == null || script.trim().isEmpty ? null : script,
                      );
                      if (clip == null || !mounted) return;
                      await _reload();
                      if (mounted &&
                          _media.any(
                            (x) => x.key == clip.key && _canUseAsVoice(x),
                          )) {
                        setState(() => _voice = clip.key);
                      }
                    }),
              icon: const Icon(Icons.mic_none),
              label: Text(ocfStrings(context).atRecordVoice),
            ),
            if (_voice != null)
              _level(
                ocfStrings(context).atVoiceLevel,
                _voiceGain,
                (v) => _voiceGain = v,
              ),
            DropdownButtonFormField<String>(
              key: ValueKey(('bed', _bed)),
              initialValue: _bed ?? '',
              isExpanded: true,
              decoration: InputDecoration(
                labelText: ocfStrings(context).atBackground,
              ),
              items: [
                DropdownMenuItem(
                  value: '',
                  child: Text(ocfStrings(context).atNoBackground),
                ),
                for (final bed in beds)
                  DropdownMenuItem(
                    value: bed.key,
                    child: Text(bed.title, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: _busy
                  ? null
                  : (value) =>
                        setState(() => _bed = value == '' ? null : value),
            ),
            OutlinedButton.icon(
              onPressed: _busy
                  ? null
                  : () => _perform(() async {
                      final clip = await widget.importBed();
                      if (clip == null || !mounted) return;
                      await _reload();
                      if (mounted &&
                          _media.any((x) => x.key == clip.key && _isBed(x)))
                        setState(() => _bed = clip.key);
                    }),
              icon: const Icon(Icons.audio_file_outlined),
              label: Text(ocfStrings(context).atImport),
            ),
            if (_bed != null) ...[
              _level(
                ocfStrings(context).atBackgroundLevel,
                _bedGain,
                (v) => _bedGain = v,
              ),
              Text(ocfStrings(context).atLoop),
            ],
            CheckboxListTile(
              title: Text(ocfStrings(context).atPin),
              value: _pin,
              contentPadding: EdgeInsets.zero,
              onChanged: _busy
                  ? null
                  : (v) => setState(() => _pin = v ?? false),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _busy || _voice == null
                      ? null
                      : () => _perform(() => widget.preview(_track())),
                  icon: const Icon(Icons.play_arrow),
                  label: Text(ocfStrings(context).atPreview),
                ),
                FilledButton(
                  onPressed: _busy || _voice == null
                      ? null
                      : () => _perform(() async {
                          await widget.save(_track(), _pin);
                          if (mounted)
                            setState(
                              () => _status = _pin
                                  ? ocfStrings(context).atPinned
                                  : ocfStrings(context).atSaved,
                            );
                        }),
                  child: Text(ocfStrings(context).atSave),
                ),
              ],
            ),
            if (_busy)
              LinearProgressIndicator(
                semanticsLabel: ocfStrings(context).atWorking,
              ),
            if (_status case final message?)
              Semantics(liveRegion: true, child: Text(message)),
          ],
        ),
      ),
    );
  }
}
