// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n/strings.dart';
import 'about.dart';
import 'app_identity.dart';
import 'desktop_file_selector.dart';
import 'export_location.dart';
import 'native_backup_android_io.dart';
import 'native_backup_archive.dart';
import 'native_backup_desktop_io.dart';
import 'native_backup_export.dart';
import 'native_backup_import.dart';
import 'native_backup_plan.dart';
import 'native_backup_preparation.dart';
import 'native_backup_selection.dart';
import 'native_backup_selective_stage.dart';
import 'portable_store_access.dart';
import 'reminder_platform.dart';
import 'listening_help.dart';

typedef NativeBackupSelection = ({File file, String name, bool disposable});

class NativeBackupPage extends StatefulWidget {
  const NativeBackupPage({
    super.key,
    required this.root,
    required this.onRestored,
    this.pick,
    this.save,
    this.playbackBusy,
    this.preparation,
  });

  final Directory root;
  final Future<void> Function() onRestored;
  final Future<NativeBackupSelection?> Function()? pick;
  final Future<String?> Function(PreparedNativeBackup)? save;
  final bool Function()? playbackBusy;
  final NativeBackupPreparation? preparation;

  @override
  State<NativeBackupPage> createState() => _NativeBackupPageState();
}

class _NativeBackupPageState extends State<NativeBackupPage> {
  static const _fileType = XTypeGroup(
    label: 'OCF app backup',
    extensions: ['ocfbackup'],
  );

  PreparedNativeBackup? _export;
  Set<BackupCategory>? _exportCategories;
  late final _job =
      widget.preparation ?? NativeBackupPreparation(target: widget.root);
  String? _status;
  String? _busy;
  bool _canCancel = false;
  bool _cancelled = false;
  bool _notifyWhenReady = false;

  AndroidNativeBackupDocuments get _android =>
      AndroidNativeBackupDocuments(widget.root);

  Future<Directory> _workParent({bool export = false}) async {
    final root = Directory(await widget.root.resolveSymbolicLinks());
    final kind = export && Platform.isAndroid ? 'exports' : 'work';
    var folder = root;
    for (final name in ['native-backup', kind]) {
      folder = Directory('${folder.path}/$name');
      final type = await FileSystemEntity.type(folder.path, followLinks: false);
      if (type == FileSystemEntityType.notFound) await folder.create();
      if (await folder.resolveSymbolicLinks() != folder.path ||
          await FileSystemEntity.type(folder.path, followLinks: false) !=
              FileSystemEntityType.directory) {
        throw const FormatException('Private backup storage is unavailable.');
      }
    }
    return folder;
  }

  Future<void> _run(
    String label,
    Future<void> Function() action, {
    bool canCancel = false,
  }) async {
    if (_busy != null) return;
    setState(() {
      _busy = label;
      _status = null;
      _canCancel = canCancel;
      _cancelled = false;
    });
    try {
      await action();
    } on NativeBackupCancelled {
      _status = 'Backup operation cancelled.';
    } on PortableStoreBusy {
      _status = 'Local data is busy. Finish the other change and try again.';
    } on FormatException catch (error) {
      _status = error.message;
    } on PlatformException catch (error) {
      _status = error.message ?? 'The document picker could not finish.';
    } catch (_) {
      _status = 'Could not complete the backup operation. Check available storage and try again.';
    } finally {
      _busy = null;
      if (mounted) setState(() {});
    }
  }

  void _checkCancel() {
    if (_cancelled || !mounted) throw const NativeBackupCancelled();
  }

  Future<NativeBackupSelection?> _pick() async {
    final result = await desktopFileSelector().openFile(
      acceptedTypeGroups: const [_fileType],
    );
    return result == null
        ? null
        : (file: File(result.path), name: result.name, disposable: false);
  }

  Future<String?> _save(PreparedNativeBackup backup) async {
    final date = DateTime.now().toIso8601String().substring(0, 10);
    final name = _exportCategories == null
        ? 'OCF-backup-$date.ocfbackup'
        : 'OCF-selected-backup-$date.ocfbackup';
    if (Platform.isAndroid) return _android.save(backup, name: name);
    final initial = await ExportLocation(widget.root)
        .desktopInitial(createDefault: true);
    final result = await desktopFileSelector().getSaveLocation(
      acceptedTypeGroups: const [_fileType],
      options: SaveDialogOptions(
        suggestedName: name,
        initialDirectory: initial,
      ),
    );
    if (result == null) return null;
    final saved = await saveNativeBackupDesktop(
      backup: backup,
      destination: File(result.path),
    );
    return saved.uri.pathSegments.last;
  }

