// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'l10n/strings.dart';
import 'about.dart';
import 'app_identity.dart';
import 'desktop_file_selector.dart';
import 'export_location.dart';
import 'native_backup_android_io.dart';
import 'native_backup_apple_io.dart';
import 'native_backup_archive.dart';
import 'audio_sources/private_picker.dart';
import 'audio_sources/source_backup_copy.dart';
import 'audio_sources/source_backup_payload.dart';
import 'native_backup_desktop_io.dart';
import 'native_backup_export.dart';
import 'native_backup_import.dart';
import 'native_backup_plan.dart';
import 'native_backup_preparation.dart';
import 'native_backup_selection.dart';
import 'native_backup_space.dart';
import 'native_backup_selective_stage.dart';
import 'portable_store_access.dart';
import 'reminder_backup_payload.dart';
import 'reminder_platform.dart';
import 'reminder_schedule.dart';
import 'reminder_settings_page.dart';
import 'listening_help.dart';

typedef _BackupCopy = String Function(AppLocalizations messages);

String _backupSpaceCopy(
  AppLocalizations copy,
  NativeBackupSpaceException error,
) => switch (error.issue) {
  NativeBackupSpaceIssue.intake => copy.backupPrepareSpaceLow,
  NativeBackupSpaceIssue.selectedLimit => copy.backupSelectedSpaceLimit,
  NativeBackupSpaceIssue.intakeUnavailable => copy.backupPrepareSpaceUnavailable,
  NativeBackupSpaceIssue.selectedUnavailable =>
    copy.backupPrepareSelectedSpaceUnavailable,
  NativeBackupSpaceIssue.reviewUnavailable => copy.backupRestoreSpaceUnavailable,
  NativeBackupSpaceIssue.restore => copy.backupRestoreSpaceRetry(error.extraMiB!),
};

class _NativeBackupInputError implements Exception {
  const _NativeBackupInputError(this.copy);
  final _BackupCopy copy;
}

typedef NativeBackupSelection = ({File file, String name, bool disposable});

typedef NativeBackupSaveReceipt = ({String name, String? location});

typedef NativeBackupDestination = ({
  Future<NativeBackupSaveReceipt?> Function(PreparedNativeBackup) write,
  Future<void> Function() close,
});

class NativeBackupPage extends StatefulWidget {
  const NativeBackupPage({
    super.key,
    required this.root,
    required this.onRestored,
    this.pick,
    this.chooseDestination,
    this.availableRestoreBytes,
    this.appleDocuments,
    this.lastSaved,
    this.onSaved,
    this.playbackBusy,
    this.preparation,
  });

  final Directory root;
  final Future<void> Function() onRestored;
  final Future<NativeBackupSelection?> Function()? pick;
  final Future<NativeBackupDestination?> Function(String)? chooseDestination;
  final Future<int> Function()? availableRestoreBytes;
  final AppleNativeBackupDocuments? appleDocuments;
  final NativeBackupSaveReceipt? lastSaved;
  final void Function(NativeBackupSaveReceipt)? onSaved;
  final bool Function()? playbackBusy;
  final NativeBackupPreparation? preparation;

  @override
  State<NativeBackupPage> createState() => _NativeBackupPageState();
}

class _NativeBackupPageState extends State<NativeBackupPage> {
  XTypeGroup get _fileType => XTypeGroup(
    label: ocfStrings(context).backupFileType,
    extensions: ['ocfbackup'],
  );

  PreparedNativeBackup? _export;
  Set<BackupCategory>? _exportCategories;
  bool _remindersReady = false;
  bool _sourcesReady = false;
  late final _job =
      widget.preparation ?? NativeBackupPreparation(target: widget.root);
  late NativeBackupSaveReceipt? _lastSaved = widget.lastSaved;
  _BackupCopy? _status;
  _BackupCopy? _busy;
  bool _canCancel = false;
  bool _cancelled = false;
  bool _notifyWhenReady = false;
  BackupExportProgress? _exportProgress;

