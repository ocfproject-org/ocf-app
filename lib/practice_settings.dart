// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:material_ui/material_ui.dart';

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

class _PracticeSettingsState extends State<PracticeSettings> {
  bool? _enabled;
  int _events = 0, _read = 0;
  bool _busy = false;
  String? _error;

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
        _error = 'Could not read local practice settings.';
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
        setState(() => _error = 'Could not change local practice settings.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmClear() async {
    final clear = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Clear completed listen counts?'),
        content: const Text(
          'This removes listen counts from this device. Learned marks, '
          'favorites, audio and exported backups stay as they are.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Clear counts'),
          ),
        ],
      ),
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
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 16),
      const Text(
        'Practice history',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Count completed listens'),
        value: _enabled ?? false,
        onChanged: _busy || _enabled == null
            ? null
            : (enabled) =>
                  _change(() => widget.store.setPracticeCounting(enabled)),
      ),
      const Text(
        'Counts are optional and stay on this device unless you export a backup. '
        'Finish an original official recording to count one listen for that edition. '
        'Smart Play, stopping early and skipping unheard audio do not count. '
        'This does not change your Learned marks.',
      ),
      if (_events > 0)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: _busy ? null : _confirmClear,
            child: const Text('Clear completed listen counts'),
          ),
        ),
      if (_error case final error?)
        Semantics(liveRegion: true, child: Text(error)),
    ],
  );
}
