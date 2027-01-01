// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'audio_source_chooser.dart';
import 'engine.dart';
import 'l10n/library_copy.dart';
import 'l10n/app_localizations.dart';
import 'l10n/playback_copy.dart';
import 'l10n/strings.dart';
import 'library_action_issue.dart';
import 'labs_waterfall_ambience.dart';
import 'media.dart';
import 'official_focus_beds.dart';
import 'quick_play_ambience.dart';

AudioSourceChoice<String> managedSourceChoice(
  LocalAudio item, [
  AudioSourceKind kind = AudioSourceKind.library,
]) => AudioSourceChoice(item.key, item.title, kind,localAudio:item);

// Preserve the existing Create sound-type names, including English casing.
String localSourceNoiseLabel(AppLocalizations copy, NoiseColor color) =>
    switch (color) {
      NoiseColor.white => copy.quickWhiteNoise,
      NoiseColor.pink => copy.quickPinkNoise,
      NoiseColor.brown => copy.quickBrownNoise,
      NoiseColor.rain => copy.quickRain,
      NoiseColor.ocean => copy.quickOcean,
      NoiseColor.sweepingPink => copy.quickSweepingPinkNoise,
      NoiseColor.rainFieldV1 => copy.quickRainField,
      NoiseColor.oceanFieldV1 => copy.quickOceanField,
      NoiseColor.seaFieldV1 => copy.quickSeaField,
    };

List<LocalAudio> mixLaneChoices(List<LocalAudio> media, int lane) =>
    media.where((item) => mixLaneRoles(lane).contains(item.role)).toList();

Set<MediaRole> mixLaneRoles(int lane) => switch (lane) {
  0 => {MediaRole.ambience},
  1 => {MediaRole.signalBed, MediaRole.completeRecording},
  2 => {MediaRole.narration, MediaRole.affirmation},
  _ => const {},
};

void requireManagedSource(
  ManagedLibrary library,
  LocalAudio item,
  bool Function(LocalAudio) accepts,
) {
  if (!library.isStandalone(item) || !accepts(item)) {
    throw const LibraryActionException(
      LibraryActionIssue.metadataMismatch,
      'The existing recording is not compatible with this source.',
    );
  }
}

/// Intentional durable import. The chosen role is explicit, and if the same
/// bytes already exist in another role, preserve that record and reject it
/// unless it retains the explicitly chosen role and is compatible with this lane.
Future<LocalAudio?> chooseManagedAudio(
  BuildContext context,
  ManagedLibrary library,
  Set<MediaRole> roles, {
  bool Function(LocalAudio)? accepts,
}) async {
  if (roles.isEmpty) return null;
  final role = roles.length == 1
      ? roles.single
      : await showDialog<MediaRole>(
          context: context,
          builder: (dialog) => SimpleDialog(
            title: Text(ocfStrings(dialog).libraryAudioKind),
            children: [
              for (final role in roles)
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(dialog, role),
                  child: Text(libraryRoleName(ocfStrings(dialog), role)),
                ),
            ],
          ),
        );
  if (role == null || !context.mounted) return null;
  final item = await library.pickAndImport(role);
  if (item == null) return null;
  requireManagedSource(
    library,
    item,
    (row) => row.role == role && (accepts?.call(row) ?? true),
  );
  return item;
}

/// These entries are actual bundled FLAC recordings, not procedural noise
/// and not invented Library metadata. Selecting one for a durable audio
/// lane explicitly copies the verified bundle bytes into managed storage;
/// the independent generated background lane is never edited here.
const managedAmbiencePresets = [
  NoiseColor.rain,
  NoiseColor.ocean,
  NoiseColor.rainFieldV1,
  NoiseColor.oceanFieldV1,
  NoiseColor.seaFieldV1,
];

Future<LocalAudio> importManagedAmbience(
  ManagedLibrary library,
  NoiseColor sound,
) async {
  if (!managedAmbiencePresets.contains(sound)) {
    throw ArgumentError.value(sound, 'sound');
  }
  final asset = mixAmbienceAsset(sound)!;
  final path = await quickPlayAmbiencePath(library.root, asset);
  final filename = asset.split('/').last;
  final selected = await library.importFile(
    File(path),
    filename,
    MediaRole.ambience,
  );
  requireManagedSource(
    library,
    selected,
    (item) => item.role == MediaRole.ambience,
  );
  return selected;
}

/// Preset selection is an explicit action, with role validation after native
/// inspection and managed import/official pinned download. A conflicting
/// Library role stays unchanged and the prior selection remains in place.
class ManagedSourcePresets extends StatefulWidget {
  const ManagedSourcePresets({
    super.key,
    required this.library,
    required this.accepts,
    required this.onSelected,
    this.focus = false,
    this.ambience = false,
    this.waterfall = false,
    this.focusDownloads,
    this.loadFocusBeds = loadQuickPlayFocusBeds,
    this.saveFocusBed,
  });

  final ManagedLibrary library;
  final bool Function(LocalAudio) accepts;
  final ValueChanged<LocalAudio> onSelected;
  final bool focus, ambience, waterfall;
  final QuickPresetDownloads? focusDownloads;
  final Future<List<OfficialFocusBed>> Function() loadFocusBeds;
  final SaveOfficialFocusBed? saveFocusBed;

  @override
  State<ManagedSourcePresets> createState() => _ManagedSourcePresetsState();
}

class _ManagedSourcePresetsState extends State<ManagedSourcePresets> {
  bool _busy = false;
  String? _error;

  void _selected(LocalAudio audio) {
    if (!mounted) return;
    try {
      requireManagedSource(widget.library, audio, widget.accepts);
      widget.onSelected(audio);
    } on FormatException catch (error) {
      setState(() => _error = libraryActionMessage(ocfStrings(context), error));
    }
  }

  Future<void> _ambience(NoiseColor sound) =>
      _importAmbience(() => importManagedAmbience(widget.library, sound));

  Future<void> _waterfall() =>
      _importAmbience(() => importWaterfallAmbience(widget.library));

  Future<void> _importAmbience(Future<LocalAudio> Function() importer) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final selected = await importer();
      if (mounted) _selected(selected);
    } on FormatException catch (error) {
      if (mounted)
        setState(
          () => _error = libraryActionMessage(ocfStrings(context), error),
        );
    } catch (_) {
      if (mounted)
        setState(() => _error = ocfStrings(context).libraryImportFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.focus)
          OfficialFocusBedButton(
            library: widget.library,
            enabled: !_busy,
            load: widget.loadFocusBeds,
            save: widget.saveFocusBed,
            quickDownloads: widget.focusDownloads,
            searchable: true,
            onSelected: (_, item) => _selected(item),
          ),
        if (widget.ambience)
          for (final sound in managedAmbiencePresets)
            ListTile(
              enabled: !_busy,
              title: Text(PlaybackCopy(copy).noiseSource(sound.name)),
              onTap: _busy ? null : () => _ambience(sound),
            ),
        if (widget.ambience && widget.waterfall)
          ListTile(
            key: const Key('labs-waterfall-preset'),
            enabled: !_busy,
            title: Text(waterfallAmbienceLabel(context)),
            onTap: _busy ? null : _waterfall,
          ),
        if (_busy) const LinearProgressIndicator(),
        if (_error case final error?)
          Semantics(liveRegion: true, child: Text(error)),
      ],
    );
  }
}
