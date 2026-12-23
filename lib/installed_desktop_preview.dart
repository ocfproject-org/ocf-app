// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

import 'desktop_update_notice.dart';

/// These marker values are reserved for future audited GitHub packaging jobs.
/// No build entry point sets this definition in this change.
const desktopGithubLinuxDebMarker = 'ocf-github-linux-deb-v1';
const desktopGithubWindowsZipMarker = 'ocf-github-windows-portable-v1';

typedef DesktopWindowsRuntime = ({
  int major,
  int minor,
  int build,
  bool workstation,
  bool nativeX64,
});

typedef DesktopDistributionProbe = ({
  String platform,
  String architecture,
  String executable,
  String? osRelease,
  String? dpkgRecord,
  DesktopWindowsRuntime? windows,
});

final _version = RegExp(r'^0\.1\.0-alpha\.([1-9][0-9]{0,8})$');
final _numeric = RegExp(r'^[1-9][0-9]{0,8}$');

int? _verifiedBuild(String marker, String version, String build, bool optedIn) {
  if (!optedIn ||
      (marker != desktopGithubLinuxDebMarker &&
          marker != desktopGithubWindowsZipMarker) ||
      !_numeric.hasMatch(build))
    return null;
  final alpha = _version.firstMatch(version);
  if (alpha == null || alpha[1] != build) return null;
  final value = int.parse(build);
  if (marker == desktopGithubWindowsZipMarker && value > 65535) return null;
  return value;
}

DesktopHost? _linuxDistribution(String data) {
  if (data.length > 16 * 1024) return null;
  final values = <String, String>{};
  final record = RegExp(r'^(ID|VERSION_ID)=(?:"([a-z0-9.]+)"|([a-z0-9.]+))$');
  for (final line in const LineSplitter().convert(data)) {
    if (!(line.startsWith('ID=') || line.startsWith('VERSION_ID='))) continue;
    final match = record.firstMatch(line);
    if (match == null || values.containsKey(match[1])) return null;
    values[match[1]!] = (match[2] ?? match[3])!;
  }
  if (values['VERSION_ID'] != '24.04') return null;
  return switch (values['ID']) {
    'ubuntu' => DesktopHost.ubuntu,
    'pop' => DesktopHost.popOs,
    _ => null,
  };
}

/// Pure evidence validation. OS/packaging identity is never derived from a
/// server payload, OS name alone, installer filename, or user preference.
InstalledDesktopPreview? identifyDesktopPreview({
  required String marker,
  required String version,
  required String build,
  required bool optedIn,
  required DesktopDistributionProbe probe,
}) {
  final number = _verifiedBuild(marker, version, build, optedIn);
  if (number == null || probe.architecture != 'x64') return null;
  if (marker == desktopGithubLinuxDebMarker && probe.platform == 'linux') {
    final system = probe.osRelease;
    final host = system == null ? null : _linuxDistribution(system);
    if (host == null || probe.executable != '/usr/lib/ocf-preview/ocf_preview')
      return null;
    final expected = '0.1.0~alpha.$number-1\tamd64';
    final record = probe.dpkgRecord;
    if (record != 'installed\tocf-preview\t$expected\n' &&
        record != 'installed\tocf-preview:amd64\t$expected\n')
      return null;
    return (
      packaging: DesktopPackaging.githubLinuxDeb,
      updateNoticesEnabled: true,
      host: host,
      architecture: 'x64',
      packageIdentity: 'ocf-preview',
      build: number,
      major: 24,
      minor: 4,
      osBuild: 0,
    );
  }
  if (marker == desktopGithubWindowsZipMarker && probe.platform == 'windows') {
    final data = probe.windows;
    final basename = probe.executable
        .split(RegExp(r'[/\\]'))
        .last
        .toLowerCase();
    if (data == null ||
        !data.workstation ||
        !data.nativeX64 ||
        data.major != 10 ||
        data.minor != 0 ||
        data.build < 22000 ||
        basename != 'ocf_preview.exe')
      return null;
    return (
      packaging: DesktopPackaging.githubWindowsPortable,
      updateNoticesEnabled: true,
      host: DesktopHost.windowsClient,
      architecture: 'x64',
      packageIdentity: 'ocf_preview.exe',
      build: number,
      major: data.major,
      minor: data.minor,
      osBuild: data.build,
    );
  }
  return null;
}

