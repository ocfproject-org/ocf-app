// SPDX-License-Identifier: Apache-2.0
import 'l10n/mix_website_backup_copy.dart';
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

Future<WebBackup?> pickWebBackup({
  String fileType = 'OCF website backups',
  MethodChannel? nativeChannel,
}) async {
  if (nativeChannel != null || Platform.isAndroid || Platform.isIOS || Platform.isMacOS) {
    final bytes = await (nativeChannel ?? ManagedLibrary.channel).invokeMethod<Uint8List>(
      'pickWebBackup',
    );
    if (bytes == null) return null;
    if (bytes.length > WebBackup.maxBytes) {
      throw const FormatException('Could not import this backup.');
    }
    return WebBackup.parse(utf8.decode(bytes));
  }
  final file = await desktopFileSelector().openFile(
    acceptedTypeGroups: [
      XTypeGroup(label: fileType, extensions: const ['json']),
    ],
  );
  return file == null ? null : await WebBackup.read(File(file.path));
}

class WebBackupPage extends StatefulWidget {
  const WebBackupPage({
    super.key,
    required this.store,
    this.pick,
    this.applyTheme,
  });

  final WebBackupStore store;
  final Future<WebBackup?> Function()? pick;
  final ValueChanged<ThemeMode?>? applyTheme;
  @override
  State<WebBackupPage> createState() => _WebBackupPageState();
}

class _WebBackupPageState extends State<WebBackupPage> {
  MixWebsiteBackupCopy get _copy => MixWebsiteBackupCopy(
    Localizations.localeOf(context).toLanguageTag(),
  );