  Future<void> _clearReviews() async {
    final export = _export;
    _export = null;
    _exportCategories = null;
    await export?.dispose();
    final hadReview = _job.review != null;
    await _job.discardReview();
    if (hadReview && Platform.isAndroid) {
      await NativeReminderPlatform.clearRestoreReviewReady();
    }
  }

  Future<void> _prepare({Set<BackupCategory>? categories}) =>
      _run('Preparing and verifying your backup', () async {
        await _clearReviews();
        final work = await _workParent(export: true);
        final prepared = await prepareNativeBackup(
          source: widget.root,
          workParent: work,
          categories: categories,
          cancelled: () => _cancelled || !mounted,
        );
        if (!mounted || _cancelled) {
          await prepared.dispose();
          _checkCancel();
        }
        _export = prepared;
        _exportCategories = categories;
      }, canCancel: true);

  Future<void> _savePrepared(PreparedNativeBackup backup) =>
      _run('Saving and verifying your backup', () async {
        final name = await (widget.save ?? _save)(backup);
        if (name == null) {
          _status = 'Save cancelled. You can choose another location.';
          return;
        }
        await _clearReviews();
        _status = 'Saved and verified $name.';
      });

  Future<void> _prepareSelection() async {
    final choice = await showDialog<Set<BackupCategory>>(
      context: context,
      builder: (_) => const _BackupCategoryDialog(export: true),
    );
    if (!mounted || choice == null) return;
    await _prepare(categories: choice);
  }

  Future<void> _openSelection() async {
    final choice = await showDialog<Set<BackupCategory>>(
      context: context,
      builder: (_) => const _BackupCategoryDialog(),
    );
    if (!mounted || choice == null) return;
    await _open(categories: choice);
  }

  Future<void> _open({Set<BackupCategory>? categories}) => _run(
    'Opening backup',
    () async {
      await _clearReviews();
      if (widget.pick == null && Platform.isAndroid) {
        Future<void> Function()? notifyWhenReady;
        if (_notifyWhenReady) {
          try {
            if (await const NativeReminderPlatform().requestNotifications()) {
              notifyWhenReady = NativeReminderPlatform.postRestoreReviewReady;
            }
          } catch (_) {
            // A notification is optional; opening the backup still works.
          }
        }
        if (!mounted) return;
        _notifyWhenReady = false;
        final stream = await _android.pickStream(selective: categories != null);
        if (stream == null) {
          _status = 'Open cancelled.';
          return;
        }
        try {
          if (!mounted) return;
          if (categories == null) {
            await _job.prepareForward(
              readNext: stream.read,
              name: stream.name,
              notifyWhenReady: notifyWhenReady,
              workParent: _workParent,
            );
          } else {
            var firstRead = true;
            await _job.prepareSelection(
              withReader: (consume) async {
                if (!firstRead) await stream.reopen();
                firstRead = false;
                return consume(stream.read);
              },
              categories: categories,
              maxStagedBytes: stream.maxStagedBytes,
              name: stream.name,
              notifyWhenReady: notifyWhenReady,
              workParent: _workParent,
            );
          }
        } finally {
          await stream.close();
        }
        return;
      }
      final result = await (widget.pick ?? _pick)();
      if (result == null) {
        _status = 'Open cancelled.';
        return;
      }
      try {
        if (!mounted) return;
        if (!result.name.toLowerCase().endsWith('.ocfbackup')) {
          throw const FormatException('Choose an OCF app backup (.ocfbackup).');
        }
        if (categories == null) {
          await _job.prepare(
            archive: result.file,
            name: result.name,
            workParent: _workParent,
          );
        } else {
          await _job.prepareSelection(
            archive: result.file,
            categories: categories,
            name: result.name,
            workParent: _workParent,
          );
        }
      } finally {
        if (result.disposable) await result.file.delete();
      }
    },
  );

  Future<void> _restoreReviewed(
    PreparedNativeRestore review,
  ) => _run('Restoring reviewed data', () async {
    if (widget.playbackBusy?.call() ?? false) {
      _status = 'Stop playback before restoring an app backup.';
      return;
    }
    final changes = await review.apply();
    if (Platform.isAndroid)
      unawaited(NativeReminderPlatform.clearRestoreReviewReady());
    _job.takeReview();
    try {
      await review.dispose();
      await widget.onRestored();
    } catch (_) {
      _status = 'Backup restored. Reopen OCF to refresh the restored data.';
      return;
    }
    final records = changes.website?.added ?? 0;
    final added = [
      if (changes.files > 0)
        '${changes.files} ${changes.files == 1 ? 'file' : 'files'}',
      if (changes.takes > 0)
        '${changes.takes} reusable voice ${changes.takes == 1 ? 'take' : 'takes'}',
      if (records > 0)
        '$records library ${records == 1 ? 'record' : 'records'}',
    ];
    _status = added.isEmpty
        ? 'Restore finished. No new items were added.'
        : 'Restore finished. Added ${added.join(', ')}.';
  });

