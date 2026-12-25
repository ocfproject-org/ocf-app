// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'level_slider.dart';
import 'l10n/app_localizations.dart';
import 'l10n/strings.dart';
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
  String _title(AppLocalizations copy, int lane) => switch (lane) {
    0 => copy.libraryRoleAmbience,
    1 => copy.mixUiRecorded,
    2 => copy.mixUiSpoken,
    _ => copy.mixUiGenerated,
  };

  String _noiseColor(AppLocalizations copy, NoiseColor color) =>
      switch (color) {
        NoiseColor.white => copy.mixUiWhite,
        NoiseColor.pink => copy.mixUiPink,
        NoiseColor.brown => copy.mixUiBrown,
        NoiseColor.rain => copy.quickRain,
        NoiseColor.ocean => copy.quickOcean,
        NoiseColor.sweepingPink => copy.quickSweepingPinkNoise,
        NoiseColor.rainFieldV1 => copy.quickRainField,
        NoiseColor.oceanFieldV1 => copy.quickOceanField,
        NoiseColor.seaFieldV1 => copy.quickSeaField,
      };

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
    final copy = ocfStrings(context);
    final draft = widget.draft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          draft.muted[i]
              ? copy.mixUiLevelMuted(
                  copy.mixUiPercent((draft.gains[i] * 100).round()),
                )
              : copy.mixUiLevel(
                  copy.mixUiPercent((draft.gains[i] * 100).round()),
                ),
        ),
        Row(
          children: [
            Expanded(
              child: LevelSlider(
                label: copy.mixUiLayerLevel(_title(copy, i)),
                semanticPercent: copy.mixUiPercentSpoken,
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
                  ? copy.mixUiUnmute(_title(copy, i))
                  : copy.mixUiMute(_title(copy, i)),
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
    final copy = ocfStrings(context);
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
          decoration: InputDecoration(labelText: _title(copy, i)),
          items: [
            DropdownMenuItem(value: '', child: Text(copy.mixUiOff)),
            if (missing)
              DropdownMenuItem(value: selected, child: Text(copy.mixUiMissing)),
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
            title: Text(i == 2 ? copy.mixUiRepeatGap : copy.mixUiLoopWhole),
            onChanged: widget.active
                ? null
                : (value) => setState(() => draft.repeats[i] = value),
          ),
        ],
        if (present && i == 0 && draft.repeats[0])
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: draft.ambienceCrossfade > 0,
            title: Text(copy.mixUiCrossfade),
            subtitle: Text(copy.mixUiCrossfadeHelp),
            onChanged: widget.active
                ? null
                : (value) =>
                      setState(() => draft.ambienceCrossfade = value ? .2 : 0),
          ),
        if (present && i == 2) ...[
          _number(copy.mixUiFirstClip, draft.offset, (n) => draft.offset = n),
          if (draft.repeats[i])
            _number(copy.mixUiGap, draft.gap, (n) => draft.gap = n),
        ],
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _number(String label, double initial, ValueChanged<double> update) {
    final copy = ocfStrings(context);
    return TextFormField(
      initialValue: initial.toString(),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      enabled: !widget.active,
      decoration: InputDecoration(
        labelText: label,
        helperText: copy.mixUiSecondsRange,
      ),
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: (s) {
        final n = double.tryParse(s ?? '');
        return n == null || !n.isFinite || n < 0 || n > 86400
            ? copy.mixUiInvalidSeconds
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
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    final draft = widget.draft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.editingNamedMix)
          Text(ocfStrings(context).savedMixLayerHelp)
        else ...[
          Text(copy.mixUiInstructions),
          const SizedBox(height: 8),
          Text(
            widget.onLiveGain == null ? copy.mixUiNextMix : copy.mixUiLiveMix,
          ),
        ],
        const SizedBox(height: 12),
        for (var i = 0; i < 3; i++) _fileLane(i),
        DropdownButtonFormField<int>(
          isExpanded: true,
          initialValue: draft.noise?.index ?? -1,
          decoration: InputDecoration(labelText: copy.mixUiGenerated),
          items: [
            DropdownMenuItem(value: -1, child: Text(copy.mixUiOff)),
            for (final color in NoiseColor.values)
              DropdownMenuItem(
                value: color.index,
                child: Text(_noiseColor(copy, color)),
              ),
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
          OutlinedButton(onPressed: save, child: Text(copy.mixUiSaveDevice)),
      ],
    );
  }
}
