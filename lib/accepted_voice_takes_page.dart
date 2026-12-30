// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'tv_presentation.dart';

import 'l10n/strings.dart';
import 'personal_takes.dart';

typedef AcceptedVoiceAssignment = ({
  TakePrompt prompt,
  AcceptedTake take,
  String? title,
});

/// Manage prompt assignments independently of Library files or saved sessions.
class AcceptedVoiceTakesPage extends StatefulWidget {
  const AcceptedVoiceTakesPage({
    super.key,
    required this.load,
    required this.unassign,
  });

  final Future<List<AcceptedVoiceAssignment>> Function() load;
  final Future<void> Function(TakePrompt prompt, String audio) unassign;

  @override
  State<AcceptedVoiceTakesPage> createState() => _AcceptedVoiceTakesPageState();
}

class _AcceptedVoiceTakesPageState extends State<AcceptedVoiceTakesPage> {
  late Future<List<AcceptedVoiceAssignment>> _assignments = widget.load();
  bool _busy = false;
  bool? _removed;

  String _promptName(TakePrompt prompt) => prompt.resource
      .split('.')
      .skip(2)
      .where((part) => part != 'v3')
      .join(' · ')
      .replaceAll('-', ' ');

  Future<void> _confirm(AcceptedVoiceAssignment row) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _removed = null;
    });
    final l10n = ocfStrings(context);
    final selected = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(l10n.acceptedTakeUnassignTitle),
        content: Text(
          l10n.acceptedTakeUnassignConfirm(
            row.title ?? l10n.acceptedTakeUnavailable,
            _promptName(row.prompt),
            row.prompt.locale,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.acceptedTakeCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.acceptedTakeUnassign),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (selected != true) {
      setState(() => _busy = false);
      return;
    }
    bool succeeded;
    try {
      await widget.unassign(row.prompt, row.take.audio);
      succeeded = true;
    } catch (_) {
      succeeded = false;
    }
    if (!mounted) return;
    setState(() {
      _assignments = widget.load();
      _removed = succeeded;
      _busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ocfStrings(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.acceptedTakesTitle)),
      body: SafeArea(
        child: TelevisionReaderScroll(
          label: l10n.acceptedTakesTitle, autofocus: false, compactFocusCue: true,
          child: FutureBuilder<List<AcceptedVoiceAssignment>>(
          future: _assignments,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: TextButton(
                  onPressed: () => setState(() => _assignments = widget.load()),
                  child: Text(l10n.acceptedTakeRetry),
                ),
              );
            }
            final rows = snapshot.requireData;
            return ListView.builder(
              primary: MediaQuery.navigationModeOf(context) == NavigationMode.directional ? true : null,
              padding: const EdgeInsets.all(16),
              itemCount: rows.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.acceptedTakesHelp),
                      if (_removed case final removed?)
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            removed
                                ? l10n.acceptedTakeUnassigned
                                : l10n.acceptedTakeUnassignFailed,
                          ),
                        ),
                      if (rows.isEmpty) Text(l10n.acceptedTakesEmpty),
                    ],
                  );
                }
                final row = rows[index - 1];
                return Card(
                  key: ValueKey(row.prompt),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListTile(
                        title: Text(row.title ?? l10n.acceptedTakeUnavailable),
                        subtitle: Text(
                          l10n.acceptedTakePrompt(
                            _promptName(row.prompt),
                            row.prompt.locale,
                          ),
                        ),
                      ),
                      if (row.take.wording case final words?)
                        ExpansionTile(
                          title: Text(l10n.acceptedTakeWording),
                          onExpansionChanged: (expanded) {
                            if (expanded) TelevisionReaderScroll.focusAfterReadingAction(context);
                          },
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: televisionReadingText(context, SelectableText(words)),
                            ),
                          ],
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: TextButton(
                          onPressed: _busy ? null : () => _confirm(row),
                          child: Text(l10n.acceptedTakeUnassign),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
        ),
      ),
    );
  }
}
