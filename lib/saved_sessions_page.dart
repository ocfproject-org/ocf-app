// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'imported_session_removal.dart';
import 'l10n/session_ui_copy.dart';
import 'l10n/strings.dart';
import 'morning_sessions.dart';

/// The saved library is independent of current drafts and My Morning pins.
class SavedSessionsPage extends StatefulWidget {
  const SavedSessionsPage({
    super.key,
    required this.load,
    required this.play,
    required this.canEdit,
    required this.canDelete,
    required this.edit,
    required this.delete,
    this.canRemoveImported,
    this.removeImported,
    this.showImportedBlockers,
    this.favoriteIds,
    this.setFavorite,
  });

  final Future<List<MorningSession>> Function() load;
  final Future<void> Function(String id) play;
  final Future<bool> Function(String id) canEdit;
  final Future<bool> Function(String id) canDelete;
  final Future<void> Function(String id) edit;
  final Future<void> Function(String id) delete;
  final Future<bool> Function(String id)? canRemoveImported;
  final Future<void> Function(String id)? removeImported;
  final Future<Set<String>> Function()? favoriteIds;
  final Future<void> Function(String id, bool favorite)? setFavorite;
  final Future<void> Function(String title, ImportedCopyInUse error)?
  showImportedBlockers;

  @override
  State<SavedSessionsPage> createState() => _SavedSessionsPageState();
}

typedef _SavedRow = ({
  MorningSession session,
  bool editable,
  bool deletable,
  bool removableImport,
  bool favorite,
  bool favoritesAvailable,
});

