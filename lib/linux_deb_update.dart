// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'desktop_update_notice.dart';
import 'desktop_update_transport.dart';

typedef ProbeLinuxUpdate = Future<InstalledDesktopPreview?> Function();

/// Private staging, never an install. Keep the file alive during OS handoff.
final class StagedLinuxDeb {
  const StagedLinuxDeb(
    this.file,
    this.releasePage, {
    File? reservation,
    File? receipt,
    String? reservationGeneration,
    this.canReopen = true,
  }) : _reservation = reservation,
       _receipt = receipt,
       _reservationGeneration = reservationGeneration;
  final File file;
  final Uri releasePage;
  final File? _reservation;
  final File? _receipt;
  final String? _reservationGeneration;
  final bool canReopen;

  /// Launch the registered OS handler, not a shell or an elevated process.
  /// A successful exit means only that the handoff request was accepted.
  Future<bool> requestSystemInstaller() async {
    if (!canReopen) return false;
    try {
      final result = await Process.run('/usr/bin/gio', [
        'open',
        file.uri.toString(),
      ]).timeout(const Duration(seconds: 15));
      return result.exitCode == 0;
    } on Exception {
      return false;
    }
  }

  /// Call only after the user no longer needs the staged copy.
  Future<void> discard() async {
    final reservation = _reservation;
    if (reservation == null) return;
    await _withStageLock(reservation.parent, () async {
      final expected = _reservationGeneration;
      if (expected == null || await _reservationId(reservation) != expected) {
        throw LinuxDebStagingProblem.occupied;
      }
      if (await file.exists()) await file.delete();
      final receipt = _receipt;
      if (receipt != null && await receipt.exists()) await receipt.delete();
      await reservation.delete();
    });
  }
}

bool linuxDebNoticeMatches(
  InstalledDesktopPreview? installed,
  DesktopUpdateNotice notice,
) {
  return _supportedLinuxDeb(installed) &&
      installed!.build < notice.build &&
      notice.tag == 'v0.1.0-alpha.${notice.build}' &&
      notice.filename == _debName(notice.build);
}

bool linuxDebMetadataMatches(String output, int build) =>
    output == 'ocf-preview\t0.1.0~alpha.$build-1\tamd64\n';

bool _supportedLinuxDeb(InstalledDesktopPreview? installed) =>
    installed?.packaging == DesktopPackaging.githubLinuxDeb &&
    installed?.architecture == 'x64' &&
    installed?.packageIdentity == 'ocf-preview' &&
    installed?.updateNoticesEnabled == true;

String _debName(int build) =>
    'ocf-preview_0.1.0-alpha.${build}_linux_amd64.deb';

Future<Directory?> _sessionRuntime() async {
  final runtime = Platform.environment['XDG_RUNTIME_DIR'];
  if (!Platform.isLinux ||
      runtime == null ||
      !RegExp(r'^/run/user/[0-9]+$').hasMatch(runtime))
    return null;
  try {
    final uid = await Process.run('/usr/bin/id', [
      '-u',
    ]).timeout(const Duration(seconds: 2));
    if (uid.exitCode != 0 ||
        '/run/user/${(uid.stdout as String).trim()}' != runtime) {
      return null;
    }
    if (!await _isPlain(runtime, FileSystemEntityType.directory)) return null;
    final stat = await Process.run('/usr/bin/stat', [
      '-c',
      '%u:%a',
      runtime,
    ]).timeout(const Duration(seconds: 2));
    if (stat.exitCode != 0 ||
        (stat.stdout as String).trim() !=
            '${(uid.stdout as String).trim()}:700') {
      return null;
    }
    return Directory(runtime);
  } on Exception {
    return null;
  }
}

Directory _stagingDirectory(Directory runtime) =>
    Directory('${runtime.path}/ocf-github-deb-update');

File _stagingReceipt(Directory dir) => File('${dir.path}/verified.json');

