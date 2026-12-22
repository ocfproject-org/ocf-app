// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

const _attachment = MethodChannel('ocf/windows-setup-update');

Future<bool> openVerifiedWindowsSetup(File file) async {
  if (!Platform.isWindows || !windowsSetupUpgradeReady) return false;
  final began = await _attachment.invokeMethod<bool>('beginSetupOpen', {
    'path': file.path,
  });
  if (began != true) return false;
  // The owning dialog's cancellation never cancels a pending native policy
  // prompt and never releases its staged file. Avoid opening a second copy.
  while (true) {
    final status = await _attachment.invokeMethod<int>('pollSetupOpen');
    if (status != 0) return status == 1;
    await Future<void>.delayed(const Duration(milliseconds: 400));
  }
}

bool _installMutexHeld = false;
bool get windowsSetupUpgradeReady => _installMutexHeld;

/// Invoked only at direct per-user installer startup, never on portable or
/// store runs. Failure hides the native update action but does not affect OCF.
Future<void> initializeWindowsSetupUpgrade() async {
  if (!supportsWindowsSetupCheck(
    version: const String.fromEnvironment('OCF_APP_VERSION'),
  ))
    return;
  try {
    _installMutexHeld =
        await _attachment.invokeMethod<bool>('holdInstallMutex') == true;
  } catch (_) {
    _installMutexHeld = false;
  }
}

const windowsSetupChannel = <String, Object>{
  'schema': 1,
  'channel': 'github-install',
  'platform': 'windows',
  'scope': 'user',
  'app_id': 'OCFProject.OCF.Windows.User',
};
const _origin = 'https://github.com/ocfproject-org/ocf-app/releases';
const _api =
    'https://api.github.com/repos/ocfproject-org/ocf-app/releases?per_page=10';
const _maxSetup = 512 * 1024 * 1024;
final _version = RegExp(r'^0\.1\.0-alpha\.([1-9][0-9]{0,8})$');

bool matchesWindowsSetupChannel(Object? decoded) =>
    decoded is Map &&
    decoded.length == windowsSetupChannel.length &&
    decoded['schema'] is int &&
    windowsSetupChannel.entries.every((e) => decoded[e.key] == e.value);

bool supportsWindowsSetupCheck({
  required String? version,
  bool enabled = !const bool.fromEnvironment('OCF_STORE_BUILD'),
}) {
  if (!enabled ||
      !Platform.isWindows ||
      Abi.current() != Abi.windowsX64 ||
      version == null ||
      !_version.hasMatch(version))
    return false;
  final local = Platform.environment['LOCALAPPDATA'];
  if (local == null || !RegExp(r'^[a-zA-Z]:\\').hasMatch(local)) return false;
  try {
    final folder = Directory('$local\\Programs\\OCF');
    final expected = '${folder.path}\\ocf_preview.exe';
    if (Platform.resolvedExecutable.toLowerCase() != expected.toLowerCase() ||
        File(expected).resolveSymbolicLinksSync().toLowerCase() !=
            expected.toLowerCase())
      return false;
    final marker = File('${folder.path}\\ocf-install-channel.json');
    return FileSystemEntity.typeSync(marker.path, followLinks: false) ==
            FileSystemEntityType.file &&
        marker.lengthSync() <= 256 &&
        matchesWindowsSetupChannel(jsonDecode(marker.readAsStringSync()));
  } catch (_) {
    return false;
  }
}

typedef WindowsSetupOffer = ({
  String version,
  int number,
  String name,
  Uri url,
  Uri receipt,
  int size,
  String notes,
  String? inventoryDigest,
});

/// Exact offered release only. Exclude machine comments, provenance and
/// packaging instructions; never aggregate notes from older releases.
String windowsSetupNotesExcerpt(String body, String version) {
  const limit = 1100;
  final text = body.replaceAll(RegExp(r'<!--.*?(?:-->|$)', dotAll: true), '');
  final lines = <String>[];
  var listCount = 0;
  var length = 0;
  for (final source in const LineSplitter().convert(text)) {
    var line = source.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('Source:') ||
        line.startsWith('Previous release source:') ||
        RegExp(
          r'^#+\s*(?:Desktop downloads|Download|Assets|Older releases|Release history)',
          caseSensitive: false,
        ).hasMatch(line))
      break;
    if (line.startsWith('#')) {
      final heading = line.replaceFirst(RegExp(r'^#+\s*'), '');
      final tag = RegExp(r'0\.1\.0-alpha\.[0-9]+')
          .firstMatch(heading)
          ?.group(0);
      if (tag != null && tag != version) break;
      if (heading != 'New features' &&
          heading != 'Fixes' &&
          heading != 'Changes' &&
          heading != 'Highlights')
        continue;
      line = heading;
    } else if (line == 'Test release.') {
      continue;
    }
    line = line
        .replaceAllMapped(RegExp(r'\[([^\]]+)\]\([^)]*\)'), (m) => m[1]!)
        .replaceAll(RegExp(r'[*`_]'), '')
        .replaceFirst(RegExp(r'^-\s+'), '• ');
    if (line.startsWith('• ') && listCount++ >= 6) break;
    final available = limit - length;
    if (available <= 0) break;
    if (line.runes.length > available) {
      lines.add(
        '${String.fromCharCodes(line.runes.take(available - 1)).trimRight()}…',
      );
      break;
    }
    lines.add(line);
    length += line.runes.length + 1;
  }
  return lines.join('\n');
}