/// Local-only, lazy probes. In an unmarked build or with opt-in off no
/// filesystem or platform API probe is needed, let alone an HTTP request.
Future<InstalledDesktopPreview?> readInstalledDesktopPreview({
  required bool optedIn,
}) async {
  const marker = String.fromEnvironment('OCF_DESKTOP_GITHUB_PACKAGE');
  const version = String.fromEnvironment('OCF_APP_VERSION');
  const build = String.fromEnvironment('OCF_APP_BUILD');
  if (_verifiedBuild(marker, version, build, optedIn) == null) return null;

  final platform = Platform.operatingSystem;
  final executable = Platform.resolvedExecutable;
  String? osRelease;
  String? dpkgRecord;
  DesktopWindowsRuntime? windows;
  if (Platform.isLinux &&
      Abi.current() == Abi.linuxX64 &&
      marker == desktopGithubLinuxDebMarker &&
      executable == '/usr/lib/ocf-preview/ocf_preview') {
    try {
      final source = File('/etc/os-release');
      if (await source.length() > 16 * 1024) return null;
      final bytes = await source.readAsBytes();
      if (bytes.length > 16 * 1024) return null;
      osRelease = utf8.decode(bytes);
      if (_linuxDistribution(osRelease) == null) return null;
      dpkgRecord = await _readInstalledDeb();
    } on IOException {
      return null;
    } on FormatException {
      return null;
    }
  } else if (Platform.isWindows &&
      Abi.current() == Abi.windowsX64 &&
      marker == desktopGithubWindowsZipMarker) {
    windows = _readWindowsRuntime();
  } else {
    return null;
  }
  return identifyDesktopPreview(
    marker: marker,
    version: version,
    build: build,
    optedIn: optedIn,
    probe: (
      platform: platform,
      architecture: 'x64',
      executable: executable,
      osRelease: osRelease,
      dpkgRecord: dpkgRecord,
      windows: windows,
    ),
  );
}

Future<String?> _readInstalledDeb() async {
  Process? process;
  try {
    process = await Process.start('/usr/bin/dpkg-query', const [
      '-W',
      r'-f=${db:Status-Status}\t${binary:Package}\t${Version}\t${Architecture}\n',
      'ocf-preview',
    ]);
    final output = <int>[];
    final result = await Future.wait<Object?>([
      process.exitCode,
      process.stderr.drain<void>().then<Object?>((_) => null),
      process.stdout
          .forEach((chunk) {
            if (output.length + chunk.length > 256) {
              throw const FormatException('Unexpected dpkg record');
            }
            output.addAll(chunk);
          })
          .then<Object?>((_) => null),
    ], eagerError: true).timeout(const Duration(seconds: 2));
    return result.first == 0 ? utf8.decode(output) : null;
  } on Exception {
    process?.kill();
    return null;
  }
}

final class _OsVersion extends Struct {
  @Uint32()
  external int size;
  @Uint32()
  external int major;
  @Uint32()
  external int minor;
  @Uint32()
  external int build;
  @Uint32()
  external int platform;
  @Array(128)
  external Array<Uint16> servicePack;
  @Uint16()
  external int servicePackMajor;
  @Uint16()
  external int servicePackMinor;
  @Uint16()
  external int suite;
  @Uint8()
  external int productType;
  @Uint8()
  external int reserved;
}

/// Uses Microsoft platform APIs, not translated ProductName strings. On
/// missing API/native architecture uncertainty, leave Windows checks disabled.
DesktopWindowsRuntime? _readWindowsRuntime() {
  final info = calloc<_OsVersion>();
  final running = calloc<Uint16>();
  final native = calloc<Uint16>();
  try {
    final kernel = DynamicLibrary.open('kernel32.dll');
    final version = DynamicLibrary.open('ntdll.dll')
        .lookupFunction<
          Int32 Function(Pointer<_OsVersion>),
          int Function(Pointer<_OsVersion>)
        >('RtlGetVersion');
    final current = kernel
        .lookupFunction<Pointer<Void> Function(), Pointer<Void> Function()>(
          'GetCurrentProcess',
        );
    final architecture = kernel
        .lookupFunction<
          Int32 Function(Pointer<Void>, Pointer<Uint16>, Pointer<Uint16>),
          int Function(Pointer<Void>, Pointer<Uint16>, Pointer<Uint16>)
        >('IsWow64Process2');
    info.ref.size = sizeOf<_OsVersion>();
    if (version(info) != 0 || architecture(current(), running, native) == 0)
      return null;
    return (
      major: info.ref.major,
      minor: info.ref.minor,
      build: info.ref.build,
      workstation: info.ref.productType == 1,
      nativeX64: running.value == 0 && native.value == 0x8664,
    );
  } on ArgumentError {
    return null;
  } on StateError {
    return null;
  } finally {
    calloc.free(info);
    calloc.free(running);
    calloc.free(native);
  }
}
