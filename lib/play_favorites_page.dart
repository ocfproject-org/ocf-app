// SPDX-License-Identifier: Apache-2.0
import 'media.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n/session_ui_copy.dart';
import 'l10n/strings.dart';
import 'local_official_catalog.dart';
import 'listening_help.dart';
import 'morning_sessions.dart';
import 'official.dart';
import 'quick_play_favorites.dart';
import 'web_backup_store.dart';

typedef OfficialFavorite = ({String subject, OfficialAudio? offer});
typedef PlayFavoritesSnapshot = ({
  List<OfficialFavorite> official,
  List<MorningSession> timelines,
  List<({QuickPlayFavorite favorite, bool available})> quickPlay,
});

/// Official favorites keep their existing subject-wide website identity;
/// a missing catalog entry never loses the flag or becomes a different one.
List<OfficialFavorite> resolveOfficialFavorites(
  Map<String, Object?> state,
  List<OfficialAudio> catalog,
) {
  String subjectOf(OfficialAudio offer) =>
      offer.isPreparation ? 'preparation:ocf' : offer.functionId;
  final subjects = {
    for (final flag
        in (state['flags'] as List? ?? []).whereType<Map<String, Object?>>())
      if (flag['kind'] == 'favorite' && flag['subject'] is String)
        flag['subject'] as String,
  };
  return [
    for (final subject in subjects)
      (
        subject: subject,
        offer: catalog.where((row) => subjectOf(row) == subject).firstOrNull,
      ),
  ];
}

Future<PlayFavoritesSnapshot> loadPlayFavorites(
  MorningSessionStore shelf,
) async {
  final root = shelf.library.root;
  final state = await WebBackupStore(root).load();
  final catalog = await loadLocalOfficialCatalog(root);
  final quick = nativeQuickPlayFavorites(state);
  final mediaKeys = quick.isEmpty ? <String>{} :
      {...RealtimeFocusAudio.available.keys, for (final item in await shelf.library.list()) item.key};
  return (
    official: resolveOfficialFavorites(state, catalog),
    timelines: await shelf.favorites(),
    quickPlay: [
      for (final favorite in quick)
        (favorite: favorite, available: mediaKeys.containsAll(favorite.mediaKeys)),
    ],
  );
}

/// One home destination, three independently owned collections. Opening a row
/// reviews the existing recording/session; it never automatically plays it.
class PlayFavoritesPage extends StatefulWidget {
  const PlayFavoritesPage({
    super.key,
    required this.load,
    required this.openOfficial,
    required this.openTimeline,
    required this.removeOfficial,
    required this.removeTimeline,
    required this.openQuickPlay,
    required this.removeQuickPlay,
    this.changes,
  });
  final Future<PlayFavoritesSnapshot> Function() load;
  final Future<void> Function(String subject) openOfficial;
  final Future<void> Function(String id) openTimeline;
  final Future<void> Function(String subject) removeOfficial;
  final Future<void> Function(String id) removeTimeline;
  final Future<void> Function(QuickPlayFavorite favorite) openQuickPlay;
  final Future<void> Function(String id) removeQuickPlay;
  final Listenable? changes;

  @override
  State<PlayFavoritesPage> createState() => _PlayFavoritesPageState();
}