WindowsSetupOffer? selectWindowsSetup(Object? inventory, String installed) {
  final current = int.tryParse(_version.firstMatch(installed)?.group(1) ?? '');
  if (current == null || inventory is! List || inventory.length > 10)
    return null;
  WindowsSetupOffer? newest;
  for (final row in inventory) {
    if (row is! Map || row['draft'] != false || row['published_at'] is! String)
      continue;
    final tag = row['tag_name'];
    if (tag is! String || !tag.startsWith('v')) continue;
    final version = tag.substring(1);
    final number = int.tryParse(_version.firstMatch(version)?.group(1) ?? '');
    if (number == null || number <= (newest?.number ?? current)) continue;
    final assets = row['assets'];
    if (assets is! List || assets.length > 100) continue;
    final name = 'ocf-preview_${version}_windows-x64-setup.exe';
    final url = Uri.parse('$_origin/download/$tag/$name');
    final receipt = Uri.parse('$url.sha256');
    Map<Object?, Object?>? find(String name, Uri target) {
      final matches = assets
          .whereType<Map<Object?, Object?>>()
          .where((a) => a['name'] == name)
          .toList();
      if (matches.length != 1) return null;
      final asset = matches.single;
      return asset['state'] == 'uploaded' &&
              asset['browser_download_url'] == target.toString()
          ? asset
          : null;
    }

    final setup = find(name, url);
    final sidecar = find('$name.sha256', receipt);
    final size = setup?['size'];
    if (size is! int ||
        size <= 0 ||
        size > _maxSetup ||
        sidecar == null ||
        sidecar['size'] is! int ||
        (sidecar['size'] as int) <= 0 ||
        (sidecar['size'] as int) > 512)
      continue;
    final digest = setup?['digest'];
    if (digest != null &&
        (digest is! String ||
            !RegExp(r'^sha256:[0-9a-f]{64}$').hasMatch(digest)))
      continue;
    final body = row['body'];
    newest = (
      version: version,
      number: number,
      name: name,
      url: url,
      receipt: receipt,
      size: size,
      notes: body is String ? windowsSetupNotesExcerpt(body, version) : '',
      inventoryDigest: digest is String ? digest.substring(7) : null,
    );
  }
  return newest;
}

String parseWindowsSetupReceipt(String text, WindowsSetupOffer offer) {
  final parts = text.trim().split(RegExp(r'\s+'));
  if (parts.length != 2 ||
      parts[1].replaceFirst(RegExp(r'^\*'), '') != offer.name ||
      !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(parts[0])) {
    throw const FormatException('Invalid Windows setup checksum');
  }
  final hash = parts[0].toLowerCase();
  if (offer.inventoryDigest != null && offer.inventoryDigest != hash) {
    throw const FormatException('Published Windows setup hashes disagree');
  }
  return hash;
}

