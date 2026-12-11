// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'l10n/strings.dart';
import 'morning_sessions.dart';

/// The saved library is independent of current drafts and My Morning pins.
class SavedSessionsPage extends StatefulWidget {
  const SavedSessionsPage({super.key, required this.load, required this.play});

  final Future<List<MorningSession>> Function() load;
  final Future<void> Function(String id) play;

  @override
  State<SavedSessionsPage> createState() => _SavedSessionsPageState();
}

class _SavedSessionsPageState extends State<SavedSessionsPage> {
  late Future<List<MorningSession>> _sessions;
  bool _playing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _sessions = widget.load();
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
      body: FutureBuilder<List<MorningSession>>(
        future: _sessions,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(() => _sessions = widget.load()),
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
                    final session = sessions[index];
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
                                : l10n.savedSessionsMix),
                      ),
                      enabled: !_playing && session.playable,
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
