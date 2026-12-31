// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'tv_presentation.dart';

import 'l10n/strings.dart';

enum MorningTrackKind { timeline, mix }

typedef MorningTrackCard = ({
  String id,
  String title,
  MorningTrackKind kind,
  String? unavailable,
});

String _trackDetail(BuildContext context, MorningTrackCard track) =>
    track.unavailable ??
    switch (track.kind) {
      MorningTrackKind.timeline => ocfStrings(context).savedSessionsTimeline,
      MorningTrackKind.mix => ocfStrings(context).savedSessionsMix,
    };

/// Playback shortcuts are deliberately separate from the imported text-cue order.
class MorningPlayback extends StatefulWidget {
  const MorningPlayback({
    super.key,
    required this.loadPinned,
    required this.loadAvailable,
    required this.pin,
    required this.unpin,
    required this.movePin,
    required this.play,
    required this.createAffirmation,
  });

  final Future<List<MorningTrackCard>> Function() loadPinned;
  final Future<List<MorningTrackCard>> Function() loadAvailable;
  final Future<void> Function(String id) pin;
  final Future<void> Function(String id) unpin;
  final Future<bool> Function(
    List<String> displayed,
    String id, {
    required bool earlier,
  })
  movePin;
  final Future<void> Function(String id) play;
  final Future<void> Function() createAffirmation;

  @override
  State<MorningPlayback> createState() => _MorningPlaybackState();
}

class _MorningPlaybackState extends State<MorningPlayback> {
  List<MorningTrackCard> _tracks = [];
  bool _busy = false;
  String? _status;

  @override
  void initState() {
    super.initState();
    _run(_reload);
  }

  Future<void> _reload() async {
    final tracks = await widget.loadPinned();
    if (mounted) setState(() => _tracks = tracks);
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      await action();
    } on FormatException catch (e) {
      if (mounted) setState(() => _status = e.message);
    } catch (_) {
      if (mounted) setState(() => _status = ocfStrings(context).mpActionFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pick() async {
    final ids = _tracks.map((item) => item.id).toSet();
    final available = (await widget.loadAvailable())
        .where((item) => !ids.contains(item.id))
        .toList(growable: false);
    if (!mounted) return;
    if (available.isEmpty) {
      setState(() => _status = ocfStrings(context).mpNoMoreSessions);
      return;
    }
    final picked = await showDialog<String>(
      context: context,
      builder: (_) => _MorningPicker(items: available),
    );
    if (!mounted || picked == null) return;
    await widget.pin(picked);
    await _reload();
    if (mounted) setState(() => _status = ocfStrings(context).mpSessionAdded);
  }

  Future<void> _movePin(MorningTrackCard track, {required bool earlier}) async {
    final l10n = ocfStrings(context);
    final moved = await widget.movePin(
      [for (final item in _tracks) item.id],
      track.id,
      earlier: earlier,
    );
    await _reload();
    if (!mounted) return;
    final index = _tracks.indexWhere((item) => item.id == track.id);
    setState(
      () => _status = moved && index >= 0
          ? l10n.morningPinMoved(track.title, index + 1)
          : l10n.morningPinOrderChanged,
    );
  }

  Widget _trackCard(int index) {
    final track = _tracks[index];
    final l10n = ocfStrings(context);
    final removeLabel = l10n.mpRemoveNamed(track.title);
    final playable = track.unavailable == null;
    return Card(
      key: ValueKey(track.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: ListTile(
                  leading: Icon(
                    playable ? Icons.play_arrow : Icons.info_outline,
                    semanticLabel: playable
                        ? ocfStrings(context).mpPlaySession
                        : null,
                  ),
                  title: Text(track.title),
                  subtitle: Text(_trackDetail(context, track)),
                  enabled: !_busy && playable,
                  onTap: _busy || !playable
                      ? null
                      : () => _run(() => widget.play(track.id)),
                ),
              ),
              IconButton(
                onPressed: _busy
                    ? null
                    : () => _run(() async {
                        await widget.unpin(track.id);
                        await _reload();
                        if (mounted)
                          setState(
                            () => _status = ocfStrings(context).mpRemoved,
                          );
                      }),
                tooltip: removeLabel,
                icon: Icon(
                  Icons.remove_circle_outline,
                  semanticLabel: removeLabel,
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
          if (_tracks.length > 1)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 8, bottom: 4),
              child: Wrap(
                children: [
                  IconButton(
                    tooltip: l10n.morningPinMoveEarlier(track.title),
                    icon: const Icon(Icons.arrow_upward),
                    onPressed: _busy || index == 0
                        ? null
                        : () => _run(() => _movePin(track, earlier: true)),
                  ),
                  IconButton(
                    tooltip: l10n.morningPinMoveLater(track.title),
                    icon: const Icon(Icons.arrow_downward),
                    onPressed: _busy || index == _tracks.length - 1
                        ? null
                        : () => _run(() => _movePin(track, earlier: false)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        ocfStrings(context).mpPinned,
        style: Theme.of(context).textTheme.titleMedium,
      ),
      Text(ocfStrings(context).mpHelp),
      if (!_busy && _tracks.isEmpty) Text(ocfStrings(context).mpEmpty),
      for (var i = 0; i < _tracks.length; i++) _trackCard(i),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _run(_pick),
            icon: const Icon(Icons.add),
            label: Text(ocfStrings(context).mpAddSession),
          ),
          OutlinedButton.icon(
            onPressed: _busy
                ? null
                : () => _run(() async {
                    await widget.createAffirmation();
                    await _reload();
                  }),
            icon: const Icon(Icons.mic_none),
            label: Text(ocfStrings(context).prRecord),
          ),
        ],
      ),
      if (_status case final message?)
        Semantics(liveRegion: true, child: Text(message)),
    ],
  );
}

class _MorningPicker extends StatefulWidget {
  const _MorningPicker({required this.items});
  final List<MorningTrackCard> items;
  @override
  State<_MorningPicker> createState() => _MorningPickerState();
}

class _MorningPickerState extends State<_MorningPicker> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final matches = widget.items
        .where((item) => item.title.toLowerCase().contains(_query))
        .toList(growable: false);
    return SimpleDialog(
      title: Text(ocfStrings(context).mpPinSession),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: TelevisionSearchField(
            decoration: InputDecoration(
              labelText: ocfStrings(context).mpSearchSession,
            ),
            onChanged: (value) =>
                setState(() => _query = value.trim().toLowerCase()),
          ),
        ),
        if (matches.isEmpty)
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text(ocfStrings(context).mpNoMatch),
          ),
        for (final track in matches.take(60))
          SimpleDialogOption(
            onPressed: track.unavailable == null
                ? () => Navigator.pop(context, track.id)
                : null,
            child: Text('${track.title}\n${_trackDetail(context, track)}'),
          ),
        if (matches.length > 60)
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text(ocfStrings(context).mpNarrow),
          ),
      ],
    );
  }
}
