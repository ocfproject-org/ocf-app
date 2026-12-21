// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';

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
    this.canReopen = true,
  }) : _reservation = reservation,
       _receipt = receipt;
  final File file;
  final Uri releasePage;
  final File? _reservation;
  final File? _receipt;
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
    if (await file.exists()) await file.delete();
    final receipt = _receipt;
    if (receipt != null && await receipt.exists()) await receipt.delete();
    await reservation.delete();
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
    final raw = await receipt
        .openRead(0, receiptLimit + 1)
        .expand((x) => x)
        .toList()
        .timeout(const Duration(seconds: 2));
    if (raw.length > receiptLimit) return null;
    final info = jsonDecode(utf8.decode(raw));
    if (info is! Map<String, dynamic> ||
        info.length != 4 ||
        info['schema'] != 1) {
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
    return StagedLinuxDeb(
      file,
      Uri.https(
        'github.com',
        '/ocfproject-org/ocf-app/releases/tag/v0.1.0-alpha.$build',
      ),
      reservation: reservation,
      receipt: receipt,
      canReopen: newer,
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
  try {
    return await reservation.create(exclusive: true);
  } on PathExistsException {
    throw LinuxDebStagingProblem.occupied;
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
  final receipt = _stagingReceipt(reservation.parent);
  final file = File('${reservation.parent.path}/${notice.filename}');
  final staged = StagedLinuxDeb(
    file,
    notice.releasePage,
    reservation: reservation,
    receipt: receipt,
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
    var bytes = 0;
    await file.create(exclusive: true);
    ownsFile = true;
    final sink = file.openWrite();
    try {
      await for (final chunk in response.timeout(const Duration(seconds: 20))) {
        remaining();
        bytes += chunk.length;
        if (bytes > notice.packageBytes)
          throw const FormatException('Oversize update.');
        sink.add(chunk);
        // Backpressure avoids buffering the entire Debian archive.
        await sink.flush().timeout(remaining());
      }
    } finally {
      await sink.close();
    }
    if (bytes != notice.packageBytes ||
        (await sha256.bind(file.openRead()).single.timeout(remaining()))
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
      await reservation.delete();
    }
    rethrow;
  } finally {
    client.close(force: true);
  }
}
