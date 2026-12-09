// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'l10n/strings.dart';
import 'web_backup.dart';
import 'web_backup_store.dart';

class PracticeSettings extends StatefulWidget {
  const PracticeSettings({
    super.key,
    required this.store,
    required this.changes,
  });

  final WebBackupStore store;
  final ValueNotifier<int> changes;

  @override
  State<PracticeSettings> createState() => _PracticeSettingsState();
}

enum _PracticeSettingsError { read, write }

class _PracticeSettingsState extends State<PracticeSettings> {
  bool? _enabled;
  int _events = 0, _read = 0;
  bool _busy = false;
  _PracticeSettingsError? _error;

  @override
  void initState() {
    super.initState();
    widget.changes.addListener(_changed);
    _changed();
  }

  void _changed() => unawaited(_load());

  Future<void> _load() async {
    final revision = ++_read;
    try {
      final data = await widget.store.load();
      final enabled = nativePracticeConsent(data) != null;
      final events = nativePracticeEvents(data).length;
      if (!mounted || revision != _read) return;
      setState(() {
        _enabled = enabled;
        _events = events;
        _error = null;
      });
    } catch (_) {
      if (!mounted || revision != _read) return;
      setState(() {
        _enabled = null;
        _error = _PracticeSettingsError.read;
      });
    }
  }

  Future<void> _change(Future<void> Function() apply) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await apply();
      if (mounted) widget.changes.value++;
    } catch (_) {
      if (mounted) {
        setState(() => _error = _PracticeSettingsError.write);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmClear() async {
    final clear = await showDialog<bool>(
      context: context,
      builder: (context) {
        final strings = ocfStrings(context);
        return AlertDialog(
          scrollable: true,
          title: Text(strings.practiceClearCountTitle),
          content: Text(strings.practiceClearCountBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(strings.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(strings.practiceClearCounts),
            ),
          ],
        );
      },
    );
    if (mounted && clear == true)
      await _change(widget.store.clearPracticeCounts);
  }

  @override
  void dispose() {
    widget.changes.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = ocfStrings(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Text(
          strings.practiceHistoryTitle,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(strings.practiceHistoryCountToggle),
          value: _enabled ?? false,
          onChanged: _busy || _enabled == null
              ? null
              : (enabled) =>
                    _change(() => widget.store.setPracticeCounting(enabled)),
        ),
        Text(strings.practiceHistoryCountHelp),
        if (_events > 0)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: _busy ? null : _confirmClear,
              child: Text(strings.practiceHistoryClearAction),
            ),
          ),
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: Text(switch (error) {
              _PracticeSettingsError.read => strings.practiceSettingsReadFailed,
              _PracticeSettingsError.write =>
                strings.practiceSettingsWriteFailed,
            }),
          ),
      ],
    );
  }
}