  bool _busy = false;
  bool _replace = false;
  String Function(MixWebsiteBackupCopy)? _status;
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
      _status = (copy) => copy.web('Could not import this backup. Check the file or review it again. Saved data was not replaced.');
    } on PlatformException catch (error) {
      _status = (copy) => copy.pickerFailure(error.message);
    } catch (_) {
      _status = (copy) => copy.web('Could not finish the backup action.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _choose() => _run(() async {
    _preview = null;
    _replace = false;
    final backup = await (widget.pick?.call() ??
        pickWebBackup(fileType: _copy.web('OCF website backups')));
    if (backup != null) _preview = await widget.store.preview(backup);
  });

  Future<void> _confirm(WebImportPreview preview) => _run(() async {
    await widget.store.apply(preview, replace: _replace);
    _preview = null;
    _saved = await widget.store.load();
    _status = (copy) => copy.web('Website backup reviewed and saved on this device.');
  });

  List<JsonObject> _rows(String key) =>
      (_saved[key] as List? ?? []).cast<JsonObject>();
  String _label(Object? subject) => switch (subject) {
    'preparation:human-plus' => _copy.web('Official Human Plus preparation'),
    'preparation:ocf' => _copy.web('OCF Preparation Learning'),
    _ => subject?.toString() ?? _copy.web('Unknown entry'),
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
        child: Text(
          _copy.section(_show == key, name, count),
        ),
      ),
      if (_show == key) ...contents(),
    ],
  );

  String _scopeLabel(WebBackupScope scope) => switch (scope) {
    WebBackupScope.privateLibrary => _copy.web('Private library'),
    WebBackupScope.siteSettings => _copy.web('Site and audio preferences'),
    WebBackupScope.smartPlay => _copy.web('Smart Play settings'),
    WebBackupScope.unified => _copy.web('Site backup'),
  };

  String _counts(ImportCounts counts) =>
      _copy.counts(counts.added, counts.duplicates, counts.conflicts);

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
        title: Text(_copy.web('Website backups')),
        actions: const [AppHelpButton(AppHelpTopic.websiteBackup)],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              _copy.web('Bring your OCF website data into the app from a backup file. Nothing is uploaded.'),
            ),
            FilledButton(
              onPressed: _busy ? null : _choose,
              child: Text(_copy.web('Choose website backup')),
            ),
            if (_busy)
              LinearProgressIndicator(semanticsLabel: _copy.web('Checking backup')),
            if (_status case final status?)
              Semantics(liveRegion: true, child: Text(status(_copy))),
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
                Text(
                  _copy.web('Existing items stay. A conflicting personal line is kept as a separate copy.'),
                ),
              if (hasSite)
                Text(
                  _copy.web('Site and audio preferences are kept for review. You can apply a supported theme separately. Edition and format will not change.'),
                ),
              if (hasSmart)
                Text(
                  _copy.web('Web Smart Play selections are kept for review, not automatically applied to the player.'),
                ),
              if (settingsConflict)
                CheckboxListTile(
                  value: _replace,
                  title: Text(
                    _copy.web('Replace conflicting copies of imported website settings'),
                  ),
                  subtitle: Text(
                    _copy.web('Does not replace native audio settings or learned history.'),
                  ),
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => _replace = value == true),
                ),
              FilledButton(
                onPressed: _busy ? null : () => _confirm(preview),
                child: Text(_copy.web('Confirm import')),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _preview = null;
                        _replace = false;
                      }),
                child: Text(_copy.web('Cancel import')),
              ),
            ],
            if (_saved.isNotEmpty && _preview == null)
              Text(
                _copy.web('This is a backup summary. Edit your cues in Play → My Morning and your personal lines in Play → Affirmations.'),
              ),
            if (site != null) ...[
              const SizedBox(height: 16),
              Text(
                _copy.web('Saved website settings'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                _copy.savedPreferences(
                  site['theme'],
                  site['edition'],
                  site['format'],
                ),
              ),
              if (mode == null)
                Text(
                  _copy.web('This theme is saved as a preference from the website. It is not available in the app.'),
                )
              else
                OutlinedButton(
                  onPressed: widget.applyTheme == null || _busy
                      ? null
                      : () => widget.applyTheme!(mode),
                  child: Text(_copy.web('Use this theme in the app')),
                ),
            ],
            if (smart != null) ...[
              const SizedBox(height: 16),
              Text(
                _copy.web('Saved website Smart Play selections (not active in the player)'),
              ),
              Text(
                _copy.smartDefault((smart['default'] as JsonObject?)?['mode']),
              ),
              _section(
                'smart',
                _copy.web('session settings'),
                () => [
                  for (final row in (smart['sessions'] as JsonObject).entries)
                    ListTile(
                      title: Text(row.key.toString()),
                      subtitle: Text(
                        _copy.smartMode((row.value as JsonObject)['mode']),
                      ),
                    ),
                ],
                (smart['sessions'] as JsonObject).length,
              ),
            ],
            if (records.isNotEmpty)
              _section(
                'learned',
                _copy.web('learned history'),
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
                              _copy.guideReference(
                                '${guide['locale']}',
                                (guide['fingerprint'] as String).substring(0, 10),
                              ),
                          '${(row['markedAt'] as String).substring(0, 10)}',
                        ].where((s) => s.isNotEmpty).join('\n'),
                      ),
                    ),
                ],
                records.length,
              ),
            if (custom.isNotEmpty || favorites.isNotEmpty)
              _section(
                _copy.web('affirmations'),
                _copy.web('affirmations'),
                () => [
                  for (final row in custom)
                    ListTile(
                      title: SelectableText(row['text'] as String),
                      subtitle: Text(
                        '${_copy.category(row['category'] as String)}${favorites.contains(row['id']) ? ' · ${_copy.web('Favorite')}' : ''}',
                      ),
                    ),
                  for (final id in favorites.difference(customIds))
                    ListTile(
                      title: Text(id.toString()),
                      subtitle: Text(_copy.web('Saved website favorite')),
                    ),
                ],
                custom.length + favorites.difference(customIds).length,
              ),
            if (flags.isNotEmpty)
              _section(
                'flags',
                _copy.web('favorite and to-do sessions'),
                () => [
                  for (final row in flags)
                    ListTile(
                      title: Text(_label(row['subject'])),
                      subtitle: Text(
                        row['kind'] == 'favorite'
                            ? _copy.web('Favorite')
                            : _copy.web('To do'),
                      ),
                    ),
                ],
                flags.length,
              ),
            if (routine.isNotEmpty)
              _section(
                'routine',
                _copy.web('routine cues'),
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
                            ? _copy.web('Historical Human Plus')
                            : row['kind'] == 'function'
                            ? _label(row['subject'])
                            : _copy.web('Custom cue'),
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