Future<bool> _isPlain(String path, FileSystemEntityType type) async =>
    await FileSystemEntity.type(path, followLinks: false) == type;

// This lock path remains stable for the login; never unlink it while another
// instance may hold it. Any contested operation fails without changing files.
Future<T> _withStageLock<T>(Directory dir, Future<T> Function() action) async {
  final file = File('${dir.path}/lifecycle.lock');
  final type = await FileSystemEntity.type(file.path, followLinks: false);
  if (type != FileSystemEntityType.notFound &&
      type != FileSystemEntityType.file) {
    throw LinuxDebStagingProblem.occupied;
  }
  final handle = await file.open(mode: FileMode.append);
  try {
    try {
      await handle.lock(FileLock.exclusive);
    } on FileSystemException {
      throw LinuxDebStagingProblem.occupied;
    }
    return await action();
  } finally {
    await handle.close();
  }
}

Future<String?> _reservationId(File reservation) async {
  if (!await _isPlain(reservation.path, FileSystemEntityType.file) ||
      await reservation.length() != 32)
    return null;
  final value = await reservation.readAsString();
  return RegExp(r'^[a-f0-9]{32}$').hasMatch(value) ? value : null;
}

String _newReservationId() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

Future<bool> _hasDebMetadata(File file, int build) async {
  final meta = await Process.run('/usr/bin/dpkg-deb', [
    '--showformat=\${Package}\t\${Version}\t\${Architecture}\n',
    '--show',
    file.path,
  ]).timeout(const Duration(seconds: 15));
  return meta.exitCode == 0 &&
      linuxDebMetadataMatches(meta.stdout as String, build);
}

/// The bounded receipt belongs to the same OS-private runtime dir as the
/// verified file; it is never trusted as a release-feed substitute.
Future<StagedLinuxDeb?> recoverLinuxDebStaging({
  required ProbeLinuxUpdate probe,
  bool reverifyPublisher = false,
}) async {
  final runtime = await _sessionRuntime();
  if (!Platform.isLinux || runtime == null) return null;
  return recoverLinuxDebStagingFrom(
    runtime,
    probe: probe,
    publisher: reverifyPublisher
        ? (tag) => const DesktopPreviewNoticeChecker().checkNow(
            optedIn: true,
            exactLinuxTag: tag,
          )
        : null,
  );
}

Future<StagedLinuxDeb?> recoverLinuxDebStagingFrom(
  Directory runtime, {
  required ProbeLinuxUpdate probe,
  Future<DesktopUpdateNotice?> Function(String tag)? publisher,
}) async {
  final dir = _stagingDirectory(runtime);
  final receipt = _stagingReceipt(dir);
  final reservation = File('${dir.path}/reserved');
  const receiptLimit = 1024;
  try {
    if (!await _isPlain(runtime.path, FileSystemEntityType.directory) ||
        !await _isPlain(dir.path, FileSystemEntityType.directory) ||
        !await _isPlain(reservation.path, FileSystemEntityType.file) ||
        !await _isPlain(receipt.path, FileSystemEntityType.file))
      return null;
    final generation = await _reservationId(reservation);
    if (generation == null) return null;
    final raw = await receipt
        .openRead(0, receiptLimit + 1)
        .expand((x) => x)
        .toList()
        .timeout(const Duration(seconds: 2));
    if (raw.length > receiptLimit) return null;
    final info = jsonDecode(utf8.decode(raw));
    if (info is! Map<String, dynamic> ||
        info.length != 5 ||
        info['schema'] != 1 ||
        info['generation'] != generation) {
      return null;
    }
    final build = info['build'];
    final bytes = info['bytes'];
    final digest = info['sha256'];
    if (build is! int ||
        build < 1 ||
        build > 999999999 ||
        bytes is! int ||
        bytes < 1 ||
        bytes > 512 * 1024 * 1024 ||
        digest is! String ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(digest)) {
      return null;
    }
    final installed = await probe();
    if (!_supportedLinuxDeb(installed)) return null;
    final newer = installed!.build < build;
    if (publisher != null) {
      if (!newer) return null;
      final released = await publisher('v0.1.0-alpha.$build');
      if (released == null ||
          !linuxDebNoticeMatches(await probe(), released) ||
          released.build != build ||
          released.sha256 != digest ||
          released.packageBytes != bytes ||
          released.filename != _debName(build)) {
        return null;
      }
    }
    final file = File('${dir.path}/${_debName(build)}');
    if (!await _isPlain(file.path, FileSystemEntityType.file) ||
        await file.length() != bytes ||
        (await sha256
                    .bind(file.openRead(0, bytes + 1))
                    .single
                    .timeout(const Duration(seconds: 30)))
                .toString() !=
            digest ||
        !await _hasDebMetadata(file, build))
      return null;
    if (publisher != null) {
      final current = await probe();
      if (!_supportedLinuxDeb(current) || current!.build >= build) return null;
    }
    if (await _reservationId(reservation) != generation) return null;
    return StagedLinuxDeb(
      file,
      Uri.https(
        'github.com',
        '/ocfproject-org/ocf-app/releases/tag/v0.1.0-alpha.$build',
      ),
      reservation: reservation,
      receipt: receipt,
      canReopen: newer,
      reservationGeneration: generation,
    );
  } on Exception {
    return null;
  }
}