  @override
  void initState() {
    super.initState();
    _job.addListener(_jobChanged);
    if (_job.retainReady) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_resumeSavedReview());
      });
    }
  }

  Future<void> _resumeSavedReview() =>
      _run('Opening saved backup review', () async {
        await _job.reopen(_workParent);
        if (Platform.isAndroid && _job.review != null) {
          await NativeReminderPlatform.clearRestoreReviewReady();
        }
      });

  void _jobChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _cancelled = true;
    _job.removeListener(_jobChanged);
    if (widget.preparation == null) {
      unawaited(_job.close().catchError((Object _) {}));
    }
    unawaited(_export?.dispose().catchError((Object _) {}));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = _job.progress;
    final busy = _job.running
        ? switch (_job.phase) {
            SelectiveBackupPhase.checkingBackup => 'Checking backup',
            SelectiveBackupPhase.preparingSelectedItems =>
              progress?.verified == true
                  ? 'Reviewing local changes'
                  : 'Preparing selected items',
            null =>
              progress?.verified == true
                  ? 'Reviewing local changes'
                  : 'Checking backup and reviewing changes',
          }
        : _busy;
    final restore = _job.review;
    // Verified archive bytes are not the same as a completed restore review.
    final fraction =
        progress != null && !progress.verified && progress.totalBytes > 0
        ? progress.copiedBytes / progress.totalBytes
        : null;
    return PopScope(
      canPop: busy == null || (_job.running && widget.preparation != null),
      child: Scaffold(
        appBar: AppBar(
          title: Text(ocfStrings(context).backupRestore),
          actions: const [AppHelpButton(AppHelpTopic.appBackup)],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Keep a backup outside the app before uninstalling or switching between the preview and store versions. The backup can contain personal voice clips, sessions, settings, and practice data. It does not include downloaded official audio.',
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: busy == null && restore == null ? _prepare : null,
                child: const Text('Prepare an app backup'),
              ),
              OutlinedButton(
                onPressed: busy == null && restore == null
                    ? _prepareSelection
                    : null,
                child: const Text('Choose what to back up'),
              ),
              OutlinedButton(
                onPressed: busy == null && restore == null && !_job.pending
                    ? () => _open()
                    : null,
                child: const Text('Open an app backup'),
              ),
              OutlinedButton(
                onPressed: busy == null && restore == null && !_job.pending
                    ? _openSelection
                    : null,
                child: const Text('Choose what to restore'),
              ),
              if (Platform.isAndroid &&
                  _job.retainReady &&
                  restore == null &&
                  !_job.pending)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Notify when the next backup can be reviewed',
                  ),
                  subtitle: const Text(
                    'Optional. The alert contains no backup details. If Android stops the app before preparation finishes, reopen the backup to retry.',
                  ),
                  value: _notifyWhenReady,
                  onChanged: busy == null
                      ? (value) => setState(() => _notifyWhenReady = value)
                      : null,
                ),
              if (_job.pending && restore == null) ...[
                OutlinedButton(
                  onPressed: busy == null ? _resumeSavedReview : null,
                  child: const Text('Recheck saved backup'),
                ),
                TextButton(
                  onPressed: busy == null
                      ? () => _run('Discarding saved backup review', () async {
                          await _job.discardPending(_workParent);
                          if (Platform.isAndroid) {
                            await NativeReminderPlatform.clearRestoreReviewReady();
                          }
                        })
                      : null,
                  child: const Text('Discard saved backup review'),
                ),
              ],
              if (busy != null) ...[
                LinearProgressIndicator(value: fraction, semanticsLabel: busy),
                Text(busy, semanticsLabel: busy),
                if (_job.running)
                  TextButton(
                    onPressed: _job.cancelling ? null : _job.cancel,
                    child: const Text('Cancel preparation'),
                  )
                else if (_canCancel)
                  TextButton(
                    onPressed: _cancelled
                        ? null
                        : () => setState(() => _cancelled = true),
                    child: const Text('Cancel preparation'),
                  ),
              ],
              if (_export case final backup?) ...[
                const SizedBox(height: 12),
                Text(
                  'Ready to save: ${backup.sessions} sessions and ${backup.reusableTakes} reusable voice takes.',
                ),
                if (_exportCategories case final categories?)
                  Text(
                    'Included categories: ${categories.map(_backupCategoryLabel).join(', ')}.',
                  ),
                if (_exportCategories?.contains(BackupCategory.sessions) ==
                    true)
                  const Text(
                    'The backup may include recordings used by these sessions.',
                  ),
                if (backup.unresolvedMedia != 0)
                  Text(
                    '${backup.unresolvedMedia} media references could not be included.',
                  ),
                FilledButton(
                  onPressed: busy == null ? () => _savePrepared(backup) : null,
                  child: const Text('Save backup as…'),
                ),
              ],
              if (restore != null) ...[
                const SizedBox(height: 12),
                Text(
                  'Review: ${_job.reviewName}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const Text(
                  'Existing conflicting files and recordings will be kept. Only reviewed additions and compatible records are restored.',
                ),
                Text(
                  '${restore.sessions} sessions in the backup · ${restore.reusableTakes} new reusable voice takes',
                ),
                Text(
                  '${restore.groups.where((group) => group.disposition == BackupRestoreDisposition.keepExisting).length} conflicting file groups and ${restore.conflictingTakes} conflicting takes kept as-is',
                ),
                if (restore.unresolvedMedia != 0)
                  Text(
                    '${restore.unresolvedMedia} media references still need their source files.',
                  ),
                if (restore.websiteCounts case final counts?)
                  Text(
                    'Library records: ${counts.added} new, ${counts.duplicates} already present, ${counts.conflicts} conflicting.',
                  ),
                FilledButton(
                  onPressed: busy == null
                      ? () => _restoreReviewed(restore)
                      : null,
                  child: const Text('Restore reviewed data'),
                ),
              ],
              if (_export != null || restore != null)
                TextButton(
                  onPressed: busy == null
                      ? () => _run('Closing backup review', _clearReviews)
                      : null,
                  child: const Text('Discard backup review'),
                ),
              if ((_status ?? _job.failure) case final status?)
                Semantics(liveRegion: true, child: Text(status)),
            ],
          ),
        ),
      ),
    );
  }
}

