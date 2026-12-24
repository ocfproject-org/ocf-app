// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'native_backup_archive.dart';
import 'native_backup_import.dart';
import 'native_backup_ready_receipt.dart';
import 'native_backup_selection.dart';
import 'native_backup_selective_stage.dart';
import 'native_backup_space.dart';
import 'portable_store_access.dart';

enum NativeBackupPreparationFailure { cancelled, busy, invalid, unavailable, space }

/// Owns one restore preparation and its review independently of any route.
/// Retained mode can reopen a verified stage. It never applies data.
final class NativeBackupPreparation extends ChangeNotifier {
  NativeBackupPreparation({required this.target, this.retainReady = false});

  final Directory target;
  final bool retainReady;
  bool _pending = false;
  bool _running = false;
  bool _cancelled = false;
  bool _closed = false;
  PreparedNativeRestore? _review;
  NativeBackupReadProgress? _progress;
  SelectiveBackupPhase? _phase;
  String? _reviewName;
  String? _failure;
  NativeBackupPreparationFailure? _failureKind;
  NativeBackupSpaceException? _spaceFailure;

  bool get running => _running;
  bool get cancelling => _running && _cancelled;
  NativeBackupReadProgress? get progress => _progress;
  SelectiveBackupPhase? get phase => _phase;
  PreparedNativeRestore? get review => _review;
  String? get reviewName => _reviewName;
  String? get failure => _failure;
  NativeBackupPreparationFailure? get failureKind => _failureKind;
  NativeBackupSpaceException? get spaceFailure => _spaceFailure;
  bool get pending => _pending;

  void _publish() {
    if (!_closed) notifyListeners();
  }

  Future<void> prepare({
    required File archive,
    String? name,
    Future<void> Function()? notifyWhenReady,
    required Future<Directory> Function() workParent,
  }) => _run(
    name,
    (cancelled, progress) => _prepareNew(
      workParent,
      (work, onStage, _) => prepareNativeRestore(
        archive: archive,
        target: target,
        workParent: work,
        cancelled: cancelled,
        onArchiveProgress: progress,
        onStage: onStage,
      ),
    ),
    fallbackName: 'Selected backup',
    notifyWhenReady: notifyWhenReady,
  );

  Future<void> prepareForward({
    required Future<Uint8List> Function(int maximum) readNext,
    int? maxStagedBytes,
    String? name,
    Future<void> Function()? notifyWhenReady,
    required Future<Directory> Function() workParent,
  }) => _run(
    name,
    (cancelled, progress) => _prepareNew(
      workParent,
      (work, onStage, _) => prepareNativeRestoreForward(
        readNext: readNext,
        maxStagedBytes: maxStagedBytes,
        target: target,
        workParent: work,
        cancelled: cancelled,
        onArchiveProgress: progress,
        onStage: onStage,
      ),
    ),
    fallbackName: 'Selected backup',
    notifyWhenReady: notifyWhenReady,
  );

  Future<void> prepareSelection({
    required Set<BackupCategory> categories,
    required Future<Directory> Function() workParent,
    File? archive,
    SelectiveBackupReadSession? withReader,
    int? maxStagedBytes,
    String? name,
    Future<void> Function()? notifyWhenReady,
  }) {
    if ((archive == null) == (withReader == null)) {
      throw ArgumentError('Select one backup source.');
    }
    final choices = Set<BackupCategory>.unmodifiable(categories);
    return _run(
      name,
      (cancelled, progress) =>
          _prepareNew(workParent, (work, onStage, onMetadataRetired) {
            void report(SelectiveBackupProgress event) {
              _phase = event.phase;
              progress(event.scan);
            }

            return archive != null
                ? prepareSelectedNativeRestore(
                    archive: archive,
                    target: target,
                    workParent: work,
                    categories: choices,
                    maxStagedBytes: maxStagedBytes,
                    cancelled: cancelled,
                    onArchiveProgress: report,
                    onStage: onStage,
                    onMetadataRetired: onMetadataRetired,
                  )
                : prepareSelectedNativeRestoreForward(
                    withReader: withReader!,
                    target: target,
                    workParent: work,
                    categories: choices,
                    maxStagedBytes: maxStagedBytes,
                    cancelled: cancelled,
                    onArchiveProgress: report,
                    onStage: onStage,
                    onMetadataRetired: onMetadataRetired,
                  );
          }),
      fallbackName: 'Selected backup',
      notifyWhenReady: notifyWhenReady,
      initialPhase: SelectiveBackupPhase.checkingBackup,
    );
  }