enum LinuxDebStagingProblem implements Exception { occupied }

/// The system owns the runtime directory and removes it at session end.
/// Reserve one slot across processes, without age-based or automatic deletion.
Future<File> reserveLinuxDebStagingSlot(Directory runtime) async {
  final dir = _stagingDirectory(runtime);
  final type = await FileSystemEntity.type(dir.path, followLinks: false);
  if (type != FileSystemEntityType.notFound &&
      type != FileSystemEntityType.directory) {
    throw LinuxDebStagingProblem.occupied;
  }
  if (type == FileSystemEntityType.notFound) {
    try {
      await dir.create();
    } on FileSystemException {
      if (await FileSystemEntity.type(dir.path, followLinks: false) !=
          FileSystemEntityType.directory)
        rethrow;
    }
  }
  final reservation = File('${dir.path}/reserved');
  return _withStageLock(dir, () async {
    try {
      await reservation.create(exclusive: true);
    } on PathExistsException {
      throw LinuxDebStagingProblem.occupied;
    }
    try {
      await reservation.writeAsString(_newReservationId(), flush: true);
    } catch (_) {
      await reservation.delete();
      rethrow;
    }
    return reservation;
  });
}

/// Stream with a fixed-size working buffer and real file-write backpressure.
Future<void> writeLinuxDebDownload(
  Stream<List<int>> response,
  File target, {
  required int expectedBytes,
  required Duration Function() remaining,
}) async {
  final buffer = Uint8List(512 * 1024);
  final output = await target
      .open(mode: FileMode.writeOnly)
      .timeout(remaining());
  var pending = 0;
  var bytes = 0;
  try {
    await for (final chunk in response) {
      remaining();
      bytes += chunk.length;
      if (bytes > expectedBytes)
        throw const FormatException('Oversize update.');
      var offset = 0;
      while (offset < chunk.length) {
        final count = min(buffer.length - pending, chunk.length - offset);
        buffer.setRange(pending, pending + count, chunk, offset);
        offset += count;
        pending += count;
        if (pending == buffer.length) {
          await output.writeFrom(buffer).timeout(remaining());
          pending = 0;
        }
      }
    }
    if (bytes != expectedBytes) throw const FormatException('Short update.');
    if (pending > 0)
      await output.writeFrom(buffer, 0, pending).timeout(remaining());
    await output.flush().timeout(remaining());
  } finally {
    await output.close();
  }
}