Future<T> _transfer<T>(
  Uri uri,
  Future<T> Function(HttpClientResponse) consume, {
  bool asset = false,
}) async {
  // Rehearsal-only transport, never ship this branch.
  if (const bool.fromEnvironment('OCF_WINDOWS_SETUP_FIXTURE')) {
    final root = Platform.environment['OCF_WINDOWS_SETUP_FIXTURE_ROOT'];
    if (root == null) throw const FormatException('Missing fixture root');
    final local = Platform.environment['LOCALAPPDATA']!;
    final mode = File('$local\\ocf-fixture-mode.txt').readAsStringSync().trim();
    final expected = 'ocf-preview_0.1.0-alpha.48002_windows-x64-setup.exe';
    final File file;
    if (!asset && uri.toString() == _api) {
      file = File('$root\\inventory.json');
    } else if (asset && uri.toString() ==
        '$_origin/download/v0.1.0-alpha.48002/$expected.sha256') {
      file = File('$root\\$expected.sha256');
    } else if (asset && uri.toString() ==
        '$_origin/download/v0.1.0-alpha.48002/$expected') {
      file = File('$root\\${mode == 'mismatch' ? 'mismatch.exe' : expected}');
    } else {
      throw const FormatException('Unexpected fixture URL');
    }
    return consume(_SetupFixtureResponse(file));
  }
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 15)
    ..autoUncompress = false;
  bool allowed(Uri value, String host) =>
      value.scheme == 'https' &&
      value.host == host &&
      !value.hasPort &&
      value.userInfo.isEmpty &&
      !value.hasFragment;
  try {
    Future<HttpClientResponse> get(Uri target) async {
      final request = await client.getUrl(target);
      request.followRedirects = false;
      request.headers.set(
        HttpHeaders.acceptHeader,
        asset ? 'application/octet-stream' : 'application/vnd.github+json',
      );
      return request.close();
    }

    return await (() async {
      if (!allowed(uri, asset ? 'github.com' : 'api.github.com'))
        throw const FormatException('Unexpected source');
      var response = await get(uri);
      if (asset && {301, 302, 303, 307, 308}.contains(response.statusCode)) {
        final target = Uri.tryParse(
          response.headers.value(HttpHeaders.locationHeader) ?? '',
        );
        if (target == null ||
            !allowed(target, 'release-assets.githubusercontent.com')) {
          throw const FormatException('Unexpected asset redirect');
        }
        response = await get(target);
      }
      if (response.statusCode != 200)
        throw const FormatException('Release transfer failed');
      return consume(response);
    })().timeout(
      asset ? const Duration(minutes: 4) : const Duration(seconds: 20),
    );
  } finally {
    client.close(force: true);
  }
}

Future<String> _text(Uri url, int limit, {bool asset = false}) =>
    _transfer(url, (response) async {
      final bytes = <int>[];
      await for (final chunk in response) {
        if (bytes.length + chunk.length > limit)
          throw const FormatException('Release metadata too large');
        bytes.addAll(chunk);
      }
      return utf8.decode(bytes);
    }, asset: asset);

Future<WindowsSetupOffer?> checkWindowsSetup(String version) async {
  if (!windowsSetupUpgradeReady || !supportsWindowsSetupCheck(version: version))
    return null;
  return selectWindowsSetup(
    jsonDecode(await _text(Uri.parse(_api), 1024 * 1024)),
    version,
  );
}

final class StagedWindowsSetup {
  const StagedWindowsSetup(this.file, this.digest, this.size, {this.discard});
  final Future<void> Function()? discard;
  final File file;
  final String digest;
  final int size;

  Future<bool> stillVerified() async =>
      await FileSystemEntity.type(file.path, followLinks: false) ==
          FileSystemEntityType.file &&
      await file.length() == size &&
      (await sha256.bind(file.openRead()).first).toString() == digest;
}

const _cleanupGrace = Duration(hours: 24);
const _slotCount = 2;
const _receiptName = 'ocf-setup-owned-v1.json';

typedef WindowsSetupStagingReceipt = ({
  int version,
  int size,
  String digest,
  int created,
});

WindowsSetupStagingReceipt? readWindowsSetupStagingReceipt(
  Object? data, {
  required int installed,
  required DateTime now,
}) {
  if (data is! Map ||
      data.length != 5 ||
      data['schema'] is! int ||
      data['schema'] != 1)
    return null;
  final version = data['version'],
      size = data['size'],
      created = data['created'];
  final digest = data['sha256'];
  if (version is! int ||
      version < 246 ||
      version > installed ||
      size is! int ||
      size <= 0 ||
      size > _maxSetup ||
      created is! int ||
      created <= 0 ||
      created > now.millisecondsSinceEpoch - _cleanupGrace.inMilliseconds ||
      digest is! String ||
      !RegExp(r'^[0-9a-f]{64}$').hasMatch(digest))
    return null;
  return (version: version, size: size, created: created, digest: digest);
}

Future<bool> _ordinaryDirectory(Directory dir) async =>
    await FileSystemEntity.type(dir.path, followLinks: false) ==
        FileSystemEntityType.directory &&
    (await dir.resolveSymbolicLinks()).toLowerCase() == dir.path.toLowerCase();

Future<void> _reclaimStagedSetup(Directory slot, int installed) async {
  try {
    if (!await _ordinaryDirectory(slot)) return;
    final owner = File('${slot.path}\\$_receiptName');
    if (await FileSystemEntity.type(owner.path, followLinks: false) !=
            FileSystemEntityType.file ||
        await owner.length() > 256)
      return;
    final receipt = readWindowsSetupStagingReceipt(
      jsonDecode(await owner.readAsString()),
      installed: installed,
      now: DateTime.now(),
    );
    if (receipt == null) return;
    final file = File(
      '${slot.path}\\ocf-preview_0.1.0-alpha.${receipt.version}_windows-x64-setup.exe',
    );
    final entries = await slot.list(followLinks: false).toList();
    if (entries.length != 2 ||
        !entries.any((e) => e.path == owner.path) ||
        !entries.any((e) => e.path == file.path) ||
        !await StagedWindowsSetup(
          file,
          receipt.digest,
          receipt.size,
        ).stillVerified())
      return;
    // The native helper takes Inno's session mutex before it takes an
    // exclusive handle to precisely this EXE; running sessions are untouched.
    final removed = await _attachment.invokeMethod<bool>(
      'reclaimCompletedSetup',
      {'path': file.path},
    );
    if (removed == true) await owner.delete();
  } catch (_) {
    // Unknown or busy slots remain reserved. A full store falls back to GitHub.
  }
}

