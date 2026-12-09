// SPDX-License-Identifier: Apache-2.0
import 'l10n/app_localizations.dart';
import 'l10n/app_localizations_en.dart';
import 'l10n/strings.dart';

import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'level_slider.dart';
import 'media.dart';
import 'mix.dart';

class MixPanel extends StatefulWidget {
  const MixPanel({
    super.key,
    required this.media,
    required this.draft,
    required this.active,
    this.onLiveGain,
    required this.onSave,
  });
  final List<LocalAudio> media;
  final MixDraft draft;
  final bool active;
  final void Function(int, double)? onLiveGain;
  final Future<void> Function() onSave;

  @override
  State<MixPanel> createState() => _MixPanelState();
}

class _MixPanelState extends State<MixPanel> {
  AppLocalizations _s = AppLocalizationsEn();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _s = ocfStrings(context);
  }

  List<String> get titles => [
    _s.mixerAmbience,
    _s.mixerBed,
    _s.trimEditorVoiceRole,
    _s.mixerNoise,
  ];

  List<LocalAudio> _eligible(int lane) => widget.media
      .where(
        (item) => switch (lane) {
          0 => item.role == MediaRole.ambience,
          1 =>
            item.role == MediaRole.signalBed ||
                item.role == MediaRole.completeRecording,
          _ =>
            item.role == MediaRole.narration ||
                item.role == MediaRole.affirmation,
        },
      )
      .toList();

  Widget _levels(int i) {
    final draft = widget.draft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          draft.muted[i]
              ? _s.mixerLevelMuted(levelDisplay(draft.gains[i]))
              : _s.mixerLevel(levelDisplay(draft.gains[i])),
        ),
        Row(
          children: [
            Expanded(
              child: LevelSlider(
                label: _s.mixerLevelLabel((titles[i]).toString()),
                value: draft.gains[i],
                onChanged: draft.muted[i]
                    ? null
                    : (value) {
                        setState(() => draft.gains[i] = value);
                        widget.onLiveGain?.call(i, draft.gain(i));
                      },
              ),
            ),
            IconButton(
              tooltip: draft.muted[i]
                  ? _s.mixerUnmute((titles[i]).toString())
                  : _s.mixerMute((titles[i]).toString()),
              icon: Icon(draft.muted[i] ? Icons.volume_off : Icons.volume_up),
              onPressed: () {
                setState(() => draft.muted[i] = !draft.muted[i]);
                widget.onLiveGain?.call(i, draft.gain(i));
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _fileLane(int i) {
    final draft = widget.draft;
    final eligible = _eligible(i);
    final selected = draft.files[i];
    final missing = selected != null && !eligible.any((f) => f.key == selected);
    final present = selected != null && !missing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          key: ValueKey((i, selected)),
          isExpanded: true,
          initialValue: selected ?? '',
          decoration: InputDecoration(labelText: titles[i]),
          items: [
            DropdownMenuItem(value: '', child: Text(_s.mixerOff)),
            if (missing)
              DropdownMenuItem(value: selected, child: Text(_s.mixerMissing)),
            for (final item in eligible)
              DropdownMenuItem(
                value: item.key,
                child: Text(item.title, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: widget.active
              ? null
              : (value) =>
                    setState(() => draft.files[i] = value == '' ? null : value),
        ),
        if (present) ...[
          _levels(i),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: draft.repeats[i],
            title: Text(i == 2 ? _s.mixerRepeatGap : _s.mixerLoop),
            onChanged: widget.active
                ? null
                : (value) => setState(() => draft.repeats[i] = value),
          ),
        ],
        if (present && i == 0 && draft.repeats[0])
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: draft.ambienceCrossfade > 0,
            title: Text(_s.mixerAmbienceFade),
            subtitle: Text(_s.mixerAmbienceFadeHelp),
            onChanged: widget.active
                ? null
                : (value) =>
                      setState(() => draft.ambienceCrossfade = value ? .2 : 0),
          ),
        if (present && i == 2) ...[
          _number(_s.mixerVoiceDelay, draft.offset, (n) => draft.offset = n),
          if (draft.repeats[i])
            _number(_s.mixerVoiceGap, draft.gap, (n) => draft.gap = n),
        ],
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _number(String label, double initial, ValueChanged<double> update) =>
      TextFormField(
        initialValue: initial.toString(),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        enabled: !widget.active,
        decoration: InputDecoration(
          labelText: label,
          helperText: _s.mixerSecondsRange,
        ),
        autovalidateMode: AutovalidateMode.onUserInteraction,
        validator: (s) {
          final n = double.tryParse(s ?? '');
          return n == null || !n.isFinite || n < 0 || n > 86400
              ? _s.mixerSecondsError
              : null;
        },
        onChanged: (text) {
          final n = double.tryParse(text);
          update(
            n != null && n.isFinite && n >= 0 && n <= 86400 ? n : double.nan,
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(_s.mixerFilesHelp),
        const SizedBox(height: 8),
        Text(
          widget.onLiveGain == null ? _s.mixerLevelsNext : _s.mixerLevelsNow,
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < 3; i++) _fileLane(i),
        DropdownButtonFormField<int>(
          isExpanded: true,
          initialValue: draft.noise?.index ?? -1,
          decoration: InputDecoration(labelText: _s.mixerNoise),
          items: [
            DropdownMenuItem(value: -1, child: Text(_s.mixerOff)),
            for (final color in NoiseColor.values)
              DropdownMenuItem(value: color.index, child: Text(color.name)),
          ],
          onChanged: widget.active
              ? null
              : (value) => setState(
                  () => draft.noise = value == null || value < 0
                      ? null
                      : NoiseColor.values[value],
                ),
        ),
        if (draft.noise != null) _levels(3),
        OutlinedButton(onPressed: widget.onSave, child: Text(_s.mixerSave)),
      ],
    );
  }
}