  Future<PreparedNativeRestore> _prepareNew(
    Future<Directory> Function() workParent,
    Future<PreparedNativeRestore> Function(
      Directory,
      Future<void> Function(Directory)? onStage,
      Future<void> Function()? onMetadataRetired,
    )
    prepare,
  ) async {
    final work = await workParent();
    final receipt = NativeBackupReadyReceipt(work);
    if (retainReady && await receipt.hasPending()) {
      _pending = true;
      throw const FormatException(
        'Review or discard the previous backup first.',
      );
    }
    if (retainReady) await receipt.recoverInterruptedIntake();
    var intakeStarted = false;
    try {
      final review = await prepare(
        work,
        retainReady
            ? (stage) async {
                await receipt.beginIntake(stage);
                intakeStarted = true;
              }
            : null,
        retainReady
            ? () async {
                await receipt.finishIntake();
                intakeStarted = false;
              }
            : null,
      );
      if (retainReady && !_closed && !_cancelled) {
        try {
          await review.retainForReopen(receipt);
        } catch (_) {
          await review.dispose();
          rethrow;
        }
      }
      return review;
    } finally {
      if (intakeStarted) {
        try {
          await receipt.finishIntake();
        } on FileSystemException {
          // The ready marker takes priority on reopen if removal failed.
        }
      }
    }
  }

  Future<void> reopen(Future<Directory> Function() workParent) {
    if (!retainReady || _closed || _running || _review != null) {
      return Future.value();
    }
    return _run(
      null,
      (cancelled, _) async {
        final receipt = NativeBackupReadyReceipt(await workParent());
        final interrupted = await receipt.recoverInterruptedIntake();
        _pending = await receipt.hasPending();
        if (!_pending && interrupted) {
          throw const FormatException(
            'Backup preparation was interrupted. Open the original backup to try again. No changes were restored.',
          );
        }
        if (!_pending) return null;
        return reopenNativeRestore(
          receipt: receipt,
          target: target,
          cancelled: cancelled,
        );
      },
      keepOnCancel: true,
      fallbackName: 'Saved backup',
    );
  }

  Future<void> discardPending(Future<Directory> Function() workParent) async {
    if (_closed || _running || _review != null) throw const PortableStoreBusy();
    await (NativeBackupReadyReceipt(await workParent())).discardPending();
    _pending = false;
    _failure = null;
    _failureKind = null;
    _spaceFailure = null;
    _publish();
  }

  Future<void> _run(
    String? name,
    Future<PreparedNativeRestore?> Function(
      bool Function() cancelled,
      void Function(NativeBackupReadProgress) progress,
    )
    prepare, {
    bool keepOnCancel = false,
    Future<void> Function()? notifyWhenReady,
    required String fallbackName,
    SelectiveBackupPhase? initialPhase,
  }) async {
    if (_closed || _running || _review != null) {
      throw const PortableStoreBusy();
    }
    _running = true;
    _cancelled = false;
    _progress = null;
    _phase = initialPhase;
    _failure = null;
    _failureKind = null;
    _spaceFailure = null;
    _publish();
    try {
      final review = await prepare(() => _closed || _cancelled, (event) {
        if (_closed || _cancelled) return;
        _progress = event;
        _publish();
      });
      if (_closed || _cancelled) {
        if (keepOnCancel) {
          await review?.release();
        } else {
          await review?.dispose();
        }
        throw const NativeBackupCancelled();
      }
      _review = review;
      if (review != null) _pending = false;
      _reviewName = review == null ? null : name ?? fallbackName;
    } catch (error) {
      _failureKind = switch (error) {
        NativeBackupCancelled() => NativeBackupPreparationFailure.cancelled,
        PortableStoreBusy() => NativeBackupPreparationFailure.busy,
        NativeBackupSpaceException() => NativeBackupPreparationFailure.space,
        FormatException() => NativeBackupPreparationFailure.invalid,
        _ => NativeBackupPreparationFailure.unavailable,
      };
      _spaceFailure = error is NativeBackupSpaceException ? error : null;
      _failure = switch (error) {
        NativeBackupCancelled() => 'Backup operation cancelled.',
        PortableStoreBusy() =>
          'Local data is busy. Finish the other change and try again.',
        FormatException() => error.message,
        _ =>
          'Could not check that backup. Check available storage and try again.',
      };
      rethrow;
    } finally {
      _running = false;
      _progress = null;
      _phase = null;
      _publish();
    }
    // Only a new retained review can opt in, never a recheck/cancel.
    // Alert transport cannot turn a valid review into a failed restore.
    if (retainReady && !_closed && _review != null && notifyWhenReady != null) {
      try {
        await notifyWhenReady();
      } catch (_) {
        // The ready review remains available from Settings.
      }
    }
  }

  void cancel() {
    if (_closed || !_running || _cancelled) return;
    _cancelled = true;
    _publish();
  }

  /// Transfers ownership to the explicit foreground apply/review flow.
  PreparedNativeRestore? takeReview() {
    if (_closed || _running) return null;
    final review = _review;
    _review = null;
    _reviewName = null;
    _failure = null;
    _failureKind = null;
    _spaceFailure = null;
    _publish();
    return review;
  }

  Future<void> discardReview() async {
    if (_running) throw const PortableStoreBusy();
    final review = _review;
    await review?.dispose();
    takeReview();
  }

  /// The owning app scope, not an observing page, calls this on shutdown.
  Future<void> close() async {
    if (_closed) return;
    final review = _review;
    _closed = true;
    _review = null;
    super.dispose();
    await review?.release();
  }
}