  AndroidNativeBackupDocuments get _android =>
      AndroidNativeBackupDocuments(widget.root);
  AppleNativeBackupDocuments? get _apple => widget.appleDocuments ??
      (AppleNativeBackupDocuments.available ? AppleNativeBackupDocuments(widget.root) : null);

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
        throw _NativeBackupInputError(
          (messages) => messages.backupPrivateStorage,
        );
      }
    }
    return folder;
  }

  Future<void> _run(
    _BackupCopy label,
    Future<void> Function() action, {
    bool canCancel = false,
  }) async {
    if (_busy != null) return;
    setState(() {
      _busy = label;
      _status = null;
      _canCancel = canCancel;
      _cancelled = false;
      _exportProgress = null;
    });
    try {
      await action();
    } on NativeBackupCancelled {
      _status = (messages) => messages.backupOperationCancelled;
    } on PortableStoreBusy {
      _status = (messages) => messages.backupLocalBusy;
    } on _NativeBackupInputError catch (error) {
      _status = error.copy;
    } on NativeBackupSpaceException catch (error) {
      _status = (copy) => _backupSpaceCopy(copy, error);
    } on FormatException catch (error) {
      if (_apple != null && error.message == 'The selected backup files exceed the staging limit.') {
        _status = (messages) => messages.backupPrepareSpaceLow;
        return;
      }
      final message = error.message;
      _status = (copy) => message == 'The saved backup could not be verified. Do not use it to migrate.'
          ? copy.backupSaveUnverified
          : copy.localeName == 'en' ? message : copy.maintenanceBackupInvalid;
    } on PlatformException catch (error) {
      final message = error.message;
      _status = (copy) => error.code == 'backup_unverified'
          ? copy.backupSaveUnverified
          : error.code == 'backup_space'
          ? copy.backupPrepareSpaceLow
          : copy.localeName == 'en' && message != null
          ? message
          : copy.backupPickerFailed;
    } catch (_) {
      _status = (messages) => messages.backupOperationFailed;
    } finally {
      _busy = null;
      _exportProgress = null;
      if (mounted) setState(() {});
    }
  }

  void _checkCancel() {
    if (_cancelled || !mounted) throw const NativeBackupCancelled();
  }

  Future<NativeBackupSelection?> _pick(XTypeGroup type) async {
    final result = await desktopFileSelector().openFile(
      acceptedTypeGroups: [type],
    );
    return result == null
        ? null
        : (file: File(result.path), name: result.name, disposable: false);
  }

  Future<NativeBackupDestination?> _chooseDestination(String name) async {
    final apple = _apple;
    if (apple != null) {
      // iOS exports an already prepared private file. Cancellation is
      // represented by a null receipt after preparation, not a saved backup.
      return (write: (PreparedNativeBackup backup) => apple.save(backup,name), close: () async {});
    }
    if (Platform.isAndroid) {
      final target = await _android.chooseDestination(name);
      if (target == null) return null;
      return (write: target.write, close: target.close);
    }
    final type = _fileType;
    final initial = await ExportLocation(widget.root).desktopInitial();
    if (!mounted) throw const NativeBackupCancelled();
    final result = await desktopFileSelector().getSaveLocation(
      acceptedTypeGroups: [type],
      options: SaveDialogOptions(
        suggestedName: name,
        initialDirectory: initial,
      ),
    );
    if (result == null) return null;
    final file = await checkNativeBackupDesktopDestination(File(result.path));
    return (
      write: (PreparedNativeBackup backup) async {
        final saved = await saveNativeBackupDesktop(
          backup: backup,
          destination: file,
        );
        return (name: saved.uri.pathSegments.last, location: saved.parent.path);
      },
      close: () async {},
    );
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

  Future<void> _prepare({Set<BackupCategory>? categories}) => _run(
    (messages) => messages.backupChoosingDestination,
    () async {
      final capturedAt = DateTime.now();
      final suggested = nativeBackupFilename(
        capturedAt,
        selective: categories != null,
      );
      final target = await (widget.chooseDestination ?? _chooseDestination)(
        suggested,
      );
      if (target == null) {
        _status = (messages) => messages.backupSaveCancelled;
        return;
      }
      PreparedNativeBackup? prepared;
      try {
        _checkCancel();
        String? sourcesPassword;
        if (privateSourcePickerEnabled &&
            (categories == null || categories.contains(BackupCategory.settings)) &&
            await privateSourceBackupAvailable()) {
          if (!mounted) return;
          sourcesPassword = await promptSourceBackupPassword(context,creating:true);
          if (sourcesPassword == null) {
            _status = (messages) => messages.backupSaveCancelled;
            return;
          }
        }
        await _clearReviews();
        _checkCancel();
        setState(() {
          _busy = (messages) => messages.backupPreparing;
          _canCancel = true;
        });
        prepared = await prepareNativeBackup(
          source: widget.root,
          workParent: await _workParent(export: true),
          capturedAt: capturedAt,
          categories: categories,
          captureReminders: NativeReminderPlatform.available ? _captureReminders : null,
          captureSources: sourcesPassword == null ? null : () => capturePrivateSourceBackup(sourcesPassword!),
          maxStagedBytes: await _apple?.exportBudget(),
          cancelled: () => _cancelled || !mounted,
          onProgress: (event) {
            if (mounted && !_cancelled) setState(() => _exportProgress = event);
          },
        );
        _checkCancel();
        setState(() {
          _busy = (messages) => messages.backupSaving;
          _exportProgress = null;
          _canCancel = false;
        });
        final saved = await target.write(prepared);
        if (saved == null) {
          _status = (messages) => messages.backupSaveCancelled;
          return;
        }
        _export = prepared;
        _exportCategories = categories;
        _lastSaved = saved;
        widget.onSaved?.call(saved);
      } finally {
        try {
          await prepared?.dispose();
        } finally {
          await target.close();
        }
      }
    },
  );

  Future<ReminderBackupPayload?> _captureReminders() async {
    final rules = await LocalReminderRules(widget.root).load();
    if (rules.isEmpty) return null;
    String? tone;
    for (final rule in rules) {
      if (rule.action == ReminderAction.bedtime &&
          isCustomBedtimeSound(rule.toneId))
        tone = rule.toneId;
    }
    final sound = tone == null
        ? null
        : await const NativeReminderPlatform().readBedtimeSoundForBackup(tone);
    return ReminderBackupPayload.create(rules, sound: sound);
  }

  Future<void> _prepareSelection() async {
    final choice = await showDialog<Set<BackupCategory>>(
      context: context,
      builder: (_) => const _BackupCategoryDialog(export: true),
    );
    if (!mounted || choice == null) return;
    await _prepare(
      categories: selectsFullPortableBackup(choice) ? null : choice,
    );
  }

  Future<void> _openSelection() async {
    final choice = await showDialog<Set<BackupCategory>>(
      context: context,
      builder: (_) => const _BackupCategoryDialog(),
    );
    if (!mounted || choice == null) return;
    await _open(categories: selectsFullPortableBackup(choice) ? null : choice);
  }

  Future<void> _open({Set<BackupCategory>? categories}) => _run(
    (messages) => messages.backupOpening,
    () async {
      final type = _fileType;
      await _clearReviews();
      if (widget.pick == null && (Platform.isAndroid || _apple != null)) {
        Future<void> Function()? notifyWhenReady;
        if (Platform.isAndroid && _notifyWhenReady) {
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
        final apple = _apple;
        final stream = apple != null
            ? await apple.pickStream(selective: categories != null)
            : await _android.pickStream(selective: categories != null);
        if (stream == null) {
          _status = (messages) => messages.backupOpenCancelled;
          return;
        }
        try {
          if (!mounted) return;
          if (categories == null) {
            await _job.prepareForward(
              readNext: stream.read,
              maxStagedBytes: stream.maxStagedBytes,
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
      final result = await (widget.pick ?? () => _pick(type))();
      if (result == null) {
        _status = (messages) => messages.backupOpenCancelled;
        return;
      }
      try {
        if (!mounted) return;
        if (!result.name.toLowerCase().endsWith('.ocfbackup')) {
          throw _NativeBackupInputError(
            (messages) => messages.backupChooseFileType,
          );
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

  File get _pendingSources=>File('${widget.root.path}/${SourceBackupPayload.archivePath}');
  Future<void> _refreshPendingSources() async {
    final exists=privateSourcePickerEnabled&&await FileSystemEntity.type(_pendingSources.path,followLinks:false)==FileSystemEntityType.file;
    if(mounted)setState(()=>_sourcesReady=exists);
  }
  Future<void> _unlockSources() async {
    if(_busy!=null||!privateSourcePickerEnabled)return;
    final password=await promptSourceBackupPassword(context,creating:false);
    if(password==null||!mounted)return;
    final copy=sourceBackupCopy(context);
    await _run((_)=>copy.unlock,()async{
      try{
        if(await FileSystemEntity.type(_pendingSources.path,followLinks:false)!=FileSystemEntityType.file ||
            await _pendingSources.length()>SourceBackupPayload.maxBytes)throw const FormatException('Invalid encrypted source backup.');
        final original=SourceBackupPayload.validate(await _pendingSources.readAsBytes());
        await restorePrivateSourceBackup(original,password);
        // Preserve the pending ciphertext if its reviewed bytes changed.
        if(await FileSystemEntity.type(_pendingSources.path,followLinks:false)!=FileSystemEntityType.file ||
            await _pendingSources.length()!=original.length)
          throw const FormatException('Pending source backup changed.');
        final current=await _pendingSources.readAsBytes();
        if(current.length!=original.length)throw const FormatException('Pending source backup changed.');
        for(var i=0;i<original.length;i++){
          if(current[i]!=original[i])throw const FormatException('Pending source backup changed.');
        }
        await _pendingSources.delete();
        if(mounted)setState(()=>_sourcesReady=false);
        _status=(_)=>copy.restored;
      }catch(_){_status=(_)=>copy.invalid;}
    });
  }

  Future<void> _restoreReviewed(PreparedNativeRestore review) =>
      _run((messages) => messages.backupRestoring, () async {
        if (widget.playbackBusy?.call() ?? false) {
          _status = (messages) => messages.backupStopPlayback;
          return;
        }
        final remindersIncluded = review.groups.any(
          (group) =>
              group.id == ReminderBackupPayload.archivePath &&
              group.disposition != BackupRestoreDisposition.keepExisting,
        );
        final changes = await review.apply(
          availableBytes: widget.availableRestoreBytes ?? _apple?.availableRestoreBytes ??
              (Platform.isAndroid ? _android.availableRestoreBytes : null),
        );
        _remindersReady = remindersIncluded && NativeReminderPlatform.available;
        await _refreshPendingSources();
        if (Platform.isAndroid)
          unawaited(NativeReminderPlatform.clearRestoreReviewReady());
        _job.takeReview();
        try {
          await review.dispose();
          await widget.onRestored();
        } catch (_) {
          _status = (messages) => messages.backupReopenAfterRestore;
          return;
        }
        final records = changes.website?.added ?? 0;
        _status = (messages) {
          final added = [
            if (changes.files > 0) messages.backupRestoredFiles(changes.files),
            if (changes.takes > 0) messages.backupRestoredTakes(changes.takes),
            if (records > 0) messages.backupRestoredRecords(records),
          ];
          return added.isEmpty
              ? messages.backupRestoredNoAdditions
              : messages.backupRestoredAdditions(added.join(', '));
        };
      });

  @override
  void initState() {
    super.initState();
    _job.addListener(_jobChanged);
    if(privateSourcePickerEnabled)unawaited(_refreshPendingSources());
    if (_job.retainReady) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_resumeSavedReview());
      });
    }
  }

  Future<void> _resumeSavedReview() =>
      _run((messages) => messages.backupOpeningSavedReview, () async {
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

  String? _preparationFailure(AppLocalizations copy) {
    if (copy.localeName == 'en') return _job.failure;
    return switch (_job.failureKind) {
      NativeBackupPreparationFailure.cancelled => copy.backupOperationCancelled,
      NativeBackupPreparationFailure.busy => copy.backupLocalBusy,
      NativeBackupPreparationFailure.invalid => copy.maintenanceBackupInvalid,
      NativeBackupPreparationFailure.unavailable => copy.backupOperationFailed,
      NativeBackupPreparationFailure.space =>
        _backupSpaceCopy(copy, _job.spaceFailure!),
      null => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final messages = ocfStrings(context);
    final progress = _job.progress;
    final busy = _job.running
        ? switch (_job.phase) {
            SelectiveBackupPhase.checkingBackup => messages.backupChecking,
            SelectiveBackupPhase.preparingSelectedItems =>
              progress?.verified == true
                  ? messages.backupReviewingLocalChanges
                  : messages.backupPreparingSelected,
            null =>
              progress?.verified == true
                  ? messages.backupReviewingLocalChanges
                  : messages.backupCheckingChanges,
          }
        : switch (_exportProgress?.phase) {
            BackupExportPhase.capturing => messages.backupExportCopying,
            BackupExportPhase.writing => messages.backupExportBuilding,
            BackupExportPhase.verifying => messages.backupExportVerifying,
            BackupExportPhase.reviewing => messages.backupExportReviewing,
            null => _busy?.call(messages),
          };
    final restore = _job.review;
    // Verified archive bytes are not the same as a completed restore review.
    final exportProgress = _exportProgress;
    final fraction = exportProgress != null
        ? (exportProgress.total > 0 &&
                  exportProgress.completed < exportProgress.total
              ? exportProgress.completed / exportProgress.total
              : null)
        : (progress != null && !progress.verified && progress.totalBytes > 0
              ? progress.copiedBytes / progress.totalBytes
              : null);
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
              Text(messages.backupCareNote),
              const SizedBox(height: 12),
              Semantics(
                header: true,
                child: Text(messages.backupExportSection),
              ),
              FilledButton(
                onPressed: busy == null && restore == null
                    ? _prepareSelection
                    : null,
                child: Text(messages.backupPrepare),
              ),
              if (_lastSaved case final saved?)
                Semantics(
                  liveRegion: true,
                  child: SelectableText(
                    saved.location == null
                        ? messages.backupSaved(saved.name)
                        : messages.backupSavedAt(saved.name, saved.location!),
                  ),
                ),
              const SizedBox(height: 14),
              Semantics(
                header: true,
                child: Text(messages.backupRestoreSection),
              ),
              OutlinedButton(
                onPressed: busy == null && restore == null && !_job.pending
                    ? () => _open()
                    : null,
                child: Text(messages.backupOpen),
              ),
              OutlinedButton(
                onPressed: busy == null && restore == null && !_job.pending
                    ? _openSelection
                    : null,
                child: Text(messages.backupSelectRestore),
              ),
              if (Platform.isAndroid &&
                  _job.retainReady &&
                  restore == null &&
                  !_job.pending)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(messages.backupNotifyReview),
                  subtitle: Text(messages.backupNotifyReviewHelp),
                  value: _notifyWhenReady,
                  onChanged: busy == null
                      ? (value) => setState(() => _notifyWhenReady = value)
                      : null,
                ),
              if (_job.pending && restore == null) ...[
                OutlinedButton(
                  onPressed: busy == null ? _resumeSavedReview : null,
                  child: Text(messages.backupRecheck),
                ),
                TextButton(
                  onPressed: busy == null
                      ? () => _run(
                          (messages) => messages.backupDiscardingSavedReview,
                          () async {
                            await _job.discardPending(_workParent);
                            if (Platform.isAndroid) {
                              await NativeReminderPlatform.clearRestoreReviewReady();
                            }
                          },
                        )
                      : null,
                  child: Text(messages.backupDiscardSavedReview),
                ),
              ],
              if (busy != null) ...[
                LinearProgressIndicator(value: fraction, semanticsLabel: busy),
                Text(busy, semanticsLabel: busy),
                if (_job.running)
                  TextButton(
                    onPressed: _job.cancelling ? null : _job.cancel,
                    child: Text(messages.backupCancelPreparation),
                  )
                else if (_canCancel)
                  TextButton(
                    onPressed: _cancelled
                        ? null
                        : () => setState(() => _cancelled = true),
                    child: Text(messages.backupCancelPreparation),
                  ),
              ],
              if (_export case final backup?) ...[
                const SizedBox(height: 12),
                Text(
                  messages.backupSavedSummary(
                    backup.sessions,
                    backup.reusableTakes,
                  ),
                ),
                Text(
                  messages.backupSelectedCategories(
                    BackupCategory.values
                        .where(
                          (_exportCategories ?? BackupCategory.values.toSet())
                              .contains,
                        )
                        .map(
                          (category) =>
                              _backupCategoryLabel(messages, category),
                        )
                        .join(', '),
                  ),
                ),
                if (_exportCategories == null) Text(messages.backupFullScope),
                if (_exportCategories == null ||
                    _exportCategories!.contains(BackupCategory.settings))
                  Text(
                    backup.settings.isEmpty
                        ? messages.backupSettingsEmpty
                        : messages.backupSettingsSavedScope(
                            backup.settings
                                .map(
                                  (setting) => switch (setting) {
                                    BackupPortableSetting.appearance =>
                                      messages.backupPortableAppearance,
                                    BackupPortableSetting.smartPlay =>
                                      messages.backupPortableSmartPlay,
                                    BackupPortableSetting.website =>
                                      messages.backupPortableWebsite,
                                    BackupPortableSetting.welcome =>
                                      messages.backupPortableWelcome,
                                  },
                                )
                                .join(', '),
                          ),
                  )
                else
                  Text(messages.backupSettingsNotSelected),
                if (_exportCategories?.contains(BackupCategory.sessions) ==
                    true)
                  Text(messages.backupSessionsAudio),
                if (backup.unresolvedMedia != 0)
                  Text(messages.backupMediaNotIncluded(backup.unresolvedMedia)),
              ],
              if (privateSourcePickerEnabled && _sourcesReady && restore == null) ...[
                Text(sourceBackupCopy(context).pending),
                OutlinedButton(onPressed: busy == null ? _unlockSources : null,
                  child: Text(sourceBackupCopy(context).unlock)),
              ],
              if (_remindersReady && restore == null) ...[
                Text(messages.reminderBackupPending),
                OutlinedButton(
                  onPressed: busy == null
                      ? () async {
                          await Navigator.of(context).push<void>(
                            MaterialPageRoute(
                              builder: (_) => ReminderSettingsPage(
                                store: LocalReminderRules(widget.root),
                                platform: NativeReminderPlatform(
                                  noticeLocale: Localizations.localeOf(context).toLanguageTag(),
                                  reminderRoot: widget.root,
                                ),
                              ),
                            ),
                          );
                          if (mounted) setState(() => _remindersReady = false);
                        }
                      : null,
                  child: Text(messages.reminderBackupReview),
                ),
              ],
              if (restore != null) ...[
                const SizedBox(height: 12),
                Text(
                  messages.backupReviewName('${_job.reviewName}'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(messages.backupConflictHelp),
                Text(
                  messages.backupReviewCounts(
                    restore.sessions,
                    restore.reusableTakes,
                  ),
                ),
                Text(
                  messages.backupReviewConflicts(
                    restore.groups
                        .where(
                          (group) =>
                              group.disposition ==
                              BackupRestoreDisposition.keepExisting,
                        )
                        .length,
                    restore.conflictingTakes,
                  ),
                ),
                if (restore.unresolvedMedia != 0)
                  Text(
                    messages.backupReviewMediaNeeded(restore.unresolvedMedia),
                  ),
                if (restore.websiteCounts case final counts?)
                  Text(
                    messages.backupReviewLibraryCounts(
                      counts.added,
                      counts.duplicates,
                      counts.conflicts,
                    ),
                  ),
                FilledButton(
                  onPressed: busy == null
                      ? () => _restoreReviewed(restore)
                      : null,
                  child: Text(messages.backupRestoreReviewed),
                ),
              ],
              if (_export != null || restore != null)
                TextButton(
                  onPressed: busy == null
                      ? () => _run(
                          (messages) => messages.backupClosingReview,
                          _clearReviews,
                        )
                      : null,
                  child: Text(messages.backupDiscardReview),
                ),
              if ((_status?.call(messages) ?? _preparationFailure(messages))
                  case final status?)
                Semantics(liveRegion: true, child: Text(status)),
            ],
          ),
        ),
      ),
    );
  }
}

String _backupCategoryLabel(
  AppLocalizations messages,
  BackupCategory category,
) => switch (category) {
  BackupCategory.voice => messages.backupCategoryVoice,
  BackupCategory.affirmations => messages.backupCategoryAffirmations,
  BackupCategory.learned => messages.backupCategoryLearned,
  BackupCategory.sessions => messages.backupCategorySessions,
  BackupCategory.settings => messages.backupCategorySettings,
  BackupCategory.reminders => messages.backupCategoryReminders,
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
  late final _selected = <BackupCategory>{
    if (widget.export) ...BackupCategory.values,
  };
  AppLocalizations get _messages => ocfStrings(context);

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.export
          ? _messages.backupSelectExport
          : _messages.backupSelectRestore,
    ),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.export
              ? _messages.backupExportSelectionHelp
              : _messages.backupRestoreSelectionHelp,
        ),

        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: selectsFullPortableBackup(_selected),
          title: Text(_messages.backupAllPortable),
          subtitle: Text(
            widget.export
                ? _messages.backupFullScope
                : _messages.backupRestoreFullScope,
          ),
          onChanged: (checked) => setState(() {
            _selected.clear();
            if (checked == true) _selected.addAll(BackupCategory.values);
          }),
        ),
        if(widget.export&&privateSourcePickerEnabled)
          Text(sourceBackupCopy(context).included),
        for (final category in BackupCategory.values)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _selected.contains(category),
            title: Text(_backupCategoryLabel(_messages, category)),
            subtitle: widget.export && category == BackupCategory.settings
                ? Text(_messages.backupSettingsScope)
                : null,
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
        child: Text(_messages.cancel),
      ),
      FilledButton(
        onPressed: _selected.isEmpty
            ? null
            : () =>
                  Navigator.of(context).pop(Set<BackupCategory>.of(_selected)),
        child: Text(
          widget.export
              ? _messages.backupChooseDestination
              : _messages.backupChooseFile,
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
                  ocfStrings(context).backupInterruptedTitle,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              const SizedBox(height: 12),
              Text(ocfStrings(context).backupInterruptedHelp),
              const SizedBox(height: 12),
              Text(ocfStrings(context).backupInterruptedPreserve),
              const SizedBox(height: 24),
              const AppBuildInfoCard(),
            ],
          ),
        ),
      ),
    ),
  );
}
