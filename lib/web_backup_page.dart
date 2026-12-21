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
import 'l10n/app_localizations.dart';
import 'l10n/practice_surface_copy.dart';
import 'l10n/strings.dart';

Future<WebBackup?> pickWebBackup({
  String fileType = 'OCF website backups',
}) async {
  if (Platform.isAndroid) {
    final bytes = await ManagedLibrary.channel.invokeMethod<Uint8List>(
      'pickWebBackup',
    );
    return bytes == null ? null : WebBackup.parse(utf8.decode(bytes));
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
  bool _busy = false;
  bool _replace = false;
  String Function(AppLocalizations)? _status;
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
      _status = (copy) => copy.webBackupInvalid;
    } on PlatformException catch (error) {
      _status = (copy) => copy.localeName == 'en' && error.message != null
          ? error.message!
          : copy.webBackupPickerFailed;
    } catch (_) {
      _status = (copy) => copy.webBackupActionFailed;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _choose() => _run(() async {
    _preview = null;
    _replace = false;
    final backup =
        await (widget.pick?.call() ??
            pickWebBackup(fileType: ocfStrings(context).webBackupFileType));
    if (backup != null) _preview = await widget.store.preview(backup);
  });

  Future<void> _confirm(WebImportPreview preview) => _run(() async {
    await widget.store.apply(preview, replace: _replace);
    _preview = null;
    _saved = await widget.store.load();
    _status = (copy) => copy.webBackupSaved;
  });

  List<JsonObject> _rows(String key) =>
      (_saved[key] as List? ?? []).cast<JsonObject>();
  static String _label(AppLocalizations copy, Object? subject) =>
      switch (subject) {
        'preparation:human-plus' => copy.webBackupHumanPlusPrep,
        'preparation:ocf' => copy.webBackupOcfPrep,
        _ => subject?.toString() ?? copy.webBackupUnknown,
      };

  static String _affirmationCategory(AppLocalizations copy, JsonObject row) {
    final id = row['category'] as String;
    return PracticeSurfaceCopy(copy).category(id, id);
  }

  static ThemeMode? _mode(Object? name) => switch (name) {
    'system' => ThemeMode.system,
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => null,
  };

  // Preferences retain their recorded identifiers. Localize display only and
  // preserve the already-approved English view (where it shows the raw names).
  static String _themeLabel(AppLocalizations copy, Object? name) =>
      copy.localeName == 'en'
      ? name.toString()
      : switch (name) {
          'system' => copy.systemTheme,
          'light' => copy.lightTheme,
          'dark' => copy.darkTheme,
          'black' => copy.webBackupBlack,
          _ => name.toString(),
        };

  static String _smartMode(AppLocalizations copy, Object? mode) => mode == null
      ? copy.webBackupNone
      : copy.localeName == 'en'
      ? mode.toString()
      : switch (mode) {
          'standard' => copy.webBackupStandard,
          'full' => copy.webBackupFull,
          'experienced' => copy.webBackupExperienced,
          'advanced' => copy.webBackupAdvanced,
          _ => mode.toString(),
        };

  Widget _section(
    AppLocalizations copy,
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
              ? copy.webBackupHide(name, '$count')
              : copy.webBackupShow(name, '$count'),
        ),
      ),
      if (_show == key) ...contents(),
    ],
  );

  static String _scopeLabel(AppLocalizations copy, WebBackupScope scope) =>
      switch (scope) {
        WebBackupScope.privateLibrary => copy.webBackupScopeLibrary,
        WebBackupScope.siteSettings => copy.webBackupScopeSite,
        WebBackupScope.smartPlay => copy.webBackupScopeSmart,
        WebBackupScope.unified => copy.webBackupScopeUnified,
      };

  static String _counts(AppLocalizations copy, ImportCounts counts) =>
      copy.webBackupCounts(
        '${counts.added}',
        '${counts.duplicates}',
        '${counts.conflicts}',
      );

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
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
        title: Text(copy.webBackupTitle),
        actions: const [AppHelpButton(AppHelpTopic.websiteBackup)],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(copy.webBackupIntro),
            FilledButton(
              onPressed: _busy ? null : _choose,
              child: Text(copy.webBackupChoose),
            ),
            if (_busy)
              LinearProgressIndicator(semanticsLabel: copy.webBackupChecking),
            if (_status case final status?)
              Semantics(liveRegion: true, child: Text(status(copy))),
            if (preview != null) ...[
              const SizedBox(height: 12),
              Text(
                _scopeLabel(copy, preview.scope),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(_counts(copy, preview.counts)),
              if (unified)
                for (final section in sectionCounts.entries)
                  Text(
                    '${_scopeLabel(copy, section.key)}: ${_counts(copy, section.value)}',
                  ),
              if (hasLibrary) Text(copy.webBackupLibraryReview),
              if (hasSite) Text(copy.webBackupSiteReview),
              if (hasSmart) Text(copy.webBackupSmartReview),
              if (settingsConflict)
                CheckboxListTile(
                  value: _replace,
                  title: Text(copy.webBackupReplace),
                  subtitle: Text(copy.webBackupReplaceHelp),
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => _replace = value == true),
                ),
              FilledButton(
                onPressed: _busy ? null : () => _confirm(preview),
                child: Text(copy.webBackupConfirm),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _preview = null;
                        _replace = false;
                      }),
                child: Text(copy.webBackupCancel),
              ),
            ],
            if (_saved.isNotEmpty && _preview == null)
              Text(copy.webBackupSummary),
            if (site != null) ...[
              const SizedBox(height: 16),
              Text(
                copy.webBackupSavedSettings,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                copy.webBackupSavedPreferences(
                  _themeLabel(copy, site['theme']),
                  copy.localeName != 'en' && site['edition'] == 'latest'
                      ? copy.webBackupLatest
                      : '${site['edition']}',
                  '${site['format']}',
                ),
              ),
              if (mode == null)
                Text(copy.webBackupThemeUnavailable)
              else
                OutlinedButton(
                  onPressed: widget.applyTheme == null || _busy
                      ? null
                      : () => widget.applyTheme!(mode),
                  child: Text(copy.webBackupUseTheme),
                ),
            ],
            if (smart != null) ...[
              const SizedBox(height: 16),
              Text(copy.webBackupSavedSmart),
              Text(
                copy.webBackupDefault(
                  _smartMode(copy, (smart['default'] as JsonObject?)?['mode']),
                ),
              ),
              _section(
                copy,
                'smart',
                copy.webBackupSessionSettings,
                () => [
                  for (final row in (smart['sessions'] as JsonObject).entries)
                    ListTile(
                      title: Text(row.key.toString()),
                      subtitle: Text(
                        _smartMode(copy, (row.value as JsonObject)['mode']),
                      ),
                    ),
                ],
                (smart['sessions'] as JsonObject).length,
              ),
            ],
            if (records.isNotEmpty)
              _section(
                copy,
                'learned',
                copy.webBackupLearned,
                () => [
                  for (final row in records)
                    ListTile(
                      title: Text(_label(copy, row['subject'])),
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
                              copy.webBackupGuideReference(
                                '${guide['locale']}',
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
                copy,
                'affirmations',
                copy.webBackupAffirmations,
                () => [
                  for (final row in custom)
                    ListTile(
                      title: SelectableText(row['text'] as String),
                      subtitle: Text(
                        '${_affirmationCategory(copy, row)}${favorites.contains(row['id']) ? ' · ${copy.webBackupFavorite}' : ''}',
                      ),
                    ),
                  for (final id in favorites.difference(customIds))
                    ListTile(
                      title: Text(id.toString()),
                      subtitle: Text(copy.webBackupSavedFavorite),
                    ),
                ],
                custom.length + favorites.difference(customIds).length,
              ),
            if (flags.isNotEmpty)
              _section(
                copy,
                'flags',
                copy.webBackupFlags,
                () => [
                  for (final row in flags)
                    ListTile(
                      title: Text(_label(copy, row['subject'])),
                      subtitle: Text(
                        row['kind'] == 'favorite'
                            ? copy.webBackupFavorite
                            : copy.webBackupTodo,
                      ),
                    ),
                ],
                flags.length,
              ),
            if (routine.isNotEmpty)
              _section(
                copy,
                'routine',
                copy.webBackupRoutine,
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
                            ? copy.webBackupHistorical
                            : row['kind'] == 'function'
                            ? _label(copy, row['subject'])
                            : copy.webBackupCustomCue,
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
