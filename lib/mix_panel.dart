// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'level_slider.dart';
import 'l10n/strings.dart';
import 'l10n/mix_website_backup_copy.dart';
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
    this.editingNamedMix = false,
  });
  final List<LocalAudio> media;
  final MixDraft draft;
  final bool active;
  final void Function(int, double)? onLiveGain;
  final Future<void> Function()? onSave;
  final bool editingNamedMix;

  @override
  State<MixPanel> createState() => _MixPanelState();
}

class _MixPanelState extends State<MixPanel> {
  MixWebsiteBackupCopy get _copy => MixWebsiteBackupCopy(
    Localizations.localeOf(context).toLanguageTag(),
  );

  List<String> get titles => [
    ocfStrings(context).libraryRoleAmbience,
    _copy.mixer('Recorded bed or complete recording'),
    _copy.mixer('Spoken clip'),
    _copy.mixer('Generated noise'),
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
          'Layer level: ${levelDisplay(draft.gains[i])}${draft.muted[i] ? ' (muted)' : ''}',
        ),
        Row(
          children: [
            Expanded(
              child: LevelSlider(
                label: '${titles[i]} level',
                value: draft.gains[i],
                onChanged:
                    draft.muted[i] || (widget.editingNamedMix && widget.active)
                    ? null
                    : (value) {
                        setState(() => draft.gains[i] = value);
                        widget.onLiveGain?.call(i, draft.gain(i));
                      },
              ),
            ),
            IconButton(
              tooltip: draft.muted[i]
                  ? 'Unmute ${titles[i]}'
                  : 'Mute ${titles[i]}',
              icon: Icon(draft.muted[i] ? Icons.volume_off : Icons.volume_up),
              onPressed: widget.editingNamedMix && widget.active
                  ? null
                  : () {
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
            DropdownMenuItem(value: '', child: Text(_copy.mixer('Off'))),
            if (missing)
              DropdownMenuItem(
                value: selected,
                child: Text(_copy.mixer('Missing source')),
              ),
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
            title: Text(i == 2 ? _copy.mixer('Repeat after gap') : _copy.mixer('Loop whole file')),
            onChanged: widget.active
                ? null
                : (value) => setState(() => draft.repeats[i] = value),
          ),
        ],
        if (present && i == 0 && draft.repeats[0])
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: draft.ambienceCrossfade > 0,
            title: Text(_copy.mixer('Crossfade ambience loop')),
            subtitle: Text(_copy.mixer('Blend up to 0.2 seconds at each wrap.')),
            onChanged: widget.active
                ? null
                : (value) =>
                      setState(() => draft.ambienceCrossfade = value ? .2 : 0),
          ),
        if (present && i == 2) ...[
          _number(
            _copy.mixer('First spoken clip after (seconds)'),
            draft.offset,
            (n) => draft.offset = n,
          ),
          if (draft.repeats[i])
            _number(
              _copy.mixer('Gap after the clip ends (seconds)'),
              draft.gap,
              (n) => draft.gap = n,
            ),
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
          helperText: _copy.mixer('0 to 86,400 seconds'),
        ),
        autovalidateMode: AutovalidateMode.onUserInteraction,
        validator: (s) {
          final n = double.tryParse(s ?? '');
          return n == null || !n.isFinite || n < 0 || n > 86400
              ? _copy.mixer('Enter valid seconds.')
              : null;
        },
        onChanged: (text) {
          final n = double.tryParse(text);
          if (widget.editingNamedMix &&
              (n == null || !n.isFinite || n < 0 || n > 86400))
            return;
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
        if (widget.editingNamedMix)
          Text(ocfStrings(context).savedMixLayerHelp)
        else ...[
          Text(
            _copy.mixer('Add files above and choose a source for each layer. Complete recordings are not split into stems.'),
          ),
          const SizedBox(height: 8),
          Text(
            widget.onLiveGain == null
                ? _copy.mixer('Layer levels apply to the next custom mix you play.')
                : _copy.mixer('Layer levels update the playing mix and your draft.'),
          ),
        ],
        const SizedBox(height: 12),
        for (var i = 0; i < 3; i++) _fileLane(i),
        DropdownButtonFormField<int>(
          isExpanded: true,
          initialValue: draft.noise?.index ?? -1,
          decoration: InputDecoration(labelText: _copy.mixer('Generated noise')),
          items: [
            DropdownMenuItem(value: -1, child: Text(_copy.mixer('Off'))),
            for (final color in NoiseColor.values)
              DropdownMenuItem(value: color.index, child: Text(_copy.mixer(color.name))),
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
        if (widget.onSave case final save?)
          OutlinedButton(
            onPressed: save,
            child: Text(_copy.mixer('Save mix on this device')),
          ),
      ],
    );
  }
}