Future<StagedLinuxDeb> stageConfirmedLinuxDeb(
  DesktopUpdateNotice notice, {
  required bool confirmed,
  required ProbeLinuxUpdate probe,
}) async {
  if (!confirmed ||
      !Platform.isLinux ||
      !linuxDebNoticeMatches(await probe(), notice)) {
    throw StateError('Debian update is not confirmed or compatible.');
  }
  final runtime = await _sessionRuntime();
  if (runtime == null ||
      !await _isPlain(runtime.path, FileSystemEntityType.directory)) {
    throw const FileSystemException(
      'User session runtime directory unavailable.',
    );
  }
  final reservation = await reserveLinuxDebStagingSlot(runtime);
  final generation = await _reservationId(reservation);
  if (generation == null) throw LinuxDebStagingProblem.occupied;
  final receipt = _stagingReceipt(reservation.parent);
  final file = File('${reservation.parent.path}/${notice.filename}');
  final staged = StagedLinuxDeb(
    file,
    notice.releasePage,
    reservation: reservation,
    receipt: receipt,
    reservationGeneration: generation,
  );
  final client = HttpClient()
    ..autoUncompress = false
    ..connectionTimeout = const Duration(seconds: 20);
  final deadline = Stopwatch()..start();
  const overall = Duration(minutes: 6);
  var ownsFile = false;
  Duration remaining() {
    final time = overall - deadline.elapsed;
    if (time <= Duration.zero)
      throw TimeoutException('Update download timed out');
    return time;
  }

  try {
    // The OS-owned user session directory is private; no arbitrary pathname.
    final start = Uri.https(
      'github.com',
      '/ocfproject-org/ocf-app/releases/download/${notice.tag}/${notice.filename}',
    );
    var uri = start;
    HttpClientResponse? response;
    for (var i = 0; i < 4; i++) {
      final request = await client.getUrl(uri).timeout(remaining());
      request.followRedirects = false;
      request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      response = await request.close().timeout(remaining());
      if (!const {301, 302, 303, 307, 308}.contains(response.statusCode)) break;
      final location = response.headers.value(HttpHeaders.locationHeader);
      final next = location == null ? null : Uri.tryParse(location);
      if (next == null ||
          next.scheme != 'https' ||
          next.host != 'release-assets.githubusercontent.com' ||
          next.userInfo.isNotEmpty ||
          next.hasPort ||
          next.hasFragment) {
        throw const FormatException('Unexpected update download redirect.');
      }
      await response.drain<void>().timeout(remaining());
      uri = next;
    }
    if (response == null ||
        response.statusCode != HttpStatus.ok ||
        (response.contentLength >= 0 &&
            response.contentLength != notice.packageBytes)) {
      throw const FormatException(
        'Unexpected update response or package size.',
      );
    }
    await file.create(exclusive: true);
    ownsFile = true;
    await writeLinuxDebDownload(
      response.timeout(const Duration(seconds: 20)),
      file,
      expectedBytes: notice.packageBytes,
      remaining: remaining,
    );
    if ((await sha256.bind(file.openRead()).single.timeout(remaining()))
            .toString() !=
        notice.sha256) {
      throw const FormatException('Update SHA-256 or size mismatch.');
    }
    if (!await _hasDebMetadata(file, notice.build) ||
        !linuxDebNoticeMatches(await probe(), notice)) {
      throw const FormatException(
        'Debian package metadata or installed channel changed.',
      );
    }
    final pending = File('${receipt.path}.pending');
    await pending.create(exclusive: true);
    try {
      await pending.writeAsString(
        jsonEncode({
          'schema': 1,
          'generation': generation,
          'build': notice.build,
          'bytes': notice.packageBytes,
          'sha256': notice.sha256,
        }),
        flush: true,
      );
      await pending.rename(receipt.path);
    } finally {
      if (await pending.exists()) await pending.delete();
    }
    return staged;
  } catch (_) {
    if (ownsFile) {
      await staged.discard();
    } else {
      await _withStageLock(reservation.parent, () async {
        if (await _reservationId(reservation) == generation)
          await reservation.delete();
      });
    }
    rethrow;
  } finally {
    client.close(force: true);
  }
}