String _backupCategoryLabel(BackupCategory category) => switch (category) {
  BackupCategory.voice => 'Reusable voice takes',
  BackupCategory.affirmations => 'Affirmations and favorites',
  BackupCategory.learned => 'Learned progress',
  BackupCategory.sessions => 'Saved sessions and their audio',
  BackupCategory.settings => 'Appearance and Smart Play settings',
};

/// Batch-select before opening a file, so Android can size selected staging
/// without trying to reserve space for an entire unselected archive.
class _BackupCategoryDialog extends StatefulWidget {
  const _BackupCategoryDialog({this.export = false});
  final bool export;

  @override
  State<_BackupCategoryDialog> createState() => _BackupCategoryDialogState();
}

class _BackupCategoryDialogState extends State<_BackupCategoryDialog> {
  final _selected = <BackupCategory>{};

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.export ? 'Choose what to back up' : 'Choose what to restore',
    ),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.export
              ? 'Only selected items go in this backup. Saved sessions include the recordings they use when available, even if reusable voice takes are unchecked.'
              : 'We’ll check the backup first. Existing items are kept. Nothing is restored until you confirm.',
        ),

        for (final category in BackupCategory.values)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _selected.contains(category),
            title: Text(_backupCategoryLabel(category)),
            onChanged: (checked) => setState(() {
              if (checked == true) {
                _selected.add(category);
              } else {
                _selected.remove(category);
              }
            }),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(ocfStrings(context).cancel),
      ),
      FilledButton(
        onPressed: _selected.isEmpty
            ? null
            : () =>
                  Navigator.of(context).pop(Set<BackupCategory>.of(_selected)),
        child: Text(
          widget.export ? 'Prepare selected backup' : 'Choose backup file',
        ),
      ),
    ],
  );
}

/// Read-only recovery guidance. Do not offer reset or restore into a folder
/// whose state could not be verified.
class BackupRecoveryBlockedPage extends StatelessWidget {
  const BackupRecoveryBlockedPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text(ocfAppName)),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Semantics(
                header: true,
                liveRegion: true,
                child: Text(
                  'Interrupted backup restore',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'OCF could not safely finish recovering an interrupted restore, so it did not open your library.',
              ),
              const SizedBox(height: 12),
              const Text(
                'Do not uninstall OCF, clear app data, or delete the backup. If your app data is on a disconnected drive, reconnect it and reopen OCF. If this persists, keep the data folder and external backup as they are.',
              ),
              const SizedBox(height: 24),
              const AppBuildInfoCard(),
            ],
          ),
        ),
      ),
    ),
  );
}