class _SavedSessionsPageState extends State<SavedSessionsPage> {
  late Future<List<_SavedRow>> _sessions;
  bool _playing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _sessions = _load();
  }

  Future<List<_SavedRow>> _load() async {
    Set<String>? favorites;
    try {
      favorites = await widget.favoriteIds?.call() ?? const <String>{};
    } catch (_) {
      // Damaged optional shortcuts must not make a saved recipe unplayable.
      // Hide the mutation control rather than guessing an empty selection.
    }
    return [
      for (final session in await widget.load())
        (
          session: session,
          editable: await widget.canEdit(session.id),
          deletable: await widget.canDelete(session.id),
          removableImport:
              widget.removeImported != null &&
              (await widget.canRemoveImported?.call(session.id) ?? false),
          favorite: favorites?.contains(session.id) ?? false,
          favoritesAvailable: favorites != null,
        ),
    ];
  }

  Future<void> _favorite(MorningSession session, bool selected) async {
    if (_playing || widget.setFavorite == null) return;
    final copy = ocfStrings(context);
    setState(() {
      _playing = true;
      _error = null;
    });
    try {
      await widget.setFavorite!(session.id, selected);
      if (mounted) setState(() => _sessions = _load());
    } catch (_) {
      if (mounted) setState(() => _error = copy.prFavoriteFailed);
    } finally {
      if (mounted) setState(() => _playing = false);
    }
  }

  Future<void> _manage(String action, MorningSession session) async {
    if (_playing) return;
    final l10n = ocfStrings(context);
    setState(() {
      _playing = true;
      _error = null;
    });
    final imported = action == 'remove-import';
    final deleteLabel = imported
        ? l10n.savedSessionsRemoveImport
        : l10n.savedSessionsDelete;
    try {
      if (action == 'edit') {
        await widget.edit(session.id);
      } else {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(deleteLabel),
            content: Text(
              imported
                  ? l10n.savedSessionsConfirmRemoveImport(session.title)
                  : l10n.savedSessionsConfirmDelete(session.title),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(
                  MaterialLocalizations.of(context).cancelButtonLabel,
                ),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(deleteLabel),
              ),
            ],
          ),
        );
        if (!mounted || confirmed != true) return;
        if (imported) {
          await widget.removeImported!(session.id);
        } else {
          await widget.delete(session.id);
        }
      }
      if (mounted)
        setState(() {
          _sessions = _load();
        });
    } on ImportedCopyInUse catch (error) {
      if (mounted)
        await widget.showImportedBlockers?.call(session.title, error);
      if (mounted)
        setState(() {
          _sessions = _load();
        });
    } on FormatException catch (error) {
      if (mounted)
        setState(
          () => _error = sessionUiError(
            ocfStrings(context),
            error.message,
            l10n.savedSessionsManageError,
          ),
        );
    } catch (_) {
      if (mounted) setState(() => _error = l10n.savedSessionsManageError);
    } finally {
      if (mounted) setState(() => _playing = false);
    }
  }

  Future<void> _play(String id) async {
    if (_playing) return;
    setState(() {
      _playing = true;
      _error = null;
    });
    try {
      await widget.play(id);
    } on FormatException catch (error) {
      if (mounted)
        setState(() {
          final copy = ocfStrings(context);
          _error = sessionUiError(
            copy,
            error.message,
            copy.savedSessionsPlayError,
          );
        });
    } catch (_) {
      if (mounted)
        setState(() => _error = ocfStrings(context).savedSessionsPlayError);
    } finally {
      if (mounted) setState(() => _playing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ocfStrings(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.savedSessionsTitle)),
      body: FutureBuilder<List<_SavedRow>>(
        future: _sessions,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(() {
                  _sessions = _load();
                }),
                child: Text(l10n.savedSessionsRetry),
              ),
            );
          }
          final sessions = snapshot.requireData;
          if (sessions.isEmpty) {
            return Center(child: Text(l10n.savedSessionsEmpty));
          }
          return Column(
            children: [
              if (_error case final message?)
                Semantics(liveRegion: true, child: Text(message)),
              if (sessions.any((row) => !row.favoritesAvailable))
                Semantics(liveRegion: true, child: Text(l10n.prFavoriteFailed)),
              Expanded(
                child: ListView.builder(
                  itemCount: sessions.length,
                  itemBuilder: (context, index) {
                    final (
                      :session,
                      :editable,
                      :deletable,
                      :removableImport,
                      :favorite,
                      :favoritesAvailable,
                    ) = sessions[index];
                    return ListTile(
                      key: ValueKey(session.id),
                      leading: Icon(
                        session.playable
                            ? Icons.play_arrow
                            : Icons.info_outline,
                      ),
                      title: Text(session.title),
                      subtitle: Text(
                        (session.unavailableReason != null
                            ? sessionUiError(
                                l10n,
                                session.unavailableReason,
                                l10n.savedSessionsPlayError,
                              )
                            : (removableImport
                                  ? l10n.savedSessionsImportedCopy
                                  : session.recipe?.timeline != null
                                  ? l10n.savedSessionsTimeline
                                  : editable
                                  ? l10n.savedSessionsMix
                                  : l10n.savedSessionsProtectedMix)),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.setFavorite != null &&
                              favoritesAvailable &&
                              (session.recipe?.timeline != null || favorite))
                            IconButton(
                              tooltip: favorite
                                  ? l10n.prUnfavorite
                                  : l10n.prFavorite,
                              icon: Icon(
                                favorite
                                    ? Icons.favorite
                                    : Icons.favorite_border,
                              ),
                              onPressed: _playing
                                  ? null
                                  : () => _favorite(session, !favorite),
                            ),
                          PopupMenuButton<String>(
                            enabled: !_playing,
                            tooltip: l10n.savedSessionsManage,
                            onSelected: (action) => _manage(action, session),
                            itemBuilder: (_) => [
                              if (editable)
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text(l10n.savedSessionsEdit),
                                ),
                              if (deletable)
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text(l10n.savedSessionsDelete),
                                ),
                              if (removableImport)
                                PopupMenuItem(
                                  value: 'remove-import',
                                  child: Text(l10n.savedSessionsRemoveImport),
                                ),
                              if (!editable && !deletable && !removableImport)
                                PopupMenuItem(
                                  enabled: false,
                                  child: Text(l10n.savedSessionsProtected),
                                ),
                            ],
                          ),
                        ],
                      ),
                      enabled: !_playing,
                      onTap: !_playing && session.playable
                          ? () => _play(session.id)
                          : null,
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