Future<({Directory directory, File owner})> _allocateSetupSlot(
  int installed,
  WindowsSetupOffer offer,
  String digest,
) async {
  final local = Platform.environment['LOCALAPPDATA']!;
  final root = Directory('$local\\OCF Setup Staging');
  await root.create();
  if (!await _ordinaryDirectory(root))
    throw const FormatException('Unsafe staging root');
  for (var n = 1; n <= _slotCount; n++) {
    final dir = Directory('${root.path}\\slot-$n');
    await dir.create();
    if (!await _ordinaryDirectory(dir)) continue;
    await _reclaimStagedSetup(dir, installed);
    final owner = File('${dir.path}\\$_receiptName');
    if (await dir.list(followLinks: false).isEmpty) {
      try {
        await owner.create(exclusive: true);
      } on FileSystemException {
        continue;
      }
      await owner.writeAsString(
        jsonEncode({
          'schema': 1,
          'version': offer.number,
          'size': offer.size,
          'sha256': digest,
          'created': DateTime.now().millisecondsSinceEpoch,
        }),
        flush: true,
      );
      return (directory: dir, owner: owner);
    }
  }
  throw const FormatException('Installer staging is occupied');
}

Future<StagedWindowsSetup> stageWindowsSetup(
  WindowsSetupOffer offer,
  String installed,
) async {
  if (!windowsSetupUpgradeReady ||
      !supportsWindowsSetupCheck(version: installed))
    throw StateError('Not an installer channel');
  final build = _version.firstMatch(offer.version)?.group(1);
  final current = _version.firstMatch(installed)?.group(1);
  final name = 'ocf-preview_${offer.version}_windows-x64-setup.exe';
  final source = Uri.parse('$_origin/download/v${offer.version}/$name');
  if (build == null ||
      current == null ||
      int.parse(build) != offer.number ||
      offer.number <= int.parse(current) ||
      offer.name != name ||
      offer.url != source ||
      offer.receipt.toString() != '$source.sha256' ||
      offer.size <= 0 ||
      offer.size > _maxSetup) {
    throw const FormatException('Not an eligible Windows setup offer');
  }
  final expected = parseWindowsSetupReceipt(
    await _text(offer.receipt, 512, asset: true),
    offer,
  );
  final slot = await _allocateSetupSlot(int.parse(current), offer, expected);
  final file = File('${slot.directory.path}\\${offer.name}');
  Future<void> discard() async {
    if (await file.exists()) await file.delete();
    await slot.owner.delete();
  }

  try {
    await _transfer(offer.url, (response) async {
      if (response.contentLength != offer.size)
        throw const FormatException('Unexpected Windows setup size');
      var size = 0;
      final sink = file.openWrite();
      try {
        await for (final chunk in response) {
          size += chunk.length;
          if (size > offer.size)
            throw const FormatException('Windows setup too large');
          sink.add(chunk);
          await sink.flush();
        }
      } finally {
        await sink.close();
      }
      if (size != offer.size)
        throw const FormatException('Windows setup incomplete');
    }, asset: true);
    if ((await sha256.bind(file.openRead()).first).toString() != expected) {
      throw const FormatException('Windows setup checksum mismatch');
    }
    final setup = StagedWindowsSetup(
      file,
      expected,
      offer.size,
      discard: discard,
    );
    final saved = await _attachment.invokeMethod<bool>('attachmentSave', {
      'path': file.path,
      'source': offer.url.toString(),
    });
    if (saved != true || !await setup.stillVerified()) {
      throw const FormatException('Windows attachment validation failed');
    }
    return setup;
  } catch (_) {
    await discard();
    rethrow;
  }
}

class _SetupFixtureResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _SetupFixtureResponse(this.file);
  final File file;
  @override
  int get contentLength => file.lengthSync();
  @override
  StreamSubscription<List<int>> listen(void Function(List<int>)? onData,
      {Function? onError, void Function()? onDone, bool? cancelOnError}) =>
    file.openRead().listen(onData, onError: onError, onDone: onDone,
      cancelOnError: cancelOnError);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
