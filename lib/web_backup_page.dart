// SPDX-License-Identifier: Apache-2.0
import 'l10n/app_localizations.dart';
import 'l10n/app_localizations_en.dart';
import 'l10n/strings.dart';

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
  AppLocalizations _s = AppLocalizationsEn();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _s = ocfStrings(context);
  }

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
      _status = _s.webBackupImportFailed;
    } on PlatformException catch (error) {
      _status = error.message ?? _s.webBackupPickerFailed;
    } catch (_) {
      _status = _s.webBackupOperationFailed;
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
    _status = _s.webBackupReviewedAndSaved;
  });

  List<JsonObject> _rows(String key) =>
      (_saved[key] as List? ?? []).cast<JsonObject>();
  String _label(Object? subject) => switch (subject) {
    'preparation:human-plus' => _s.webBackupHumanPlusPrep,
    'preparation:ocf' => _s.webBackupOcfPrep,
    _ => subject?.toString() ?? _s.webBackupUnknown,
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
          _show == key
              ? _s.webBackupHideSection(name, count.toString())
              : _s.webBackupShowSection(name, count.toString()),
        ),
      ),
      if (_show == key) ...contents(),
    ],
  );

  String _scopeLabel(WebBackupScope scope) => switch (scope) {
    WebBackupScope.privateLibrary => _s.webBackupPrivateLibrary,
    WebBackupScope.siteSettings => _s.webBackupSitePreferences,
    WebBackupScope.smartPlay => _s.detailSmartSettings,
    WebBackupScope.unified => _s.webBackupSiteBackup,
  };

  String _counts(ImportCounts counts) => _s.webBackupCounts(
    (counts.added).toString(),
    (counts.duplicates).toString(),
    (counts.conflicts).toString(),
  );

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
        title: Text(_s.webBackupHeading),
        actions: const [AppHelpButton(AppHelpTopic.websiteBackup)],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(_s.webBackupGuidance),
            FilledButton(
              onPressed: _busy ? null : _choose,
              child: Text(_s.webBackupChoose),
            ),
            if (_busy)
              LinearProgressIndicator(semanticsLabel: _s.webBackupChecking),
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
                    _s.webBackupSectionCounts(
                      _scopeLabel(section.key),
                      _counts(section.value),
                    ),
                  ),
              if (hasLibrary) Text(_s.webBackupLibraryPreserve),
              if (hasSite) Text(_s.webBackupSitePreserve),
              if (hasSmart) Text(_s.webBackupSmartPreserve),
              if (settingsConflict)
                CheckboxListTile(
                  value: _replace,
                  title: Text(_s.webBackupReplaceConflicting),
                  subtitle: Text(_s.webBackupReplaceHelp),
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => _replace = value == true),
                ),
              FilledButton(
                onPressed: _busy ? null : () => _confirm(preview),
                child: Text(_s.webBackupConfirm),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _preview = null;
                        _replace = false;
                      }),
                child: Text(_s.webBackupCancel),
              ),
            ],
            if (_saved.isNotEmpty && _preview == null)
              Text(_s.webBackupSummaryHelp),
            if (site != null) ...[
              const SizedBox(height: 16),
              Text(
                _s.webBackupSavedSettings,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                _s.webBackupSiteDetails(
                  (site['theme']).toString(),
                  (site['edition']).toString(),
                  (site['format']).toString(),
                ),
              ),
              if (mode == null)
                Text(_s.webBackupThemeUnavailable)
              else
                OutlinedButton(
                  onPressed: widget.applyTheme == null || _busy
                      ? null
                      : () => widget.applyTheme!(mode),
                  child: Text(_s.webBackupApplyTheme),
                ),
            ],
            if (smart != null) ...[
              const SizedBox(height: 16),
              Text(_s.webBackupSavedSmart),
              Text(
                _s.webBackupSmartDefault(
                  ((smart['default'] as JsonObject?)?['mode'] ?? 'None')
                      .toString(),
                ),
              ),
              _section(
                'smart',
                _s.webBackupSessionSettings,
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
                _s.webBackupLearnedHistory,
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
                              _s.webBackupGuideDetails(
                                (guide['locale']).toString(),
                                (guide['fingerprint'] as String).substring(
                                  0,
                                  10,
                                ),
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
                'affirmations',
                _s.webBackupAffirmations,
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
                      subtitle: Text(_s.webBackupSavedWebsiteFavorite),
                    ),
                ],
                custom.length + favorites.difference(customIds).length,
              ),
            if (flags.isNotEmpty)
              _section(
                'flags',
                _s.webBackupFlaggedSessions,
                () => [
                  for (final row in flags)
                    ListTile(
                      title: Text(_label(row['subject'])),
                      subtitle: Text(
                        row['kind'] == 'favorite'
                            ? _s.detailFavorite
                            : _s.webBackupToDo,
                      ),
                    ),
                ],
                flags.length,
              ),
            if (routine.isNotEmpty)
              _section(
                'routine',
                _s.webBackupRoutineCues,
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
                            ? _s.webBackupHistoricalHumanPlus
                            : row['kind'] == 'function'
                            ? _label(row['subject'])
                            : _s.webBackupCustomCue,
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
