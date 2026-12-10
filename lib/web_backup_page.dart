// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'desktop_file_selector.dart';
import 'media.dart';
import 'web_backup.dart';
import 'web_backup_store.dart';
import 'listening_help.dart';

Future<WebBackup?> pickWebBackup() async {
  if (Platform.isAndroid) {
    final bytes = await ManagedLibrary.channel.invokeMethod<Uint8List>(
      'pickWebBackup',
    );
    return bytes == null ? null : WebBackup.parse(utf8.decode(bytes));
  }
  final file = await desktopFileSelector().openFile(
    acceptedTypeGroups: const [
      XTypeGroup(label: 'OCF website backups', extensions: ['json']),
    ],
  );
  return file == null ? null : await WebBackup.read(File(file.path));
}

class WebBackupPage extends StatefulWidget {
  const WebBackupPage({
    super.key,
    required this.store,
    this.pick = pickWebBackup,
    this.applyTheme,
  });

  final WebBackupStore store;
  final Future<WebBackup?> Function() pick;
  final ValueChanged<ThemeMode?>? applyTheme;
  @override
  State<WebBackupPage> createState() => _WebBackupPageState();
}

class _WebBackupPageState extends State<WebBackupPage> {
  bool _busy = false;
  bool _replace = false;
  String? _status;
  WebImportPreview? _preview;
  JsonObject _saved = const {};
  String? _show;

