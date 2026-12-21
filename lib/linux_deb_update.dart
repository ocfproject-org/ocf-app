// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'desktop_update_notice.dart';

typedef ProbeLinuxUpdate = Future<InstalledDesktopPreview?> Function();

/// Private staging, never an install. Keep the file alive during OS handoff.
final class StagedLinuxDeb {
  const StagedLinuxDeb(this.file, this.releasePage, {File? reservation})
    : _reservation = reservation;
  final File file;
  final Uri releasePage;
  final File? _reservation;

  /// Launch the registered OS handler, not a shell or an elevated process.
  /// A successful exit means only that the handoff request was accepted.
  Future<bool> requestSystemInstaller() async {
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
    await reservation.delete();
  }
}

bool linuxDebNoticeMatches(
  InstalledDesktopPreview? installed,
  DesktopUpdateNotice notice,
) {
  return installed?.packaging == DesktopPackaging.githubLinuxDeb &&
      installed?.architecture == 'x64' &&
      installed?.packageIdentity == 'ocf-preview' &&
      installed?.updateNoticesEnabled == true &&
      installed!.build < notice.build &&
      notice.tag == 'v0.1.0-alpha.${notice.build}' &&
      notice.filename ==
          'ocf-preview_0.1.0-alpha.${notice.build}_linux_amd64.deb';
}

bool linuxDebMetadataMatches(String output, int build) =>
    output == 'ocf-preview\t0.1.0~alpha.$build-1\tamd64\n';

enum LinuxDebStagingProblem implements Exception { occupied }

/// The system owns the runtime directory and removes it at session end.
/// Reserve one slot across processes, without age-based or automatic deletion.
Future<File> reserveLinuxDebStagingSlot(Directory runtime) async {
  final dir = Directory('${runtime.path}/ocf-github-deb-update');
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
  final runtime = Platform.environment['XDG_RUNTIME_DIR'];
  if (runtime == null || !RegExp(r'^/run/user/[0-9]+$').hasMatch(runtime)) {
    throw const FileSystemException(
      'User session runtime directory unavailable.',
    );
  }
  final reservation = await reserveLinuxDebStagingSlot(Directory(runtime));
  final file = File('${reservation.parent.path}/${notice.filename}');
  final staged = StagedLinuxDeb(
    file,
    notice.releasePage,
    reservation: reservation,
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
    // mkdtemp is private on Linux. The fixed filename cannot traverse paths.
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
    final meta = await Process.run('/usr/bin/dpkg-deb', [
      '--showformat=\${Package}\t\${Version}\t\${Architecture}\n',
      '--show',
      file.path,
    ]).timeout(const Duration(seconds: 15));
    if (meta.exitCode != 0 ||
        !linuxDebMetadataMatches(meta.stdout as String, notice.build) ||
        !linuxDebNoticeMatches(await probe(), notice)) {
      throw const FormatException(
        'Debian package metadata or installed channel changed.',
      );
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
