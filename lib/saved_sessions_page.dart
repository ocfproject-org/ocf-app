// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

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
  });

  final Future<List<MorningSession>> Function() load;
  final Future<void> Function(String id) play;
  final Future<bool> Function(String id) canEdit;
  final Future<bool> Function(String id) canDelete;
  final Future<void> Function(String id) edit;
  final Future<void> Function(String id) delete;

  @override
  State<SavedSessionsPage> createState() => _SavedSessionsPageState();
}

class _SavedSessionsPageState extends State<SavedSessionsPage> {
  late Future<List<({MorningSession session, bool editable, bool deletable})>>
  _sessions;
  bool _playing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _sessions = _load();
  }

  Future<List<({MorningSession session, bool editable, bool deletable})>>
  _load() async => [
    for (final session in await widget.load())
      (
        session: session,
        editable: await widget.canEdit(session.id),
        deletable: await widget.canDelete(session.id),
      ),
  ];

  Future<void> _manage(String action, MorningSession session) async {
    if (_playing) return;
    final l10n = ocfStrings(context);
    setState(() {
      _playing = true;
      _error = null;
    });
    try {
      if (action == 'edit') {
        await widget.edit(session.id);
      } else {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(l10n.savedSessionsDelete),
            content: Text(l10n.savedSessionsConfirmDelete(session.title)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(
                  MaterialLocalizations.of(context).cancelButtonLabel,
                ),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(l10n.savedSessionsDelete),
              ),
            ],
          ),
        );
        if (!mounted || confirmed != true) return;
        await widget.delete(session.id);
      }
      if (mounted) setState(() => _sessions = _load());
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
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
      if (mounted) setState(() => _error = error.message);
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
      body:
          FutureBuilder<
            List<({MorningSession session, bool editable, bool deletable})>
          >(
            future: _sessions,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: TextButton(
                    onPressed: () => setState(() => _sessions = _load()),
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
                  Expanded(
                    child: ListView.builder(
                      itemCount: sessions.length,
                      itemBuilder: (context, index) {
                        final (:session, :editable, :deletable) =
                            sessions[index];
                        return ListTile(
                          key: ValueKey(session.id),
                          leading: Icon(
                            session.playable
                                ? Icons.play_arrow
                                : Icons.info_outline,
                          ),
                          title: Text(session.title),
                          subtitle: Text(
                            session.unavailableReason ??
                                (session.recipe?.timeline != null
                                    ? l10n.savedSessionsTimeline
                                    : editable
                                    ? l10n.savedSessionsMix
                                    : l10n.savedSessionsProtectedMix),
                          ),
                          trailing: PopupMenuButton<String>(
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
                              if (!editable && !deletable)
                                PopupMenuItem(
                                  enabled: false,
                                  child: Text(l10n.savedSessionsProtected),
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
