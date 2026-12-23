// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'l10n/strings.dart';
import 'local_storage.dart';
import 'media.dart';
import 'official.dart';

typedef _SaveKey = ({
  String root,
  String asset,
  OfficialRecordingFormat format,
});

class _SaveRequest {
  _SaveRequest(this.key, this.root, this.offer, this.format, this.createTransfer, this.copy);
  final _SaveKey key;
  final Directory root;
  final OfficialAudio offer;
  final OfficialRecordingFormat format;
  final OfficialTransfer Function() createTransfer;
  final AppLocalizations copy;
  final done = Completer<bool>();
}

/// Explicit offline saves belong to the app, not the page that requested them.
class OfficialSaveDownload extends ChangeNotifier {
  OfficialSaveDownload({bool? android, this.onCompleted})
    : _android = android ?? Platform.isAndroid;

  final void Function(String Function(AppLocalizations))? onCompleted;

  final bool _android;
  OfficialTransfer? _transfer;
  bool _disposed = false;
  AppLocalizations? _notificationCopy;
  VoidCallback? _refreshAndroidCopy;

  void updateNotificationCopy(AppLocalizations copy) {
    if (_disposed || _notificationCopy?.localeName == copy.localeName) return;
    _notificationCopy = copy;
    _refreshAndroidCopy?.call();
  }

  bool _draining = false;
  String? _handoffToken;
  final _queue = <_SaveKey, _SaveRequest>{};
  _SaveRequest? _active;
  int completedRevision = 0;
  int get waitingCount => _queue.length;
  _SaveKey _key(Directory root, OfficialAudio offer, OfficialRecordingFormat format) =>
      (root: root.absolute.path, asset: offer.encoding(format)?.assetId ?? offer.assetId, format: format);

  bool isRequested(Directory root, OfficialAudio offer, OfficialRecordingFormat format) {
    final key = _key(root, offer, format);
    return key == _active?.key || _queue.containsKey(key);
  }

  bool isWaiting(Directory root, OfficialAudio offer, OfficialRecordingFormat format) =>
      _queue.containsKey(_key(root, offer, format));

  String? title;
  double? progress;
  String Function(AppLocalizations)? status;
  bool get busy => _draining;

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  void cancel() => _transfer?.cancel();

  void dismiss() {
    if (busy) return;
    title = null;
    status = null;
    _changed();
  }

  Future<bool> save(
    Directory root,
    OfficialAudio offer,
    OfficialRecordingFormat format,
    OfficialTransfer Function() createTransfer,
    AppLocalizations copy,
  ) {
    if (_disposed) return Future.value(false);
    final key = _key(root, offer, format);
    if (_active?.key == key) return _active!.done.future;
    if (_queue[key] case final pending?) return pending.done.future;
    final request = _SaveRequest(key, root, offer, format, createTransfer, copy);
    _queue[key] = request;
    if (_draining) {
      _changed();
    } else {
      _draining = true;
      unawaited(_drain());
    }
    return request.done.future;
  }

  Future<void> _drain() async {
    try {
      // Retain the storage cleanup interlock even while moving between jobs.
      await officialCacheAccess.use(() async {
        while (!_disposed && _queue.isNotEmpty) {
          final request = _queue.remove(_queue.keys.first)!;
          _active = request;
          var saved = false;
          try {
            saved = await _run(request);
          } catch (_) {
            title = request.offer.title;
            status = (copy) => copy.officialStatusReleaseFailed;
          } finally {
            _active = null;
            completedRevision++;
            request.done.complete(saved);
            _changed();
          }
        }
      });
    } on FormatException {
      // Refuse rather than writing into storage while cleanup owns it.
      title = _queue.values.firstOrNull?.offer.title;
      status = (copy) => copy.officialStatusReleaseFailed;
      final pending = _queue.values.toList();
      _queue.clear();
      for (final request in pending) {
        request.done.complete(false);
      }
    } finally {
      final held = _handoffToken;
      _handoffToken = null;
      if (!_disposed && _queue.isNotEmpty) {
        // A save could arrive while CacheAccess is releasing the batch.
        unawaited(_drain());
      } else {
        _draining = false;
        _changed();
      }
      if (held != null) await _stopNotice(held);
    }
  }

  Future<void> _stopNotice(String? token) async {
    if (token == null) return;
    try {
      await ManagedLibrary.channel.invokeMethod<void>(
        'stopOfficialPackDownloadService', {'token': token},
      );
    } catch (_) {
      // The foreground service may already have stopped.
    }
  }

