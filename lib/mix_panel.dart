// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';
import 'tv_text_input.dart';

import 'engine.dart';
import 'audio_source_chooser.dart';
import 'managed_source_picker.dart';
import 'official_focus_beds.dart';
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
    this.library,
    this.focusDownloads,
    this.onMediaAdded,
  });
  final List<LocalAudio> media;
  final MixDraft draft;
  final bool active;
  final void Function(int, double)? onLiveGain;
  final Future<void> Function()? onSave;
  final bool editingNamedMix;
  final ManagedLibrary? library;
  final QuickPresetDownloads? focusDownloads;
  final ValueChanged<LocalAudio>? onMediaAdded;

  @override
  State<MixPanel> createState() => _MixPanelState();
}

class _MixPanelState extends State<MixPanel> {
  final _added = <String, LocalAudio>{};
  final _sourceKinds = <int, (String, AudioSourceKind)>{};

  @override
  void didUpdateWidget(covariant MixPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    for (final item in widget.media) {
      _added.remove(item.key);
    }
  }

  AudioSourceChoice<String> _accept(LocalAudio audio, AudioSourceKind kind) {
    _added[audio.key] = audio;
    widget.onMediaAdded?.call(audio);
    return managedSourceChoice(audio, kind);
  }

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

  List<LocalAudio> _eligible(int lane) => mixLaneChoices(
    {
      for (final item in widget.media) item.key: item,
      ..._added,
    }.values.toList(),
    lane,
  );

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
    final live = RealtimeFocusAudio.available[selected];
    final missing = selected != null && live == null && !eligible.any((f) => f.key == selected);
    final present = selected != null && !missing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AudioSourceChooser<String>(
          label: _title(copy, i),
          liveValue: i == 2 ? null : (audio) => audio.key,
          selection: selected == null
              ? null
              : AudioSourceChoice(
                  selected,
                  missing
                      ? copy.mixUiMissing
                      : live?.title ?? eligible.firstWhere((row) => row.key == selected).title,
                  live != null ? AudioSourceKind.live : _sourceKinds[i]?.$1 == selected
                      ? _sourceKinds[i]!.$2
                      : AudioSourceKind.library,
                ),
          libraryChoices: eligible.map(managedSourceChoice).toList(),
          auditionSettings: i != 2 ? widget.focusDownloads?.bedAudition : null,
          canAudition: (choice) => eligible.any((item) => item.key == choice.value &&
              (item.role == MediaRole.signalBed || item.role == MediaRole.ambience) &&
              (widget.library?.isStandalone(item) ?? false)),
          resolveAudition: (choice) => verifyStandaloneBedForAudition(
              widget.library!, choice.value),
          choosePreset: widget.library != null && i == 1 ? (context) async {
            final library = widget.library!;
            final picked = await pickOfficialFocusBed(context, library: library,
              load: loadQuickPlayFocusBeds, quickDownloads: widget.focusDownloads, searchable: true);
            if (!mounted || widget.active || picked == null) return null;
            final item = picked.$2;
            requireManagedSource(library, item, (item) => mixLaneRoles(i).contains(item.role));
            return _accept(item, AudioSourceKind.preset);
          } : null,
          presetPicker: widget.library != null && i == 0
              ? (choose) => ManagedSourcePresets(
                  library: widget.library!,
                  ambience: true,
                  focusDownloads: widget.focusDownloads,
                  accepts: (item) => mixLaneRoles(i).contains(item.role),
                  onSelected: (item) =>
                      choose(_accept(item, AudioSourceKind.preset)),
                )
              : null,
          chooseFile: widget.library == null
              ? null
              : () async {
                  final item = await chooseManagedAudio(
                    context,
                    widget.library!,
                    mixLaneRoles(i),
                  );
                  if (!mounted || item == null) return null;
                  return _accept(item, AudioSourceKind.file);
                },
          allowNone: true,
          emptyLabel: copy.mixUiOff,
          enabled: !widget.active,
          onChanged: (choice) => setState(() {
            draft.files[i] = choice?.value;
            if (RealtimeFocusAudio.known(choice?.value)) {
              draft.repeats[i] = true;
              if (i == 0) draft.ambienceCrossfade = 0;
            }
            if (choice == null)
              _sourceKinds.remove(i);
            else
              _sourceKinds[i] = (choice.value, choice.kind);
          }),
        ),
        if (present) ...[
          _levels(i),
          if (live == null) SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: draft.repeats[i],
            title: Text(i == 2 ? copy.mixUiRepeatGap : copy.mixUiLoopWhole),
            onChanged: widget.active
                ? null
                : (value) => setState(() => draft.repeats[i] = value),
          ),
        ],
        if (present && live == null && i == 0 && draft.repeats[0])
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
    return televisionTextFormField(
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
        if (widget.library != null) Text(copy.managedSourceImportHelp),
        const SizedBox(height: 12),
        for (var i = 0; i < 3; i++) _fileLane(i),
        AudioSourceChooser<Object>(
          key: const ValueKey('mix-generated-source'),
          label: copy.mixUiGenerated,
          liveValue: (audio) => audio.key,
          auditionSettings: widget.focusDownloads?.bedAudition,
          selection: draft.liveBackground != null
              ? AudioSourceChoice<Object>(
                  draft.liveBackground!,
                  RealtimeFocusAudio.available[draft.liveBackground]?.title ?? copy.mixUiMissing,
                  AudioSourceKind.live,
                )
              : draft.noise == null
              ? null
              : AudioSourceChoice(
                  draft.noise!,
                  _noiseColor(copy, draft.noise!),
                  AudioSourceKind.preset,
                ),
          presetChoices: [
            for (final color in NoiseColor.values)
              AudioSourceChoice(
                color,
                _noiseColor(copy, color),
                AudioSourceKind.preset,
              ),
          ],
          allowNone: true,
          emptyLabel: copy.mixUiOff,
          enabled: !widget.active,
          onChanged: (choice) => setState(() {
            final source = choice?.value;
            draft.noise = source is NoiseColor ? source : null;
            draft.liveBackground = source is String ? source : null;
          }),
        ),
        if (draft.noise != null || draft.liveBackground != null) _levels(3),
        if (widget.onSave case final save?)
          OutlinedButton(onPressed: save, child: Text(copy.mixUiSaveDevice)),
      ],
    );
  }
}
