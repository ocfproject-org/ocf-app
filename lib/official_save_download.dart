// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'l10n/strings.dart';
import 'local_storage.dart';
import 'media.dart';
import 'official.dart';

/// Explicit offline saves belong to the app, not the page that requested them.
class OfficialSaveDownload extends ChangeNotifier {
  OfficialSaveDownload({bool? android}) : _android = android ?? Platform.isAndroid;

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

  String? title;
  double? progress;
  String Function(AppLocalizations)? status;
  bool get busy => _transfer != null;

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
  ) async {
    if (_disposed || busy) return false;
    final transfer = createTransfer();
    _transfer = transfer;
    title = offer.title;
    progress = null;
    status = (copy) => copy.officialStatusCheckRelease(format.label);
    _changed();
    final initialCopy = copy;
    String? token;
    Timer? monitor;
    bool interrupted = false, checking = false;
    Future<bool> running(String token) async =>
        await ManagedLibrary.channel.invokeMethod<bool>(
          'officialPackDownloadServiceRunning', {'token': token},
        ) ?? false;
    Future<void> publish() async {
      final value = token;
      if (value == null || transfer.cancelled || _disposed) return;
      final copy = _notificationCopy ?? initialCopy;
      try {
        await ManagedLibrary.channel.invokeMethod<void>(
          'progressOfficialPackDownloadService',
          {
            'token': value,
            'status': status?.call(copy) ?? '',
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
      await officialCacheAccess.use(() async {
        if (_android) {
          try {
            final startingLocale = (_notificationCopy ?? initialCopy).localeName;
            token = await ManagedLibrary.channel.invokeMethod<String>(
              'startOfficialPackDownloadService',
              {'title': offer.title, 'status': status?.call(_notificationCopy ?? initialCopy)},
            );
            if ((_notificationCopy ?? initialCopy).localeName != startingLocale) {
              unawaited(publish());
            }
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
          }
        }
        await transfer.pin(root, offer, format: format, progress: (done, total) {
          if (total <= 0) return;
          final next = (done * 100 ~/ total) / 100;
          if (next == progress) return;
          progress = next;
          status = next == 1
              ? (copy) => copy.ofbedVerifying
              : (copy) => copy.officialStatusDownloading(format.label);
          _changed();
          unawaited(publish());
        });
      });
      status = (copy) => copy.officialStatusSaved(format.label);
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
      final value = token;
      if (value != null) {
        try {
          await ManagedLibrary.channel.invokeMethod<void>(
            'stopOfficialPackDownloadService', {'token': value},
          );
        } catch (_) {
          // The foreground service may already have stopped.
        }
      }
      transfer.close();
      _transfer = null;
      progress = null;
      _changed();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    cancel();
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
