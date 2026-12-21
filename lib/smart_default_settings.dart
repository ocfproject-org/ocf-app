// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'l10n/strings.dart';
import 'l10n/playback_copy.dart';
import 'smart_choice_store.dart';

class SmartDefaultSettings extends StatefulWidget {
  const SmartDefaultSettings({super.key, required this.root});

  final Directory root;

  @override
  State<SmartDefaultSettings> createState() => _SmartDefaultSettingsState();
}

class _SmartDefaultSettingsState extends State<SmartDefaultSettings> {
  bool _busy = true;
  Map<String, String> _choices = const {};
  String Function(AppLocalizations)? _status;

  SmartChoiceStore get _store => SmartChoiceStore.appDefault(widget.root);

  @override
  void initState() {
    super.initState();
    unawaited(_restore());
  }

  Future<void> _restore() async {
    try {
      final choices = await _store.load();
      if (mounted) setState(() => _choices = choices ?? const {});
    } catch (_) {
      if (mounted)
        setState(() => _status = (copy) => copy.smartDefaultLoadFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _clear() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _store.clear();
      if (mounted)
        setState(() {
          _choices = const {};
          _status = (copy) => copy.smartDefaultCleared;
        });
    } catch (_) {
      if (mounted)
        setState(() => _status = (copy) => copy.smartDefaultSaveFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    final words = PlaybackCopy(copy);
    return Scaffold(
      appBar: AppBar(title: Text(copy.smartDefaultTitle)),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(copy.smartDefaultHelp),
            const SizedBox(height: 12),
            if (_busy)
              const LinearProgressIndicator()
            else if (_choices.isEmpty)
              Text(copy.smartDefaultNone),
            for (final entry in _choices.entries)
              Text('${words.smartControl(entry.key, english: smartSlugLabel(entry.key))}: '
                  '${words.smartOption(entry.value)}'),
            if (_choices.isNotEmpty)
              OutlinedButton(
                onPressed: _busy ? null : _clear,
                child: Text(copy.smartDefaultClear),
              ),
            if (_status case final status?)
              Semantics(liveRegion: true, child: Text(status(copy))),
          ],
        ),
      ),
    );
  }
}
