// SPDX-License-Identifier: Apache-2.0
import 'l10n/app_localizations.dart';
import 'l10n/app_localizations_en.dart';
import 'l10n/strings.dart';

import 'dart:async';
import 'dart:io';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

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
  AppLocalizations _s = AppLocalizationsEn();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _s = ocfStrings(context);
  }

  static const _fileType = XTypeGroup(
    label: 'OCF app backup',
    extensions: ['ocfbackup'],
  );

  PreparedNativeBackup? _export;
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
        throw NativeBackupInputException(
          NativeBackupIssue.privateStorageUnavailable,
        );
      }
    }
    return folder;
  }

  String _issueText(NativeBackupIssue issue) => switch (issue) {
    NativeBackupIssue.privateStorageUnavailable =>
      _s.backupPrivateStorageUnavailable,
    NativeBackupIssue.chooseOcfFile => _s.backupChooseOcfFile,
    NativeBackupIssue.priorReviewPending => _s.backupPriorReviewPending,
    NativeBackupIssue.interrupted => _s.backupPreparationInterrupted,
    NativeBackupIssue.failed => _s.backupPreparationFailed,
  };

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
      _status = _s.nativeBackupCancelled;
    } on PortableStoreBusy {
      _status = _s.nativeBackupDataBusy;
    } on NativeBackupInputException catch (error) {
      _status = _issueText(error.issue);
    } on FormatException catch (error) {
      _status = error.message;
    } on PlatformException catch (error) {
      _status = error.message ?? _s.nativeBackupPickerFailed;
    } catch (_) {
      _status = _s.nativeBackupOperationFailed;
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
    final name = 'OCF-backup-$date.ocfbackup';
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
    await export?.dispose();
    final hadReview = _job.review != null;
    await _job.discardReview();
    if (hadReview && Platform.isAndroid) {
      await NativeReminderPlatform.clearRestoreReviewReady();
    }
  }

  Future<void> _prepare() => _run(_s.nativeBackupPreparing, () async {
    await _clearReviews();
    final work = await _workParent(export: true);
    final prepared = await prepareNativeBackup(
      source: widget.root,
      workParent: work,
      cancelled: () => _cancelled || !mounted,
    );
    if (!mounted || _cancelled) {
      await prepared.dispose();
      _checkCancel();
    }
    _export = prepared;
  }, canCancel: true);

  Future<void> _savePrepared(PreparedNativeBackup backup) =>
      _run(_s.nativeBackupSaving, () async {
        final name = await (widget.save ?? _save)(backup);
        if (name == null) {
          _status = _s.nativeBackupSaveCanceled;
          return;
        }
        await _clearReviews();
        _status = _s.nativeBackupSaved(name);
      });

  Future<void> _open() => _run(_s.nativeBackupOpening, () async {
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
      final stream = await _android.pickStream();
      if (stream == null) {
        _status = _s.nativeBackupOpenCanceled;
        return;
      }
      try {
        if (!mounted) return;
        await _job.prepareForward(
          readNext: stream.read,
          name: stream.name,
          notifyWhenReady: notifyWhenReady,
          workParent: _workParent,
        );
      } finally {
        await stream.close();
      }
      return;
    }
    final result = await (widget.pick ?? _pick)();
    if (result == null) {
      _status = _s.nativeBackupOpenCanceled;
      return;
    }
    try {
      if (!mounted) return;
      if (!result.name.toLowerCase().endsWith('.ocfbackup')) {
        throw NativeBackupInputException(NativeBackupIssue.chooseOcfFile);
      }
      await _job.prepare(
        archive: result.file,
        name: result.name,
        workParent: _workParent,
      );
    } finally {
      if (result.disposable) await result.file.delete();
    }
  });

  Future<void> _restoreReviewed(PreparedNativeRestore review) =>
      _run(_s.nativeBackupRestoring, () async {
        if (widget.playbackBusy?.call() ?? false) {
          _status = _s.nativeBackupRestorePlayback;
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
          _status = _s.nativeBackupRestoreReopen;
          return;
        }
        _status = _s.nativeBackupRestoreFinished(
          (changes.files).toString(),
          (changes.takes).toString(),
        );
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
      _run(_s.nativeBackupOpeningReview, () async {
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
        ? (progress?.verified == true
              ? _s.nativeBackupReviewingChanges
              : _s.nativeBackupCheckingChanges)
        : _busy;
    final restore = _job.review;
    final failureIssue = _job.failureIssue;
    final failure = failureIssue == null
        ? _job.failure
        : _issueText(failureIssue);
    // Verified archive bytes are not the same as a completed restore review.
    final fraction =
        progress != null && !progress.verified && progress.totalBytes > 0
        ? progress.copiedBytes / progress.totalBytes
        : null;
    return PopScope(
      canPop: busy == null || (_job.running && widget.preparation != null),
      child: Scaffold(
        appBar: AppBar(
          title: Text(_s.backupRestore),
          actions: const [AppHelpButton(AppHelpTopic.appBackup)],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(_s.nativeBackupGuidance),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: busy == null && restore == null ? _prepare : null,
                child: Text(_s.nativeBackupPrepare),
              ),
              OutlinedButton(
                onPressed: busy == null && restore == null && !_job.pending
                    ? _open
                    : null,
                child: Text(_s.nativeBackupOpen),
              ),
              if (Platform.isAndroid &&
                  _job.retainReady &&
                  restore == null &&
                  !_job.pending)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(_s.nativeBackupNotify),
                  subtitle: Text(_s.nativeBackupNotifyHelp),
                  value: _notifyWhenReady,
                  onChanged: busy == null
                      ? (value) => setState(() => _notifyWhenReady = value)
                      : null,
                ),
              if (_job.pending && restore == null) ...[
                OutlinedButton(
                  onPressed: busy == null ? _resumeSavedReview : null,
                  child: Text(_s.nativeBackupRecheck),
                ),
                TextButton(
                  onPressed: busy == null
                      ? () => _run(_s.nativeBackupDiscardSavedProgress, () async {
                          await _job.discardPending(_workParent);
                          if (Platform.isAndroid) {
                            await NativeReminderPlatform.clearRestoreReviewReady();
                          }
                        })
                      : null,
                  child: Text(_s.nativeBackupDiscardSaved),
                ),
              ],
              if (busy != null) ...[
                LinearProgressIndicator(value: fraction, semanticsLabel: busy),
                Text(busy, semanticsLabel: busy),
                if (_job.running)
                  TextButton(
                    onPressed: _job.cancelling ? null : _job.cancel,
                    child: Text(_s.nativeBackupCancelPreparation),
                  )
                else if (_canCancel)
                  TextButton(
                    onPressed: _cancelled
                        ? null
                        : () => setState(() => _cancelled = true),
                    child: Text(_s.nativeBackupCancelPreparation),
                  ),
              ],
              if (_export case final backup?) ...[
                const SizedBox(height: 12),
                Text(
                  _s.nativeBackupReadyToSave(
                    (backup.sessions).toString(),
                    (backup.reusableTakes).toString(),
                  ),
                ),
                if (backup.unresolvedMedia != 0)
                  Text(
                    _s.nativeBackupUnresolvedExport(
                      (backup.unresolvedMedia).toString(),
                    ),
                  ),
                FilledButton(
                  onPressed: busy == null ? () => _savePrepared(backup) : null,
                  child: Text(_s.nativeBackupSaveAs),
                ),
              ],
              if (restore != null) ...[
                const SizedBox(height: 12),
                Text(
                  _s.nativeBackupReview((_job.reviewName).toString()),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(_s.nativeBackupConflictPreservation),
                Text(
                  _s.nativeBackupRestoreSummary(
                    (restore.sessions).toString(),
                    (restore.reusableTakes).toString(),
                  ),
                ),
                Text(
                  _s.nativeBackupRestoreConflict(
                    (restore.groups
                            .where(
                              (group) =>
                                  group.disposition ==
                                  BackupRestoreDisposition.keepExisting,
                            )
                            .length)
                        .toString(),
                    (restore.conflictingTakes).toString(),
                  ),
                ),
                if (restore.unresolvedMedia != 0)
                  Text(
                    _s.nativeBackupUnresolvedRestore(
                      (restore.unresolvedMedia).toString(),
                    ),
                  ),
                if (restore.websiteCounts case final counts?)
                  Text(
                    _s.nativeBackupLibraryCounts(
                      (counts.added).toString(),
                      (counts.duplicates).toString(),
                      (counts.conflicts).toString(),
                    ),
                  ),
                FilledButton(
                  onPressed: busy == null
                      ? () => _restoreReviewed(restore)
                      : null,
                  child: Text(_s.nativeBackupRestore),
                ),
              ],
              if (_export != null || restore != null)
                TextButton(
                  onPressed: busy == null
                      ? () => _run(_s.nativeBackupClosingReview, _clearReviews)
                      : null,
                  child: Text(_s.nativeBackupDiscardReview),
                ),
              if ((_status ?? failure) case final status?)
                Semantics(liveRegion: true, child: Text(status)),
            ],
          ),
        ),
      ),
    );
  }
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
                  ocfStrings(context).nativeBackupRecoveryTitle,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              const SizedBox(height: 12),
              Text(ocfStrings(context).nativeBackupRecoveryBlocked),
              const SizedBox(height: 12),
              Text(ocfStrings(context).nativeBackupRecoverySafety),
              const SizedBox(height: 24),
              const AppBuildInfoCard(),
            ],
          ),
        ),
      ),
    ),
  );
}