  Future<bool> _run(_SaveRequest request) async {
    final _SaveRequest(:root, :offer, :format, :createTransfer, :copy) = request;
    final transfer = createTransfer();
    _transfer = transfer;
    title = offer.title;
    progress = null;
    status = (copy) => copy.officialStatusCheckRelease(format.label);
    _changed();
    String? token;
    Timer? monitor;
    bool interrupted = false, checking = false;
    bool transferred = false;
    String Function(AppLocalizations)? completion;
    Future<bool> running(String token) async =>
        await ManagedLibrary.channel.invokeMethod<bool>(
          'officialPackDownloadServiceRunning', {'token': token},
        ) ?? false;
    Future<void> publish() async {
      final value = token;
      if (value == null || transfer.cancelled || _disposed ||
          !identical(_transfer, transfer)) return;
      final notificationCopy = _notificationCopy ?? copy;
      try {
        await ManagedLibrary.channel.invokeMethod<void>(
          'progressOfficialPackDownloadService',
          {
            'token': value,
            'status': status?.call(notificationCopy) ?? '',
            'percent': progress == null || progress == 1
                ? null : (progress! * 100).round(),
          },
        );
      } catch (_) {
        // A stopped service is handled by the monitor.
      }
    }

    _refreshAndroidCopy = () => unawaited(publish());
    try {
      if (_android) {
        try {
          final startingCopy = _notificationCopy ?? copy;
          token = await ManagedLibrary.channel.invokeMethod<String>(
            'startOfficialPackDownloadService',
            {'title': offer.title, 'status': status?.call(startingCopy)},
          );
          if ((_notificationCopy ?? copy).localeName != startingCopy.localeName) {
            unawaited(publish());
          }
          if (_disposed) transfer.cancel();
          final value = token;
          if (value != null) {
            // The foreground service starts asynchronously; don't interrupt
            // because Android has not run its initial callback yet.
            monitor = Timer.periodic(const Duration(seconds: 4), (_) async {
              if (checking || !identical(_transfer, transfer) ||
                  transfer.cancelled) return;
              checking = true;
              try {
                if (await running(value)) return;
              } catch (_) {
                // Losing the service is equivalent to an interruption.
              } finally {
                checking = false;
              }
              if (identical(_transfer, transfer)) {
                interrupted = true;
                transfer.cancel();
              }
            });
          }
        } catch (_) {
          // Foreground downloading remains available without the notification.
        } finally {
          // Join the same foreground service before releasing the old lease.
          // Starting a fresh service later can be denied while backgrounded.
          final held = _handoffToken;
          _handoffToken = null;
          await _stopNotice(held);
        }
      }
      await transfer.pin(root, offer, format: format, progress: (done, total) {
        if (total <= 0) return;
        if (done > 0) transferred = true;
        final next = (done * 100 ~/ total) / 100;
        if (next == progress) return;
        progress = next;
        status = next == 1
            ? (copy) => copy.ofbedVerifying
            : (copy) => copy.officialStatusDownloading(format.label);
        _changed();
        unawaited(publish());
      });
      status = null;
      if (transferred) {
        completion = (copy) =>
            '${offer.title}: ${copy.officialStatusSaved(format.label)}';
        if (onCompleted == null) {
          status = (copy) => copy.officialStatusSaved(format.label);
        }
      }
      return true;
    } on FormatException {
      status = (copy) => copy.officialStatusReleaseInvalid;
      return false;
    } catch (_) {
      status = (copy) => interrupted
          ? copy.officialSaveBackgroundPaused
          : transfer.cancelled
              ? copy.officialSavePaused
              : copy.officialStatusReleaseFailed;
      return false;
    } finally {
      _refreshAndroidCopy = null;
      monitor?.cancel();
      if (!_disposed && _queue.isNotEmpty && token != null) {
        _handoffToken = token;
      } else {
        await _stopNotice(token);
      }
      transfer.close();
      _transfer = null;
      progress = null;
      _changed();
      if (!_disposed && completion != null) onCompleted?.call(completion);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    cancel();
    final pending = _queue.values.toList();
    _queue.clear();
    for (final request in pending) {
      request.done.complete(false);
    }
    super.dispose();
  }
}

class OfficialSaveDownloadStatus extends StatelessWidget {
  const OfficialSaveDownloadStatus({super.key, required this.download});
  final OfficialSaveDownload download;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: download,
    builder: (context, _) {
      final copy = ocfStrings(context);
      final title = download.title;
      final message = download.status?.call(copy);
      if (title == null || message == null) return const SizedBox.shrink();
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(child: Semantics(liveRegion: true, child: Text('$title: $message'))),
            if (!download.busy)
              IconButton(
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onPressed: download.dismiss,
                icon: const Icon(Icons.close),
              ),
          ]),
          if (download.waitingCount > 0)
            Text(copy.officialSaveWaiting(download.waitingCount)),
          if (download.busy) ...[
            LinearProgressIndicator(
              value: download.progress,
              semanticsLabel: '$title: $message',
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: download.progress == 1 ? null : download.cancel,
                child: Text(copy.officialSavePause),
              ),
            ),
          ],
        ],
      );
    },
  );
}