  @override
  void initState() {
    super.initState();
    _run(() async => _saved = await widget.store.load());
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      await action();
    } on FormatException {
      _status = 'Could not import this backup. Check the file or review it again. Saved data was not replaced.';
    } on PlatformException catch (error) {
      _status =
          error.message ?? 'The document picker could not read the backup.';
    } catch (_) {
      _status = 'Could not finish the backup action.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _choose() => _run(() async {
    _preview = null;
    _replace = false;
    final backup = await widget.pick();
    if (backup != null) _preview = await widget.store.preview(backup);
  });

  Future<void> _confirm(WebImportPreview preview) => _run(() async {
    await widget.store.apply(preview, replace: _replace);
    _preview = null;
    _saved = await widget.store.load();
    _status = 'Website backup reviewed and saved on this device.';
  });

  List<JsonObject> _rows(String key) =>
      (_saved[key] as List? ?? []).cast<JsonObject>();
  static String _label(Object? subject) => switch (subject) {
    'preparation:human-plus' => 'Official Human Plus preparation',
    'preparation:ocf' => 'OCF Preparation Learning',
    _ => subject?.toString() ?? 'Unknown entry',
  };

  static ThemeMode? _mode(Object? name) => switch (name) {
    'system' => ThemeMode.system,
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => null,
  };

  Widget _section(
    String key,
    String name,
    List<Widget> Function() contents,
    int count,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextButton(
        onPressed: () => setState(() => _show = _show == key ? null : key),
        child: Text('${_show == key ? 'Hide' : 'Show'} $name ($count)'),
      ),
      if (_show == key) ...contents(),
    ],
  );

  static String _scopeLabel(WebBackupScope scope) => switch (scope) {
    WebBackupScope.privateLibrary => 'Private library',
    WebBackupScope.siteSettings => 'Site and audio preferences',
    WebBackupScope.smartPlay => 'Smart Play settings',
    WebBackupScope.unified => 'Site backup',
  };

  static String _counts(ImportCounts counts) =>
      '${counts.added} new · ${counts.duplicates} already saved · ${counts.conflicts} conflicts';

  @override
  Widget build(BuildContext context) {
    final preview = _preview;
    final sectionCounts = preview?.sectionCounts ?? const {};
    final unified = preview?.scope == WebBackupScope.unified;
    final hasLibrary = sectionCounts.containsKey(WebBackupScope.privateLibrary);
    final hasSite = sectionCounts.containsKey(WebBackupScope.siteSettings);
    final hasSmart = sectionCounts.containsKey(WebBackupScope.smartPlay);
    final settingsConflict =
        (sectionCounts[WebBackupScope.siteSettings]?.conflicts ?? 0) > 0 ||
        (sectionCounts[WebBackupScope.smartPlay]?.conflicts ?? 0) > 0;
    final site = _saved['site'] as JsonObject?;
    final mode = _mode(site?['theme']);
    final smart = _saved['smart'] as JsonObject?;
    final records = _rows('records');
    final custom = _rows('custom');
    final flags = _rows('flags');
    final routine = _rows('routine');
    final favorites = (_saved['favorites'] as List? ?? []).toSet();
    final customIds = custom.map((row) => row['id']).toSet();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Website backups'),
        actions: const [AppHelpButton(AppHelpTopic.websiteBackup)],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Bring your OCF website data into the app from a backup file. Nothing is uploaded.',
            ),
            FilledButton(
              onPressed: _busy ? null : _choose,
              child: const Text('Choose website backup'),
            ),
            if (_busy)
              const LinearProgressIndicator(semanticsLabel: 'Checking backup'),
            if (_status case final status?)
              Semantics(liveRegion: true, child: Text(status)),
            if (preview != null) ...[
              const SizedBox(height: 12),
              Text(
                _scopeLabel(preview.scope),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(_counts(preview.counts)),
              if (unified)
                for (final section in sectionCounts.entries)
                  Text(
                    '${_scopeLabel(section.key)}: ${_counts(section.value)}',
                  ),
              if (hasLibrary)
                const Text(
                  'Existing items stay. A conflicting personal line is kept as a separate copy.',
                ),
              if (hasSite)
                const Text(
                  'Site and audio preferences are kept for review. You can apply a supported theme separately. Edition and format will not change.',
                ),
              if (hasSmart)
                const Text(
                  'Web Smart Play selections are kept for review, not automatically applied to the player.',
                ),
              if (settingsConflict)
                CheckboxListTile(
                  value: _replace,
                  title: const Text(
                    'Replace conflicting copies of imported website settings',
                  ),
                  subtitle: const Text(
                    'Does not replace native audio settings or learned history.',
                  ),
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => _replace = value == true),
                ),
              FilledButton(
                onPressed: _busy ? null : () => _confirm(preview),
                child: const Text('Confirm import'),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _preview = null;
                        _replace = false;
                      }),
                child: const Text('Cancel import'),
              ),
            ],
            if (_saved.isNotEmpty && _preview == null)
              const Text(
                'This is a backup summary. Edit your cues in Play → My Morning and your personal lines in Play → Affirmations.',
              ),
            if (site != null) ...[
              const SizedBox(height: 16),
              Text(
                'Saved website settings',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                'Theme: ${site['theme']} · Edition: ${site['edition']} · Format: ${site['format']}',
              ),
              if (mode == null)
                const Text(
                  'This theme is saved as a preference from the website. It is not available in the app.',
                )
              else
                OutlinedButton(
                  onPressed: widget.applyTheme == null || _busy
                      ? null
                      : () => widget.applyTheme!(mode),
                  child: const Text('Use this theme in the app'),
                ),
            ],
            if (smart != null) ...[
              const SizedBox(height: 16),
              const Text(
                'Saved website Smart Play selections (not active in the player)',
              ),
              Text(
                'Default: ${(smart['default'] as JsonObject?)?['mode'] ?? 'None'}',
              ),
              _section(
                'smart',
                'session settings',
                () => [
                  for (final row in (smart['sessions'] as JsonObject).entries)
                    ListTile(
                      title: Text(row.key.toString()),
                      subtitle: Text(
                        (row.value as JsonObject)['mode'].toString(),
                      ),
                    ),
                ],
                (smart['sessions'] as JsonObject).length,
              ),
            ],
            if (records.isNotEmpty)
              _section(
                'learned',
                'learned history',
                () => [
                  for (final row in records)
                    ListTile(
                      title: Text(_label(row['subject'])),
                      subtitle: Text(
                        [
                          if (row['recording'] case final JsonObject recording)
                            '${recording['edition']} · ${recording['locale']} · ${recording['voice']}',
                          if (row['external'] case final JsonObject external)
                            [
                              external['edition'],
                              external['date'],
                            ].whereType<String>().join(' · '),
                          if (row['guide'] case final JsonObject guide)
                            if (row['recording'] == null)
                              'Guide · ${guide['locale']} · ${(guide['fingerprint'] as String).substring(0, 10)}',
                          '${(row['markedAt'] as String).substring(0, 10)}',
                        ].where((s) => s.isNotEmpty).join('\n'),
                      ),
                    ),
                ],
                records.length,
              ),
            if (custom.isNotEmpty || favorites.isNotEmpty)
              _section(
                'affirmations',
                'affirmations',
                () => [
                  for (final row in custom)
                    ListTile(
                      title: SelectableText(row['text'] as String),
                      subtitle: Text(
                        '${row['category']}${favorites.contains(row['id']) ? ' · Favorite' : ''}',
                      ),
                    ),
                  for (final id in favorites.difference(customIds))
                    ListTile(
                      title: Text(id.toString()),
                      subtitle: const Text('Saved website favorite'),
                    ),
                ],
                custom.length + favorites.difference(customIds).length,
              ),
            if (flags.isNotEmpty)
              _section(
                'flags',
                'favorite and to-do sessions',
                () => [
                  for (final row in flags)
                    ListTile(
                      title: Text(_label(row['subject'])),
                      subtitle: Text(
                        row['kind'] == 'favorite' ? 'Favorite' : 'To do',
                      ),
                    ),
                ],
                flags.length,
              ),
            if (routine.isNotEmpty)
              _section(
                'routine',
                'routine cues',
                () => [
                  for (final row in routine)
                    ListTile(
                      title: SelectableText(
                        row['kind'] == 'function'
                            ? ((((row['guide'] as JsonObject)['snapshot']
                                          as JsonObject)['fields']
                                      as JsonObject)['command.${row['command']}.spoken_cue']
                                  as String)
                            : row['text'] as String,
                      ),
                      subtitle: Text(
                        row['kind'] == 'hplus'
                            ? 'Historical Human Plus'
                            : row['kind'] == 'function'
                            ? _label(row['subject'])
                            : 'Custom cue',
                      ),
                    ),
                ],
                routine.length,
              ),
          ],
        ),
      ),
    );
  }
}
