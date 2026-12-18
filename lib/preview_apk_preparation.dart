// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'android_update_inventory.dart';
import 'direct_release_selection.dart';

enum PreviewApkFailure {
  incompatible,
  unavailable,
  invalidResponse,
  integrity,
  rejectedPackage,
  cancelled,
}

final class PreviewApkException implements Exception {
  const PreviewApkException(this.failure);
  final PreviewApkFailure failure;
}

typedef PreviewApkResponse = ({
  int status,
  String? location,
  int length,
  Stream<List<int>> bytes,
  void Function() close,
});

typedef OpenPreviewApk = Future<PreviewApkResponse> Function(
  Uri url,
  Duration timeLimit,
);

typedef VerifyStagedPreviewApk = Future<bool> Function(
  String stage,
  DirectReleaseAsset asset,
);

/// Owning a verified, app-private stage is not permission to install it.
/// No filesystem path or file URI is returned to an external caller.
final class PreparedPreviewApk {
  const PreparedPreviewApk._(this._directory, this.asset);
  final Directory _directory;
  final DirectReleaseAsset asset;

  String get stage => _directory.uri.pathSegments.reversed.firstWhere(
    (part) => part.isNotEmpty,
  );

  Future<void> discard() async {
    if (await FileSystemEntity.type(_directory.path, followLinks: false) ==
        FileSystemEntityType.directory) {
      await _directory.delete(recursive: true);
    }
  }
}

const _cacheFile = 'payload.apk';
const _assetHost = 'release-assets.githubusercontent.com';
const _redirects = {301, 302, 303, 307, 308};

bool _isAssetRedirect(Uri uri) =>
    uri.scheme == 'https' &&
    uri.host == _assetHost &&
    uri.userInfo.isEmpty &&
    !uri.hasPort &&
    !uri.hasFragment;

Future<PreviewApkResponse> _open(Uri url, Duration timeLimit) async {
  final http = HttpClient()
    ..connectionTimeout = timeLimit
    ..autoUncompress = false
    ..userAgent = 'OCF-Direct-Update';
  void close() => http.close(force: true);
  try {
    return await (() async {
      final request = await http.getUrl(url);
      request.followRedirects = false;
      request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      final response = await request.close();
      return (
        status: response.statusCode,
        location: response.headers.value(HttpHeaders.locationHeader),
        length: response.contentLength,
        bytes: response,
        close: close,
      );
    })().timeout(timeLimit);
  } on Exception {
    close();
    rethrow;
  }
}

/// Invoke only from an explicit user action. Eligibility fixes package,
/// architecture, version, SHA, size and URL before the first byte is read.
/// It stages one private file, then requires a separate native archive check.
final class PreviewApkPreparation {
  const PreviewApkPreparation({
    required this.installed,
    required this.stagingRoot,
    required this.verifyArchive,
    this.open = _open,
    this.transferLimit = const Duration(minutes: 4),
  });

  final InstalledDirectChannel installed;
  final Future<Directory?> Function() stagingRoot;
  final VerifyStagedPreviewApk verifyArchive;
  final OpenPreviewApk open;
  final Duration transferLimit;

  Future<PreparedPreviewApk> prepare(
    DirectReleaseAsset selected, {
    Future<void>? cancel,
    void Function(int received, int total)? onProgress,
  }) async {
    final fixed = androidPreviewReleaseApkUri(selected, installed);
    if (fixed == null) {
      throw const PreviewApkException(PreviewApkFailure.incompatible);
    }
    final elapsed = Stopwatch()..start();
    var cancelled = false;
    final signal = Completer<void>();
    cancel?.then((_) {
      cancelled = true;
      if (!signal.isCompleted) signal.complete();
    });
    Duration remaining() {
      if (cancelled) {
        throw const PreviewApkException(PreviewApkFailure.cancelled);
      }
      final left = transferLimit - elapsed.elapsed;
      if (left <= Duration.zero) throw TimeoutException('Preparing update');
      return left;
    }

    Future<T> wait<T>(Future<T> operation, Duration timeout) async {
      return (cancel == null
              ? operation
              : Future.any<T>([
                  operation,
                  signal.future.then<T>((_) {
                    if (cancelled) {
                      throw const PreviewApkException(
                        PreviewApkFailure.cancelled,
                      );
                    }
                    return operation;
                  }),
                ]))
          .timeout(timeout);
    }

    Future<PreviewApkResponse> connect(Uri url) async {
      final left = remaining();
      final time = left < const Duration(seconds: 15)
          ? left
          : const Duration(seconds: 15);
      final operation = open(url, time);
      try {
        return await wait(operation, time);
      } on Exception {
        // A request which completes just after cancellation must not leak.
        unawaited(
          operation.then<void>(
            (response) => response.close(),
            onError: (Object _) {},
          ),
        );
        rethrow;
      }
    }

    Directory? stage;
    PreviewApkResponse? response;
    var retained = false;
    try {
      final root = await wait(stagingRoot(), remaining());
      if (root == null) {
        throw const PreviewApkException(PreviewApkFailure.incompatible);
      }
      remaining();
      stage = await root.createTemp('pending-');
      final file = File.fromUri(stage.uri.resolve(_cacheFile));
      response = await connect(fixed);
      if (_redirects.contains(response.status)) {
        final location = response.location;
        response.close();
        response = null;
        final redirect = location == null ? null : Uri.tryParse(location);
        if (redirect == null || !_isAssetRedirect(redirect)) {
          throw const PreviewApkException(PreviewApkFailure.invalidResponse);
        }
        response = await connect(redirect);
      }
      if (response.status != 200 ||
          (response.length >= 0 && response.length != selected.bytes)) {
        throw const PreviewApkException(PreviewApkFailure.invalidResponse);
      }

      final digest = _ApkDigest();
      final hash = sha256.startChunkedConversion(digest);
      final iterator = StreamIterator(response.bytes);
      final output = await file.open(mode: FileMode.writeOnly);
      var written = 0;
      var lastReport = elapsed.elapsed;
      onProgress?.call(0, selected.bytes);
      try {
        while (await wait(iterator.moveNext(), remaining())) {
          final data = iterator.current;
          if (data.length > selected.bytes - written) {
            throw const PreviewApkException(PreviewApkFailure.integrity);
          }
          await output.writeFrom(data);
          hash.add(data);
          written += data.length;
          if (written == selected.bytes ||
              elapsed.elapsed - lastReport >=
                  const Duration(milliseconds: 100)) {
            lastReport = elapsed.elapsed;
            onProgress?.call(written, selected.bytes);
          }
        }
        hash.close();
        if (written != selected.bytes ||
            digest.value?.toString() != selected.sha256) {
          throw const PreviewApkException(PreviewApkFailure.integrity);
        }
        await output.flush();
      } finally {
        response.close();
        await iterator.cancel();
        await output.close();
      }

      final prepared = PreparedPreviewApk._(stage, selected);
      if (!await wait(verifyArchive(prepared.stage, selected), remaining())) {
        throw const PreviewApkException(PreviewApkFailure.rejectedPackage);
      }
      remaining();
      retained = true;
      return prepared;
    } on IOException {
      throw const PreviewApkException(PreviewApkFailure.unavailable);
    } on TimeoutException {
      throw const PreviewApkException(PreviewApkFailure.unavailable);
    } finally {
      if (!signal.isCompleted) signal.complete();
      response?.close();
      if (!retained && stage != null) {
        try {
          if (await stage.exists()) await stage.delete(recursive: true);
        } on IOException {
          // The app-private stage is never offered. Native expiry retries cleanup.
        }
      }
    }
  }
}

final class _ApkDigest implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}