class _PlayFavoritesPageState extends State<PlayFavoritesPage> {
  late Future<PlayFavoritesSnapshot> _snapshot = widget.load();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.changes?.addListener(_refresh);
  }

  @override
  void didUpdateWidget(PlayFavoritesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.changes, widget.changes)) {
      oldWidget.changes?.removeListener(_refresh);
      widget.changes?.addListener(_refresh);
    }
  }

  void _refresh() {
    if (!mounted) return;
    final snapshot = widget.load();
    setState(() { _snapshot = snapshot; });
  }

  @override
  void dispose() {
    widget.changes?.removeListener(_refresh);
    super.dispose();
  }

  Future<void> _act(Future<void> Function() action, {String? errorText}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      _refresh();
    } on FormatException catch (error) {
      if (mounted) {
        final copy = ocfStrings(context);
        setState(() => _error = error.message == copy.detailPlaybackActive
            ? copy.detailPlaybackActive
            : error.message == copy.quickInvalidEnd
            ? copy.quickInvalidEnd
            : errorText ?? copy.prFavoriteFailed);
      }
    } catch (_) {
      if (mounted)
        setState(() => _error = errorText ?? ocfStrings(context).prFavoriteFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(copy.browseFavorites),
        actions: const [AppHelpButton(AppHelpTopic.listen)],
      ),
      body: FutureBuilder<PlayFavoritesSnapshot>(
        future: _snapshot,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return Center(
              child: TextButton(
                onPressed: _refresh,
                child: Text(copy.savedSessionsRetry),
              ),
            );
          }
          final data = snapshot.requireData;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (_error case final text?)
                Semantics(liveRegion: true, child: Text(text)),
              if (data.official.isEmpty && data.timelines.isEmpty && data.quickPlay.isEmpty)
                Text(copy.prNoFavorites),
              if (data.official.isNotEmpty) ...[
                Text(
                  copy.browseOfficial,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                for (final row in data.official)
                  ListTile(
                    key: ValueKey('favorite-official-${row.subject}'),
                    title: Text(row.offer?.title ?? row.subject),
                    subtitle: Text(
                      row.offer == null
                          ? copy.prMissingFavorites(1)
                          : copy.playerOriginal,
                    ),
                    leading: const Icon(Icons.library_music_outlined),
                    onTap: !_busy && row.offer != null
                        ? () => _act(() => widget.openOfficial(row.subject))
                        : null,
                    trailing: IconButton(
                      tooltip: copy.prUnfavorite,
                      icon: const Icon(Icons.favorite),
                      onPressed: _busy
                          ? null
                          : () =>
                                _act(() => widget.removeOfficial(row.subject)),
                    ),
                  ),
              ],
              if (data.quickPlay.isNotEmpty) ...[
                Text(copy.quickPlay, style: Theme.of(context).textTheme.titleMedium),
                for (final row in data.quickPlay)
                  ListTile(
                    key: ValueKey('favorite-quick-${row.favorite.id}'),
                    title: Text(row.favorite.name),
                    subtitle: Text(row.available ? copy.quickPlay : copy.quickFavoriteMissing),
                    leading: const Icon(Icons.play_circle_outline),
                    onTap: !_busy && row.available
                        ? () => _act(() => widget.openQuickPlay(row.favorite), errorText: copy.quickFavoriteMissing)
                        : null,
                    trailing: IconButton(
                      tooltip: copy.prUnfavorite,
                      icon: const Icon(Icons.favorite),
                      onPressed: _busy ? null : () =>
                          _act(() => widget.removeQuickPlay(row.favorite.id)),
                    ),
                  ),
              ],
              if (data.timelines.isNotEmpty) ...[
                Text(
                  copy.savedSessionsTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                for (final row in data.timelines)
                  ListTile(
                    key: ValueKey('favorite-timeline-${row.id}'),
                    title: Text(row.recipe == null ? row.id : row.title),
                    subtitle: Text(
                      row.recipe?.timeline == null
                          ? copy.savedSessionsPlayError
                          : row.unavailableReason == null
                          ? copy.savedSessionsTimeline
                          : sessionUiError(
                              copy,
                              row.unavailableReason!,
                              copy.savedSessionsPlayError,
                            ),
                    ),
                    leading: const Icon(Icons.view_timeline_outlined),
                    onTap: !_busy && row.recipe?.timeline != null
                        ? () => _act(() => widget.openTimeline(row.id))
                        : null,
                    trailing: IconButton(
                      tooltip: copy.prUnfavorite,
                      icon: const Icon(Icons.favorite),
                      onPressed: _busy
                          ? null
                          : () => _act(() => widget.removeTimeline(row.id)),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Read-only timeline review also works for an imported, protected recipe.
/// The play callback validates the current recipe again before any playback.
class FavoriteTimelineReviewPage extends StatefulWidget {
  const FavoriteTimelineReviewPage({
    super.key,
    required this.load,
    required this.play,
    this.edit,
  });
  final Future<MorningSession> Function() load;
  final Future<void> Function() play;
  final Future<void> Function()? edit;

  @override
  State<FavoriteTimelineReviewPage> createState() =>
      _FavoriteTimelineReviewPageState();
}

class _FavoriteTimelineReviewPageState
    extends State<FavoriteTimelineReviewPage> {
  late Future<MorningSession> _session = widget.load();
  bool _busy = false;
  String? _error;

  Future<void> _act(
    Future<void> Function() action, {
    bool close = false,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      // A named edit can change the content ID. Return to the freshly loaded
      // Favorites collection instead of reviewing a retired identity.
      if (close && mounted && ModalRoute.of(context)?.isCurrent == true)
        Navigator.of(context).pop();
      else if (mounted)
        setState(() => _session = widget.load());
    } on FormatException catch (error) {
      if (mounted) {
        final copy = ocfStrings(context);
        setState(
          () => _error = sessionUiError(
            copy,
            error.message,
            copy.savedSessionsPlayError,
          ),
        );
      }
    } catch (_) {
      if (mounted)
        setState(() => _error = ocfStrings(context).savedSessionsPlayError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    return Scaffold(
      appBar: AppBar(title: Text(copy.playerDetails)),
      body: FutureBuilder<MorningSession>(
        future: _session,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final saved = snapshot.data;
          final timeline = saved?.recipe?.timeline;
          if (snapshot.hasError || saved == null || timeline == null) {
            return Center(child: Text(copy.savedSessionsPlayError));
          }
          return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                saved.title,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              Text(copy.savedSessionsTimeline),
              for (final block in timeline.blocks)
                ListTile(
                  leading: const Icon(Icons.view_timeline_outlined),
                  title: Text(block.title),
                ),
              if (saved.unavailableReason case final reason?)
                Text(sessionUiError(copy, reason, copy.savedSessionsPlayError)),
              if (_error case final error?)
                Semantics(liveRegion: true, child: Text(error)),
              FilledButton.icon(
                onPressed: !_busy && saved.playable
                    ? () => _act(widget.play)
                    : null,
                icon: const Icon(Icons.play_arrow),
                label: Text(copy.tabPlay),
              ),
              if (widget.edit != null)
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _act(widget.edit!, close: true),
                  child: Text(copy.savedSessionsEdit),
                ),
            ],
          );
        },
      ),
    );
  }
}
