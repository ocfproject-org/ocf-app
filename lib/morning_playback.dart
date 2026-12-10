// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

typedef MorningTrackCard = ({
  String id,
  String title,
  String kind,
  String? unavailable,
});

/// Playback shortcuts are deliberately separate from the imported text-cue order.
class MorningPlayback extends StatefulWidget {
  const MorningPlayback({
    super.key,
    required this.loadPinned,
    required this.loadAvailable,
    required this.pin,
    required this.unpin,
    required this.play,
    required this.createAffirmation,
  });

  final Future<List<MorningTrackCard>> Function() loadPinned;
  final Future<List<MorningTrackCard>> Function() loadAvailable;
  final Future<void> Function(String id) pin;
  final Future<void> Function(String id) unpin;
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
      if (mounted)
        setState(
          () => _status =
              'Could not complete that action. Check your saved sessions.',
        );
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
      setState(
        () => _status = 'No additional saved sessions. Save a custom mix, timeline, or recorded affirmation track first.',
      );
      return;
    }
    final picked = await showDialog<String>(
      context: context,
      builder: (_) => _MorningPicker(items: available),
    );
    if (!mounted || picked == null) return;
    await widget.pin(picked);
    await _reload();
    if (mounted) setState(() => _status = 'Session added to My Morning.');
  }

  Widget _trackCard(MorningTrackCard track) {
    final removeLabel = 'Remove ${track.title} from My Morning';
    final playable = track.unavailable == null;
    return Card(
      key: ValueKey(track.id),
      child: Row(
        children: [
          Expanded(
            child: ListTile(
              leading: Icon(
                playable ? Icons.play_arrow : Icons.info_outline,
                semanticLabel: playable ? 'Play session' : null,
              ),
              title: Text(track.title),
              subtitle: Text(track.unavailable ?? track.kind),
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
                        () => _status = 'Shortcut removed. The saved session is still in your library.',
                      );
                  }),
            tooltip: removeLabel,
            icon: Icon(Icons.remove_circle_outline, semanticLabel: removeLabel),
          ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Pinned sessions', style: Theme.of(context).textTheme.titleMedium),
      const Text(
        'Start any saved session you added here. Nothing plays automatically.',
      ),
      if (!_busy && _tracks.isEmpty) const Text('No sessions pinned yet.'),
      for (final track in _tracks) _trackCard(track),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _run(_pick),
            icon: const Icon(Icons.add),
            label: const Text('Add a saved session'),
          ),
          OutlinedButton.icon(
            onPressed: _busy
                ? null
                : () => _run(() async {
                    await widget.createAffirmation();
                    await _reload();
                  }),
            icon: const Icon(Icons.mic_none),
            label: const Text('Record an affirmation track'),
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
      title: const Text('Pin a saved session'),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: TextField(
            decoration: const InputDecoration(
              labelText: 'Search saved sessions',
            ),
            onChanged: (value) =>
                setState(() => _query = value.trim().toLowerCase()),
          ),
        ),
        if (matches.isEmpty)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Text('No matches.'),
          ),
        for (final track in matches.take(60))
          SimpleDialogOption(
            onPressed: track.unavailable == null
                ? () => Navigator.pop(context, track.id)
                : null,
            child: Text('${track.title}\n${track.unavailable ?? track.kind}'),
          ),
        if (matches.length > 60)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Text('Search to narrow the results.'),
          ),
      ],
    );
  }
}
