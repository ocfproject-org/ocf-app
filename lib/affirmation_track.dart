// SPDX-License-Identifier: Apache-2.0
import 'l10n/app_localizations.dart';
import 'l10n/app_localizations_en.dart';
import 'l10n/strings.dart';

import 'package:material_ui/material_ui.dart';

import 'media.dart';
import 'navigation_path.dart';
import 'timeline.dart';

SessionTimeline buildAffirmationTrack({
  required String title,
  required LocalAudio voice,
  LocalAudio? bed,
  double voiceGain = .85,
  double bedGain = .35,
}) {
  if (voice.role != MediaRole.affirmation) {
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

class AffirmationTrackPage extends StatefulWidget {
  const AffirmationTrackPage({
    super.key,
    required this.loadMedia,
    required this.recordVoice,
    required this.importBed,
    required this.preview,
    required this.save,
  });

  final Future<List<LocalAudio>> Function() loadMedia;
  final Future<LocalAudio?> Function() recordVoice;
  final Future<LocalAudio?> Function() importBed;
  final Future<void> Function(SessionTimeline timeline) preview;
  final Future<void> Function(SessionTimeline timeline, bool pin) save;

  @override
  State<AffirmationTrackPage> createState() => _AffirmationTrackPageState();
}

class _AffirmationTrackPageState extends State<AffirmationTrackPage> {
  AppLocalizations _s = AppLocalizationsEn();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _s = ocfStrings(context);
  }

  final _title = TextEditingController(text: 'My affirmations');
  List<LocalAudio> _media = [];
  String? _voice;
  String? _bed;
  bool _busy = false;
  bool _pin = false;
  double _voiceGain = .85, _bedGain = .35;
  String? _status;

  @override
  void initState() {
    super.initState();
    _perform(_reload);
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final media = await widget.loadMedia();
    if (!mounted) return;
    setState(() {
      _media = media;
      if (!media.any(
        (row) => row.key == _voice && row.role == MediaRole.affirmation,
      )) {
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
    } on FormatException catch (e) {
      if (mounted) setState(() => _status = e.message);
    } catch (_) {
      if (mounted) setState(() => _status = _s.affirmationTrackFinishFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  SessionTimeline _track() {
    final voice = _media.where((row) => row.key == _voice).firstOrNull;
    final bed = _media.where((row) => row.key == _bed).firstOrNull;
    if (voice == null || (_bed != null && bed == null)) {
      throw const FormatException(
        'Choose a voice and an available sound bed, or leave the bed off.',
      );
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
    final voices = _media.where((row) => row.role == MediaRole.affirmation);
    final beds = _media.where(_isBed);
    return Scaffold(
      appBar: AppBar(
        title: Text(_s.affirmationTrackTitle),
        leading: NamedPageBack(_s.reminderBack),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            NavigationPath([
              'Play',
              'Affirmations',
              _s.affirmationTrackBreadcrumb,
            ]),
            Text(_s.affirmationTrackInstructions),
            const SizedBox(height: 12),
            TextField(
              controller: _title,
              enabled: !_busy,
              maxLength: 120,
              decoration: InputDecoration(
                labelText: _s.affirmationTrackTrackName,
              ),
            ),
            FilledButton.icon(
              onPressed: _busy
                  ? null
                  : () => _perform(() async {
                      final clip = await widget.recordVoice();
                      if (clip == null || !mounted) return;
                      await _reload();
                      if (mounted &&
                          _media.any(
                            (x) =>
                                x.key == clip.key &&
                                x.role == MediaRole.affirmation,
                          )) {
                        setState(() => _voice = clip.key);
                      }
                    }),
              icon: const Icon(Icons.mic_none),
              label: Text(_s.affirmationTrackRecordVoice),
            ),
            DropdownButtonFormField<String>(
              key: ValueKey(('voice', _voice)),
              initialValue: _voice,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: _s.affirmationTrackRecording,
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
            if (_voice != null)
              _level(
                _s.affirmationTrackVoiceLevel,
                _voiceGain,
                (v) => _voiceGain = v,
              ),
            DropdownButtonFormField<String>(
              key: ValueKey(('bed', _bed)),
              initialValue: _bed ?? '',
              isExpanded: true,
              decoration: InputDecoration(
                labelText: _s.affirmationTrackBackground,
              ),
              items: [
                DropdownMenuItem(
                  value: '',
                  child: Text(_s.affirmationTrackNoBackground),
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
              label: Text(_s.affirmationTrackImportBed),
            ),
            if (_bed != null) ...[
              _level(
                _s.affirmationTrackBackgroundLevel,
                _bedGain,
                (v) => _bedGain = v,
              ),
              Text(_s.affirmationTrackRepeatExplanation),
            ],
            CheckboxListTile(
              title: Text(_s.affirmationTrackPinWhenSaved),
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
                  label: Text(_s.affirmationTrackPreview),
                ),
                FilledButton(
                  onPressed: _busy || _voice == null
                      ? null
                      : () => _perform(() async {
                          await widget.save(_track(), _pin);
                          if (mounted)
                            setState(
                              () => _status = _pin
                                  ? _s.affirmationTrackSavedPinned
                                  : _s.affirmationTrackSavedLocal,
                            );
                        }),
                  child: Text(_s.affirmationTrackSave),
                ),
              ],
            ),
            if (_busy)
              LinearProgressIndicator(
                semanticsLabel: _s.affirmationTrackWorking,
              ),
            if (_status case final message?)
              Semantics(liveRegion: true, child: Text(message)),
          ],
        ),
      ),
    );
  }
}
